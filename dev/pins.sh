# Tool pins for BashFoundry development. Not a runtime dependency.
# Sourced by dev/tools.sh and dev/selftest.sh. ShellCheck cannot see those reads.
# shellcheck disable=SC2034

# ShellCheck 0.11.0 linux x86_64 tarball.
# SHA-256 matches the GitHub release asset digest and two local downloads.
# That digest is GitHub's hash of the hosted asset, not a maintainer signature.
SHELLCHECK_VERSION=0.11.0
SHELLCHECK_URL=https://github.com/koalaman/shellcheck/releases/download/v0.11.0/shellcheck-v0.11.0.linux.x86_64.tar.xz
SHELLCHECK_SHA256=8c3be12b05d5c177a04c29e3c78ce89ac86f1595681cab149b65b97c4e227198

# Published BashProbe v0.3.0. Tag v0.3.0. Tree matches 646e443.
BASHPROBE_REPO=https://github.com/CodeAnthem/bash-probe.git
BASHPROBE_SHA=bbfbd9207084f075afc4057085cbfbccd55064a9
BASHPROBE_TREE=c96afd2f069c7f70c59b9a6202fff03f70eadc16
