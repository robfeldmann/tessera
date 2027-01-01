"""Tests for the view coverage page: what gets a row, what each column says, and what fails."""

from __future__ import annotations

import contextlib
import importlib.util
import io
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

COVERAGE_PATH = Path(__file__).with_name("view_coverage.py")
SPEC = importlib.util.spec_from_file_location("view_coverage", COVERAGE_PATH)
assert SPEC and SPEC.loader
coverage = importlib.util.module_from_spec(SPEC)
# `dataclass` looks its module up here.
sys.modules[SPEC.name] = coverage
SPEC.loader.exec_module(coverage)

API = """\
Card  : View
Card  struct Card<Content> where Content : View
Content  : View
Content  protocol Content : View
Glue  : View
Glue  struct Glue
Plain  struct Plain
Toasts  final class Toasts
"""

FILES = {
    "api/TesseraWidgets.txt": API,
    "scripts/view-coverage-exceptions.txt": "# note\nGlue is what the builder makes\n",
    "scripts/docs-coverage-exceptions.txt": "",
    "docs/design/kinds/card.md": "---\nswift: Card\n---\n\n# Card\n",
    "docs/design/kinds/toast.md": "---\nswift: Toast\ncomponent: Toasts\n---\n\n# Toast\n",
    "docs/design/widgets/form.md": "---\nswift: Form\n---\n\n# Form\n",
    "Sources/TesseraWidgets/TesseraWidgets.docc/Extensions/Card.md": (
        "# ``TesseraWidgets/Card``\n\n@Metadata {\n"
        '  @PageImage(purpose: card, source: "card-card", alt: "A card.")\n}\n'
    ),
    "Sources/Tessera/Tessera.docc/Gallery.md": (
        "# Gallery\n\n@Links(visualStyle: detailedGrid) {\n"
        "  - ``/TesseraWidgets/Card``\n}\n"
    ),
    "Examples/Sources/DemoSupport/Demos.swift": (
        "public enum Demos {\n"
        "  static let handMade: [any Demo.Type] = [\n    CardDemo.self,\n  ]\n}\n"
    ),
    "Examples/Sources/DemoSupport/CardDemo.swift": (
        "final class CardDemo: Demo {\n"
        '  static let name = "cards"\n  static let views = ["Card"]\n}\n'
    ),
}

# Stands in for `iwe normalize -k design/coverage`: refuses any other arguments.
FAKE_IWE = """\
import sys

if sys.argv[1:] != ["normalize", "-k", "design/coverage"]:
    sys.exit("unexpected arguments: " + " ".join(sys.argv[1:]))
"""


class ViewCoverageTests(unittest.TestCase):
    def setUp(self) -> None:
        scratch = tempfile.TemporaryDirectory()
        self.addCleanup(scratch.cleanup)
        self.root = Path(scratch.name)
        for path, text in FILES.items():
            self.write(path, text)

    def write(self, path: str, text: str) -> None:
        (self.root / path).parent.mkdir(parents=True, exist_ok=True)
        (self.root / path).write_text(text, encoding="utf-8")

    def rows(self) -> tuple[dict[str, coverage.Row], list[str]]:
        rows, _, errors = coverage.load(self.root)
        return {row.name: row for row in rows}, errors

    def run_main(self, *argv: str) -> int:
        fake = self.root / "iwe.py"
        fake.write_text(FAKE_IWE, encoding="utf-8")
        with (
            mock.patch.object(
                coverage.kinds, "iwe_command", lambda: [sys.executable, str(fake)]
            ),
            contextlib.redirect_stdout(io.StringIO()),
            contextlib.redirect_stderr(io.StringIO()),
        ):
            return coverage.main(list(argv), self.root)

    def test_rows_are_public_view_structs_and_designed_views(self) -> None:
        rows, errors = self.rows()
        self.assertEqual(errors, [])
        # Not `Content`, a protocol, `Glue`, excepted, or `Plain`, no view.
        self.assertEqual(sorted(rows), ["Card", "Form", "Toasts"])
        self.assertEqual(rows["Toasts"].module, "TesseraWidgets")
        self.assertIsNone(rows["Form"].module)

    def test_columns_read_the_page_and_the_demos(self) -> None:
        rows, _ = self.rows()
        self.assertEqual(rows["Card"].documentation, [])
        self.assertEqual(rows["Card"].demos, ["cards"])
        self.assertEqual(rows["Toasts"].documentation, ["no page"])

    def test_a_page_without_card_or_gallery_entry_says_so(self) -> None:
        self.write(
            "Sources/TesseraWidgets/TesseraWidgets.docc/Extensions/Card.md",
            "# ``TesseraWidgets/Card``\n",
        )
        self.write("Sources/Tessera/Tessera.docc/Gallery.md", "# Gallery\n")
        rows, _ = self.rows()
        self.assertEqual(
            rows["Card"].documentation, ["no picture", "not in the gallery"]
        )

    def test_a_view_on_another_views_page_has_that_page(self) -> None:
        self.write(
            "scripts/docs-coverage-exceptions.txt",
            "TesseraWidgets/Toasts is on the Card page\n",
        )
        rows, _ = self.rows()
        self.assertEqual(rows["Toasts"].documentation, [])

    def test_names_that_are_no_view_fail(self) -> None:
        self.write(
            "Examples/Sources/DemoSupport/CardDemo.swift",
            "final class CardDemo: Demo {\n"
            '  static let name = "cards"\n  static let views = ["Crad"]\n}\n',
        )
        self.write(coverage.KIT, "Card\nIcon/check\nPanel\n")
        _, errors = self.rows()
        self.assertEqual(
            errors,
            [
                "demo `cards` names Crad, which is no view",
                f"{coverage.KIT}: Panel is no view",
            ],
        )

    def test_the_kit_listing_fills_its_column(self) -> None:
        self.write(coverage.KIT, "# written from the kit\n\nForm\nIcon/check\n")
        rows, errors = self.rows()
        self.assertEqual(errors, [])
        self.assertEqual(coverage.kit_cell(rows["Form"], True), "yes")
        self.assertEqual(coverage.kit_cell(rows["Card"], True), "none")

    def test_a_reason_that_contradicts_a_demo_fails(self) -> None:
        self.write(
            "docs/design/kinds/card.md",
            "---\nswift: Card\nno_demo: it is a frame\n---\n\n# Card\n",
        )
        _, errors = self.rows()
        self.assertEqual(
            errors, ["demo `cards` names Card, which says a demo does not apply"]
        )

    def test_check_fails_until_a_changed_demo_name_is_rendered(self) -> None:
        self.assertEqual(self.run_main(), 0)
        self.assertEqual(self.run_main("--check"), 0)
        self.write(
            "Examples/Sources/DemoSupport/CardDemo.swift",
            "final class CardDemo: Demo {\n"
            '  static let name = "deck"\n  static let views = ["Card"]\n}\n',
        )
        self.assertEqual(self.run_main("--check"), 1)


if __name__ == "__main__":
    unittest.main()
