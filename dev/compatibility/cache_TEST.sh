#!/usr/bin/env bash
# Unsafe Bash caches are refused before the cached binary runs.
set -euo pipefail
dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=bash.sh
source "${dir}/bash.sh"

fail() {
    printf 'FAIL %s\n' "$*" >&2
    exit 1
}

version=5.3.0
_dev_bash_spec "$version" >/dev/null
patch_id="$(_dev_bash_patch_id "$BASH_SPEC_SERIES" "${dir}/patches.sha256")"
sums_sha="$BASH_SPEC_SHA"

plant() {
    local root="$1" dest bin
    dest="${root}/bash-${version}"
    bin="${dest}/bin/bash"
    rm -rf -- "$dest"
    mkdir -p "${dest}/bin"
    chmod 755 "$root" "$dest" "${dest}/bin"
    cat >"$bin" <<EOF
#!/bin/sh
printf x >>$(printf '%q' "$marker")
printf '%s' '${version}'
EOF
    chmod 755 "$bin"
    _dev_bash_stamp_text "$version" "$sums_sha" "$patch_id" >"${dest}/.bash-source-stamp"
    chmod 644 "${dest}/.bash-source-stamp"
}

use_root() {
    export BASHPROBE_TOOLS_CACHE="$1"
    export BASHFOUNDRY_TOOLS_CACHE="$1"
}

expect_refuse() {
    local root="$1" needle="$2" err rc
    use_root "$root"
    err="$(mktemp)"
    set +e
    dev_tools_bash "$version" >"$err" 2>&1
    rc=$?
    set -e
    [[ "$rc" -ne 0 ]] || fail "accepted unsafe cache"
    [[ ! -s "$marker" ]] || fail "executed unsafe cache: $needle"
    grep -q "$needle" "$err" || fail "missing refusal ($needle): $(cat "$err")"
    grep -q 'signature verification' "$err" && fail "verified a signature for an unsafe cache" || true
    rm -f "$err"
}

base="$(mktemp -d)"
marker="${base}/executed"
root="${base}/cache"
mkdir -p "$root"
chmod 755 "$root"
plant "$root"

# Trusted reuse executes once, and does not verify the tarball again.
use_root "$root"
err="$(mktemp)"
dev_tools_bash "$version" >"$err" 2>&1
grep -q 'trusted cache' "$err" || fail "trusted reuse not reported: $(cat "$err")"
grep -q 'signature verification' "$err" && fail "trusted reuse verified a signature" || true
[[ "$(wc -c <"$marker" | tr -d ' ')" == 1 ]] || fail "trusted cache ran $(wc -c <"$marker") times"
rm -f "$marker" "$err"

# A different platform, architecture, flag set, or key is not reused.
bad="${base}/stale"
mkdir -p "$bad"
plant "$bad"
stamp="${bad}/bash-${version}/.bash-source-stamp"
sed 's/^platform .*/platform Other/' "$stamp" >"${stamp}.new"
mv "${stamp}.new" "$stamp"
chmod 644 "$stamp"
one=0
_dev_bash_reuse "$bad" "${bad}/bash-${version}" "$version" "$sums_sha" "$patch_id" || one=$?
[[ "$one" -eq 2 ]] || fail "stale identity returned $one"
[[ ! -s "$marker" ]] || fail "stale identity executed the cache"
rm -f "$marker"

# Symlinks on the root, the prefix, the bin directory, the binary, and the stamp.
linkroot="${base}/linkroot"
mkdir -p "${base}/real-root"
plant "${base}/real-root"
ln -s "${base}/real-root" "$linkroot"
expect_refuse "$linkroot" 'refusing symlink bash cache'

plant "$root"
rm -rf "${root}/bash-${version}"
ln -s "${base}/real-root/bash-${version}" "${root}/bash-${version}"
expect_refuse "$root" 'refusing symlink bash cache'

plant "$root"
rm -rf "${root}/bash-${version}/bin"
ln -s "${base}/real-root/bash-${version}/bin" "${root}/bash-${version}/bin"
expect_refuse "$root" 'refusing symlink bash cache'

plant "$root"
rm -f "${root}/bash-${version}/bin/bash"
ln -s "${base}/real-root/bash-${version}/bin/bash" "${root}/bash-${version}/bin/bash"
expect_refuse "$root" 'refusing symlink bash cache'

plant "$root"
rm -f "${root}/bash-${version}/.bash-source-stamp"
ln -s "${base}/real-root/bash-${version}/.bash-source-stamp" "${root}/bash-${version}/.bash-source-stamp"
expect_refuse "$root" 'refusing symlink bash cache'

# Group- and other-writable directories.
plant "$root"
chmod 775 "$root"
expect_refuse "$root" 'refusing writable bash cache'
chmod 755 "$root"

plant "$root"
chmod 775 "${root}/bash-${version}"
expect_refuse "$root" 'refusing writable bash cache'

plant "$root"
chmod 777 "${root}/bash-${version}/bin"
expect_refuse "$root" 'refusing writable bash cache'

# A cache root owned by another user. /usr is root-owned on this system.
[[ "$(stat -c '%u' /usr)" != "$(id -u)" ]] || fail "/usr is not another user's directory"
expect_refuse /usr 'refusing bash cache owned by another user'

rm -rf "$base"
printf 'OK\n'
