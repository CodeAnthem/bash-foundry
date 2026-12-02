# Changelog

## Unreleased

## 0.2.0

Behaviour since 0.1.0:

- The loader is `src/essentials.sh`. `ESSENTIALS_MODULES` selects a closure. `logger` is always loaded. An empty list loads the logger only. A failed init is not resumed.
- A session directory is deleted only when its owner file proves the creator is gone. The lock stays open across `exec`. An absent `/proc` entry is not proof.
- The log lock is held for the life of the logger. `LOG_PURGE=true` deletes only eligible private `*.log` files and does not delete another live instance. Purge does not record those files as scope identities. Missing log-root parents are created only under a trusted directory. A missing log is not recreated by append. A fifo, directory, or symlink is rejected before it is opened. Append writes the validated inode and does not delete a file whose inode changed. Before sudo, the announcement is written to stderr.
- `RUNTIME_MODE` stays `700` and cannot be group or other writable. A stale session whose directory or owner file is group or other writable is kept.
- `trapRequestExit` exits after the signal hooks and the previous handler. Terminal cleanup is registered when the guard or the chrome frame starts, including when presets are off.
- `taskOnInt` does not exit by itself. `taskCancel` returns 0 when no task is open.
- Development scripts pin the BashProbe v0.3.0 candidate `da6ff0847e3743c0ede498e9b01d51b39638bee3` for this review. The published v0.2.0 tag replaces that pin with the published Probe release commit. CI fetches it with no credential and refuses `BASHPROBE_LOCAL`.

## 0.1.0

First published release. The code comes from ThunderCast Essentials 3.0.0.

- `essentials_init` refuses Bash older than 5.3 before it sources later files. The configurable `BASHVERSION_*` check is unchanged: an unset major still does not add a second requirement.
- A chrome sync publishes the pending partial line before it acks, and does not write that file again after the ack.
- Development scripts pin BashProbe v0.2.0 (`cfe78164efcf1d09bd40ac5683a58c21516952e0`) and fetch it with no credential. `BASHPROBE_LOCAL` is refused in CI. CI builds Bash 5.3.0 from the signed pin.
- Empty prompt fields are assigned `""`. The string `paste` and the `__PROMPT` key `cursor` are quoted where ShellCheck read them as variables. The values are unchanged.
- Interactive demos are not in this release.

Public names are unchanged: `essentials.sh`, `essentials_init`, and `essentials_config`.

Before 1.0.0, a minor version may change behaviour. The changelog will say so. Patch versions stay compatible. Tags are not moved.
