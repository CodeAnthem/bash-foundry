#!/usr/bin/env bash
# ==================================================================================================
# BashFoundry - Root Reexec tests
# ::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
# Date:          Created: 2026-09-17 | Modified: 2026-09-20
# ==================================================================================================

# shellcheck source=../support/testEnvironment.sh
source "$(dirname "${BASH_SOURCE[0]}")/../support/testEnvironment.sh"

suite_rootReexec() {
    local rc
    local -a preserve_vars=()

    essentials_test_load rootReexec

    if _essentials_init_isDone rootReexec; then
        bts_pass "ROOTREEXEC_ROOT=false loads without exec"
    else
        bts_fail "rootReexec init was not marked"
    fi

    ROOTREEXEC_TEST_KEEP=one
    export ROOTREEXEC_TEST_KEEP
    preserve_vars=()
    _essentials_rootReexec_collectEnv preserve_vars "ROOTREEXEC_TEST_" ""
    if [[ "${preserve_vars[*]}" == "ROOTREEXEC_TEST_KEEP=one" ]]; then
        bts_pass "collectEnv keeps prefix matches"
    else
        bts_fail "prefix collect was '${preserve_vars[*]}'"
    fi

    KEEP_NAMED=two
    preserve_vars=()
    _essentials_rootReexec_collectEnv preserve_vars "" "KEEP_NAMED"
    if [[ "${preserve_vars[*]}" == "KEEP_NAMED=two" ]]; then
        bts_pass "collectEnv keeps named vars"
    else
        bts_fail "named collect was '${preserve_vars[*]}'"
    fi
    unset KEEP_NAMED ROOTREEXEC_TEST_KEEP

    rc=0
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_test_load rootReexec
preserve_vars=()
_essentials_rootReexec_collectEnv preserve_vars "" -- "-u"
' _rr_bad "$_ESSENTIALS_ROOT" 2>/dev/null || rc=$?
    if [[ "$rc" -ne 0 ]]; then
        bts_pass "a preserved name that is not an identifier is refused"
    else
        bts_fail "invalid preserved name was accepted"
    fi

    rc=0
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[ROOTREEXEC_ROOT]=true
essentials_test_load rootReexec
' _rr_missing "$_ESSENTIALS_ROOT" 2>/dev/null || rc=$?  # RootReexec: ROOTREEXEC_SCRIPT is required…
    if [[ $EUID -eq 0 ]]; then
        if [[ "$rc" -eq 0 ]]; then
            bts_pass "already root does not require ROOTREEXEC_SCRIPT"
        else
            bts_fail "already root missing ROOTREEXEC_SCRIPT rc=$rc"
        fi
    elif [[ "$rc" -ne 0 ]]; then
        bts_pass "ROOTREEXEC_ROOT=true without ROOTREEXEC_SCRIPT exits"
    else
        bts_fail "missing ROOTREEXEC_SCRIPT did not exit"
    fi

    if [[ "$EUID" -ne 0 ]]; then
        local fake err mark
        fake=$(mktemp -d)
        mark="${fake}/mark"
        printf '#!/bin/bash\nexit 0\n' >"${fake}/sudo"
        # The announcement test passes the mark path as the first sudo argument via the script below.
        chmod +x "${fake}/sudo"
        err=$(PATH="${fake}:$PATH" bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
umask 022
essentials_config[ESSENTIALS_MODULES]="rootReexec"
essentials_config[ROOTREEXEC_ROOT]=true
essentials_config[ROOTREEXEC_SCRIPT]="/bin/true"
essentials_config[LOG_STDERRLEVEL]=fatal
source "$1/essentials.sh"
essentials_init
' _rr_err "$_ESSENTIALS_ROOT" 2>&1 >/dev/null || true)
        if [[ "$err" == *"Root required — re-running via sudo."* ]]; then
            bts_pass "the pre-sudo announcement is on stderr"
        else
            bts_fail "announcement stderr=$(printf '%q' "$err")"
        fi
        rm -rf "$fake"
    fi
}
