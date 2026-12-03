# Keepsake coverage

`bash examples/keepsake/verify.sh` is the check. A zero exit from `keepsake.sh` alone is not that check. The script looks at status, files, the fail path, and the restored terminal.

| Feature | Exercised by | What the check requires |
|---|---|---|
| logger | pack scopes, compose, and `logger_markError` | `logs/compose.log` exists; a bad archive name warns; an unreadable file exits 1 |
| eventBus | `keepsake.packed` | `packed` contains the archive name |
| trapBridge | INT during the menu, and the exit presets | cancel exits 130 and removes the scratch directory |
| scriptInfo | banner and manifest | manifest contains `version 0.1.0` |
| ui | banner, warning, rows | invalid name is shown; the list prints the note names |
| prompt | select, text, and confirm | `9` is rejected, `bad/name` is rejected, declining replace leaves `alpha.txt` |
| progress | the copy bar | both notes are in the archive |
| task | pack OK and pack FAIL | `[OK]` on the good pack; the unreadable file exits 1 with no manifest |
| console | one line per copied note | the direct pack prints `copied alpha.txt` |
| chrome | the interactive frame | `chrome-on` is written only on a terminal |
| ttyHandler | guard and restore | `stty` after pack, cancel, and failure matches `stty` before |
| sessionDir | stage directory, then purge | no `keepsake_*` directory remains |
| importer | `commands/*.sh` | pack and list come from those files |
| bashVersion | `--require 9 0` | status 1 and the BashVersion error |
| rootReexec | [rootReexec.sh](../rootReexec/rootReexec.sh) | `--enable` re-execs through sudo, or sudo itself refuses; without `--enable` it stays off |

[multiline-interrupt.sh](../prompt/multiline-interrupt.sh) is the focused reproduction for the known gap: a multiline prompt's interrupt runs the INT hook and exits 130, and the exit preset does not run. The backup uses select, text, and confirm, so its cancel goes through `trapRequestExit`.

The [recording](recordings/pack.raw) is the pseudo-terminal session. [pack.txt](recordings/pack.txt) is that session with the frame controls removed. [pack.png](recordings/pack.png) is a rendering of those lines.
