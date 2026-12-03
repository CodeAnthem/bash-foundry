#!/usr/bin/env python3
"""Negative checks for dev/docs.py. A case that should fail must fail."""

import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import docs


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)


def tree(root, api="alpha_go", example=None, link="docs/runtime.md"):
    write(
        root / "src" / "essentials.sh",
        "essentials_init() { :; }\n"
        "declare -gA _ESSENTIALS_MODULE_DEPS=()\n",
    )
    write(root / "src" / "alpha" / "alpha.sh", "alpha_go() { :; }\n")
    write(
        root / "src" / "alpha" / "README.md",
        "# Alpha\n\n"
        "![uses none](https://img.shields.io/badge/uses-none-lightgrey?style=flat-square)\n"
        "![subshells no](https://img.shields.io/badge/subshells-no-2ea44f?style=flat-square)\n\n"
        "## Use\n\n"
        "| Call | Arguments | Effect |\n"
        "|------|-----------|--------|\n"
        f"| `{api}` | | does the thing |\n",
    )
    write(
        root / "docs" / "runtime.md",
        "| Call | Arguments | Effect |\n"
        "|------|-----------|--------|\n"
        "| `essentials_init` | | initialize |\n\n"
        "| Module | Loader requires | Calls | Optional |\n"
        "|---|---|---|---|\n"
        "| alpha | — | — | — |\n",
    )
    write(root / "README.md", f"[runtime]({link})\n")
    if example is not None:
        write(root / "examples" / "run.sh", example)


def expect(label, failures, needle):
    if not any(needle in item for item in failures):
        raise SystemExit(f"{label} did not fail with {needle!r}\n" + "\n".join(failures))


def main():
    with tempfile.TemporaryDirectory() as temp:
        root = Path(temp)
        good = root / "good"
        tree(good)
        failures = docs.check(good)
        if failures:
            raise SystemExit("valid tree failed\n" + "\n".join(failures))

        missing = root / "missing"
        tree(missing, api="alpha_other")
        expect("missing API", docs.check(missing), "undocumented alpha_go")
        expect("obsolete API", docs.check(missing), "obsolete alpha_other")

        broken = root / "broken"
        tree(broken, link="docs/missing.md")
        expect("broken link", docs.check(broken), "missing link")

        failing = root / "failing"
        tree(failing, example="#!/usr/bin/env bash\nexit 1\n")
        expect("failing example", docs.check(failing), "exited 1")
    print("OK", file=sys.stderr)


if __name__ == "__main__":
    main()
