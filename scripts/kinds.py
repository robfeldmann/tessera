#!/usr/bin/env python3
"""Render docs/design/kinds.md from the frontmatter of the kind pages.

Each page in docs/design/kinds/ is one view kind. Its frontmatter is the record: `wire` (the
kind's name in the TSP reference, which is also the file name), `swift` (the Swift type),
`page` (the reference page), `group`, `milestone`, `cells` (fallback, stand-in, or drawn),
`described`, and the catalog's `status`. The page lists every kind in reference-page order and
counts them by milestone and by `cells`, so "which kinds are still boxes" has one answer.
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
PAGES = ("Layout", "Text", "Data", "Lists", "Motion", "Input", "Chrome", "Work", "El")
CELLS = ("fallback", "stand-in", "drawn")
STATUSES = ("sketch", "wireframed", "specified", "ready", "implemented")
MILESTONES = (1, 2, 3, 4, 5)
FRONTMATTER_RE = re.compile(r"\A---\n(.*?)\n---\n", re.DOTALL)
TITLE_RE = re.compile(r"^# (.+?)\s*$", re.MULTILINE)
WIRE_RE = re.compile(r"[a-z]+")
SWIFT_RE = re.compile(r"[A-Z][A-Za-z]*")
GROUP_RE = re.compile(r"[a-z]+(-[a-z]+)*")

HEADER = """---
kind: reference
---

# Kinds

Every view kind of the reference has one page in `design/kinds/`, whose frontmatter is the record this page is rendered from by `scripts/kinds.py`: change a page's `status`, `milestone`, `cells`, or `described` and re-run it (`mise run quality:lint` fails while this page is stale). `cells` is `fallback` while the kind has no drawing of its own, `stand-in` while its drawing is a recorded labelled box, and `drawn` once it draws for real; `described` says whether the kind gives a description to the emitter. Each `wire` name is the kind's name in the TSP reference, and each Swift name is the one swift-tern-sdk gives its builder. The `milestone` is the rung of [the kind layer plan](../plans/kind-layer.md) that builds the kind; `status` is the [status ladder](../design.md#status-ladder), and a kind page reaches `ready` on the owner's approval of its wireframes.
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


def parse_frontmatter(text: str) -> dict[str, str]:
    match = FRONTMATTER_RE.match(text)
    if not match:
        return {}
    fields: dict[str, str] = {}
    for line in match.group(1).splitlines():
        key, separator, value = line.partition(":")
        if separator and not line.startswith((" ", "\t")):
            fields[key.strip()] = value.strip().strip("'\"")
    return fields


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
        wire = fields.get("wire", "")
        if not WIRE_RE.fullmatch(wire) or wire != path.stem:
            problems.append(f"wire must be the file name `{path.stem}`")
        swift = fields.get("swift", "")
        if not SWIFT_RE.fullmatch(swift):
            problems.append("swift must be a capitalised Swift type name")
        page = fields.get("page", "")
        if page not in PAGES:
            problems.append(f"page must be one of {', '.join(PAGES)}")
        group = fields.get("group", "")
        if not GROUP_RE.fullmatch(group):
            problems.append("group must be lowercase words joined by hyphens")
        milestone = fields.get("milestone", "")
        if not milestone.isdigit() or int(milestone) not in MILESTONES:
            problems.append(f"milestone must be one of {', '.join(map(str, MILESTONES))}")
        cells = fields.get("cells", "")
        if cells not in CELLS:
            problems.append(f"cells must be one of {', '.join(CELLS)}")
        described = fields.get("described", "")
        if described not in ("true", "false"):
            problems.append("described must be true or false")
        status = fields.get("status", "")
        if status not in STATUSES:
            problems.append(f"status must be one of {', '.join(STATUSES)}")
        if problems:
            errors.extend(f"{name}: {problem}" for problem in problems)
            continue
        kinds.append(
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
        )
    seen: dict[str, Kind] = {}
    for kind in kinds:
        if kind.swift in seen:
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


def normalized(rendered: str) -> str:
    """The page as `iwe normalize -k design/kinds` leaves it, the form the workspace keeps.

    The normalizing runs in a scratch copy of `docs/` so that rendering, and `--check`
    above all, never touches the real workspace.
    """
    with tempfile.TemporaryDirectory(prefix="kinds-") as scratch:
        docs = Path(scratch) / DOCS.name
        shutil.copytree(DOCS, docs)
        (docs / HUB.relative_to(DOCS)).write_text(rendered, encoding="utf-8")
        try:
            result = subprocess.run(
                [*iwe_command(), "normalize", "-k", HUB_KEY],
                cwd=docs,
                capture_output=True,
                text=True,
            )
        except OSError as error:
            raise SystemExit(f"kinds: cannot run iwe to normalize the page: {error}") from error
        if result.returncode != 0:
            raise SystemExit(f"kinds: `iwe normalize -k {HUB_KEY}` failed:\n{result.stderr}")
        return (docs / HUB.relative_to(DOCS)).read_text(encoding="utf-8")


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
