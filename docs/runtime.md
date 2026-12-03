# Runtime

Source `src/essentials.sh` and call `essentials_init` from the same scope that declared `essentials_config`. Features read that map through a nameref, so it has to exist in the caller's scope.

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

`SCRIPTINFO_DIR`, `SCRIPTINFO_NAME`, and `SCRIPTINFO_VERSION` are required when `scriptInfo` is part of the load. The other keys are optional. Each module README lists the keys it reads and their defaults.

## Initialization

| Call | Arguments | Effect |
|------|-----------|--------|
| `essentials_init` | | Load the selected modules and initialize them in this shell |

## Modules

| `ESSENTIALS_MODULES` | What loads |
|---|---|
| Unset | Every module |
| `""` | The logger only |
| A list of names | Those modules, plus the modules they depend on |

An unknown name fails initialization. A module that was not selected does not run its init.

The first successful initialization fixes the set. Calling `essentials_init` again with the same modules and the same configuration does nothing. A failed initialization is not resumed, and a later call does not try a different list.

The logger is always included.

| Module | What it is for |
|---|---|
| [eventBus](../src/eventBus/README.md) | Named events and priority hooks |
| [trapBridge](../src/trapBridge/README.md) | Signals and exit as events |
| [scriptInfo](../src/scriptInfo/README.md) | Directory, name, and version |
| [logger](../src/logger/README.md) | Levels, scope files, and the compose file |
| [importer](../src/importer/README.md) | Source `*.sh` files from a directory |
| [ui](../src/ui/README.md) | Headings, rows, choices, banners |
| [chrome](../src/chrome/README.md) | Pinned header, pinned footer, scrolling body |
| [prompt](../src/prompt/README.md) | Text, select, confirm, a key, or a pause |
| [progress](../src/progress/README.md) | A progress line |
| [task](../src/task/README.md) | One in-progress line, then OK or FAIL |
| [console](../src/console/README.md) | One finished line, yielding to an open task |
| [ttyHandler](../src/ttyHandler/README.md) | Line, hidden line, single key, or discarded input |
| [sessionDir](../src/sessionDir/README.md) | Scratch directory for this run |
| [bashVersion](../src/bashVersion/README.md) | Minimum Bash major and minor |
| [rootReexec](../src/rootReexec/README.md) | Optional restart as root |

## Relations

Three different facts. A module can appear in more than one column.

| Column | Meaning |
|---|---|
| Loader requires | Modules `_ESSENTIALS_MODULE_DEPS` initializes with this one |
| Calls | A sibling function is invoked with no `declare -f` guard |
| Optional | A sibling function is invoked only where `declare -f` can skip it |

The badge on a module page lists Calls. It does not list loader requirements or optional integrations.

| Module | Loader requires | Calls | Optional |
|---|---|---|---|
| bashVersion | — | — | — |
| chrome | progress ttyHandler ui | logger trapBridge ttyHandler | progress scriptInfo sessionDir trapBridge ttyHandler |
| console | task | — | task |
| eventBus | — | logger | — |
| importer | — | logger | — |
| logger | — | — | console |
| progress | eventBus | logger | eventBus ttyHandler |
| prompt | ttyHandler ui | logger trapBridge ttyHandler ui | chrome eventBus trapBridge ttyHandler |
| rootReexec | — | logger | — |
| scriptInfo | — | logger | — |
| sessionDir | — | logger | — |
| task | trapBridge | logger | chrome eventBus logger ttyHandler |
| trapBridge | eventBus | eventBus logger | — |
| ttyHandler | trapBridge | logger trapBridge | task trapBridge |
| ui | eventBus | — | chrome eventBus scriptInfo |

## Configuration keys

| Keys | Module |
|---|---|
| `BASHVERSION_MAJOR` `BASHVERSION_MINOR` | [bashVersion](../src/bashVersion/README.md) |
| `SCRIPTINFO_DIR` `SCRIPTINFO_NAME` `SCRIPTINFO_VERSION` | [scriptInfo](../src/scriptInfo/README.md) |
| `LOG_*` | [logger](../src/logger/README.md) |
| `TTY_EXIT_PRIORITY` `TTY_ALLOW_SUSPEND` | [ttyHandler](../src/ttyHandler/README.md) |
| `RUNTIME_*` | [sessionDir](../src/sessionDir/README.md) |
| `UI_MODE` `UI_NO_CLEAR` `UI_BANNER_MIN` `UI_LABEL_WIDTH` | [ui](../src/ui/README.md) |
| `PROGRESS_WIDTH` `PROGRESS_FILL` `PROGRESS_EMPTY` | [progress](../src/progress/README.md) |
| `CHROME_EXIT_PRIORITY` `CHROME_HEADER_*` `CHROME_FOOTER_*` `CHROME_TEMP_ROWS` `CHROME_HIST_MAX` `CHROME_HOLD` | [chrome](../src/chrome/README.md) |
| `TASK_LOG` | [task](../src/task/README.md) |
| `UI_NO_PAUSE` | [prompt](../src/prompt/README.md) |
| `TRAP_PRESETS` | [trapBridge](../src/trapBridge/README.md) |
| `ROOTREEXEC_*` | [rootReexec](../src/rootReexec/README.md) |
| `IMPORTER_INCLUDE_TESTS` | [importer](../src/importer/README.md) |

`eventBus` and `console` do not read the map.

## Scratch directory

The session directory is not removed when the process exits. `runtime_purgeAll` removes it only while it is still the directory this process created. `RUNTIME_PURGE_STALE=true` can remove an older directory of the same pattern when its owner file is complete and shows that the creator has exited. A missing `/proc` entry is not that proof. A lock that is still held delays the removal.

## Logs

`LOG_ROOT` has to be a private directory. The logger refuses a directory it does not trust, and it refuses an existing log that is mode 644. It does not change the mode of that file and it does not delete it. Create a new private directory, or tighten the directory and the files yourself, before pointing `LOG_ROOT` there.

Append writes the file that was checked at open. It does not create a log that has disappeared, and it does not delete a file whose identity changed. A fifo, a directory, or a symlink is rejected before it is opened.

`LOG_PURGE=true` deletes private `*.log` files the process can lock. A live logger holds that lock, so another run does not delete its files. A file purge deletes is not reused as the identity of the next log.

Missing parent directories are created only under a directory the process already trusts.

## Terminal and exit

The terminal is restored when the guard or the chrome frame started it. That registration does not wait for `TRAP_PRESETS`. Presets still run after that cleanup when they are enabled. Suspend handling is installed when something asks for it, not at load.

`taskOnInt` cancels the open task line and returns. It does not exit. The program owns the status: after its own cleanup, it calls `trapRequestExit 130` for the conventional interrupt result. `trapRequestExit` lets the current hooks and the previous handler finish, then exits with that status. `taskCancel` returns 0 when no task is open.
