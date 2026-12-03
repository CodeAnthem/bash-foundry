#!/usr/bin/env bash
# Local checks: no installed interpreter changes, and privilege runs only when isolated.
set -euo pipefail

here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd -- "${here}/../.." && pwd)"
# shellcheck source=host-bash.sh
source "${here}/host-bash.sh"
interp="${BASH:-bash}"
fail() {
    printf 'guard: %s\n' "$*" >&2
    exit 1
}

if grep -n -E '/usr/local/bin|sudo -|[^[:alnum:]_]install[[:space:]]' "${here}/verify.sh"; then
    fail "verify.sh reaches sudo or the installed interpreter"
fi
grep -q -- '--propagation private' "${here}/isolate.sh" || fail "isolation is not a private mount namespace"
grep -q -- 'mount --bind' "${here}/isolate.sh" || fail "isolation does not bind the interpreter"
grep -q '^integration keepsake/privilege.sh$' "${root}/examples/CLASS" || fail "privilege.sh is not held back"
grep -q '^integration keepsake/isolate.sh$' "${root}/examples/CLASS" || fail "isolate.sh is not held back"
grep -q '^integration keepsake/verify.sh$' "${root}/examples/CLASS" || fail "verify.sh is not held back"
grep -q 'examples/keepsake/isolate.sh' "${root}/.github/workflows/ci.yml" || fail "CI does not run the isolated re-exec"
grep -q 'examples/keepsake/isolate.sh' "${root}/.github/workflows/release.yml" || fail "release does not run the isolated re-exec"

before="$(host_bash_stamp)"
work="$(mktemp -d)"
cleanup() {
    rm -rf -- "$work"
}
trap cleanup EXIT

set +e
bare_out="$("$interp" "${here}/privilege.sh" 2>"${work}/bare.err")"
bare_rc=$?
forged_out="$(KEEPSAKE_ISOLATED=1 KEEPSAKE_NONCE=keepsake-isolated-not-mounted "$interp" "${here}/privilege.sh" 2>"${work}/forged.err")"
forged_rc=$?
set -e
[[ "$bare_rc" -ne 0 ]] || fail "privilege ran without isolation"
grep -q 'refused outside the isolated namespace' "${work}/bare.err" || fail "bare refusal was not labeled"
[[ "$bare_out" != *'euid 0'* && "$bare_out" != *'continued as root'* ]] || fail "bare privilege escalated"
[[ "$forged_rc" -ne 0 ]] || fail "forged isolation ran"
grep -E -q 'isolated interpreter is missing|interpreter is not the isolated one' "${work}/forged.err" || fail "forged isolation was not labeled"
[[ "$forged_out" != *'euid 0'* && "$forged_out" != *'continued as root'* ]] || fail "forged isolation escalated"
[[ "$(host_bash_stamp)" == "$before" ]] || fail "guard changed the installed interpreter"
printf 'guard: ok\n' >&2
