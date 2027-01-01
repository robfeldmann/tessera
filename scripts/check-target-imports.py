#!/usr/bin/env python3
"""Check what sources import and name: declared dependencies, and no hidden kinds.

SwiftPM lets a target import a module that only a declared dependency pulls in, so a
missing declaration compiles until the dependency's own graph changes. It also leaves the
target's objects out of the rebuild when the undeclared module changes, which makes
incremental test builds fail on stale layouts. This script reads each target's sources, as
`swift package describe --type json` reports them (the manifest's resolved `path` and
`sources`, which `dump-package` does not carry), and prints
`target: imports X, not declared` for every imported module that is a module of the
package and not among the target's dependencies. It runs offline in about a second per
package. Imports in comments and string literals do not count; binary targets are skipped.

It also fails for a Swift or Markdown file under `Sources/`, `Tests/`, `Snippets/`, or
`Examples/` that names `@_spi(Kinds)`: what a program cannot write is `package`.

What it does not cover:

- A module reached only through a facade's re-export (`Tessera`, `TesseraTerminal`, the
  test support modules): a target that imports `TesseraWidgets` and declares `Tessera`
  passes in `Examples`, where `TesseraWidgets` is no product. In the root package the
  facade's own dependency list is not expanded into declarations either.
- Root modules that are not products, seen from `Examples/Package.swift`: an example can
  declare a product of the root package, never one of its other targets. Only the direct
  dependencies of `Tessera` count as reached through it; any other such import fails unless
  it is in `UNDECLARABLE_EXAMPLE_IMPORTS`.

Usage: check-target-imports.py

exit 1 on a gap, 2 when SwiftPM cannot describe a package
"""

from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
from collections.abc import Mapping
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parent.parent
FACADE_PRODUCT = "Tessera"
# Imports an example cannot declare, since the module is no product of the root package.
UNDECLARABLE_EXAMPLE_IMPORTS: frozenset[tuple[str, str]] = frozenset(
    {
        ("Phase3ProtocolsDemo", "TesseraTerminalANSI"),
    }
)
IMPORT_RE = re.compile(
    r"^\s*(?:@\w+(?:\([^)]*\))?\s+)*(?:(?:public|package|internal|fileprivate|private)\s+)?"
    r"import\s+(?:(?:struct|class|enum|protocol|func|var|let|typealias)\s+)?(\w+)"
)


HIDDEN_ROOTS = ("Sources", "Tests", "Snippets", "Examples")
HIDDEN_RE = re.compile(r"@_spi\(\s*Kinds\s*\)")


def blank_non_code(text: str) -> str:
    """Return `text` with comments and string literals replaced by spaces, newlines kept."""
    out: list[str] = []
    i, n = 0, len(text)
    comment_depth = 0
    while i < n:
        two = text[i : i + 2]
        if comment_depth:
            if two == "/*":
                comment_depth += 1
                out.append("  ")
                i += 2
            elif two == "*/":
                comment_depth -= 1
                out.append("  ")
                i += 2
            else:
                out.append("\n" if text[i] == "\n" else " ")
                i += 1
        elif two == "//":
            while i < n and text[i] != "\n":
                out.append(" ")
                i += 1
        elif two == "/*":
            comment_depth = 1
            out.append("  ")
            i += 2
        elif text[i] in '#"':
            match = re.compile(r'(#*)("""|")').match(text, i)
            if not match:
                out.append(text[i])
                i += 1
                continue
            hashes, quote = match.group(1), match.group(2)
            end = quote + hashes
            escape = "\\" + hashes
            i = match.end()
            out.append(" " * (match.end() - match.start()))
            while i < n and not text.startswith(end, i):
                if text.startswith(escape, i) and i + len(escape) < n:
                    out.append(" " * (len(escape) + 1))
                    i += len(escape) + 1
                    continue
                if quote == '"' and text[i] == "\n":
                    break
                out.append("\n" if text[i] == "\n" else " ")
                i += 1
            if text.startswith(end, i):
                out.append(" " * len(end))
                i += len(end)
        else:
            out.append(text[i])
            i += 1
    return "".join(out)


def imports_in(text: str) -> set[str]:
    """Return the modules the Swift source `text` imports."""
    modules: set[str] = set()
    for line in blank_non_code(text).splitlines():
        match = IMPORT_RE.match(line)
        if match:
            modules.add(match.group(1))
    return modules


def imported_modules(package_path: Path, target: Mapping[str, Any]) -> set[str]:
    """Return every module the target's Swift sources import."""
    modules: set[str] = set()
    base = package_path / target["path"]
    for source in target.get("sources", []):
        if source.endswith(".swift"):
            modules |= imports_in((base / source).read_text(errors="replace"))
    return modules


def check_package(
    package_path: Path,
    package: Mapping[str, Any],
    *,
    root_products: frozenset[str] = frozenset(),
) -> list[str]:
    """Return one `target: imports X, not declared` line per gap in the package.

    For `Examples`, `root_products` are the root package's products, which count as modules.
    """
    modules = {target["name"] for target in package["targets"]} | root_products
    gaps: list[str] = []
    for target in package["targets"]:
        if target["type"] == "binary":
            continue
        name = target["name"]
        declared = set(target.get("target_dependencies", [])) | set(
            target.get("product_dependencies", [])
        )
        for module in sorted(imported_modules(package_path, target)):
            if module == name or module in declared:
                continue
            if module in modules:
                gaps.append(f"{name}: imports {module}, not declared")
    return gaps


def check_examples(
    examples_path: Path, examples: Mapping[str, Any], root: Mapping[str, Any]
) -> list[str]:
    """Check the Examples package against the products of the root package."""
    root_products = frozenset(product["name"] for product in root["products"])
    root_modules = frozenset(target["name"] for target in root["targets"])
    facade = next(
        (t for t in root["targets"] if t["name"] == FACADE_PRODUCT), {"target_dependencies": []}
    )
    facade_modules = frozenset(facade["target_dependencies"])
    gaps = check_package(examples_path, examples, root_products=root_products)
    # A root module that is no product and no facade dependency cannot be declared.
    for target in examples["targets"]:
        if target["type"] == "binary":
            continue
        name = target["name"]
        for module in sorted(imported_modules(examples_path, target)):
            if (
                module in root_modules
                and module not in root_products
                and module not in facade_modules
                and (name, module) not in UNDECLARABLE_EXAMPLE_IMPORTS
            ):
                gaps.append(f"{name}: imports {module}, not declared")
    return gaps


def check_hidden_kinds(root: Path) -> list[str]:
    """Return one `path:line` for each file that names `@_spi(Kinds)`."""
    gaps = []
    for tree in HIDDEN_ROOTS:
        for source in sorted((root / tree).rglob("*")):
            relative = source.relative_to(root)
            if source.suffix not in (".md", ".swift") or ".build" in relative.parts:
                continue
            text = source.read_text(encoding="utf-8", errors="replace")
            if match := HIDDEN_RE.search(text):
                line = text.count("\n", 0, match.start()) + 1
                gaps.append(
                    f"{relative.as_posix()}:{line}: names `@_spi(Kinds)`; "
                    "write `package` and a plain import"
                )
    return gaps


def describe(package_path: Path) -> Mapping[str, Any]:
    """Return `swift package describe --type json` for the package at `package_path`."""
    result = subprocess.run(
        [
            "swift",
            "package",
            "--only-use-versions-from-resolved-file",
            "describe",
            "--type",
            "json",
        ],
        cwd=package_path,
        capture_output=True,
        text=True,
        check=False,
    )
    if result.returncode != 0:
        raise ValueError(f"swift package describe failed in {package_path}:\n{result.stderr}")
    return json.loads(result.stdout)


def main(arguments: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.parse_args(arguments)
    try:
        root = describe(ROOT)
        examples_path = ROOT / "Examples"
        examples = describe(examples_path)
    except (ValueError, OSError) as error:
        print(error, file=sys.stderr)
        return 2
    gaps = check_package(ROOT, root) + check_examples(examples_path, examples, root)
    gaps += check_hidden_kinds(ROOT)
    if not gaps:
        return 0
    print("\n".join(gaps), file=sys.stderr)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
