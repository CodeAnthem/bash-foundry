#!/usr/bin/env bash
# Reproduction. Multiline interrupt calls exit 130 and skips exit hooks.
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

multiline_on_clean() {
    printf 'clean\n' >"${mark}/clean"
}
multiline_on_int() {
    trapRequestExit 130 || true
    printf 'int\n' >"${mark}/int"
}
eventRegister exitClean multiline_on_clean 90
trapRegister INT multiline_on_int 10
prompt --type multiline --end END --message "Notes" --allow-empty || true
rm -rf -- "$logs"
