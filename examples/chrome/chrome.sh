#!/usr/bin/env bash
# Standalone chrome example. A non-tty run does not open the frame.
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=../../src/essentials.sh
source "${root}/src/essentials.sh"
# shellcheck disable=SC2034
declare -A essentials_config=(
    [SCRIPTINFO_DIR]="${root}"
    [SCRIPTINFO_NAME]="chrome-example"
    [SCRIPTINFO_VERSION]="0.2.0"
    [ESSENTIALS_MODULES]="chrome"
    [ROOTREEXEC_ROOT]=false
    [TRAP_PRESETS]=false
)
essentials_init
if [[ -t 1 ]]; then
    chrome_begin
    chrome_end
else
    declare -F chrome_begin >/dev/null
fi
