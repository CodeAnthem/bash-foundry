#!/usr/bin/env bash
# Standalone prompt example. A non-tty run does not read a key.
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=../../src/essentials.sh
source "${root}/src/essentials.sh"
# shellcheck disable=SC2034
declare -A essentials_config=(
    [SCRIPTINFO_DIR]="${root}"
    [SCRIPTINFO_NAME]="prompt-example"
    [SCRIPTINFO_VERSION]="0.2.0"
    [ESSENTIALS_MODULES]="prompt"
    [ROOTREEXEC_ROOT]=false
    [UI_NO_PAUSE]=true
)
essentials_init
if [[ -t 0 ]]; then
    prompt "Continue?" || true
else
    declare -F prompt >/dev/null
fi
