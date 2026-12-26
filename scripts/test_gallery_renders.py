"""Tests for the component gallery (`DevTools/gallery`): its Current and Previous renders, the
colours it resolves and its pages."""

from __future__ import annotations

import sys
import tempfile
import unittest
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "DevTools"))

from gallery import catalog, colors, pages, renders  # noqa: E402

GRID = ["── chars ──", "ok", "── style ──", "ab", "── legend ──", "a  fg=success", "b  fg={role}"]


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


class PagesTests(unittest.TestCase):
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
