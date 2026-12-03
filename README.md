# BashFoundry

[![lines of code](https://raw.githubusercontent.com/CodeAnthem/bash-foundry/images/loc.svg)](https://github.com/CodeAnthem/bash-foundry)
[![CI](https://github.com/CodeAnthem/bash-foundry/actions/workflows/ci.yml/badge.svg)](https://github.com/CodeAnthem/bash-foundry/actions/workflows/ci.yml)
[![latest release](https://img.shields.io/github/v/release/CodeAnthem/bash-foundry)](https://github.com/CodeAnthem/bash-foundry/releases/latest)
[![Bash](https://img.shields.io/badge/Bash-shell-4EAA25?logo=gnu-bash&logoColor=white)](https://www.gnu.org/software/bash/)
[![last commit](https://img.shields.io/github/last-commit/CodeAnthem/bash-foundry)](https://github.com/CodeAnthem/bash-foundry/commits/main)
[![MIT](https://img.shields.io/github/license/CodeAnthem/bash-foundry)](LICENSE)

BashFoundry is a runtime for a Bash program. Source one file, call `essentials_init`, and the program gets logging, events, and a terminal interface that stays in the same shell.

Load every module, or name the ones you want. The loader pulls in what those modules need and leaves the rest out.

## What you get

- **A logger** with levels, one private file per scope, and a compose file that can merge those scopes.
- **An event bus.** Hooks run in priority order. Signals and process exit are events on that same bus, so cleanup and the final status share one path.
- **Script identity** for the running program: directory, name, and version.
- **A terminal UI:** headings, rows, choices, prompts, a progress line, a task line with a spinner, and an optional frame with a fixed header and footer.
- **A scratch directory** for this run. It stays until the program removes it. An older directory is removed only when its owner file shows that the creating process has exited.
- **An optional restart as root,** when you ask for it, before the rest of the program runs.

Calls and defaults for each module are in the README next to that module. Loading, configuration, and exit behavior are in the [runtime guide](docs/runtime.md).

## Where it fits

A program can source a handful of scripts and invent this itself. BashFoundry is that set, with one initialization and a fixed list of modules for the run.

`dialog` and `whiptail` are separate programs that draw forms. BashFoundry draws in the shell the program is already running, and the logger, the task line, and the prompts share that screen.

## Requirements

| Bash | |
|------|--|
| 5.3.0 | Tested |
| 5.3.20 | Not yet run |
| 5.2 and older | Not supported |

Initialization returns on Bash older than 5.3, before it loads syntax those versions cannot parse.

The core needs the usual file tools (`mkdir`, `rm`, `chmod`, `dirname`, `sort`) and GNU `stat`. Logging and the scratch directory also need `flock`. The scratch directory reads `/proc` and `/dev/urandom`. Terminal modules use `stty` and `tput`. Restarting as root uses `sudo`. Anything narrower is named in that module's README.

## Install

```bash
git clone https://github.com/CodeAnthem/bash-foundry.git
cd bash-foundry
bash examples/ui/ui.sh
```

There is no package to install. From your own program, source `src/essentials.sh`.

## Quick start

Save this inside the clone as `quickstart.sh` and run `bash quickstart.sh`. An empty module list loads the logger only.

```bash
#!/usr/bin/env bash
set -euo pipefail
repo="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
logs="$(mktemp -d)"
declare -A essentials_config=(
    [ESSENTIALS_MODULES]=""
    [LOG_ROOT]="$logs"
)
source "${repo}/src/essentials.sh"
essentials_init
info "ready"
rm -rf -- "$logs"
```

Leave `ESSENTIALS_MODULES` unset to load every module. The programs in `examples/` show the UI, prompts, tasks, a single console line, and the framed screen.

## Documentation

| | |
|---|---|
| [Runtime guide](docs/runtime.md) | Modules, configuration, logs, and exit |
| Module READMEs | The calls for each feature, beside the code in `src/` |
| [Examples](examples/) | Programs you can run |
| [Contributing](CONTRIBUTING.md) | Tests and releases |
| [Changelog](CHANGELOG.md) | Changes between versions |

## License

[MIT](LICENSE)
