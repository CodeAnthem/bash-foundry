#!/usr/bin/env bash
# Log root ownership, purge lock, and re-exec console-only mode.

# shellcheck source=../support/testEnvironment.sh
source "$(dirname "${BASH_SOURCE[0]}")/../support/testEnvironment.sh"

suite_logger_secure() {
    local rc root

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
}
