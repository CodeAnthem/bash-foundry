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

_dev_linux_x64() {
    [[ "$(uname -s):$(uname -m)" == "Linux:x86_64" ]]
}

_dev_fetch() {
    local url="$1" dest="$2"
    if [[ -f "$dest" ]]; then
        return 0
    fi
    mkdir -p "$(dirname "$dest")"
    curl --fail --silent --show-error --location --max-time 120 "$url" -o "${dest}.partial"
    mv "${dest}.partial" "$dest"
}

# Fetch one commit over anonymous HTTPS. No token and no deploy key.
_dev_fetch_bashprobe() {
    local dest="$1"
    git -C "$dest" fetch --depth 1 origin "$BASHPROBE_SHA"
}

_dev_bashprobe_tree_ok() {
    local dest="$1" tree
    tree="$(git -C "$dest" rev-parse 'HEAD^{tree}')" || return 1
    if [[ "$tree" != "$BASHPROBE_TREE" ]]; then
        printf 'BashProbe tree is %s, not %s\n' "$tree" "$BASHPROBE_TREE" >&2
        return 1
    fi
}

# Resolve BashProbe. BASHPROBE_LOCAL is a local tree and is refused in CI.
dev_tools_bashprobe() {
    if [[ -n "${CI:-}${GITHUB_ACTIONS:-}" && -n "${BASHPROBE_LOCAL:-}" ]]; then
        printf 'CI refuses BASHPROBE_LOCAL\n' >&2
        return 1
    fi
    if [[ -n "${BASHPROBE_LOCAL:-}" ]]; then
        local local_root="${BASHPROBE_LOCAL%/}"
        if [[ -d "${local_root}/.git" || -f "${local_root}/.git" ]]; then
            _dev_bashprobe_tree_ok "$local_root" || return 1
        fi
        BASHPROBE_MAIN="${local_root}/src/main.sh"
    elif [[ -n "${BASHPROBE_SHA}" ]]; then
        local dest="${BASHFOUNDRY_TOOLS_CACHE}/bash-probe-${BASHPROBE_SHA}"
        if [[ ! -f "${dest}/src/main.sh" ]]; then
            mkdir -p "$dest"
            if [[ ! -d "${dest}/.git" ]]; then
                git -C "$dest" init --quiet
                git -C "$dest" remote add origin "$BASHPROBE_REPO"
            fi
            if ! _dev_fetch_bashprobe "$dest"; then
                printf 'BashProbe fetch failed for %s\n' "$BASHPROBE_SHA" >&2
                return 1
            fi
            git -C "$dest" checkout --quiet --detach FETCH_HEAD
        fi
        if [[ "$(git -C "$dest" rev-parse HEAD)" != "$BASHPROBE_SHA" ]]; then
            printf 'BashProbe checkout is %s, not %s\n' "$(git -C "$dest" rev-parse HEAD)" "$BASHPROBE_SHA" >&2
            return 1
        fi
        _dev_bashprobe_tree_ok "$dest" || return 1
        BASHPROBE_MAIN="${dest}/src/main.sh"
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
        # shellcheck source=compatibility/bash.sh
        source "${_DEV_DIR}/compatibility/bash.sh"
        dev_tools_bash "${1#bash-}"
        printf '%s\n' "$BASH_BIN"
        exit 0
    fi
    dev_tools_shellcheck
    printf 'shellcheck %s\n' "$SHELLCHECK_BIN"
fi
