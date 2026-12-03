#!/usr/bin/env bash
# Interactive backup of a synthetic note directory.
set -euo pipefail

here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd -- "${here}/../.." && pwd)"
KEEPSAKE_HOME="${KEEPSAKE_HOME:-$(mktemp -d)}"
KEEPSAKE_ARCHIVES="${KEEPSAKE_HOME}/archives"
mkdir -p -- "${KEEPSAKE_HOME}/src" "${KEEPSAKE_HOME}/logs" "$KEEPSAKE_ARCHIVES"
export KEEPSAKE_HOME KEEPSAKE_ARCHIVES

if [[ -z "$(find "${KEEPSAKE_HOME}/src" -type f -print -quit)" ]]; then
    printf 'alpha\n' >"${KEEPSAKE_HOME}/src/alpha.txt"
    printf 'beta\n' >"${KEEPSAKE_HOME}/src/beta.txt"
fi

# shellcheck disable=SC2034
declare -A essentials_config=(
    [SCRIPTINFO_DIR]="$here"
    [SCRIPTINFO_NAME]="Keepsake"
    [SCRIPTINFO_VERSION]="0.1.0"
    [LOG_ROOT]="${KEEPSAKE_HOME}/logs"
    [LOG_COLOR]=false
    [RUNTIME_BASE]="$KEEPSAKE_HOME"
    [RUNTIME_PREFIX]="keepsake"
    [ROOTREEXEC_ROOT]=false
    [TRAP_PRESETS]=true
    [UI_MODE]=plain
    [UI_NO_CLEAR]=true
)
# shellcheck source=../../src/essentials.sh
source "${root}/src/essentials.sh"
essentials_init || exit 1

if [[ "${1:-}" == --require ]]; then
    bashVersion_check "${2:?}" "${3:?}"
    exit $?
fi
bashVersion_check 5 3 || exit 1

keepsake_on_clean() {
    runtime_purgeAll || warn "scratch directory remained"
    return 0
}
keepsake_on_fail() {
    runtime_purgeAll || warn "scratch directory remained"
    return 0
}
keepsake_on_int() {
    warn "interrupted"
    trapRequestExit 130
}

keepsake_label_ok() {
    local label="$1"
    [[ "$label" =~ ^[A-Za-z0-9._-]+$ ]] || return 1
    [[ "$label" != "." && "$label" != ".." ]] || return 1
    return 0
}

eventRegister exitClean keepsake_on_clean 90
eventRegister exitError keepsake_on_fail 90
trapRegister INT keepsake_on_int 5
import_dir "${here}/commands" --depth 0 --ignore 'draft-*'
eventCreate keepsake.packed
eventRegister keepsake.packed keepsake_on_packed 10
logger_scopeCreate "Backup" backup
logger_scopeCreate "Files" files
logger_isLevel info >/dev/null

tty_guardEnable
ui_section "notes"

keepsake_finish_frame() {
    if declare -f chrome_isOn >/dev/null && chrome_isOn; then
        chrome_end
    fi
}

if [[ "${1:-}" == pack ]]; then
    keepsake_pack "${2:?}" || exit $?
    keepsake_finish_frame
    exit 0
fi
if [[ "${1:-}" == list ]]; then
    keepsake_list "${2:?}" || exit $?
    keepsake_finish_frame
    exit 0
fi

if [[ ! -t 0 ]]; then
    keepsake_pack notes
    keepsake_list notes
    keepsake_finish_frame
    exit 0
fi

tty_ok || exit 1
chrome_begin "Keepsake"
if chrome_isOn; then
    printf 'on\n' >"${KEEPSAKE_HOME}/chrome-on"
    chrome_setSubtitle "synthetic notes"
fi

# shellcheck disable=SC2034
declare -a keepsake_actions=( 'pack|Pack' 'list|List' 'quit|Quit' )

while true; do
    prompt --type select --message "What now" --options keepsake_actions || exit $?
    case "$UI_PROMPT_RESULT" in
        pack)
            while true; do
                prompt --type text --message "Archive name" || exit $?
                label="$UI_PROMPT_RESULT"
                if ! keepsake_label_ok "$label"; then
                    ui_warn "invalid archive name"
                    continue
                fi
                dest="${KEEPSAKE_ARCHIVES}/${label}"
                if [[ -e "$dest" ]]; then
                    prompt --type confirm --message "Replace ${label}?" --default n || exit $?
                    [[ "$UI_PROMPT_RESULT" == y ]] || break
                    rm -rf -- "$dest"
                fi
                keepsake_pack "$label" || exit $?
                break
            done
            ;;
        list)
            prompt --type text --message "Archive name" || exit $?
            keepsake_list "$UI_PROMPT_RESULT" || true
            ;;
        quit)
            keepsake_finish_frame
            exit 0
            ;;
    esac
done
