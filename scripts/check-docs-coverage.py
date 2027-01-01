#!/usr/bin/env python3
"""Check that every public view, and every sample, is on a page of the DocC catalogs.

It fails when:

- a public view has no page of its own, one that begins with ``# ``Module/View`` ``;
- a public initializer or modifier of a view with a page is missing from that page's
  `## Topics`, where each overload needs its own link;
- a modifier of every view, a public method that extends `View`, is named on no page, nor is
  what a module adds to a view of another module;
- the page of a public view has code typed into it, which nothing compiles, instead of quoted
  from a sample with `@Snippet`; only the languages in `LANGUAGES` may be typed;
- the page of a public view has no card, the picture that stands for it in the gallery, or
  the gallery does not list the view;
- the front page of a module has no icon or no card, or the catalog lacks the picture;
- a sample in `Snippets/`, or one of its slices, is quoted by no page.

What is public comes from the symbol graphs DocC reads, so `package` views do not count.
What a view's page links and quotes comes from the page DocC made of it. `mise run docs:targets`
leaves both under `.build`. `docs-coverage-exceptions.txt` lists what may be so. A line there
that is no longer needed fails too.

    scripts/check-docs-coverage.py [--symbols DIR] [--archives DIR]
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from collections import defaultdict
from collections.abc import Iterator
from dataclasses import dataclass, field
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
EXCEPTIONS = "scripts/docs-coverage-exceptions.txt"
GALLERY = "Sources/Tessera/Tessera.docc/Gallery.md"
GUIDE = "docs/guides/writing-a-view-page.md"
CONTRIBUTING = "CONTRIBUTING.md"
# The languages a view's page may have between code fences. A fence without one is refused,
# as is an indented block, because either can hold Swift.
LANGUAGES = {"console", "json", "sh", "text", "toml", "yaml"}
# The symbol of the `View` protocol, which each view's conformance names.
VIEW = "s:11TesseraCore4ViewP"

# The symbol graphs of each module, by the path of what is in them.
Graphs = dict[str, dict[str, dict]]


@dataclass
class Member:
    """A public initializer or method."""

    symbol: str
    title: str
    declaration: str


@dataclass
class View:
    """A public view, with its public initializers and methods."""

    symbol: str
    path: str
    members: list[Member] = field(default_factory=list)


def symbol_graphs(symbols: Path, module: str) -> dict[str, dict]:
    """The newest graphs of a module, by the path of what is in them.

    Its own comes first, then one for each module whose types it extends, as `Module/Other`. A
    folder that two platforms share keeps graphs for each.
    """
    found = list(symbols.glob(f"*/extracted-symbols/*/{module}/{module}.symbols.json"))
    if not found:
        raise FileNotFoundError(f"no symbol graph of {module} in {symbols}; run docs:targets")
    newest = max(found, key=lambda path: path.stat().st_mtime)
    paths = [newest, *sorted(newest.parent.glob(f"{module}@*.symbols.json"))]
    return {
        path.name.removesuffix(".symbols.json").replace("@", "/"): json.loads(
            path.read_text(encoding="utf-8")
        )
        for path in paths
    }


def public_symbols(graph: dict) -> dict[str, dict]:
    return {
        symbol["identifier"]["precise"]: symbol
        for symbol in graph["symbols"]
        if symbol["accessLevel"] in ("public", "open")
    }


def members(graph: dict) -> Iterator[tuple[str, Member]]:
    """The public initializers and methods of a graph, each with the symbol of its type."""
    symbols = public_symbols(graph)
    # A type of another module is not in the graph: a symbol for the extension stands in for it.
    extended = {
        relation["source"]: relation["target"]
        for relation in graph["relationships"]
        if relation["kind"] == "extensionTo"
    }
    for relation in graph["relationships"]:
        symbol = symbols.get(relation["source"])
        # A member with an origin is a protocol's: inherited, or there to meet a requirement.
        if (
            relation["kind"] == "memberOf"
            and "sourceOrigin" not in relation
            and symbol
            and symbol["kind"]["identifier"] in ("swift.init", "swift.method")
        ):
            spelled = "".join(part["spelling"] for part in symbol["declarationFragments"])
            declaration = " ".join(spelled.split())
            owner = extended.get(relation["target"], relation["target"])
            yield owner, Member(relation["source"], symbol["names"]["title"], declaration)


def public_views(prefix: str, graph: dict) -> list[View]:
    symbols = public_symbols(graph)
    views = {}
    for relation in graph["relationships"]:
        symbol = symbols.get(relation["source"])
        if (
            relation["kind"] == "conformsTo"
            and relation["target"] == VIEW
            and symbol
            and symbol["kind"]["identifier"] not in ("swift.protocol", "swift.extension")
        ):
            path = "/".join([prefix, *symbol["pathComponents"]])
            views[relation["source"]] = View(relation["source"], path)
    for target, member in members(graph):
        if target in views:
            views[target].members.append(member)
    return sorted(views.values(), key=lambda view: view.path)


class RenderedPage:
    """The page DocC made of a symbol, in the archive of its module."""

    def __init__(self, archives: Path, path: str) -> None:
        self.data = archives / f"{path.split('/')[0]}.doccarchive" / "data"
        file = self.data / "documentation" / f"{path.lower()}.json"
        if not file.is_file():
            raise FileNotFoundError(f"DocC made no page of {path} in {archives}; run docs:targets")
        self.page = json.loads(file.read_text(encoding="utf-8"))

    def listed(self) -> set[str]:
        """The symbols its Topics link, without the groups DocC adds for the rest."""
        found = set()
        for group in self.page.get("topicSections", []):
            if group.get("generated"):
                continue
            for identifier in group["identifiers"]:
                url = self.page["references"][identifier].get("url", "")
                linked = self.data / f"{url.lstrip('/')}.json"
                if linked.is_file():
                    metadata = json.loads(linked.read_text(encoding="utf-8"))["metadata"]
                    found.add(metadata.get("externalID"))
        return found

    def code(self) -> Iterator[tuple[str, list[str]]]:
        """Its blocks of code: the language, empty when the page gives none, and the lines."""
        waiting = [self.page.get("primaryContentSections", [])]
        while waiting:
            content = waiting.pop(0)
            if isinstance(content, dict):
                if content.get("type") == "codeListing":
                    yield content.get("syntax") or "", content["code"]
                content = list(content.values())
            if isinstance(content, list):
                waiting += [part for part in content if isinstance(part, (dict, list))]


def text_lines(lines: list[str]) -> list[str]:
    return [line.strip() for line in lines if line.strip()]


def is_quoted(code: list[str], samples: list[list[str]]) -> bool:
    """Whether a sample has these lines, in this order: `@Snippet` leaves out only markers."""

    def holds(sample: list[str]) -> bool:
        rest = iter(sample)
        return all(line in rest for line in text_lines(code))

    return any(holds(sample) for sample in samples)


def inside(directive: str, page: str) -> str:
    """What the page has between the braces of a directive, outside comments and code fences."""
    unseen = r"<!--.*?-->|^\s*(`{3,}|~{3,}).*?^\s*\1[`~]*\s*$"
    text = re.sub(unseen, "", page, flags=re.MULTILINE | re.DOTALL)
    blocks = rf"^\s*@{directive}\b[^{{\n]*\{{(.*?)\s\}}\s*$"
    return "\n".join(re.findall(blocks, text, re.MULTILINE | re.DOTALL))


def page_image(page: str, purpose: str) -> str | None:
    """The source of a page's card or icon where DocC looks for it; elsewhere DocC says nothing."""
    for arguments in re.findall(r"@PageImage\(((?:\"[^\"]*\"|[^)\"])*)\)", inside("Metadata", page)):
        if re.search(rf"\bpurpose:\s*{purpose}\b", arguments):
            source = re.search(r'\bsource:\s*"([^"]*)"', arguments)
            return source[1] if source else ""
    return None


def has_picture(catalog: Path, source: str) -> bool:
    """Whether the catalog has the picture, in full or as its dark or its 2x variant alone."""
    return any(
        source in (path.name, re.sub(r"~dark|@[123]x", "", path.stem))
        for path in catalog.rglob("*")
    )


def module_problems(root: Path) -> dict[str, str]:
    """The modules whose front page lacks its icon or its card, as `Module#icon`."""
    found = {}
    for catalog in sorted((root / "Sources").glob("*/*.docc")):
        front = catalog / f"{catalog.stem}.md"
        page = front.read_text(encoding="utf-8") if front.is_file() else ""
        for purpose in ("icon", "card"):
            source = page_image(page, purpose)
            if source is None:
                name = catalog.stem.removeprefix("Tessera").lower() or "tessera"
                found[f"{catalog.stem}#{purpose}"] = (
                    f"is missing: add this line inside @Metadata in {front.relative_to(root)}: "
                    f'@PageImage(purpose: {purpose}, source: "{name}-'
                    f'{purpose}", alt: "What the {purpose} shows.")'
                )
            elif not has_picture(catalog, source):
                found[f"{catalog.stem}#{purpose}"] = (
                    f'has no picture "{source}" in the catalog; draw the module\'s animal in '
                    f"scripts/module-art/creatures.py, then run: mise run docs:animals {catalog.stem}"
                )
    return found


def gallery_views(root: Path) -> set[str]:
    """The views the gallery shows as cards, which are the items of its lists."""
    gallery = (root / GALLERY).read_text(encoding="utf-8")
    return set(re.findall(r"^\s*- ``/([^`]+)``\s*$", inside("Links", gallery), re.MULTILINE))


def view_pages(root: Path) -> dict[str, str]:
    """The text of every symbol's page in the catalogs, by `Module/Symbol`."""
    pages = {}
    for path in (root / "Sources").glob("*/*.docc/**/*.md"):
        module = next(part for part in path.parts if part.endswith(".docc"))[:-5]
        page = path.read_text(encoding="utf-8")
        if heading := re.match(r"# ``([^`]+)``", page):
            pages[f"{module}/{heading[1].removeprefix(module + '/')}"] = page
    return pages


def view_problems(graphs: Graphs, archives: Path, root: Path) -> dict[str, str]:
    """What is wrong with the pages of the public views, by the name that excepts it."""
    found = {}
    in_gallery = gallery_views(root)
    samples = [
        text_lines(path.read_text(encoding="utf-8").splitlines())
        for path in sorted((root / "Snippets").rglob("*.swift"))
    ]
    pages = view_pages(root)
    for catalog in sorted((root / "Sources").glob("*/*.docc")):
        module = catalog.stem
        views = [
            view for prefix, graph in graphs[module].items() for view in public_views(prefix, graph)
        ]
        for view in views:
            if view.path not in pages:
                found[view.path] = "has no page"
                continue
            rendered = RenderedPage(archives, view.path)
            listed = rendered.listed()
            missing = defaultdict(list)
            for member in view.members:
                if member.symbol not in listed:
                    missing[member.title].append(member.declaration)
            for title, declarations in sorted(missing.items()):
                found[f"{view.path}/{title}"] = (
                    f"is not in the Topics of its view's page: {'; '.join(declarations)}"
                )
            typed = [
                code
                for language, code in rendered.code()
                if language.lower() not in LANGUAGES
                and not (language == "swift" and is_quoted(code, samples))
            ]
            if typed:
                first = ", ".join(f"`{next(iter(text_lines(code)), '')}`" for code in typed)
                found[f"{view.path}#code"] = (
                    f"is typed into the view's page, in the block that begins {first}; quote a "
                    "sample with @Snippet, or name the fence's language if it is one of "
                    f"{', '.join(sorted(LANGUAGES))}"
                )
            if page_image(pages[view.path], "card") is None:
                source = f"{view.path.split('/')[-1].lower()}-card"
                found[f"{view.path}#card"] = (
                    "is missing: add this line inside @Metadata on the view's page: "
                    f'@PageImage(purpose: card, source: "{source}", alt: "What the card shows.")'
                )
            if view.path not in in_gallery:
                found[f"{view.path}#gallery"] = (
                    f"is missing: add this line to a group, inside @Links, in {GALLERY}: "
                    f"- ``/{view.path}``"
                )
    return found


def extension_problems(graphs: Graphs, root: Path) -> dict[str, str]:
    """What extends `View`, or a view of another module, and is named on no page.

    A page can link only what its own module declares or adds, so its name as code will do.
    """
    pages = "\n".join(
        path.read_text(encoding="utf-8") for path in (root / "Sources").glob("*/*.docc/**/*.md")
    )
    extended = {VIEW: "TesseraCore/View"}
    for module, own in graphs.items():
        extended |= {view.symbol: view.path for view in public_views(module, own[module])}
    missing = defaultdict(list)
    for module, own in graphs.items():
        for prefix, graph in own.items():
            for target, member in members(graph):
                if target != VIEW and (prefix == module or target not in extended):
                    continue
                if not re.search(rf"\b{re.escape(member.title)}", pages):
                    missing[f"{extended[target]}/{member.title}"].append(member.declaration)
    return {name: f"is named on no page: {'; '.join(what)}" for name, what in missing.items()}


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


def problems(symbols: Path, archives: Path, root: Path) -> list[str]:
    modules = sorted(path.stem for path in (root / "Sources").glob("*/*.docc"))
    graphs = {module: symbol_graphs(symbols, module) for module in modules}
    faults = (
        view_problems(graphs, archives, root)
        | extension_problems(graphs, root)
        | module_problems(root)
        | sample_problems(root)
    )
    excepted = exceptions(root)
    found = [f"{name} {what}" for name, what in faults.items() if name not in excepted]
    unneeded = excepted - faults.keys()
    found += [f"{EXCEPTIONS}: {name} is no longer needed; delete it" for name in sorted(unneeded)]
    return found


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--symbols", type=Path, default=REPO / ".build" / "docc-scratch")
    parser.add_argument(
        "--archives", type=Path, default=REPO / ".build" / "doccarchives" / "targets"
    )
    options = parser.parse_args()
    try:
        found = problems(options.symbols, options.archives, REPO)
    except (FileNotFoundError, ValueError) as error:
        found = [str(error)]
    for problem in found:
        print(f"docs-coverage: {problem}", file=sys.stderr)
    if found:
        print(
            f"docs-coverage: {GUIDE} says how, and {CONTRIBUTING} for a module's icon and card; "
            f"exceptions go in {EXCEPTIONS}",
            file=sys.stderr,
        )
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
