#!/usr/bin/env bash
# ==================================================================================================
# BashFoundry - Loader
# ::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
# Date:          Created: 2026-08-06 | Modified: 2026-09-27
# ==================================================================================================

# Block Script Execution
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then echo "This script must be sourced, not run directly." >&2; exit 1; fi

# One store for feature init. A second source returns before repeating side effects.
# -g: this file is sourced from a function. Do not re-declare; that would wipe marks.
if ! declare -p __ESSENTIALS_INIT >/dev/null 2>&1; then
    declare -gA __ESSENTIALS_INIT=()
fi

_essentials_init_isDone() {
    [[ "${__ESSENTIALS_INIT[$1]:-}" == 1 ]]
}

_essentials_init_mark() {
    __ESSENTIALS_INIT[$1]=1
}

essentials_init() {
    # Later files use Bash 5.3 syntax. This file still parses on older Bash,
    # so the refusal runs before those files are sourced.
    if (( BASH_VERSINFO[0] < 5 || (BASH_VERSINFO[0] == 5 && BASH_VERSINFO[1] < 3) )); then
        printf '[ERROR] - [BashVersion] - requires Bash 5.3 or newer (found %s).\n' "${BASH_VERSION}" >&2
        return 1
    fi
    # rootReexec binds this name with local -n scriptArgs="originalArgs".
    # shellcheck disable=SC2034
    local -a originalArgs=("$@")
    local current_dir
    current_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)" || exit 1

    _loadEssential() {
        local file=$1
        # essentials_init passes a fixed path. ShellCheck cannot follow the variable.
        # shellcheck disable=SC1090
        source "${current_dir}/${file}" && return 0
        echo "[Essentials] [FATAL] - Failed to source ${file}" >&2
        exit 1
    }

    # Order is dependency order. rootReexec may exec sudo and replace this
    # process, so only the version gate and the logger run before it. Traps
    # and everything below are installed on the process that continues.

    # Refuse an old Bash before any later file is parsed.
    # shellcheck source=./bashVersion/bashVersion.sh
    _loadEssential "bashVersion/bashVersion.sh"

    # No feature dependencies, so the re-exec path can already log.
    # Logger init leaves internal_compose current; the scope below replaces it.
    # shellcheck source=./logger/logger.sh
    _loadEssential "logger/logger.sh"
    logger_scopeCreate "Essentials Warm Up" "internal_essentials" || echo "Failed to create logger scope" >&2
    debug "Essentials Warm Up: logger scope created"

    # May exec and not return. Later modules do not exist on that path.
    # shellcheck source=./rootReexec/rootReexec.sh
    _loadEssential "rootReexec/rootReexec.sh"

    # Sources *.sh trees into this shell. Needs the logger. No hooks, so the bus can follow.
    # shellcheck source=./importer/importer.sh
    _loadEssential "importer/importer.sh"

    # Bus before anything that registers a hook. Traps do not survive the exec above.
    # shellcheck source=./eventBus/eventBus.sh
    _loadEssential "eventBus/eventBus.sh"

    # shellcheck source=./trapBridge/trapBridge.sh
    _loadEssential "trapBridge/trapBridge.sh"

    # Name, keyboard policy, and scratch dir. The screen features below read these.
    # shellcheck source=./scriptInfo/scriptInfo.sh
    _loadEssential "scriptInfo/scriptInfo.sh"

    # shellcheck source=./ttyHandler/ttyHandler.sh
    _loadEssential "ttyHandler/ttyHandler.sh"

    # shellcheck source=./sessionDir/sessionDir.sh
    _loadEssential "sessionDir/sessionDir.sh"

    # Format toolkit, then the bar, the frame, the task line, and prompts.
    # chrome needs ui, progress, and tty. prompt needs ui and tty.
    # shellcheck source=./ui/ui.sh
    _loadEssential "ui/ui.sh"

    # shellcheck source=./progress/progress.sh
    _loadEssential "progress/progress.sh"

    # shellcheck source=./chrome/chrome.sh
    _loadEssential "chrome/chrome.sh"

    # shellcheck source=./task/task.sh
    _loadEssential "task/task.sh"

    # Finished stderr line. Asks task if a line is open, so task is already loaded.
    # shellcheck source=./console/console.sh
    _loadEssential "console/console.sh"

    # shellcheck source=./prompt/prompt.sh
    _loadEssential "prompt/prompt.sh"

    debug "Essentials Warm Up: completed"
    unset -f _loadEssential
    return 0
}
