"""Tests for the front page of the merged documentation."""

from __future__ import annotations

import importlib.util
import json
import sys
import tempfile
import unittest
from pathlib import Path

SPEC = importlib.util.spec_from_file_location(
    "docs_front_page", Path(__file__).with_name("docs-front-page.py")
)
assert SPEC and SPEC.loader
FRONT_PAGE = importlib.util.module_from_spec(SPEC)
sys.modules[SPEC.name] = FRONT_PAGE
SPEC.loader.exec_module(FRONT_PAGE)

OWN = "doc://TesseraDocs/documentation/TesseraDocs"
OTHER = "doc://TesseraCore/documentation/TesseraCore"


class FrontPageTests(unittest.TestCase):
    """An archive as `docc merge` leaves it, with one other module."""

    def setUp(self) -> None:
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.archive = Path(temp.name)
        page = {
            "identifier": {"url": OWN},
            "variants": [{"paths": ["/documentation/tesseradocs"]}],
            "references": {
                f"{OWN}#Overview": {"url": "/documentation/tesseradocs#Overview"},
                OTHER: {"url": "/documentation/tesseracore"},
            },
        }
        # DocC escapes each slash.
        self.write("data/documentation/tesseradocs.json", json.dumps(page).replace("/", "\\/"))
        self.write("data/documentation/tesseradocs.md", '"/documentation/TesseraDocs"\n# Tessera\n')
        self.write("data/documentation.json", '{"title": "made by docc merge"}')
        self.write("documentation/tesseradocs/index.html", "")
        modules = [
            {"path": "/documentation/tesseracore"},
            {"path": "/documentation/tesseradocs"},
        ]
        root = {"path": "/documentation", "children": modules}
        self.write("index/index.json", json.dumps({"interfaceLanguages": {"swift": [root]}}))

    def write(self, relative: str, text: str) -> None:
        path = self.archive / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")

    def read(self, relative: str) -> str:
        return (self.archive / relative).read_text(encoding="utf-8")

    def test_the_page_takes_the_place_of_the_list_of_modules(self) -> None:
        FRONT_PAGE.set_front_page(self.archive)
        page = json.loads(self.read("data/documentation.json"))
        self.assertEqual(page["identifier"]["url"], "doc://TesseraDocs/documentation")
        self.assertEqual(page["variants"], [{"paths": ["/documentation"]}])
        self.assertEqual(
            page["references"]["doc://TesseraDocs/documentation#Overview"],
            {"url": "/documentation#Overview"},
        )
        self.assertEqual(page["references"][OTHER], {"url": "/documentation/tesseracore"})
        self.assertEqual(self.read("data/documentation.md"), '"/documentation"\n# Tessera\n')

    def test_the_page_has_a_button_to_the_repository(self) -> None:
        FRONT_PAGE.set_front_page(self.archive)
        page = json.loads(self.read("data/documentation.json"))
        target = page["sampleCodeDownload"]["action"]["identifier"]
        self.assertEqual(page["references"][target]["url"], FRONT_PAGE.REPOSITORY)

    def test_the_module_is_gone_from_the_archive_and_the_sidebar(self) -> None:
        FRONT_PAGE.set_front_page(self.archive)
        self.assertEqual([p for p in self.archive.rglob("tesseradocs*")], [])
        root = json.loads(self.read("index/index.json"))["interfaceLanguages"]["swift"][0]
        self.assertEqual(root["children"], [{"path": "/documentation/tesseracore"}])

    def test_an_archive_without_the_page_is_refused_and_left_alone(self) -> None:
        (self.archive / "data/documentation/tesseradocs.md").unlink()
        with self.assertRaisesRegex(FRONT_PAGE.FrontPageError, "tesseradocs.md is missing"):
            FRONT_PAGE.set_front_page(self.archive)
        self.assertEqual(self.read("data/documentation.json"), '{"title": "made by docc merge"}')


if __name__ == "__main__":
    unittest.main()
