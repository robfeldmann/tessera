#!/usr/bin/env python3
r"""Find words the library draws that a program cannot replace.

Every word a view of Sources/TesseraCore or Sources/TesseraWidgets draws comes from
`Wording`, which a program sets in its own language. A word written into a view stays
English whatever the program sets, so this check reads the string literals of those
sources and fails for one that reads as words:

- one with a capitalised word (`"Running"`) or two words in a row (`"more lines"`)
- one with a word beside a value (`"\(count) selected"`)
- any word given to `label:`, or alone to `Button`, `Text` or `TextSpan`

It cannot see a lone lower-case word given to something else, because a name on the wire
looks the same. `WordingTests` in the examples draws every state of the
catalogue with each word replaced and finds the ones left.

Not read: comments, messages of a failed `precondition` and the like, the label of a key
that no legend lists (`isListed: false`), and what EXCEPTIONS holds, each with its reason.

Usage: words.py      print each finding and exit 1 when there is one
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCES = ("Sources/TesseraCore", "Sources/TesseraWidgets")

# The literals that read as words and are none a program could want to replace: a file with
# the reason, and the literals it is for, or None for every one in the file.
EXCEPTIONS: dict[str, tuple[str, set[str] | None]] = {
    "Sources/TesseraCore/Description/DescribedEvent.swift": (
        "errors for the sender of an event",
        None,
    ),
    "Sources/TesseraCore/Description/DescribedNode.swift": (
        "a view's type name, as the harness lists it",
        {"Text"},
    ),
    "Sources/TesseraCore/Environment/Wording+Groups.swift": ("the English words", None),
    "Sources/TesseraCore/Runtime/ViewGraph.swift": (
        "the graph's diagnostics",
        {
            r"clip=\(…) dirty=[layout:\(…),render:\(…)] ",
            r"equatableSkips=\(…) leaves=\(…) ",
            r"focus order=\(…) ",
            r"layer owner=\(…) policy=\(…) ",
            r"measured=\(…) frame=\(…) ",
            r"measurements=\(…) placements=\(…) ",
            r"requirements requested=\(…) effective=unavailable",
            r"statistics created=\(…) destroyed=\(…) ",
            r"updated=\(…) bodies=\(…) ",
            r"\(…)\(…) \(…) proposal=\(…) ",
        },
    ),
    "Sources/TesseraWidgets/Data/TableDrawing.swift": (
        "a key's id, which its cap spells as the wording does",
        {"esc"},
    ),
    "Sources/TesseraWidgets/Input/CalendarDay.swift": (
        "the names of months and days, which no wording holds",
        None,
    ),
    "Sources/TesseraWidgets/Shared/KindPage.swift": ("the design pages' names", None),
    "Sources/TesseraWidgets/Shared/TextEditKeys.swift": (
        "keys no legend lists; the listed ones read `label(in:)`",
        None,
    ),
    "Sources/TesseraWidgets/Text/Documents/DiffPatch.swift": ("git's patch format", None),
    "Sources/TesseraWidgets/Text/Documents/MarkdownEntities.swift": (
        "HTML's entity names",
        None,
    ),
}

# Calls whose strings a developer reads, never the program's user.
DEVELOPER_CALLS = {
    "assert",
    "assertionFailure",
    "available",
    "fatalError",
    "precondition",
    "preconditionFailure",
}

# Stands in the text of a literal for an interpolation.
VALUE = "\N{OBJECT REPLACEMENT CHARACTER}"
WORDS_RE = re.compile(
    r"\b[A-Z][a-z]+\b|\b[a-z]{2,} [a-z]{2,}\b"
    rf"|{VALUE} [a-z]{{2,}}\b|\b[a-z]{{2,}} {VALUE}"
)
CALL_RE = re.compile(r"([A-Za-z_][A-Za-z0-9_]*)\s*$")
DRAWN_RE = re.compile(r"\b(?:Button|Text|TextSpan)\(\s*$")
LABEL_RE = re.compile(r"\blabel:\s*(?:[^\s,()]+\s*\?\s*)?$")


def literals(source: str):
    """Each string literal of `source` as (offset, text, enclosing), each
    interpolation as VALUE and each escape as a space. `enclosing` is a list of (name, offset of the open parenthesis)."""
    found = []
    stack: list[tuple[str, int]] = []

    def string(at: int) -> int:
        """Reads the literal at `at`, and the ones in its interpolations; returns its end."""
        start = at
        hashes = 0
        while source[at] == "#":
            hashes += 1
            at += 1
        quote = '"""' if source.startswith('"""', at) else '"'
        close = quote + "#" * hashes
        escape = "\\" + "#" * hashes
        at += len(quote)
        text = []
        while at < len(source) and not source.startswith(close, at):
            if source.startswith(escape + "(", at):
                at = code(at + len(escape) + 1, nested=True)
                text.append(VALUE)
            elif source.startswith(escape, at):
                at += len(escape) + 1
                text.append(" ")
            else:
                text.append(source[at])
                at += 1
        at += len(close)
        found.append((start, "".join(text), list(stack)))
        return at

    def code(at: int, nested: bool = False) -> int:
        """Reads code from `at`; a nested run ends after the parenthesis that closes it."""
        depth = len(stack)
        while at < len(source):
            if source.startswith("//", at):
                end = source.find("\n", at)
                at = len(source) if end < 0 else end
            elif source.startswith("/*", at):
                end = source.find("*/", at)
                at = len(source) if end < 0 else end + 2
            elif re.compile(r'#*"').match(source, at):
                at = string(at)
            elif source[at] == "(":
                name = CALL_RE.search(source, max(0, at - 80), at)
                stack.append((name[1] if name else "", at))
                at += 1
            elif source[at] == ")":
                if nested and len(stack) == depth:
                    return at + 1
                if stack:
                    stack.pop()
                at += 1
            else:
                at += 1
        return at

    code(0)
    return found


def closing(source: str, at: int) -> int:
    """The offset after the parenthesis that closes the one at `at`."""
    depth = 0
    for offset in range(at, len(source)):
        depth += {"(": 1, ")": -1}.get(source[offset], 0)
        if depth == 0:
            return offset + 1
    return len(source)


def findings(source: str) -> list[tuple[int, str]]:
    """The line and the text of each literal of `source` that reads as words."""
    found = []
    for start, text, enclosing in literals(source):
        if any(name in DEVELOPER_CALLS for name, _ in enclosing):
            continue
        before = source[max(0, start - 200) : start]
        is_word = (
            WORDS_RE.search(text)
            or LABEL_RE.search(before) and re.search("[A-Za-z]{2,}", text)
            or DRAWN_RE.search(before) and re.fullmatch("[A-Za-z]{2,}", text)
        )
        if not is_word:
            continue
        if enclosing:
            opened = enclosing[-1][1]
            if re.search(r"\bisListed:\s*false\b", source[opened : closing(source, opened)]):
                continue
        found.append((source.count("\n", 0, start) + 1, text.replace(VALUE, r"\(…)")))
    return sorted(found)


def main() -> int:
    failed = False
    for folder in SOURCES:
        for path in sorted((ROOT / folder).rglob("*.swift")):
            name = path.relative_to(ROOT).as_posix()
            allowed = EXCEPTIONS.get(name, ("", set()))[1]
            if allowed is None:
                continue
            for line, text in findings(path.read_text(encoding="utf-8")):
                if text in allowed:
                    continue
                failed = True
                print(f'{name}:{line}: "{text}" is not in `Wording`', file=sys.stderr)
    if failed:
        print(
            "A program cannot replace a word written into a view. Add it to a group of"
            " `Wording`, or, if nobody reads it on the screen, to EXCEPTIONS in"
            " scripts/words.py.",
            file=sys.stderr,
        )
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
