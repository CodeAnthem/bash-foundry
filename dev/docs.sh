#!/usr/bin/env bash
# Documentation checks. Separate from dev/selftest.sh.
# python3 is a development tool. The library does not run it.
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
if ! command -v python3 >/dev/null 2>&1; then
    printf 'python3 is required for documentation checks and is not a runtime dependency.\n' >&2
    exit 1
fi
python3 "${root}/dev/docs.py"
python3 "${root}/dev/docs_test.py"
