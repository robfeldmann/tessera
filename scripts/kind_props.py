#!/usr/bin/env python3
"""Compare the kind pages' `props:` with the props the swift-tern-sdk's builders write.

Run it by hand when the SDK pin moves, against a checkout of the SDK:

    python3 scripts/kind_props.py --sdk ../swift-tern-sdk [--check]

It reads `Sources/TernSDK/Kinds/*.swift`. Each kind's builder type (the page's `swift:`
name) writes a prop wherever its body, or an extension of it, calls `set("x", …)`,
`setting("x", …)` or `setAttribute(…)` (the wire prop `attrs`), or assigns `props["x"]`.
Calls on a value record's `fields` and the common modifiers outside `Kinds/` are not
kind props.

For each kind it prints the props the SDK writes that the page's `props:` lacks, and the
props the page lists that the SDK does not write and the `leftOut` table of the
`Prop coverage` test does not name: those are the props that come from the reference's
sample data, which stay by hand. With `--check` it exits 1 when it printed anything.
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import kinds  # noqa: E402

LEFT_OUT = kinds.ROOT / "Tests/TesseraWidgetsTests/Kinds/PropCoverageTests.swift"

DECL_RE = re.compile(
    r"^(?:public |private |internal |fileprivate )*"
    r"(?:struct|extension|enum|protocol|final class|class) (\w+)",
    re.MULTILINE,
)
CALL_RE = re.compile(r'(?<!fields\.)\b(set|setting|setAttribute)\(\s*"([\w.\-]+)"')
ASSIGN_RE = re.compile(r'\bprops\["(\w+)"\]\s*=(?!=)')

# Kinds whose page names a Swift type the SDK builds with others: a spacer is the SDK's
# `Spacer`, and an `El` is built by `El` and its `input` form `ElInput`.
BUILDERS = {"SpacerView": ["Spacer"], "El": ["El", "ElInput"]}


def sdk_props(sdk: Path) -> dict[str, set[str]]:
    """The wire props each type of the SDK's kind builders writes."""
    written: dict[str, set[str]] = {}
    for path in sorted((sdk / "Sources/TernSDK/Kinds").glob("*.swift")):
        text = path.read_text(encoding="utf-8")
        declarations = list(DECL_RE.finditer(text))
        for index, declaration in enumerate(declarations):
            end = declarations[index + 1].start() if index + 1 < len(declarations) else len(text)
            body = text[declaration.start() : end]
            props = written.setdefault(declaration.group(1), set())
            for call in CALL_RE.finditer(body):
                props.add("attrs" if call.group(1) == "setAttribute" else call.group(2))
            props.update(ASSIGN_RE.findall(body))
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
        prop = re.match(r'^\s*"(\w+)": "', line)
        if prop and wire:
            named[wire].add(prop.group(1))
    return named


def differences(
    pages: dict[str, tuple[str, list[str]]],
    written: dict[str, set[str]],
    named: dict[str, set[str]],
) -> list[str]:
    """One line for each kind with a prop the SDK writes and its page lacks, or the reverse."""
    lines: list[str] = []
    for wire, (swift, listed) in sorted(pages.items()):
        sdk: set[str] = set()
        for name in BUILDERS.get(swift, [swift]):
            sdk |= written.get(name, set())
        lacking = sorted(sdk - set(listed))
        unwritten = sorted(set(listed) - sdk - named.get(wire, set()))
        if lacking:
            lines.append(f"{wire}: the SDK writes {', '.join(lacking)}; the page does not list it")
        if unwritten:
            lines.append(
                f"{wire}: the page lists {', '.join(unwritten)}; the SDK does not write it "
                "and `leftOut` does not name it"
            )
    return lines


def load_pages(directory: Path) -> dict[str, tuple[str, list[str]]]:
    pages: dict[str, tuple[str, list[str]]] = {}
    for path in sorted(directory.glob("*.md")):
        fields = kinds.parse_frontmatter(path.read_text(encoding="utf-8"))
        props = fields.get("props")
        swift = fields.get("swift")
        if isinstance(props, list) and isinstance(swift, str):
            pages[path.stem] = (swift, props)
    return pages


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--sdk", required=True, type=Path, help="a swift-tern-sdk checkout")
    parser.add_argument("--check", action="store_true", help="exit 1 when anything differs")
    arguments = parser.parse_args(argv)
    found = differences(
        load_pages(kinds.KINDS), sdk_props(arguments.sdk), left_out(LEFT_OUT)
    )
    for line in found:
        print(line)
    if not found:
        print("kind_props: the pages list every prop the SDK writes")
    return 1 if found and arguments.check else 0


if __name__ == "__main__":
    sys.exit(main())
