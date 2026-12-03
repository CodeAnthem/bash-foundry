#!/usr/bin/env bash
# Print the changelog section for one version.
set -euo pipefail
version="${1:-}"
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    printf 'usage: bash dev/release-notes.sh VERSION\n' >&2
    exit 2
fi
notes="$(
    awk -v ver="$version" '
        $0 == "## " ver { found = 1; next }
        found && /^## / { exit }
        found {
            if (!started && $0 ~ /^[[:space:]]*$/) next
            started = 1
            print
        }
    ' "${root}/CHANGELOG.md"
)"
if [[ -z "${notes//[[:space:]]/}" ]]; then
    printf 'CHANGELOG.md has no notes for %s\n' "$version" >&2
    exit 1
fi
printf '%s\n' "$notes"
