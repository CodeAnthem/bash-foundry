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
ns=$(stat -c %i /proc/self/ns/pid)
dead="${base}/et_20200101_000000_1_abcdef01"
keep_boot="${base}/et_20200101_000000_999999_abcdef02"
keep_ns="${base}/et_20200101_000000_1_abcdef03"
keep_link="${base}/et_20200101_000000_1_abcdef04"
keep_old="${base}/et_stale_0"
mkdir -m 700 "$dead" "$keep_boot" "$keep_ns"
ln -s "$dead" "$keep_link"
printf "pid=1\nstarttime=1\nboot_id=other-boot\npidns=%s\nstate=verified\n" "$ns" >"$dead/.owner"
chmod 600 "$dead/.owner"
printf "pid=999999\nstarttime=1\nboot_id=%s\npidns=%s\nstate=verified\n" "$boot" "$ns" >"$keep_boot/.owner"
chmod 600 "$keep_boot/.owner"
printf "pid=1\nstarttime=1\nboot_id=%s\npidns=1\nstate=verified\n" "$boot" >"$keep_ns/.owner"
chmod 600 "$keep_ns/.owner"
hard="${base}/et_20200101_000000_1_abcdef05"
mkdir -m 700 "$hard"
printf "pid=1\nstarttime=1\nboot_id=other-boot\npidns=%s\nstate=verified\n" "$ns" >"$hard/.owner"
chmod 600 "$hard/.owner"
ln "$hard/.owner" "$hard/.owner.extra"
unv="${base}/et_20200101_000000_1_abcdef06"
mkdir -m 700 "$unv"
printf "pid=1\nstarttime=1\nboot_id=other-boot\npidns=%s\nstate=unverified\n" "$ns" >"$unv/.owner"
chmod 600 "$unv/.owner"
held="${base}/et_20200101_000000_1_abcdef07"
mkdir -m 700 "$held"
printf "pid=1\nstarttime=1\nboot_id=other-boot\npidns=%s\nstate=verified\n" "$ns" >"$held/.owner"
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
kill "$holder" 2>/dev/null || true
runtime_purgeAll
[[ -d "${essentials_config[LOG_ROOT]}" ]] || exit 11
exit 0
' _rt_stale "$_ESSENTIALS_ROOT" || rc=$?
    if [[ "$rc" -eq 0 ]]; then
        bts_pass "stale purge deletes only a proven other-boot session"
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

    runtime_purgeAll
    rc=0
    runtime_getDir >/dev/null 2>&1 || rc=$?  # Root directory is not initialized
    if [[ "$rc" -ne 0 && ! -d "$dir" ]]; then
        bts_pass "purgeAll removes root"
    else
        bts_fail "purgeAll rc=$rc dir still at '$dir'"
    fi
}
