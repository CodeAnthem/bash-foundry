# Changelog

Before 1.0.0, a minor version may change behavior. Those changes are under Migration. A patch stays compatible with the minor it fixes. A published tag stays on the commit it was given.

## Unreleased

## 0.2.0

### Added

- The loader is `src/essentials.sh`. `ESSENTIALS_MODULES` chooses the modules for the run. The logger is always included. An empty list loads the logger only. An unknown name fails initialization.
- Runnable programs under `examples/` for the UI, prompts, tasks, the console line, and the framed screen.

### Changed

- A scratch directory is removed only when its owner file shows that the process which created it has exited. The lock stays open across `exec`. A missing `/proc` entry is not treated as that proof.
- The log lock is held for the life of the logger. `LOG_PURGE=true` deletes private `*.log` files it can lock, and does not delete a log another live logger holds.
- Missing parents of `LOG_ROOT` are created only under a directory the process already trusts.
- Append writes the file that was checked. It does not create a missing log, and it does not delete a file whose identity changed. A fifo, a directory, or a symlink is rejected before it is opened.
- `RUNTIME_MODE` stays `700`. A mode writable by the group or by others is refused. A stale scratch directory or owner file in such a mode is left in place.
- Terminal restoration is registered when the guard or the chrome frame starts, including when trap presets are off.
- `trapRequestExit` finishes the current hooks and the previous handler, then exits.
- `taskOnInt` cancels the open task and returns. `taskCancel` returns 0 when no task is open.
- The announcement before a `sudo` restart is written to stderr.

### Fixed

- A second initialization with the same modules and the same configuration no longer clears the scratch directory.
- Purge no longer keeps the inode of a file it just deleted as the identity of the next log.

### Migration

- Source `src/essentials.sh`. The loader is no longer `essentials.sh` at the repository root.
- `ESSENTIALS_MODULES=""` means the logger only. Leave the key unset to load every module.
- If an interrupt handler depended on `taskOnInt` to exit 130, call `trapRequestExit 130` after your own cleanup.
- Point `LOG_ROOT` at a private directory. A mode-644 log, or a directory the process does not trust, is refused. The library does not chmod those files and does not delete them.

## 0.1.0

### Added

- First release of the runtime: events, logging, script identity, and the terminal modules, entered through `essentials_init`.

### Changed

- `essentials_init` returns on Bash older than 5.3 before it loads later files. The separate `BASHVERSION_*` check is unchanged: an unset major still does not add a second requirement.
- A chrome refresh writes a pending partial line before it acknowledges the update, and does not write that line again afterwards.

### Migration

- Bash 5.2 and older stop at `essentials_init`.
