# Next

The multiline interrupt correction is not implemented.

- `examples/prompt/multiline-interrupt.sh` records the current behavior. The INT hook runs, the status is 130, and the exit preset does not run. The correction is for that path to run the exit presets as well. Recording the gap does not fix it.
