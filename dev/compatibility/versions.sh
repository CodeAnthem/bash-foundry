#!/usr/bin/env bash
# Print the interpreter list for the pull-request, main, and release workflows.
set -euo pipefail

dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
file="${dir}/versions.txt"
versions=()
while IFS= read -r line || [[ -n "$line" ]]; do
    line="${line%%#*}"
    line="${line#"${line%%[![:space:]]*}"}"
    line="${line%"${line##*[![:space:]]}"}"
    [[ -n "$line" ]] || continue
    [[ "$line" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || {
        printf 'bad bash version: %s\n' "$line" >&2
        exit 1
    }
    versions+=("$line")
done <"$file"

if ((${#versions[@]} == 0)); then
    printf 'no bash versions in %s\n' "$file" >&2
    exit 1
fi

all="["
extra="["
sep=""
for version in "${versions[@]}"; do
    all+="${sep}\"${version}\""
    sep=","
done
all+="]"
sep=""
if ((${#versions[@]} > 1)); then
    for version in "${versions[@]:1}"; do
        extra+="${sep}\"${version}\""
        sep=","
    done
fi
extra+="]"
minimum="${versions[0]}"

if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
    {
        printf 'all=%s\n' "$all"
        printf 'minimum=%s\n' "$minimum"
        printf 'extra=%s\n' "$extra"
    } >>"$GITHUB_OUTPUT"
else
    printf 'all=%s\nminimum=%s\nextra=%s\n' "$all" "$minimum" "$extra"
fi
