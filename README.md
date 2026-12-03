# BashFoundry

[![lines of code](https://raw.githubusercontent.com/CodeAnthem/bash-foundry/images/loc.svg)](https://github.com/CodeAnthem/bash-foundry)
[![CI](https://github.com/CodeAnthem/bash-foundry/actions/workflows/ci.yml/badge.svg)](https://github.com/CodeAnthem/bash-foundry/actions/workflows/ci.yml)
[![latest release](https://img.shields.io/github/v/release/CodeAnthem/bash-foundry)](https://github.com/CodeAnthem/bash-foundry/releases/latest)
[![Bash](https://img.shields.io/badge/Bash-shell-4EAA25?logo=gnu-bash&logoColor=white)](https://www.gnu.org/software/bash/)
[![last commit](https://img.shields.io/github/last-commit/CodeAnthem/bash-foundry)](https://github.com/CodeAnthem/bash-foundry/commits/main)
[![MIT](https://img.shields.io/github/license/CodeAnthem/bash-foundry)](LICENSE)

BashFoundry is a runtime for a Bash program. Source one file, call `essentials_init`, and the program gets logging, events, and a terminal interface that stays in the same shell.

Load every module, or name the ones you want. The loader pulls in what those modules need and leaves the rest out.

## Features

- **[Logger](src/logger/README.md).** Levels, one private file per scope, and a compose file that can merge those scopes.
- **[Events](src/eventBus/README.md).** Hooks run in priority order. [Signals and process exit](src/trapBridge/README.md) are events on that same bus, so cleanup and the final status share one path.
- **[Script identity](src/scriptInfo/README.md)** for the running program: directory, name, and version.
- **[Terminal UI](src/ui/README.md):** headings, rows, and choices, plus [prompts](src/prompt/README.md), a [progress line](src/progress/README.md), a [task line](src/task/README.md), a [console line](src/console/README.md), and an optional [frame](src/chrome/README.md). The [terminal session](src/ttyHandler/README.md) restores the keyboard when that session started it.
- **[Scratch directory](src/sessionDir/README.md)** for this run. It stays until the program removes it. An older directory is removed only when its owner file shows that the creating process has exited.
- **[Restart as root](src/rootReexec/README.md),** when you ask for it, before the rest of the program runs.

[Importing](src/importer/README.md) sources a directory of scripts. [Bash version](src/bashVersion/README.md) checks the minimum major and minor. Loading, configuration, and exit behavior are in the [runtime guide](docs/runtime.md).

## Requirements

| Bash | |
|------|--|
| 5.3.0 | Verified. Minimum. |
| 5.3.20 | Verified. Latest upstream release. |
| Older than 5.3 | Unsupported |

Initialization returns on Bash older than 5.3, before it loads syntax those versions cannot parse.

The core uses the usual file utilities, GNU `stat`, and a file lock. The scratch directory reads the process table and a random source. Restarting as root uses `sudo`.

## Install

```bash
git clone https://github.com/CodeAnthem/bash-foundry.git
cd bash-foundry
bash examples/ui/ui.sh
```

From your program, source `src/essentials.sh`.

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

The logger line looks like this:

```text
[INFO] - ready
```

Leave `ESSENTIALS_MODULES` unset to load every module. The programs in `examples/` show the UI, prompts, tasks, a single console line, and the framed screen.

[Keepsake](examples/keepsake/keepsake.sh) backs up a directory of synthetic notes. [examples/keepsake/verify.sh](examples/keepsake/verify.sh) drives that program on a pseudo-terminal: a bad menu choice, a bad archive name, a declined replace, a cancel, and a file that cannot be read. The picture is a rendering of that captured session.

![Keepsake packing and listing notes](examples/keepsake/recordings/pack.png)

## Documentation

| | |
|---|---|
| [Runtime guide](docs/runtime.md) | Modules, configuration, logs, and exit |
| [Examples](examples/) | Programs you can run |
| [Contributing](CONTRIBUTING.md) | Tests and releases |
| [Changelog](CHANGELOG.md) | Changes between versions |

## License

[MIT](LICENSE)
