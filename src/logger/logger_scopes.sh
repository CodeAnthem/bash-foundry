#!/usr/bin/env bash
# ==================================================================================================
# BashFoundry - Logger Scopes
# ::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
# Date:          Created: 2026-08-06 | Modified: 2026-09-27
# Description:   Named log files under LOG_ROOT, and which scope is current.
# ==================================================================================================

# Block Script Execution
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then echo "This script must be sourced, not run directly." >&2; exit 1; fi

# States
declare -g __LOGGER_SCOPE_CURRENT="${__LOGGER_SCOPE_CURRENT:-}"
declare -gA __LOGGER_SCOPE_TITLES=()
declare -gA __LOGGER_SCOPE_PATHS=()

# Physical path when it is an existing directory with no symlink components.
_essentials_logger_physical() {
    local path="$1" logical="" physical=""
    [[ -d "$path" && ! -L "$path" ]] || return 1
    logical="$(cd -- "$path" && pwd -L)" || return 1
    physical="$(cd -- "$path" && pwd -P)" || return 1
    [[ "$logical" == "$physical" ]] || return 1
    printf '%s\n' "$physical"
}

# A parent we may create our own directory in. Never chmod the parent.
_essentials_logger_parent_ok() {
    local path="$1" mode="" uid=""
    path="$(_essentials_logger_physical "$path")" || return 1
    mode="$(stat -c '%a' -- "$path")" || return 1
    uid="$(stat -c '%u' -- "$path")" || return 1
    if [[ "$uid" == "$EUID" ]]; then
        (( (8#$mode & 8#022) == 0 )) || return 1
    else
        (( (8#$mode & 8#1000) != 0 )) || return 1
    fi
    printf '%s\n' "$path"
}

# Regular file, one link, owned by us, and still the directory we opened.
_essentials_logger_file_ok() {
    local path="$1" mode="" uid="" nlink="" parent=""
    [[ -n "${__LOGGER_ROOT_ID:-}" ]] || return 1
    mode="$(stat -c '%f' -- "$path" 2>/dev/null)" || return 1
    # S_IFREG. GNU stat calls a zero-length file a "regular empty file".
    (( (16#$mode & 16#F000) == 16#8000 )) || return 1
    read -r uid nlink < <(stat -c '%u %h' -- "$path") || return 1
    [[ "$uid" == "$EUID" && "$nlink" == 1 ]] || return 1
    parent="$(dirname -- "$path")"
    [[ "$(stat -c '%d:%i' -- "$parent" 2>/dev/null)" == "$__LOGGER_ROOT_ID" ]] || return 1
    local fd="" ino="" opened=""
    exec {fd}<>"$path" || return 1
    ino="$(stat -c '%i' -- "$path" 2>/dev/null)" || { exec {fd}>&-; return 1; }
    opened="$(stat -L -c '%i' -- "/proc/self/fd/${fd}" 2>/dev/null)" || { exec {fd}>&-; return 1; }
    exec {fd}>&-
    [[ -n "$opened" && "$opened" == "$ino" ]]
}

_essentials_logger_append_text() {
    local path="$1" text="$2" fd="" ino="" opened=""
    _essentials_logger_file_ok "$path" || return 1
    [[ -r /proc/self/fd ]] || return 1
    exec {fd}>>"$path" || return 1
    ino="$(stat -c '%i' -- "$path" 2>/dev/null)" || { exec {fd}>&-; return 1; }
    opened="$(stat -L -c '%i' -- "/proc/self/fd/${fd}" 2>/dev/null)" || { exec {fd}>&-; return 1; }
    if [[ -z "$opened" || "$opened" != "$ino" ]]; then
        exec {fd}>&-
        return 1
    fi
    printf '%s' "$text" >&"$fd" || { exec {fd}>&-; return 1; }
    exec {fd}>&-
}

# Remove a file only while the directory lock is exclusive and the file lock is free.
_essentials_logger_purge() {
    local root="$1" path="" name="" fd=""
    local _lg_ng
    _lg_ng="$(shopt -p nullglob)"
    shopt -s nullglob
    for path in "${root}/"*; do
        name="${path##*/}"
        [[ "$name" == .logger.lock ]] && continue
        _essentials_logger_file_ok "$path" || continue
        exec {fd}<>"$path" || continue
        if flock -n "$fd"; then
            if _essentials_logger_file_ok "$path"; then
                rm -f -- "$path" || true
            fi
        fi
        exec {fd}>&-
    done
    eval "${_lg_ng}"
}

# Initialize Logger Scopes
_essentials_logger_scopes_init() {
    _essentials_init_isDone loggerScopes && return 0
    if [[ "${__ESSENTIALS_LOG_CONSOLE_ONLY:-0}" == 1 ]]; then
        _essentials_init_mark loggerScopes
        return 0
    fi

    local rootDir=$1
    local doPurge="$2"
    local physical="" parent="" old_umask="" lock=""
    [[ -z "$rootDir" ]] && { echo "[ERROR] - [Logger] - Root directory is required" >&2; return 1; }
    [[ "$doPurge" == true || "$doPurge" == false ]] || {
        echo "[ERROR] - [Logger] - LOG_PURGE must be true or false" >&2
        return 1
    }
    command -v flock >/dev/null 2>&1 || { echo "[ERROR] - [Logger] - flock is required" >&2; return 1; }

    old_umask="$(umask)"
    umask 077
    if [[ -e "$rootDir" || -L "$rootDir" ]]; then
        physical="$(_essentials_logger_physical "$rootDir")" || {
            umask "$old_umask"
            echo "[ERROR] - [Logger] - LOG_ROOT is not a real directory: ${rootDir}" >&2
            return 1
        }
        [[ "$(stat -c '%u' -- "$physical")" == "$EUID" ]] || {
            umask "$old_umask"
            echo "[ERROR] - [Logger] - LOG_ROOT is not owned by this user: ${physical}" >&2
            return 1
        }
        chmod 700 -- "$physical" || {
            umask "$old_umask"
            echo "[ERROR] - [Logger] - cannot chmod LOG_ROOT" >&2
            return 1
        }
    else
        parent="$(dirname -- "$rootDir")"
        parent="$(_essentials_logger_parent_ok "$parent")" || {
            umask "$old_umask"
            echo "[ERROR] - [Logger] - LOG_ROOT parent is not a trusted directory: ${rootDir}" >&2
            return 1
        }
        physical="${parent}/$(basename -- "$rootDir")"
        mkdir -- "$physical" || {
            umask "$old_umask"
            echo "[ERROR] - [Logger] - cannot create LOG_ROOT ${physical}" >&2
            return 1
        }
        chmod 700 -- "$physical" || true
        [[ "$(stat -c '%u' -- "$physical")" == "$EUID" ]] || {
            umask "$old_umask"
            echo "[ERROR] - [Logger] - refused to adopt LOG_ROOT ${physical}" >&2
            return 1
        }
    fi
    declare -g __LOGGER_ROOT_ID
    __LOGGER_ROOT_ID="$(stat -c '%d:%i' -- "$physical")"
    declare -g __LOGGER_SCOPE_ROOT="$physical"

    lock="${physical}/.logger.lock"
    if [[ -e "$lock" || -L "$lock" ]]; then
        _essentials_logger_file_ok "$lock" || {
            umask "$old_umask"
            echo "[ERROR] - [Logger] - .logger.lock is not a private file" >&2
            return 1
        }
    else
        (set -C; : >"$lock") || {
            umask "$old_umask"
            echo "[ERROR] - [Logger] - cannot create .logger.lock" >&2
            return 1
        }
        chmod 600 -- "$lock" || true
    fi
    exec {__LOGGER_LOCK_FD}<>"$lock" || {
        umask "$old_umask"
        echo "[ERROR] - [Logger] - cannot open .logger.lock" >&2
        return 1
    }
    # Held for the life of this logger. Not close-on-exec: exec must not allow a purge.
    if [[ "$doPurge" == true ]] && flock -n -x "$__LOGGER_LOCK_FD"; then
        _essentials_logger_purge "$physical"
        flock -s "$__LOGGER_LOCK_FD" || {
            umask "$old_umask"
            echo "[ERROR] - [Logger] - cannot share the log lock" >&2
            return 1
        }
    else
        flock -s "$__LOGGER_LOCK_FD" || {
            umask "$old_umask"
            echo "[ERROR] - [Logger] - cannot lock LOG_ROOT" >&2
            return 1
        }
    fi
    umask "$old_umask"

    logger_scopeCreate "All Logs" "all" || return 1
    _essentials_init_mark loggerScopes
}

_essentials_logger_scope_sanitize() {
    local input="${1,,}"

    input="${input//[^a-z0-9._-]/_}"
    while [[ "$input" == *"__"* ]]; do
        input="${input//__/_}"
    done
    input="${input##_}"
    input="${input%_}"

    printf -v "$2" '%s' "$input"
}

logger_scopeExists() {
    [[ -n "${1:-}" ]] && [[ -n "${__LOGGER_SCOPE_PATHS[$1]+_}" ]]
}

_essentials_logger_scope_require() {
    local scope=${1:-}
    [[ -n "$scope" ]] || { echo "[ERROR] - [Logger] - Scope is required" >&2; return 1; }
    [[ -n "${__LOGGER_SCOPE_PATHS[$scope]+_}" ]] || { echo "[ERROR] - [Logger] - Scope '$scope' does not exist" >&2; return 1; }
}

logger_scopeCreate() {
    local title=${1:-}
    local scope=${2:-}
    local filename=${3:-}
    [[ "${__ESSENTIALS_LOG_CONSOLE_ONLY:-0}" == 1 ]] && return 0

    [[ -n "${__LOGGER_SCOPE_ROOT:-}" ]] || { echo "[ERROR] - [Logger] - Root directory is not initialized" >&2; return 1; }

    _essentials_logger_scope_sanitize "$scope" scope
    [[ -n "$scope" ]] || { echo "[ERROR] - [Logger] - Scope name argument '2' is required" >&2; return 1; }
    [[ -z "${__LOGGER_SCOPE_PATHS[$scope]+_}" ]] || { echo "[ERROR] - [Logger] - Scope '$scope' already exists" >&2; return 1; }

    [[ -n "$filename" ]] || filename="${scope}.log"
    _essentials_logger_scope_sanitize "$filename" filename
    [[ -n "$filename" ]] || { echo "[ERROR] - [Logger] - Scope filename is required" >&2; return 1; }

    __LOGGER_SCOPE_TITLES["$scope"]="$title"
    __LOGGER_SCOPE_PATHS["$scope"]="${__LOGGER_SCOPE_ROOT}/${filename}"
    __LOGGER_SCOPE_CURRENT="$scope"
    if [[ "$scope" == "all" ]]; then
        declare -g __LOGGER_SCOPE_ALL_PATH="${__LOGGER_SCOPE_PATHS[$scope]}"
    fi

    local path="${__LOGGER_SCOPE_PATHS[$scope]}"
    if [[ -e "$path" || -L "$path" ]]; then
        _essentials_logger_file_ok "$path" || {
            echo "[ERROR] - [Logger] - Scope file is not a private regular file: ${scope}" >&2
            return 1
        }
    else
        local old_umask
        old_umask="$(umask)"
        umask 077
        (set -C; : >"$path") || {
            umask "$old_umask"
            echo "[ERROR] - [Logger] - Failed to create scope file '$scope'" >&2
            return 1
        }
        chmod 600 -- "$path" || true
        umask "$old_umask"
        _essentials_logger_file_ok "$path" || {
            echo "[ERROR] - [Logger] - Scope file failed the identity check: ${scope}" >&2
            return 1
        }
    fi
}

logger_scopeSet() {
    local scope=${1:-}
    _essentials_logger_scope_require "$scope" || return 1
    __LOGGER_SCOPE_CURRENT="$scope"
}

logger_scopeGetCurrent() {
    printf '%s\n' "${__LOGGER_SCOPE_CURRENT:-}"
}

logger_scopeGetPath() {
    local scope=${1:-${__LOGGER_SCOPE_CURRENT:-}}
    _essentials_logger_scope_require "$scope" || return 1

    printf '%s\n' "${__LOGGER_SCOPE_PATHS[$scope]}"
}

logger_scopeGetTitle() {
    local scope=${1:-${__LOGGER_SCOPE_CURRENT:-}}
    _essentials_logger_scope_require "$scope" || return 1

    printf '%s\n' "${__LOGGER_SCOPE_TITLES[$scope]}"
}

# Append one line to a scope file and to the all-logs file. Does not print.
logger_scopeAppend() {
    local message=${1:-}
    local scope=${2:-${__LOGGER_SCOPE_CURRENT:-}}
    [[ "${__ESSENTIALS_LOG_CONSOLE_ONLY:-0}" == 1 ]] && return 0
    _essentials_logger_scope_require "$scope" || return 1
    [[ -n "${__LOGGER_SCOPE_ALL_PATH:-}" ]] || { echo "[ERROR] - [Logger] - All-logs path is not initialized" >&2; return 1; }

    local scope_path="${__LOGGER_SCOPE_PATHS[$scope]}"
    local all_path="$__LOGGER_SCOPE_ALL_PATH"
    _essentials_logger_append_text "$scope_path" "${message}"$'\n' || return 1
    [[ "$scope_path" == "$all_path" ]] && return 0
    local scope_ino="" all_ino=""
    scope_ino="$(stat -c '%i' -- "$scope_path" 2>/dev/null)" || return 0
    all_ino="$(stat -c '%i' -- "$all_path" 2>/dev/null)" || return 0
    [[ "$scope_ino" == "$all_ino" ]] && return 0
    _essentials_logger_append_text "$all_path" "${message}"$'\n'
}

logger_scopeRead() {
    local scope=${1:-${__LOGGER_SCOPE_CURRENT:-}}
    local lines=${2:-0}
    _essentials_logger_scope_require "$scope" || return 1

    if (( lines == 0 )); then
        cat -- "${__LOGGER_SCOPE_PATHS[$scope]}"
        return 0
    fi

    if (( lines > 0 )); then
        head -n "$lines" -- "${__LOGGER_SCOPE_PATHS[$scope]}"
    else
        tail -n "$lines" -- "${__LOGGER_SCOPE_PATHS[$scope]}"
    fi
}
