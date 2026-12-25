#!/usr/bin/env python3
"""Check that every public view, and every sample, is on a page of the DocC catalogs.

It fails when:

- a public view has no page of its own, one that begins with ``# ``Module/View`` ``;
- a public initializer or modifier of a view with a page is missing from that page's
  `## Topics`, where each overload needs its own link;
- the page of a public view has Swift typed between code fences, which nothing compiles,
  instead of quoted from a sample with `@Snippet`;
- the page of a public view has no card, the picture that stands for it in the gallery, or
  the gallery does not list the view;
- a sample in `Snippets/`, or one of its slices, is quoted by no page.

What is public comes from the symbol graphs DocC reads, which `mise run docs:targets` leaves in
its build folder, so views behind `@_spi` do not count. `docs-coverage-exceptions.txt` lists
what may be so. A line there that is no longer needed fails too.

    scripts/check-docs-coverage.py [--symbols DIR]
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from collections import Counter
from dataclasses import dataclass, field
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
EXCEPTIONS = "scripts/docs-coverage-exceptions.txt"
GALLERY = "Sources/Tessera/Tessera.docc/Gallery.md"
# The symbol of the `View` protocol, which each view's conformance names.
VIEW = "s:11TesseraCore4ViewP"


@dataclass
class View:
    """A public view, and the titles of its public initializers and methods."""

    path: str
    members: list[str] = field(default_factory=list)


def symbol_graph(symbols: Path, module: str) -> dict:
    """The newest graph of a module: a folder two platforms share keeps one for each."""
    found = list(symbols.glob(f"*/extracted-symbols/*/{module}/{module}.symbols.json"))
    if not found:
        raise FileNotFoundError(f"no symbol graph of {module} in {symbols}; run docs:targets")
    newest = max(found, key=lambda path: path.stat().st_mtime)
    return json.loads(newest.read_text(encoding="utf-8"))


def public_views(graph: dict) -> list[View]:
    module = graph["module"]["name"]
    symbols = {
        symbol["identifier"]["precise"]: symbol
        for symbol in graph["symbols"]
        if symbol["accessLevel"] in ("public", "open")
    }
    views = {
        relation["source"]: View("/".join([module, *symbols[relation["source"]]["pathComponents"]]))
        for relation in graph["relationships"]
        if relation["kind"] == "conformsTo"
        and relation["target"] == VIEW
        and relation["source"] in symbols
        and symbols[relation["source"]]["kind"]["identifier"] != "swift.protocol"
    }
    for relation in graph["relationships"]:
        member = symbols.get(relation["source"])
        # A member with an origin is a protocol's: inherited, or there to meet a requirement.
        if (
            relation["kind"] == "memberOf"
            and relation["target"] in views
            and "sourceOrigin" not in relation
            and member
            and member["kind"]["identifier"] in ("swift.init", "swift.method")
        ):
            views[relation["target"]].members.append(member["names"]["title"])
    return sorted(views.values(), key=lambda view: view.path)


def topics(page: str, view: str) -> Counter[str]:
    """How many links the Topics of a view's page have to each member, by its bare title."""
    section = re.search(r"^## Topics$(.*?)(?=^## |\Z)", page, re.MULTILINE | re.DOTALL)
    links = set(re.findall(r"``([^`]+)``", section[1])) if section else set()
    own = re.compile(rf"^(?:{re.escape(view)}|{re.escape(view.rsplit('/', 1)[-1])})/")
    return Counter(re.sub(r"(?<=\))-.*$", "", own.sub("", link)) for link in links)


def swift_fences(page: str) -> list[int]:
    """The lines of a page that open a code fence whose language is Swift, or not given."""
    found = []
    opened = ""
    for number, line in enumerate(page.splitlines(), 1):
        fence = re.match(r"(?:[\s>]|[-*+]\s|\d+[.)]\s)*(`{3,}|~{3,})\s*(.*)", line)
        if not fence:
            continue
        marks, info = fence.groups()
        if opened:
            if marks.startswith(opened) and not info:
                opened = ""
        elif marks[0] == "~" or "`" not in info:
            opened = marks
            if re.match(r"[^\s,{]*", info)[0].lower() in ("", "swift"):
                found.append(number)
    return found


def has_card(page: str) -> bool:
    return re.search(r"@PageImage\([^)]*\bpurpose:\s*card\b", page) is not None


def gallery_views(root: Path) -> set[str]:
    """The views the gallery shows as cards, which are the items of its lists."""
    gallery = (root / GALLERY).read_text(encoding="utf-8")
    return set(re.findall(r"^\s*- ``/([^`]+)``\s*$", gallery, re.MULTILINE))


def view_problems(symbols: Path, root: Path) -> dict[str, str]:
    """What is wrong with the pages of the public views, by the name that excepts it."""
    found = {}
    in_gallery = gallery_views(root)
    for catalog in sorted((root / "Sources").glob("*/*.docc")):
        module = catalog.stem
        pages = {}
        for path in catalog.rglob("*.md"):
            page = path.read_text(encoding="utf-8")
            if heading := re.match(r"# ``([^`]+)``", page):
                pages[f"{module}/{heading[1].removeprefix(module + '/')}"] = page
        for view in public_views(symbol_graph(symbols, module)):
            if view.path not in pages:
                found[view.path] = "has no page"
                continue
            linked = topics(pages[view.path], view.path)
            for title, count in sorted(Counter(view.members).items()):
                if linked[title] < count:
                    found[f"{view.path}/{title}"] = "is not in the Topics of its view's page"
            if lines := swift_fences(pages[view.path]):
                found[f"{view.path}#swift"] = (
                    f"is typed into the view's page, at line {', '.join(map(str, lines))}; "
                    "quote a sample with @Snippet, or name the fence's language if not Swift"
                )
            if not has_card(pages[view.path]):
                found[f"{view.path}#card"] = (
                    "is missing: the view's page has no @PageImage with the purpose card"
                )
            if view.path not in in_gallery:
                found[f"{view.path}#gallery"] = f"is missing: {GALLERY} does not list the view"
    return found


def sample_problems(root: Path) -> dict[str, str]:
    """The samples no page quotes: `path#slice`, or the path of a file without slices."""
    quoted = set()
    for page in (root / "Sources").glob("*/*.docc/**/*.md"):
        for arguments in re.findall(r"@Snippet\(([^)]*)\)", page.read_text(encoding="utf-8")):
            path = re.search(r'path:\s*"[^/"]+/([^"]+)"', arguments)
            slice_name = re.search(r'slice:\s*"([^"]+)"', arguments)
            if path:
                quoted.add(f"{path[1]}#{slice_name[1]}" if slice_name else path[1])
    missing = []
    for source in sorted((root / "Snippets").rglob("*.swift")):
        path = source.relative_to(root).with_suffix("").as_posix()
        if path in quoted:
            continue
        slices = re.findall(
            r"^\s*// ?snippet\.(?!end\b|hide\b|show\b)(\S+)",
            source.read_text(encoding="utf-8"),
            re.MULTILINE,
        )
        names = [f"{path}#{name}" for name in slices] or [path]
        missing += [name for name in names if name not in quoted]
    return dict.fromkeys(missing, "is on no page")


def exceptions(root: Path) -> set[str]:
    listed = set()
    for number, line in enumerate((root / EXCEPTIONS).read_text(encoding="utf-8").splitlines(), 1):
        if not line.strip() or line.startswith("#"):
            continue
        name, *reason = line.split(maxsplit=1)
        if not reason:
            raise ValueError(f"{EXCEPTIONS}:{number}: {name} needs a reason")
        listed.add(name)
    return listed


def problems(symbols: Path, root: Path) -> list[str]:
    faults = view_problems(symbols, root) | sample_problems(root)
    excepted = exceptions(root)
    found = [f"{name} {what}" for name, what in faults.items() if name not in excepted]
    unneeded = excepted - faults.keys()
    found += [f"{EXCEPTIONS}: {name} is no longer needed; delete it" for name in sorted(unneeded)]
    return found


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--symbols", type=Path, default=REPO / ".build" / "docc-scratch")
    options = parser.parse_args()
    try:
        found = problems(options.symbols, REPO)
    except (FileNotFoundError, ValueError) as error:
        found = [str(error)]
    for problem in found:
        print(f"docs-coverage: {problem}", file=sys.stderr)
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
