#!/usr/bin/env python3
"""Check that every target declares the package modules its sources import.

SwiftPM lets a target import a module that only a declared dependency pulls in, so a
missing declaration compiles until the dependency's own graph changes. It also leaves the
target's objects out of the rebuild when the undeclared module changes, which makes
incremental test builds fail on stale layouts. This script reads each target's sources, as
`swift package describe --type json` reports them (the manifest's resolved `path`,
`sources`, and `exclude`, which `dump-package` does not carry), and prints
`target: imports X, not declared` for every imported module that is a module of the
package and not among the target's dependencies. It runs offline in about a second per
package.

Package modules are the targets of `Package.swift`; for `Examples/Package.swift`, its own
targets plus the products of the root package it depends on (an example can declare a
product, never a target of another package, so a root module that is no product is left to
the products that reach it).

Usage: check-target-imports.py   exit 1 when a target imports a module it does not declare
"""

from __future__ import annotations

import json
import re
import subprocess
import sys
from collections.abc import Mapping
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parent.parent
IMPORT_RE = re.compile(
    r"^\s*(?:@\w+(?:\([^)]*\))?\s+)*(?:(?:public|package|internal|fileprivate|private)\s+)?"
    r"import\s+(?:(?:struct|class|enum|protocol|func|var|let|typealias)\s+)?(\w+)"
)


def describe(package_path: Path) -> Mapping[str, Any]:
    """Return `swift package describe --type json` for the package at `package_path`."""
    result = subprocess.run(
        ["swift", "package", "--only-use-versions-from-resolved-file", "describe",
         "--type", "json"],
        cwd=package_path,
        capture_output=True,
        text=True,
        check=True,
    )
    return json.loads(result.stdout)


def imported_modules(package_path: Path, target: Mapping[str, Any]) -> set[str]:
    """Return every module the target's Swift sources import."""
    modules: set[str] = set()
    base = package_path / target["path"]
    for source in target.get("sources", []):
        if not source.endswith(".swift"):
            continue
        for line in (base / source).read_text(errors="replace").splitlines():
            match = IMPORT_RE.match(line)
            if match:
                modules.add(match.group(1))
    return modules


def check_package(
    package_path: Path, package: Mapping[str, Any], extra_modules: frozenset[str]
) -> list[str]:
    """Return one `target: imports X, not declared` line per gap in the package."""
    modules = {target["name"] for target in package["targets"]} | extra_modules
    gaps: list[str] = []
    for target in package["targets"]:
        if target["type"] == "binary":
            continue
        declared = set(target.get("target_dependencies", [])) | set(
            target.get("product_dependencies", [])
        )
        for module in sorted(imported_modules(package_path, target)):
            if module in modules and module != target["name"] and module not in declared:
                gaps.append(f"{target['name']}: imports {module}, not declared")
    return gaps


def main() -> int:
    root = describe(ROOT)
    gaps = check_package(ROOT, root, frozenset())
    examples_path = ROOT / "Examples"
    root_products = frozenset(product["name"] for product in root["products"])
    gaps += check_package(examples_path, describe(examples_path), root_products)
    if not gaps:
        return 0
    print("\n".join(gaps), file=sys.stderr)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
