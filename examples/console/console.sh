#!/usr/bin/env bash
# Standalone console example. Does not load another product.
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=../../src/essentials.sh
source "${root}/src/essentials.sh"
# shellcheck disable=SC2034
declare -A essentials_config=(
    [SCRIPTINFO_DIR]="${root}"
    [SCRIPTINFO_NAME]="console-example"
    [SCRIPTINFO_VERSION]="0.2.0"
    [ESSENTIALS_MODULES]="console"
    [ROOTREEXEC_ROOT]=false
)
essentials_init
console_writeErr "example"
