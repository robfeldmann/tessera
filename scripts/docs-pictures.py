#!/usr/bin/env python3
"""Draws the pictures in the DocC catalogs from the samples under `Snippets/`.

Each `Snippets/<Module>/<Name>.swift` registers the views it shows with the harness, so the
code a page quotes with `@Snippet` is the code its picture is drawn from. Every registered
application is drawn at its first viewport into `<Module>.docc/Resources/Pictures/`, three
ways: `<app>` in full colour, `<app>-mono` with no colour, and `<app>-ascii` with no colour
and ASCII glyphs. Each has a `.svg` for a light page and a `~dark.svg` for a dark one, which
DocC picks between.

    scripts/docs-pictures.py [--check] [NAME ...]

`--check` writes nothing and fails when a picture is missing, stale, or no longer drawn.
"""

import argparse
import json
import subprocess
import sys
import tempfile
from itertools import product
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
SCRATCH = REPO / ".build" / "snippets"
SWIFT = ["--only-use-versions-from-resolved-file", "--scratch-path", str(SCRATCH)]
MODES = {"": "colors=true", "-mono": "colors=none", "-ascii": "colors=none glyphs=ascii"}
THEMES = {"": "light", "~dark": "dark"}


def run(*args: object) -> str:
    result = subprocess.run(
        [str(a) for a in args], cwd=REPO, stdout=subprocess.PIPE, text=True, check=False
    )
    if result.returncode != 0:
        sys.exit(f"docs-pictures: `{args[0]} {args[1]}` failed\n{result.stdout}")
    return result.stdout


def draw(source: Path, into: Path) -> dict[str, bytes]:
    """The pictures of one sample, by file name."""
    run("swift", "build", *SWIFT, "--product", source.stem)
    program = Path(run("swift", "build", *SWIFT, "--show-bin-path").strip()) / source.stem
    for app in json.loads(run(program, "apps", "--json"))["apps"]:
        for (mode, term), (suffix, theme) in product(MODES.items(), THEMES.items()):
            (into / f"{app['name']}{mode}{suffix}.scn").write_text(
                f"app {app['name']}\nsize {app['viewports'][0]}\n"
                f"term {term} theme={theme}\nshot picture\n",
                encoding="utf-8",
            )
    run(program, "run", "--record", "--svg", into / "svg", into)
    return {
        f"{svg.parent.name}.svg": svg.read_bytes()
        for svg in (into / "svg").rglob("picture.svg")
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
        folder = REPO / "Sources" / module / f"{module}.docc" / "Resources" / "Pictures"
        with tempfile.TemporaryDirectory() as scratch:
            for name, svg in draw(source, Path(scratch)).items():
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
