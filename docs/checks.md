# Documentation checks

`bash dev/docs.sh` is separate from `bash dev/selftest.sh`. Continuous integration and the release workflow run both. `python3` runs the check. Python is a development tool. The library does not use it.

## Static checks

These compare structured contracts with the source. Editing the prose does not require a change to the checker.

- A repository-relative link resolves to a file.
- A `Call` table lists each public function, and every row names a public function. A name that is only in the source is undocumented. A name that is only in the table is obsolete.
- A `Key` / `Default` row matches a configuration key and the default written in the source. An empty default is `—`.
- The relations table has three columns, and they are not the same fact. Loader requires is read from `_ESSENTIALS_MODULE_DEPS`. Calls and optional integrations are a heuristic over `declare -f` and nearby command names. That is not a Bash parser. It does not prove that a call runs, that a guard means what it appears to mean, or that the prose is semantically correct. The page badge lists the Calls column only.
- The subshells badge matches command substitution, process substitution, and a subshell that starts a line.
- `examples/CLASS` lists every `examples/**/*.sh` once, as `run`, `integration`, or `helper`. A missing list, an unknown file, or a file with no row fails the check. Nothing is skipped quietly.
- `run` scripts, and a fenced `bash` program whose first line is a `#!` line, are syntax-checked and run. The run uses a private temporary directory, a private `TMPDIR` and `HOME`, and an empty stdin. It does not open a terminal. A noninteractive run is not interactive verification.
- `integration` and `helper` scripts are syntax-checked and not run. `bash examples/keepsake/verify.sh` and `bash examples/keepsake/isolate.sh` stay dedicated checks. The documentation run also fails if `/usr/local/bin/bash` changes.

## Manual review

Static validation does not establish semantic correctness. A person still has to decide whether the prose teaches the feature, whether a limitation is complete, whether an optional integration is something a caller should rely on, and whether a contract change was approved. Interactive use, including a terminal and a failed run, is not executed here.
