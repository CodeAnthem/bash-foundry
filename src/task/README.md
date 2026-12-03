# Task

In-progress line, spinner, OK/FAIL. Vacates the CR line on `ui.line.take`. Does not prompt.

[![uses chrome](https://img.shields.io/badge/uses-chrome-2ea44f?style=flat-square)](../chrome/README.md)
[![uses eventBus](https://img.shields.io/badge/uses-eventBus-2ea44f?style=flat-square)](../eventBus/README.md)
[![uses logger](https://img.shields.io/badge/uses-logger-2ea44f?style=flat-square)](../logger/README.md)
[![uses ttyHandler](https://img.shields.io/badge/uses-ttyHandler-2ea44f?style=flat-square)](../ttyHandler/README.md)
![subshells yes](https://img.shields.io/badge/subshells-yes-d73a49?style=flat-square)

## Use

Call after essentials has loaded. Loading is described in the [runtime guide](../../docs/runtime.md). Close every start with `taskOk`, `taskFail`, or `taskCancel` before `ui_section`.

### Config

| Key | Default | Meaning |
|-----|---------|---------|
| `TASK_LOG` | `true` | `taskOk`, `taskFail`, and `taskCancel` write that one finished line to the current logger scope. File only. Spinner frames are not written |

INT: `trapRegister INT taskOnInt`. That cancels the line and returns. The application owns the exit (`trapRequestExit 130`). `taskCancel` returns 0 when no task is open.

### API

| Call | Arguments | Effect |
|------|-----------|--------|
| `taskStart` | `<label>` | In-progress `[   ]` line |
| `taskSpin` | `<label>` | Start + background spinner (parent kills on INT) |
| `taskWatch` | `<pid>` `[label]` | Foreground spinner until pid exits |
| `taskOk` / `taskFail` | `[label]` | `[OK]` / `[FAIL]` with elapsed seconds |
| `taskCancel` | — | Drop the line, no OK/FAIL |
| `taskIsOpen` | — | True when an in-progress task name is set |
| `taskYield` / `taskResume` | — | Let other TTY output through; redraw |
| `taskOnInt` | — | Cancel, newline, return 0. Does not request an exit |

### Examples

```bash
trapRegister INT taskOnInt
taskSpin "Format"
# work in this shell
taskOk
```

## Design

- Hooks `ui.line.take` → `taskYield` (name stays). Hooks `ui.section.begin` → fail-if-open then fatal. Hooks `trap.INT` → `taskOnInt`.
- The background spinner runs when stderr is a terminal, or when chrome is on. A captured stderr gets no frames. It is disowned, and stopped with TERM, so the shell does not print `Killed` and the spinner source.
- Prompt must not call this API. It only `eventRun ui.line.take`.
- No resume after prompt. Yield is vacate, not pause/resume around a question.

## Develop

Init in `task.sh`: globals, then the three `eventRegister`s. ui events may already exist.

Chrome uses `__UI_INDENT_B` and `__UI_COLOR`. Globals that must stay: `__TASK_NAME` / `__TASK_START` / `__TASK_SPIN_PID` / `__TASK_WANT_SPIN`.

Intentional subshell: background spinner `( )` child. `_taskKillPidTree` must tolerate empty `/proc/.../children` under `set -e`.

Do not:

- Call `ui_section` while a task is open
- `eventRun` from a hook
- Resume automatically after `ui.line.take`

### Tests

`task_TEST.sh` is part of `bash dev/selftest.sh`. `examples/task/task.sh` is a runnable program.
