#!/usr/bin/env python3
"""Hold the public surface of what `import Tessera` gives a program, and of its add-ons.

Each of those modules has a listing, `api/<Module>.txt`: one sorted line for
each public type, member, and conformance, read from the symbol graphs that
`mise run docs:targets` leaves under `.build`, so what is `package` or behind `@_spi` is not in it.
`TesseraTerminal` is a facade, so its listing holds what the modules it re-exports declare.
A line begins with the type it belongs to (a global's own name), then two spaces and the
declaration, or `: Protocol` for a conformance. A protocol's requirement starts with
`requirement`, so that its default implementation is a line of its own.

Some changes that break a program leave a listing as it is, so review them in the source:
`~Copyable` and `~Escapable`, which a symbol graph does not record; the raw value of an
enum case; and a public name that begins with `_`, which a graph leaves out.

The script writes the listings. With `--check` it writes nothing and fails when a listing
differs from the build. Either way it fails when a top-level name is public in two
modules, unless `SHARED_NAMES` gives the reason, and when `Tessera` declares something of
its own, which no listing holds.

    scripts/public-api.py [--check] [--symbols DIR]
"""

from __future__ import annotations

import argparse
import difflib
import importlib.util
import re
import sys
from collections.abc import Iterator, Mapping
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
FACADE = "Tessera"
# Products a program imports beside `Tessera`, which re-exports none of them.
ADD_ONS = ("TesseraLocales",)
LISTINGS = "api"
REGENERATE = "mise run quality:api"

# A top-level name that two modules declare on purpose, and why.
SHARED_NAMES: dict[str, str] = {}

# Every value type gets these from the compiler, and no program asks for them by name.
IMPLIED = {"BitwiseCopyable", "Copyable", "Escapable", "SendableMetatype"}
# Symbols that are a name of their own; any other belongs to the type that holds it.
TYPES = {
    "swift.actor",
    "swift.class",
    "swift.enum",
    "swift.macro",
    "swift.protocol",
    "swift.struct",
}
# An underscored attribute that the compiler writes itself, and Swift 6.3 leaves out of a
# graph: kept, a listing would depend on the toolchain that wrote it.
LIFETIME = re.compile(r"@_lifetime\([^)]*\) ")
EXPORT = re.compile(r"^\s*@_exported\s+(?:public\s+)?import\s+(\w+)", re.MULTILINE)

_SPEC = importlib.util.spec_from_file_location(
    "check_docs_coverage", Path(__file__).with_name("check-docs-coverage.py")
)
assert _SPEC and _SPEC.loader
coverage = importlib.util.module_from_spec(_SPEC)
# Registered first, so that its dataclasses can find their own module.
sys.modules[_SPEC.name] = coverage
_SPEC.loader.exec_module(coverage)


class Unresolved(Exception):
    """A conformance that cannot be written."""


def exports(root: Path, module: str) -> list[str]:
    """The modules of this package that `module` re-exports, in the order it names them."""
    found = []
    for source in sorted((root / "Sources" / module).glob("*.swift")):
        for name in EXPORT.findall(source.read_text(encoding="utf-8")):
            if (root / "Sources" / name).is_dir():
                found.append(name)
    return found


def parts(root: Path, module: str) -> list[str]:
    """`module` and every module of this package that importing it brings in."""
    found = [module]
    for name in found:
        found += [other for other in exports(root, name) if other not in found]
    return found


def where(constraints: list[dict]) -> str:
    """The constraints an extension adds, which its members' declarations leave out."""
    written = sorted(
        f"{it['lhs']} {'==' if it['kind'] == 'sameType' else ':'} {it['rhs']}".replace(
            " :", ":"
        )
        for it in constraints
    )
    return f" where {', '.join(written)}" if written else ""


def is_public(symbol: Mapping) -> bool:
    # A synthesized symbol is a protocol's member, repeated on each type that conforms.
    return (
        symbol["accessLevel"] in ("public", "open")
        and "::SYNTHESIZED::" not in symbol["identifier"]["precise"]
    )


def available(entries: list[Mapping]) -> str:
    """The `@available` attributes of a declaration, without their messages."""
    written = []
    for entry in entries:
        said = [entry.get("domain", "*")]
        for key in ("introduced", "deprecated", "obsoleted"):
            if version := entry.get(key):
                numbers = ".".join(
                    str(version[part])
                    for part in ("major", "minor", "patch")
                    if part in version
                )
                said.append(f"{key}: {numbers}")
        if entry.get("isUnconditionallyDeprecated"):
            said.append("deprecated")
        if entry.get("isUnconditionallyUnavailable"):
            said.append("unavailable")
        written.append(f" @available({', '.join(said)})")
    return "".join(sorted(written))


def declarations(graph: Mapping) -> Iterator[tuple[str, str]]:
    """Each public declaration of a graph, with the type it belongs to."""
    # A requirement and its default implementation are spelled the same.
    requirements = {
        relation["source"]
        for relation in graph["relationships"]
        if relation["kind"] in ("requirementOf", "optionalRequirementOf")
    }
    for symbol in graph["symbols"]:
        kind = symbol["kind"]["identifier"]
        if kind == "swift.extension" or not is_public(symbol):
            continue
        path = symbol["pathComponents"]
        owner = path if kind in TYPES or len(path) == 1 else path[:-1]
        spelled = "".join(part["spelling"] for part in symbol["declarationFragments"])
        constraints = symbol.get("swiftExtension", {}).get("constraints", [])
        spelled = LIFETIME.sub("", " ".join(spelled.split()))
        if symbol["accessLevel"] == "open":
            spelled = f"open {spelled}"
        if symbol["identifier"]["precise"] in requirements:
            spelled = f"requirement {spelled}"
        spelled += where(constraints) + available(symbol.get("availability", []))
        yield ".".join(owner), spelled


def conformances(graphs: list[dict]) -> Iterator[tuple[str, str]]:
    """Each protocol or superclass a public type has, with the type."""
    # One module's graphs: the conformance of another module's type stands in a graph of
    # its own, and names a protocol that the module's main graph declares.
    symbols = {
        it["identifier"]["precise"]: it for graph in graphs for it in graph["symbols"]
    }
    for graph in graphs:
        for relation in graph["relationships"]:
            if relation["kind"] not in ("conformsTo", "inheritsFrom"):
                continue
            source = symbols.get(relation["source"])
            if source is not None and not is_public(source):
                continue
            target = symbols.get(relation["target"])
            name = relation.get("targetFallback")
            if name is None and target is not None:
                name = ".".join(target["pathComponents"])
            if source is None or name is None:
                raise Unresolved(
                    f"{relation['source']} {relation['kind']} {relation['target']}: "
                    "no symbol graph of the module names both, so no listing can"
                )
            # A protocol of the graph's own module is named bare, any other with it.
            name = re.sub(r"^(?:Swift|Foundation\w*|Tessera\w*)\.", "", name)
            if name in IMPLIED or name.startswith("_"):
                continue
            owner = ".".join(source["pathComponents"])
            yield owner, f": {name}{where(relation.get('swiftConstraints', []))}"


def listing(modules: list[list[dict]]) -> str:
    """The lines for the graphs of each of `modules`."""
    lines = {
        f"{owner}  {what}"
        for graphs in modules
        for found in (*map(declarations, graphs), conformances(graphs))
        for owner, what in found
    }
    return "".join(f"{line}\n" for line in sorted(lines))


def top_level_names(graphs: list[dict]) -> set[str]:
    return {
        symbol["pathComponents"][0]
        for graph in graphs
        for symbol in graph["symbols"]
        if len(symbol["pathComponents"]) == 1
        and symbol["kind"]["identifier"] != "swift.extension"
        and is_public(symbol)
    }


def name_problems(modules: Mapping[str, list[dict]]) -> list[str]:
    """What is wrong with the names the modules declare."""
    declared: dict[str, list[str]] = {}
    for module, graphs in sorted(modules.items()):
        for name in top_level_names(graphs):
            declared.setdefault(name, []).append(module)
    found = [
        f"`{name}` is public in {' and '.join(where_)}; a program that imports "
        f"{FACADE} cannot write it bare. Rename one"
        for name, where_ in sorted(declared.items())
        if len(where_) > 1 and name not in SHARED_NAMES
    ]
    found += [
        f"SHARED_NAMES: `{name}` is no longer public in two modules; delete it"
        for name in sorted(SHARED_NAMES)
        if len(declared.get(name, [])) < 2
    ]
    own = listing([modules.get(FACADE, [])])
    if own:
        found.append(
            f"{FACADE} declares what no listing holds; declare it in a module "
            f"{FACADE} re-exports:\n{own.rstrip()}"
        )
    return found


def difference(path: str, listed: str, built: str) -> str:
    """The lines a listing lacks and the ones the build no longer has."""
    changed = [
        line
        for line in difflib.unified_diff(
            listed.splitlines(), built.splitlines(), lineterm="", n=0
        )
        if line.startswith(("+", "-")) and not line.startswith(("+++", "---"))
    ]
    return "\n".join([f"{path} differs from the build:", *changed])


def run(root: Path, symbols: Path, check: bool) -> list[str]:
    """Write or check the listings, and return what is wrong."""
    listed_modules = [*exports(root, FACADE), *ADD_ONS]
    of_listing = {module: parts(root, module) for module in listed_modules}
    modules = {
        module: list(coverage.symbol_graphs(symbols, module).values())
        for module in [FACADE, *(part for it in of_listing.values() for part in it)]
    }
    found = name_problems(modules)
    stale = False
    for module, its_parts in of_listing.items():
        built = listing([modules[part] for part in its_parts])
        path = root / LISTINGS / f"{module}.txt"
        listed = path.read_text(encoding="utf-8") if path.is_file() else ""
        if built == listed:
            continue
        name = f"{LISTINGS}/{module}.txt"
        if check:
            found.append(difference(name, listed, built))
            stale = True
        else:
            path.parent.mkdir(exist_ok=True)
            path.write_text(built, encoding="utf-8", newline="\n")
            print(f"public-api: wrote {name}")
    if stale:
        found.append(
            f"if the change is meant, run `{REGENERATE}` and commit {LISTINGS}/"
        )
    return found


def main(arguments: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail if stale")
    parser.add_argument("--symbols", type=Path, default=REPO / ".build" / "docc-scratch")
    options = parser.parse_args(arguments)
    try:
        found = run(REPO, options.symbols, options.check)
    except (FileNotFoundError, Unresolved) as error:
        found = [str(error)]
    for problem in found:
        print(f"public-api: {problem}", file=sys.stderr)
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
