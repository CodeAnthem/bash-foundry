#!/usr/bin/env python3
"""Check BashFoundry documentation against structured source contracts.

Static checks compare tables, badges, links, and executable files with the
source. They do not judge whether the prose is right. That review is described
in docs/checks.md.
"""

import hashlib
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
IDENT = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")
IF_RE = re.compile(r"(?:^|[;&|])\s*if\b")
ELIF_RE = re.compile(r"(?:^|[;&|])\s*elif\b")
FI_RE = re.compile(r"(?:^|[;&|])\s*fi\b")


def fail(items, message):
    items.append(message)


def code_lines(path):
    lines = []
    for line in path.read_text().splitlines():
        if line.lstrip().startswith("#"):
            continue
        lines.append(re.sub(r"\s+#.*", "", line))
    return lines


def defined_names(lines):
    names = set()
    text = "\n".join(lines)
    for line in lines:
        match = re.match(r"\s*([A-Za-z][A-Za-z0-9_]*)\(\)", line)
        if match and not match.group(1).startswith("_"):
            names.add(match.group(1))
    if re.search(r'eval "\$\{level\}\(\)', text):
        match = re.search(r'case "\$level" in\s*([A-Za-z0-9_|]+)\)', text)
        if match:
            names.update(part for part in match.group(1).split("|") if part)
    return names


def has_subshell(lines):
    for line in lines:
        if re.search(r"\$\((?!\()", line) or "`" in line or "<(" in line or ">(" in line:
            return True
        if re.match(r"\s*\(\s*$", line):
            return True
    return False


def markdown_tables(text):
    """Yield (header cells, rows of cells) for each markdown table."""
    lines = text.splitlines()
    index = 0
    while index < len(lines):
        if not lines[index].startswith("|"):
            index += 1
            continue
        block = []
        while index < len(lines) and lines[index].startswith("|"):
            block.append(lines[index])
            index += 1
        if len(block) < 2:
            continue
        cells = lambda row: [cell.strip().strip("`") for cell in row.strip().strip("|").split("|")]
        header = cells(block[0])
        rows = []
        for row in block[2:]:
            parsed = cells(row)
            if parsed and not set("".join(parsed)) <= set("-: "):
                rows.append(parsed)
        yield header, rows


def call_names(text):
    names = set()
    for header, rows in markdown_tables(text):
        if not header or header[0] != "Call":
            continue
        for row in rows:
            for token in re.findall(r"[A-Za-z_][A-Za-z0-9_]*", row[0]):
                if IDENT.match(token) and not token.startswith("_"):
                    names.add(token)
    return names


def column_names(cell):
    if cell.strip("—- ") == "" or cell in ("—", "-"):
        return set()
    return set(cell.split())


def config_defaults(text):
    found = {}
    for match in re.finditer(r"(?:config|essentials_config)\[([A-Z0-9_]+)\]:-", text):
        depth = 1
        end = match.end()
        while end < len(text) and depth:
            if text[end] == "{":
                depth += 1
            elif text[end] == "}":
                depth -= 1
            if depth:
                end += 1
        found.setdefault(match.group(1), set()).add(text[match.end():end])
    return found


def documented_defaults(text):
    documented = {}
    for header, rows in markdown_tables(text):
        if not header or header[0] != "Key" or len(header) < 2 or header[1] != "Default":
            continue
        for row in rows:
            if len(row) < 2:
                continue
            keys = re.findall(r"[A-Z][A-Z0-9_]*", row[0])
            parts = [part.strip() for part in re.split(r"\s+/\s+", row[1])]
            values = []
            for part in parts:
                token = part.strip("`").strip()
                values.append("" if token in ("", "—") else token)
            if len(values) == 1:
                values = values * len(keys)
            if len(values) != len(keys):
                documented.setdefault("__bad__", set()).add(row[0])
                continue
            for key, value in zip(keys, values):
                documented[key] = value
    return documented


def loader_edges(text):
    match = re.search(r"_ESSENTIALS_MODULE_DEPS=\((.*?)\)", text, re.S)
    edges = {}
    if not match:
        return edges
    for item in re.finditer(
        r"\[([A-Za-z0-9_]+)\]=\"([^\"]*)\"|\[([A-Za-z0-9_]+)\]=([A-Za-z0-9_]+)",
        match.group(1),
    ):
        if item.group(1):
            edges[item.group(1)] = set(item.group(2).split())
        else:
            edges[item.group(3)] = {item.group(4)}
    return edges


def module_relations(module, lines, owners):
    """Return (direct calls, guarded calls). Guards are declare -f checks."""

    def owners_of(name):
        return {item for item in owners.get(name, ()) if item != module}

    def guarded_by(condition):
        positive = set(re.findall(r"declare\s+-f\s+([A-Za-z_][A-Za-z0-9_]*)", condition))
        negative = set(re.findall(r"!\s*declare\s+-f\s+([A-Za-z_][A-Za-z0-9_]*)", condition))
        mods = set()
        for name in positive - negative:
            mods |= owners_of(name)
        return mods

    direct, optional = set(), set()
    stack, function_optional, pending = [], set(), None
    for raw in lines:
        if re.match(r"^[A-Za-z_][A-Za-z0-9_]*\(\)", raw):
            function_optional = set()
        text = raw.strip()
        if pending is not None:
            pending += " " + text
            if re.search(r"\bthen\b", text):
                stack.append(guarded_by(pending))
                pending = None
            continue
        opens = len(IF_RE.findall(text))
        closes = len(FI_RE.findall(text))
        elifs = len(ELIF_RE.findall(text))
        if (opens or elifs) and not re.search(r"\bthen\b", text):
            pending = text
            continue
        local = set()
        if opens and closes >= opens:
            local = guarded_by(text)
        elif opens:
            stack.append(guarded_by(text))
        elif elifs and stack:
            stack[-1] = guarded_by(text)
        if re.search(r"\|\|\s*return\b", text):
            for name in re.findall(r"declare\s+-f\s+([A-Za-z_][A-Za-z0-9_]*)", text):
                if not re.search(r"!\s*declare\s+-f\s+" + name + r"\b", text):
                    function_optional |= owners_of(name)
        active = set(function_optional) | local
        for item in stack:
            active |= item
        scrubbed = re.sub(r"declare\s+-f\s+[A-Za-z_][A-Za-z0-9_]*", " ", text)
        called = set()
        for name in owners:
            if owners_of(name) and re.search(r"(?<![\w.-])" + re.escape(name) + r"(?![\w])", scrubbed):
                called |= owners_of(name)
        for item in called:
            (optional if item in active else direct).add(item)
        for _ in range(min(closes, len(stack))):
            stack.pop()
    return direct, optional


def relative_links(path):
    missing = []
    for target in re.findall(r"\[[^\]]*\]\(([^)]+)\)", path.read_text()):
        if target.startswith(("http://", "https://", "mailto:")):
            continue
        clean = target.split("#", 1)[0]
        if clean and not (path.parent / clean).resolve().exists():
            missing.append(f"{path}: missing link {target}")
    return missing


EXAMPLE_KINDS = {"run", "integration", "helper"}


def interpreter_stamp():
    """Identity of the installed Bash. Absence is an identity."""
    path = Path("/usr/local/bin/bash")
    if not path.exists() and not path.is_symlink():
        return "absent"
    info = path.lstat()
    if path.is_symlink():
        body = os.readlink(path)
        kind = "link"
    elif path.is_file():
        body = hashlib.sha256(path.read_bytes()).hexdigest()
        kind = "file"
    else:
        body = ""
        kind = "other"
    return (info.st_dev, info.st_ino, info.st_size, kind, body)


def example_classes(root):
    """Return ({relative path: kind}, failures). Every shell file needs one row."""
    examples = root / "examples"
    if not examples.is_dir():
        return {}, []
    found = sorted(
        path.relative_to(examples).as_posix()
        for path in examples.rglob("*.sh")
        if path.is_file()
    )
    failures = []
    listed = {}
    manifest = examples / "CLASS"
    if not manifest.is_file():
        if found:
            failures.append("examples/CLASS is missing")
        return listed, failures
    for lineno, raw in enumerate(manifest.read_text().splitlines(), 1):
        line = raw.split("#", 1)[0].strip()
        if not line:
            continue
        parts = line.split()
        if len(parts) != 2 or parts[0] not in EXAMPLE_KINDS:
            failures.append(
                f"examples/CLASS:{lineno}: expected 'run|integration|helper path'"
            )
            continue
        kind, rel = parts
        if rel in listed:
            failures.append(f"examples/CLASS:{lineno}: duplicate {rel}")
        listed[rel] = kind
    for rel in found:
        if rel not in listed:
            failures.append(f"unclassified example {rel}")
    for rel in listed:
        if rel not in found:
            failures.append(f"examples/CLASS names missing {rel}")
    return listed, failures


def run_isolated(script, root):
    """Run one program with a private temp directory. Stdin is not a terminal."""
    with tempfile.TemporaryDirectory() as temp:
        env = os.environ.copy()
        env["TMPDIR"] = temp
        env["HOME"] = temp
        env.pop("BASH_ENV", None)
        result = subprocess.run(
            ["bash", str(script)],
            cwd=temp,
            env=env,
            stdin=subprocess.DEVNULL,
            capture_output=True,
            text=True,
            timeout=30,
        )
        if result.returncode != 0:
            return f"{script}: example exited {result.returncode}\n{result.stderr}"
    return ""


def run_fences(root):
    failures = []
    pages = [root / "README.md", root / "docs" / "runtime.md"]
    pages.extend((root / "src").glob("*/README.md"))
    for page in pages:
        if not page.is_file():
            continue
        for fence in re.findall(r"```bash\n(.*?)```", page.read_text(), re.S):
            body = fence.strip("\n")
            first = next((line for line in body.splitlines() if line.strip()), "")
            if not first.startswith("#!"):
                continue
            with tempfile.TemporaryDirectory() as temp:
                temp_path = Path(temp)
                link = temp_path / "src"
                if (root / "src").is_dir() and not link.exists():
                    link.symlink_to(root / "src")
                script = temp_path / "program.sh"
                script.write_text(body + "\n")
                env = os.environ.copy()
                env["TMPDIR"] = temp
                env["HOME"] = temp
                env.pop("BASH_ENV", None)
                result = subprocess.run(
                    ["bash", str(script)],
                    cwd=temp,
                    env=env,
                    stdin=subprocess.DEVNULL,
                    capture_output=True,
                    text=True,
                    timeout=30,
                )
                if result.returncode != 0:
                    failures.append(
                        f"{page.relative_to(root)}: fenced program exited {result.returncode}\n{result.stderr}"
                    )
    return failures


def check(root):
    """Return static-check failures for a BashFoundry-shaped tree."""
    failures = []
    src = root / "src"
    modules = sorted(path.name for path in src.iterdir() if path.is_dir()) if src.is_dir() else []
    lines = {module: [] for module in modules}
    for module in modules:
        for path in sorted((src / module).glob("*.sh")):
            lines[module].extend(code_lines(path))
    owners = {}
    defined = {}
    for module in modules:
        defined[module] = defined_names(lines[module])
        for name in defined[module]:
            owners.setdefault(name, set()).add(module)
    essentials = src / "essentials.sh"
    essentials_text = essentials.read_text() if essentials.is_file() else ""
    loader = loader_edges(essentials_text)
    runtime = root / "docs" / "runtime.md"
    runtime_text = runtime.read_text() if runtime.is_file() else ""
    documented_entry = call_names(runtime_text)
    for name in defined_names(code_lines(essentials) if essentials.is_file() else []):
        if name not in documented_entry:
            fail(failures, f"undocumented entry {name}")
    for name in documented_entry:
        if essentials.is_file() and name not in defined_names(code_lines(essentials)):
            fail(failures, f"obsolete entry {name}")

    relations = {}
    for header, rows in markdown_tables(runtime_text):
        if header[:4] == ["Module", "Loader requires", "Calls", "Optional"]:
            for row in rows:
                if len(row) >= 4:
                    relations[row[0]] = (
                        column_names(row[1]),
                        column_names(row[2]),
                        column_names(row[3]),
                    )
    for module in modules:
        readme_path = src / module / "README.md"
        if not readme_path.is_file():
            fail(failures, f"{module}: README.md is missing")
            continue
        readme = readme_path.read_text()
        documented = call_names(readme)
        for name in sorted(defined[module] - documented):
            fail(failures, f"{module}: undocumented {name}")
        for name in sorted(documented - defined[module]):
            fail(failures, f"{module}: obsolete {name}")
        defaults = config_defaults("\n".join(lines[module]))
        documented_config = documented_defaults(readme)
        if "__bad__" in documented_config:
            fail(failures, f"{module}: a config row has a different number of keys and defaults")
        for key, values in defaults.items():
            if len(values) != 1:
                fail(failures, f"{module}: {key} has more than one default in the source")
                continue
            value = next(iter(values))
            if key not in documented_config:
                fail(failures, f"{module}: undocumented config {key}")
            elif documented_config[key] != value:
                fail(failures, f"{module}: {key} default {documented_config[key]!r} != {value!r}")
        for key in documented_config:
            if key == "__bad__":
                continue
            if key not in defaults:
                fail(failures, f"{module}: obsolete config {key}")
        direct, optional = module_relations(module, lines[module], owners)
        if module not in relations:
            fail(failures, f"{module}: missing relations row")
        else:
            want_loader, want_calls, want_optional = relations[module]
            if want_loader != loader.get(module, set()):
                fail(failures, f"{module}: loader column != _ESSENTIALS_MODULE_DEPS")
            if want_calls != direct:
                fail(failures, f"{module}: calls column != unguarded calls")
            if want_optional != optional:
                fail(failures, f"{module}: optional column != guarded calls")
        header = readme.split("## Use", 1)[0]
        badges = set(re.findall(r"uses-([A-Za-z]+)-", header))
        badges.discard("none")
        if badges != direct:
            fail(failures, f"{module}: call badges {sorted(badges)} != {sorted(direct)}")
        if not direct and "uses-none" not in header:
            fail(failures, f"{module}: no unguarded calls, so the badge is uses-none")
        if direct and "uses-none" in header:
            fail(failures, f"{module}: uses-none contradicts an unguarded call")
        subshell = "yes" if "subshells-yes" in header else "no" if "subshells-no" in header else ""
        want = "yes" if has_subshell(lines[module]) else "no"
        if subshell != want:
            fail(failures, f"{module}: subshells badge is {subshell or 'missing'}, source is {want}")
    extra = set(relations) - set(modules)
    for module in sorted(extra):
        fail(failures, f"obsolete relations row {module}")
    for path in [root / "README.md", runtime, root / "CONTRIBUTING.md"]:
        if path.is_file():
            failures.extend(relative_links(path))
    for path in src.glob("*/README.md"):
        failures.extend(relative_links(path))
    examples = root / "examples"
    if examples.is_dir():
        listed, class_failures = example_classes(root)
        failures.extend(class_failures)
        before = interpreter_stamp()
        for path in sorted(examples.rglob("*.sh")):
            if not path.is_file():
                continue
            rel = path.relative_to(examples).as_posix()
            syntax = subprocess.run(["bash", "-n", str(path)], capture_output=True, text=True)
            if syntax.returncode != 0:
                fail(failures, f"{path.relative_to(root)}: bash -n failed\n{syntax.stderr}")
                continue
            if class_failures or listed.get(rel) != "run":
                continue
            message = run_isolated(path, root)
            if message:
                failures.append(message)
        if interpreter_stamp() != before:
            fail(failures, "documentation examples changed /usr/local/bin/bash")
    failures.extend(run_fences(root))
    return failures


def main():
    failures = check(ROOT)
    if failures:
        print("\n".join(failures), file=sys.stderr)
        return 1
    print("OK", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
