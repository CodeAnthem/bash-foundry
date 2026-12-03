#!/usr/bin/env bash
# Build one pinned GNU bash. Invoked by dev/tools.sh bash-<version>.

_COMPAT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=pins.sh
source "${_COMPAT_DIR}/pins.sh"
if ! declare -F _dev_fetch >/dev/null; then
    # shellcheck source=../tools.sh
    source "${_COMPAT_DIR}/../tools.sh"
fi

# The pinned tarball must match Chet Ramey's signature, not only its hash.
_dev_verify_bash_sig() {
    local arc="$1" sig="$2"
    local home="${BASHFOUNDRY_TOOLS_CACHE}/gnupg"
    command -v gpg >/dev/null || {
        printf 'gpg is required to verify the pinned Bash signature\n' >&2
        return 1
    }
    mkdir -p "$home"
    chmod 700 "$home"
    gpg --batch --quiet --homedir "$home" --import "${_COMPAT_DIR}/gnu-bash-maintainer.asc"
    gpg --batch --quiet --homedir "$home" --verify "$sig" "$arc"
}

# Refuse a cache a different user can write. A symlink is not a private file.
_dev_bash_owned() {
    local path="$1" uid
    [[ -e "$path" && ! -L "$path" ]] || return 1
    uid="$(stat -c '%u' -- "$path")"
    [[ "$uid" == "$(id -u)" ]]
}

_dev_bash_private() {
    local path="$1" mode
    _dev_bash_owned "$path" || return 1
    mode="$(stat -c '%a' -- "$path")"
    [[ "$mode" =~ ^[0-7]+$ ]] || return 1
    (( (8#$mode & 8#022) == 0 ))
}

_dev_bash_spec() {
    local version="$1"
    BASH_SPEC_URL=""
    BASH_SPEC_SHA=""
    BASH_SPEC_SIG=""
    BASH_SPEC_SERIES=""
    BASH_SPEC_FROM=0
    BASH_SPEC_TO=0
    case "$version" in
        5.3.0)
            BASH_SPEC_URL="$BASH_5_3_0_URL"
            BASH_SPEC_SHA="$BASH_5_3_0_SHA256"
            BASH_SPEC_SIG="$BASH_5_3_0_SIG_SHA256"
            ;;
        5.3.20)
            BASH_SPEC_URL="$BASH_5_3_20_URL"
            BASH_SPEC_SHA="$BASH_5_3_20_SHA256"
            BASH_SPEC_SIG="$BASH_5_3_20_SIG_SHA256"
            BASH_SPEC_SERIES=5.3
            BASH_SPEC_FROM=1
            BASH_SPEC_TO=20
            ;;
        *)
            printf 'no bash pin for %s\n' "$version" >&2
            return 1
            ;;
    esac
}

_dev_bash_patch_id() {
    local series="$1" sums="$2"
    if [[ -z "$series" ]]; then
        printf 'none\n'
        return 0
    fi
    awk -v s="$series" '$1 == s { print }' "$sums" | sha256sum | awk '{ print $1 }'
}

_dev_bash_stamp_ok() {
    local dest="$1" version="$2" sha="$3" patch_id="$4" bin stamp got
    bin="${dest}/bin/bash"
    stamp="${dest}/.bash-source-stamp"
    _dev_bash_private "$dest" || return 1
    _dev_bash_private "$bin" || return 1
    [[ -f "$bin" ]] || return 1
    _dev_bash_private "$stamp" || return 1
    [[ "$(cat "$stamp")" == "version ${version}"$'\n'"tarball ${sha}"$'\n'"patches ${patch_id}" ]] || return 1
    got="$("$bin" -c 'printf "%s.%s.%s" "${BASH_VERSINFO[0]}" "${BASH_VERSINFO[1]}" "${BASH_VERSINFO[2]}"')"
    [[ "$got" == "$version" ]]
}

_dev_bash_apply_patches() {
    local src="$1" series="$2" from="$3" to="$4" sums="$5"
    local n name tag major minor url file sig sums_line patch_sha patch_sig
    major="${series%%.*}"
    minor="${series#*.}"
    tag="bash${major}${minor}"
    command -v patch >/dev/null || {
        printf 'patch is required to build Bash %s\n' "$series" >&2
        return 1
    }
    for ((n = from; n <= to; n++)); do
        printf -v name '%03d' "$n"
        url="https://ftp.gnu.org/gnu/bash/bash-${series}-patches/${tag}-${name}"
        file="${BASHFOUNDRY_TOOLS_CACHE}/patches/${tag}-${name}"
        sig="${file}.sig"
        _dev_fetch "$url" "$file"
        _dev_fetch "${url}.sig" "$sig"
        sums_line="$(awk -v s="$series" -v p="$name" '$1 == s && $2 == p { print $3, $4 }' "$sums")"
        if [[ -z "$sums_line" ]]; then
            printf 'no patch pin for %s %s\n' "$series" "$name" >&2
            return 1
        fi
        read -r patch_sha patch_sig <<<"$sums_line"
        _dev_sha256 "$file" "$patch_sha"
        _dev_sha256 "$sig" "$patch_sig"
        _dev_verify_bash_sig "$file" "$sig"
        patch -p0 --forward --batch --input="$file" --directory="$src"
    done
}

# GCC 14 turns several old C dialects into errors. Bash 5.2.37's bundled
# termcap has an implicit write(). Earlier releases also use implicit int
# and pre-prototype pointers. 5.3 does not need these flags.
_dev_bash_cflags() {
    local version="$1" major minor
    IFS=. read -r major minor _ <<<"$version"
    if ((major < 5 || (major == 5 && minor < 3))); then
        printf '%s\n' 'CFLAGS=-Wno-error=implicit-function-declaration -Wno-error=implicit-int -Wno-error=incompatible-pointer-types -Wno-error=int-conversion'
    fi
}

# Build one pinned GNU bash. $1 is a version from dev/compatibility/versions.txt.
dev_tools_bash() {
    local version="$1"
    _dev_bash_spec "$version" || return 1
    local url="$BASH_SPEC_URL" sha="$BASH_SPEC_SHA" sigsha="$BASH_SPEC_SIG"
    local series="$BASH_SPEC_SERIES" from="$BASH_SPEC_FROM" to="$BASH_SPEC_TO"
    local sums="${_COMPAT_DIR}/patches.sha256"
    local patch_id dest bin src arc sig stamp cflags
    patch_id="$(_dev_bash_patch_id "$series" "$sums")"
    dest="${BASHFOUNDRY_TOOLS_CACHE}/bash-${version}"
    bin="${dest}/bin/bash"
    src="${BASHFOUNDRY_TOOLS_CACHE}/src/bash-${version}"
    arc="${BASHFOUNDRY_TOOLS_CACHE}/bash-${version}.tar.gz"
    sig="${arc}.sig"
    stamp="${dest}/.bash-source-stamp"
    if [[ -L "$dest" ]]; then
        printf 'refusing symlink bash cache %s\n' "$dest" >&2
        return 1
    fi
    if [[ -e "$dest" ]]; then
        if ! _dev_bash_owned "$dest"; then
            printf 'refusing bash cache owned by another user: %s\n' "$dest" >&2
            return 1
        fi
        if _dev_bash_stamp_ok "$dest" "$version" "$sha" "$patch_id"; then
            printf 'bash %s cache warm\n' "$version" >&2
            # dev/tools.sh prints this after the function returns.
            # shellcheck disable=SC2034
            BASH_BIN="$bin"
            return 0
        fi
        rm -rf "$dest"
    fi
    printf 'bash %s cache cold\n' "$version" >&2
    _dev_linux_x64 || {
        printf 'Build Bash %s on Linux x86_64, or put that bash first on PATH.\n' "$version" >&2
        return 1
    }
    mkdir -p "${BASHFOUNDRY_TOOLS_CACHE}/patches"
    _dev_fetch "$url" "$arc"
    _dev_fetch "${url}.sig" "$sig"
    _dev_sha256 "$arc" "$sha"
    _dev_sha256 "$sig" "$sigsha"
    _dev_verify_bash_sig "$arc" "$sig"
    rm -rf "$src"
    mkdir -p "$src" "$dest"
    tar -xzf "$arc" -C "$src" --strip-components=1
    if [[ -n "$series" ]]; then
        _dev_bash_apply_patches "$src" "$series" "$from" "$to" "$sums"
    fi
    local level
    level="$(awk '/^#define PATCHLEVEL / { print $3 }' "${src}/patchlevel.h")"
    if [[ "$level" != "${version##*.}" ]]; then
        printf 'bash %s patch level is %s\n' "$version" "$level" >&2
        return 1
    fi
    cflags="$(_dev_bash_cflags "$version")"
    # umask 022 keeps the installed tree from being group-writable.
    (
        umask 022
        cd "$src" || exit 1
        if [[ -n "$cflags" ]]; then
            ./configure "$cflags" --prefix="$dest"
        else
            ./configure --prefix="$dest"
        fi
        make -j"$(nproc)"
        make install
    )
    chmod -R go-w "$dest"
    printf 'version %s\ntarball %s\npatches %s\n' "$version" "$sha" "$patch_id" >"$stamp"
    chmod go-w "$stamp"
    local got
    got="$("$bin" -c 'printf "%s.%s.%s" "${BASH_VERSINFO[0]}" "${BASH_VERSINFO[1]}" "${BASH_VERSINFO[2]}"')"
    if [[ "$got" != "$version" ]]; then
        printf 'built bash is %s, not %s\n' "$got" "$version" >&2
        return 1
    fi
    # shellcheck disable=SC2034
    BASH_BIN="$bin"
}
