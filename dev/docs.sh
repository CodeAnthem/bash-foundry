#!/usr/bin/env bash
# Check public documentation against the source. Prints OK or the failures.
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
exec python3 "${root}/dev/docs.py"
