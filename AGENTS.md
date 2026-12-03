# Agent notes

BashFoundry is the Bash 5.3 runtime loaded by `src/essentials.sh`. Public names stay `essentials_*`. The caller owns `essentials_config`.

- Read the feature README before calling or changing that feature. Do not duplicate a check the feature already makes.
- Keep work in the current shell. Capture our functions with `${ command; }`, not `$(command)`.
- `declare -f` is for a name chosen at runtime. It is not a test for logger, chrome, task, prompt, tty, ui, or the event bus.
- Do not add a Nix dependency, a BashProbe dependency in the runtime, or a fallback for a missing feature.
- `local -n` is for arrays. Pass the original array name into callees.
- Do not weaken tests. Run `bash dev/selftest.sh` and `bash dev/shellcheck.sh` on Bash 5.3.0 and on the latest version in `dev/compatibility/versions.txt`. CI fetches the BashProbe SHA in `dev/pins.sh` with no credential and refuses `BASHPROBE_LOCAL`. A local override is only for a checkout of that same tree. Do not claim an older Bash is supported. `essentials_init` must return the 5.3 error before later files are sourced.
- ShellCheck warnings are fixed or commented at the site. Do not add a global disable.
- Update `CHANGELOG.md` when behaviour changes. Do not move an existing tag.

## Definition of done

Read the feature README, `docs/runtime.md`, and the feature's tests before changing behavior.

A behavioral change updates every item that the change affects:

- The feature README and the API reference.
- Configuration and compatibility documentation.
- Feature, regression, and integration tests.
- Examples and demonstration programs. A change that affects a public feature keeps that feature's row in `examples/keepsake/COVERAGE.md` honest, or the focused example that row names, and `bash examples/keepsake/verify.sh` must still pass on every interpreter in `dev/compatibility/versions.txt`. Do not drop a row or skip the terminal, the failure, or the cancel case to make that script pass. `examples/CLASS` decides which examples `dev/docs.sh` may run. The root re-exec is `bash examples/keepsake/isolate.sh` in CI and release. Do not install an interpreter on the host to satisfy it, and do not count a sudo refusal as root.
- `CHANGELOG.md`.

If one of those does not need to change, say so in the pull request and why.

`bash dev/docs.sh` is separate from the native tests. Both must pass, with ShellCheck. The documentation check does not replace reading the prose.

Do not weaken or delete an assertion to obtain a pass. Do not change an expected result to fit a defect. Do not skip a test or hide an unexpected failure. Do not reduce the Bash versions the suite runs. Do not add behavior that exists only so a test can pass. Do not claim a check passed unless that check was executed.

An intentional contract change or a removed test needs maintainer approval and a written reason. Where practical, a regression test fails before the fix and passes after it.
- Keep commits and pull requests in this repository. Do not copy private planning notes, machine paths, or demos that read another product's version file.
