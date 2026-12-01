# Contributing

Bash 5.3 or newer is required. Bash 5.2 parses `dev/selftest.sh` and `essentials.sh` far enough to print the version error, then stops.

BashProbe runs the tests. For a local tree set `BASHPROBE_LOCAL` to that checkout. CI refuses that variable. CI builds the signed Bash 5.3.0 pin and fetches `BASHPROBE_SHA`. While `bash-probe` is private, a push to this repository may use the read-only deploy key in `BASHPROBE_DEPLOY_KEY`. Pull requests do not receive it. The job `GITHUB_TOKEN` cannot read the other repository. The key is not put in a URL. When `bash-probe` is public, delete that secret; the fetch works with no credential.

```bash
export BASHPROBE_LOCAL=/path/to/bash-probe
bash dev/tools.sh
bash dev/selftest.sh
bash dev/shellcheck.sh
```

`dev/tools.sh` downloads ShellCheck 0.11.0 on Linux x86_64 and checks `dev/pins.sh`. On another platform, install that version and set `SHELLCHECK_BIN`. After that, the checks do not use the network.

Versions are in `VERSION`. Tags look like `v0.1.0` and are not moved. Before 1.0.0, a breaking change is allowed only in a minor version and must be described in `CHANGELOG.md`.

Do not commit `.cache/` or a fail log.
