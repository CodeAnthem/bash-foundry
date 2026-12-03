# Stamp of the installed interpreter. Absence is a stamp. This file does not change it.
host_bash_stamp() {
    local path="/usr/local/bin/bash"
    if [[ -e "$path" || -L "$path" ]]; then
        stat -c '%d %i %s %F' -- "$path"
        printf '\n'
        if [[ -L "$path" ]]; then
            readlink -n -- "$path"
            printf '\n'
        elif [[ -f "$path" ]]; then
            sha256sum -- "$path"
        fi
    else
        printf 'absent\n'
    fi
}
