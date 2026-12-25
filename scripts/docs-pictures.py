#!/usr/bin/env python3
"""Draws the pictures in the DocC catalogs from the samples under `Snippets/`.

Each `Snippets/<Module>/<Name>.swift` registers the views it shows with the harness, so the
code a page quotes with `@Snippet` is the code its picture is drawn from. Every registered
application is drawn at its first viewport into `<Module>.docc/Resources/Pictures/` as
`<app>`. Where a page also shows `<app>-mono` or `<app>-ascii`, that is drawn too: the same
view with no colour, or with ASCII glyphs. A page shows one only where it has something to
say, so a second picture that looks like the first is an error. Each picture has a `.svg` for
a light page and a `~dark.svg` for a dark one, which DocC picks between.

    scripts/docs-pictures.py [--check] [NAME ...]

`--check` writes nothing and fails when a picture is missing, stale, or no longer drawn.
"""

import argparse
import json
import re
import subprocess
import sys
import tempfile
from itertools import product
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
SCRATCH = REPO / ".build" / "snippets"
SWIFT = ["--only-use-versions-from-resolved-file", "--scratch-path", str(SCRATCH)]
MODES = {"": "colors=true", "-mono": "colors=none", "-ascii": "colors=true glyphs=ascii"}
THEMES = {"": "light", "~dark": "dark"}


# The harness's terminal has xterm's palette. The pictures take the gallery's instead.
PALETTES = json.loads((REPO / "DevTools/gallery/themes.json").read_text(encoding="utf-8"))
PICTURE_THEMES = {"": "Miniwinter Light", "~dark": "Miniwinter Dark"}


def recolored(svg: str, suffix: str) -> bytes:
    """The picture with each of xterm's red to cyan slots replaced by the theme's."""
    xterm = PALETTES["xterm (default)"]["palette"]
    theme = PALETTES[PICTURE_THEMES[suffix]]["palette"]
    for slot in [*range(1, 7), *range(9, 15)]:
        svg = svg.replace(f'fill="{xterm[slot]}"', f'fill="{theme[slot]}"')
    return svg.encode()


def run(*args: object) -> str:
    result = subprocess.run(
        [str(a) for a in args], cwd=REPO, stdout=subprocess.PIPE, text=True, check=False
    )
    if result.returncode != 0:
        sys.exit(f"docs-pictures: `{args[0]} {args[1]}` failed\n{result.stdout}")
    return result.stdout


def draw(source: Path, into: Path, shown: set[str]) -> dict[str, bytes]:
    """The pictures of one sample that `shown` names, by file name."""
    run("swift", "build", *SWIFT, "--product", source.stem)
    program = Path(run("swift", "build", *SWIFT, "--show-bin-path").strip()) / source.stem
    pictures = []
    for app in json.loads(run(program, "apps", "--json"))["apps"]:
        for (mode, term), (suffix, theme) in product(MODES.items(), THEMES.items()):
            picture = app["name"] + mode
            if mode and picture not in shown:
                continue
            pictures.append((app["name"], picture, suffix))
            (into / f"{picture}{suffix}.scn").write_text(
                f"app {app['name']}\nsize {app['viewports'][0]}\n"
                f"term {term} theme={theme}\nshot picture\n",
                encoding="utf-8",
            )
    run(program, "run", "--record", "--svg", into / "svg", into)
    drawn = {
        f"{svg.parent.name}.svg": svg.read_text(encoding="utf-8")
        for svg in (into / "svg").rglob("picture.svg")
    }
    for base, picture, suffix in pictures:
        if picture != base and drawn[picture + suffix + ".svg"] == drawn[f"{base}{suffix}.svg"]:
            sys.exit(f"docs-pictures: {picture} looks the same as {base}; show only {base}")
    return {
        f"{picture}{suffix}.svg": recolored(drawn[f"{picture}{suffix}.svg"], suffix)
        for _, picture, suffix in pictures
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true")
    parser.add_argument("names", nargs="*", metavar="NAME")
    options = parser.parse_args()
    sources = sorted((REPO / "Snippets").glob("*/*.swift"))
    if unknown := set(options.names) - {source.stem for source in sources}:
        sys.exit(f"docs-pictures: no sample named {', '.join(sorted(unknown))}")

    drawn: dict[Path, bytes] = {}
    for source in sources:
        if options.names and source.stem not in options.names:
            continue
        module = source.parent.name
        catalog = REPO / "Sources" / module / f"{module}.docc"
        folder = catalog / "Resources" / "Pictures"
        shown = {
            name
            for page in catalog.rglob("*.md")
            for name in re.findall(r"!\[[^\]]*\]\(([^)]+)\)", page.read_text(encoding="utf-8"))
        }
        with tempfile.TemporaryDirectory() as scratch:
            for name, svg in draw(source, Path(scratch), shown).items():
                drawn[folder / name] = svg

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
