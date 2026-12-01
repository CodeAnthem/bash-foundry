#!/usr/bin/env bash
# Fetch pinned ShellCheck into a user cache. Tests do not download again.
# Automatic install is Linux x86_64. Elsewhere, set SHELLCHECK_BIN.
set -euo pipefail

_DEV_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=pins.sh
source "${_DEV_DIR}/pins.sh"

BASHFOUNDRY_TOOLS_CACHE="${BASHFOUNDRY_TOOLS_CACHE:-${XDG_CACHE_HOME:-${HOME}/.cache}/bash-foundry/tools}"

_dev_sha256() {
    local file="$1" want="$2" got
    got="$(sha256sum "$file" | awk '{print $1}')"
    if [[ "$got" != "$want" ]]; then
        printf 'checksum mismatch for %s\n  got  %s\n  want %s\n' "$file" "$got" "$want" >&2
        return 1
    fi
}

dev_tools_shellcheck() {
    if [[ -n "${SHELLCHECK_BIN:-}" && -x "${SHELLCHECK_BIN}" ]]; then
        return 0
    fi
    if [[ "$(uname -s):$(uname -m)" != "Linux:x86_64" ]]; then
        printf 'Install ShellCheck %s and set SHELLCHECK_BIN.\n' "$SHELLCHECK_VERSION" >&2
        return 1
    fi
    local dest="${BASHFOUNDRY_TOOLS_CACHE}/shellcheck-${SHELLCHECK_VERSION}"
    local bin="${dest}/shellcheck"
    local arc="${BASHFOUNDRY_TOOLS_CACHE}/shellcheck-v${SHELLCHECK_VERSION}.linux.x86_64.tar.xz"
    if [[ ! -x "$bin" ]]; then
        if [[ ! -f "$arc" ]]; then
            mkdir -p "$(dirname "$arc")"
            curl --fail --silent --show-error --location --max-time 120 \
                "$SHELLCHECK_URL" -o "${arc}.partial"
            mv "${arc}.partial" "$arc"
        fi
        _dev_sha256 "$arc" "$SHELLCHECK_SHA256"
        mkdir -p "$dest"
        tar -xJf "$arc" -C "$dest" --strip-components=1
    fi
    SHELLCHECK_BIN="$bin"
}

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
    gpg --batch --quiet --homedir "$home" --import "${_DEV_DIR}/gnu-bash-maintainer.asc"
    gpg --batch --quiet --homedir "$home" --verify "$sig" "$arc"
}

# Build the pinned GNU bash 5.3.0. Foundry tests run on that binary.
dev_tools_bash() {
    local version="$1" url sha sigsha
    case "$version" in
        5.3.0)
            url="$BASH_5_3_0_URL"
            sha="$BASH_5_3_0_SHA256"
            sigsha="$BASH_5_3_0_SIG_SHA256"
            ;;
        *)
            printf 'no bash pin for %s\n' "$version" >&2
            return 1
            ;;
    esac
    if [[ "$(uname -s):$(uname -m)" != "Linux:x86_64" ]]; then
        printf 'Build Bash %s on Linux x86_64, or put that bash first on PATH.\n' "$version" >&2
        return 1
    fi
    local dest="${BASHFOUNDRY_TOOLS_CACHE}/bash-${version}"
    local bin="${dest}/bin/bash"
    local src="${BASHFOUNDRY_TOOLS_CACHE}/src/bash-${version}"
    local arc="${BASHFOUNDRY_TOOLS_CACHE}/bash-${version}.tar.gz"
    local sig="${arc}.sig"
    if [[ ! -x "$bin" ]]; then
        if [[ ! -f "$arc" ]]; then
            mkdir -p "$(dirname "$arc")"
            curl --fail --silent --show-error --location --max-time 120 \
                "$url" -o "${arc}.partial"
            mv "${arc}.partial" "$arc"
        fi
        if [[ ! -f "$sig" ]]; then
            curl --fail --silent --show-error --location --max-time 120 \
                "${url}.sig" -o "${sig}.partial"
            mv "${sig}.partial" "$sig"
        fi
        _dev_sha256 "$arc" "$sha"
        _dev_sha256 "$sig" "$sigsha"
        _dev_verify_bash_sig "$arc" "$sig"
        mkdir -p "$src" "$dest"
        tar -xzf "$arc" -C "$src" --strip-components=1
        (cd "$src" && ./configure --prefix="$dest" && make -j"$(nproc)" && make install)
    fi
    local got
    got="$("$bin" -c 'printf "%s.%s.%s" "${BASH_VERSINFO[0]}" "${BASH_VERSINFO[1]}" "${BASH_VERSINFO[2]}"')"
    if [[ "$got" != "$version" ]]; then
        printf 'built bash is %s, not %s\n' "$got" "$version" >&2
        return 1
    fi
    BASH_BIN="$bin"
}

# Fetch one commit. A deploy key or token stays out of the remote URL.
_dev_fetch_bashprobe() {
    local dest="$1" rc=0
    if [[ -n "${BASHPROBE_DEPLOY_KEY:-}" ]]; then
        local keyfile known repo_path
        keyfile="$(mktemp)"
        known="$(mktemp)"
        chmod 600 "$keyfile"
        printf '%s\n' "$BASHPROBE_DEPLOY_KEY" >"$keyfile"
        printf '%s\n' 'github.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl' >"$known"
        repo_path="${BASHPROBE_REPO#https://github.com/}"
        repo_path="${repo_path%.git}.git"
        GIT_SSH_COMMAND="ssh -i ${keyfile} -o IdentitiesOnly=yes -o UserKnownHostsFile=${known} -o StrictHostKeyChecking=yes" \
            git -C "$dest" fetch --depth 1 "git@github.com:${repo_path}" "$BASHPROBE_SHA" || rc=$?
        rm -f "$keyfile" "$known"
        return "$rc"
    fi
    if [[ -n "${BASHPROBE_TOKEN:-}" ]]; then
        GIT_CONFIG_COUNT=1 \
            GIT_CONFIG_KEY_0=http.extraheader \
            GIT_CONFIG_VALUE_0="AUTHORIZATION: bearer ${BASHPROBE_TOKEN}" \
            git -C "$dest" fetch --depth 1 origin "$BASHPROBE_SHA" || rc=$?
        return "$rc"
    fi
    git -C "$dest" fetch --depth 1 origin "$BASHPROBE_SHA" || rc=$?
    return "$rc"
}

# Resolve BashProbe. BASHPROBE_LOCAL is an unreleased tree and is refused in CI.
dev_tools_bashprobe() {
    if [[ -n "${CI:-}${GITHUB_ACTIONS:-}" && -n "${BASHPROBE_LOCAL:-}" ]]; then
        printf 'CI refuses BASHPROBE_LOCAL\n' >&2
        return 1
    fi
    if [[ -n "${BASHPROBE_LOCAL:-}" ]]; then
        BASHPROBE_MAIN="${BASHPROBE_LOCAL%/}/main.sh"
    elif [[ -n "${BASHPROBE_SHA}" ]]; then
        local dest="${BASHFOUNDRY_TOOLS_CACHE}/bash-probe-${BASHPROBE_SHA}"
        if [[ ! -f "${dest}/main.sh" ]]; then
            mkdir -p "$dest"
            if [[ ! -d "${dest}/.git" ]]; then
                git -C "$dest" init --quiet
                git -C "$dest" remote add origin "$BASHPROBE_REPO"
            fi
            if ! _dev_fetch_bashprobe "$dest"; then
                if [[ -z "${BASHPROBE_DEPLOY_KEY:-}" && -z "${BASHPROBE_TOKEN:-}" ]]; then
                    printf '%s\n' 'BashProbe fetch failed. While that repository is private, a trusted push can set BASHPROBE_DEPLOY_KEY (read-only) or BASHPROBE_TOKEN. Pull requests receive neither. GITHUB_TOKEN from another repository cannot read it.' >&2
                else
                    printf 'BashProbe fetch failed for %s\n' "$BASHPROBE_SHA" >&2
                fi
                return 1
            fi
            git -C "$dest" checkout --quiet FETCH_HEAD
        fi
        if [[ "$(git -C "$dest" rev-parse HEAD)" != "$BASHPROBE_SHA" ]]; then
            printf 'BashProbe checkout is %s, not %s\n' "$(git -C "$dest" rev-parse HEAD)" "$BASHPROBE_SHA" >&2
            return 1
        fi
        BASHPROBE_MAIN="${dest}/main.sh"
    else
        printf 'Set BASHPROBE_LOCAL for a local tree, or BASHPROBE_SHA after BashProbe is published.\n' >&2
        return 1
    fi
    if [[ ! -f "$BASHPROBE_MAIN" ]]; then
        printf 'BashProbe entry missing: %s\n' "$BASHPROBE_MAIN" >&2
        return 1
    fi
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    if [[ "${1:-}" == bash-* ]]; then
        dev_tools_bash "${1#bash-}"
        printf '%s\n' "$BASH_BIN"
        exit 0
    fi
    dev_tools_shellcheck
    printf 'shellcheck %s\n' "$SHELLCHECK_BIN"
fi
