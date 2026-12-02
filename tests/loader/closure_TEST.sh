#!/usr/bin/env bash
# Each selectable module's public call on its minimal closure.

# shellcheck source=../support/testEnvironment.sh
source "$(dirname "${BASH_SOURCE[0]}")/../support/testEnvironment.sh"

_closure_ok() {
    local modules="$1" body="$2"
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[ESSENTIALS_MODULES]="$2"
source "$1/essentials.sh"
essentials_init
eval "$3"
' _closure "$_ESSENTIALS_ROOT" "$modules" "$body"
}

suite_closure() {
    local rc=0
    _closure_ok rootReexec '[[ "${essentials_config[ROOTREEXEC_ROOT]}" == false ]]' || rc=$?
    assert_eq "$rc" 0 "rootReexec with the flag off"

    rc=0
    _closure_ok importer 'd=$(mktemp -d); import_dir "$d"; rm -rf "$d"' || rc=$?
    assert_eq "$rc" 0 "import_dir of an empty directory"

    rc=0
    _closure_ok eventBus 'eventCreate sample; hit() { return 0; }; eventRegister sample hit; eventRun sample' || rc=$?
    assert_eq "$rc" 0 "eventCreate, register, and run"

    rc=0
    _closure_ok trapBridge 'keep() { return 0; }; trapRegister INT keep; [[ -n "$(trap -p INT)" ]]' || rc=$?
    assert_eq "$rc" 0 "trapRegister INT"

    rc=0
    _closure_ok scriptInfo '[[ "$(scriptInfo_get_name)" == "Essentials Test" ]]' || rc=$?
    assert_eq "$rc" 0 "scriptInfo getter"

    rc=0
    _closure_ok ttyHandler '[[ -z "$(trap -p TSTP)" ]]' || rc=$?
    assert_eq "$rc" 0 "tty init leaves TSTP empty"

    rc=0
    _closure_ok sessionDir '[[ -d "$(runtime_getDir)" ]]' || rc=$?
    assert_eq "$rc" 0 "runtime_getDir"

    rc=0
    _closure_ok ui 'ui_h Example >/dev/null 2>&1' || rc=$?
    assert_eq "$rc" 0 "ui heading"

    rc=0
    _closure_ok chrome 'if chrome_isOn; then exit 1; fi' || rc=$?
    assert_eq "$rc" 0 "chrome_isOn before chrome_begin"

    rc=0
    _closure_ok console 'console_writeErr example >/dev/null 2>&1' || rc=$?
    assert_eq "$rc" 0 "console_writeErr"

    rc=0
    _closure_ok prompt 'declare -F prompt >/dev/null' || rc=$?
    assert_eq "$rc" 0 "prompt is defined and does not read a key"
}
