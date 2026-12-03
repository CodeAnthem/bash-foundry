#!/usr/bin/env bash
# BashFoundry native tests. The guard parses on Bash 5.2 and runs before any 5.3 file.
set -euo pipefail
if (( BASH_VERSINFO[0] < 5 || (BASH_VERSINFO[0] == 5 && BASH_VERSINFO[1] < 3) )); then
    printf '[ERROR] - BashFoundry tests require Bash 5.3 or newer (found %s).\n' "$BASH_VERSION" >&2
    exit 1
fi
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
bash "${ROOT}/dev/docs.sh"
# shellcheck source=tools.sh
source "${ROOT}/dev/tools.sh"
dev_tools_bashprobe
exec bash "$BASHPROBE_MAIN" "${ROOT}/tests" "$@"
