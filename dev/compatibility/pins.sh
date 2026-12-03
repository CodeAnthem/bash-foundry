# GNU bash pins for the compatibility builds. Not a runtime dependency.
# Sourced by dev/compatibility/bash.sh.
# shellcheck disable=SC2034
# shellcheck shell=bash

# GNU bash release tarballs from ftp.gnu.org.
# Each .sig is a good signature by Chet Ramey <chet@cwru.edu>,
# DSA fingerprint 7C01 35FB 088A AF6C 66C6 50B9 BB58 69F0 64EA 74AB.
# That key was exported from https://ftp.gnu.org/gnu/gnu-keyring.gpg
# (sha256 4ca09b53f83528ed6b73d2e212f03f659fedc7e16da6369f0ae7b6da5c0acf82,
# two identical downloads) into dev/compatibility/gnu-bash-maintainer.asc.
# GnuPG has no ownertrust path on the machine that checked them, so it also
# reports the key as uncertified. The signature itself is good.
# SHA-256 below is of the signed bytes and of the signature file.
# 5.3.0 stays the minimum. 5.3.20 is the same tarball plus patches 001-020.
BASH_5_3_0_VERSION=5.3.0
BASH_5_3_0_URL=https://ftp.gnu.org/gnu/bash/bash-5.3.tar.gz
BASH_5_3_0_SHA256=0d5cd86965f869a26cf64f4b71be7b96f90a3ba8b3d74e27e8e9d9d5550f31ba
BASH_5_3_0_SIG_SHA256=bd32023612c9554182393b10d9db909fc5e35e2f07b38e327ff65e500288a9ad

BASH_5_3_20_VERSION=5.3.20
BASH_5_3_20_URL=https://ftp.gnu.org/gnu/bash/bash-5.3.tar.gz
BASH_5_3_20_SHA256=0d5cd86965f869a26cf64f4b71be7b96f90a3ba8b3d74e27e8e9d9d5550f31ba
BASH_5_3_20_SIG_SHA256=bd32023612c9554182393b10d9db909fc5e35e2f07b38e327ff65e500288a9ad
