#!/usr/bin/env bash
# One release check, shared by the workflow before any interpreter job.
set -euo pipefail

: "${SHA:?}"
: "${VERSION:?}"
[[ "$SHA" =~ ^[0-9a-f]{40}$ ]]
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
test "$(git rev-parse HEAD)" = "$SHA"
git fetch origin main
git merge-base --is-ancestor "$SHA" origin/main
test "$(tr -d '[:space:]' < VERSION)" = "$VERSION"
grep -Fx "## $VERSION" CHANGELOG.md
git fetch --tags origin
if git rev-parse "v${VERSION}" >/dev/null 2>&1; then
    printf 'tag v%s already exists\n' "$VERSION" >&2
    exit 1
fi
