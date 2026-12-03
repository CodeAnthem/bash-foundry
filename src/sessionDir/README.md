# Session Dir

Per-session scratch directory with named subdirs. Purge is explicit.

[![uses logger](https://img.shields.io/badge/uses-logger-2ea44f?style=flat-square)](../logger/README.md)
![subshells yes](https://img.shields.io/badge/subshells-yes-d73a49?style=flat-square)

## Use

Call after essentials has loaded. Loading is described in the [runtime guide](../../docs/runtime.md).

Init creates `${RUNTIME_BASE}/${RUNTIME_PREFIX}_${timestamp}_$$_${8 hex}` (mode `RUNTIME_MODE`) and any `RUNTIME_SUBDIRS`. The owner file stays locked for the life of the process, including across `exec`. Later calls can add more subdirectories. Capture paths with `${ runtime_getDir; }`.

The directory is not removed on exit. `runtime_purgeAll` removes it only while its identity still matches the directory this process created. `RUNTIME_PURGE_STALE=true` can remove an older directory of the same pattern when the owner file is a complete record and proves the creator has exited. A missing `/proc` entry is not that proof. A lock still held by another process delays that removal.

This feature does not register events. Hook `runtime_purge` / `runtime_purgeAll` from `exitClean` / `exitError` in the caller.

### Config

Keys this feature reads from `essentials_config` (defaults from source). The configuration map is in the [runtime guide](../../docs/runtime.md).

| Key | Default | Meaning |
|-----|---------|---------|
| `RUNTIME_BASE` | `${TMPDIR:-/tmp}` | Existing trusted parent. Root-owned sticky (for example `/tmp`), or a private directory owned by this user or by root. A sticky directory owned by anyone else is refused. Symlink components are refused. The base is not chmodded or deleted |
| `RUNTIME_PREFIX` | `essentials` | Directory-name prefix |
| `RUNTIME_SUBDIRS` | — | Space-separated subdirs created on init |
| `RUNTIME_MODE` | `700` | `chmod` for the session dir and subdirs. Three or four octal digits, and not group or other writable. A stale candidate whose directory or owner file is group or other writable is kept |
| `RUNTIME_PURGE_STALE` | `false` | `true` or `false` only. `true` deletes a direct child of the new name pattern when its locked owner file is a complete verified record and proves the creator is gone. A malformed record or an absent `/proc` entry is not proof. An inherited lock delays deletion |

Names are lowercased and sanitized to `[a-z0-9._-]`. `.`, `..`, and names starting with `.` (including `.owner`) are refused.

### API

| Call | Arguments | Effect |
|------|-----------|--------|
| `runtime_getDir` | — | Print the session directory |
| `runtime_getPath` | `<name>` | Print a tracked subdir path |
| `runtime_hasSubdir` | `<name>` | True if that name is tracked |
| `runtime_subdirCreate` | `<name>` | Create and track a subdir. Empty or duplicate name fails |
| `runtime_purge` | `<name>`… | Remove those tracked subdirs. Unknown names are skipped. Stops on the first `rm` failure; that name stays tracked. The session dir stays. No names is an error |
| `runtime_purgeAll` | — | Remove the session directory while its identity still matches, then drop every tracked name. If the identity changed and the directory remains, warn and return 1 |

### Examples

Keepsake uses this feature: [keepsake.sh](../../examples/keepsake/keepsake.sh). The [coverage matrix](../../examples/keepsake/COVERAGE.md) names the check.

```bash
runtime_subdirCreate work
onClean() { runtime_purgeAll; }
onFail() { runtime_purge config work; }
eventRegister exitClean onClean 90
eventRegister exitError onFail 90
```

## Design

One directory per process. A later process does not see this session’s `secrets` unless the caller looks them up. `mkdir` / `chmod` run as the current user; failure is `fatal`. Stale purge is only `${prefix}_*` under `RUNTIME_BASE`. No `trap` and no `eventRegister` in this feature.

## Develop

Init uses `info` / `warn` / `fatal`. Tracks `__RUNTIME_DIR`, `__RUNTIME_SUBDIRS`, `__RUNTIME_MODE`.

Command substitutions read `stat`, `/proc`, and the owner record. The nullglob save/restore stays `${ shopt -p nullglob; }` in this shell.

Do not:

- `eventRegister` or install a trap from this feature
- Recreate `__RUNTIME_SUBDIRS` keys by hand
- Leave `nullglob` on (stale purge saves and restores it)

File: `sessionDir.sh` — init and the public calls.

### Tests

`sessionDir_TEST.sh` is part of `bash dev/selftest.sh`.
