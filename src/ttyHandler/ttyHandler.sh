#!/usr/bin/env bash
# ==================================================================================================
# BashFoundry - TTY
# ::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
# Date:          Created: 2026-09-18 | Modified: 2026-09-24
# Description:   Keyboard mode for the session: cooked, hidden, a single key, or discarded input.
# ==================================================================================================

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then echo "This script must be sourced, not run directly." >&2; exit 1; fi

_essentials_tty_init() {
    _essentials_init_isDone ttyHandler && return 0

    local -n config="essentials_config"
    local prio="${config[TTY_EXIT_PRIORITY]:-10}"
    if ! [[ "$prio" =~ ^[0-9]+$ ]]; then
        error "Tty: invalid TTY_EXIT_PRIORITY: ${prio}"
        return 1
    fi

    local allow="${config[TTY_ALLOW_SUSPEND]:-false}"
    case "$allow" in
        true|false) ;;
        *)
            error "Tty: invalid TTY_ALLOW_SUSPEND: ${allow}"
            return 1
            ;;
    esac

    declare -g __TTY_EXIT_PRIORITY="$prio"
    declare -g __TTY_ALLOW_SUSPEND="$allow"
    declare -g __TTY_GUARD=0
    declare -g __TTY_STTY=""
    declare -g __TTY_DEPTH=0
    declare -g __TTY_POLICY=cooked
    declare -g __TTY_READ_TICK=""
    declare -g __TTY_TICK_HOOK=""
    declare -g __TTY_READING=0
    declare -g __TTY_ALLOW_BODY=""
    declare -gA __TTY_ALLOW_SET=()

    # shellcheck source=./tty_controller.sh
    _loadEssential "ttyHandler/tty_controller.sh"
    # shellcheck source=./tty_presets.sh
    _loadEssential "ttyHandler/tty_presets.sh"

    if declare -f eventRegister &>/dev/null; then
        eventRegister exit tty_restore "${__TTY_EXIT_PRIORITY}" || return 1
    fi
    if [[ "$allow" == false ]] && declare -f trapRegister >/dev/null; then
        trapRegister TSTP _tty_onSuspend || return 1
    fi

    _essentials_init_mark ttyHandler
}
_essentials_tty_init || return 1
