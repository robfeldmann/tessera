#!/usr/bin/env python3
"""File an issue when the supported versions are due for a move.

A move is due when a release is out that is newer than one
`scripts/config/supported-versions.json` names, when its older set is not the release just
before the newest, or when a supported system is about to lose its maker's support. Releases of Swift come from swift.org, those of Xcode from what
GitHub's runner images have, since CI cannot use one before, and the systems' releases and
end of support from endoflife.date. swift.org and Apple publish no end of support for Swift
and Xcode.

One issue stays open while something is due, and gets a comment when something is added. A
source that fails, or that no longer reads as
expected, ends the run with an error rather than count as
nothing new.

Usage:
    version_upkeep.py             create, edit, or close the issue (needs `gh`)
    version_upkeep.py --dry-run   print the issue that would be open, and touch nothing
"""

from __future__ import annotations

import argparse
import datetime
import json
import os
import re
import subprocess
import sys
import urllib.request
from collections.abc import Callable, Iterator
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
VERSIONS = "scripts/config/supported-versions.json"
GUIDE = "docs/guides/moving-to-a-new-swift.md"

SWIFT_RELEASES = "https://www.swift.org/api/v1/install/releases.json"
END_OF_LIFE = "https://endoflife.date/api/v1/products/{}/"
IMAGES = "https://raw.githubusercontent.com/actions/runner-images/main/README.md"

TITLE = "The supported versions are due for a move"
REWRITTEN = "This text is rewritten by a weekly job; add notes as comments."
AUTHOR = "github-actions[bot]"
# How long before support ends the issue says so.
WARNING = datetime.timedelta(weeks=12)


@dataclass(frozen=True)
class System:
    key: str
    name: str
    # How many leading numbers of a version name the release that a patch stays within.
    line: int
    product: str | None = None


SYSTEMS = (
    System("swift", "Swift", 2),
    System("xcode", "Xcode", 1),
    System("macos", "macOS", 1, "macos"),
    System("ubuntu", "Ubuntu", 2, "ubuntu"),
    System("windowsServer", "Windows Server", 1, "windows-server"),
    System("windows11", "Windows 11", 2, "windows"),
)


class SourceError(Exception):
    """A source did not answer, or its answer no longer has the expected shape."""


@dataclass(frozen=True)
class Support:
    """What a maker says about the end of one release's support."""

    ends: datetime.date | None
    ended: bool


@dataclass(frozen=True)
class Findings:
    new: tuple[str, ...]
    patches: tuple[str, ...]
    ending: tuple[str, ...]

    def __bool__(self) -> bool:
        return bool(self.new or self.patches or self.ending)


Fetch = Callable[[str], str]


def fetch(url: str) -> str:
    request = urllib.request.Request(url, headers={"User-Agent": "version-upkeep"})
    try:
        with urllib.request.urlopen(request, timeout=60) as response:
            return response.read().decode("utf-8")
    except (OSError, UnicodeDecodeError) as error:
        raise SourceError(f"{url}: {error}") from error


def numbers(version: str) -> tuple[int, ...]:
    """`27.3` as (27, 3, 0), and a Windows yearly release such as `26H2` as (26, 2, 0)."""
    parts = [int(part) for part in re.split(r"[.Hh]", version)]
    return tuple(parts + [0] * (3 - len(parts)))


def swift_releases(text: str) -> list[str]:
    try:
        names = [release["name"] for release in json.loads(text)]
        if names and all(re.fullmatch(r"\d+\.\d+(\.\d+)?", name) for name in names):
            return names
    except (ValueError, KeyError, TypeError) as error:
        raise SourceError(f"{SWIFT_RELEASES}: {error!r}") from error
    raise SourceError(f"{SWIFT_RELEASES}: not a list of releases named by version")


def image_readmes(text: str) -> tuple[set[str], list[str]]:
    """The labels of the runner images, and where each macOS image lists its software."""
    links = dict(re.findall(r"^\[([^\]]+)\]:\s*(\S+)\s*$", text, re.MULTILINE))
    labels: set[str] = set()
    readmes: list[str] = []
    for line in text.splitlines():
        cells = [cell.strip() for cell in line.strip().strip("|").split("|")]
        if not line.startswith("|") or len(cells) != 4:
            continue
        found = re.findall(r"`([^`]+)`", cells[2])
        labels.update(found)
        if not any(label.startswith(("macos-", "xcode-")) for label in found):
            continue
        link = links.get(cells[3].strip("[]"))
        if link is None:
            raise SourceError(f"{IMAGES}: no link for the image {cells[3]}")
        raw = link.replace("https://github.com/", "https://raw.githubusercontent.com/")
        readmes.append(raw.replace("/blob/", "/"))
    if not readmes:
        raise SourceError(f"{IMAGES}: no table of macOS images")
    return labels, readmes


def image_xcodes(url: str, text: str) -> list[str]:
    """The Xcodes of one image, without the betas.

    An image marks nothing else, so a release candidate counts once an image has it.
    """
    section = re.search(r"^### Xcode\n(.*?)(?=^#|\Z)", text, re.MULTILINE | re.DOTALL)
    rows = [
        line.split("|")[1].strip()
        for line in (section[1] if section else "").splitlines()
        if line.startswith("|")
    ]
    if rows[:1] != ["Version"] or len(rows) < 3:
        raise SourceError(f"{url}: no table of Xcode versions")
    released = []
    for cell in rows[2:]:
        match = re.fullmatch(r"(\d+\.\d+(?:\.\d+)?)( \(beta\))?( \(default\))?", cell)
        if match is None:
            raise SourceError(f"{url}: unknown Xcode version `{cell}`")
        if not match[2]:
            released.append(match[1])
    return released


def xcode_releases(get: Fetch, runners: list[str]) -> list[str]:
    labels, readmes = image_readmes(get(IMAGES))
    if gone := sorted(set(runners) - labels):
        raise SourceError(f"{IMAGES}: no image has the label {', '.join(gone)}")
    return [version for url in readmes for version in image_xcodes(url, get(url))]


def lifecycle(
    system: System, text: str, today: datetime.date
) -> tuple[list[str], dict[str, Support]]:
    """A system's releases so far, and the support of each by the name the file uses."""
    url = END_OF_LIFE.format(system.product)
    released: list[str] = []
    support: dict[str, Support] = {}
    try:
        for release in json.loads(text)["result"]["releases"]:
            name = release["name"]
            if system.key == "windows11":
                # The consumer editions of the yearly releases; a first-half release is
                # for new devices only.
                match = re.fullmatch(r"11-(\d\dh2)-w", name)
                if match is None:
                    continue
                name = match[1].upper()
            elif system.key in ("ubuntu", "windowsServer") and not release["isLts"]:
                continue
            if datetime.date.fromisoformat(release["releaseDate"]) > today:
                continue
            ends = release["eolFrom"]
            support[name] = Support(
                None if ends is None else datetime.date.fromisoformat(ends),
                bool(release["isEol"]),
            )
            # Only macOS names a patch release in the file.
            version = release["latest"]["name"] if system.key == "macos" else name
            if system.key == "windowsServer":
                # An R2 or a service pack counts as its year.
                version = version.split("-")[0]
            numbers(version)
            released.append(version)
    except (ValueError, KeyError, TypeError) as error:
        raise SourceError(f"{url}: {error!r}") from error
    if not released:
        raise SourceError(f"{url}: no release")
    return released, support


def newer_releases(
    system: System, released: list[str], newest: str, older: str
) -> Iterator[tuple[str, str]]:
    """Each release to move to, as ("new" or "patch", what to say)."""

    def line(version: str) -> tuple[int, ...]:
        return numbers(version)[: system.line]

    latest: dict[tuple[int, ...], str] = {}
    for version in sorted(released, key=numbers):
        latest[line(version)] = version
    for key, version in sorted(latest.items()):
        if key > line(newest):
            yield "new", f"{system.name} {version} is out; the newest here is {newest}."
    # Each set's Xcode goes with its Swift, so two can share a major version.
    before = max((key for key in latest if key < line(newest)), default=None)
    if system.key != "xcode" and before and line(older) != before:
        yield (
            "new",
            f"{system.name} {older} is in the older set, but the release before "
            f"{newest} is {latest[before]}.",
        )
    for set_name, named in (("newest", newest), ("older", older)):
        version = latest.get(line(named))
        if version and numbers(version) > numbers(named):
            yield (
                "patch",
                f"{system.name} {version} replaces {named} in the {set_name} set.",
            )


def ending_support(
    system: System, version: str, set_name: str, support: Support, today: datetime.date
) -> str | None:
    what = f"{system.name} {version} ({set_name} set)"
    if support.ended or (support.ends and support.ends <= today):
        since = f" since {support.ends}" if support.ends else ""
        return f"{what} is out of support{since}."
    if support.ends and support.ends - today <= WARNING:
        return f"{what} loses support on {support.ends}."
    return None


def find(versions: dict, get: Fetch, today: datetime.date) -> Findings:
    newest, older = versions["newest"], versions["older"]
    runners = [
        runner
        for entries in (newest, older)
        for entry in entries.values()
        for runner in entry.get("runners", [])
        if runner.startswith(("macos-", "xcode-"))
    ]
    found: dict[str, list[str]] = {"new": [], "patch": [], "ending": []}
    for system in SYSTEMS:
        named = [entries[system.key]["version"] for entries in (newest, older)]
        support: dict[str, Support] = {}
        if system.key == "swift":
            released = swift_releases(get(SWIFT_RELEASES))
        elif system.key == "xcode":
            released = xcode_releases(get, runners)
        else:
            url = END_OF_LIFE.format(system.product)
            released, support = lifecycle(system, get(url), today)
        # A source that does not know a version the file names cannot say what follows it.
        known = {numbers(version) for version in released}
        for set_name, version in zip(("newest", "older"), named):
            if system.product is None:
                if numbers(version) not in known:
                    raise SourceError(f"no source lists {system.name} {version}")
                continue
            cycle = version.split(".")[0] if system.key == "macos" else version
            if cycle not in support:
                raise SourceError(f"endoflife.date does not list {system.name} {cycle}")
            # Apple says when a macOS loses support only once it has; the others
            # publish a date.
            known_end = support[cycle].ends or support[cycle].ended
            if system.key != "macos" and not known_end:
                raise SourceError(
                    f"endoflife.date gives no end of support for {system.name} {cycle}"
                )
            if line := ending_support(system, version, set_name, support[cycle], today):
                found["ending"].append(line)
        for kind, text in newer_releases(system, released, *named):
            found[kind].append(text)
    return Findings(
        tuple(found["new"]), tuple(found["patch"]), tuple(found["ending"])
    )


def issue_body(findings: Findings, repository: str) -> str:
    """The issue's text, which changes only when the findings do."""
    sections = (
        ("A new release, so the oldest leaves", findings.new),
        ("Support ends", findings.ending),
        ("A patch release replaces the one it follows", findings.patches),
    )
    parts = [f"`{VERSIONS}` is due for a change."]
    parts += [
        f"## {heading}\n\n" + "\n".join(f"- {line}" for line in lines)
        for heading, lines in sections
        if lines
    ]
    guide = f"https://github.com/{repository}/blob/main/{GUIDE}"
    parts.append(f"How to move: [{Path(GUIDE).name}]({guide}).")
    parts.append(REWRITTEN)
    return "\n\n".join(parts) + "\n"


# What to do to an issue: the action, the issue's number, and the text it needs.
Action = tuple[str, int | None, str | None]


def added(old: str, new: str) -> str | None:
    """A comment naming what `new` reports and `old` did not, which GitHub notifies of."""
    seen = set(old.splitlines())
    lines = [
        line
        for line in new.splitlines()
        if line.startswith("- ") and line not in seen
    ]
    return "New since the last text:\n\n" + "\n".join(lines) if lines else None


def decide(body: str | None, open_issues: list[dict]) -> list[Action]:
    """What to do to the job's open issues so that one says `body`, or none is open."""

    def plain(text: str) -> str:
        return text.replace("\r\n", "\n").strip()

    mine = sorted(
        (issue for issue in open_issues if issue["title"] == TITLE),
        key=lambda issue: issue["number"],
    )
    if body is None:
        return [("close", issue["number"], None) for issue in mine]
    if not mine:
        return [("create", None, body)]
    first, *extra = mine
    actions: list[Action] = []
    if plain(first["body"]) != plain(body):
        actions.append(("edit", first["number"], body))
        if comment := added(plain(first["body"]), body):
            actions.append(("comment", first["number"], comment))
    return actions + [("close", issue["number"], None) for issue in extra]


def gh(*arguments: str) -> str:
    command = ["gh", "issue", *arguments]
    return subprocess.run(command, check=True, stdout=subprocess.PIPE, text=True).stdout


def file_issue(body: str | None) -> None:
    listing = gh(
        *("list", "--state", "open", "--author", AUTHOR),
        *("--limit", "100", "--json", "number,title,body"),
    )
    actions = decide(body, json.loads(listing))
    for action, number, text in actions:
        if action == "create":
            print(gh("create", "--title", TITLE, "--body", text), end="")
        elif action == "close":
            gh("close", str(number))
        else:
            print(gh(action, str(number), "--body", text), end="")
        print(f"version-upkeep: {action} {number or ''}".rstrip())
    if not actions:
        print("version-upkeep: nothing to change")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--dry-run", action="store_true", help="print, and touch nothing")
    arguments = parser.parse_args(argv)
    versions = json.loads((ROOT / VERSIONS).read_text(encoding="utf-8"))
    today = datetime.datetime.now(datetime.timezone.utc).date()
    try:
        findings = find(versions, fetch, today)
    except SourceError as error:
        print(f"version-upkeep: {error}", file=sys.stderr)
        return 1
    repository = os.environ.get("GITHUB_REPOSITORY", "robfeldmann/tessera")
    body = issue_body(findings, repository) if findings else None
    if arguments.dry_run:
        print(f"{TITLE}\n\n{body}" if body else "Nothing is due.", end="\n")
    else:
        file_issue(body)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
