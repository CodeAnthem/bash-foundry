#!/usr/bin/env bash
# Loader selection, closure, and failure latch.

# shellcheck source=../support/testEnvironment.sh
source "$(dirname "${BASH_SOURCE[0]}")/../support/testEnvironment.sh"

_loader_run() {
    local modules="$1"
    local check="$2"
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
if [[ "$2" != UNSET ]]; then
    essentials_config[ESSENTIALS_MODULES]="$2"
fi
source "$1/essentials.sh"
essentials_init
eval "$3"
' _loader "$_ESSENTIALS_ROOT" "$modules" "$check"
}

suite_loader() {
    local rc

    rc=0
    _loader_run UNSET 'declare -F runtime_getDir >/dev/null && declare -F taskStart >/dev/null && declare -F prompt >/dev/null' || rc=$?
    assert_eq "$rc" 0 "unset module list loads the full runtime"

    rc=0
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[ESSENTIALS_MODULES]=""
source "$1/essentials.sh"
essentials_init
declare -F logger_scopeCreate >/dev/null || exit 1
if declare -F runtime_getDir >/dev/null; then exit 1; fi
if declare -F trapRegister >/dev/null; then exit 1; fi
if declare -F tty_restore >/dev/null; then exit 1; fi
if declare -F chrome_begin >/dev/null; then exit 1; fi
if declare -F taskStart >/dev/null; then exit 1; fi
if declare -F prompt >/dev/null; then exit 1; fi
[[ -z "$(trap -p TSTP)" && -z "$(trap -p EXIT)" ]] || exit 1
exit 0
' _empty "$_ESSENTIALS_ROOT" || rc=$?
    assert_eq "$rc" 0 "empty module list loads only the logger"

    rc=0
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[ESSENTIALS_MODULES]="console"
source "$1/essentials.sh"
essentials_init
declare -F taskStart >/dev/null || exit 1
declare -F trapRegister >/dev/null || exit 1
declare -F eventRun >/dev/null || exit 1
if declare -F chrome_begin >/dev/null; then exit 1; fi
if declare -F prompt >/dev/null; then exit 1; fi
exit 0
' _console "$_ESSENTIALS_ROOT" || rc=$?
    assert_eq "$rc" 0 "console loads task and the trap bridge"

    rc=0
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[ESSENTIALS_MODULES]="prompt"
source "$1/essentials.sh"
essentials_init
declare -F ui_h >/dev/null || exit 1
declare -F tty_restore >/dev/null || exit 1
if declare -F runtime_getDir >/dev/null; then exit 1; fi
exit 0
' _prompt "$_ESSENTIALS_ROOT" || rc=$?
    assert_eq "$rc" 0 "prompt loads ui and tty, not the session directory"

    rc=0
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[ESSENTIALS_MODULES]="chrome"
source "$1/essentials.sh"
essentials_init
declare -F ui_h >/dev/null || exit 1
declare -F progress_begin >/dev/null || exit 1
declare -F tty_restore >/dev/null || exit 1
' _chrome "$_ESSENTIALS_ROOT" || rc=$?
    assert_eq "$rc" 0 "chrome loads ui, progress, and tty"

    rc=0
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[ESSENTIALS_MODULES]="nope"
source "$1/essentials.sh"
essentials_init && exit 3
declare -F logger_scopeCreate >/dev/null && exit 2
exit 1
' _nope "$_ESSENTIALS_ROOT" 2>/dev/null || rc=$?
    assert_eq "$rc" 1 "unknown module fails before any feature is sourced"

    rc=0
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[ESSENTIALS_MODULES]="bashVersion"
source "$1/essentials.sh"
essentials_init
' _gate "$_ESSENTIALS_ROOT" 2>/dev/null || rc=$?
    assert_eq "$rc" 1 "bashVersion is not a module name"

    rc=0
    left=$(bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[ESSENTIALS_MODULES]="prompt ui"
source "$1/essentials.sh"
essentials_init
declare -F | LC_ALL=C sort
' _left "$_ESSENTIALS_ROOT") || rc=$?
    right=$(bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[ESSENTIALS_MODULES]="ui prompt"
source "$1/essentials.sh"
essentials_init
declare -F | LC_ALL=C sort
' _right "$_ESSENTIALS_ROOT") || rc=$?
    assert_eq "$rc" 0 "equivalent lists both initialise"
    assert_eq "$left" "$right" "prompt ui and ui prompt are one closure"

    rc=0
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[ESSENTIALS_MODULES]="logger"
source "$1/essentials.sh"
essentials_init
essentials_init
' _repeat "$_ESSENTIALS_ROOT" || rc=$?
    assert_eq "$rc" 0 "the same closure and config initialises once"

    rc=0
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[ESSENTIALS_MODULES]=""
source "$1/essentials.sh"
essentials_init
first="${essentials_config[LOG_ROOT]}"
essentials_config[LOG_ROOT]="/tmp/other-root"
essentials_init && exit 1
logger_scopeCreate "still" "still" || exit 1
[[ -f "${first}/still.log" ]] || exit 1
[[ ! -e /tmp/other-root ]] || exit 1
exit 0
' _changed "$_ESSENTIALS_ROOT" 2>/dev/null || rc=$?
    assert_eq "$rc" 0 "a changed config does not reinitialise"

    rc=0
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
unset "essentials_config[SCRIPTINFO_VERSION]"
essentials_config[ESSENTIALS_MODULES]="scriptInfo"
source "$1/essentials.sh"
essentials_init && exit 1
essentials_config[SCRIPTINFO_VERSION]=0.0.1
essentials_init && exit 1
exit 0
' _latch "$_ESSENTIALS_ROOT" 2>/dev/null || rc=$?
    assert_eq "$rc" 0 "a failed init is not a later success"

    rc=0
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[ESSENTIALS_MODULES]="progress"
source "$1/essentials.sh"
essentials_init
progress_begin 3 label
progress_end
exit 0
' _progress "$_ESSENTIALS_ROOT" 2>/dev/null || rc=$?
    assert_eq "$rc" 0 "progress runs without ui under strict options"

    rc=0
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
cd "$2"
: > ui
essentials_config[ESSENTIALS_MODULES]="*"
source "$1/essentials.sh"
essentials_init && exit 1
declare -F ui_h >/dev/null 2>&1 && exit 1
exit 0
' _glob "$_ESSENTIALS_ROOT" "$(mktemp -d)" 2>/dev/null || rc=$?
    assert_eq "$rc" 0 "a wildcard module list does not expand"

    rc=0
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
IFS=u
essentials_config[ESSENTIALS_MODULES]="prompt ui"
source "$1/essentials.sh"
essentials_init
essentials_config[ESSENTIALS_MODULES]="ui prompt"
essentials_init
essentials_config[LOG_ROOT]="${essentials_config[LOG_ROOT]}-other"
essentials_init && exit 1
exit 0
' _same "$_ESSENTIALS_ROOT" 2>/dev/null || rc=$?
    assert_eq "$rc" 0 "the same shell accepts an equivalent module list and rejects a config change"
}
