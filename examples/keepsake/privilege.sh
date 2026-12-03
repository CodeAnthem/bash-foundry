#!/usr/bin/env bash
# Genuine unprivileged-to-root re-exec. Refuses to run outside the private namespace.
set -euo pipefail

here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd -- "${here}/../.." && pwd)"
fail() {
    printf 'privilege: %s\n' "$*" >&2
    exit 1
}

if [[ "${KEEPSAKE_ISOLATED:-}" != 1 || -z "${KEEPSAKE_NONCE:-}" ]]; then
    fail "refused outside the isolated namespace"
fi
if [[ ! -f /usr/local/bin/bash ]]; then
    fail "isolated interpreter is missing"
fi
if ! grep -F -q -- "$KEEPSAKE_NONCE" /usr/local/bin/bash; then
    fail "interpreter is not the isolated one"
fi

start="$(id -u)"
printf 'privilege: start euid %s\n' "$start" >&2
[[ "$start" -ne 0 ]] || fail "started as root"

expected="$("$BASH" -c 'printf "%s.%s.%s" "${BASH_VERSINFO[0]}" "${BASH_VERSINFO[1]}" "${BASH_VERSINFO[2]}"')"
work="$(mktemp -d)"
cleanup() {
    rm -rf -- "$work"
}
trap cleanup EXIT

set +e
reexec_out="$(TMPDIR="$work" "$BASH" "${root}/examples/rootReexec/rootReexec.sh" --enable 2>"${work}/err")"
reexec_rc=$?
set -e
printf 'privilege: status %s\n' "$reexec_rc" >&2
[[ "$reexec_rc" -eq 0 ]] || fail "re-exec rc=$reexec_rc stderr=$(printf '%q' "$(cat "${work}/err")")"
printf '%s\n' "$reexec_out" | grep -qx 'euid 0' || fail "did not continue as root"
printf '%s\n' "$reexec_out" | grep -F -q 'continued as root' || fail "did not come back through sudo"
printf '%s\n' "$reexec_out" | grep -qx "bash ${expected}" || fail "interpreter was not ${expected}"
printf '%s\n' "$reexec_out" | grep -qx 'args --enable' || fail "original arguments were not kept"
grep -q 'Root required' "${work}/err" || fail "did not ask for root"
[[ "$(id -u)" -eq "$start" ]] || fail "caller euid changed"
printf 'privilege: interpreter %s\n' "$expected" >&2
printf 'privilege: args --enable\n' >&2
printf 'privilege: ok\n' >&2
