#!/usr/bin/env bash
# ==================================================================================================
# BashFoundry - Bash Version tests
# ::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
# Date:          Created: 2026-09-22 | Modified: 2026-09-23
# ==================================================================================================

# shellcheck source=../testEnvironment/testEnvironment.sh
source "$(dirname "${BASH_SOURCE[0]}")/../testEnvironment/testEnvironment.sh"

suite_bashVersion() {
    local rc err major minor

    essentials_test_load bashVersion

    major="${BASH_VERSINFO[0]}"
    minor="${BASH_VERSINFO[1]}"

    rc=0
    bashVersion_check "$major" "$minor" || rc=$?
    if [[ "$rc" -eq 0 ]]; then
        bts_pass "check accepts the running major and minor"
    else
        bts_fail "check running version rc=$rc"
    fi

    rc=0
    err=${ bashVersion_check "$major" "$((minor + 1))" 2>&1; } || rc=$?
    if [[ "$rc" -eq 1 && "$err" == *"[BashVersion]"*"requires Bash ${major}.$((minor + 1))"*"found ${BASH_VERSION}"* ]]; then
        bts_pass "check rejects the next minor"
    else
        bts_fail "check next minor rc=$rc err=$(printf '%q' "$err")"
    fi

    rc=0
    err=${ bashVersion_check "$((major + 1))" 0 2>&1; } || rc=$?
    if [[ "$rc" -eq 1 && "$err" == *"[BashVersion]"*"requires Bash $((major + 1)).0"* ]]; then
        bts_pass "check rejects the next major"
    else
        bts_fail "check next major rc=$rc err=$(printf '%q' "$err")"
    fi

    if (( major > 0 )); then
        rc=0
        bashVersion_check "$((major - 1))" 99 || rc=$?
        if [[ "$rc" -eq 0 ]]; then
            bts_pass "check accepts an older major"
        else
            bts_fail "check older major rc=$rc"
        fi
    fi

    rc=0
    err=$(
        bash -c '
set -euo pipefail
source "$1/testEnvironment/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[BASHVERSION_MAJOR]=99
essentials_config[BASHVERSION_MINOR]=0
essentials_test_load bashVersion
' _bv "$_ESSENTIALS_ROOT" 2>&1
    ) || rc=$?
    if [[ "$rc" -ne 0 && "$err" == *"[BashVersion]"*"requires Bash 99.0"* ]]; then
        bts_pass "init returns failure when configured major.minor is newer"
    else
        bts_fail "init too-new rc=$rc err=$(printf '%q' "$err")"
    fi

    rc=0
    bash -c '
set -euo pipefail
source "$1/testEnvironment/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[BASHVERSION_MINOR]=99
essentials_test_load bashVersion
' _bv "$_ESSENTIALS_ROOT" 2>/dev/null || rc=$?
    if [[ "$rc" -eq 0 ]]; then
        bts_pass "unset major skips the check"
    else
        bts_fail "unset major rc=$rc"
    fi

    local older="" candidate
    for candidate in /bin/bash /usr/bin/bash; do
        [[ -x "$candidate" ]] || continue
        if "$candidate" -c '(( BASH_VERSINFO[0] < 5 || (BASH_VERSINFO[0] == 5 && BASH_VERSINFO[1] < 3) ))'; then
            older="$candidate"
            break
        fi
    done
    if [[ -z "$older" ]]; then
        bts_fail "no Bash older than 5.3 was available for the loader guard"
    else
        rc=0
        err="$("$older" -c '
source "$1/essentials.sh"
declare -A essentials_config=(
    [SCRIPTINFO_DIR]=/tmp/essentials-test
    [SCRIPTINFO_NAME]=loader
    [SCRIPTINFO_VERSION]=0
    [ROOTREEXEC_ROOT]=false
)
essentials_init
' _bf "$_ESSENTIALS_ROOT" 2>&1)" || rc=$?
        if [[ "$rc" -ne 0 && "$err" == *"[BashVersion]"*"5.3"* && "$err" != *"bad substitution"* ]]; then
            bts_pass "loader rejects Bash older than 5.3"
        else
            bts_fail "older loader rc=$rc err=$(printf '%q' "$err")"
        fi
    fi

    rc=0
    err="$(bash -c '
source "$1/testEnvironment/testEnvironment.sh"
_essentials_test_ensureConfig
source "$1/essentials.sh"
essentials_init
' _bf "$_ESSENTIALS_ROOT" 2>&1)" || rc=$?
    if [[ "$rc" -eq 0 && "$err" != *"requires Bash 5.3"* ]]; then
        bts_pass "loader accepts the running Bash"
    else
        bts_fail "loader current rc=$rc err=$(printf '%q' "$err")"
    fi
}
