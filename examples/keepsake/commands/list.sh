#!/usr/bin/env bash
# Sourced by Keepsake. Shows one archive.

keepsake_list() {
    local label="$1"
    local dest="${KEEPSAKE_ARCHIVES}/${label}"
    local file=""
    [[ "$label" =~ ^[A-Za-z0-9._-]+$ ]] || {
        ui_warn "invalid archive name"
        return 1
    }
    [[ -d "$dest" ]] || {
        ui_warn "no such archive"
        return 1
    }
    ui_h "Archive ${label}"
    ui_kv "present" "$(ui_formatBool true)"
    ui_indentPush
    while IFS= read -r file; do
        ui_b "${file##*/}"
    done < <(find "$dest" -type f ! -name MANIFEST | LC_ALL=C sort)
    ui_indentPop
    if [[ -f "${dest}/MANIFEST" ]]; then
        ui_kv "manifest" "$(logger_scopeGetCurrent)"
    fi
    return 0
}
