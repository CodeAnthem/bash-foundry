#!/usr/bin/env bash
# Multiline interrupt. Status 130 runs exit and exitError, then restores the terminal.
set -euo pipefail

if [[ ! -t 0 ]]; then
    printf 'multiline interrupt needs a terminal\n'
    exit 0
fi

here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd -- "${here}/../.." && pwd)"
mark="${MULTILINE_MARK:?}"
logs="$(mktemp -d)"
mkdir -p -- "$mark"

# shellcheck disable=SC2034
declare -A essentials_config=(
    [ESSENTIALS_MODULES]="prompt"
    [SCRIPTINFO_DIR]="$here"
    [SCRIPTINFO_NAME]="multiline-interrupt"
    [SCRIPTINFO_VERSION]="0.1.0"
    [LOG_ROOT]="$logs"
    [LOG_COLOR]=false
    [ROOTREEXEC_ROOT]=false
    [TRAP_PRESETS]=true
    [UI_MODE]=plain
)
# shellcheck source=../../src/essentials.sh
source "${root}/src/essentials.sh"
essentials_init || exit 1

multiline_count() {
    printf '1\n' >>"${mark}/$1"
}
multiline_on_exit() { multiline_count exit; }
multiline_on_error() { multiline_count exitError; }
multiline_on_int() {
    trapRequestExit 130 || true
    multiline_count int
}
tty_guardEnable
eventRegister exit multiline_on_exit 80
eventRegister exitError multiline_on_error 80
trapRegister INT multiline_on_int 10
prompt --type multiline --end END --message "Notes" --allow-empty || true
rm -rf -- "$logs"
