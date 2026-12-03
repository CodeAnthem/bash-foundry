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
        write(root / "examples" / "CLASS", "run run.sh\n")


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

        wrong_default = root / "default"
        tree(wrong_default)
        write(
            wrong_default / "src" / "alpha" / "alpha.sh",
            'alpha_go() { : "${config[ALPHA_N]:-1}"; }\n',
        )
        readme = (wrong_default / "src" / "alpha" / "README.md").read_text()
        readme += (
            "\n| Key | Default | Meaning |\n"
            "|-----|---------|---------|\n"
            "| `ALPHA_N` | `9` | count |\n"
        )
        write(wrong_default / "src" / "alpha" / "README.md", readme)
        expect("wrong default", docs.check(wrong_default), "default '9' != '1'")

        wrong_loader = root / "loader"
        tree(wrong_loader)
        write(
            wrong_loader / "src" / "essentials.sh",
            "essentials_init() { :; }\n"
            "declare -gA _ESSENTIALS_MODULE_DEPS=([alpha]=beta)\n",
        )
        expect("wrong loader", docs.check(wrong_loader), "loader column")

        wrong_call = root / "call"
        tree(wrong_call)
        write(wrong_call / "src" / "beta" / "beta.sh", "beta_go() { :; }\n")
        write(
            wrong_call / "src" / "beta" / "README.md",
            "# Beta\n\n"
            "![uses none](https://img.shields.io/badge/uses-none-lightgrey?style=flat-square)\n"
            "![subshells no](https://img.shields.io/badge/subshells-no-2ea44f?style=flat-square)\n\n"
            "## Use\n\n"
            "| Call | Arguments | Effect |\n"
            "|------|-----------|--------|\n"
            "| `beta_go` | | goes |\n",
        )
        write(wrong_call / "src" / "alpha" / "alpha.sh", "alpha_go() { beta_go; }\n")
        runtime = (wrong_call / "docs" / "runtime.md").read_text()
        runtime += "| beta | — | — | — |\n"
        write(wrong_call / "docs" / "runtime.md", runtime)
        expect("wrong call", docs.check(wrong_call), "calls column")

        wrong_optional = root / "optional"
        tree(wrong_optional)
        write(wrong_optional / "src" / "beta" / "beta.sh", "beta_go() { :; }\n")
        write(
            wrong_optional / "src" / "beta" / "README.md",
            "# Beta\n\n"
            "![uses none](https://img.shields.io/badge/uses-none-lightgrey?style=flat-square)\n"
            "![subshells no](https://img.shields.io/badge/subshells-no-2ea44f?style=flat-square)\n\n"
            "## Use\n\n"
            "| Call | Arguments | Effect |\n"
            "|------|-----------|--------|\n"
            "| `beta_go` | | goes |\n",
        )
        write(
            wrong_optional / "src" / "alpha" / "alpha.sh",
            "alpha_go() {\n"
            "    if declare -f beta_go >/dev/null; then\n"
            "        beta_go\n"
            "    fi\n"
            "}\n",
        )
        runtime = (wrong_optional / "docs" / "runtime.md").read_text()
        runtime += "| beta | — | — | — |\n"
        write(wrong_optional / "docs" / "runtime.md", runtime)
        expect("wrong optional", docs.check(wrong_optional), "optional column")

        bare = root / "bare"
        tree(bare)
        write(bare / "examples" / "extra.sh", "#!/usr/bin/env bash\nexit 0\n")
        expect("unclassified example", docs.check(bare), "examples/CLASS is missing")

        omitted = root / "omitted"
        tree(omitted, example="#!/usr/bin/env bash\nexit 0\n")
        write(omitted / "examples" / "extra.sh", "#!/usr/bin/env bash\nexit 0\n")
        expect("omitted example", docs.check(omitted), "unclassified example extra.sh")

        held = root / "held"
        tree(held)
        write(held / "examples" / "hold.sh", "#!/usr/bin/env bash\nexit 1\n")
        write(held / "examples" / "CLASS", "integration hold.sh\n")
        held_failures = docs.check(held)
        if held_failures:
            raise SystemExit("integration example was executed\n" + "\n".join(held_failures))

        syntax = root / "syntax"
        tree(syntax)
        write(syntax / "examples" / "bad.sh", "#!/usr/bin/env bash\nif\n")
        write(syntax / "examples" / "CLASS", "helper bad.sh\n")
        expect("helper syntax", docs.check(syntax), "bash -n failed")
    print("OK", file=sys.stderr)


if __name__ == "__main__":
    main()
