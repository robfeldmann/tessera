"""Build a package and its tests, from nothing that the package no longer makes.

    python3 scripts/gate/build.py tests|examples

SwiftPM leaves the products of a removed or renamed target in the build folder, and a program or
an `import` that still names one finds it there. A clean build has none, so when a build leaves
such products, this deletes the build folder and builds again.
"""

from __future__ import annotations

import os
import shutil
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gate  # noqa: E402

SCRATCH = {"examples": gate.ROOT / "Examples/.build", "tests": gate.ROOT / ".build"}


def stale(scratch: Path) -> list[str]:
    """The modules and programs in a build folder that its last build does not list."""
    plan = (scratch / "debug.yaml").read_text(encoding="utf-8")
    folder = (scratch / "debug").resolve()
    programs = [p for p in folder.iterdir() if p.is_file() and os.access(p, os.X_OK)]
    products = [*(folder / "Modules").glob("*.swiftmodule"), *programs]
    kept = (str(product.relative_to(folder)) for product in products)
    return sorted(product for product in kept if f'/debug/{product}"' not in plan)


def made_elsewhere(scratch: Path) -> bool:
    """Whether the checkout was moved or copied since: a module cache only loads where it was made."""
    plan = scratch / "debug.yaml"
    return plan.exists() and f'"{scratch}/' not in plan.read_text(encoding="utf-8")


def discard(scratch: Path) -> None:
    folder = (scratch / "debug").resolve()
    if folder.exists():
        shutil.rmtree(folder)


def main(package: str) -> int:
    scratch = SCRATCH[package]
    command = gate.swift(package, "build", "--build-tests")
    if made_elsewhere(scratch):
        print("the build folder was made at another path: building anew", flush=True)
        discard(scratch)
    status = subprocess.run(command, check=False).returncode
    if status == 0 and (old := stale(scratch)):
        print(f"no longer made: {', '.join(old)}: building anew", flush=True)
        discard(scratch)
        status = subprocess.run(command, check=False).returncode
    return status


if __name__ == "__main__":
    sys.exit(main(sys.argv[1]))
