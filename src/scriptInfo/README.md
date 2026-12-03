# Script Info

Script directory, name, and version for the running program.

[![uses logger](https://img.shields.io/badge/uses-logger-2ea44f?style=flat-square)](../logger/README.md)
![subshells no](https://img.shields.io/badge/subshells-no-2ea44f?style=flat-square)

## Use

Call after essentials has loaded. Loading is described in the [runtime guide](../../docs/runtime.md). Capture getters with `${ scriptInfo_get_name; }`.

### Config

Keys this feature reads from `essentials_config`. All three are required; source has no defaults. The configuration map is in the [runtime guide](../../docs/runtime.md).

| Key | Default | Meaning |
|-----|---------|---------|
| `SCRIPTINFO_DIR` | — | Script / source directory |
| `SCRIPTINFO_NAME` | — | Display name |
| `SCRIPTINFO_VERSION` | — | Version string |

A missing key exits 1 with `[ERROR] - [ScriptInfo] - <KEY> is required` on stderr.

### API

| Call | Arguments | Effect |
|------|-----------|--------|
| `scriptInfo_get` | — | Print every `key: value` pair |
| `scriptInfo_get_name` | — | Print the name |
| `scriptInfo_get_version` | — | Print the version |
| `scriptInfo_get_dir` | — | Print the directory |

### Examples

Keepsake uses this feature: [keepsake.sh](../../examples/keepsake/keepsake.sh). The [coverage matrix](../../examples/keepsake/COVERAGE.md) names the check.

```bash
name=${ scriptInfo_get_name; }
dir=${ scriptInfo_get_dir; }
```

## Develop

Init copies the three keys into `__ESSENTIALS_SCRIPTINFO` (`script_dir` / `script_name` / `script_version`). Reads use `${config[KEY]:-}` so `set -u` still hits the empty checks. Errors are `echo`, not `fatal`.

No subshells.

Do not:

- Route missing-key errors through logger (they `echo` and `exit 1`)
- Recreate `__ESSENTIALS_SCRIPTINFO` or rename its keys
- Depend on `scriptInfo_get` order (associative-array order)

File: `scriptInfo.sh` — init and the four getters.

### Tests

`scriptInfo_TEST.sh` is part of `bash dev/selftest.sh`.
