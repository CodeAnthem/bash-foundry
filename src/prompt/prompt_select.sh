#!/usr/bin/env bash
# ==================================================================================================
# BashFoundry - Prompt - Select
# ::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
# Date:          Created: 2026-09-21 | Modified: 2026-09-24
# Description:   Single-choice menu.
# ==================================================================================================

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then echo "This script must be sourced, not run directly." >&2; exit 1; fi

_ui_promptSelect() {
    _ui_promptMenuRun
}
