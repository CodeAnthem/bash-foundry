# Changelog

## 0.1.0

First published release. The code comes from ThunderCast Essentials 3.0.0.

- `essentials_init` refuses Bash older than 5.3 before it sources later files. The configurable `BASHVERSION_*` check is unchanged: an unset major still does not add a second requirement.
- A chrome sync publishes the pending partial line before it acks. A parent that continues immediately no longer observes an empty mirror.
- Development scripts resolve BashProbe from `BASHPROBE_SHA`, or from `BASHPROBE_LOCAL` outside CI. A private BashProbe checkout uses `BASHPROBE_TOKEN` and does not put that token in the git URL. Pull requests do not receive that token. CI builds Bash 5.3.0 from the signed pin.
- Empty prompt fields are assigned `""`. The string `paste` and the `__PROMPT` key `cursor` are quoted where ShellCheck read them as variables. The values are unchanged.
- Interactive demos are not in this release.

Public names are unchanged: `essentials.sh`, `essentials_init`, and `essentials_config`.

Before 1.0.0, a minor version may change behaviour. The changelog will say so. Patch versions stay compatible. Tags are not moved.
