# BashFoundry

Shared runtime for a Bash program: events, logging, script identity, and a terminal UI. The loader is still `essentials.sh` and the public functions are still `essentials_*`.

Requires Bash 5.3 or newer. `essentials_init` returns an error on an older Bash before it sources files that use 5.3 syntax. Interactive demos are not in this release.

## Overview

- **Event system** ([eventBus](eventBus/README.md), [trapBridge](trapBridge/README.md)) — named events with priority hooks. Signal and exit traps are events on the same bus.
- **Script information** ([scriptInfo](scriptInfo/README.md)) — directory, name, and version of the running script.
- **Logger** ([logger](logger/README.md)) — leveled console output, one log file per scope, and a compose file that merges scopes.
- **Importer** ([importer](importer/README.md)) — source `*.sh` files from a directory into the current shell.
- **UI format utilities** ([ui](ui/README.md)) — headings, indented text, key/value rows, numbered choices, banners, and sections.
- **Chrome** ([chrome](chrome/README.md)) — a TUI frame with a pinned header, a pinned footer, and a scrollable body.
- **Prompts** ([prompt](prompt/README.md)) — text, multiline, select, multi-select, confirm, a single key, or a pause.
- **Progress** ([progress](progress/README.md)) — a progress bar, as a string or as a live line.
- **Task line** ([task](task/README.md)) — one in-progress line, with a spinner and an OK or FAIL result.
- **Console line** ([console](console/README.md)) — one finished line on stdout or stderr. An open task yields, the line prints, and the task returns.
- **TTY** ([ttyHandler](ttyHandler/README.md)) — keyboard modes for the session: a normal line, a hidden line, a single key, or discarded input.
- **Session directory** ([sessionDir](sessionDir/README.md)) — a scratch directory for this run, with named subdirectories.
- **Bash version** ([bashVersion](bashVersion/README.md)) — a minimum Bash major and minor for this runtime.
- **Root re-exec** ([rootReexec](rootReexec/README.md)) — an optional restart of the process as root.

Calls, flags, and defaults are in the linked README.

## Implement

Declare `essentials_config` in the same scope that loads essentials. Features read it through a nameref. `SCRIPTINFO_DIR`, `SCRIPTINFO_NAME`, and `SCRIPTINFO_VERSION` are required. Other keys are optional; each feature README lists its own.

```bash
declare -A essentials_config=(
    [SCRIPTINFO_DIR]="${script_dir}"
    [SCRIPTINFO_NAME]="Example"
    [SCRIPTINFO_VERSION]="0.1.0"
)

source /path/to/essentials.sh
essentials_init
```

Feature init shares `__ESSENTIALS_INIT`. A feature starts with `_essentials_init_isDone <name> && return 0` and calls `_essentials_init_mark <name>` after init succeeds. `rootReexec` marks before its early returns, so a second source does not walk the sudo path again. `bashVersion_check` stays callable after its init is marked.

| Keys | Owner |
|------|-------|
| `BASHVERSION_MAJOR` `BASHVERSION_MINOR` | [bashVersion](bashVersion/README.md) |
| `SCRIPTINFO_DIR` `SCRIPTINFO_NAME` `SCRIPTINFO_VERSION` | [scriptInfo](scriptInfo/README.md) |
| `LOG_*` | [logger](logger/README.md) |
| `TTY_EXIT_PRIORITY` `TTY_ALLOW_SUSPEND` | [ttyHandler](ttyHandler/README.md) |
| `RUNTIME_*` | [sessionDir](sessionDir/README.md) |
| `UI_MODE` `UI_NO_CLEAR` `UI_BANNER_MIN` `UI_LABEL_WIDTH` | [ui](ui/README.md) |
| `PROGRESS_WIDTH` `PROGRESS_FILL` `PROGRESS_EMPTY` | [progress](progress/README.md) |
| `CHROME_EXIT_PRIORITY` `CHROME_HEADER_*` `CHROME_FOOTER_*` `CHROME_TEMP_ROWS` `CHROME_HIST_MAX` `CHROME_HOLD` | [chrome](chrome/README.md) |
| `TASK_LOG` | [task](task/README.md) |
| `UI_NO_PAUSE` | [prompt](prompt/README.md) |
| `TRAP_PRESETS` | [trapBridge](trapBridge/README.md) |
| `ROOTREEXEC_*` | [rootReexec](rootReexec/README.md) |
| `IMPORTER_INCLUDE_TESTS` | [importer](importer/README.md) |

`eventBus` and `console` do not read the map.

## Tests

Feature tests are BashProbe suites. They load a dummy `essentials_config` from `testEnvironment/testEnvironment.sh`. BashProbe is a development dependency. It is not loaded by `essentials_init`.

```bash
bash dev/selftest.sh
bash dev/shellcheck.sh
```

`dev/selftest.sh` needs a BashProbe checkout. Set `BASHPROBE_LOCAL` to that directory for a local run. That path is not a published pin. CI refuses it, builds the signed Bash 5.3.0, and fetches `BASHPROBE_SHA`. Pull requests fetch with no credential. A push receives `BASHPROBE_TOKEN` only while BashProbe is private; delete that secret once the repository is public. Until `BASHPROBE_SHA` is set, CI stops.
