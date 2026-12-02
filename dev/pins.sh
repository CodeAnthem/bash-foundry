# Tool pins for BashFoundry development. Not a runtime dependency.
# Sourced by dev/tools.sh and dev/selftest.sh. ShellCheck cannot see those reads.
# shellcheck disable=SC2034

# ShellCheck 0.11.0 linux x86_64 tarball.
# SHA-256 matches the GitHub release asset digest and two local downloads.
# That digest is GitHub's hash of the hosted asset, not a maintainer signature.
SHELLCHECK_VERSION=0.11.0
SHELLCHECK_URL=https://github.com/koalaman/shellcheck/releases/download/v0.11.0/shellcheck-v0.11.0.linux.x86_64.tar.xz
SHELLCHECK_SHA256=8c3be12b05d5c177a04c29e3c78ce89ac86f1595681cab149b65b97c4e227198

# GNU bash-5.3.tar.gz from ftp.gnu.org.
# The .sig is a good signature by Chet Ramey <chet@cwru.edu>,
# DSA fingerprint 7C01 35FB 088A AF6C 66C6 50B9 BB58 69F0 64EA 74AB.
# Public key: dev/compatibility/gnu-bash-maintainer.asc, exported from the GNU keyring
# (sha256 4ca09b53f83528ed6b73d2e212f03f659fedc7e16da6369f0ae7b6da5c0acf82).
# GnuPG reports the key as uncertified because this machine has no ownertrust
# path. The signature itself is good.
BASH_5_3_0_VERSION=5.3.0
BASH_5_3_0_URL=https://ftp.gnu.org/gnu/bash/bash-5.3.tar.gz
BASH_5_3_0_SHA256=0d5cd86965f869a26cf64f4b71be7b96f90a3ba8b3d74e27e8e9d9d5550f31ba
BASH_5_3_0_SIG_SHA256=bd32023612c9554182393b10d9db909fc5e35e2f07b38e327ff65e500288a9ad

# BashProbe v0.3.0 release candidate. Not the published tag.
# The published Foundry release replaces this SHA with the published Probe commit.
BASHPROBE_REPO=https://github.com/CodeAnthem/bash-probe.git
BASHPROBE_SHA=da6ff0847e3743c0ede498e9b01d51b39638bee3
BASHPROBE_TREE=57be567dca352ba96ab2c01e2e72d83210821d38
