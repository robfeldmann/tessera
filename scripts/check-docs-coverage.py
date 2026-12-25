#!/usr/bin/env python3
"""Check that every public view, and every sample, is on a page of the DocC catalogs.

It fails when:

- a public view has no page of its own, one that begins with ``# ``Module/View`` ``;
- a public initializer or modifier of a view with a page is missing from that page's
  `## Topics`, where each overload needs its own link;
- a sample in `Snippets/`, or one of its slices, is quoted by no page.

What is public comes from the symbol graphs DocC reads, which `mise run docs:targets` leaves in
its build folder, so views behind `@_spi` do not count. `docs-coverage-exceptions.txt` lists
what may be missing. A line there that is no longer needed fails too.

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


def missing_views(symbols: Path, root: Path) -> list[str]:
    """The views without a page, and the members their pages leave out."""
    missing = []
    for catalog in sorted((root / "Sources").glob("*/*.docc")):
        module = catalog.stem
        pages = {}
        for path in catalog.rglob("*.md"):
            page = path.read_text(encoding="utf-8")
            if heading := re.match(r"# ``([^`]+)``", page):
                pages[f"{module}/{heading[1].removeprefix(module + '/')}"] = page
        for view in public_views(symbol_graph(symbols, module)):
            if view.path not in pages:
                missing.append(view.path)
                continue
            linked = topics(pages[view.path], view.path)
            missing += [
                f"{view.path}/{title}"
                for title, count in sorted(Counter(view.members).items())
                if linked[title] < count
            ]
    return missing


def missing_samples(root: Path) -> list[str]:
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
    return missing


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
    views = missing_views(symbols, root)
    samples = missing_samples(root)
    excepted = exceptions(root)
    found = []
    for name in views:
        if name not in excepted:
            what = (
                "is not in the Topics of its view's page" if name.count("/") > 1 else "has no page"
            )
            found.append(f"{name} {what}")
    found += [f"{name} is on no page" for name in samples if name not in excepted]
    unneeded = excepted - {*views, *samples}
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
