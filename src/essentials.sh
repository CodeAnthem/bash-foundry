#!/usr/bin/env bash
# ==================================================================================================
# BashFoundry - Loader
# ::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
# Date:          Created: 2026-08-06 | Modified: 2026-12-02
# ==================================================================================================

# Block Script Execution
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then echo "This script must be sourced, not run directly." >&2; exit 1; fi

# One store for feature init. A second source returns before repeating side effects.
# -g: this file is sourced from a function. Do not re-declare; that would wipe marks.
if ! declare -p __ESSENTIALS_INIT >/dev/null 2>&1; then
    declare -gA __ESSENTIALS_INIT=()
fi

# Selectable modules in dependency order. bashVersion is the loader gate.
# logger is always loaded and is not a module name.
_ESSENTIALS_MODULE_ORDER=(
    rootReexec importer eventBus trapBridge scriptInfo ttyHandler
    sessionDir ui progress chrome task console prompt
)

# Direct edges. The loader adds the transitive closure, then emits the order above.
if ! declare -p _ESSENTIALS_MODULE_DEPS >/dev/null 2>&1; then
    declare -gA _ESSENTIALS_MODULE_DEPS=(
        [trapBridge]=eventBus
        [ttyHandler]=trapBridge
        [ui]=eventBus
        [progress]=eventBus
        [prompt]="ui ttyHandler"
        [chrome]="ui progress ttyHandler"
        [task]=trapBridge
        [console]=task
    )
fi

_essentials_init_isDone() {
    [[ "${__ESSENTIALS_INIT[$1]:-}" == 1 ]]
}

_essentials_init_mark() {
    __ESSENTIALS_INIT[$1]=1
}

# Sorted key=value snapshot of the whole config. Used only to recognise a repeat.
_essentials_config_snapshot() {
    local -n _ess_cfg=essentials_config
    local _ess_key
    local -a _ess_keys=()
    for _ess_key in "${!_ess_cfg[@]}"; do
        _ess_keys+=("$_ess_key")
    done
    if ((${#_ess_keys[@]})); then
        mapfile -t _ess_keys < <(printf '%s\n' "${_ess_keys[@]}" | LC_ALL=C sort)
    fi
    local _ess_out=""
    for _ess_key in "${_ess_keys[@]}"; do
        printf -v _ess_out '%s%q=%q\n' "$_ess_out" "$_ess_key" "${_ess_cfg[$_ess_key]}"
    done
    printf '%s' "$_ess_out"
}

essentials_init() {
    # Later files use Bash 5.3 syntax. This file still parses on older Bash,
    # so the refusal runs before those files are sourced.
    if (( BASH_VERSINFO[0] < 5 || (BASH_VERSINFO[0] == 5 && BASH_VERSINFO[1] < 3) )); then
        printf '[ERROR] - [BashVersion] - requires Bash 5.3 or newer (found %s).\n' "${BASH_VERSION}" >&2
        return 1
    fi

    if [[ "${__ESSENTIALS_LOAD_STATE:-}" == failed ]]; then
        printf '[ERROR] - [Essentials] - a previous init failed; this shell is not resumed.\n' >&2
        return 1
    fi

    # The caller owns this array. It is not assigned in this file.
    local -n _ess_cfg=essentials_config
    local _ess_decl
    # shellcheck disable=SC2154
    _ess_decl="$(declare -p essentials_config 2>/dev/null)" || {
        printf '[ERROR] - [Essentials] - essentials_config must be an associative array.\n' >&2
        return 1
    }
    [[ "$_ess_decl" == declare\ -A\ * || "$_ess_decl" == declare\ -gA\ * ]] || {
        printf '[ERROR] - [Essentials] - essentials_config must be an associative array.\n' >&2
        return 1
    }

    local -A _ess_known=()
    local _ess_name
    for _ess_name in "${_ESSENTIALS_MODULE_ORDER[@]}"; do
        _ess_known["$_ess_name"]=1
    done

    local -a _ess_tokens=()
    local -A _ess_want=()
    if [[ -v '_ess_cfg[ESSENTIALS_MODULES]' ]]; then
        local _ess_raw="${_ess_cfg[ESSENTIALS_MODULES]}"
        local _ess_flat="${_ess_raw//[$'\t\n']/ }"
        # shellcheck disable=SC2206
        _ess_tokens=(${_ess_flat})
        local _ess_token
        for _ess_token in "${_ess_tokens[@]}"; do
            if [[ "$_ess_token" == bashVersion ]]; then
                printf '[ERROR] - [Essentials] - bashVersion is not a module name.\n' >&2
                return 1
            fi
            if [[ "$_ess_token" == logger ]]; then
                continue
            fi
            if [[ ! "$_ess_token" =~ ^[A-Za-z][A-Za-z0-9]*$ || -z "${_ess_known[$_ess_token]:-}" ]]; then
                printf '[ERROR] - [Essentials] - unknown module: %s\n' "$_ess_token" >&2
                return 1
            fi
            _ess_want["$_ess_token"]=1
        done
    else
        for _ess_name in "${_ESSENTIALS_MODULE_ORDER[@]}"; do
            _ess_want["$_ess_name"]=1
        done
    fi

    local _ess_changed=1 _ess_dep
    while ((_ess_changed)); do
        _ess_changed=0
        for _ess_name in "${_ESSENTIALS_MODULE_ORDER[@]}"; do
            [[ -n "${_ess_want[$_ess_name]:-}" ]] || continue
            for _ess_dep in ${_ESSENTIALS_MODULE_DEPS[$_ess_name]-}; do
                if [[ -z "${_ess_want[$_ess_dep]:-}" ]]; then
                    _ess_want["$_ess_dep"]=1
                    _ess_changed=1
                fi
            done
        done
    done

    local -a _ess_closure=()
    for _ess_name in "${_ESSENTIALS_MODULE_ORDER[@]}"; do
        [[ -n "${_ess_want[$_ess_name]:-}" ]] && _ess_closure+=("$_ess_name")
    done
    local _ess_closure_text="${_ess_closure[*]-}"

    if [[ "${__ESSENTIALS_LOAD_STATE:-}" == ready ]]; then
        local _ess_snap
        _ess_snap="$(_essentials_config_snapshot)"
        if [[ "$_ess_closure_text" == "${__ESSENTIALS_CLOSURE}" && "$_ess_snap" == "${__ESSENTIALS_CONFIG_SNAP}" ]]; then
            return 0
        fi
        printf '[ERROR] - [Essentials] - init already completed with a different module list or config.\n' >&2
        return 1
    fi

    # rootReexec binds this name with local -n scriptArgs="originalArgs".
    # shellcheck disable=SC2034
    local -a originalArgs=("$@")
    local current_dir
    current_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)" || return 1

    _loadEssential() {
        local file=$1
        # shellcheck disable=SC1090
        source "${current_dir}/${file}" && return 0
        echo "[Essentials] [FATAL] - Failed to source ${file}" >&2
        return 1
    }

    __ESSENTIALS_LOAD_STATE=failed

    # shellcheck source=./bashVersion/bashVersion.sh
    _loadEssential "bashVersion/bashVersion.sh" || { unset -f _loadEssential; return 1; }

    # Non-root re-exec logs to the console only. The root process creates the directory.
    # shellcheck disable=SC2034
    __ESSENTIALS_LOG_CONSOLE_ONLY=0
    if [[ -n "${_ess_want[rootReexec]:-}" && $EUID -ne 0 && "${_ess_cfg[ROOTREEXEC_ROOT]:-false}" == true ]]; then
        __ESSENTIALS_LOG_CONSOLE_ONLY=1
    fi

    # shellcheck source=./logger/logger.sh
    _loadEssential "logger/logger.sh" || { unset -f _loadEssential; return 1; }
    logger_scopeCreate "Essentials Warm Up" "internal_essentials" || echo "Failed to create logger scope" >&2
    debug "Essentials Warm Up: logger scope created"

    for _ess_name in "${_ess_closure[@]}"; do
        # shellcheck disable=SC1090
        _loadEssential "${_ess_name}/${_ess_name}.sh" || { unset -f _loadEssential; return 1; }
    done

    __ESSENTIALS_CLOSURE="$_ess_closure_text"
    __ESSENTIALS_CONFIG_SNAP="$(_essentials_config_snapshot)"
    __ESSENTIALS_LOAD_STATE=ready
    debug "Essentials Warm Up: completed"
    unset -f _loadEssential
    return 0
}
