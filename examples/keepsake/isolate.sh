#!/usr/bin/env bash
# Private mount namespace for the root re-exec. The host interpreter is not replaced.
set -euo pipefail

here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=host-bash.sh
source "${here}/host-bash.sh"
interp="${BASH:-bash}"
fail() {
    printf 'isolate: %s\n' "$*" >&2
    exit 1
}

[[ "$(id -u)" -ne 0 ]] || fail "launcher must start unprivileged"
stage="$(mktemp -d)"
work="$(mktemp -d)"
cleanup() {
    rm -rf -- "$stage" "$work"
}
trap cleanup EXIT

nonce="$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')"
[[ -n "$nonce" ]] || fail "could not make a namespace nonce"
cat >"${stage}/bash" <<EOF
#!/bin/sh
# keepsake-isolated ${nonce}
exec $(printf '%q' "$interp") "\$@"
EOF
chmod 755 "${stage}/bash"

cat >"${work}/enter.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
stage="$1"
nonce="$2"
uid="$3"
gid="$4"
interp="$5"
script="$6"
mount --bind -- "$stage" /usr/local/bin
mount -o remount,bind,exec -- /usr/local/bin
grep -F -q -- "$nonce" /usr/local/bin/bash
printf 'isolate: bind on /usr/local/bin in a private mount namespace\n' >&2
exec setpriv --reuid="$uid" --regid="$gid" --init-groups --ambient-caps=-all --inh-caps=-all \
    env -u SUDO_UID -u SUDO_GID -u SUDO_USER -u SUDO_COMMAND \
    KEEPSAKE_ISOLATED=1 KEEPSAKE_NONCE="$nonce" \
    "$interp" "$script"
EOF

before="$(host_bash_stamp)"
set +e
sudo -n unshare --mount --propagation private -- \
    bash -- "${work}/enter.sh" "$stage" "$nonce" "$(id -u)" "$(id -g)" "$interp" "${here}/privilege.sh"
iso_rc=$?
set -e
after="$(host_bash_stamp)"
[[ "$after" == "$before" ]] || fail "host interpreter changed"
[[ "$iso_rc" -eq 0 ]] || fail "isolated re-exec exited ${iso_rc}"
printf 'isolate: host interpreter unchanged\n' >&2
printf 'isolate: namespace closed\n' >&2
