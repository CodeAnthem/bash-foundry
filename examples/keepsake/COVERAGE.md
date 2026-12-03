# Keepsake coverage

`bash examples/keepsake/verify.sh` is the check. A zero exit from `keepsake.sh` alone is not that check. The script looks at status, files, the fail path, and the restored terminal.

| Feature | Exercised by | What the check requires |
|---|---|---|
| logger | pack scopes, compose, and `logger_markError` | `logs/compose.log` exists; a bad archive name warns; an unreadable file exits 1 |
| eventBus | `keepsake.packed` | `packed` contains the archive name |
| trapBridge | INT during the menu, and the exit presets | cancel exits 130 and removes the scratch directory |
| scriptInfo | banner and manifest | manifest contains `version 0.1.0` |
| ui | banner, warning, rows | invalid name is shown; the list prints the note names |
| prompt | select, text, and confirm | `9` is rejected, `bad/name` is rejected, and declining replace keeps the old archive after the source file changed |
| progress | the copy bar | both notes are in the archive |
| task | pack OK and pack FAIL | `[OK]` on the good pack; the unreadable file exits 1 with no manifest |
| console | one line per copied note | the direct pack prints `copied alpha.txt` |
| chrome | the interactive frame | `chrome-on` is written only on a terminal |
| ttyHandler | guard and restore | `stty` after pack, cancel, and failure matches `stty` before |
| sessionDir | stage directory, then purge | no `keepsake_*` directory remains |
| importer | `commands/*.sh` | pack and list come from those files |
| bashVersion | `--require 9 0` | status 1 and the BashVersion error |
| rootReexec | [rootReexec.sh](../rootReexec/rootReexec.sh) | `verify.sh` checks a sudo that exits non-zero and the disabled case. `isolate.sh` is the unprivileged-to-root check, and only inside its private mount namespace |

`.` and `..` are rejected before pack or list touches an archive path. [multiline-interrupt.sh](../prompt/multiline-interrupt.sh) sends a real interrupt: status 130, the `exit` hook once, the `exitError` hook once, and the same terminal settings afterwards.

The [recording](recordings/pack.raw) is the pseudo-terminal session. [pack.txt](recordings/pack.txt) is that session with the frame controls removed. [pack.png](recordings/pack.png) is a rendering of those lines.
