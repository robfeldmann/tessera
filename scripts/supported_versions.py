#!/usr/bin/env python3
"""Check that everything naming a toolchain or system version agrees with one file.

scripts/config/supported-versions.json names the newest and the older version of Swift,
Xcode, macOS, Ubuntu, Windows Server, and Windows 11, with the GitHub runner labels and VM
images that have them; `baseline` says which of the two sets `.swift-version`, the local
gate, and the required checks use. A system with `"tested": false` has no check yet.

The places that keep their own copy are compared with the file, and every tracked file
outside the dated records is scanned for a version that is not supported. A mention that is
right as it stands goes in ALLOWED with its reason.

Usage: supported_versions.py --check    exit 1 and list every disagreement
"""

from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
from collections.abc import Iterable, Iterator
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
VERSIONS = "scripts/config/supported-versions.json"
SWIFT_SDKS = "scripts/config/swift-sdks.json"

# Dated records, lock files, fixtures, and scenario goldens name whatever was true or made
# up for them. The SDK table may hold more releases than are supported, so only its entries are checked.
UNSCANNED = re.compile(
    r"docs/(plans|research|spec|log)\b|spikes/|scripts/test_[^/]*\.py$|Examples/Scenarios/"
    r"|(.*/)?[^/]*(CHANGELOG|changelog)[^/]*$|.*\.(resolved|lock)$|(.*/)?package-lock\.json$"
    rf"|({VERSIONS}|{SWIFT_SDKS}|scripts/supported_versions\.py)$"
)


@dataclass(frozen=True)
class Allowed:
    path: str
    mention: str
    reason: str


ALLOWED = (
    Allowed(
        "Examples/Sources/DemoSupport/DashboardData.swift",
        "Swift 6.2",
        "made-up dashboard data",
    ),
    Allowed(
        "Sources/TesseraTerminalIO/PlatformIOError.swift",
        "Windows 10",
        "the oldest console that works at run time, not a tested system",
    ),
    Allowed(
        "Sources/TesseraTerminalIO/TesseraTerminalIO.docc/Articles/Managing-Terminal-Modes.md",
        "Windows 10",
        "the oldest console that works at run time, not a tested system",
    ),
    Allowed(
        "docs/architecture/api-deprecation.md",
        "Xcode 26.4",
        "the release that added trait settings to projects",
    ),
    Allowed(
        "docs/architecture/api-deprecation.md",
        "swift-tools-version: 6.1",
        "the release that added package traits",
    ),
    Allowed(
        "docs/architecture/toolchain-lanes.md",
        "6.3.2",
        "why the baseline was chosen",
    ),
    Allowed(
        "docs/architecture/toolchain-lanes.md",
        "Xcode 27.1",
        "why the baseline was chosen",
    ),
)

SWIFT_MENTIONS = (
    re.compile(
        r"(?<![@\w.-])swift(?:lang)?"
        r"(?:[ -]|\.org (?:Swift )?|-version:\s*\"?| version )(6\.\d+(?:\.\d+)?)",
        re.IGNORECASE,
    ),
    re.compile(r"(?:SWIFT_VERSION=|SwiftVersion )(6\.\d+(?:\.\d+)?)"),
)
# A patch release without "Swift" before it counts only on a line about the toolchain,
# because other tools have 6.x releases too.
BARE_SWIFT = re.compile(r"(?<![\w./@-])(6\.\d+\.\d+)(?![\w-]|\.\d)")
TOOLCHAIN_LINE = re.compile(r"swift|baseline|toolchain|lane", re.IGNORECASE)
XCODE = re.compile(r"xcode(?:[ _-]|:\s*\"?|\s*\|\|\s*')(\d\d(?:\.\d+){0,2})", re.IGNORECASE)
MACOS = re.compile(r"mac[Oo][Ss](?:[ -]|\(\.v)(\d\d(?:\.\d+){0,2})")
UBUNTU = re.compile(r"[Uu]buntu[ -](\d\d\.\d\d)")
WINDOWS = re.compile(r"(?:Windows(?: Server)?[ -]?|windows-)(\d{4}|\d{1,2})(?![\dHh]|\.\d)")
WINDOWS_RELEASE = re.compile(r"\b(\d\dH\d)\b")
VM_IMAGE = re.compile(r"ghcr\.io/cirruslabs/macos-[\w-]+-vanilla:[\d.]*\d")
# A file without any of these has nothing to compare.
RELEVANT = re.compile(r"6\.\d|[Xx]code|mac[Oo][Ss]|[Uu]buntu|[Ww]indows|\bos:|runs-on")

# The floor is what a user of the package needs: the older set's Swift and macOS.
TOOLS_VERSION = re.compile(r"swift-tools-version:\s*(\d+\.\d+)")
SWIFT_FLOOR = re.compile(r"(?:Swift (?=[\d.]+ or later)|badge/Swift-)(\d+\.\d+)")
MACOS_FLOOR = re.compile(r"(?:macOS (?=\d+ or later)|\.macOS\(\.v)(\d+)")

BASELINE_PHRASE = re.compile(
    r"baseline(?: toolchain)?(?: on \w+)? is (Swift|Xcode) (\d+(?:\.\d+)+)", re.IGNORECASE
)
ACTION_XCODE = re.compile(
    r"^  xcode:\n(?:    .*\n|      .*\n)*?    default: \"([\d.]+)\"", re.MULTILINE
)
FALLBACK_XCODE = re.compile(r"xcode \|\| '([\d.]+)'")
RUNNER = re.compile(r"^\s*(?:- )?(?:runs-on|os|runner):\s*([A-Za-z][\w.-]*)\s*(?:#.*)?$")
LIMA_IMAGE = re.compile(r"/release-(\d+)/ubuntu-(\d\d\.\d\d)-server")
VM_TASK_MAJORS = re.compile(r"^#USAGE choices((?: \"\d+\")+)\s*$")


@dataclass(frozen=True)
class Finding:
    path: str
    line: int
    says: str
    should: str

    def __str__(self) -> str:
        return f"{self.path}:{self.line}: says `{self.says}`, should say `{self.should}`"


class Versions:
    def __init__(self, data: dict) -> None:
        self.sets = (data["newest"], data["older"])
        self.baseline = data[data["baseline"]]
        self.floor = data["older"]
        self.other_runners = tuple(data.get("otherRunners", {}))

    def supported(self, system: str) -> list[str]:
        return [entries[system]["version"] for entries in self.sets]

    def values(self, key: str) -> list[str]:
        """Every value of `key` among the systems of both sets."""
        found: list[str] = []
        for entries in self.sets:
            for entry in entries.values():
                value = entry.get(key, [])
                found += value if isinstance(value, list) else [value]
        return found


def covers(version: str, mention: str) -> bool:
    """Whether `mention` names `version`, in full or by its leading components."""
    return version == mention or version.startswith(f"{mention}.")


def replacement(mention: str, supported: list[str], shared: int) -> str:
    """The supported version that replaces `mention`: the one that shares its first
    `shared` components, or either of them."""
    lead = mention.split(".")[:shared]
    close = [version for version in supported if version.split(".")[:shared] == lead]
    return " or ".join(close or supported)


def swapped(match: re.Match[str], value: str, group: int = 1) -> str:
    """The matched text with its version replaced by `value`."""
    start, end = (position - match.start() for position in match.span(group))
    return match[0][:start] + value + match[0][end:]


def mentions(versions: Versions, line: str) -> Iterator[tuple[re.Match[str], str]]:
    """Each version on `line` that is not supported, with what to say instead."""
    swift = versions.supported("swift")
    patterns = list(SWIFT_MENTIONS)
    if TOOLCHAIN_LINE.search(line):
        patterns.append(BARE_SWIFT)
    checks = [(pattern, swift, 2) for pattern in patterns]
    checks += [
        (XCODE, versions.supported("xcode"), 1),
        (MACOS, versions.supported("macos"), 1),
        (UBUNTU, versions.supported("ubuntu"), 1),
        (WINDOWS, [*versions.supported("windowsServer"), "11"], 1),
    ]
    if "indows" in line:
        checks.append((WINDOWS_RELEASE, versions.supported("windows11"), 1))
    for pattern, supported, shared in checks:
        for match in pattern.finditer(line):
            # xcodes installs 26.6 as Xcode-26.6.0.app.
            mention = match[1].removesuffix(".0") if pattern is XCODE else match[1]
            if not any(covers(version, mention) for version in supported):
                yield match, swapped(match, replacement(mention, supported, shared))
    images = versions.values("vmImage")
    for match in VM_IMAGE.finditer(line):
        if match[0] not in images:
            yield match, " or ".join(image for image in images if "/" in image)


def floors(versions: Versions, line: str) -> Iterator[tuple[re.Match[str], str]]:
    swift = ".".join(versions.floor["swift"]["version"].split(".")[:2])
    macos = versions.floor["macos"]["version"].split(".")[0]
    for pattern, floor in (
        (TOOLS_VERSION, swift),
        (SWIFT_FLOOR, swift),
        (MACOS_FLOOR, macos),
    ):
        for match in pattern.finditer(line):
            if match[1] != floor:
                yield match, swapped(match, floor)


def baselines(versions: Versions, line: str) -> Iterator[tuple[re.Match[str], str]]:
    """Text that calls a version the baseline when it is not."""
    swift = versions.baseline["swift"]["version"]
    xcode = versions.baseline["xcode"]["version"]
    for match in BASELINE_PHRASE.finditer(line):
        expected = swift if match[1].lower() == "swift" else xcode
        if match[2] != expected:
            yield match, swapped(match, expected, 2)
    for match in FALLBACK_XCODE.finditer(line):
        if match[1] != xcode:
            yield match, swapped(match, xcode)
    if not line.startswith("| Baseline "):
        return
    for pattern, expected in [(p, swift) for p in SWIFT_MENTIONS] + [(XCODE, xcode)]:
        for match in pattern.finditer(line):
            if not covers(expected, match[1]):
                yield match, swapped(match, expected)


def place(versions: Versions, path: str, line: str) -> Iterator[tuple[int, str, str]]:
    """What a file that keeps its own copy says on `line`: where that ends, the text, and
    what it should say."""
    if path == ".swift-version":
        swift = versions.baseline["swift"]["version"]
        if line.strip() != swift:
            yield len(line), line.strip(), swift
    elif path == "mise.toml" and line.startswith("DEVELOPER_DIR"):
        xcode = versions.baseline["xcode"]["version"]
        for match in XCODE.finditer(line):
            if match[1].removesuffix(".0") != xcode:
                yield match.end(), match[0], swapped(match, xcode)
    elif path.startswith(".github/workflows/") and (match := RUNNER.match(line)):
        runners = [*versions.values("runners"), *versions.other_runners]
        if match[1] not in runners:
            family = match[1].split("-")[0]
            close = [runner for runner in runners if runner.startswith(f"{family}-")]
            yield match.end(1), match[1], " or ".join(close or runners)
    elif path.startswith("scripts/config/lima/") and (match := LIMA_IMAGE.search(line)):
        images = {
            entries["ubuntu"]["version"]: entries["ubuntu"].get("vmImage")
            for entries in versions.sets
        }
        if images.get(match[2]) != f"release-{match[1]}":
            expected = " or ".join(
                f"/{image}/ubuntu-{version}-server"
                for version, image in images.items()
                if image
            )
            yield match.end(), match[0], expected
    elif path.startswith("mise-tasks/vm/") and (match := VM_TASK_MAJORS.match(line)):
        majors = sorted(v.split(".")[0] for v in versions.supported("macos"))
        if sorted(re.findall(r"\d+", match[1])) != majors:
            choices = " ".join(f'"{major}"' for major in majors)
            yield len(line), line.strip(), f"#USAGE choices {choices}"


def check_text(versions: Versions, path: str, text: str) -> Iterator[Finding]:
    if path == SWIFT_SDKS:
        entries = json.loads(text)
        for swift in versions.supported("swift"):
            if swift not in entries:
                yield Finding(
                    path, 1, f"no entry for Swift {swift}", f"an entry for {swift}"
                )
        return
    if path == ".github/actions/setup-swift/action.yml":
        xcode = versions.baseline["xcode"]["version"]
        match = ACTION_XCODE.search(text)
        if match is None:
            yield Finding(path, 1, "no default for the xcode input", xcode)
        elif match[1] != xcode:
            line = text.count("\n", 0, match.start(1)) + 1
            yield Finding(path, line, f'default: "{match[1]}"', f'default: "{xcode}"')
    if path != ".swift-version" and not RELEVANT.search(text):
        return
    scanned = not UNSCANNED.match(path)
    for number, line in enumerate(text.splitlines(), start=1):
        # Rules overlap, and the first to report a version wins: it knows which one
        # belongs there. A version is told apart by where it ends on the line.
        found: dict[int, tuple[str, str]] = {}
        for end, says, should in place(versions, path, line):
            found.setdefault(end, (says, should))
        if scanned:
            for rule in (baselines, floors, mentions):
                for match, should in rule(versions, line):
                    found.setdefault(match.end(), (match[0], should))
        for says, should in found.values():
            yield Finding(path, number, says, should)


def check(
    root: Path, paths: Iterable[str], allowed: Iterable[Allowed] = ALLOWED
) -> list[Finding]:
    """Every disagreement between `root`'s version file and the files at `paths`."""
    versions = Versions(json.loads((root / VERSIONS).read_text(encoding="utf-8")))
    exceptions = {(entry.path, entry.mention) for entry in allowed}
    findings: list[Finding] = []
    for path in paths:
        file = root / path
        if file.is_symlink() or not file.is_file():
            continue
        try:
            text = file.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            continue
        findings += (
            finding
            for finding in check_text(versions, path, text)
            if (finding.path, finding.says) not in exceptions
        )
    return findings


def tracked_files(root: Path) -> list[str]:
    listing = subprocess.run(
        ["git", "ls-files", "-z"], cwd=root, check=True, capture_output=True, text=True
    ).stdout
    return [path for path in listing.split("\0") if path]


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument(
        "--check", action="store_true", required=True, help="list every disagreement"
    )
    parser.parse_args(argv)

    findings = check(ROOT, tracked_files(ROOT))
    if findings:
        print(f"supported-versions: disagreements with {VERSIONS}:", file=sys.stderr)
        for finding in findings:
            print(f"  {finding}", file=sys.stderr)
        return 1
    print(f"supported-versions: every mention matches {VERSIONS}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
