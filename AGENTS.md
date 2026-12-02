# Agent notes

BashFoundry is the Bash 5.3 runtime loaded by `src/essentials.sh`. Public names stay `essentials_*`. The caller owns `essentials_config`.

- Read the feature README before calling or changing that feature. Do not duplicate a check the feature already makes.
- Keep work in the current shell. Capture our functions with `${ command; }`, not `$(command)`.
- `declare -f` is for a name chosen at runtime. It is not a test for logger, chrome, task, prompt, tty, ui, or the event bus.
- Do not add a Nix dependency, a BashProbe dependency in the runtime, or a fallback for a missing feature.
- `local -n` is for arrays. Pass the original array name into callees.
- Do not weaken tests. Run `bash dev/selftest.sh` and `bash dev/shellcheck.sh` on Bash 5.3. CI fetches BashProbe `da6ff0847e3743c0ede498e9b01d51b39638bee3` by SHA with no credential and refuses `BASHPROBE_LOCAL`. A local override is only for a checkout of that same tree. This candidate pin is replaced by the published Probe commit before the Foundry tag.
- ShellCheck warnings are fixed or commented at the site. Do not add a global disable.
- Update `CHANGELOG.md` when behaviour changes. Do not move an existing tag.
- Keep commits and pull requests in this repository. Do not copy private planning notes, machine paths, or demos that read another product's version file.
