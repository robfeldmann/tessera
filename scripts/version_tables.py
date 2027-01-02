#!/usr/bin/env python3
"""Render the tables of supported versions from scripts/config/supported-versions.json.

Each page in PAGES has one heading whose section holds one table, and the script owns that
table: everything around it is written by hand. The heading is how the table is found, so a
page carries no marker (`iwe normalize` deletes HTML comments from docs/). `--check`
compares cells, not spacing, which the Markdown formatters are free to change.

A check is named `<set> / test (<system>)`; an entry with `"tested": false` has none.

Usage: version_tables.py            rewrite every table that is out of date
       version_tables.py --check    exit 1 and name each page whose table is out of date
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from dataclasses import dataclass
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import supported_versions  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
VERSIONS = "scripts/config/supported-versions.json"

SETS = ("newest", "older")
# Each row of a table: its key in the version file and its name.
ROWS = (
    ("swift", "Swift"),
    ("xcode", "Xcode"),
    ("macos", "macOS"),
    ("ubuntu", "Ubuntu"),
    ("windowsServer", "Windows Server"),
    ("windows11", "Windows 11"),
)
CONTRIBUTING = "CONTRIBUTING.md"
REQUIRED = "these required checks:"
UNTESTED = "not tested automatically"
HEADING = re.compile(r"(#+) ")


@dataclass(frozen=True)
class Page:
    path: str
    heading: str
    # Whether the table also names the check that covers each cell.
    checks: bool


PAGES = (
    Page("README.md", "## Requirements and supported platforms", checks=False),
    Page("Sources/TesseraDocs/TesseraDocs.docc/TesseraDocs.md", "### Supported versions", checks=False),
    Page("CONTRIBUTING.md", "## Toolchains", checks=True),
    Page("docs/project-status.md", "## Supported Today", checks=True),
)


def job_names(entries: dict, kind: str) -> list[str]:
    """The names of a set's `test` or `consumer` jobs, as CI makes them."""
    matrix = json.loads(supported_versions.matrix(entries)[kind])
    return [job["name"] for job in matrix["include"]]


def covered_by(data: dict, set_name: str, key: str) -> str:
    """The checks that test one cell of the table."""
    entries = data[set_name]
    # Xcode is tested where macOS is.
    system = "macos" if key == "xcode" else key
    if not (entries[key].get("tested", True) and entries[system].get("tested", True)):
        return UNTESTED
    if key == "swift":
        return f"every `{set_name} / …` check"
    name = dict(ROWS)[system]
    jobs = [
        job
        for job in job_names(data[set_name], "test")
        if job == name or job.startswith(f"{name}, ")
    ]
    return ", ".join(f"`{set_name} / test ({job})`" for job in jobs)


def shown(entry: dict, key: str) -> str:
    """The version of one cell as the table names it."""
    # macOS is supported by yearly release, and GitHub's runner images are on other point
    # releases than the version file's, so no check can vouch for a point release.
    return entry["version"].split(".")[0] if key == "macos" else entry["version"]


def table(data: dict, checks: bool) -> list[list[str]]:
    """The table's rows of cells, the header first."""
    header = ["Supported"]
    for set_name in SETS:
        header.append(set_name.capitalize())
        if checks:
            header.append(f"{set_name.capitalize()} checked by")
    rows = [header]
    for key, name in ROWS:
        row = [name]
        for set_name in SETS:
            entry = data[set_name][key]
            version = shown(entry, key)
            if checks:
                row += [version, covered_by(data, set_name, key)]
            else:
                tested = entry.get("tested", True)
                row.append(version if tested else f"{version} ({UNTESTED})")
        rows.append(row)
    return rows


def markdown(rows: list[list[str]]) -> list[str]:
    """`rows` as table lines, padded the way `iwe normalize` leaves them."""
    widths = [max(map(len, column)) for column in zip(*rows)]
    separator = ["-" * width for width in widths]
    return [
        "| " + " | ".join(cell.ljust(width) for cell, width in zip(row, widths)) + " |"
        for row in (rows[0], separator, *rows[1:])
    ]


def cells(lines: list[str]) -> list[list[str]]:
    """The cells of the table `lines`, without the separator row."""
    return [
        [cell.strip() for cell in line.strip().strip("|").split("|")]
        for index, line in enumerate(lines)
        if index != 1
    ]


def find_table(lines: list[str], heading: str) -> slice | None:
    """Where the first table of the section under `heading` is."""
    if heading not in lines:
        return None
    level = len(heading) - len(heading.lstrip("#"))
    fenced = False
    for start in range(lines.index(heading) + 1, len(lines)):
        line = lines[start]
        if line.startswith("```"):
            fenced = not fenced
        if fenced:
            continue
        if (match := HEADING.match(line)) and len(match[1]) <= level:
            return None
        if line.startswith("|"):
            end = start
            while end < len(lines) and lines[end].startswith("|"):
                end += 1
            return slice(start, end)
    return None


def required_checks(lines: list[str]) -> set[str] | None:
    """The checks of a set, `<set> / <job>`, that the list after REQUIRED names."""
    start = next(
        (index for index, line in enumerate(lines) if line.endswith(REQUIRED)), None
    )
    if start is None:
        return None
    names: set[str] = set()
    for line in lines[start + 1 :]:
        if line and not line.startswith("- "):
            break
        names.update(name for name in re.findall(r"`([^`]+)`", line) if " / " in name)
    return names


def wrong_required_checks(data: dict, lines: list[str]) -> list[str]:
    """How the required checks in CONTRIBUTING.md differ from the newest set's jobs."""
    listed = required_checks(lines)
    if listed is None:
        return [f"no list after `... {REQUIRED}`"]
    newest = data["newest"]
    jobs = [f"test ({job})" for job in job_names(newest, "test")]
    jobs += [f"version consumer ({job})" for job in job_names(newest, "consumer")]
    jobs.append("static Linux SDK")
    expected = {f"newest / {job}" for job in jobs}
    return [f"required checks lack `{name}`" for name in sorted(expected - listed)] + [
        f"required checks name `{name}`, which the newest set does not have"
        for name in sorted(listed - expected)
    ]


def main(argv: list[str] | None = None, root: Path = ROOT) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="fail when a table is stale")
    args = parser.parse_args(argv)

    data = json.loads((root / VERSIONS).read_text(encoding="utf-8"))
    failed = False
    # Written by hand, so a difference is reported and never rewritten.
    contributing = (root / CONTRIBUTING).read_text(encoding="utf-8").split("\n")
    for problem in wrong_required_checks(data, contributing):
        print(f"version-tables: {CONTRIBUTING}: {problem}", file=sys.stderr)
        failed = True
    for page in PAGES:
        file = root / page.path
        lines = file.read_text(encoding="utf-8").split("\n")
        found = find_table(lines, page.heading)
        if found is None:
            print(
                f"version-tables: {page.path}: no table under `{page.heading}`",
                file=sys.stderr,
            )
            failed = True
            continue
        rows = table(data, page.checks)
        if cells(lines[found]) == rows:
            continue
        if args.check:
            print(
                f"version-tables: {page.path} is stale; run `scripts/version_tables.py` "
                "to rewrite it",
                file=sys.stderr,
            )
            failed = True
            continue
        lines[found] = markdown(rows)
        file.write_text("\n".join(lines), encoding="utf-8")
        print(f"version-tables: rewrote {page.path}")
    if failed:
        return 1
    if args.check:
        print(f"version-tables: every table matches {VERSIONS}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
