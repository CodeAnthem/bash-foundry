# Documentation checks

`bash dev/docs.sh` compares the public pages with the source. It checks:

- Repository-relative links in `README.md`, `docs/runtime.md`, and each module README.
- Every public function appears in that module's API table. `essentials_init` appears in the product README.
- Every configuration key and its default appear in the module table.
- The `uses` badges match calls of another module's public functions. The `subshells` badge matches command substitution, process substitution, and a subshell that starts a line.
- `bash -n` on `examples/`, and a run of those programs and the README quick start on Bash 5.3 or newer.
- User pages do not name Nix, NDS, `essentials_loadEssentials`, or claim that the examples are absent.
- An `--options` or `--selected` name in an example is declared in that example.

A person still has to read the prose. The script cannot tell whether an example teaches the feature, whether a limitation is complete, or whether a contract change was approved. It does not exercise an interactive terminal.
