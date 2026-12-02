#!/usr/bin/env bash
# Standalone UI example. Does not load another product.
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=../../src/essentials.sh
source "${root}/src/essentials.sh"
# shellcheck disable=SC2034
declare -A essentials_config=(
    [SCRIPTINFO_DIR]="${root}"
    [SCRIPTINFO_NAME]="ui-example"
    [SCRIPTINFO_VERSION]="0.1.0"
    [ESSENTIALS_MODULES]="ui"
    [ROOTREEXEC_ROOT]=false
    [UI_MODE]=plain
    [UI_NO_CLEAR]=true
)
essentials_init
ui_h "Example"
