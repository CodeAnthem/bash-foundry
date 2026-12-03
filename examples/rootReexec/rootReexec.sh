#!/usr/bin/env bash
# Focused root re-exec. A backup of synthetic notes does not need root.
set -euo pipefail

here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd -- "${here}/../.." && pwd)"
logs="$(mktemp -d)"
trap 'rm -rf -- "$logs"' EXIT
enable=false
[[ "${1:-}" == --enable ]] && enable=true

# shellcheck disable=SC2034
declare -A essentials_config=(
    [ESSENTIALS_MODULES]="rootReexec"
    [SCRIPTINFO_DIR]="$here"
    [SCRIPTINFO_NAME]="root-reexec"
    [SCRIPTINFO_VERSION]="0.1.0"
    [LOG_ROOT]="$logs"
    [LOG_COLOR]=false
    [ROOTREEXEC_ROOT]="$enable"
    [ROOTREEXEC_SCRIPT]="$0"
    [ROOTREEXEC_PURPOSE]="a keepsake volume"
)
# shellcheck source=../../src/essentials.sh
source "${root}/src/essentials.sh"
# The re-exec repeats these arguments. Without them the root process drops --enable.
essentials_init "$@" || exit 1

if [[ "$enable" == true && "$(id -u)" -eq 0 ]]; then
    printf 'euid 0\n'
    printf 'bash %s.%s.%s\n' "${BASH_VERSINFO[0]}" "${BASH_VERSINFO[1]}" "${BASH_VERSINFO[2]}"
    printf 'args %s\n' "$*"
else
    printf 'root re-exec is off\n'
fi
