# /// script
# requires-python = ">=3.13,<3.14"
# dependencies = ["numpy==2.6.0", "scipy==1.18.1", "shapely==2.2.0"]
# ///
"""Draw the mosaic animal of a module: the card and the icon of its DocC front page.

    mise run docs:animals TesseraLocales

The function of the module in `creatures.py` draws the animal. Its pictures go to the Resources
of the module's catalog, as SVG and PNG, under the names that the page's @PageImage lines give.
The tiles are cut from a seed, the module's name, so the same drawing gives the same picture.
Another version of a library can cut some tiles differently, as in the cards of Tessera and
TesseraTerminalInput, so draw only the module whose animal is new or changed.
"""

from __future__ import annotations

import argparse
import importlib.util
import subprocess
import sys
from pathlib import Path

import numpy as np
from creatures import C as CREATURES
from mosaic import LAB, A, Piece, box, comps, hex2lab, svg, tiles, unary_union

REPO = Path(__file__).resolve().parents[2]

# The check that wants these pictures, which reads a page's @PageImage lines.
_SPEC = importlib.util.spec_from_file_location(
    "check_docs_coverage", REPO / "scripts/check-docs-coverage.py"
)
assert _SPEC and _SPEC.loader
docs_coverage = importlib.util.module_from_spec(_SPEC)
sys.modules[_SPEC.name] = docs_coverage
_SPEC.loader.exec_module(docs_coverage)

# The three shades of an icon, dark to light, by the stone of its card's ground.
RAMP = {
    "orange": ("#c2410f", "#ee5a24", "#ff8a4c"),
    "lapis": ("#2a5bc4", "#3f7de8", "#74a9f7"),
    "violet": ("#6a3ab5", "#8b5bd6", "#b08df0"),
    "fern": ("#1f7f50", "#2f9e66", "#62c48f"),
}


def card(name: str) -> str:
    """The animal on its ground."""
    piece = CREATURES[name]()
    return svg(piece, tiles(piece), piece.ground["grout"], name)


def icon(name: str) -> str:
    """The same animal without scenery, in larger tiles and the shades of its layer.

    The ground is transparent, and the eye is a hole in the animal.
    """
    size, margin, grout = 250, 5, 1.8
    piece = CREATURES[name]()
    # The peacock's card cuts its neck off at the lower edge, so its icon ends above that.
    frame = box(0, 0, piece.w, 652 if name == "TesseraLayout" else piece.h)
    layers = [
        dict(
            layer,
            g=layer["g"].intersection(frame),
            c=layer["icon"] if isinstance(layer["icon"], str) else layer["c"],
        )
        for layer in piece.layers
        if layer["icon"]
    ]
    left, top, right, bottom = unary_union([layer["g"] for layer in layers]).bounds
    scale = (size - 2 * margin) / max(right - left, bottom - top)
    dx = (size - (left + right) * scale) / 2
    dy = (size - (top + bottom) * scale) / 2

    small = Piece(f"{name}-icon", piece.ground, size, size)
    eyes = []
    for layer in layers:
        shape = A.translate(A.scale(layer["g"], scale, scale, origin=(0, 0)), dx, dy)
        if layer["eye"]:
            eyes.append(A.scale(shape, 1.15, 1.15).buffer(0))
            small.add(eyes[-1], "ink", flat=True, vary=0, eye=True)
            continue
        if not layer["flat"]:
            shape = shape.buffer(1.3)
        color = layer["c"]
        if callable(color):
            # The color is a function of a place on the card.
            color = lambda x, y, c=color: c((x - dx) / scale, (y - dy) / scale)
        thin = layer["flat"] or shape.buffer(-3).is_empty
        small.add(shape, color, flat=(thin and shape.area < 260) or shape.area < 900, vary=0.012)
    holes = unary_union(eyes)

    lightness = [
        LAB[layer["c"]][0] for layer in layers if not callable(layer["c"]) and not layer["eye"]
    ] or [0.5, 0.8]
    darkest, lightest = min(lightness), max(lightness)
    ramp = [hex2lab(shade) for shade in RAMP[piece.ground["cell"]]]
    stones = []
    for tile, lab in tiles(small, s=14.5, grout=grout, ground=False):
        if not holes.is_empty and holes.buffer(0.2).contains(tile):
            continue
        spread = lightest - darkest
        place = (lab[0] - darkest) / spread if spread > 0.06 else 0.5
        place = np.clip(place, 0, 1) * 2
        step = min(1, int(place))
        stones.append((tile, ramp[step] * (1 - (place - step)) + ramp[step + 1] * (place - step)))

    # Half-clear grout: the outline of the animal, under its tiles.
    body = unary_union([layer["g"] for layer in small.layers if not layer["eye"]])
    figure = body.difference(holes).simplify(0.3)
    outline = "".join(
        "M" + "L".join("%.1f %.1f" % point for point in ring.coords[:-1]) + "z"
        for part in comps(figure)
        for ring in (part.exterior, *part.interiors)
    )
    grout_path = (
        f'<path fill="{RAMP[piece.ground["cell"]][1]}" fill-opacity=".5" '
        f'fill-rule="evenodd" d="{outline}"/>\n'
    )
    return svg(small, stones, None, name).replace("</title>\n", "</title>\n" + grout_path, 1)


def picture_name(name: str, purpose: str) -> str:
    """The name the module's page gives its card or its icon."""
    page = REPO / f"Sources/{name}/{name}.docc/{name}.md"
    if source := docs_coverage.page_image(page.read_text(encoding="utf-8"), purpose):
        return source.removesuffix(".png")
    raise SystemExit(f"{page.relative_to(REPO)} names no {purpose}; add its @PageImage line first")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("module", nargs="+", choices=sorted(CREATURES), metavar="module")
    for name in parser.parse_args().module:
        for purpose, draw in (("card", card), ("icon", icon)):
            resources = REPO / f"Sources/{name}/{name}.docc/Resources"
            picture = picture_name(name, purpose)
            source = resources / f"{picture}-source.svg"
            source.write_text(draw(name), encoding="utf-8")
            png = resources / f"{picture}.png"
            subprocess.run(["rsvg-convert", source, "-o", png], check=True)
            print(png.relative_to(REPO))
    return 0


if __name__ == "__main__":
    sys.exit(main())
