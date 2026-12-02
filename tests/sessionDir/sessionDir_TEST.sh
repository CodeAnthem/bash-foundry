#!/usr/bin/env bash
# ==================================================================================================
# BashFoundry - Session Dir tests
# ::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
# Date:          Created: 2026-09-17 | Modified: 2026-09-20
# ==================================================================================================

# shellcheck source=../support/testEnvironment.sh
source "$(dirname "${BASH_SOURCE[0]}")/../support/testEnvironment.sh"

suite_sessionDir() {
    local dir path mode rc inner base

    essentials_test_load sessionDir

    dir=${ runtime_getDir; }
    base="${essentials_config[RUNTIME_BASE]}"
    mode=$(stat -c '%a' "$dir")
    if [[ "$dir" == "$base"/et_* && "$mode" == 700 ]]; then
        bts_pass "root dir created mode 700"
    else
        bts_fail "root dir='$dir' mode='$mode'"
    fi

    if runtime_hasSubdir config && runtime_hasSubdir secrets; then
        bts_pass "config subdirs created"
    else
        bts_fail "missing config/secrets"
    fi

    path=${ runtime_getPath config; }
    if [[ "$path" == "${dir}/config" && -d "$path" ]]; then
        bts_pass "getPath config"
    else
        bts_fail "getPath config was '$path'"
    fi

    runtime_subdirCreate work
    if runtime_hasSubdir work && [[ -d "${dir}/work" ]]; then
        bts_pass "subdirCreate work"
    else
        bts_fail "work subdir missing"
    fi

    runtime_purge config
    if ! runtime_hasSubdir config && runtime_hasSubdir secrets && [[ -d "$dir" ]]; then
        bts_pass "purge config leaves secrets and root"
    else
        bts_fail "batch purge state wrong"
    fi

    rc=0
    runtime_purge nosuch || rc=$?
    if [[ "$rc" -eq 0 ]] && runtime_hasSubdir secrets; then
        bts_pass "unknown purge is a skip"
    else
        bts_fail "unknown purge rc=$rc"
    fi

    rc=0
    runtime_purge 2>/dev/null || rc=$?  # [SessionDir] - Subdir name required
    if [[ "$rc" -ne 0 ]]; then
        bts_pass "purge with no names fails"
    else
        bts_fail "empty purge succeeded"
    fi

    inner=$(trap -p EXIT)
    if [[ "$inner" != *runtime_purge* ]]; then
        bts_pass "no auto EXIT purge trap"
    else
        bts_fail "EXIT trap: $inner"
    fi

    held="${dir}/.owner"
    rc=0
    bash -c 'flock -n "$1" true' _held "$held" 2>/dev/null || rc=$?
    if [[ "$rc" -ne 0 ]]; then
        bts_pass "live session lock is held"
    else
        bts_fail "session owner file was not locked"
    fi

    rc=0
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
umask 022
essentials_test_load sessionDir
[[ "$(umask)" == 0022 ]] || exit 1
dir=$(runtime_getDir)
[[ "$(stat -c %a "$dir")" == 700 ]] || exit 1
[[ "$(stat -c %a "$dir/secrets")" == 700 ]] || exit 1
# An inherited dynamically allocated fd stays open across exec.
found=0
for fd in /proc/self/fd/*; do
    target=$(readlink "$fd" || true)
    [[ "$target" == "$dir/.owner" ]] && found=1
done
[[ "$found" == 1 ]] || exit 1
bash -c "flock -n \"\$1/.owner\" true" _ "$dir" && exit 1
exit 0
' _rt_umask "$_ESSENTIALS_ROOT" || rc=$?
    if [[ "$rc" -eq 0 ]]; then
        bts_pass "umask restored, secrets stay 700, lock survives exec"
    else
        bts_fail "umask/lock rc=$rc"
    fi

    rc=0
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[RUNTIME_PURGE_STALE]=true
base="${essentials_config[RUNTIME_BASE]}"
mkdir -p "${base}/et_stale_0"
boot=$(< /proc/sys/kernel/random/boot_id)
ns=$(stat -L -c %i /proc/$$/ns/pid)
other=00000000-0000-4000-8000-00000000000a
[[ "$other" != "$boot" ]] || other=00000000-0000-4000-8000-00000000000b
statline=$(</proc/$$/stat)
rest="${statline##*)}"
read -r _state _ppid _pgrp _sess _tty _tpgid _flags _mf _cmf _mj _cmj \
    _ut _st _cut _cst _pri _nice _nth _it mine _rest <<<"$rest"
dead="${base}/et_20200101_000000_1_abcdef01"
keep_boot="${base}/et_20200101_000000_999999_abcdef02"
keep_ns="${base}/et_20200101_000000_1_abcdef03"
keep_link="${base}/et_20200101_000000_1_abcdef04"
keep_old="${base}/et_stale_0"
reuse="${base}/et_20200101_000000_$$_abcdef10"
keep_live="${base}/et_20200101_000000_$$_abcdef11"
bad="${base}/et_20200101_000000_1_abcdef12"
dup="${base}/et_20200101_000000_1_abcdef13"
bin="${base}/et_20200101_000000_1_abcdef14"
loose="${base}/et_20200101_000000_1_abcdef20"
loose_own="${base}/et_20200101_000000_1_abcdef21"
mkdir -m 700 "$dead" "$keep_boot" "$keep_ns" "$reuse" "$keep_live" "$bad" "$dup" "$bin" "$loose_own"
mkdir -m 777 "$loose"
ln -s "$dead" "$keep_link"
printf "pid=1\nstarttime=1\nboot_id=%s\npidns=%s\nstate=verified\n" "$other" "$ns" >"$dead/.owner"
chmod 600 "$dead/.owner"
printf "pid=999999\nstarttime=1\nboot_id=%s\npidns=%s\nstate=verified\n" "$boot" "$ns" >"$keep_boot/.owner"
chmod 600 "$keep_boot/.owner"
printf "pid=1\nstarttime=1\nboot_id=%s\npidns=1\nstate=verified\n" "$boot" >"$keep_ns/.owner"
chmod 600 "$keep_ns/.owner"
printf "pid=%s\nstarttime=1\nboot_id=%s\npidns=%s\nstate=verified\n" "$$" "$boot" "$ns" >"$reuse/.owner"
chmod 600 "$reuse/.owner"
printf "pid=%s\nstarttime=%s\nboot_id=%s\npidns=%s\nstate=verified\n" "$$" "$mine" "$boot" "$ns" >"$keep_live/.owner"
chmod 600 "$keep_live/.owner"
printf "pid=1\nstarttime=1\nboot_id=other-boot\npidns=%s\nstate=verified\n" "$ns" >"$bad/.owner"
chmod 600 "$bad/.owner"
printf "pid=1\npid=1\nstarttime=1\nboot_id=%s\npidns=%s\nstate=verified\n" "$other" "$ns" >"$dup/.owner"
chmod 600 "$dup/.owner"
printf "pid=1\nstarttime=1\nboot_id=%s\npidns=%s\nstate=verified\n" "$other" "$ns" >"$bin/.owner"
printf "\0" >>"$bin/.owner"
chmod 600 "$bin/.owner"
mkdir -m 777 "$loose/secrets"
printf "pid=1\nstarttime=1\nboot_id=%s\npidns=%s\nstate=verified\n" "$other" "$ns" >"$loose/.owner"
chmod 600 "$loose/.owner"
printf "pid=1\nstarttime=1\nboot_id=%s\npidns=%s\nstate=verified\n" "$other" "$ns" >"$loose_own/.owner"
chmod 666 "$loose_own/.owner"
hard="${base}/et_20200101_000000_1_abcdef05"
mkdir -m 700 "$hard"
printf "pid=1\nstarttime=1\nboot_id=%s\npidns=%s\nstate=verified\n" "$other" "$ns" >"$hard/.owner"
chmod 600 "$hard/.owner"
ln "$hard/.owner" "$hard/.owner.extra"
unv="${base}/et_20200101_000000_1_abcdef06"
mkdir -m 700 "$unv"
printf "pid=1\nstarttime=1\nboot_id=%s\npidns=%s\nstate=unverified\n" "$other" "$ns" >"$unv/.owner"
chmod 600 "$unv/.owner"
held="${base}/et_20200101_000000_1_abcdef07"
mkdir -m 700 "$held"
printf "pid=1\nstarttime=1\nboot_id=%s\npidns=%s\nstate=verified\n" "$other" "$ns" >"$held/.owner"
chmod 600 "$held/.owner"
bash -c "exec {fd}<>\"\$1\"; flock \"\$fd\"; sleep 60" _ "$held/.owner" &
holder=$!
for _try in 1 2 3 4 5 6 7 8 9 10; do
    if flock -n "$held/.owner" true; then
        sleep 0.05
    else
        break
    fi
done
essentials_test_load sessionDir
[[ -d "$keep_old" ]] || exit 2
[[ ! -d "$dead" ]] || exit 3
[[ -d "$keep_boot" ]] || exit 4
[[ -d "$keep_ns" ]] || exit 5
[[ -L "$keep_link" ]] || exit 6
[[ -d "$hard" ]] || exit 7
[[ -d "$unv" ]] || exit 8
[[ -d "$held" ]] || exit 9
[[ -d "${essentials_config[LOG_ROOT]}" ]] || exit 10
[[ ! -d "$reuse" ]] || exit 12
[[ -d "$keep_live" ]] || exit 13
[[ -d "$bad" ]] || exit 14
[[ -d "$dup" ]] || exit 15
[[ -d "$bin" ]] || exit 16
[[ -d "$loose" && -d "$loose/secrets" && -f "$loose/.owner" ]] || exit 17
[[ -d "$loose_own" && -f "$loose_own/.owner" ]] || exit 18
kill "$holder" 2>/dev/null || true
runtime_purgeAll
[[ -d "${essentials_config[LOG_ROOT]}" ]] || exit 11
exit 0
' _rt_stale "$_ESSENTIALS_ROOT" || rc=$?
    if [[ "$rc" -eq 0 ]]; then
        bts_pass "stale purge deletes a proven idle session and keeps the rest"
    else
        bts_fail "stale purge rc=$rc"
    fi

    rc=0
    loose=$(mktemp -d)
    chmod 775 "$loose"
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[RUNTIME_BASE]="$2"
essentials_test_load sessionDir
' _rt_loose "$_ESSENTIALS_ROOT" "$loose" 2>/dev/null || rc=$?
    if [[ "$rc" -ne 0 ]]; then
        bts_pass "group-writable owned base is rejected"
    else
        bts_fail "group-writable base was accepted"
    fi
    rm -rf "$loose"

    rc=0
    modebase=$(mktemp -d)
    chmod 700 "$modebase"
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[RUNTIME_BASE]="$2"
essentials_config[RUNTIME_SUBDIRS]=secrets
essentials_config[RUNTIME_MODE]="${3:-700}"
essentials_test_load sessionDir
dir=$(runtime_getDir)
[[ "$dir" == "$2"/et_* ]] || exit 1
for path in "$dir" "$dir/secrets" "$dir/.owner"; do
    mode=$(stat -c %a -- "$path")
    [[ "$mode" =~ ^[0-7]+$ ]] || exit 2
    (( (8#$mode & 8#022) == 0 )) || exit 3
done
[[ "$(stat -c %a -- "$dir")" == 700 ]] || exit 4
[[ "$(stat -c %a -- "$dir/secrets")" == 700 ]] || exit 5
[[ "$(stat -c %a -- "$dir/.owner")" == 600 ]] || exit 6
exit 0
' _rt_mode "$_ESSENTIALS_ROOT" "$modebase" || rc=$?
    unsafe_left=0
    for unsafe in 775 777 770 707 1777; do
        unsafe_rc=0
        bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[RUNTIME_BASE]="$2"
essentials_config[RUNTIME_MODE]="$3"
essentials_test_load sessionDir
' _rt_unsafe "$_ESSENTIALS_ROOT" "$modebase" "$unsafe" 2>/dev/null || unsafe_rc=$?
        [[ "$unsafe_rc" -ne 0 ]] || unsafe_left=1
    done
    left=$(find "$modebase" -mindepth 1 -maxdepth 1 -type d | wc -l)
    if [[ "$rc" -eq 0 && "$unsafe_left" -eq 0 && "$left" == 1 ]]; then
        bts_pass "default session is private and a group or other writable mode is refused"
    else
        bts_fail "session mode rc=$rc unsafe=$unsafe_left dirs=$left"
    fi
    rm -rf "$modebase"

    rc=0
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[RUNTIME_BASE]=/usr
essentials_test_load sessionDir
' _rt_foreign "$_ESSENTIALS_ROOT" 2>/dev/null || rc=$?
    if [[ "$rc" -ne 0 ]]; then
        bts_pass "non-sticky foreign base is rejected"
    else
        bts_fail "foreign base was accepted"
    fi

    rc=0
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[RUNTIME_BASE]="$2"
essentials_test_load sessionDir
' _rt_base "$_ESSENTIALS_ROOT" "$(mktemp)" 2>/dev/null || rc=$?  # mkdir File exists; cannot create base
    if [[ "$rc" -ne 0 ]]; then
        bts_pass "unwritable base fatals"
    else
        bts_fail "file-as-RUNTIME_BASE did not fatal"
    fi

    local ident start pidns owner_pid="" owner_start="" owner_ns="" statline rest mine line key value paren
    ident="$(_essentials_sessionDir_selfIdentity)"
    start="${ident%%$'\n'*}"
    statline="$(< /proc/$$/stat)"
    rest="${statline##*)}"
    read -r _state _ppid _pgrp _sess _tty _tpgid _flags _mf _cmf _mj _cmj \
        _ut _st _cut _cst _pri _nice _nth _it mine _rest <<<"$rest"
    pidns="$(stat -L -c '%i' /proc/$$/ns/pid)"
    while IFS= read -r line || [[ -n "$line" ]]; do
        key="${line%%=*}"
        value="${line#*=}"
        case "$key" in
            pid) owner_pid="$value" ;;
            starttime) owner_start="$value" ;;
            pidns) owner_ns="$value" ;;
        esac
    done <"$dir/.owner"
    paren="$(_essentials_sessionDir_starttime '12 (na)me) S 1 1 1 0 -1 0 0 0 0 0 0 0 0 0 20 0 1 0 999 extra')"
    if [[ "$start" == "$mine" && "$owner_pid" == "$$" && "$owner_start" == "$mine" && "$owner_ns" == "$pidns" && "$paren" == 999 ]]; then
        bts_pass "recorded pid and starttime are this process"
    else
        bts_fail "identity start=$start mine=$mine pid=$owner_pid ns=$owner_ns/$pidns paren=$paren"
    fi

    local sentinel="$base/sentinel-parent" other="$base/unrelated_session" reserved reserved_ok=1
    printf 'keep\n' >"$sentinel"
    mkdir -m 700 "$other"
    printf 'keep\n' >"$other/file"
    for reserved in "." ".." ".owner"; do
        rc=0
        runtime_subdirCreate "$reserved" 2>/dev/null || rc=$?
        [[ "$rc" -ne 0 ]] || reserved_ok=0
    done
    if [[ "$reserved_ok" == 1 && -f "$sentinel" && -d "$base" && -d "$other" && -f "$other/file" && -d "$dir" ]]; then
        bts_pass "reserved names are refused"
    else
        bts_fail "reserved name changed the session parent"
    fi

    runtime_purge work secrets
    local base_fd="${__RUNTIME_BASE_FD}" fd_target=""
    runtime_purgeAll
    rc=0
    runtime_getDir >/dev/null 2>&1 || rc=$?
    fd_target="$(readlink "/proc/self/fd/${base_fd}" 2>/dev/null || true)"
    if [[ "$rc" -ne 0 && ! -d "$dir" && -f "$sentinel" && -d "$other" && -f "$other/file" && -d "$base" && "$fd_target" != "$base" ]]; then
        bts_pass "purge and purgeAll leave the parent, the base fd, and other sessions"
    else
        bts_fail "purgeAll rc=$rc dir='$dir' fd='$fd_target'"
    fi
    rm -rf "$other"
    rm -f "$sentinel"
}
