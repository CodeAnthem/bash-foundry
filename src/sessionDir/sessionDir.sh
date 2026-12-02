#!/usr/bin/env bash
# ==================================================================================================
# BashFoundry - Session Dir
# ::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
# Date:          Created: 2026-09-17 | Modified: 2026-09-24
# Description:   A scratch directory for this run, with named subdirectories the caller purges.
# ==================================================================================================

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then echo "This script must be sourced, not run directly." >&2; exit 1; fi

# __RUNTIME_DIR is published only after the owner file is locked. A second
# source must not clear it. The declarations live in init, under that guard.

_essentials_sessionDir_sanitize() {
    local input="${1,,}"
    input="${input//[^a-z0-9._-]/_}"
    while [[ "$input" == *"__"* ]]; do
        input="${input//__/_}"
    done
    input="${input##_}"
    input="${input%_}"
    printf -v "$2" '%s' "$input"
}

_essentials_sessionDir_requireDir() {
    [[ -n "${__RUNTIME_DIR:-}" && -d "${__RUNTIME_DIR}" ]] || {
        error "SessionDir: root directory is not initialized"
        return 1
    }
}

# mkdir + chmod as the current user. Cannot apply → fatal (does not escalate).
_essentials_sessionDir_prepareDir() {
    local path="$1"
    mkdir -p -- "$path" \
        || fatal "SessionDir: cannot create ${path}"
    chmod -- "${__RUNTIME_MODE}" "$path" \
        || fatal "SessionDir: cannot chmod ${__RUNTIME_MODE} on ${path} (requires root)"
}

# Physical directory, or empty when the base is not a trusted parent.
# We own it and it is not group/other-writable, or another user owns it and
# the sticky bit is set (for example /tmp). Symlink components are refused.
# The base itself is never chmodded, chowned, or deleted.
_essentials_sessionDir_trustedBase() {
    local base="$1" logical="" physical="" mode="" uid=""
    [[ -d "$base" && ! -L "$base" ]] || return 1
    logical="$(cd -- "$base" && pwd -L)" || return 1
    physical="$(cd -- "$base" && pwd -P)" || return 1
    [[ "$logical" == "$physical" ]] || return 1
    mode="$(stat -c '%a' -- "$physical")" || return 1
    uid="$(stat -c '%u' -- "$physical")" || return 1
    if [[ "$uid" == "$EUID" ]]; then
        (( (8#$mode & 8#022) == 0 )) || return 1
    else
        (( (8#$mode & 8#1000) != 0 )) || return 1
    fi
    printf '%s\n' "$physical"
}

_essentials_sessionDir_selfIdentity() {
    local statline="" rest="" start="" boot="" pidns=""
    local _state _ppid _pgrp _sess _tty _tpgid _flags _mf _cmf _mj _cmj
    local _ut _st _cut _cst _pri _nice _nth _it
    statline="$(< /proc/self/stat)" || return 1
    rest="${statline#*)}"
    # shellcheck disable=SC2034
    read -r _state _ppid _pgrp _sess _tty _tpgid _flags _mf _cmf _mj _cmj \
        _ut _st _cut _cst _pri _nice _nth _it start _rest <<<"$rest" || return 1
    [[ "$start" =~ ^[0-9]+$ ]] || return 1
    boot="$(< /proc/sys/kernel/random/boot_id)" || return 1
    pidns="$(stat -c '%i' /proc/self/ns/pid)" || return 1
    printf '%s\n%s\n%s\n' "$start" "$boot" "$pidns"
}

# 0 when this owner record proves the creator is not the live process.
# Anything uncertain, including an absent /proc entry, returns 1 (keep).
_essentials_sessionDir_provenIdle() {
    local record="$1"
    local pid="" start="" boot="" pidns="" state="" line="" key="" value=""
    local now_boot="" now_ns="" live="" live_start=""
    while IFS= read -r line || [[ -n "$line" ]]; do
        [[ "$line" == *=* ]] || continue
        key="${line%%=*}"
        value="${line#*=}"
        case "$key" in
            pid) pid="$value" ;;
            starttime) start="$value" ;;
            boot_id) boot="$value" ;;
            pidns) pidns="$value" ;;
            state) state="$value" ;;
        esac
    done <<<"$record"
    [[ "$state" == verified ]] || return 1
    [[ "$pid" =~ ^[0-9]+$ && "$start" =~ ^[0-9]+$ && -n "$boot" && "$pidns" =~ ^[0-9]+$ ]] || return 1
    now_boot="$(< /proc/sys/kernel/random/boot_id)" || return 1
    [[ "$boot" != "$now_boot" ]] && return 0
    now_ns="$(stat -c '%i' /proc/self/ns/pid 2>/dev/null)" || return 1
    [[ "$pidns" == "$now_ns" ]] || return 1
    [[ -r "/proc/${pid}/stat" ]] || return 1
    live="$(< "/proc/${pid}/stat")" || return 1
    live="${live#*)}"
    # shellcheck disable=SC2034
    read -r _state _ppid _pgrp _sess _tty _tpgid _flags _mf _cmf _mj _cmj \
        _ut _st _cut _cst _pri _nice _nth _it live_start _rest <<<"$live" || return 1
    [[ "$live_start" =~ ^[0-9]+$ ]] || return 1
    [[ "$start" != "$live_start" ]]
}

# Delete one published leaf through the open base directory, or leave it.
# The lock is held until rm returns. An inherited lock only delays deletion.
_essentials_sessionDir_consider() {
    local base_fd="$1" name="$2"
    local leaf="/proc/self/fd/${base_fd}/${name}"
    local owner="${leaf}/.owner"
    local dev="" ino="" uid="" nlink="" kind=""
    local odev="" oino="" ouid="" onlink="" okind=""
    local fd_ino="" record="" cand_fd=""

    kind="$(stat -c '%F' -- "$leaf" 2>/dev/null)" || return 0
    [[ "$kind" == directory ]] || return 0
    read -r dev ino uid nlink < <(stat -c '%d %i %u %h' -- "$leaf") || return 0
    [[ "$uid" == "$EUID" && "$nlink" =~ ^[0-9]+$ ]] || return 0

    okind="$(stat -c '%F' -- "$owner" 2>/dev/null)" || return 0
    [[ "$okind" == "regular file" ]] || return 0
    read -r odev oino ouid onlink < <(stat -c '%d %i %u %h' -- "$owner") || return 0
    [[ "$ouid" == "$EUID" && "$onlink" == 1 && "$odev" == "$dev" ]] || return 0
    [[ "$(stat -c '%i' -- "$leaf")" == "$(stat -c '%i' -- "$(dirname -- "$owner")")" ]] || return 0

    exec {cand_fd}<>"$owner" || return 0
    fd_ino="$(stat -L -c '%i' -- "/proc/self/fd/${cand_fd}" 2>/dev/null)" || {
        exec {cand_fd}>&-
        return 0
    }
    [[ "$fd_ino" == "$oino" ]] || { exec {cand_fd}>&-; return 0; }
    flock -n "$cand_fd" || { exec {cand_fd}>&-; return 0; }

    # The name may have been replaced between the open and the lock.
    [[ "$(stat -c '%d:%i:%F' -- "$leaf" 2>/dev/null)" == "${dev}:${ino}:directory" ]] || {
        exec {cand_fd}>&-
        return 0
    }
    [[ "$(stat -L -c '%i' -- "/proc/self/fd/${cand_fd}")" == "$oino" ]] || {
        exec {cand_fd}>&-
        return 0
    }
    record="$(<"$owner")" || { exec {cand_fd}>&-; return 0; }
    if _essentials_sessionDir_provenIdle "$record"; then
        [[ "$(stat -c '%d:%i:%F' -- "$leaf" 2>/dev/null)" == "${dev}:${ino}:directory" ]] || {
            exec {cand_fd}>&-
            return 0
        }
        rm -rf -- "$leaf" || true
    fi
    exec {cand_fd}>&-
    return 0
}

# Walk only the open base inode. Absent proc, a live lock, a hard link,
# another owner, a symlink, an old name, or an unverified record is kept.
_essentials_sessionDir_purgeStale() {
    local base_fd="$1" prefix="$2" self_name="${3:-}"
    local name="" pattern="" removed=0
    pattern="^${prefix}_[0-9]{8}_[0-9]{6}_[0-9]+_[0-9a-f]{8}$"
    local _rt_ng
    _rt_ng="$(shopt -p nullglob)"
    shopt -s nullglob
    for name in "/proc/self/fd/${base_fd}/${prefix}_"*; do
        name="${name##*/}"
        [[ "$name" == "$self_name" ]] && continue
        [[ "$name" =~ $pattern ]] || continue
        local before="/proc/self/fd/${base_fd}/${name}"
        [[ -d "$before" ]] || continue
        _essentials_sessionDir_consider "$base_fd" "$name" || true
        [[ -d "$before" ]] || removed=$((removed + 1))
    done
    eval "${_rt_ng}"
    (( removed > 0 )) && debug "SessionDir: removed ${removed} stale dir(s)"
    return 0
}

# Print the session directory.
runtime_getDir() {
    _essentials_sessionDir_requireDir || return 1
    printf '%s\n' "$__RUNTIME_DIR"
}

# True if a tracked subdir exists.
runtime_hasSubdir() {
    local name=""
    _essentials_sessionDir_sanitize "${1:-}" name
    [[ -n "$name" && -n "${__RUNTIME_SUBDIRS[$name]+_}" ]]
}

# Print a tracked subdir path.
runtime_getPath() {
    local name=""
    _essentials_sessionDir_requireDir || return 1
    _essentials_sessionDir_sanitize "${1:-}" name
    [[ -n "$name" && -n "${__RUNTIME_SUBDIRS[$name]+_}" ]] || {
        error "SessionDir: unknown subdir: ${1:-}"
        return 1
    }
    printf '%s\n' "${__RUNTIME_SUBDIRS[$name]}"
}

# Create and track a subdir.
runtime_subdirCreate() {
    local name="" path
    _essentials_sessionDir_requireDir || return 1
    _essentials_sessionDir_sanitize "${1:-}" name
    [[ -n "$name" ]] || { error "SessionDir: subdir name is required"; return 1; }
    [[ -z "${__RUNTIME_SUBDIRS[$name]+_}" ]] || {
        error "SessionDir: subdir already exists: ${name}"
        return 1
    }
    path="${__RUNTIME_DIR}/${name}"
    _essentials_sessionDir_prepareDir "$path"
    __RUNTIME_SUBDIRS[$name]="$path"
}

# Remove tracked subdirs. Unknown names are skipped.
runtime_purge() {
    local raw name path
    (($# >= 1)) || { error "SessionDir: subdir name required"; return 1; }
    _essentials_sessionDir_requireDir || return 1
    for raw in "$@"; do
        name=""
        _essentials_sessionDir_sanitize "$raw" name
        [[ -n "$name" && -n "${__RUNTIME_SUBDIRS[$name]+_}" ]] || continue
        path="${__RUNTIME_SUBDIRS[$name]}"
        rm -rf -- "$path" || { warn "SessionDir: failed to remove ${name}"; return 1; }
        unset "__RUNTIME_SUBDIRS[$name]"
    done
    return 0
}

# Remove this session directory only. The log root and other prefix dirs stay.
runtime_purgeAll() {
    local leaf="" now=""
    if [[ -n "${__RUNTIME_BASE_FD:-}" && -n "${__RUNTIME_LEAF:-}" ]]; then
        leaf="/proc/self/fd/${__RUNTIME_BASE_FD}/${__RUNTIME_LEAF}"
        now="$(stat -c '%d:%i:%F' -- "$leaf" 2>/dev/null || true)"
        if [[ -n "${__RUNTIME_LEAF_ID:-}" && "$now" == "$__RUNTIME_LEAF_ID" ]]; then
            rm -rf -- "$leaf" || { warn "SessionDir: failed to remove ${__RUNTIME_DIR}"; return 1; }
        elif [[ -n "${__RUNTIME_DIR:-}" && -d "${__RUNTIME_DIR}" ]]; then
            warn "SessionDir: session identity changed; not removing ${__RUNTIME_DIR}"
            return 1
        fi
    fi
    __RUNTIME_DIR=""
    __RUNTIME_LEAF=""
    __RUNTIME_LEAF_ID=""
    if [[ -n "${__RUNTIME_LOCK_FD:-}" ]]; then
        exec {__RUNTIME_LOCK_FD}>&-
        __RUNTIME_LOCK_FD=""
    fi
    __RUNTIME_SUBDIRS=()
    return 0
}

_essentials_sessionDir_init() {
    _essentials_init_isDone sessionDir && return 0
    if ! declare -p __RUNTIME_DIR >/dev/null 2>&1; then
        declare -g __RUNTIME_DIR=""
    fi
    if ! declare -p __RUNTIME_SUBDIRS >/dev/null 2>&1; then
        declare -gA __RUNTIME_SUBDIRS=()
    fi

    local -n config="essentials_config"
    local base="${config[RUNTIME_BASE]:-${TMPDIR:-/tmp}}"
    local prefix="" mode="${config[RUNTIME_MODE]:-700}"
    local purge="${config[RUNTIME_PURGE_STALE]:-false}"
    local physical="" timestamp="" name="" hex="" byte=""
    local leaf="" owner="" ident="" state="verified" start="" boot="" pidns=""
    local old_umask="" rnd_fd=""
    local -a _rt_subs=()

    _essentials_sessionDir_sanitize "${config[RUNTIME_PREFIX]:-essentials}" prefix
    [[ -n "$prefix" ]] || fatal "SessionDir: RUNTIME_PREFIX is required"
    [[ "$mode" =~ ^[0-7]{3,4}$ ]] || fatal "SessionDir: invalid RUNTIME_MODE: ${mode}"
    [[ "$purge" == true || "$purge" == false ]] || fatal "SessionDir: RUNTIME_PURGE_STALE must be true or false"
    command -v flock >/dev/null 2>&1 || fatal "SessionDir: flock is required"
    physical="$(_essentials_sessionDir_trustedBase "$base")" \
        || fatal "SessionDir: RUNTIME_BASE is not a trusted directory: ${base}"

    exec {__RUNTIME_BASE_FD}<"$physical" \
        || fatal "SessionDir: cannot open base ${physical}"
    [[ "$(stat -L -c '%d:%i' -- "/proc/self/fd/${__RUNTIME_BASE_FD}")" == "$(stat -c '%d:%i' -- "$physical")" ]] \
        || fatal "SessionDir: base inode changed: ${physical}"

    old_umask="$(umask)"
    umask 077
    if [[ "$purge" == true ]]; then
        _essentials_sessionDir_purgeStale "$__RUNTIME_BASE_FD" "$prefix" ""
    fi

    printf -v timestamp '%(%Y%m%d_%H%M%S)T' -1
    exec {rnd_fd}</dev/urandom || { umask "$old_umask"; fatal "SessionDir: cannot read /dev/urandom"; }
    hex=""
    while (( ${#hex} < 8 )); do
        if ! IFS= read -r -N 1 -d '' byte <&"$rnd_fd"; then
            exec {rnd_fd}<&-
            umask "$old_umask"
            fatal "SessionDir: short read from /dev/urandom"
        fi
        printf -v hex '%s%02x' "$hex" "'$byte"
    done
    exec {rnd_fd}<&-

    leaf="${prefix}_${timestamp}_$$_${hex}"
    if ! mkdir -- "/proc/self/fd/${__RUNTIME_BASE_FD}/${leaf}"; then
        umask "$old_umask"
        fatal "SessionDir: cannot create ${physical}/${leaf}"
    fi
    owner="/proc/self/fd/${__RUNTIME_BASE_FD}/${leaf}/.owner"
    declare -g __RUNTIME_LEAF_ID
    __RUNTIME_LEAF_ID="$(stat -c '%d:%i:%F' -- "/proc/self/fd/${__RUNTIME_BASE_FD}/${leaf}")"
    if ! (set -C; : >"$owner"); then
        # Owner was never created. Remove the leaf only while it is still ours.
        [[ "$(stat -c '%d:%i:%F' -- "/proc/self/fd/${__RUNTIME_BASE_FD}/${leaf}" 2>/dev/null)" == "$__RUNTIME_LEAF_ID" ]] \
            && rm -rf -- "/proc/self/fd/${__RUNTIME_BASE_FD}/${leaf}"
        umask "$old_umask"
        fatal "SessionDir: cannot create owner file for ${leaf}"
    fi
    chmod 600 -- "$owner" || true
    exec {__RUNTIME_LOCK_FD}<>"$owner" || {
        umask "$old_umask"
        fatal "SessionDir: cannot open owner file for ${leaf}"
    }
    if ! flock -n "$__RUNTIME_LOCK_FD"; then
        exec {__RUNTIME_LOCK_FD}>&-
        umask "$old_umask"
        fatal "SessionDir: cannot lock ${leaf}"
    fi
    # Do not set FD_CLOEXEC. Bash 5.3 inherits this fd across exec, and dropping
    # it would let another process delete the directory while it is still in use.
    if ! ident="$(_essentials_sessionDir_selfIdentity)"; then
        state="unverified"
        start=""
        boot=""
        pidns=""
    else
        start="${ident%%$'\n'*}"
        boot="${ident#*$'\n'}"
        boot="${boot%%$'\n'*}"
        pidns="${ident##*$'\n'}"
    fi
    printf 'pid=%s\nstarttime=%s\nboot_id=%s\npidns=%s\nstate=%s\n' \
        "$$" "$start" "$boot" "$pidns" "$state" >&"$__RUNTIME_LOCK_FD" \
        || { umask "$old_umask"; fatal "SessionDir: cannot write owner file for ${leaf}"; }

    declare -g __RUNTIME_MODE="$mode"
    declare -g __RUNTIME_LEAF="$leaf"
    chmod -- "$mode" "/proc/self/fd/${__RUNTIME_BASE_FD}/${leaf}" \
        || { umask "$old_umask"; fatal "SessionDir: cannot chmod ${mode} on ${leaf}"; }
    __RUNTIME_DIR="${physical}/${leaf}"
    umask "$old_umask"

    if [[ -n "${config[RUNTIME_SUBDIRS]:-}" ]]; then
        read -ra _rt_subs <<< "${config[RUNTIME_SUBDIRS]}"
        for name in "${_rt_subs[@]}"; do
            [[ -n "$name" ]] || continue
            runtime_hasSubdir "$name" && continue
            runtime_subdirCreate "$name" || return 1
        done
    fi

    _essentials_init_mark sessionDir
}
_essentials_sessionDir_init || return 1
