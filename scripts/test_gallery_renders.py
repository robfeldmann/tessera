"""Tests for the gallery's Current and Previous renders (`DevTools/gallery/renders.py`)."""

from __future__ import annotations

import sys
import tempfile
import unittest
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "DevTools"))

from gallery import catalog, colors, renders  # noqa: E402

GRID = ["── chars ──", "ok", "── style ──", "ab", "── legend ──", "a  fg=success", "b  fg={role}"]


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
