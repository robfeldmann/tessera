#!/usr/bin/env python3
"""Render docs/design/coverage.md: what each view still lacks.

A row is a view. The public views are the structs that `api/<Module>.txt` lists as a `View`; a
type that a program never writes is named in `view-coverage-exceptions.txt`. A design page in
`docs/design/{kinds,widgets,primitives}/` adds the views its `swift` field names (or
`component`, the public type a program writes for that design), public or not.

- **Documentation page**: what `check-docs-coverage.py` asks of a view's DocC page, as far as
  the sources say: the page, its card, its place in the gallery, and no code typed into it.
- **Demos**: the demos that `Demos.swift` registers and that name the view in `views`.
- **Design kit**: the names in `docs/design/tessera-kit.txt`, one component set or plain
  component of the kit per line. Blank lines, lines starting with `#`, and helpers (names with
  a `/`) are skipped. While there is no such file the column shows `-`.

`no_demo` and `no_kit` in a design page's frontmatter say, with a reason, that a demo or the kit
does not apply; a view with no design page says it in the exceptions file. A missing page, demo,
or component is shown, not failed. A name in a demo or in the kit that is no view, and a
reason that is not needed, fail.

Usage:
  view_coverage.py            rewrite docs/design/coverage.md, normalized as `iwe` does
  view_coverage.py --check    exit 1 when docs/design/coverage.md is stale or a name is wrong
"""

from __future__ import annotations

import argparse
import importlib.util
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PAGE = "docs/design/coverage.md"
KIT = "docs/design/tessera-kit.txt"
EXCEPTIONS = "scripts/view-coverage-exceptions.txt"
DEMOS = "Examples/Sources/DemoSupport/Demos.swift"
DESIGN_FOLDERS = ("kinds", "widgets", "primitives")


def _sibling(name: str, file: str):
    spec = importlib.util.spec_from_file_location(
        name, Path(__file__).with_name(file)
    )
    assert spec and spec.loader
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


kinds = _sibling("kinds", "kinds.py")
docs_coverage = _sibling("check_docs_coverage", "check-docs-coverage.py")

TYPE_RE = re.compile(r"^(\w+)  (?:final )?(?:struct|class) \1\b", re.MULTILINE)
STRUCT_RE = re.compile(r"^(\w+)  struct \1\b", re.MULTILINE)
VIEW_RE = re.compile(r"^(\w+)  : (?:LeafView|View)(?: where .*)?$", re.MULTILINE)
REGISTERED_RE = re.compile(r"handMade[^=]*=\s*\[(.*?)\]", re.DOTALL)
REGISTER_ONE_RE = re.compile(r"\bregister\((\w+)\.self\b")
SHARED_PAGE_RE = re.compile(r"^(\w+)/(\w+) is on the (\w+) page$", re.MULTILINE)
DEMO_RE = re.compile(
    r"^(?:[@\w]+ )*(?:class|struct|enum|extension) (\w+)\s*:[^{\n]*\bDemo\b",
    re.MULTILINE,
)
DEMO_NAME_RE = re.compile(r'static let name\b[^=\n]*=\s*"([^"]+)"')
DEMO_VIEWS_RE = re.compile(r"static let views\b[^=\n]*=\s*\[(.*?)\]", re.DOTALL)


@dataclass
class Row:
    name: str
    module: str | None = None
    """The module that declares the type publicly, or `None` while it is not public."""
    design: str | None = None
    """The design page, from `docs/design/`."""
    documentation: list[str] = field(default_factory=list)
    """What the DocC page lacks, empty when it lacks nothing."""
    demos: list[str] = field(default_factory=list)
    kit: bool = False
    no_demo: str | None = None
    no_kit: str | None = None


def public_api(root: Path) -> tuple[dict[str, str], set[str]]:
    """The module of every public struct or class, and which of the structs are views."""
    modules: dict[str, str] = {}
    structs: set[str] = set()
    conforming: set[str] = set()
    for listing in sorted((root / "api").glob("*.txt")):
        text = listing.read_text(encoding="utf-8")
        modules.update(dict.fromkeys(TYPE_RE.findall(text), listing.stem))
        structs.update(STRUCT_RE.findall(text))
        conforming.update(VIEW_RE.findall(text))
    return modules, structs & conforming


def read_exceptions(
    root: Path,
) -> tuple[set[str], dict[str, str], dict[str, str], list[str]]:
    """The names that are no rows, the demo and the kit reasons, and what is wrong.

    A line is `Name reason`, `Name#demo reason`, or `Name#kit reason`.
    """
    skipped: set[str] = set()
    reasons: dict[str, dict[str, str]] = {"demo": {}, "kit": {}}
    errors: list[str] = []
    lines = (root / EXCEPTIONS).read_text(encoding="utf-8").splitlines()
    for number, line in enumerate(lines, 1):
        if not line.strip() or line.startswith("#"):
            continue
        entry, _, reason = line.partition(" ")
        name, mark, column = entry.partition("#")
        if not reason.strip():
            errors.append(f"{EXCEPTIONS}:{number}: {entry} needs a reason")
        elif not mark:
            skipped.add(name)
        elif column in reasons:
            reasons[column][name] = reason.strip()
        else:
            errors.append(f"{EXCEPTIONS}:{number}: {entry} must end in #demo or #kit")
    return skipped, reasons["demo"], reasons["kit"], errors


def design_pages(root: Path) -> tuple[dict[str, Row], list[str]]:
    """A row for every view that a design page designs, and what is wrong in the pages."""
    rows: dict[str, Row] = {}
    errors: list[str] = []
    design = root / "docs" / "design"
    for folder in DESIGN_FOLDERS:
        for path in sorted((design / folder).glob("*.md")):
            where = path.relative_to(root).as_posix()
            fields = kinds.parse_frontmatter(path.read_text(encoding="utf-8"))
            if "swift" not in fields:
                errors.append(
                    f"{where}: needs `swift`, the views it designs, or `swift: []`"
                )
                continue
            swift = fields.get("component") or fields["swift"]
            names = swift if isinstance(swift, list) else [swift]
            for key in ("no_demo", "no_kit"):
                if key in fields and not kinds.scalar(fields, key):
                    errors.append(f"{where}: `{key}` needs a reason")
            for name in names:
                row = rows.setdefault(
                    name, Row(name, design=path.relative_to(design).as_posix())
                )
                for key in ("no_demo", "no_kit"):
                    reason = kinds.scalar(fields, key)
                    if not reason:
                        continue
                    if getattr(row, key) not in (None, reason):
                        errors.append(f"{where}: {name} has two `{key}` reasons")
                    setattr(row, key, reason)
    return rows, errors


def demos(root: Path) -> tuple[list[tuple[str, list[str]]], list[str]]:
    """Every registered demo's name and the views it is about, and what is wrong."""
    registry = (root / DEMOS).read_text(encoding="utf-8")
    hand_made = REGISTERED_RE.search(registry)
    registered = re.findall(r"(\w+)\.self", hand_made[1]) if hand_made else []
    registered += REGISTER_ONE_RE.findall(registry)
    if not registered:
        return [], [f"{DEMOS}: found no registered demo"]
    declared: dict[str, tuple[Path, str]] = {}
    for path in sorted((root / "Examples" / "Sources").rglob("*.swift")):
        text = path.read_text(encoding="utf-8")
        for match in DEMO_RE.finditer(text):
            declared[match[1]] = (path, text)
    found: list[tuple[str, list[str]]] = []
    errors: list[str] = []
    for demo in registered:
        if demo not in declared:
            errors.append(f"{DEMOS}: found no `Demo` declaration of {demo}")
            continue
        path, text = declared[demo]
        names = DEMO_NAME_RE.findall(text)
        views = DEMO_VIEWS_RE.findall(text)
        if len(names) != 1 or len(views) != 1:
            errors.append(
                f"{path.relative_to(root).as_posix()}: {demo} needs one "
                '`static let name = "…"` and one `static let views = […]`'
            )
            continue
        found.append((names[0], re.findall(r'"([^"]*)"', views[0])))
    return sorted(found), errors


def kit_names(root: Path) -> set[str] | None:
    """The components of the design kit, or `None` while the listing is not there."""
    listing = root / KIT
    if not listing.is_file():
        return None
    return {
        name
        for line in listing.read_text(encoding="utf-8").splitlines()
        if (name := line.strip()) and not name.startswith("#") and "/" not in name
    }


def documentation(root: Path, rows: list[Row]) -> None:
    """Sets what the DocC page of every public row lacks."""
    pages = docs_coverage.view_pages(root)
    gallery = docs_coverage.gallery_views(root)
    excepted = docs_coverage.exceptions(root)
    listed = (root / docs_coverage.EXCEPTIONS).read_text(encoding="utf-8")
    shared = {
        f"{module}/{name}": f"{module}/{page}"
        for module, name, page in SHARED_PAGE_RE.findall(listed)
    }
    for row in rows:
        if row.module is None:
            continue
        path = f"{row.module}/{row.name}"
        path = shared.get(path, path)
        if path not in pages:
            row.documentation = ["no page"]
            continue
        if docs_coverage.page_image(pages[path], "card") is None:
            row.documentation.append("no picture")
        if path not in gallery:
            row.documentation.append("not in the gallery")
        if f"{path}#code" in excepted:
            row.documentation.append("code typed in")


def load(root: Path) -> tuple[list[Row], bool, list[str]]:
    """The rows in name order, whether the kit is listed, and what is wrong."""
    modules, views = public_api(root)
    skipped, demo_reasons, kit_reasons, errors = read_exceptions(root)
    rows, design_errors = design_pages(root)
    errors += design_errors
    errors += [
        f"{EXCEPTIONS}: {name} is no public view; delete the line"
        for name in sorted(skipped - views)
    ]
    for name in views - skipped:
        rows.setdefault(name, Row(name))
    for name, row in rows.items():
        row.module = modules.get(name)

    for column, reasons in (("demo", demo_reasons), ("kit", kit_reasons)):
        for name, reason in reasons.items():
            row = rows.get(name)
            if row is None:
                errors.append(f"{EXCEPTIONS}: {name}#{column} names no view")
            elif row.design:
                errors.append(
                    f"{EXCEPTIONS}: {name}#{column} belongs in docs/design/{row.design}, "
                    f"as `no_{column}`"
                )
            else:
                setattr(row, f"no_{column}", reason)

    found, demo_errors = demos(root)
    errors += demo_errors
    for demo, names in found:
        for name in names:
            if name not in rows:
                errors.append(f"demo `{demo}` names {name}, which is no view")
            elif rows[name].no_demo:
                errors.append(
                    f"demo `{demo}` names {name}, which says a demo does not apply"
                )
            else:
                rows[name].demos.append(demo)

    kit = kit_names(root)
    for name in sorted(kit or ()):
        if name not in rows:
            errors.append(f"{KIT}: {name} is no view")
        elif rows[name].no_kit:
            errors.append(f"{KIT}: {name} says the kit does not apply")
        else:
            rows[name].kit = True

    ordered = sorted(rows.values(), key=lambda row: row.name.lower())
    documentation(root, ordered)
    return ordered, kit is not None, errors


def documentation_cell(row: Row) -> str:
    if row.module is None:
        return "-"
    return ", ".join(row.documentation) or "yes"


def demo_cell(row: Row) -> str:
    if row.no_demo:
        return f"does not apply: {row.no_demo}"
    if row.demos:
        return ", ".join(f"`{demo}`" for demo in row.demos)
    return "none" if row.module else "-"


def kit_cell(row: Row, listed: bool) -> str:
    if row.no_kit:
        return f"does not apply: {row.no_kit}"
    if not listed:
        return "-"
    return "yes" if row.kit else "none"


HEADER = """---
kind: reference
---

# View coverage

What each view still lacks: a documentation page with a picture, a demo about it, and a component in the design kit. `scripts/view_coverage.py` renders this page from the API listings, the design pages, the DocC pages, the demos, and the kit's listing, and `mise run quality:lint` fails while it is stale. A gap fails nothing. Where a demo or the kit does not apply, the reason is `no_demo` or `no_kit` on the view's design page, or a line of `scripts/view-coverage-exceptions.txt` for a view without one.
"""

NO_KIT = "The design kit's listing (`docs/design/tessera-kit.txt`) is not on this branch yet, so its column shows `-`."


def render(rows: list[Row], listed: bool) -> str:
    public = [row for row in rows if row.module]
    hidden = [row.name for row in rows if not row.module]
    # A component can be drawn before its view is public; a page and a demo cannot.
    columns = (
        (
            "Documentation page",
            public,
            [row for row in public if not row.documentation],
            [],
        ),
        (
            "Demo",
            public,
            [row for row in public if row.demos],
            [row for row in public if row.no_demo],
        ),
        (
            "Design kit",
            rows,
            [row for row in rows if row.kit],
            [row for row in rows if row.no_kit],
        ),
    )
    counts: list[tuple[str, ...]] = []
    missing: list[str] = []
    for title, of, has, excused in columns:
        known = title != "Design kit" or listed
        lacking = [row for row in of if row not in has and row not in excused]
        counts.append(
            (
                title,
                str(len(of)),
                str(len(has)) if known else "-",
                str(len(lacking)) if known else "-",
                str(len(excused)),
            )
        )
        if known:
            names = ", ".join(f"`{row.name}`" for row in lacking) or "Nothing."
            missing.append(f"### {title}\n\n{names}\n")
    listing = kinds.table(
        ("View", "Module", "Documentation page", "Demos", "Design kit"),
        [
            (
                f"[`{row.name}`]({row.design})" if row.design else f"`{row.name}`",
                row.module or "not public yet",
                documentation_cell(row),
                demo_cell(row),
                kit_cell(row, listed),
            )
            for row in rows
        ],
    )
    not_public = (
        f" {len(hidden)} more are designed and not public yet, so they can have no page "
        f"or demo: {', '.join(f'`{name}`' for name in hidden)}."
        if hidden
        else ""
    )
    return "".join(
        (
            HEADER,
            f"\n## Counts\n\n{len(public)} public views.{not_public}\n\n",
            kinds.table(
                ("Column", "Views", "Has", "Missing", "Does not apply"), counts
            ),
            "\n## Missing\n\n",
            "\n".join(missing),
            "\n## Views\n\n",
            "" if listed else f"{NO_KIT}\n\n",
            listing,
        )
    )


def main(argv: list[str] | None = None, root: Path = ROOT) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="fail when the page is stale")
    args = parser.parse_args(argv)

    rows, listed, errors = load(root)
    if errors:
        print("view-coverage: cannot render the page:", file=sys.stderr)
        for error in errors:
            print(f"  {error}", file=sys.stderr)
        return 1

    page = root / PAGE
    rendered = kinds.normalized(render(rows, listed), page, root / "docs")
    current = page.read_text(encoding="utf-8") if page.is_file() else ""
    if args.check:
        if current != rendered:
            print(
                f"view-coverage: {PAGE} is stale; run `scripts/view_coverage.py` to "
                "rewrite it",
                file=sys.stderr,
            )
            return 1
        print(f"view-coverage: {PAGE} matches the sources")
        return 0

    if current != rendered:
        page.write_text(rendered, encoding="utf-8")
        print(f"view-coverage: rewrote {PAGE}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
