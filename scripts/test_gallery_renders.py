"""Tests for the component gallery (`DevTools/gallery`): its Current and Previous renders, the
catalog it reads, the colours it resolves and its pages."""

from __future__ import annotations

import sys
import tempfile
import unittest
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "DevTools"))

from gallery import catalog, colors, pages, renders  # noqa: E402

GRID = ["── chars ──", "ok", "── style ──", "ab", "── legend ──", "a  fg=success", "b  fg={role}"]
MONOCHROME_GRID = ["── chars ──", "ok", "── style ──", "ab", "── legend ──", "a  bold", "b  dim"]


def parsed(*grids: list[str]) -> catalog.Doc:
    """A doc of one wireframe followed by `grids`."""
    fences = ["```wireframe 2x1", "ok", "```"]
    for grid in grids:
        fences += ["```text", *(line.format(role="error") for line in grid), "```"]
    with tempfile.TemporaryDirectory() as directory:
        path = Path(directory) / "sample.md"
        path.write_text("\n".join(fences), encoding="utf-8")
        original = catalog.REPO
        catalog.REPO = Path(directory)
        try:
            return catalog.parse_doc(path, "kinds", "Kinds")
        finally:
            catalog.REPO = original


class ColorsTests(unittest.TestCase):
    def setUp(self) -> None:
        self.theme = next(t for t in colors.load_themes() if t.name == "Miniwinter Dark")

    def style(self, spec: str, tier: str) -> colors.Style:
        self.assertEqual(colors.parse_spec(spec).problems, ())
        return colors.resolve(self.theme, spec, tier)

    def test_a_soft_fill_is_the_shade_of_the_reference_values(self) -> None:
        self.assertEqual(self.style("fg=soft(accent)", "derived").fg, colors.hx("#5c8488"))
        covered = self.style("fg=contrast bg=soft(accent)", "derived")
        self.assertEqual(covered.bg, colors.hx("#5c8488"))
        self.assertEqual(covered.fg, self.theme.on(covered.bg))
        self.assertFalse(covered.bold)

    def test_a_soft_fill_without_blends_is_the_normal_slot_reversed_under_a_glyph(self) -> None:
        fill = self.style("fg=soft(accent)", "slots")
        self.assertEqual((fill.fg_slot, fill.reverse), (colors.PAIR["accent"], False))
        covered = self.style("fg=contrast bg=soft(accent)", "slots")
        self.assertEqual((covered.fg_slot, covered.reverse), (colors.PAIR["accent"], True))

    def test_a_soft_fill_without_colour_is_dim_and_reversed_under_a_glyph(self) -> None:
        fill = self.style("fg=soft(accent)", "nocolor")
        self.assertEqual((fill.dim, fill.reverse), (True, False))
        covered = self.style("fg=contrast bg=soft(accent)", "nocolor")
        self.assertEqual((covered.dim, covered.reverse), (True, True))


class CatalogTests(unittest.TestCase):
    def test_a_monochrome_grid_stands_beside_the_colour_one_in_either_order(self) -> None:
        for grids in ((GRID, MONOCHROME_GRID), (MONOCHROME_GRID, GRID)):
            wire = parsed(*grids).wireframes[0]
            self.assertEqual(wire.warnings, [])
            self.assertFalse(wire.grid.is_monochrome)
            self.assertTrue(wire.monochrome.is_monochrome)

    def test_a_second_grid_of_the_same_kind_is_a_warning(self) -> None:
        for grid in (GRID, MONOCHROME_GRID):
            self.assertEqual(len(parsed(grid, grid).wireframes[0].warnings), 1)


class PagesTests(unittest.TestCase):
    def test_a_monochrome_grid_is_drawn_under_its_wireframe(self) -> None:
        theme = colors.load_themes()[0]
        for grids, drawn in (((GRID,), False), ((GRID, MONOCHROME_GRID), True)):
            doc = parsed(*grids)
            text = pages.entry_html(doc, doc.wireframes[0], theme)
            self.assertEqual("<figcaption>NO_COLOR</figcaption>" in text, drawn)

    def test_every_sample_of_the_tokens_page_is_drawn(self) -> None:
        self.assertNotIn("Sample missing", pages.tokens_page("derived"))


class RendersTests(unittest.TestCase):
    def setUp(self) -> None:
        self.theme = colors.load_themes()[0]

    def picture(self, role: str) -> str:
        body = [line.format(role=role) for line in GRID]
        return renders.picture(([], body), self.theme, "x")

    def test_a_change_of_colour_alone_changes_the_picture(self) -> None:
        self.assertNotEqual(self.picture("error"), self.picture("success"))

    def test_a_picture_is_one_svg_element(self) -> None:
        text = self.picture("error")
        self.assertTrue(text.startswith("<svg "))
        self.assertTrue(text.endswith("</svg>\n"))

    def test_the_styled_grid_is_preferred_over_the_text_golden(self) -> None:
        rows, body = renders.recorded("row", "flex-sizing", "80", None)
        self.assertEqual(rows, [])
        self.assertIsNotNone(body)

    def test_a_missing_drawing_is_none(self) -> None:
        self.assertIsNone(renders.recorded("row", "no-such-state", "80", None))
        self.assertIsNone(renders.drawing("Examples/KindGoldens/row/none/80.txt", "HEAD"))

    def test_a_build_writes_a_pair_for_each_matched_wireframe_and_lists_the_rest(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            original = renders.BUILD
            renders.BUILD = Path(directory)
            try:
                report = renders.build(["row"], "HEAD", self.theme)
            finally:
                renders.BUILD = original
            doc = next(doc for doc in catalog.load() if doc.slug == "kind-row")
            matched = {f"row/{wire.key}" for wire in doc.wireframes} - set(report.unmatched_fences)
            self.assertTrue(matched)
            files = sorted(path.name for path in (Path(directory) / "kind-row").glob("*.svg"))
            self.assertEqual(len(files), 2 * len(matched))
            self.assertEqual(report.fences, len(doc.wireframes))
            self.assertIn("flex-sizing-80-current.svg", files)
            self.assertIn("flex-sizing-80-previous.svg", files)


if __name__ == "__main__":
    unittest.main()
