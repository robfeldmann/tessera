#!/usr/bin/env python3
"""Check that everything naming a toolchain or system version agrees with one file.

scripts/config/supported-versions.json names the newest and the older version of Swift,
Xcode, macOS, Ubuntu, Windows Server, and Windows 11, with the GitHub runner labels and VM
images that have them. `.swift-version`, the local gate, and the required checks use the
newest set. CI reads each set's test jobs from here with `--matrix`; a system with
`"tested": false` gets none.

The places that keep their own copy are compared with the file, and every tracked file
outside the dated records is scanned for a version that is not supported. A mention that is
right as it stands goes in ALLOWED with its reason.

Usage: supported_versions.py --check          exit 1 and list every disagreement
       supported_versions.py --matrix older   print a set's CI job matrix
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
# up for them. The SDK table is compared entry by entry instead.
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
)

SWIFT_MENTIONS = (
    re.compile(
        r"(?<![@\w.-])swift(?:lang)?"
        r"(?:[ -]|\.org (?:Swift )?|-version:\s*\"?| version )(\d+\.\d+(?:\.\d+)?)",
        re.IGNORECASE,
    ),
    re.compile(r"(?:SWIFT_VERSION=|SwiftVersion )(\d+\.\d+(?:\.\d+)?)"),
)
# A patch release without "Swift" before it counts only on a line about the toolchain,
# and not in quotes, because other tools have such releases too.
BARE_SWIFT = re.compile(r"(?<![\w./@\"-])([6-9]\.\d+\.\d+)(?![\w-]|\.\d)")
TOOLCHAIN_LINE = re.compile(r"swift|newest|older|toolchain", re.IGNORECASE)
XCODE = re.compile(r"xcode(?:[ _-]|:\s*\"?|\s*\|\|\s*')(\d\d(?:\.\d+){0,2})", re.IGNORECASE)
MACOS = re.compile(r"mac[Oo][Ss](?:[ -]|\(\.v)(\d\d(?:\.\d+){0,2})")
UBUNTU = re.compile(r"[Uu]buntu[ -](\d\d\.\d\d)")
WINDOWS = re.compile(r"(?:Windows(?: Server)?[ -]?|windows-)(20\d\d|\d{1,2})(?![\dHh]|\.\d)")
WINDOWS_RELEASE = re.compile(r"\b(\d\dH\d)\b")
VM_IMAGE = re.compile(r"ghcr\.io/cirruslabs/macos-[\w-]+-vanilla:[\d.]*\d")
# A file without any of these has nothing to compare.
RELEVANT = re.compile(
    r"[6-9]\.\d|(?i:swift)[^\n]{0,20}\d|[Xx]code|mac[Oo][Ss]|[Uu]buntu|[Ww]indows|\bos:|runs-on|choices"
)

# The floor is what a user of the package needs: the older set's Swift and macOS.
TOOLS_VERSION = re.compile(r"swift-tools-version:\s*(\d+\.\d+)")
SWIFT_FLOOR = re.compile(r"(?:Swift (?=[\d.]+ or later)|badge/Swift-)(\d+\.\d+)")
MACOS_FLOOR = re.compile(r"(?:macOS (?=\d+ or later)|\.macOS\(\.v)(\d+)")

# A line with either makes a claim about the newest set.
NEWEST_LINE = re.compile(r"\bnewest\b|\.swift-version", re.IGNORECASE)
ACTION_XCODE = re.compile(
    r"^  xcode:\n(?:    .*\n|      .*\n)*?    default: \"([\d.]+)\"", re.MULTILINE
)
RUNNER = re.compile(r"^\s*(?:- )?(?:runs-on|os|runner):\s*([A-Za-z][\w.-]*)\s*(?:#.*)?$")
LIMA_IMAGE = re.compile(r"/release-(\d+)/ubuntu-(\d\d\.\d\d)-server")
VM_TASK_CHOICES = re.compile(r"^#USAGE\s+choices((?:\s+\"[\d.]+\")+)\s*$")


@dataclass(frozen=True)
class Finding:
    path: str
    line: int
    says: str
    instead: str

    def __str__(self) -> str:
        return f"{self.path}:{self.line}: says `{self.says}`; {self.instead}"


class Versions:
    def __init__(self, data: dict) -> None:
        self.sets = (data["newest"], data["older"])
        self.newest = data["newest"]
        self.floor = data["older"]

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


def supported_list(versions: list[str]) -> str:
    return f"supported: {', '.join(versions)}"


def should_say(value: str) -> str:
    return f"should say `{value}`"


def mentions(versions: Versions, line: str) -> Iterator[tuple[re.Match[str], str]]:
    """Each version on `line` that is not supported, with the ones that are."""
    swift = versions.supported("swift")
    patterns = list(SWIFT_MENTIONS)
    if TOOLCHAIN_LINE.search(line):
        patterns.append(BARE_SWIFT)
    checks = [(pattern, swift) for pattern in patterns]
    checks += [
        (XCODE, versions.supported("xcode")),
        (UBUNTU, versions.supported("ubuntu")),
        (WINDOWS, [*versions.supported("windowsServer"), "11"]),
    ]
    # An availability check names the release that added an API.
    if "available(" not in line:
        checks.append((MACOS, versions.supported("macos")))
    if "indows" in line:
        checks.append((WINDOWS_RELEASE, versions.supported("windows11")))
    for pattern, supported in checks:
        for match in pattern.finditer(line):
            # xcodes installs 26.6 as Xcode-26.6.0.app.
            mention = match[1].removesuffix(".0") if pattern is XCODE else match[1]
            if not any(covers(version, mention) for version in supported):
                yield match, supported_list(supported)
    images = [image for image in versions.values("vmImage") if "/" in image]
    for match in VM_IMAGE.finditer(line):
        if match[0] not in images:
            yield match, supported_list(images)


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
                yield match, f"the floor is {floor}"


def claims_about_newest(versions: Versions, line: str) -> Iterator[tuple[re.Match[str], str]]:
    """Text that gives the newest set a version it does not have.

    On a line about the newest set, the first Swift and the first Xcode it names are that
    set's. The floor is not such a claim.
    """
    if not NEWEST_LINE.search(line):
        return
    floor = {match.end() for match in SWIFT_FLOOR.finditer(line)}
    for system, patterns in (
        ("swift", (*SWIFT_MENTIONS, BARE_SWIFT)),
        ("xcode", (XCODE,)),
    ):
        named = [
            match
            for pattern in patterns
            for match in pattern.finditer(line)
            if match.end() not in floor
        ]
        if not named:
            continue
        first = min(named, key=lambda match: match.start(1))
        expected = versions.newest[system]["version"]
        if not covers(expected, first[1].removesuffix(".0")):
            yield first, f"the newest is {expected}"


def place(versions: Versions, path: str, line: str) -> Iterator[tuple[int, str, str]]:
    """What a file that keeps its own copy gets wrong on `line`: where that text ends, the
    text, and what to do instead."""
    if path == ".swift-version":
        swift = versions.newest["swift"]["version"]
        if line.strip() != swift:
            yield len(line), line.strip(), should_say(swift)
    elif path == "mise.toml" and line.startswith("DEVELOPER_DIR"):
        xcode = versions.newest["xcode"]["version"]
        for match in XCODE.finditer(line):
            if match[1].removesuffix(".0") != xcode:
                yield match.end(), match[0], f"the newest is {xcode}"
    elif path.startswith(".github/workflows/") and (match := RUNNER.match(line)):
        runners = versions.values("runners")
        if match[1] not in runners:
            family = match[1].split("-")[0]
            close = [runner for runner in runners if runner.startswith(f"{family}-")]
            yield match.end(1), match[1], supported_list(close or runners)
    elif path.startswith("scripts/config/lima/") and (match := LIMA_IMAGE.search(line)):
        images = {
            entries["ubuntu"]["version"]: entries["ubuntu"].get("vmImage")
            for entries in versions.sets
        }
        if images.get(match[2]) != f"release-{match[1]}":
            expected = [
                f"/{image}/ubuntu-{version}-server"
                for version, image in images.items()
                if image
            ]
            yield match.end(), match[0], supported_list(expected)
    elif path.startswith("mise-tasks/vm/") and (match := VM_TASK_CHOICES.match(line)):
        # The Linux tasks take an Ubuntu release, the macOS tasks a major version.
        if path.startswith("mise-tasks/vm/linux-"):
            expected = sorted(versions.supported("ubuntu"))
        else:
            expected = sorted(v.split(".")[0] for v in versions.supported("macos"))
        if sorted(re.findall(r"[\d.]+", match[1])) != expected:
            choices = " ".join(f'"{choice}"' for choice in expected)
            yield len(line), line.strip(), should_say(f"#USAGE choices {choices}")


def check_text(versions: Versions, path: str, text: str) -> Iterator[Finding]:
    if path == SWIFT_SDKS:
        entries = json.loads(text)
        for swift in versions.supported("swift"):
            if swift not in entries:
                yield Finding(path, 1, f"no entry for Swift {swift}", "add one")
        for swift in entries:
            if swift not in versions.supported("swift"):
                yield Finding(path, 1, f"an entry for Swift {swift}", "remove it")
        return
    if path == ".github/actions/setup-swift/action.yml":
        xcode = versions.newest["xcode"]["version"]
        match = ACTION_XCODE.search(text)
        if match is None:
            yield Finding(path, 1, "no default for the xcode input", should_say(xcode))
        elif match[1] != xcode:
            line = text.count("\n", 0, match.start(1)) + 1
            says = f'default: "{match[1]}"'
            yield Finding(path, line, says, should_say(f'default: "{xcode}"'))
    if path != ".swift-version" and not RELEVANT.search(text):
        return
    scanned = not UNSCANNED.match(path)
    for number, line in enumerate(text.splitlines(), start=1):
        # Rules overlap, and the first to report a version wins: it knows which one
        # belongs there. A version is told apart by where it ends on the line.
        found: dict[int, tuple[str, str]] = {}
        for end, says, instead in place(versions, path, line):
            found.setdefault(end, (says, instead))
        if scanned:
            for rule in (claims_about_newest, floors, mentions):
                for match, instead in rule(versions, line):
                    found.setdefault(match.end(), (match[0], instead))
        for says, instead in found.values():
            yield Finding(path, number, says, instead)


def check(
    root: Path, paths: Iterable[str], allowed: Iterable[Allowed] = ALLOWED
) -> list[Finding]:
    """Every disagreement between `root`'s version file and the files at `paths`, and each
    `allowed` entry that none of them needs."""
    versions = Versions(json.loads((root / VERSIONS).read_text(encoding="utf-8")))
    exceptions = {(entry.path, entry.mention) for entry in allowed}
    used: set[tuple[str, str]] = set()
    findings: list[Finding] = []
    for path in paths:
        file = root / path
        if file.is_symlink() or not file.is_file():
            continue
        try:
            text = file.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            continue
        for finding in check_text(versions, path, text):
            if (finding.path, finding.says) in exceptions:
                used.add((finding.path, finding.says))
            else:
                findings.append(finding)
    findings += (
        Finding(path, 1, f"ALLOWED entry {mention}", "remove it, nothing needs it")
        for path, mention in sorted(exceptions - used)
    )
    return findings


def tracked_files(root: Path) -> list[str]:
    listing = subprocess.run(
        ["git", "ls-files", "-z"], cwd=root, check=True, capture_output=True, text=True
    ).stdout
    return [path for path in listing.split("\0") if path]


# What the tests of one set run on, and the minutes each part may take: about one and a
# half times its slowest run, because the same job can take twice as long on another runner.
SYSTEMS = (
    ("macos", "macOS", {"package": 40, "examples": 40}),
    ("ubuntu", "Ubuntu", {"package": 30, "examples": 30}),
    ("windowsServer", "Windows Server", {"package": 50, "examples": 40}),
    ("windows11", "Windows 11", {"package": 40, "examples": 40}),
)


def matrix(entries: dict) -> dict[str, str]:
    """What `.github/workflows/tests.yml` needs to test one set, as step outputs.

    A system with `"tested": false` gets no job. An Intel runner only builds the version
    consumer.
    """
    test: list[dict] = []
    consumer: list[dict] = []
    for key, system, parts in SYSTEMS:
        entry = entries[key]
        if not entry.get("tested", True):
            continue
        for runner in entry["runners"]:
            if runner.endswith("-intel"):
                consumer.append({"name": f"{system}, Intel", "os": runner})
        # The first runner is the one the tests use; any other is for another architecture.
        runner = entry["runners"][0]
        consumer.append({"name": system, "os": runner})
        for part, minutes in parts.items():
            name = f"{system}, Examples" if part == "examples" else system
            test.append(
                {"name": name, "os": runner, "part": part, "timeout-minutes": minutes}
            )
    return {
        "swift": entries["swift"]["version"],
        "xcode": entries["xcode"]["version"],
        "linux": entries["ubuntu"]["runners"][0],
        "test": json.dumps({"include": test}, separators=(",", ":")),
        "consumer": json.dumps({"include": consumer}, separators=(",", ":")),
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    action = parser.add_mutually_exclusive_group(required=True)
    action.add_argument("--check", action="store_true", help="list every disagreement")
    action.add_argument(
        "--matrix", choices=("newest", "older"), help="print a set's CI job matrix"
    )
    arguments = parser.parse_args(argv)
    if arguments.matrix:
        data = json.loads((ROOT / VERSIONS).read_text(encoding="utf-8"))
        for name, value in matrix(data[arguments.matrix]).items():
            print(f"{name}={value}")
        return 0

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
