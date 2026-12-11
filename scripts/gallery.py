#!/usr/bin/env python3
"""Write the kind gallery: each catalogue state of each kind, as a static page.

For every kind that has recorded drawings under Examples/KindGoldens/<kind>/<state>/<width>.txt
the page shows, side by side, the wireframe fence of docs/design/kinds/<kind>.md whose id is
`<state>-<width>`, the current drawing (the golden in the working tree), and the previous
drawing (the same golden at the merge base with the main branch). A fence is matched to its
drawing by id: the text after the last hyphen is the width, the text before it the state.

    python3 scripts/gallery.py [--out DIR] [--base REV] [KIND ...]

Without KIND the page covers every kind that has drawings. The page is written to
DIR/index.html, `.build/tessera/gallery` by default, and the command prints its path.
"""

from __future__ import annotations

import argparse
import html
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GOLDENS = Path("Examples/KindGoldens")
PAGES = Path("docs/design/kinds")
FENCE = re.compile(r"^(`{3,})wireframe\s+(\d+)x(\d+)(?:\s+id=(\S+))?")


def git(*args: str) -> str | None:
    result = subprocess.run(
        ["git", *args], cwd=ROOT, capture_output=True, text=True, check=False
    )
    return result.stdout if result.returncode == 0 else None


def merge_base(requested: str | None) -> str:
    if requested:
        return requested
    for branch in ("origin/main", "main"):
        base = git("merge-base", "HEAD", branch)
        if base:
            return base.strip()
    return "HEAD"


def fences(page: Path) -> dict[str, list[str]]:
    """The wireframe fences of a page, by id; fences without an id are skipped."""
    lines = page.read_text(encoding="utf-8").split("\n")
    found: dict[str, list[str]] = {}
    index = 0
    while index < len(lines):
        match = FENCE.match(lines[index])
        index += 1
        if not match:
            continue
        ticks, identifier = match.group(1), match.group(4)
        body: list[str] = []
        while index < len(lines) and not lines[index].startswith(ticks):
            body.append(lines[index].rstrip())
            index += 1
        if identifier:
            found[identifier] = body
    return found


def status(page: Path) -> str:
    for line in page.read_text(encoding="utf-8").split("\n")[:12]:
        if line.startswith("status:"):
            return line.split(":", 1)[1].split("#")[0].strip()
    return "no status"


def trimmed(text: str | None) -> list[str] | None:
    if text is None:
        return None
    lines = [line.rstrip() for line in text.split("\n")]
    while lines and not lines[-1]:
        lines.pop()
    return lines


def cell(title: str, lines: list[str] | None, note: str = "") -> str:
    if lines is None:
        body = '<p class="missing">not recorded</p>'
    else:
        body = "<pre>" + html.escape("\n".join(lines)) + "</pre>"
    return f'<div class="cell"><h4>{title}{note}</h4>{body}</div>'


def kind_section(kind: str, base: str) -> str:
    page = ROOT / PAGES / f"{kind}.md"
    if not page.exists():
        return f"<section><h2>{html.escape(kind)}</h2><p class=\"missing\">no page {PAGES}/{kind}.md</p></section>"
    by_id = fences(page)
    out = [f"<section><h2>{html.escape(kind)} <small>{html.escape(status(page))}</small></h2>"]
    drawings = sorted((ROOT / GOLDENS / kind).glob("*/*.txt"))
    drawings = [d for d in drawings if not d.name.endswith(".grid.txt")]
    drawings.sort(key=lambda d: (d.parent.name, int(d.stem)))
    for drawing in drawings:
        state, width = drawing.parent.name, drawing.stem
        identifier = f"{state}-{width}"
        relative = drawing.relative_to(ROOT).as_posix()
        current = trimmed(drawing.read_text(encoding="utf-8"))
        previous = trimmed(git("show", f"{base}:{relative}"))
        wireframe = by_id.get(identifier)
        wireframe = trimmed("\n".join(wireframe)) if wireframe is not None else None
        notes = []
        if wireframe is not None and current is not None:
            notes.append("matches the wireframe" if wireframe == current else "differs from the wireframe")
        if previous is not None and current is not None:
            notes.append("unchanged since the merge base" if previous == current else "changed since the merge base")
        note = f' <small class="note">{"; ".join(notes)}</small>' if notes else ""
        out.append(f'<div class="state"><h3 id="{kind}-{identifier}">{html.escape(identifier)}{note}</h3><div class="row">')
        out.append(cell("wireframe", wireframe))
        out.append(cell("current", current))
        out.append(cell("previous", previous))
        out.append("</div></div>")
    out.append("</section>")
    return "\n".join(out)


STYLE = """
body { font: 14px system-ui, sans-serif; margin: 2rem; background: #fafafa; color: #222; }
h2 small, h3 small { font-weight: normal; color: #666; }
.row { display: flex; gap: 1rem; align-items: flex-start; overflow-x: auto; }
.cell { flex: 0 0 auto; }
.cell h4 { margin: 0 0 .25rem; }
pre { margin: 0; padding: .5rem; background: #1e1e1e; color: #d4d4d4; font: 12px/1.2 monospace; }
.missing { color: #999; font-style: italic; }
"""


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("kinds", nargs="*", help="kind slugs, such as row")
    parser.add_argument("--out", default=".build/tessera/gallery", help="output directory")
    parser.add_argument("--base", help="revision of the previous drawings; the merge base with main when omitted")
    args = parser.parse_args()
    kinds = args.kinds or sorted(p.name for p in (ROOT / GOLDENS).iterdir() if p.is_dir())
    base = merge_base(args.base)
    body = "\n".join(kind_section(kind, base) for kind in kinds)
    out = ROOT / args.out
    out.mkdir(parents=True, exist_ok=True)
    page = (
        "<!doctype html>\n<meta charset=\"utf-8\"><title>Tessera kind gallery</title>\n"
        f"<style>{STYLE}</style>\n<h1>Kind gallery</h1>\n"
        f"<p>Previous drawings are the goldens at <code>{html.escape(base[:12])}</code>.</p>\n{body}\n"
    )
    (out / "index.html").write_text(page, encoding="utf-8")
    print(out / "index.html")
    return 0


if __name__ == "__main__":
    sys.exit(main())
