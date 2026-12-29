#!/usr/bin/env python3
"""Compare the kind pages' `props:` with the props the swift-tern-sdk's builders write.

`mise run quality:kinds` runs it against the checkout SwiftPM keeps at the SDK's pin
(`.build/checkouts/swift-tern-sdk`), which `mise run quality:lint` and CI reach. By hand, against
any checkout of the SDK:

    python3 scripts/kind_props.py --sdk ../swift-tern-sdk [--check]

It reads `Sources/TernSDK/Kinds/*.swift`. A type builds the kind named by the
`AnyElement(kind:)` in its body, and writes a prop wherever its body, or an extension of
it, calls `set("x", …)`,
`setting("x", …)` or `setAttribute(…)` (the wire prop `attrs`), or assigns `props["x"]`.
Types building one kind merge their props. Calls on a value record's `fields` and the common modifiers outside `Kinds/` are not
kind props.

It prints each kind the SDK builds that has neither a page nor a line in
`scripts/omitted-kinds.txt`, the list of the kinds Tessera leaves out, and each line of that
list naming a kind that has a page or that the SDK does not build. For each kind with a page
it prints the props the SDK writes that the page's `props:`
lacks, and the props the page lists that the SDK does not write: those are the props that
come from the reference's sample data, which stay by hand. A listed prop is not printed
when the `leftOut` table of the `Prop coverage` test names it, or when it is a common prop
the samples set on every kind that `CommonProps` holds. With `--check` it exits 1 when it
printed anything.
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import kinds  # noqa: E402

LEFT_OUT = kinds.ROOT / "Tests/TesseraWidgetsTests/Kinds/PropCoverageTests.swift"
SUPPORT = kinds.ROOT / "Tests/TesseraWidgetsTests/Kinds/KindTestSupport.swift"
OMITTED = kinds.ROOT / "scripts/omitted-kinds.txt"

DECL_RE = re.compile(
    r"^(?:public |private |internal |fileprivate )*"
    r"(?:struct|extension|enum|protocol|final class|class) (\w+)",
    re.MULTILINE,
)
CALL_RE = re.compile(r'(?<!fields\.)\b(set|setting|setAttribute)\(\s*"([\w.\-]+)"')
ASSIGN_RE = re.compile(r'\bprops\["(\w+)"\]\s*=(?!=)')

KIND_RE = re.compile(r'AnyElement\(\s*kind:\s*(?:"(\w+)"|\.(\w+))')
KEY_RE = re.compile(r'"(\w+)":\s*(?:"|\w)')
TAKES_RE = re.compile(r"everyKindTakes: Set<String> = Set\(\[(.*?)\]\)", re.DOTALL)
TABLE_PROP_RE = re.compile(r'TableProp\(\s*"([\w.]+)"')


def kind_files(sdk: Path) -> list[Path]:
    return sorted((sdk / "Sources/TernSDK/Kinds").glob("*.swift"))


def sdk_props(sdk: Path) -> dict[str, set[str]]:
    """The wire props the SDK's builders write, by the wire name of the kind they build.

    A type builds the kind named by its `AnyElement(kind:)`; its props are those its body and
    its extensions write, so two types building one kind merge.
    """
    types: dict[str, set[str]] = {}
    built: dict[str, set[str]] = {}
    for path in kind_files(sdk):
        text = path.read_text(encoding="utf-8")
        declarations = list(DECL_RE.finditer(text))
        for index, declaration in enumerate(declarations):
            end = declarations[index + 1].start() if index + 1 < len(declarations) else len(text)
            body = text[declaration.start() : end]
            name = declaration.group(1)
            props = types.setdefault(name, set())
            for call in CALL_RE.finditer(body):
                props.add("attrs" if call.group(1) == "setAttribute" else call.group(2))
            props.update(ASSIGN_RE.findall(body))
            for kind in KIND_RE.finditer(body):
                built.setdefault(name, set()).add(kind.group(1) or kind.group(2))
    written: dict[str, set[str]] = {}
    for name, kinds_built in built.items():
        for wire in kinds_built:
            written.setdefault(wire, set()).update(types[name])
    return written


def left_out(path: Path) -> dict[str, set[str]]:
    """The props each kind's entry of the test's `leftOut` table names."""
    text = path.read_text(encoding="utf-8")
    start = text.index("private let leftOut")
    block = text[start : text.index("\n]\n", start)]
    named: dict[str, set[str]] = {}
    wire = ""
    for line in block.splitlines()[1:]:
        kind = re.match(r'^  "(\w+)": \[(.*)$', line)
        if kind:
            wire, line = kind.group(1), kind.group(2)
            named.setdefault(wire, set())
        if wire:
            named[wire].update(match.group(1) for match in KEY_RE.finditer(line))
    return named


def held_common(coverage: Path, support: Path) -> set[str]:
    """The common props the samples set on every kind that `CommonProps` holds.

    They are the names of the test's `everyKindTakes` that `commonPropsTable` has a row
    for; a page lists them with no builder writing them and no `leftOut` entry.
    """
    takes = TAKES_RE.search(coverage.read_text(encoding="utf-8"))
    text = support.read_text(encoding="utf-8")
    if not takes or "let commonPropsTable" not in text:
        return set()
    start = text.index("let commonPropsTable")
    table = text[start : text.index("\n]\n", start)]
    return set(re.findall(r'"(\w+)"', takes.group(1))) & set(TABLE_PROP_RE.findall(table))


def omitted_kinds(path: Path) -> list[str]:
    """The wire names the list of omitted kinds holds, in its order; `#` starts a comment."""
    lines = (line.strip() for line in path.read_text(encoding="utf-8").splitlines())
    return [line for line in lines if line and not line.startswith("#")]


def differences(
    pages: dict[tuple[str, ...], list[str]],
    written: dict[str, set[str]],
    named: dict[str, set[str]],
    held: set[str],
    omitted: list[str],
) -> list[str]:
    """One line for each SDK kind with neither a page nor a line in the omitted list, for
    each way that list is wrong, and for each kind with a prop the SDK writes and its page
    lacks, or the reverse. `pages` holds each page's props by the kinds it records; a prop
    of a page with several kinds may belong to any of them."""
    paged = {wire for page in pages for wire in page}
    lines = []
    if omitted != sorted(set(omitted)):
        lines.append("omitted-kinds.txt: not in alphabetical order, each kind once")
    lines += [
        f"{wire}: the SDK builds the kind; it has no kind page, "
        "and `omitted-kinds.txt` does not list it"
        for wire in sorted(set(written) - paged - set(omitted))
    ]
    lines += [
        f"{wire}: `omitted-kinds.txt` lists it; it has a kind page"
        for wire in sorted(set(omitted) & paged)
    ]
    lines += [
        f"{wire}: `omitted-kinds.txt` lists it; the SDK does not build it"
        for wire in sorted(set(omitted) - set(written))
    ]
    for page, listed in sorted(pages.items()):
        unwritten = set(listed) - held
        for wire in page:
            sdk = written.get(wire, set())
            unwritten -= sdk | named.get(wire, set())
            lacking = sorted(sdk - set(listed))
            if lacking:
                lines.append(
                    f"{wire}: the SDK writes {', '.join(lacking)}; the page does not list it"
                )
        if unwritten:
            lines.append(
                f"{', '.join(page)}: the page lists {', '.join(sorted(unwritten))}; the SDK does not write it "
                "and `leftOut` does not name it"
            )
    return lines


def load_pages(directory: Path) -> dict[tuple[str, ...], list[str]]:
    pages: dict[tuple[str, ...], list[str]] = {}
    for path in sorted(directory.glob("*.md")):
        fields = kinds.parse_frontmatter(path.read_text(encoding="utf-8"))
        props = fields.get("props")
        if isinstance(props, list):
            pages[tuple(kinds.wires(fields))] = props
    return pages


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--sdk", required=True, type=Path, help="a swift-tern-sdk checkout")
    parser.add_argument("--check", action="store_true", help="exit 1 when anything differs")
    arguments = parser.parse_args(argv)
    if not kind_files(arguments.sdk):
        print(
            f"--sdk: no Sources/TernSDK/Kinds/*.swift under {arguments.sdk}", file=sys.stderr
        )
        return 2
    found = differences(
        load_pages(kinds.KINDS),
        sdk_props(arguments.sdk),
        left_out(LEFT_OUT),
        held_common(LEFT_OUT, SUPPORT),
        omitted_kinds(OMITTED),
    )
    for line in found:
        print(line)
    if not found:
        print("kind_props: the pages list every prop the SDK writes")
    return 1 if found and arguments.check else 0


if __name__ == "__main__":
    sys.exit(main())
