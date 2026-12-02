#!/usr/bin/env bash
# Deferred termination and preset-independent terminal restore.

# shellcheck source=../support/testEnvironment.sh
source "$(dirname "${BASH_SOURCE[0]}")/../support/testEnvironment.sh"

suite_trap_exit() {
    local rc out

    rc=0
    out=$(mktemp)
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[ESSENTIALS_MODULES]="trapBridge"
essentials_config[TRAP_PRESETS]=true
source "$1/essentials.sh"
marker=$2
trap "printf PREV >> \"$marker\"" INT
essentials_init
one() { printf "1" >> "$marker"; return 0; }
mid() { printf "5" >> "$marker"; trapRequestExit 130; return 1; }
late() { printf "90" >> "$marker"; return 0; }
errhook() { printf "ERR" >> "$marker"; return 0; }
trapRegister INT one 1
trapRegister INT mid 5
trapRegister INT late 90
eventRegister exitError errhook
kill -INT $$
' _tx "$_ESSENTIALS_ROOT" "$out" 2>/dev/null || rc=$?
    if [[ "$rc" -eq 130 && "$(cat "$out")" == "15PREVERR" ]]; then
        bts_pass "failed hook keeps exit 130 and runs the previous handler"
    else
        bts_fail "deferred exit rc=$rc out=$(printf '%q' "$(cat "$out")")"
    fi
    rm -f "$out"

    rc=0
    out=$(mktemp)
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[ESSENTIALS_MODULES]="trapBridge"
essentials_config[TRAP_PRESETS]=false
source "$1/essentials.sh"
marker=$2
trap "printf PREV >> \"$marker\"" EXIT
essentials_init
keep() { return 0; }
trapRegister EXIT keep 50
exit 0
' _tx_prev "$_ESSENTIALS_ROOT" "$out" 2>/dev/null || rc=$?
    if [[ "$rc" -eq 0 && "$(cat "$out")" == PREV ]]; then
        bts_pass "the previous EXIT handler still runs"
    else
        bts_fail "previous EXIT rc=$rc out=$(printf '%q' "$(cat "$out")")"
    fi
    rm -f "$out"

    rc=0
    out=$(mktemp)
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[ESSENTIALS_MODULES]="trapBridge"
source "$1/essentials.sh"
essentials_init
marker=$2
one() { printf "1" >> "$marker"; trapRequestExit 130; eventStop; return 0; }
late() { printf "90" >> "$marker"; return 0; }
trapRegister INT one 1
trapRegister INT late 90
kill -INT $$
' _tx_stop "$_ESSENTIALS_ROOT" "$out" 2>/dev/null || rc=$?
    if [[ "$rc" -eq 130 && "$(cat "$out")" == 1 ]]; then
        bts_pass "eventStop skips later hooks and keeps the exit status"
    else
        bts_fail "eventStop rc=$rc out=$(printf '%q' "$(cat "$out")")"
    fi
    rm -f "$out"

    if ! command -v python3 >/dev/null; then
        bts_fail "python3 is required for the PTY restore test"
        return 0
    fi
    rc=0
    out=$(mktemp)
    python3 - "$out" "$_ESSENTIALS_ROOT" << 'PY' || rc=$?
import os, pty, subprocess, sys
marker, root = sys.argv[1], sys.argv[2]
script = r'''
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[ESSENTIALS_MODULES]="ttyHandler"
essentials_config[TRAP_PRESETS]=false
source "$1/essentials.sh"
essentials_init
tty_path=$(tty)
before=$(stty -g)
printf "%s\n%s\n" "$tty_path" "$before" > "$2"
tty_guardEnable
snap=$__TTY_STTY
stty -echo </dev/tty
tty_guardEnable
[[ "$__TTY_STTY" == "$snap" ]] || exit 2
tty_restore
trapRegister() { return 1; }
changed=$(stty -g)
if tty_guardEnable; then exit 3; fi
after=$(stty -g)
[[ "$changed" == "$after" ]] || exit 4
exit 0
'''
pid, master = pty.fork()
if pid == 0:
    os.execvp("bash", ["bash", "-c", script, "_pty", root, marker])
_, status = os.waitpid(pid, 0)
code = os.waitstatus_to_exitcode(status)
lines = open(marker, encoding="utf-8").read().splitlines()
restored = subprocess.check_output(["stty", "-g", "-F", lines[0]], text=True).strip()
os.close(master)
if code != 0:
    sys.exit(code)
if restored != lines[1]:
    sys.exit(5)
PY
    if [[ "$rc" -eq 0 ]]; then
        bts_pass "presets off: guard restores the terminal and a failed register does not change it"
    else
        bts_fail "PTY restore rc=$rc"
    fi
    rm -f "$out"

    rc=0
    python3 - "$_ESSENTIALS_ROOT" << 'PY' || rc=$?
import os, pty, select, sys
root = sys.argv[1]
script = r'''
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[ESSENTIALS_MODULES]=chrome
essentials_config[TRAP_PRESETS]=false
source "$1/essentials.sh"
essentials_init
chrome_begin || exit 2
exit 0
'''
pid, master = pty.fork()
if pid == 0:
    os.execvp("bash", ["bash", "-c", script, "_chrome", root])
buf = b""
while True:
    ready, _, _ = select.select([master], [], [], 0.5)
    if ready:
        try:
            chunk = os.read(master, 4096)
        except OSError:
            break
        if not chunk:
            break
        buf += chunk
    done, status = os.waitpid(pid, os.WNOHANG)
    if done:
        code = os.waitstatus_to_exitcode(status)
        os.close(master)
        if code != 0 or b"1049l" not in buf:
            sys.exit(code or 6)
        sys.exit(0)
PY
    if [[ "$rc" -eq 0 ]]; then
        bts_pass "presets off: chrome_begin leaves the alt screen on exit"
    else
        bts_fail "chrome PTY rc=$rc"
    fi

    rc=0
    out=$(mktemp)
    err=$(bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[ESSENTIALS_MODULES]="trapBridge"
source "$1/essentials.sh"
essentials_init
marker=$2
hook() {
    trapRequestExit "" && printf "empty " >>"$marker"
    trapRequestExit -1 && printf "neg " >>"$marker"
    trapRequestExit 256 && printf "high " >>"$marker"
    trapRequestExit 18446744073709551616 && printf "wrap " >>"$marker"
    trapRequestExit 08 || printf "octal-rejected " >>"$marker"
    printf "stored=%s" "$__TH_EXIT_STATUS" >>"$marker"
    return 0
}
trapRegister INT hook
kill -INT $$
' _tx_status "$_ESSENTIALS_ROOT" "$out" 2>&1 >/dev/null) || rc=$?
    if [[ "$rc" -eq 8 && "$(cat "$out")" == "stored=8" && "$err" != *octal* && "$err" != *"too great"* ]]; then
        bts_pass "trapRequestExit accepts only a decimal status in 0..255"
    else
        bts_fail "status rc=$rc out=$(cat "$out") err=$(printf '%q' "$err")"
    fi
    rm -f "$out"

    rc=0
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[ESSENTIALS_MODULES]="trapBridge"
source "$1/essentials.sh"
essentials_init
hook() { trapRequestExit 0; trapRequestExit 255; return 0; }
trapRegister INT hook
kill -INT $$
' _tx_zero "$_ESSENTIALS_ROOT" 2>/dev/null || rc=$?
    assert_eq "$rc" 0 "the first status wins, including 0"

    rc=0
    bash -c '
set -euo pipefail
source "$1/../tests/support/testEnvironment.sh"
_essentials_test_ensureConfig
essentials_config[ESSENTIALS_MODULES]="trapBridge"
source "$1/essentials.sh"
essentials_init
hook() { trapRequestExit 255; return 0; }
trapRegister INT hook
kill -INT $$
' _tx_255 "$_ESSENTIALS_ROOT" 2>/dev/null || rc=$?
    assert_eq "$rc" 255 "status 255 is accepted"
}
