#!/usr/bin/env python3
"""Draws the pictures in the DocC catalogs from the samples under `Snippets/`, and from apps.

Each `Snippets/<Module>/<Name>.swift` registers the views it shows with the harness, so the
code a page quotes with `@Snippet` is the code its picture is drawn from. Every registered
application is drawn at its first viewport into `<Module>.docc/Resources/Pictures/` as
`<app>`. An application registered `after:` steps, such as `key End`, is drawn once they are
taken, so one view can have a picture for each state. Where a page also shows `<app>-mono`
or `<app>-ascii`, that is drawn too: the same view with no colour, or with ASCII glyphs. A
page shows one only where it has something to say, so a second picture that looks like the
first is an error.

`APPS` lists the screens of whole apps, which come from the apps the Examples package registers.

Every picture has a margin and rounded corners, except a `<view>-card`: its sample centers
the view in the shape of a card.

Each picture has a `.svg` for a light page and a `~dark.svg` for a dark one, which DocC
picks between.

    scripts/docs-pictures.py [--check] [NAME ...]
    scripts/docs-pictures.py --reread BASE

`--check` writes nothing and fails when a picture is missing, stale, or no longer drawn.
`--reread` draws nothing: it names the pages whose words may be wrong, because a picture they
show changed since this branch left BASE and no page that shows it did. It never fails for
them.
"""

import argparse
import json
import os
import re
import subprocess
import sys
import tempfile
from collections.abc import Iterable
from dataclasses import dataclass
from itertools import product
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
SCRATCH = REPO / ".build" / "snippets"
MODES = {"": "colors=true", "-mono": "colors=none", "-ascii": "colors=true glyphs=ascii"}
# GitHub shows this many warnings of a step, and drops the rest without a word.
SHOWN_WARNINGS = 10
# In units of the SVG, where a cell is 10 by 20.
MARGIN = 16
CORNER_RADIUS = 8
THEMES = {"": "Miniwinter Light", "~dark": "Miniwinter Dark"}


@dataclass(frozen=True)
class Screen:
    """A screen of an app the harness can run, and the picture it makes."""

    picture: str
    app: str
    size: str
    # The scenario statements that lead to the moment, such as `key Enter` or `wait 2s`.
    # The harness keeps the time, so the moment is the same on every run. Each has to change
    # the picture, as the steps of a sample do.
    steps: tuple[str, ...] = ()


# The pictures of whole apps, by the module whose catalog shows them.
APPS = {
    "Tessera": [Screen("marking-desk", "second-draft", "100x30", ("key ]",))],
    "TesseraDocs": [
        Screen("marking-desk", "second-draft", "100x30", ("key ]",)),
        Screen("deploy-dashboard", "deploy-dashboard", "92x24"),
        Screen("marking-desk-narrow", "second-draft", "40x22", ("key ]",)),
        Screen("deploy-dashboard-narrow", "deploy-dashboard", "40x22", ("key Enter",)),
    ],
}


class PictureError(Exception):
    """Something the author of a sample or a page has to put right."""


def catalog(module: str) -> Path:
    return REPO / "Sources" / module / f"{module}.docc"


def theme_option(name: str) -> str:
    """The theme as the `term` header spells it: foreground, background, and the 16 slots."""
    themes = json.loads((REPO / "DevTools/gallery/themes.json").read_text(encoding="utf-8"))
    theme = themes[name]
    return ",".join([theme["foreground"], theme["background"], *theme["palette"]])


def pictures_on(page: Path) -> dict[str, int]:
    """The pictures a page names, in its text or as its card, each with the first line."""
    text = page.read_text(encoding="utf-8")
    shown: dict[str, int] = {}
    in_text = r"!\[.*?\]\(([^)]+)\)"
    as_card = r'@PageImage\((?:[^")]|"[^"]*")*?\bsource:\s*"([^"]+)"'
    for found in re.finditer(f"{in_text}|{as_card}", text):
        shown.setdefault(found[1] or found[2], text.count("\n", 0, found.start()) + 1)
    return shown


def pictures_shown(folder: Path) -> set[str]:
    """The pictures the pages of a catalog name."""
    return {name for page in folder.rglob("*.md") for name in pictures_on(page)}


def samples() -> list[Path]:
    """Every sample, once each has a module and a name of its own.

    SwiftPM builds a program named after each file, and says nothing when two have one name.
    """
    manifest = (REPO / "Package.swift").read_text(encoding="utf-8")
    taken = {name: "Package.swift" for name in re.findall(r'\bname: "([^"]+)"', manifest)}
    found = sorted((REPO / "Snippets").rglob("*.swift"))
    for source in found:
        path = source.relative_to(REPO)
        if len(path.parts) != 3 or not catalog(path.parts[1]).is_dir():
            raise PictureError(
                f"{path}: a sample belongs in Snippets/<Module>/, where Sources/<Module>/ "
                "has a <Module>.docc"
            )
        if source.stem in taken:
            raise PictureError(f"{path}: {taken[source.stem]} already has a {source.stem}")
        taken[source.stem] = str(path)
    return found


def ran(*args: object, environment: dict[str, str] | None = None) -> tuple[str, str]:
    """What a command that succeeds prints: its output, and its errors."""
    result = subprocess.run(
        [str(a) for a in args],
        cwd=REPO,
        env=environment,
        capture_output=True,
        text=True,
        check=False,
    )
    if result.returncode != 0:
        command = f"{Path(str(args[0])).name} {args[1]}"
        reasons = complaints(result.stdout) or f"{result.stdout}{result.stderr}"
        raise PictureError(f"`{command}` failed\n{reasons}")
    return result.stdout, result.stderr


def complaints(report: str) -> str:
    """What failed in the report of a `tessera run`, once each: a picture has many scenarios."""
    try:
        scenarios = json.loads(report)["scenarios"]
    except (ValueError, KeyError, TypeError):
        return ""
    messages = [failure["message"] for ran in scenarios for failure in ran["failures"]]
    return "\n".join(dict.fromkeys(messages))


def warnings(log: str) -> list[str]:
    """The compiler's warnings about samples in a build's output, each once."""
    found = re.findall(r"^\S.*/(Snippets/.+?:\d+:\d+: warning: .*)$", log, re.MULTILINE)
    return list(dict.fromkeys(found))


def built(product_name: str, *options: object) -> Path:
    """The program SwiftPM builds for a product."""
    command = ("swift", "build", "--only-use-versions-from-resolved-file", *options)
    if found := warnings("".join(ran(*command, "--product", product_name))):
        raise PictureError("\n".join(["a sample builds with a warning", *found]))
    folder, _ = ran(*command, "--show-bin-path")
    return Path(folder.strip()) / product_name


def built_sample(source: Path) -> Path:
    # A build shows the warnings only of what it compiles, so it has to compile the sample.
    source.touch()
    return built(source.stem, "--scratch-path", SCRATCH)


def program_environment() -> dict[str, str]:
    """The environment a sample runs in.

    SwiftPM links a sample to every library of the package, so to Swift Testing too, which
    macOS finds only in the developer folder.
    """
    environment = dict(os.environ)
    if sys.platform == "darwin":
        folder = os.environ.get("DEVELOPER_DIR") or ran("xcode-select", "-p")[0].strip()
        platform = f"{folder}/Platforms/MacOSX.platform/Developer"
        frameworks = f"{platform}/Library"
        environment["DYLD_FRAMEWORK_PATH"] = (
            f"{frameworks}/Frameworks:{frameworks}/PrivateFrameworks"
        )
        environment["DYLD_LIBRARY_PATH"] = f"{platform}/usr/lib"
    return environment


def screens(program: Path) -> list[Screen]:
    """The screen of each application a sample registers, at its first viewport."""
    listing, _ = ran(program, "apps", "--json", environment=program_environment())
    apps = json.loads(listing)["apps"]
    return [Screen(app["name"], app["name"], app["viewports"][0]) for app in apps]


def draw(program: Path, wanted: Iterable[Screen], shown: set[str]) -> list[tuple[str, bytes]]:
    """The pictures of `wanted`, with those of the other modes that `shown` names."""
    svgs: dict[tuple[str, str, str], bytes] = {}
    with tempfile.TemporaryDirectory() as folder:
        scenarios = Path(folder) / "scenarios"
        scenarios.mkdir()
        keys = []
        for screen in wanted:
            for (mode, term), (suffix, theme) in product(MODES.items(), THEMES.items()):
                if mode and screen.picture + mode not in shown:
                    continue
                lines = [
                    f"app {screen.app}",
                    f"size {screen.size}",
                    f"term {term} theme={theme_option(theme)}",
                    "shot picture-0",
                ]
                for taken, step in enumerate(screen.steps, 1):
                    lines += [step, f"shot picture-{taken}"]
                (scenarios / f"{len(keys)}.scn").write_text(
                    "\n".join([*lines, ""]), encoding="utf-8"
                )
                keys.append((screen, mode, suffix))
        svg = Path(folder) / "svg"
        options = ("run", "--record", "--svg", svg, scenarios)
        ran(program, *options, environment=program_environment())
        for number, (screen, mode, suffix) in enumerate(keys):
            taken = [
                next(svg.rglob(f"{number}/picture-{step}.svg")).read_bytes()
                for step in range(len(screen.steps) + 1)
            ]
            refuse_idle_steps(screen, taken)
            svgs[screen.picture, mode, suffix] = taken[-1]
    for (picture, mode, suffix), drawn in svgs.items():
        if mode and drawn == svgs[picture, "", suffix]:
            raise PictureError(f"{picture}{mode} looks the same as {picture}; show only {picture}")
    return [
        (f"{picture}{mode}{suffix}.svg", drawn if picture.endswith("-card") else framed(drawn))
        for (picture, mode, suffix), drawn in svgs.items()
    ]


def framed(svg: bytes) -> bytes:
    """The picture with a margin in its own background, and rounded corners.

    The harness draws the cells and nothing around them, so text at the edge of the screen
    would touch the edge of the picture.
    """
    size = re.search(rb'width="(\d+)" height="(\d+)" viewBox="0 0 \1 \2"', svg)
    if not size:
        raise PictureError("`tessera run --svg` no longer starts a picture with its size")
    width, height = (int(side) + 2 * MARGIN for side in size.groups())
    area = f'width="{width}" height="{height}"'
    corner = f'x="-{MARGIN}" y="-{MARGIN}"'
    background = b'<rect width="%b" height="%b"' % size.groups()
    return svg.replace(
        size[0], f'{area} viewBox="-{MARGIN} -{MARGIN} {width} {height}"'.encode(), 1
    ).replace(background, f'<rect {corner} {area} rx="{CORNER_RADIUS}"'.encode(), 1)


def refuse_idle_steps(screen: Screen, taken: list[bytes]) -> None:
    """Fails when a step leaves the picture as it was, or the last one ends on the first.

    `taken` is the picture at the start and after each step. The harness holds the steps a
    sample is registered with to the same rule, in the same words.
    """
    for step, before, after in zip(screen.steps, taken, taken[1:], strict=False):
        if before == after:
            raise PictureError(
                f"app `{screen.app}`, step `{step}`: it changes nothing on the screen"
            )
    if screen.steps and taken[0] == taken[-1]:
        raise PictureError(f"app `{screen.app}`: its steps end on the screen it starts with")


def pictures(names: set[str]) -> dict[Path, bytes]:
    """The pictures of the samples and apps called `names`, or of all of them."""
    sources = samples()
    known = {source.stem for source in sources}
    known |= {screen.picture for listed in APPS.values() for screen in listed}
    if unknown := names - known:
        raise PictureError(f"no sample or app picture named {', '.join(sorted(unknown))}")

    drawn: dict[Path, bytes] = {}

    def add(module: str, program: Path, wanted: list[Screen]) -> None:
        folder = catalog(module)
        for name, svg in draw(program, wanted, pictures_shown(folder)):
            path = folder / "Resources" / "Pictures" / name
            if path in drawn:
                raise PictureError(f"{module} has two pictures named {path.stem}; rename one")
            drawn[path] = svg

    for source in sources:
        if not names or source.stem in names:
            program = built_sample(source)
            add(source.parent.name, program, screens(program))
    for module, listed in APPS.items():
        if wanted := [s for s in listed if not names or s.picture in names]:
            add(module, built("tessera", "--package-path", "Examples"), wanted)
    return drawn


def pages_to_reread(base: str) -> dict[Path, dict[str, int]]:
    """The pages that show a picture changed since `base`, when no page that shows it changed.

    Each comes with those pictures, and the line that shows each. What `base` has gained since
    this branch left it does not count, and neither does a page that only moved.
    """
    listing, _ = ran("git", "diff", "--merge-base", "-M", "--name-status", base, "--", "Sources")
    # A file that moved has its old path before its new one.
    changes = [(line.split("\t")[0], line.split("\t")[-1]) for line in listing.splitlines()]
    changed = {REPO / path for status, path in changes if status != "R100"}
    found: dict[Path, dict[str, int]] = {}
    for folder in sorted((REPO / "Sources").glob("*/*.docc")):
        pages = {page: pictures_on(page) for page in sorted(folder.rglob("*.md"))}
        redrawn = {
            Path(path).stem.removesuffix("~dark")
            for status, path in changes
            if status == "M" and (REPO / path).parent == folder / "Resources" / "Pictures"
        }
        for picture in sorted(redrawn):
            showing = [page for page, shown in pages.items() if picture in shown]
            if changed.isdisjoint(showing):
                for page in showing:
                    found.setdefault(page, {})[picture] = pages[page][picture]
    return found


def reread(base: str) -> None:
    """Asks for each of `pages_to_reread` to be read, as a warning on a GitHub pull request."""
    advice = "changed, and no page that shows it did. Read the sentences and alternative text again"
    warned = [
        (page.relative_to(REPO), min(shown.values()), ", ".join(shown))
        for page, shown in pages_to_reread(base).items()
    ]
    if os.environ.get("GITHUB_ACTIONS") != "true":
        for page, line, shown in warned:
            print(f"{page}:{line}: {shown} {advice}")
    elif len(warned) <= SHOWN_WARNINGS:
        for page, line, shown in warned:
            print(f"::warning file={page},line={line},title=Read this page again::{shown} {advice}")
    else:
        pages = "%0A".join(f"{page}: {shown}" for page, _, shown in warned)
        print(f"::warning title=Read {len(warned)} pages again::A picture {advice}:%0A{pages}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--reread", metavar="BASE")
    parser.add_argument("names", nargs="*", metavar="NAME")
    options = parser.parse_args()
    if options.reread and (options.check or options.names):
        parser.error("--reread takes no other argument")

    try:
        if options.reread:
            reread(options.reread)
            return 0
        drawn = pictures(set(options.names))
    except PictureError as error:
        sys.exit(f"docs-pictures: {error}")

    stale = [p for p, svg in drawn.items() if not p.exists() or p.read_bytes() != svg]
    # Only a whole run knows every picture, so only it can call one unused.
    unused = (
        []
        if options.names
        else [
            p
            for p in (REPO / "Sources").glob("*/*.docc/Resources/Pictures/*.svg")
            if p not in drawn
        ]
    )
    for path in sorted(stale + unused):
        print(f"{'unused' if path in unused else 'changed'}: {path.relative_to(REPO)}")
        if options.check:
            continue
        if path in unused:
            path.unlink()
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(drawn[path])
    if options.check and (stale or unused):
        print("docs-pictures: run `mise run docs:pictures`, and look at what changed")
        return 1
    print(f"✅ {len(drawn)} pictures")
    return 0


if __name__ == "__main__":
    sys.exit(main())
