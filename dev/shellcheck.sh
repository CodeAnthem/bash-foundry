#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=tools.sh
source "${ROOT}/dev/tools.sh"
dev_tools_shellcheck

mapfile -t scripts < <(
    find "$ROOT" -type f -name '*.sh' \
        ! -name '*_TEST.sh' \
        ! -name '*_DEMO.sh' \
        ! -path '*/.cache/*' \
        | sort
)

if ((${#scripts[@]} == 0)); then
    printf 'no scripts to lint\n' >&2
    exit 1
fi

failed=0
for script in "${scripts[@]}"; do
    if ! "$SHELLCHECK_BIN" -s bash -S warning --rcfile "${ROOT}/.shellcheckrc" "$script"; then
        failed=$((failed + 1))
    fi
done

if ((failed > 0)); then
    printf 'FAIL %s\n' "$failed" >&2
    exit 1
fi
printf 'OK\n' >&2
