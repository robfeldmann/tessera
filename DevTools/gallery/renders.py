"""Writes the gallery's Current and Previous renders from the recorded kind drawings.

A kind's drawings are the goldens under `Examples/KindGoldens/<kind>/<state>/<width>.txt`,
with `<width>.grid.txt` beside them when the drawing has styles. A catalog wireframe whose
`id` is `<state>-<width>` shows the drawing of that state: Current from the working tree,
Previous from the merge base with the main branch, read with `git show` so neither the tree
nor the index is touched. The styled `.grid.txt` is drawn when there is one, so a change of
colour or attribute alone shows; `.txt` is the fallback. Each render is written to
`.build/tessera/<slug>/<key>-{current,previous}.svg`, where `pages.slot_html` looks.

A wireframe with no drawing keeps its empty slots, and a drawing with no wireframe is listed
in the build's report: the gallery never drops either silently.

    PYTHONPATH=DevTools python3 -m gallery.renders [--base REV] [--theme ID] [KIND ...]
"""

from __future__ import annotations

import argparse
import re
import subprocess
import sys
from dataclasses import dataclass, field
from pathlib import Path

from . import catalog, colors, wireframe

GOLDENS = Path("Examples/KindGoldens")
BUILD = catalog.REPO / ".build" / "tessera"
SVG = re.compile(r"<svg\b.*</svg>", re.DOTALL)
IMPLEMENTED_FOLDER = "kinds"


@dataclass
class Report:
    """What a build wrote, and what it could not pair."""

    base: str
    states: int = 0  # wireframes shown with at least one drawing
    written: int = 0  # render files
    changed: list[str] = field(default_factory=list)  # `kind/key` whose drawing differs
    unmatched_fences: list[str] = field(default_factory=list)  # `kind/key`
    unmatched_drawings: list[str] = field(default_factory=list)  # `kind/state/width`
    fences: int = 0


def git(*args: str) -> str | None:
    result = subprocess.run(
        ["git", *args], cwd=catalog.REPO, capture_output=True, text=True, check=False
    )
    return result.stdout if result.returncode == 0 else None


def merge_base(requested: str | None) -> str:
    """`requested`, else the merge base with `origin/main`, else with `main`; a checkout
    with neither compares with `HEAD` and the report says so."""
    if requested:
        return requested
    for branch in ("origin/main", "main"):
        base = git("merge-base", "HEAD", branch)
        if base:
            return base.strip()
    return "HEAD"


def drawing(path: str, base: str | None) -> list[str] | None:
    """The text of `path` in the working tree (`base` is `None`) or at `base`, as lines
    without the final newline; `None` when the file is not there."""
    if base is None:
        file = catalog.REPO / path
        text = file.read_text(encoding="utf-8") if file.is_file() else None
    else:
        text = git("show", f"{base}:{path}")
    return None if text is None else text.removesuffix("\n").split("\n")


def recorded(kind: str, state: str, width: str, base: str | None) -> tuple[list[str], list[str] | None] | None:
    """The character rows and the styled grid body of a drawing, preferring the grid."""
    stem = f"{GOLDENS}/{kind}/{state}/{width}"
    styled = drawing(f"{stem}.grid.txt", base)
    if styled is not None:
        return [], styled
    plain = drawing(f"{stem}.txt", base)
    return (plain, None) if plain is not None else None


def picture(content: tuple[list[str], list[str] | None], theme: colors.Theme, label: str) -> str:
    rows, body = content
    grid = catalog.parse_styled_grid(body) if body is not None else None
    if grid is not None:
        rows = grid.chars
    html = wireframe.render(rows, theme, grid=grid, label=label)
    found = SVG.search(html)
    assert found is not None
    return found.group(0) + "\n"


def drawn_states(kind: str) -> set[tuple[str, str]]:
    """The `(state, width)` pairs recorded for `kind` in the working tree."""
    root = catalog.REPO / GOLDENS / kind
    pairs: set[tuple[str, str]] = set()
    for file in root.glob("*/*.txt"):
        pairs.add((file.parent.name, file.name.removesuffix(".grid.txt").removesuffix(".txt")))
    return pairs


def build(kinds: list[str] | None, base: str | None, theme: colors.Theme) -> Report:
    report = Report(base=merge_base(base))
    for doc in catalog.load():
        if doc.group != IMPLEMENTED_FOLDER:
            continue
        name = doc.path.rsplit("/", 1)[-1].removesuffix(".md")
        if kinds is not None and name not in kinds:
            continue
        if kinds is None and not (catalog.REPO / GOLDENS / name).is_dir():
            continue
        out = BUILD / doc.slug
        for stale in out.glob("*-current.svg"):
            stale.unlink()
        for stale in out.glob("*-previous.svg"):
            stale.unlink()
        used: set[tuple[str, str]] = set()
        for wire in doc.wireframes:
            report.fences += 1
            state, _, width = (wire.id or "").rpartition("-")
            pair = (state, width)
            shown = False
            for which, rev in (("current", None), ("previous", report.base)):
                content = recorded(name, state, width, rev) if wire.id and state else None
                if content is None:
                    continue
                out.mkdir(parents=True, exist_ok=True)
                label = f"{name} {wire.key} ({which})"
                (out / f"{wire.key}-{which}.svg").write_text(
                    picture(content, theme, label), encoding="utf-8"
                )
                report.written += 1
                shown = True
            if shown:
                used.add(pair)
                report.states += 1
                if recorded(name, state, width, None) != recorded(name, state, width, report.base):
                    report.changed.append(f"{name}/{wire.key}")
            else:
                report.unmatched_fences.append(f"{name}/{wire.key}")
        for state, width in sorted(drawn_states(name) - used):
            report.unmatched_drawings.append(f"{name}/{state}/{width}")
    return report


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(
        description="Write the gallery's Current and Previous renders under .build/tessera/."
    )
    parser.add_argument("kinds", nargs="*", help="kind names, such as row; every kind with drawings when omitted")
    parser.add_argument("--base", help="the revision of the previous drawings; the merge base with main when omitted")
    parser.add_argument("--theme", help="the review theme id or name; the first one when omitted")
    args = parser.parse_args(argv)
    themes = colors.load_themes()
    theme = next((t for t in themes if args.theme in (t.id, t.name)), themes[0])
    report = build(args.kinds or None, args.base, theme)
    print(f"previous drawings from {report.base}; theme {theme.id}")
    print(
        f"{report.fences} wireframes of kinds, {report.states} with a drawing "
        f"({report.written} renders), {len(report.changed)} differing from the base"
    )
    for item in report.changed:
        print(f"  changed since the base: {item}")
    print(f"{len(report.unmatched_fences)} wireframes without a drawing")
    for item in report.unmatched_fences:
        print(f"  no drawing: {item}")
    print(f"{len(report.unmatched_drawings)} drawings without a wireframe")
    for item in report.unmatched_drawings:
        print(f"  no wireframe: {item}")
    print("view with: python3 scripts/gallery-serve.py")
    return 0


if __name__ == "__main__":
    sys.dont_write_bytecode = True
    raise SystemExit(main(sys.argv[1:]))
