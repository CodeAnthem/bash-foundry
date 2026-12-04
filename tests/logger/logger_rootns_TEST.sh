#!/usr/bin/env bash
# Root-owned sticky base and a missing nested log root, inside a disposable mount namespace.

# shellcheck source=../support/testEnvironment.sh
source "$(dirname "${BASH_SOURCE[0]}")/../support/testEnvironment.sh"

suite_logger_rootns() {
    local rc stage stage_parent repo
    if ! unshare --user --map-root-user --mount true 2>/dev/null; then
        bts_fail "user namespace unavailable; root sticky base was not tested"
        return 0
    fi

    # The private tmpfs hides the checkout when it lives under /tmp. Stage the
    # sources outside /tmp and remove that directory after the namespace exits.
    stage_parent=/var/tmp
    if [[ ! -d "$stage_parent" || ! -w "$stage_parent" ]]; then
        stage_parent="${HOME:?}"
    fi
    stage="$(mktemp -d -- "${stage_parent}/bf-rootns.XXXXXX")"
    repo="$(cd "$(dirname "$_ESSENTIALS_ROOT")" && pwd -P)"
    if ! cp -a -- "$repo/src" "$repo/tests" "$stage/"; then
        rm -rf -- "$stage"
        bts_fail "could not stage sources outside /tmp"
        return 0
    fi

    rc=0
    unshare --user --map-root-user --mount "$BASH" -c '
set -euo pipefail
mount -t tmpfs -o mode=1777 tmpfs /tmp
mkdir -m 700 /tmp/bf-rootns-work
export BTS_WORK=/tmp/bf-rootns-work
mkdir -m 1777 /tmp/sticky
mkdir -m 777 /tmp/open
[[ "$(id -u)" == 0 ]] || exit 1
[[ "$(stat -c "%u %a" /tmp)" == "0 1777" ]] || exit 1
[[ -f "$1/essentials.sh" && -f "$1/../tests/support/testEnvironment.sh" ]] || exit 11
# A separate process: a second init in this shell would fail on the latch.
"$BASH" -c "
set -euo pipefail
source \"\$1/../tests/support/testEnvironment.sh\"
_essentials_test_ensureConfig
essentials_config[LOG_ROOT]=/tmp/open/logs
source \"\$1/essentials.sh\"
essentials_init
" _ancestor "$1" 2>/dev/null && exit 9
[[ ! -e /tmp/open/logs && "$(stat -c %a /tmp/open)" == 777 ]] || exit 10
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
unset TMPDIR
essentials_config[ESSENTIALS_MODULES]=sessionDir
essentials_config[RUNTIME_BASE]=/tmp/sticky
essentials_config[LOG_ROOT]=/tmp/nds/logs
essentials_config[LOG_PURGE]=true
essentials_config[RUNTIME_PURGE_STALE]=false
source "$1/essentials.sh"
essentials_init
[[ -d /tmp/nds/logs ]] || exit 2
[[ "$(stat -c %a /tmp/nds)" == 700 ]] || exit 3
[[ "$(stat -c %a /tmp/nds/logs)" == 700 ]] || exit 4
[[ "$(stat -c %u /tmp/nds/logs)" == 0 ]] || exit 5
[[ "$(stat -c "%a" /tmp)" == 1777 ]] || exit 6
[[ "$(stat -c "%a" /tmp/sticky)" == 1777 ]] || exit 7
dir=$(runtime_getDir)
[[ "$dir" == /tmp/sticky/et_* && -d "$dir" ]] || exit 8
exit 0
' _rootns "$stage/src" || rc=$?
    rm -rf -- "$stage"
    if [[ "$rc" -eq 0 ]]; then
        bts_pass "root sticky /tmp accepts a session and creates a missing log root"
    else
        bts_fail "root namespace rc=$rc"
    fi
}
