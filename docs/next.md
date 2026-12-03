# Next

These are not implemented.

- A multiline prompt handles interrupt by calling `exit 130` directly. It does not call `trapRequestExit`, so the other exit hooks do not run. Documenting that difference does not fix it.

- Add demonstration programs that use the library the way an application does.
- Run those programs automatically, including a terminal and a failed run.
