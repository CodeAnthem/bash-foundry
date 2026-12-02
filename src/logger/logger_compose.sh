#!/usr/bin/env bash
# ==================================================================================================
# BashFoundry - Logger Compose
# ::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
# Date:          Created: 2026-08-06 | Modified: 2026-09-27
# Description:   Merges selected scope files into one compose file as titled sections.
# ==================================================================================================

# Block Script Execution
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then echo "This script must be sourced, not run directly." >&2; exit 1; fi

# Initialize Logger Compose
_essentials_logger_compose_init() {
    _essentials_init_isDone loggerCompose && return 0
    logger_scopeCreate "Compose Log" "internal_compose" "$1" || return 1
    _essentials_init_mark loggerCompose
}

logger_composeWrite() { _essentials_logger_output log "$1" file internal_compose; }

_essentials_logger_compose_section() {
    local scope=$1
    local path=${__LOGGER_SCOPE_PATHS[$scope]:-}
    [[ -n "$path" ]] || return 0

    printf '\n%s\n%s\n%s\n' \
        "--------------------------------------------------------------------------------" \
        "${__LOGGER_SCOPE_TITLES[$scope]:-$scope}" \
        "--------------------------------------------------------------------------------"
    local fd=""
    if ! _essentials_logger_open_private "$path" read fd; then
        printf '%s\n' "(unavailable)"
        return 0
    fi
    if [[ -s "/proc/self/fd/${fd}" ]]; then
        cat <&"$fd"
    else
        printf '%s\n' "(empty)"
    fi
    exec {fd}<&-
}

# Missing / unknown scopes are skipped (not an error).
logger_compose() {
    local title=$1
    shift 1 || true

    local composeFile="${__LOGGER_SCOPE_PATHS[internal_compose]:-}"
    [[ -n "$composeFile" ]] || { echo "[ERROR] - [Logger] - Compose file not found" >&2; return 1; }
    [[ "${__ESSENTIALS_LOG_CONSOLE_ONLY:-0}" == 1 ]] && return 0
    local probe=""
    if ! _essentials_logger_open_private "$composeFile" read probe; then
        echo "[ERROR] - [Logger] - Compose file failed the identity check" >&2
        return 1
    fi
    local compose_empty=0
    [[ -s "/proc/self/fd/${probe}" ]] || compose_empty=1
    exec {probe}<&-

    local body="" section="" scope=""
    if [[ "$compose_empty" == 1 ]]; then
        printf -v body '%s\n%s\n%s\n' \
            "================================================================================" \
            " $title" \
            "================================================================================"
    fi
    for scope in "$@"; do
        [[ "$scope" == "internal_compose" ]] && continue
        logger_scopeExists "$scope" || continue
        section="$(_essentials_logger_compose_section "$scope")" || return 1
        body+="${section}"$'\n'
    done
    _essentials_logger_append_text "$composeFile" "$body"
}

logger_composeRead() {
    local lines=${1:-0}
    logger_scopeRead "internal_compose" "$lines"
}
