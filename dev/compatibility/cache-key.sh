#!/usr/bin/env bash
# Identity mixed into the GitHub cache key. Same fields as the install stamp.
set -euo pipefail
version="${1:?}"
dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=bash.sh
source "${dir}/bash.sh"
_dev_bash_identity "$version"
