#!/usr/bin/env python3
"""Render docs/design/kinds.md from the frontmatter of the kind pages.

Each page in docs/design/kinds/ is one view. Its frontmatter is the record: `wire` (the
kind's name in the TSP reference, which is also the file name; a view sent as one of several
kinds lists them, sorted, and its file is named after its Swift type), `swift` (the Swift type),
`page` (the reference page, or for `doc` the page of its siblings), `group`,
`milestone`, `cells` (fallback, stand-in, or drawn), `described`, and the catalog's `status`.
The page lists every kind in reference-page order and counts them by milestone and by `cells`,
so "which kinds are still boxes" has one answer.
Editing the page by hand is pointless because the quality gate compares it with this
rendering. The rendering is run through `iwe normalize -k design/kinds` (in a scratch copy of
`docs/`) so the page is already in the form the docs workspace keeps; `iwe` comes from PATH,
or through `mise exec` when it is not there.

Usage: kinds.py            rewrite docs/design/kinds.md, normalized the way `iwe normalize` does
       kinds.py --check    exit 1 when docs/design/kinds.md is stale or a page's frontmatter is invalid
"""

from __future__ import annotations

import argparse
import re
import shutil
import subprocess
import sys
import tempfile
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DOCS = ROOT / "docs"
KINDS = DOCS / "design" / "kinds"
HUB = DOCS / "design" / "kinds.md"
HUB_KEY = "design/kinds"
PAGES = ("Layout", "Text", "Data", "Lists", "Motion", "Input", "Chrome", "Work")
CELLS = ("fallback", "stand-in", "drawn")
STATUSES = ("sketch", "wireframed", "specified", "ready", "implemented")
# A page whose `cells` is `drawn` has status `implemented`.
MILESTONES = (1, 2, 3, 4, 5)
FRONTMATTER_RE = re.compile(r"\A---\n(.*?)\n---\n", re.DOTALL)
TITLE_RE = re.compile(r"^# (.+?)\s*$", re.MULTILINE)
WIRE_RE = re.compile(r"[a-z]+")
SWIFT_RE = re.compile(r"[A-Z][A-Za-z]*")
GROUP_RE = re.compile(r"[a-z]+(-[a-z]+)*")
PROP_RE = re.compile(r"[A-Za-z]+")

HEADER = """---
kind: reference
---

# Kinds

Each of Tessera's view kinds has a page in `design/kinds/`, and a view sent as one of several kinds has one page for them all. The page's frontmatter is the record this page is rendered from by `scripts/kinds.py`: change a page's `status`, `milestone`, `cells`, or `described` and re-run it (`mise run quality:lint` fails while this page is stale). The kinds the swift-tern-sdk builds that Tessera leaves out are listed in `scripts/omitted-kinds.txt`. `cells` is `fallback` while the kind has no drawing of its own, `stand-in` while its drawing is a recorded labelled box, and `drawn` once it draws for real; `described` says whether the kind gives a description to the emitter. `props` lists the reference's props for the kind, sorted: each prop the swift-tern-sdk's builders write for it and each the reference's sample data sets that the SDK has no builder for. The SDK's half was taken at commit `3c9a712`, and `scripts/kind_props.py` compares it with the SDK at its pin, as `mise run quality:kinds` runs it. A common prop's name is listed when the kind's builder writes it as a prop of its own (a breadcrumb's `max`), or when the samples set `actions`, `hidden` or `hovercard` on the kind. A test fails when a listed prop has no row in the kind's table and is not named there as left out. Each `wire` name is the kind's name in the TSP reference (for `doc`, its name in the SDK), and each Swift name is the one swift-tern-sdk gives its builder. The `milestone` is the rung of [the kind layer plan](../plans/kind-layer.md) that builds the kind; `status` is the [status ladder](../design.md#status-ladder), and a kind page reaches `ready` on the owner's approval of its wireframes.
"""


@dataclass(frozen=True)
class Kind:
    path: Path
    wire: str
    swift: str
    page: str
    group: str
    milestone: int
    cells: str
    described: bool
    status: str

    @property
    def link(self) -> str:
        return f"[`{self.wire}`](kinds/{self.path.name})"


def parse_frontmatter(text: str) -> dict[str, str | list[str]]:
    """The frontmatter's top-level fields: a scalar is its text, a list its items.

    A list is a block of `- item` lines at the margin, which is the form `iwe normalize`
    writes, or an empty flow list `[]`; a key with neither is an empty scalar.
    """
    match = FRONTMATTER_RE.match(text)
    if not match:
        return {}
    fields: dict[str, str | list[str]] = {}
    block: str | None = None
    for line in match.group(1).splitlines():
        if block is not None and line.startswith("- "):
            items = fields[block]
            if not isinstance(items, list):
                items = fields[block] = []
            items.append(line[2:].strip().strip("'\""))
            continue
        block = None
        key, separator, value = line.partition(":")
        if separator and not line.startswith((" ", "\t")):
            key, value = key.strip(), value.strip()
            fields[key] = [] if value == "[]" else value.strip("'\"")
            if not value:
                block = key
    return fields


def scalar(fields: dict[str, str | list[str]], key: str) -> str:
    value = fields.get(key, "")
    return value if isinstance(value, str) else ""


def wires(fields: dict[str, str | list[str]]) -> list[str]:
    """The kinds a page records: its `wire`, one name or a list of them."""
    value = fields.get("wire", "")
    return value if isinstance(value, list) else [value]


def file_name(swift: str) -> str:
    """The file name of a page named after its Swift type: `tab-bar` for `TabBar`."""
    return re.sub(r"(?<=[a-z])(?=[A-Z])", "-", swift).lower()


def load_kinds() -> tuple[list[Kind], list[str]]:
    kinds: list[Kind] = []
    errors: list[str] = []
    for path in sorted((DOCS / "design").rglob("*.md")):
        if path.parent != KINDS:
            if parse_frontmatter(path.read_text(encoding="utf-8")).get("kind") == "view":
                errors.append(f"{path.relative_to(ROOT)}: `kind: view` pages belong in design/kinds/")
            continue
        text = path.read_text(encoding="utf-8")
        fields = parse_frontmatter(text)
        name = path.relative_to(ROOT)
        problems: list[str] = []
        if fields.get("kind") != "view" or not TITLE_RE.search(text):
            errors.append(f"{name}: needs `kind: view` frontmatter and a level-one title")
            continue
        names = wires(fields)
        swift = scalar(fields, "swift")
        if isinstance(fields.get("wire"), list):
            if len(names) < 2 or names != sorted(set(names)):
                problems.append("a list in wire must hold two names or more, sorted")
            if file_name(swift) != path.stem:
                problems.append(f"a page with several wires must be named `{file_name(swift)}.md`")
        elif names != [path.stem]:
            problems.append(f"wire must be the file name `{path.stem}`")
        if not all(WIRE_RE.fullmatch(wire) for wire in names):
            problems.append("wire must be lowercase letters only")
        if not SWIFT_RE.fullmatch(swift):
            problems.append("swift must be a capitalised Swift type name")
        page = scalar(fields, "page")
        if page not in PAGES:
            problems.append(f"page must be one of {', '.join(PAGES)}")
        group = scalar(fields, "group")
        if not GROUP_RE.fullmatch(group):
            problems.append("group must be lowercase words joined by hyphens")
        milestone = scalar(fields, "milestone")
        if not milestone.isdigit() or int(milestone) not in MILESTONES:
            problems.append(f"milestone must be one of {', '.join(map(str, MILESTONES))}")
        cells = scalar(fields, "cells")
        if cells not in CELLS:
            problems.append(f"cells must be one of {', '.join(CELLS)}")
        described = scalar(fields, "described")
        if described not in ("true", "false"):
            problems.append("described must be true or false")
        props = fields.get("props")
        if not isinstance(props, list):
            problems.append(
                "props must be a list of prop names, an empty one written as `props: []`"
            )
        elif not all(PROP_RE.fullmatch(prop) for prop in props):
            problems.append("props must be names of letters only")
        elif props != sorted(set(props)):
            problems.append("props must be sorted and without repeats")
        status = scalar(fields, "status")
        if status not in STATUSES:
            problems.append(f"status must be one of {', '.join(STATUSES)}")
        elif cells == "drawn" and status != "implemented":
            problems.append("a kind whose cells are drawn must have status implemented")
        if problems:
            errors.extend(f"{name}: {problem}" for problem in problems)
            continue
        kinds.extend(
            Kind(
                path,
                wire,
                swift,
                page,
                group,
                int(milestone),
                cells,
                described == "true",
                status,
            )
            for wire in names
        )
    seen: dict[str, Kind] = {}
    for kind in kinds:
        if kind.swift in seen and seen[kind.swift].path != kind.path:
            errors.append(
                f"{kind.path.name} and {seen[kind.swift].path.name} share swift {kind.swift}"
            )
        seen[kind.swift] = kind
    return sorted(kinds, key=lambda kind: (PAGES.index(kind.page), kind.wire)), errors


def table(header: tuple[str, ...], rows: list[tuple[str, ...]]) -> str:
    lines = [
        "| " + " | ".join(header) + " |",
        "| " + " | ".join("---" for _ in header) + " |",
        *("| " + " | ".join(row) + " |" for row in rows),
    ]
    return "\n".join(lines) + "\n"


def render(kinds: list[Kind]) -> str:
    by_milestone = table(
        ("Milestone", "Kinds"),
        [
            (str(milestone), str(sum(kind.milestone == milestone for kind in kinds)))
            for milestone in MILESTONES
        ],
    )
    by_cells = table(
        ("Cells", "Kinds"),
        [(cells, str(sum(kind.cells == cells for kind in kinds))) for cells in CELLS],
    )
    listing = table(
        ("Kind", "Swift", "Page", "Group", "Milestone", "Cells", "Described", "Status"),
        [
            (
                kind.link,
                f"`{kind.swift}`",
                kind.page,
                kind.group,
                str(kind.milestone),
                kind.cells,
                "yes" if kind.described else "no",
                kind.status,
            )
            for kind in kinds
        ],
    )
    return "".join(
        (
            HEADER,
            f"\n## Counts\n\n{len(kinds)} kinds.\n\n",
            f"### By milestone\n\n{by_milestone}\n",
            f"### By cells\n\n{by_cells}\n",
            f"## Kinds\n\n{listing}",
        )
    )


def iwe_command() -> list[str]:
    """`iwe` when it is on PATH (inside `mise run` it is), else through `mise exec`."""
    return ["iwe"] if shutil.which("iwe") else ["mise", "exec", "--", "iwe"]


def normalized(rendered: str, page: Path | None = None, docs: Path | None = None) -> str:
    """The page as `iwe normalize -k <page>` leaves it, the form the workspace keeps.

    `page` is the kinds page unless it is given, in the workspace `docs`.

    The normalizing runs in a scratch copy of `docs/` so that rendering, and `--check`
    above all, never touches the real workspace.
    """
    source = docs or DOCS
    relative = (page or HUB).relative_to(source)
    key = relative.with_suffix("").as_posix()
    with tempfile.TemporaryDirectory(prefix="kinds-") as scratch:
        scratch_docs = Path(scratch) / source.name
        shutil.copytree(source, scratch_docs)
        (scratch_docs / relative).write_text(rendered, encoding="utf-8")
        try:
            result = subprocess.run(
                [*iwe_command(), "normalize", "-k", key],
                cwd=scratch_docs,
                capture_output=True,
                text=True,
            )
        except OSError as error:
            raise SystemExit(f"kinds: cannot run iwe to normalize the page: {error}") from error
        if result.returncode != 0:
            raise SystemExit(f"kinds: `iwe normalize -k {key}` failed:\n{result.stderr}")
        return (scratch_docs / relative).read_text(encoding="utf-8")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="fail when the page is stale")
    args = parser.parse_args(argv)

    kinds, errors = load_kinds()
    if errors:
        print("kinds: invalid frontmatter:", file=sys.stderr)
        for error in errors:
            print(f"  {error}", file=sys.stderr)
        return 1

    rendered = normalized(render(kinds))
    current = HUB.read_text(encoding="utf-8") if HUB.is_file() else ""
    name = HUB.relative_to(ROOT)
    if args.check:
        if current != rendered:
            print(f"kinds: {name} is stale; run `scripts/kinds.py` to rewrite it", file=sys.stderr)
            return 1
        print(f"kinds: {name} matches the kind pages")
        return 0
    if current != rendered:
        HUB.write_text(rendered, encoding="utf-8")
        print(f"kinds: rewrote {name}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
