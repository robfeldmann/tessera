#!/usr/bin/env python3
"""Check that the docs workspace is in `iwe normalize` form, and normalize named pages.

With no arguments it validates the schemas, compares the workspace with an unscoped
`iwe normalize` of a copy, and validates local links, without rewriting anything.
`--fix PATH...` writes the pages at those paths in the form that comparison expects: it
normalizes a copy of the workspace and copies back only the named pages, so no other file
changes and the check is satisfied by construction (a scoped `iwe normalize -k` leaves
frontmatter as written, which the unscoped form rewrites). An unscoped fix is refused:
normalizing the whole workspace is the dedicated formatting commit's job.
"""

from __future__ import annotations

import argparse
import contextlib
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unicodedata
from collections.abc import Iterator
from pathlib import Path
from urllib.parse import unquote, urlsplit

LINK_RE = re.compile(r"!?(?:\[[^\]]*\])\(([^)]+)\)")
HEADING_RE = re.compile(r"^#{1,6}\s+(.+?)\s*#*\s*$")
FENCE_RE = re.compile(r"^[ \t]*(`{3,}|~{3,})")
BACKTICKS_RE = re.compile(r"`+")
BLANK_LINE_RE = re.compile(r"\n[ \t]*\n")


def blank(text: str) -> str:
    return re.sub(r"[^\n]", " ", text)


def mask_code(text: str) -> str:
    """Blank fenced blocks and code spans, keeping every line and column in place.

    Markdown inside code is literal, so it must not count as a link or a heading.
    """
    lines = text.splitlines(keepends=True)
    fence: str | None = None
    for index, line in enumerate(lines):
        match = FENCE_RE.match(line)
        if fence is None:
            if match:
                fence = match.group(1)
                lines[index] = blank(line)
            continue
        lines[index] = blank(line)
        if (
            match
            and match.group(1)[0] == fence[0]
            and len(match.group(1)) >= len(fence)
            and not line[match.end() :].strip()
        ):
            fence = None
    text = "".join(lines)

    # A code span opens with a run of N backticks and closes at the next run of
    # exactly N within the same paragraph; an unmatched run is literal text.
    result: list[str] = []
    position = 0
    while opener := BACKTICKS_RE.search(text, position):
        paragraph_end = BLANK_LINE_RE.search(text, opener.end())
        limit = paragraph_end.start() if paragraph_end else len(text)
        closer = next(
            (
                run
                for run in BACKTICKS_RE.finditer(text, opener.end(), limit)
                if len(run.group()) == len(opener.group())
            ),
            None,
        )
        if closer is None:
            result.append(text[position : opener.end()])
            position = opener.end()
            continue
        result.append(text[position : opener.start()])
        result.append(blank(text[opener.start() : closer.end()]))
        position = closer.end()
    result.append(text[position:])
    return "".join(result)


def run_iwe(*args: str, cwd: Path) -> None:
    result = subprocess.run(["iwe", *args], cwd=cwd, check=False)
    if result.returncode:
        raise RuntimeError(f"iwe {' '.join(args)} failed with exit {result.returncode}")


@contextlib.contextmanager
def normalized_workspace(docs: Path) -> Iterator[Path]:
    """A copy of `docs` after an unscoped `iwe normalize`, removed on exit."""
    with tempfile.TemporaryDirectory(prefix="iwe-normalize-") as temporary:
        copy = Path(temporary) / "docs"
        shutil.copytree(docs, copy, symlinks=True)
        run_iwe("normalize", cwd=copy)
        yield copy


def normalized_copy(docs: Path) -> list[str]:
    """The files an unscoped `iwe normalize` would change, add, or remove."""
    with normalized_workspace(docs) as copy:
        differences: list[str] = []
        for candidate in sorted(copy.rglob("*")):
            relative = candidate.relative_to(copy)
            original = docs / relative
            if candidate.is_dir():
                continue
            if not original.exists() or candidate.read_bytes() != original.read_bytes():
                differences.append(relative.as_posix())
        for original in sorted(docs.rglob("*")):
            relative = original.relative_to(docs)
            if original.is_dir():
                continue
            if not (copy / relative).exists():
                differences.append(relative.as_posix())
        return sorted(set(differences))


def heading_slug(value: str, masked: str) -> str:
    """GitHub's slug (github-slugger, which rumdl's MD051 follows): lowercase, keep
    letters, marks, numbers, connector punctuation (`_`) and `-`, drop the rest, and turn
    each space into its own hyphen without collapsing runs.

    `masked` is `value` with its code blanked: HTML tags are dropped from the heading,
    but `<…>` inside a code span is text."""
    for tag in reversed(list(re.finditer(r"<[^>]+>", masked))):
        value = value[: tag.start()] + value[tag.end() :]
    value = re.sub(r"[`*~]", "", value)
    kept = (
        character
        for character in value.strip().lower()
        if character in " -"
        or unicodedata.category(character)[0] in "LMN"
        or unicodedata.category(character) == "Pc"
    )
    return "".join(kept).replace(" ", "-")


def anchors(path: Path) -> set[str]:
    result: set[str] = set()
    counts: dict[str, int] = {}
    text = path.read_text(encoding="utf-8")
    # Masking finds the real heading lines; the slug keeps a heading's code spans.
    for line, masked in zip(text.split("\n"), mask_code(text).split("\n")):
        if not HEADING_RE.match(masked):
            continue
        match = HEADING_RE.match(line)
        assert match
        slug = heading_slug(match.group(1), masked[match.start(1) : match.end(1)])
        suffix = counts.get(slug, 0)
        counts[slug] = suffix + 1
        result.add(slug if suffix == 0 else f"{slug}-{suffix}")
    return result


def exists_exactly(root: Path, target: Path) -> bool:
    """Whether `target` (inside `root`) exists with the case of every part as written,
    since the filesystem may ignore case and GitHub does not."""
    current = root
    for part in target.relative_to(root).parts:
        if part not in os.listdir(current):
            return False
        current = current / part
    return True


def validate_links(root: Path, docs: Path) -> list[str]:
    """Check every link in `docs` against the repository: the target must exist inside
    `root` (a file or a directory, with its case exact), and a `.md` target must have the
    anchor the link names."""
    errors: list[str] = []
    resolved_root = root.resolve()
    for source in sorted(docs.rglob("*.md")):
        name = source.relative_to(root).as_posix()
        text = mask_code(source.read_text(encoding="utf-8"))
        for match in LINK_RE.finditer(text):
            destination = match.group(1).strip()
            if destination.startswith("<") and ">" in destination:
                destination = destination[1 : destination.index(">")]
            else:
                destination = destination.split(maxsplit=1)[0]
            parsed = urlsplit(destination)
            if parsed.scheme or parsed.netloc or destination.startswith("#"):
                continue
            target = Path(
                os.path.normpath(source.resolve().parent / unquote(parsed.path))
            )
            try:
                target.relative_to(resolved_root)
            except ValueError:
                errors.append(f"{name}: link escapes the repository: {destination}")
                continue
            if not exists_exactly(resolved_root, target):
                errors.append(f"{name}: missing link target: {destination}")
                continue
            if (
                parsed.fragment
                and target.is_file()
                and target.suffix.lower() == ".md"
                and parsed.fragment not in anchors(target)
            ):
                errors.append(f"{name}: missing link anchor: {destination}")
    return errors


def page_keys(root: Path, docs: Path, paths: list[str]) -> list[str]:
    """Map paths to the `iwe` keys of the pages among them.

    A key is a page's path under `docs/` without `.md`. Other files in the workspace
    (schemas, `.iwe/config.toml`) are not pages and have nothing to normalize.
    """
    resolved_docs = docs.resolve()
    keys: list[str] = []
    for path in paths:
        candidate = Path(path)
        resolved = (candidate if candidate.is_absolute() else Path.cwd() / candidate).resolve()
        try:
            relative = resolved.relative_to(resolved_docs)
        except ValueError:
            raise ValueError(f"{path}: not inside {docs.relative_to(root)}/") from None
        if relative.suffix.lower() == ".md":
            keys.append(relative.with_suffix("").as_posix())
    return sorted(set(keys))


def fix(root: Path, docs: Path, paths: list[str]) -> int:
    keys = page_keys(root, docs, paths)
    if not keys:
        return 0
    with normalized_workspace(docs) as copy:
        for key in keys:
            relative = Path(f"{key}.md")
            if not (docs / relative).is_file():
                raise RuntimeError(f"{relative.as_posix()}: no such page")
            normalized = copy / relative
            if not normalized.is_file():
                raise RuntimeError(f"{relative.as_posix()}: iwe normalize dropped the page")
            content = normalized.read_bytes()
            if content != (docs / relative).read_bytes():
                (docs / relative).write_bytes(content)
                print(f"normalized {(docs / relative).relative_to(root).as_posix()}")
    return 0


def check(root: Path, docs: Path) -> int:
    run_iwe("schema", "validate", cwd=docs)
    differences = normalized_copy(docs)
    if differences:
        print("IWE normalization would change:", file=sys.stderr)
        for difference in differences:
            print(f"  {difference}", file=sys.stderr)
        print(
            "Normalize a page you changed with `scripts/check-iwe.py --fix docs/<page>.md`; "
            "only the formatting commit normalizes the whole workspace.",
            file=sys.stderr,
        )
        return 1
    errors = validate_links(root, docs)
    if errors:
        print("IWE local-link validation failed:", file=sys.stderr)
        for error in errors:
            print(f"  {error}", file=sys.stderr)
        return 1
    print("IWE schema, normalization, and local-link validation passed")
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument(
        "--fix",
        nargs="*",
        metavar="PATH",
        help="normalize only the pages at these paths (`iwe normalize -k`); never the whole workspace",
    )
    arguments = parser.parse_args(argv)
    if arguments.fix is not None and not arguments.fix:
        parser.error("--fix needs the paths of the pages to normalize; an unscoped normalize is refused")
    root = Path(__file__).resolve().parent.parent
    docs = root / "docs"
    if not docs.is_dir():
        print(f"IWE workspace is missing: {docs}", file=sys.stderr)
        return 1
    try:
        if arguments.fix is not None:
            return fix(root, docs, arguments.fix)
        return check(root, docs)
    except (OSError, RuntimeError, ValueError) as error:
        print(error, file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
