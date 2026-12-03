#!/usr/bin/env bash
# Sourced by Keepsake. Copies the synthetic notes into one archive.

keepsake_on_packed() {
    printf '%s\n' "$1" >"${KEEPSAKE_HOME}/packed"
    logger_scopeAppend "packed $1" backup
}

keepsake_pack() {
    local label="$1"
    local dest="${KEEPSAKE_ARCHIVES}/${label}"
    local stage="" file="" name="" count=0 index=0
    local -a files=()

    [[ "$label" =~ ^[A-Za-z0-9._-]+$ ]] || {
        ui_warn "invalid archive name"
        return 1
    }
    if [[ -e "$dest" ]]; then
        ui_warn "archive already exists"
        return 2
    fi

    runtime_subdirCreate stage
    stage="$(runtime_getPath stage)"
    while IFS= read -r file; do
        files+=("$file")
    done < <(find "${KEEPSAKE_HOME}/src" -type f | LC_ALL=C sort)
    ((${#files[@]} > 0)) || {
        ui_warn "nothing to pack"
        runtime_purge stage
        return 1
    }

    taskStart "Pack ${label}"
    progress_begin "${#files[@]}" "Pack"
    for file in "${files[@]}"; do
        name="${file##*/}"
        if ! cp -- "$file" "${stage}/${name}"; then
            progress_cancel
            taskFail "Pack ${label}"
            logger_markError
            error "could not copy ${name}"
            runtime_purge stage || true
            return 1
        fi
        console_writeErr "copied ${name}"
        index=$((index + 1))
        progress_set "$index" "Pack ${name}"
        logger_scopeSet files
        info "copied ${name}" file
        count=$index
    done
    progress_end "Pack"
    mkdir -p -- "$dest"
    cp -a -- "${stage}/." "$dest/"
    {
        printf 'name %s\n' "$label"
        printf 'version %s\n' "$(scriptInfo_get_version)"
        printf 'files %s\n' "$count"
        printf 'log %s\n' "$(logger_scopeGetPath files)"
    } >"${dest}/MANIFEST"
    runtime_purge stage
    taskOk "Pack ${label}"
    logger_scopeSet backup
    info "packed ${label}"
    eventRun keepsake.packed "$label"
    logger_compose "Keepsake" backup files
    return 0
}
