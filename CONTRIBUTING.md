# Contributing

Verified interpreter: Bash 5.3.0. Bash 5.3.20 has not been executed and is not a support claim. Bash 5.2 and older are unsupported: `essentials_init` returns before it sources 5.3 syntax.

Runtime commands are Bash 5.3, `mkdir`, `rm`, `chmod`, `dirname`, GNU `stat`, `sort`, `mapfile`, `flock`, `cat`, `head`, and `tail`. `sessionDir` also reads `/dev/urandom`. `stty`, `dd`, `tput`, `sudo`, `mkfifo`, `mv`, `sleep`, and `kill` are used only when that feature runs. BashProbe is not a runtime dependency.

A module shares `__ESSENTIALS_INIT`. It returns immediately when `_essentials_init_isDone <name>` is true, and it calls `_essentials_init_mark <name>` only after its own init has succeeded. The public loading rules are in [docs/runtime.md](docs/runtime.md).

```bash
bash dev/shellcheck.sh
bash dev/docs.sh
bash dev/selftest.sh
```

`dev/docs.sh` is separate from `dev/selftest.sh`. It needs `python3`. Python is not a runtime dependency. [docs/checks.md](docs/checks.md) separates the static checks from the review a person still does. [docs/next.md](docs/next.md) records work that is not implemented.

`dev/selftest.sh` fetches the BashProbe commit in `dev/pins.sh` with no credential, or uses `BASHPROBE_LOCAL` when that checkout has the same tree. CI refuses `BASHPROBE_LOCAL`. `bash dev/tools.sh bash-5.3.0` builds the signed Bash used by CI.

Versions are in `VERSION`. The release workflow checks out that exact commit and runs `shellcheck`, `docs`, and `selftest`, the same required checks as a pull request, before it may publish. Tags look like `v0.2.0` and are not moved. Before 1.0.0, a breaking change is allowed only in a minor version and must be described in `CHANGELOG.md`. The LOC badge counts `src/**/*.sh` on `main` and on manual dispatch. It does not run on pull requests.

Do not commit `.cache/` or a fail log.
