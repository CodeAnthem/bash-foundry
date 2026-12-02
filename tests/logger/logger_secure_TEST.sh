#!/usr/bin/env bash
# Log root ownership, purge lock, and re-exec console-only mode.

# shellcheck source=../support/testEnvironment.sh
source "$(dirname "${BASH_SOURCE[0]}")/../support/testEnvironment.sh"

suite_logger_secure() {
    local rc root old_all="" old_compose=""

    rc=0
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
umask 022
essentials_test_load logger
[[ "$(umask)" == 0022 ]] || exit 1
root="${essentials_config[LOG_ROOT]}"
[[ "$(stat -c %a "$root")" == 700 ]] || exit 1
[[ "$(stat -c %a "$root/all.log")" == 600 ]] || exit 1
logger_scopeAppend "once" all
[[ "$(grep -c once "$root/all.log")" == 1 ]] || exit 1
logger_scopeCreate "Named" named
logger_scopeAppend "twice" named
[[ "$(grep -c twice "$root/named.log")" == 1 ]] || exit 1
[[ "$(grep -c twice "$root/all.log")" == 1 ]] || exit 1
exit 0
' _lg_umask "$_ESSENTIALS_ROOT" || rc=$?
    assert_eq "$rc" 0 "umask is restored and all.log is not doubled"

    rc=0
    root=$(mktemp -d)
    ln -s /etc/hostname "$root/evil.log"
    echo keep >"$root/linked.log"
    ln "$root/linked.log" "$root/linked.extra"
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[LOG_ROOT]="$2"
essentials_config[LOG_PURGE]=true
essentials_test_load logger
' _lg_keep "$_ESSENTIALS_ROOT" "$root" || rc=$?
    if [[ "$rc" -eq 0 && -L "$root/evil.log" && -f "$root/linked.log" ]]; then
        bts_pass "symlink and hard link are neither written nor deleted"
    else
        bts_fail "unsafe file rc=$rc"
    fi
    rm -rf "$root"

    if [[ "$EUID" -ne 0 ]]; then
        rc=0
        bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[LOG_ROOT]=/var/log
essentials_test_load logger
' _lg_foreign "$_ESSENTIALS_ROOT" 2>/dev/null || rc=$?
        assert_eq "$rc" 1 "another user's log root is refused"
    fi

    rc=0
    root=$(mktemp -d)
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[LOG_ROOT]="$2"
essentials_config[LOG_PURGE]=false
essentials_test_load logger
logger_scopeCreate "Held" held
logger_scopeAppend "stay" held
sleep 30
' _lg_hold "$_ESSENTIALS_ROOT" "$root" &
    local holder=$!
    local try
    for try in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
        if [[ -f "$root/held.log" ]]; then
            break
        fi
        sleep 0.05
    done
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[LOG_ROOT]="$2"
essentials_config[LOG_PURGE]=true
essentials_test_load logger
' _lg_purge "$_ESSENTIALS_ROOT" "$root" || rc=$?
    if [[ "$rc" -eq 0 && -f "$root/held.log" && "$(cat "$root/held.log")" == *stay* ]]; then
        bts_pass "a live log lock blocks purge"
    else
        bts_fail "purge removed a live log rc=$rc"
    fi
    kill "$holder" 2>/dev/null || true
    wait "$holder" 2>/dev/null || true
    rm -rf "$root"

    if [[ "$EUID" -ne 0 ]]; then
        rc=0
        root=$(mktemp -d)
        bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[LOG_ROOT]="$2"
essentials_config[ESSENTIALS_MODULES]="rootReexec"
essentials_config[ROOTREEXEC_ROOT]=true
source "$1/essentials.sh"
essentials_init
' _lg_reexec "$_ESSENTIALS_ROOT" "$root" 2>/dev/null || rc=$?
        if [[ "$rc" -ne 0 && ! -e "$root/.logger.lock" && ! -e "$root/all.log" ]]; then
            bts_pass "non-root re-exec does not create the log root"
        else
            bts_fail "re-exec log rc=$rc"
        fi
        rm -rf "$root"
    fi

    rc=0
    root=$(mktemp -d)
    printf 'keep\n' >"$root/notes.txt"
    printf 'keep\n' >"$root/old.log"
    chmod 644 "$root/old.log"
    printf 'bye\n' >"$root/gone.log"
    chmod 600 "$root/gone.log"
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[LOG_ROOT]="$2"
essentials_config[LOG_PURGE]=true
essentials_test_load logger
chmod 400 "$2/all.log"
logger_scopeAppend "nope" all && exit 1
[[ "$(cat "$2/all.log")" != *nope* ]] || exit 1
printf "x\n" >"$2/bad.log"
chmod 644 "$2/bad.log"
logger_scopeCreate "Bad" bad && exit 1
logger_scopeExists bad && exit 1
logger_scopeCreate "Named" named
rm -f "$2/named.log"
printf "secret\n" >"$2/secret.txt"
chmod 600 "$2/secret.txt"
ln -s secret.txt "$2/named.log"
out=$(logger_scopeRead named 2>/dev/null || true)
[[ "$out" != *secret* ]] || exit 1
exit 0
' _lg_files "$_ESSENTIALS_ROOT" "$root" 2>/dev/null || rc=$?
    if [[ "$rc" -eq 0 && -f "$root/notes.txt" && -f "$root/old.log" && ! -f "$root/gone.log" && "$(cat "$root/old.log")" == "keep" ]]; then
        bts_pass "purge keeps unrelated files and a public log, and reads do not follow a substitute"
    else
        bts_fail "file policy rc=$rc"
    fi
    rm -rf "$root"

    rc=0
    root=$(mktemp -d)
    chmod 700 "$root"
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[LOG_ROOT]="$2/missing/logs"
essentials_test_load logger
[[ -d "$2/missing/logs" ]] || exit 1
[[ "$(stat -c %a "$2/missing")" == 700 ]] || exit 1
[[ "$(stat -c %a "$2/missing/logs")" == 700 ]] || exit 1
[[ "$(stat -c %a "$2")" == 700 ]] || exit 1
exit 0
' _lg_nest "$_ESSENTIALS_ROOT" "$root" || rc=$?
    assert_eq "$rc" 0 "a missing log-root parent is created under a trusted directory"
    rm -rf "$root"

    rc=0
    root=$(mktemp -d)
    chmod 777 "$root"
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[LOG_ROOT]="$2/logs"
essentials_test_load logger
' _lg_ancestor "$_ESSENTIALS_ROOT" "$root" 2>/dev/null || rc=$?
    if [[ "$rc" -ne 0 && ! -d "$root/logs" && "$(stat -c %a "$root")" == 777 ]]; then
        bts_pass "an untrusted writable ancestor is not adopted"
    else
        bts_fail "writable ancestor rc=$rc"
    fi
    rm -rf "$root"

    rc=0
    root=$(mktemp -d)
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
umask 022
essentials_config[LOG_ROOT]="$2"
essentials_test_load logger
logger_scopeCreate "Named" named
rm -f "$2/named.log"
mkfifo "$2/named.log"
(
    logger_scopeAppend "blocked" named
) &
child=$!
sleep 1
if kill -0 "$child" 2>/dev/null; then
    kill "$child" 2>/dev/null || true
    wait "$child" 2>/dev/null || true
    exit 2
fi
wait "$child" && exit 3
[[ -p "$2/named.log" ]] || exit 4
rm -f "$2/named.log"
logger_scopeAppend "rebuilt" named && exit 5
[[ ! -e "$2/named.log" ]] || exit 6
logger_scopeCreate "Other" other
__LOGGER_SCOPE_ALL_PATH="$2/missing-all.log"
logger_scopeAppend "skipped" other && exit 7
[[ "$(grep -c skipped "$2/other.log")" == 1 ]] || exit 8
[[ "$(grep -c skipped "$2/all.log" || true)" == 0 ]] || exit 9
[[ ! -e "$2/missing-all.log" ]] || exit 10
exit 0
' _lg_open "$_ESSENTIALS_ROOT" "$root" || rc=$?
    if [[ "$rc" -eq 0 ]]; then
        bts_pass "a fifo is not opened, a missing log is not recreated, and a failed all.log stat fails the append"
    else
        bts_fail "open policy rc=$rc"
    fi
    rm -rf "$root"

    rc=0
    root=$(mktemp -d)
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[LOG_ROOT]="$2"
essentials_test_load logger
logger_scopeCreate "Named" named
printf "other-process\n" >"$2/held-by-other"
chmod 600 "$2/held-by-other"
mv -f -- "$2/held-by-other" "$2/named.log"
out=$(logger_scopeRead named 2>/dev/null) && exit 1
[[ -z "$out" ]] || exit 2
[[ "$(cat "$2/named.log")" == "other-process" ]] || exit 3
logger_scopeAppend "appended" named && exit 4
[[ "$(cat "$2/named.log")" == "other-process" ]] || exit 5
[[ -f "$2/named.log" && ! -e "$2/held-by-other" ]] || exit 6
logger_scopeAppend "still" all
[[ "$(grep -c still "$2/all.log")" == 1 ]] || exit 7
exit 0
' _lg_repl "$_ESSENTIALS_ROOT" "$root" || rc=$?
    if [[ "$rc" -eq 0 ]]; then
        bts_pass "a replaced log is neither read, appended, nor deleted"
    else
        bts_fail "replacement rc=$rc"
    fi
    rm -rf "$root"

    rc=0
    root=$(mktemp -d)
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[LOG_ROOT]="$2"
essentials_config[LOG_PURGE]=true
essentials_test_load logger
logger_scopeAppend "first" all
[[ -f "$2/all.log" && -f "$2/compose.log" ]] || exit 1
exit 0
' _lg_purge1 "$_ESSENTIALS_ROOT" "$root" || rc=$?
    [[ "$rc" -eq 0 ]] || bts_fail "first purge logger rc=$rc"
    if [[ "$rc" -eq 0 ]]; then
        exec {pin_all}<"$root/all.log"
        exec {pin_compose}<"$root/compose.log"
        old_all="$(stat -L -c '%i' -- "/proc/self/fd/${pin_all}")"
        old_compose="$(stat -L -c '%i' -- "/proc/self/fd/${pin_compose}")"
        rc=0
        bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[LOG_ROOT]="$2"
essentials_config[LOG_PURGE]=true
essentials_test_load logger
logger_scopeAppend "second" all
[[ "$(grep -c second "$2/all.log")" == 1 ]] || exit 1
[[ "$(grep -c first "$2/all.log" || true)" == 0 ]] || exit 2
[[ -f "$2/compose.log" ]] || exit 3
[[ "$(stat -c %i "$2/all.log")" != "$3" ]] || exit 4
[[ "$(stat -c %i "$2/compose.log")" != "$4" ]] || exit 5
exit 0
' _lg_purge2 "$_ESSENTIALS_ROOT" "$root" "$old_all" "$old_compose" || rc=$?
        exec {pin_all}<&-
        exec {pin_compose}<&-
        if [[ "$rc" -eq 0 ]]; then
            bts_pass "a second purge creates all.log and compose.log with new inodes"
        else
            bts_fail "second purge rc=$rc"
        fi
    fi
    rm -rf "$root"

    _essentials_test_ensureInit
    if ! _essentials_dir_trusted 65534 1777; then
        bts_pass "a sticky directory owned by an untrusted user is refused"
    else
        bts_fail "foreign sticky mode was trusted"
    fi

    rc=0
    root=$(mktemp -d)
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[LOG_ROOT]="$2"
essentials_config[LOG_PURGE]=true
essentials_test_load logger
sleep 1
' _lg_a "$_ESSENTIALS_ROOT" "$root" &
    local one=$!
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[LOG_ROOT]="$2"
essentials_config[LOG_PURGE]=true
essentials_test_load logger
sleep 1
' _lg_b "$_ESSENTIALS_ROOT" "$root" &
    local two=$!
    wait "$one" || rc=$?
    wait "$two" || rc=$?
    if [[ "$rc" -eq 0 && "$(stat -c %a "$root")" == 700 && "$(stat -c %a "$root/all.log")" == 600 ]]; then
        bts_pass "concurrent init and purge leave a private log root"
    else
        bts_fail "concurrent logger rc=$rc"
    fi
    rm -rf "$root"
}
