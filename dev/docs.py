#!/usr/bin/env python3
"""Check BashFoundry's public docs against the source."""

import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "src"
FAILS = []


def fail(message):
    FAILS.append(message)


def strip_line(line):
    if line.lstrip().startswith("#"):
        return ""
    return re.sub(r"\s+#.*", "", line)


def module_code(module):
    parts = []
    for path in sorted((SRC / module).glob("*.sh")):
        parts.append("\n".join(strip_line(line) for line in path.read_text().splitlines()))
    return "\n".join(parts)


def public_functions(module):
    names = set()
    for path in (SRC / module).glob("*.sh"):
        for line in path.read_text().splitlines():
            match = re.match(r"^([A-Za-z][A-Za-z0-9_]*)\(\)", line.strip())
            if match and not match.group(1).startswith("_"):
                names.add(match.group(1))
    if module == "logger":
        names.update(["verbose", "debug", "info", "warn", "error", "log", "fatal"])
    return names


def has_subshell(text):
    for line in text.splitlines():
        if re.search(r"\$\((?!\()", line) or "`" in line or "<(" in line or ">(" in line:
            return True
        if re.match(r"\s*\(\s*$", line):
            return True
    return False


def header(readme):
    return readme.split("## Use", 1)[0]


def api_section(readme):
    match = re.search(r"### API\n(.*?)(?:\n## |\Z)", readme, re.S)
    return match.group(1) if match else ""


def check_links(path):
    text = path.read_text()
    for target in re.findall(r"\[[^\]]*\]\(([^)]+)\)", text):
        if target.startswith(("http://", "https://", "mailto:")):
            continue
        clean = target.split("#", 1)[0]
        if not clean:
            continue
        resolved = (path.parent / clean).resolve()
        if not resolved.exists():
            fail(f"{path.relative_to(ROOT)}: missing link {target}")


def check_module(module):
    readme_path = SRC / module / "README.md"
    readme = readme_path.read_text()
    code = module_code(module)
    names = public_functions(module)
    api = api_section(readme)
    if names and not api:
        fail(f"{module}: public functions have no API section")
    for name in sorted(names):
        if name not in api:
            fail(f"{module}: {name} is not in the API table")

    for key, default in re.findall(
        r"(?:config|essentials_config)\[([A-Z0-9_]+)\]:-([^}]*)\}", code
    ):
        row = ""
        for line in readme.splitlines():
            if line.startswith("|") and f"`{key}`" in line:
                row = line
                break
        if not row:
            fail(f"{module}: config {key} is not in the table")
            continue
        cells = [cell.strip().strip("`") for cell in row.strip("|").split("|")]
        if default == "":
            blob = " ".join(cells).lower()
            if not any(word in blob for word in ("required", "empty", "—")):
                fail(f"{module}: {key} has no default and the table does not say so")
        elif not any(default == cell or default in cell for cell in cells[1:]):
            fail(f"{module}: {key} default {default!r} is not in its table row")

    uses = set()
    for other in sorted(p.name for p in SRC.iterdir() if p.is_dir()):
        if other == module:
            continue
        for name in public_functions(other):
            if re.search(r"(?<![\w.])" + re.escape(name) + r"(?![\w])", code):
                uses.add(other)
                break
            if re.search(r"declare\s+-f\s+" + re.escape(name) + r"\b", code):
                uses.add(other)
                break
    badged = set(re.findall(r"uses-([A-Za-z]+)-", header(readme)))
    badged.discard("none")
    if uses != badged:
        fail(f"{module}: use badges {sorted(badged)} != calls {sorted(uses)}")
    sub = "yes" if "subshells-yes" in header(readme) else "no"
    want = "yes" if has_subshell(code) else "no"
    if sub != want:
        fail(f"{module}: subshells badge is {sub}, source is {want}")


def check_fences(path):
    text = path.read_text()
    for fence in re.findall(r"```bash\n(.*?)```", text, re.S):
        for name in re.findall(r"--options\s+([A-Za-z_][A-Za-z0-9_]*)", fence):
            if f"declare -a {name}=" not in fence and f"declare -a {name} " not in fence:
                fail(f"{path.relative_to(ROOT)}: --options {name} is not declared in that example")
        for name in re.findall(r"--selected\s+([A-Za-z_][A-Za-z0-9_]*)", fence):
            if f"declare -a {name}=" not in fence:
                fail(f"{path.relative_to(ROOT)}: --selected {name} is not declared in that example")


def check_words():
    banned = ("Nix", "NDS", "essentials_loadEssentials", "Interactive demos are not")
    paths = [ROOT / "README.md", ROOT / "docs" / "runtime.md"]
    paths.extend(SRC.glob("*/README.md"))
    for path in paths:
        text = path.read_text()
        for word in banned:
            if word in text:
                fail(f"{path.relative_to(ROOT)}: contains {word}")


def run_examples():
    bash = subprocess.run(
        ["bash", "-c", 'printf "%s.%s\\n" "${BASH_VERSINFO[0]}" "${BASH_VERSINFO[1]}"'],
        check=True,
        capture_output=True,
        text=True,
    ).stdout.strip()
    for path in sorted((ROOT / "examples").rglob("*.sh")):
        result = subprocess.run(["bash", "-n", str(path)], capture_output=True, text=True)
        if result.returncode != 0:
            fail(f"{path.relative_to(ROOT)}: bash -n failed\n{result.stderr}")
        elif tuple(int(part) for part in bash.split(".")) >= (5, 3):
            result = subprocess.run(
                ["bash", str(path)], capture_output=True, text=True, timeout=30
            )
            if result.returncode != 0:
                fail(f"{path.relative_to(ROOT)}: example failed\n{result.stderr}")
    readme = (ROOT / "README.md").read_text()
    match = re.search(r"```bash\n(#!/usr/bin/env bash\n.*?info \"ready\".*?)```", readme, re.S)
    if not match:
        fail("README.md: quick start fence is missing")
        return
    if tuple(int(part) for part in bash.split(".")) < (5, 3):
        return
    script = ROOT / ".docs-quickstart.sh"
    script.write_text(match.group(1))
    try:
        result = subprocess.run(["bash", str(script)], capture_output=True, text=True, timeout=30)
        if result.returncode != 0:
            fail(f"README quick start failed\n{result.stderr}")
    finally:
        script.unlink(missing_ok=True)


def main():
    for path in [ROOT / "README.md", ROOT / "docs" / "runtime.md", *SRC.glob("*/README.md")]:
        check_links(path)
    if "essentials_init" not in (ROOT / "README.md").read_text():
        fail("README.md: essentials_init is missing")
    for module in sorted(p.name for p in SRC.iterdir() if p.is_dir()):
        check_module(module)
        check_fences(SRC / module / "README.md")
    check_words()
    run_examples()
    if FAILS:
        print("\n".join(FAILS), file=sys.stderr)
        return 1
    print("OK", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
