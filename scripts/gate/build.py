"""Build a package and its tests, from nothing that the package no longer makes.

    python3 scripts/gate/build.py tests|examples

SwiftPM leaves the products of a removed or renamed target in the build folder, and a program or
an `import` that still names one finds it there. A clean build has none, so when a build leaves
such products, this deletes the build folder and builds again.
"""

from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gate  # noqa: E402

SCRATCH = {"examples": gate.ROOT / "Examples/.build", "tests": gate.ROOT / ".build"}


def bin_path(package: str) -> Path:
    """Where SwiftPM puts what it builds: each build system has a layout of its own."""
    command = gate.swift(package, "build", "--show-bin-path")
    shown = subprocess.run(command, check=True, capture_output=True, text=True)
    return Path(shown.stdout.strip()).resolve()


def modules_folder(folder: Path) -> Path:
    """The folder of a bin path's modules: SwiftPM's native build system keeps them apart."""
    apart = folder / "Modules"
    return apart if apart.is_dir() else folder


def swift_build(scratch: Path, folder: Path) -> bool:
    """Whether Swift Build made `folder`; the native build system made it otherwise."""
    return folder.is_relative_to((scratch / "out").resolve())


def stale(scratch: Path, folder: Path) -> list[str]:
    """The modules and programs in a bin path that the last build's plan does not list."""
    found = modules_folder(folder).glob("*.swiftmodule")
    modules = {str(path.relative_to(folder)): path.stem for path in found}
    programs = [
        p.name for p in folder.iterdir() if p.is_file() and os.access(p, os.X_OK)
    ]
    if swift_build(scratch, folder):
        plan = (scratch / "manifest.pif").read_text(encoding="utf-8")
        named, made = planned(plan)
        old = [path for path, name in modules.items() if name not in named]
        return sorted(old + [name for name in programs if name not in made])
    plan = (scratch / "debug.yaml").read_text(encoding="utf-8")
    return sorted(p for p in (*modules, *programs) if f'/debug/{p}"' not in plan)


def planned(pif: str) -> tuple[set[str], set[str]]:
    """The names that Swift Build's plan gives its modules, and those of its programs."""
    targets = [e["contents"] for e in json.loads(pif) if e["type"] == "target"]
    names = [target["name"].removesuffix("-product") for target in targets]
    programs = {
        target["name"].removesuffix("-product")
        for target in targets
        # A library keeps its name when it was a program before.
        if target.get("productTypeIdentifier") == "com.apple.product-type.tool"
        and target["name"].endswith("-product")
    }
    # A module's name has `_` where its target's has `-`.
    return {*names, *(name.replace("-", "_") for name in names)}, programs


def discard(scratch: Path, folder: Path) -> None:
    # Swift Build also records what it made beside its products, all under `out`.
    shutil.rmtree(scratch / "out" if swift_build(scratch, folder) else folder)


def main(package: str) -> int:
    scratch = SCRATCH[package]
    command = gate.swift(package, "build", "--build-tests")
    status = subprocess.run(command, check=False).returncode
    if status == 0:
        folder = bin_path(package)
        if old := stale(scratch, folder):
            print(f"no longer made: {', '.join(old)}: building anew", flush=True)
            discard(scratch, folder)
            status = subprocess.run(command, check=False).returncode
    return status


if __name__ == "__main__":
    sys.exit(main(sys.argv[1]))
