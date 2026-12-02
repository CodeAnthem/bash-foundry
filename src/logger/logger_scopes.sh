#!/usr/bin/env bash
# ==================================================================================================
# BashFoundry - Logger Scopes
# ::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
# Date:          Created: 2026-08-06 | Modified: 2026-09-27
# Description:   Named log files under LOG_ROOT, and which scope is current.
# ==================================================================================================

# Block Script Execution
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then echo "This script must be sourced, not run directly." >&2; exit 1; fi

# States
declare -g __LOGGER_SCOPE_CURRENT="${__LOGGER_SCOPE_CURRENT:-}"
declare -gA __LOGGER_SCOPE_TITLES=()
declare -gA __LOGGER_SCOPE_PATHS=()

# Lexical absolute path. "." and ".." components are refused.
_essentials_logger_abs() {
    local path="$1" part="" out=""
    case "$path" in
        /*) ;;
        *) path="${PWD%/}/${path}" ;;
    esac
    local IFS=/
    local -a _lg_parts=()
    read -ra _lg_parts <<< "${path#/}"
    for part in "${_lg_parts[@]}"; do
        [[ -n "$part" && "$part" != "." && "$part" != ".." ]] || return 1
        out+="/${part}"
    done
    [[ -n "$out" ]] || return 1
    printf '%s\n' "$out"
}

# Create missing parents under a trusted existing directory. Never chmod a
# directory this user does not own. The final directory must be ours and private.
_essentials_logger_prepare_root() {
    local want="$1" abs="" existing="" next="" part="" uid="" mode="" bits=0
    local -a _lg_parts=()
    local i=0
    abs="$(_essentials_logger_abs "$want")" || return 1
    local IFS=/
    read -ra _lg_parts <<< "${abs#/}"
    IFS=$' \t\n'
    existing=""
    for part in "${_lg_parts[@]}"; do
        next="${existing}/${part}"
        if [[ -L "$next" ]]; then
            return 1
        fi
        if [[ ! -e "$next" ]]; then
            break
        fi
        [[ -d "$next" ]] || return 1
        existing="$next"
        i=$((i + 1))
    done
    [[ -n "$existing" ]] || existing="/"
    existing="$(_essentials_path_trusted "$existing")" || return 1
    while (( i < ${#_lg_parts[@]} )); do
        existing="${existing}/${_lg_parts[i]}"
        mkdir -- "$existing" || return 1
        [[ ! -L "$existing" && -d "$existing" ]] || return 1
        [[ "$(stat -c '%u' -- "$existing")" == "$EUID" ]] || return 1
        chmod 700 -- "$existing" || return 1
        i=$((i + 1))
    done
    uid="$(stat -c '%u' -- "$existing")" || return 1
    mode="$(stat -c '%a' -- "$existing")" || return 1
    [[ "$uid" == "$EUID" && "$existing" != "/" ]] || return 1
    bits=$((8#$mode))
    # A shared sticky directory, including root's /tmp, is a container, not a log root.
    if (( bits & 8#1000 && bits & 8#022 )); then
        return 1
    fi
    chmod 700 -- "$existing" || return 1
    _essentials_path_trusted "$existing" >/dev/null || return 1
    printf '%s\n' "$existing"
}

# Refuse a missing path, a symlink, or anything that is not a regular file
# before any open. A fifo would block. stat does not follow the last component.
_essentials_logger_path_regular() {
    local path="$1" kind=""
    [[ -e "$path" && ! -L "$path" ]] || return 1
    kind="$(stat -c '%f' -- "$path" 2>/dev/null)" || return 1
    # %F says "regular empty file" for a zero-length log. The type bits do not.
    (( (16#$kind & 16#F000) == 16#8000 ))
}

# The open descriptor is a private regular file in the log root.
# The same-user window before the open is not claimed closed.
_essentials_logger_fd_private() {
    local fd="$1" path="$2"
    local info="" kind="" uid="" nlink="" perm="" ino="" parent=""
    [[ -n "${__LOGGER_ROOT_ID:-}" && -r /proc/self/fd ]] || return 1
    info="$(stat -L -c '%f %u %h %a %i' -- "/proc/self/fd/${fd}" 2>/dev/null)" || return 1
    read -r kind uid nlink perm ino <<< "$info" || return 1
    (( (16#$kind & 16#F000) == 16#8000 )) || return 1
    [[ "$uid" == "$EUID" && "$nlink" == 1 && "$perm" =~ ^[0-7]+$ ]] || return 1
    (( (8#$perm & 8#077) == 0 )) || return 1
    [[ "$(stat -c '%i' -- "$path" 2>/dev/null)" == "$ino" ]] || return 1
    parent="$(dirname -- "$path")"
    [[ "$(stat -c '%d:%i' -- "$parent" 2>/dev/null)" == "$__LOGGER_ROOT_ID" ]]
}

# Open an existing path once and validate that descriptor. Never creates.
# Does not record or consult the registered-scope identity.
_essentials_logger_open_checked() {
    local path="$1" how="$2"
    local -n _lg_fd_out="$3"
    local checked="" before="" after=""
    [[ "$how" == append || "$how" == read ]] || return 1
    _essentials_logger_path_regular "$path" || return 1
    before="$(stat -c '%i' -- "$path" 2>/dev/null)" || return 1
    { exec {checked}<"$path"; } 2>/dev/null || return 1
    after="$(stat -L -c '%i' -- "/proc/self/fd/${checked}" 2>/dev/null)" || {
        exec {checked}<&-
        return 1
    }
    if [[ "$after" != "$before" ]]; then
        exec {checked}<&-
        return 1
    fi
    if ! _essentials_logger_fd_private "$checked" "$path"; then
        exec {checked}<&-
        return 1
    fi
    _lg_fd_out="$checked"
}

# Registered scopes keep the inode first accepted. A different inode is
# rejected and left in place. Append writes that inode through /proc.
_essentials_logger_open_private() {
    local path="$1" how="$2"
    local -n _lg_fd_out="$3"
    local opened="" ino=""
    if ! declare -p __LOGGER_FILE_INODE >/dev/null 2>&1; then
        declare -gA __LOGGER_FILE_INODE=()
    fi
    _essentials_logger_open_checked "$path" "$how" opened || return 1
    ino="$(stat -L -c '%i' -- "/proc/self/fd/${opened}" 2>/dev/null)" || {
        exec {opened}<&-
        return 1
    }
    if [[ -n "${__LOGGER_FILE_INODE[$path]:-}" && "${__LOGGER_FILE_INODE[$path]}" != "$ino" ]]; then
        exec {opened}<&-
        return 1
    fi
    __LOGGER_FILE_INODE[$path]="$ino"
    _lg_fd_out="$opened"
}

_essentials_logger_append_text() {
    local path="$1" text="$2" fd="" ino=""
    _essentials_logger_open_private "$path" append fd || return 1
    ino="$(stat -L -c '%i' -- "/proc/self/fd/${fd}" 2>/dev/null)" || {
        exec {fd}<&-
        return 1
    }
    if [[ "$(stat -c '%i' -- "$path" 2>/dev/null)" != "$ino" ]]; then
        exec {fd}<&-
        return 1
    fi
    if ! printf '%s' "$text" >>"/proc/self/fd/${fd}"; then
        exec {fd}<&-
        return 1
    fi
    exec {fd}<&-
}

_essentials_logger_read_private() {
    local path="$1" fd=""
    _essentials_logger_open_private "$path" read fd || return 1
    cat <&"$fd"
    local rc=$?
    exec {fd}<&-
    return "$rc"
}

# Delete only a private *.log whose validated descriptor can be locked.
_essentials_logger_purge() {
    local root="$1" path="" name="" fd="" info="" ino="" uid="" nlink="" perm=""
    local _lg_ng
    _lg_ng="$(shopt -p nullglob)"
    shopt -s nullglob
    for path in "${root}/"*.log; do
        name="${path##*/}"
        [[ "$name" == *.log ]] || continue
        fd=""
        _essentials_logger_open_checked "$path" read fd || continue
        if ! flock -n "$fd"; then
            exec {fd}<&-
            continue
        fi
        info="$(stat -L -c '%i %u %h %a' -- "/proc/self/fd/${fd}" 2>/dev/null)" || {
            exec {fd}<&-
            continue
        }
        read -r ino uid nlink perm <<< "$info" || { exec {fd}<&-; continue; }
        if [[ "$uid" == "$EUID" && "$nlink" == 1 && "$perm" =~ ^[0-7]+$ ]] \
            && (( (8#$perm & 8#077) == 0 )) \
            && [[ "$(stat -c '%i' -- "$path" 2>/dev/null)" == "$ino" ]]; then
            rm -f -- "$path" || true
            if [[ ! -e "$path" && ! -L "$path" ]]; then
                unset -v '__LOGGER_FILE_INODE[$path]'
            fi
        fi
        exec {fd}<&-
    done
    eval "${_lg_ng}"
}

# Initialize Logger Scopes
_essentials_logger_scopes_init() {
    _essentials_init_isDone loggerScopes && return 0
    if [[ "${__ESSENTIALS_LOG_CONSOLE_ONLY:-0}" == 1 ]]; then
        _essentials_init_mark loggerScopes
        return 0
    fi

    local rootDir=$1
    local doPurge="$2"
    local physical="" old_umask="" lock=""
    [[ -z "$rootDir" ]] && { echo "[ERROR] - [Logger] - Root directory is required" >&2; return 1; }
    [[ "$doPurge" == true || "$doPurge" == false ]] || {
        echo "[ERROR] - [Logger] - LOG_PURGE must be true or false" >&2
        return 1
    }
    command -v flock >/dev/null 2>&1 || { echo "[ERROR] - [Logger] - flock is required" >&2; return 1; }

    old_umask="$(umask)"
    umask 077
    physical="$(_essentials_logger_prepare_root "$rootDir")" || {
        umask "$old_umask"
        echo "[ERROR] - [Logger] - LOG_ROOT is not a private directory on a trusted path: ${rootDir}" >&2
        return 1
    }
    declare -g __LOGGER_ROOT_ID
    __LOGGER_ROOT_ID="$(stat -c '%d:%i' -- "$physical")"
    declare -gA __LOGGER_FILE_INODE=()
    declare -g __LOGGER_SCOPE_ROOT="$physical"

    lock="${physical}/.logger.lock"
    if [[ ! -e "$lock" && ! -L "$lock" ]]; then
        if (set -C; : >"$lock") 2>/dev/null; then
            chmod 600 -- "$lock" || true
        elif [[ ! -e "$lock" || -L "$lock" ]]; then
            umask "$old_umask"
            echo "[ERROR] - [Logger] - cannot create .logger.lock" >&2
            return 1
        fi
    fi
    exec {__LOGGER_LOCK_FD}<>"$lock" || {
        umask "$old_umask"
        echo "[ERROR] - [Logger] - cannot open .logger.lock" >&2
        return 1
    }
    if ! _essentials_logger_fd_private "$__LOGGER_LOCK_FD" "$lock"; then
        exec {__LOGGER_LOCK_FD}>&-
        umask "$old_umask"
        echo "[ERROR] - [Logger] - .logger.lock is not a private file" >&2
        return 1
    fi
    # Held for the life of this logger. Not close-on-exec: exec must not allow a purge.
    if [[ "$doPurge" == true ]] && flock -n -x "$__LOGGER_LOCK_FD"; then
        _essentials_logger_purge "$physical"
        flock -s "$__LOGGER_LOCK_FD" || {
            umask "$old_umask"
            echo "[ERROR] - [Logger] - cannot share the log lock" >&2
            return 1
        }
    else
        flock -s "$__LOGGER_LOCK_FD" || {
            umask "$old_umask"
            echo "[ERROR] - [Logger] - cannot lock LOG_ROOT" >&2
            return 1
        }
    fi
    umask "$old_umask"

    logger_scopeCreate "All Logs" "all" || return 1
    _essentials_init_mark loggerScopes
}

_essentials_logger_scope_sanitize() {
    local input="${1,,}"

    input="${input//[^a-z0-9._-]/_}"
    while [[ "$input" == *"__"* ]]; do
        input="${input//__/_}"
    done
    input="${input##_}"
    input="${input%_}"

    printf -v "$2" '%s' "$input"
}

logger_scopeExists() {
    [[ -n "${1:-}" ]] && [[ -n "${__LOGGER_SCOPE_PATHS[$1]+_}" ]]
}

_essentials_logger_scope_require() {
    local scope=${1:-}
    [[ -n "$scope" ]] || { echo "[ERROR] - [Logger] - Scope is required" >&2; return 1; }
    [[ -n "${__LOGGER_SCOPE_PATHS[$scope]+_}" ]] || { echo "[ERROR] - [Logger] - Scope '$scope' does not exist" >&2; return 1; }
}

logger_scopeCreate() {
    local title=${1:-}
    local scope=${2:-}
    local filename=${3:-}
    [[ "${__ESSENTIALS_LOG_CONSOLE_ONLY:-0}" == 1 ]] && return 0

    [[ -n "${__LOGGER_SCOPE_ROOT:-}" ]] || { echo "[ERROR] - [Logger] - Root directory is not initialized" >&2; return 1; }

    _essentials_logger_scope_sanitize "$scope" scope
    [[ -n "$scope" ]] || { echo "[ERROR] - [Logger] - Scope name argument '2' is required" >&2; return 1; }
    [[ -z "${__LOGGER_SCOPE_PATHS[$scope]+_}" ]] || { echo "[ERROR] - [Logger] - Scope '$scope' already exists" >&2; return 1; }

    [[ -n "$filename" ]] || filename="${scope}.log"
    _essentials_logger_scope_sanitize "$filename" filename
    [[ -n "$filename" ]] || { echo "[ERROR] - [Logger] - Scope filename is required" >&2; return 1; }

    local path="${__LOGGER_SCOPE_ROOT}/${filename}"
    local probe=""
    if [[ -e "$path" || -L "$path" ]]; then
        if ! _essentials_logger_open_private "$path" read probe; then
            echo "[ERROR] - [Logger] - Scope file is not a private regular file: ${scope}" >&2
            return 1
        fi
        exec {probe}<&-
    else
        local old_umask
        old_umask="$(umask)"
        umask 077
        if ! (set -C; : >"$path") 2>/dev/null; then
            umask "$old_umask"
            # Another logger may have created the file between the check and the create.
            if ! _essentials_logger_open_private "$path" read probe; then
                echo "[ERROR] - [Logger] - Failed to create scope file '$scope'" >&2
                return 1
            fi
            exec {probe}<&-
            __LOGGER_SCOPE_TITLES["$scope"]="$title"
            __LOGGER_SCOPE_PATHS["$scope"]="$path"
            __LOGGER_SCOPE_CURRENT="$scope"
            if [[ "$scope" == "all" ]]; then
                declare -g __LOGGER_SCOPE_ALL_PATH="$path"
            fi
            return 0
        fi
        chmod 600 -- "$path" || true
        umask "$old_umask"
        if ! _essentials_logger_open_private "$path" read probe; then
            echo "[ERROR] - [Logger] - Scope file failed the identity check: ${scope}" >&2
            return 1
        fi
        exec {probe}<&-
    fi

    __LOGGER_SCOPE_TITLES["$scope"]="$title"
    __LOGGER_SCOPE_PATHS["$scope"]="$path"
    __LOGGER_SCOPE_CURRENT="$scope"
    if [[ "$scope" == "all" ]]; then
        declare -g __LOGGER_SCOPE_ALL_PATH="$path"
    fi
}

logger_scopeSet() {
    local scope=${1:-}
    _essentials_logger_scope_require "$scope" || return 1
    __LOGGER_SCOPE_CURRENT="$scope"
}

logger_scopeGetCurrent() {
    printf '%s\n' "${__LOGGER_SCOPE_CURRENT:-}"
}

logger_scopeGetPath() {
    local scope=${1:-${__LOGGER_SCOPE_CURRENT:-}}
    _essentials_logger_scope_require "$scope" || return 1

    printf '%s\n' "${__LOGGER_SCOPE_PATHS[$scope]}"
}

logger_scopeGetTitle() {
    local scope=${1:-${__LOGGER_SCOPE_CURRENT:-}}
    _essentials_logger_scope_require "$scope" || return 1

    printf '%s\n' "${__LOGGER_SCOPE_TITLES[$scope]}"
}

# Append one line to a scope file and to the all-logs file. Does not print.
logger_scopeAppend() {
    local message=${1:-}
    local scope=${2:-${__LOGGER_SCOPE_CURRENT:-}}
    [[ "${__ESSENTIALS_LOG_CONSOLE_ONLY:-0}" == 1 ]] && return 0
    _essentials_logger_scope_require "$scope" || return 1
    [[ -n "${__LOGGER_SCOPE_ALL_PATH:-}" ]] || { echo "[ERROR] - [Logger] - All-logs path is not initialized" >&2; return 1; }

    local scope_path="${__LOGGER_SCOPE_PATHS[$scope]}"
    local all_path="$__LOGGER_SCOPE_ALL_PATH"
    _essentials_logger_append_text "$scope_path" "${message}"$'\n' || return 1
    [[ "$scope_path" == "$all_path" ]] && return 0
    local scope_ino="" all_ino=""
    scope_ino="$(stat -c '%i' -- "$scope_path" 2>/dev/null)" || return 1
    all_ino="$(stat -c '%i' -- "$all_path" 2>/dev/null)" || return 1
    [[ "$scope_ino" == "$all_ino" ]] && return 0
    _essentials_logger_append_text "$all_path" "${message}"$'\n'
}

logger_scopeRead() {
    local scope=${1:-${__LOGGER_SCOPE_CURRENT:-}}
    local lines=${2:-0}
    _essentials_logger_scope_require "$scope" || return 1

    local path="${__LOGGER_SCOPE_PATHS[$scope]}" fd="" rc=0
    _essentials_logger_open_private "$path" read fd || return 1
    if (( lines == 0 )); then
        cat <&"$fd" || rc=$?
    elif (( lines > 0 )); then
        head -n "$lines" <&"$fd" || rc=$?
    else
        tail -n "$lines" <&"$fd" || rc=$?
    fi
    exec {fd}<&-
    return "$rc"
}
