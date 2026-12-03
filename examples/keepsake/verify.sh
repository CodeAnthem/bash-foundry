#!/usr/bin/env bash
# Exercise Keepsake. A zero exit from the program alone is not the result.
set -euo pipefail

here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd -- "${here}/../.." && pwd)"
interp="${BASH:-bash}"
fail() {
    printf 'verify: %s\n' "$*" >&2
    exit 1
}

need() {
    local path="$1"
    [[ -e "$path" ]] || fail "missing $path"
}

absent() {
    local path="$1"
    [[ ! -e "$path" ]] || fail "still present $path"
}

no_session() {
    local home="$1" found=""
    found="$(find "$home" -maxdepth 1 -type d -name 'keepsake_*' -print -quit)"
    [[ -z "$found" ]] || fail "session remained: $found"
}

wrapper="$(mktemp)"
cat >"$wrapper" <<'EOF'
#!/usr/bin/env bash
set +e
before="$(stty -g)"
"$1" "$2"
rc=$?
after="$(stty -g)"
if [[ "$before" == "$after" ]]; then
    printf '\nSTTY match\n'
else
    printf '\nSTTY differ\n'
fi
exit "$rc"
EOF
chmod +x "$wrapper"

drive() {
    local mode="$1" home="$2"
    shift 2
    python3 "${here}/drive.py" "$mode" "$interp" "$1" "$home" "$wrapper"
}

printf 'verify: direct pack\n' >&2
direct="$(mktemp -d)"
KEEPSAKE_HOME="$direct" "$interp" "${here}/keepsake.sh" pack notes
need "${direct}/archives/notes/alpha.txt"
[[ "$(cat "${direct}/archives/notes/alpha.txt")" == "alpha" ]] || fail "alpha text"
[[ "$(cat "${direct}/archives/notes/MANIFEST")" == *'version 0.1.0'* ]] || fail "manifest"
need "${direct}/packed"
need "${direct}/logs/compose.log"
no_session "$direct"
absent "${direct}/chrome-on"
set +e
KEEPSAKE_HOME="$direct" "$interp" "${here}/keepsake.sh" pack 'bad/name' >"${direct}/bad.out" 2>"${direct}/bad.err"
bad_rc=$?
set -e
[[ "$bad_rc" -eq 1 ]] || fail "bad name rc=$bad_rc"
grep -q 'invalid archive name' "${direct}/bad.err" || fail "bad name did not warn"
absent "${direct}/archives/bad"
printf 'keep\n' >"${direct}/keep"
for bad in . ..; do
    set +e
    KEEPSAKE_HOME="$direct" "$interp" "${here}/keepsake.sh" pack "$bad" >"${direct}/dot.out" 2>"${direct}/dot.err"
    dot_rc=$?
    KEEPSAKE_HOME="$direct" "$interp" "${here}/keepsake.sh" list "$bad" >"${direct}/list.out" 2>"${direct}/list.err"
    list_rc=$?
    set -e
    [[ "$dot_rc" -eq 1 ]] || fail "pack ${bad} rc=$dot_rc"
    [[ "$list_rc" -eq 1 ]] || fail "list ${bad} rc=$list_rc"
    grep -q 'invalid archive name' "${direct}/dot.err" || fail "pack ${bad} did not warn"
    grep -q 'invalid archive name' "${direct}/list.err" || fail "list ${bad} did not warn"
done
[[ "$(cat "${direct}/keep")" == "keep" ]] || fail "dotdot removed a neighbour"
need "${direct}/src/alpha.txt"
need "${direct}/archives/notes/alpha.txt"

printf 'verify: version refusal\n' >&2
set +e
version_err="$("$interp" "${here}/keepsake.sh" --require 9 0 2>&1 >/dev/null)"
version_rc=$?
set -e
[[ "$version_rc" -eq 1 ]] || fail "version rc=$version_rc"
[[ "$version_err" == *'BashVersion'* ]] || fail "version stderr"

printf 'verify: interactive pack\n' >&2
happy="$(mktemp -d)"
set +e
happy_out="$(drive happy "$happy" "${here}/keepsake.sh" 2>&1)"
happy_rc=$?
set -e
[[ "$happy_rc" -eq 0 ]] || fail "interactive rc=$happy_rc"
[[ "$happy_out" == *'STTY match'* ]] || fail "interactive terminal"
[[ "$happy_out" == *'Invalid selection.'* ]] || fail "invalid selection not shown"
[[ "$happy_out" == *'invalid archive name'* ]] || fail "invalid name not shown"
[[ "$happy_out" == *'Replace notes?'* ]] || fail "confirm not shown"
need "${happy}/archives/notes/alpha.txt"
need "${happy}/archives/notes/MANIFEST"
need "${happy}/chrome-on"
need "${happy}/packed"
no_session "$happy"
# The source changed after the first pack. Declining replace keeps the old bytes.
[[ "$(cat "${happy}/src/alpha.txt")" == "changed" ]] || fail "source was not changed"
[[ "$(cat "${happy}/archives/notes/alpha.txt")" == "alpha" ]] || fail "declined replace rewrote the archive"

printf 'verify: cancel\n' >&2
cancel="$(mktemp -d)"
set +e
cancel_out="$(drive cancel "$cancel" "${here}/keepsake.sh" 2>&1)"
cancel_rc=$?
set -e
[[ "$cancel_rc" -eq 130 ]] || fail "cancel rc=$cancel_rc output=$(printf '%q' "$cancel_out")"
[[ "$cancel_out" == *'STTY match'* ]] || fail "cancel terminal"
absent "${cancel}/archives/notes"
no_session "$cancel"

printf 'verify: unreadable source\n' >&2
broken="$(mktemp -d)"
mkdir -p -- "${broken}/src"
printf 'secret\n' >"${broken}/src/secret.txt"
chmod 000 "${broken}/src/secret.txt"
set +e
broken_out="$(drive fail "$broken" "${here}/keepsake.sh" 2>&1)"
broken_rc=$?
set -e
chmod 644 "${broken}/src/secret.txt" || true
[[ "$broken_rc" -eq 1 ]] || fail "unreadable rc=$broken_rc"
[[ "$broken_out" == *'STTY match'* ]] || fail "failure terminal"
absent "${broken}/archives/notes/MANIFEST"
no_session "$broken"

printf 'verify: root re-exec\n' >&2
[[ "$(id -u)" -ne 0 ]] || fail "this check must start unprivileged"
reexec_home="$(mktemp -d)"
# sudo resolves bash on secure_path, not PATH. Point that bash at this interpreter.
cat >"${reexec_home}/bash" <<EOF
#!/bin/sh
exec $(printf '%q' "$interp") "\$@"
EOF
chmod +x "${reexec_home}/bash"
set +e
sudo -n install -m 755 "${reexec_home}/bash" /usr/local/bin/bash 2>"${reexec_home}/install.err"
install_rc=$?
set -e
[[ "$install_rc" -eq 0 ]] || fail "pinned bash is not on sudo's path rc=$install_rc stderr=$(printf '%q' "$(cat "${reexec_home}/install.err")")"
set +e
reexec_out="$(TMPDIR="$reexec_home" "$interp" "${root}/examples/rootReexec/rootReexec.sh" --enable 2>"${reexec_home}/err")"
reexec_rc=$?
set -e
[[ "$reexec_rc" -eq 0 ]] || fail "re-exec rc=$reexec_rc stderr=$(printf '%q' "$(cat "${reexec_home}/err")")"
[[ "$reexec_out" == *'euid 0'* ]] || fail "re-exec did not continue as root"
[[ "$reexec_out" == *'continued as root'* ]] || fail "re-exec did not come back through sudo"
grep -q 'Root required' "${reexec_home}/err" || fail "re-exec did not ask for root"

printf 'verify: sudo refusal\n' >&2
stub="$(mktemp -d)"
cat >"${stub}/sudo" <<'EOF'
#!/bin/sh
printf 'sudo: a password is required\n' >&2
exit 1
EOF
chmod +x "${stub}/sudo"
set +e
refuse_out="$(PATH="${stub}:${PATH}" TMPDIR="$reexec_home" "$interp" "${root}/examples/rootReexec/rootReexec.sh" --enable 2>"${reexec_home}/refuse.err")"
refuse_rc=$?
set -e
[[ "$refuse_rc" -ne 0 ]] || fail "sudo refusal exited 0"
[[ "$refuse_out" != *'euid 0'* ]] || fail "sudo refusal reported root"
[[ "$refuse_out" != *'continued as root'* ]] || fail "sudo refusal counted as escalation"
grep -q 'Root required' "${reexec_home}/refuse.err" || fail "refusal did not attempt re-exec"
grep -q 'password is required' "${reexec_home}/refuse.err" || fail "refusal was not sudo"

off_out="$(TMPDIR="$reexec_home" "$interp" "${root}/examples/rootReexec/rootReexec.sh")"
[[ "$off_out" == *'root re-exec is off'* ]] || fail "disabled re-exec"

printf 'verify: multiline interrupt\n' >&2
mark="$(mktemp -d)"
set +e
multi_out="$(MULTILINE_MARK="$mark" drive interrupt "$mark" "${root}/examples/prompt/multiline-interrupt.sh" 2>&1)"
multi_rc=$?
set -e
[[ "$multi_rc" -eq 130 ]] || fail "multiline rc=$multi_rc output=$(printf '%q' "$multi_out")"
[[ "$multi_out" == *'STTY match'* ]] || fail "multiline terminal was not restored"
[[ "$(grep -c 1 "${mark}/int" 2>/dev/null || true)" -eq 1 ]] || fail "interrupt hook count"
[[ "$(grep -c 1 "${mark}/exit" 2>/dev/null || true)" -eq 1 ]] || fail "exit hook count"
[[ "$(grep -c 1 "${mark}/exitError" 2>/dev/null || true)" -eq 1 ]] || fail "exitError hook count"

rm -rf -- "$direct" "$happy" "$cancel" "$broken" "$reexec_home" "$stub" "$mark" "$wrapper"
printf 'verify: ok\n' >&2
