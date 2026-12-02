# BashFoundry

[![lines of code](https://raw.githubusercontent.com/CodeAnthem/bash-foundry/images/loc.svg)](https://github.com/CodeAnthem/bash-foundry)
[![CI](https://github.com/CodeAnthem/bash-foundry/actions/workflows/ci.yml/badge.svg)](https://github.com/CodeAnthem/bash-foundry/actions/workflows/ci.yml)
[![latest release](https://img.shields.io/github/v/release/CodeAnthem/bash-foundry)](https://github.com/CodeAnthem/bash-foundry/releases/latest)
[![Bash](https://img.shields.io/badge/Bash-shell-4EAA25?logo=gnu-bash&logoColor=white)](https://www.gnu.org/software/bash/)
[![last commit](https://img.shields.io/github/last-commit/CodeAnthem/bash-foundry)](https://github.com/CodeAnthem/bash-foundry/commits/main)
[![MIT](https://img.shields.io/github/license/CodeAnthem/bash-foundry)](LICENSE)

Shared runtime for a Bash program: events, logging, script identity, and a terminal UI. The loader is `src/essentials.sh` and the public functions are still `essentials_*`.

## Compatibility

| Bash | Result |
|------|--------|
| 5.3.0 | Verified. Required check `selftest`, with `shellcheck` beside it |
| 5.3.20 | Unverified. Not executed, and not a support claim |
| 5.2 and older | Unsupported. `essentials_init` returns before it sources 5.3 syntax |

Nix is not required. BashProbe is a development dependency only. `essentials_init` does not load it.

A program needs Bash 5.3, `mkdir`, `rm`, `chmod`, `dirname`, GNU `stat`, and `sort`. `flock` is required for the logger and for `sessionDir`. `sessionDir` also reads `/proc` and `/dev/urandom`. `stty`, `dd`, `tput`, `sudo`, `mkfifo`, `mv`, `sleep`, `kill`, `cat`, `head`, and `tail` are used only by the feature that needs them.

## Install

Clone the repository and source `src/essentials.sh`. There is no install step.

```bash
git clone https://github.com/CodeAnthem/bash-foundry.git
cd bash-foundry
bash examples/ui/ui.sh
```

This is a complete program. Save it in the clone and run it with `bash quickstart.sh`.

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

An empty module list loads the logger only. Leave `ESSENTIALS_MODULES` unset to load every module.

## Overview

- **Event system** ([eventBus](src/eventBus/README.md), [trapBridge](src/trapBridge/README.md)) — named events with priority hooks. Signal and exit traps are events on the same bus.
- **Script information** ([scriptInfo](src/scriptInfo/README.md)) — directory, name, and version of the running script.
- **Logger** ([logger](src/logger/README.md)) — leveled console output, one log file per scope, and a compose file that merges scopes.
- **Importer** ([importer](src/importer/README.md)) — source `*.sh` files from a directory into the current shell.
- **UI format utilities** ([ui](src/ui/README.md)) — headings, indented text, key/value rows, numbered choices, banners, and sections.
- **Chrome** ([chrome](src/chrome/README.md)) — a TUI frame with a pinned header, a pinned footer, and a scrollable body.
- **Prompts** ([prompt](src/prompt/README.md)) — text, multiline, select, multi-select, confirm, a single key, or a pause.
- **Progress** ([progress](src/progress/README.md)) — a progress bar, as a string or as a live line.
- **Task line** ([task](src/task/README.md)) — one in-progress line, with a spinner and an OK or FAIL result.
- **Console line** ([console](src/console/README.md)) — one finished line on stdout or stderr. An open task yields, the line prints, and the task returns.
- **TTY** ([ttyHandler](src/ttyHandler/README.md)) — keyboard modes for the session: a normal line, a hidden line, a single key, or discarded input.
- **Session directory** ([sessionDir](src/sessionDir/README.md)) — a scratch directory for this run, with named subdirectories.
- **Bash version** ([bashVersion](src/bashVersion/README.md)) — a minimum Bash major and minor for this runtime.
- **Root re-exec** ([rootReexec](src/rootReexec/README.md)) — an optional restart of the process as root.

Calls, flags, and defaults are in the linked README.

## Modules

Unset `ESSENTIALS_MODULES` loads every module. An empty value loads the logger only. A set value loads those names and the modules they depend on, and nothing else. An unknown name fails init. A module that was not selected does not run its init.

The closure is fixed on the first successful init. The same closure and the same config is a no-op. A failed init is not resumed, and a later call does not try a different list.

## Initialization

Declare `essentials_config` in the same scope that loads essentials. Features read it through a nameref. `SCRIPTINFO_DIR`, `SCRIPTINFO_NAME`, and `SCRIPTINFO_VERSION` are required when `scriptInfo` is in that closure.

```bash
#!/usr/bin/env bash
set -euo pipefail
repo="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
logs="$(mktemp -d)"
declare -A essentials_config=(
    [ESSENTIALS_MODULES]="trapBridge"
    [SCRIPTINFO_DIR]="$repo"
    [SCRIPTINFO_NAME]="Example"
    [SCRIPTINFO_VERSION]="0.2.0"
    [LOG_ROOT]="$logs"
)
source "${repo}/src/essentials.sh"
essentials_init || exit 1
rm -rf -- "$logs"
```

Feature init shares `__ESSENTIALS_INIT`. A feature starts with `_essentials_init_isDone <name> && return 0` and calls `_essentials_init_mark <name>` after init succeeds.

## Logging

The logger is always part of the closure. File logs are private regular files under `LOG_ROOT`. Append writes the descriptor that was validated and does not recreate a missing file. A fifo, directory, or symlink is rejected before it is opened. `LOG_PURGE=true` deletes only eligible private `*.log` files and does not keep the deleted inode as the next file's identity. An existing mode-644 log is refused, not chmodded, and not deleted. An untrusted log directory is refused, not adopted, and not deleted. Replace that directory, or tighten it yourself, before pointing `LOG_ROOT` at it.

## Terminal

Terminal cleanup is registered when the guard or the chrome frame starts. It does not wait for `TRAP_PRESETS`. Presets still run after that cleanup when they are on. TSTP is not installed until something requires it.

## Termination

`taskOnInt` cancels the open task and returns. It does not exit and it does not call `trapRequestExit`. The application owns the exit status. A program that wants the usual interrupt result calls `trapRequestExit 130` from its own handler after its own cleanup.

## Implement

Other keys are optional. Each feature README lists its own. `rootReexec` marks before its early returns, so a second source does not walk the sudo path again. `bashVersion_check` stays callable after its init is marked.

| Keys | Owner |
|------|-------|
| `BASHVERSION_MAJOR` `BASHVERSION_MINOR` | [bashVersion](src/bashVersion/README.md) |
| `SCRIPTINFO_DIR` `SCRIPTINFO_NAME` `SCRIPTINFO_VERSION` | [scriptInfo](src/scriptInfo/README.md) |
| `LOG_*` | [logger](src/logger/README.md) |
| `TTY_EXIT_PRIORITY` `TTY_ALLOW_SUSPEND` | [ttyHandler](src/ttyHandler/README.md) |
| `RUNTIME_*` | [sessionDir](src/sessionDir/README.md) |
| `UI_MODE` `UI_NO_CLEAR` `UI_BANNER_MIN` `UI_LABEL_WIDTH` | [ui](src/ui/README.md) |
| `PROGRESS_WIDTH` `PROGRESS_FILL` `PROGRESS_EMPTY` | [progress](src/progress/README.md) |
| `CHROME_EXIT_PRIORITY` `CHROME_HEADER_*` `CHROME_FOOTER_*` `CHROME_TEMP_ROWS` `CHROME_HIST_MAX` `CHROME_HOLD` | [chrome](src/chrome/README.md) |
| `TASK_LOG` | [task](src/task/README.md) |
| `UI_NO_PAUSE` | [prompt](src/prompt/README.md) |
| `TRAP_PRESETS` | [trapBridge](src/trapBridge/README.md) |
| `ROOTREEXEC_*` | [rootReexec](src/rootReexec/README.md) |
| `IMPORTER_INCLUDE_TESTS` | [importer](src/importer/README.md) |

`eventBus` and `console` do not read the map.

## Tests

Feature tests are BashProbe suites under `tests/`. They load a dummy `essentials_config` from `tests/support/testEnvironment.sh`. BashProbe is a development dependency. It is not loaded by `essentials_init`.

```bash
bash dev/selftest.sh
bash dev/shellcheck.sh
```

`dev/selftest.sh` fetches the BashProbe commit named in `dev/pins.sh` with no credential. Set `BASHPROBE_LOCAL` to a checkout of that same tree for a local run. CI refuses that variable and builds the signed Bash 5.3.0. Standalone examples are under `examples/`.
