# Next

These are not implemented.

- A multiline prompt handles interrupt by calling `exit 130` directly. It does not call `trapRequestExit`, so the other exit hooks do not run. Documenting that difference does not fix it.

- Run the suite on the oldest supported Bash 5.3 and on the current upstream release, not only on 5.3.0.
- Cache the compiled interpreters by their verified source hash, without trusting a cache written by another user.
- Use one verification path for a pull request, `main`, and a release.
- Add demonstration programs that use the library the way an application does.
- Run those programs automatically, including a terminal and a failed run.
