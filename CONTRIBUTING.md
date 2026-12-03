# Contributing

Verified interpreters: Bash 5.3.0 and 5.3.20. 5.3.0 is the minimum and the required `selftest`. 5.3.20 is the latest upstream release. The `main` ruleset also requires `shellcheck`, `docs`, `build (5.3.0)`, `build (5.3.20)`, and `compat (5.3.20)`. Bash 5.2 and older are unsupported: `essentials_init` returns before it sources 5.3 syntax.

Runtime commands are Bash 5.3, `mkdir`, `rm`, `chmod`, `dirname`, GNU `stat`, `sort`, `mapfile`, `flock`, `cat`, `head`, and `tail`. `sessionDir` also reads `/dev/urandom`. `stty`, `dd`, `tput`, `sudo`, `mkfifo`, `mv`, `sleep`, and `kill` are used only when that feature runs. BashProbe is not a runtime dependency.

A module shares `__ESSENTIALS_INIT`. It returns immediately when `_essentials_init_isDone <name>` is true, and it calls `_essentials_init_mark <name>` only after its own init has succeeded. The public loading rules are in [docs/runtime.md](docs/runtime.md).

```bash
bash dev/shellcheck.sh
bash dev/docs.sh
bash dev/selftest.sh
```

`dev/docs.sh` is separate from `dev/selftest.sh`. It needs `python3`. Python is not a runtime dependency. [docs/checks.md](docs/checks.md) separates the static checks from the review a person still does. [docs/next.md](docs/next.md) records work that is not implemented.

`dev/selftest.sh` fetches the BashProbe commit in `dev/pins.sh` with no credential, or uses `BASHPROBE_LOCAL` when that checkout has the same tree. CI refuses `BASHPROBE_LOCAL`. `bash dev/tools.sh bash-<version>` builds a signed Bash from `dev/compatibility/`. The same action is used by a pull request, `main`, and a release. `bash V trusted cache` means the cache root, the interpreter prefix, and the directories down to the binary were private and not symlinks, and the stamp matched this machine's platform, architecture, build flags, and signing key. The binary runs only after that check. `bash V signature verification` means those checks missed and the tarball was verified again. A symlink, another owner's directory, or a group- or other-writable directory is refused and is not executed. `dev/compatibility/versions.txt` lists the interpreters. The first line is the required selftest.

Versions are in `VERSION`. The `main` ruleset requires `shellcheck`, `selftest`, `docs`, `build (5.3.0)`, `build (5.3.20)`, and `compat (5.3.20)`. The release workflow runs those checks, then publishes the changelog section for that version. Tags look like `v0.2.0` and are not moved. Before 1.0.0, a breaking change is allowed only in a minor version and must be described in `CHANGELOG.md`. The LOC badge counts `src/**/*.sh` on `main` and on manual dispatch. It does not run on pull requests.

Do not commit `.cache/` or a fail log.
