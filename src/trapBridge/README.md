# Trap Bridge

Turns bash traps into events. Does not alias `trap`.

[![uses eventBus](https://img.shields.io/badge/uses-eventBus-2ea44f?style=flat-square)](../eventBus/README.md)
[![uses logger](https://img.shields.io/badge/uses-logger-2ea44f?style=flat-square)](../logger/README.md)
![subshells no](https://img.shields.io/badge/subshells-no-2ea44f?style=flat-square)

## Use

Call after essentials has loaded. Loading is described in the [runtime guide](../../docs/runtime.md).

`trapRegister INT fn` creates event `trap.INT`, registers `fn`, and installs one dispatcher for INT. The hook’s `$1` is `$?` from when the trap fired. `trapRequestExit <status>` during that dispatch exits with the first status after the hooks and the previous handler. The last `trapUnregister` restores the previous trap (or the default). A later raw `trap` still last-wins.

Presets add EXIT lifecycle events. They do not install INT or TERM.

### Config

| Key | Default | Meaning |
|-----|---------|---------|
| `TRAP_PRESETS` | `false` | `true` creates `exit` / `exitError` / `exitClean` and keeps an EXIT trap |

The configuration map is in the [runtime guide](../../docs/runtime.md).

### API

| Call | Arguments | Effect |
|------|-----------|--------|
| `trapRegister` | `<signal>` `<func>` `[priority]` | Map to `trap.<SIGNAL>`, `eventRegister`, install the dispatcher. Default priority `50`. Hook `$1` is the status |
| `trapUnregister` | `<signal>` `<func>` | Remove that hook. Restore the previous trap when none remain |
| `trapRequestExit` | `<status>` | During a signal dispatch, exit with that status after the remaining hooks and the previous handler. The first status wins. Accepts a decimal status from 0 through 255. Outside a dispatch, returns 1 |

Signals: `INT`/`SIGINT`, `TERM`/`SIGTERM`, `EXIT`, or any name `trap` accepts. A `SIG` prefix is stripped.

When presets are on, register with `eventRegister`, not `trapRegister EXIT`:

| Event | When | `$1` |
|-------|------|------|
| `exit` | Always on EXIT | process exit code |
| `exitError` | `logger_hasError` or exit code ≠ 0 | process exit code |
| `exitClean` | no logger errors and exit code = 0 | process exit code |

### Examples

Keepsake uses this feature: [keepsake.sh](../../examples/keepsake/keepsake.sh). The [coverage matrix](../../examples/keepsake/COVERAGE.md) names the check.

```bash
onInt() { warn "interrupted"; trapRequestExit 130; }
trapRegister INT onInt 10

onExit() { rm -f -- "${tmp:-}"; }
eventRegister exit onExit 50
```

A signal hook replaces the default disposition. Call `trapRequestExit` from the hook when the process should exit after the other hooks. A direct `exit` skips that sequence. A subshell that inherits the trap does not run hooks. A signal during an event returns without starting another event; EXIT still runs. The exit sequence runs once per shell.

## Design

Event names are `trap.INT`, `trap.TERM`, `trap.EXIT`. On install, a pre-existing handler is stored and run after `eventRun`. Hook failures are ignored (`eventRun … || true`). The EXIT trap returns 0 so it does not replace the process status. Presets decide `exitError` / `exitClean` with `logger_hasError`, not with event state.

## Develop

Init in `trapBridge.sh` always sources the bridge. `trapBridge_presets.sh` loads only when `TRAP_PRESETS` is `true`. Presets set `__TH_KEEP_EXIT` and install EXIT even with zero `trap.EXIT` hooks.

Globals that must stay: `__TH_INSTALLED`, `__TH_PREV`, `__TRAP_LAST_EXIT_CODE`, `__TH_OWNER`, `__TH_KEEP_EXIT` (presets). `_essentials_trapBridge_onPresetExit` is a stub in the bridge; presets replace it. The signal event is `trap.${signal}`.

No subshells. `trap -p` and the hook count are captured with `${ …; }`.

Do not:

- Alias or wrap `trap`
- Pre-install INT or TERM
- Uninstall EXIT while presets are on (`__TH_KEEP_EXIT`)
- Put log counters in this feature

Files: `trapBridge.sh` init; `trapBridge_dispatch.sh` register/dispatch; `trapBridge_presets.sh` EXIT events.

### Tests

`trapBridge_TEST.sh` is part of `bash dev/selftest.sh`.
