"""Tests for the coverage check of the DocC pages: views, their members, and samples."""

from __future__ import annotations

import importlib.util
import json
import os
import sys
import tempfile
import unittest
from pathlib import Path

SPEC = importlib.util.spec_from_file_location(
    "check_docs_coverage", Path(__file__).with_name("check-docs-coverage.py")
)
assert SPEC and SPEC.loader
COVERAGE = importlib.util.module_from_spec(SPEC)
sys.modules[SPEC.name] = COVERAGE
SPEC.loader.exec_module(COVERAGE)

PAGE = """# ``Kit/Box``

@Metadata {
    @PageImage(purpose: card, source: "box-card", alt: "A box.")
}

A box.

@Snippet(path: "tessera/Snippets/Kit/Boxes", slice: "plain")

## Topics

### Creating a box

- ``init(title:)``
- ``init(_:)-(Int)``
- ``init(_:)-(String)``
- ``Kit/Box/bordered()``
"""


def symbol(name: str, kind: str, *path: str, access: str = "public") -> dict:
    return {
        "identifier": {"precise": name},
        "kind": {"identifier": kind},
        "names": {"title": path[-1]},
        "pathComponents": list(path),
        "accessLevel": access,
    }


def relation(kind: str, source: str, target: str, **extra: object) -> dict:
    return {"kind": kind, "source": source, "target": target, **extra}


class CoverageTests(unittest.TestCase):
    """A scratch repository with one module, whose one view and one sample are covered."""

    def setUp(self) -> None:
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.symbols = [
            symbol("box", "swift.struct", "Box"),
            symbol("title", "swift.init", "Box", "init(title:)"),
            symbol("int", "swift.init", "Box", "init(_:)"),
            symbol("string", "swift.init", "Box", "init(_:)"),
            symbol("bordered", "swift.method", "Box", "bordered()"),
            symbol("measure", "swift.method", "Box", "measure()"),
            symbol("theme", "swift.struct", "Theme"),
        ]
        members = ("title", "int", "string", "bordered")
        self.relations = [
            relation("conformsTo", "box", COVERAGE.VIEW),
            relation("conformsTo", "theme", "s:SQ"),
            *(relation("memberOf", member, "box") for member in members),
            relation("memberOf", "measure", "box", sourceOrigin={"identifier": "requirement"}),
        ]
        self.write("Sources/Kit/Kit.docc/Extensions/Box.md", PAGE)
        self.write(
            "Snippets/Kit/Boxes.swift", "import Kit\n// snippet.plain\nBox(1)\n// snippet.end\n"
        )
        self.write(COVERAGE.EXCEPTIONS, "# Nothing.\n")
        self.write(COVERAGE.GALLERY, "# Gallery\n\n@Links {\n    - ``/Kit/Box``\n}\n")
        graph = {"module": {"name": "Tessera"}, "symbols": [], "relationships": []}
        self.write(
            "build/arm64-apple-macosx/extracted-symbols/kit/Tessera/Tessera.symbols.json",
            json.dumps(graph),
        )

    def write(self, relative: str, text: str) -> Path:
        path = self.root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        return path

    def write_graph(self, triple: str = "arm64-apple-macosx") -> Path:
        graph = {
            "module": {"name": "Kit"},
            "symbols": self.symbols,
            "relationships": self.relations,
        }
        path = f"build/{triple}/extracted-symbols/kit/Kit/Kit.symbols.json"
        return self.write(path, json.dumps(graph))

    def problems(self) -> list[str]:
        self.write_graph()
        return COVERAGE.problems(self.root / "build", self.root)

    def test_a_covered_module_passes(self) -> None:
        self.assertEqual(self.problems(), [])

    def test_a_public_view_without_a_page_is_reported(self) -> None:
        self.symbols.append(symbol("card", "swift.struct", "Card"))
        self.relations.append(relation("conformsTo", "card", COVERAGE.VIEW))
        self.assertEqual(self.problems(), ["Kit/Card has no page"])

    def test_a_view_that_is_not_public_needs_no_page(self) -> None:
        self.symbols.append(symbol("card", "swift.struct", "Card", access="internal"))
        self.relations.append(relation("conformsTo", "card", COVERAGE.VIEW))
        self.assertEqual(self.problems(), [])

    def test_a_link_outside_the_topics_does_not_count(self) -> None:
        page = PAGE.replace("- ``init(title:)``\n", "").replace("A box.", "``init(title:)``")
        self.write("Sources/Kit/Kit.docc/Extensions/Box.md", page)
        self.assertEqual(
            self.problems(), ["Kit/Box/init(title:) is not in the Topics of its view's page"]
        )

    def test_the_same_member_of_another_type_does_not_count(self) -> None:
        page = PAGE.replace("``Kit/Box/bordered()``", "``Kit/Card/bordered()``")
        self.write("Sources/Kit/Kit.docc/Extensions/Box.md", page)
        self.assertEqual(
            self.problems(), ["Kit/Box/bordered() is not in the Topics of its view's page"]
        )

    def test_each_overload_needs_its_own_link(self) -> None:
        page = PAGE.replace("- ``init(_:)-(String)``\n", "")
        self.write("Sources/Kit/Kit.docc/Extensions/Box.md", page)
        self.assertEqual(
            self.problems(), ["Kit/Box/init(_:) is not in the Topics of its view's page"]
        )

    def test_swift_typed_into_a_views_page_is_reported(self) -> None:
        for fence in ("```swift", "~~~ Swift", "```", "  - ```swift, copy", "> ```swift"):
            with self.subTest(fence):
                page = f"{PAGE}\n{fence}\nBox(1)\n{fence.strip('> -')[:3]}\n"
                self.write("Sources/Kit/Kit.docc/Extensions/Box.md", page)
                [problem] = self.problems()
                line = page.splitlines().index(fence) + 1
                self.assertIn(f"Kit/Box#swift is typed into the view's page, at line {line};", problem)

    def test_a_fence_of_another_language_is_not_swift(self) -> None:
        page = f"{PAGE}\n````text\n```\n```swift\n````\n\n```sh\nswift build\n```\n\n```a``` b\n"
        self.write("Sources/Kit/Kit.docc/Extensions/Box.md", page)
        self.assertEqual(self.problems(), [])

    def test_swift_typed_into_another_page_is_allowed(self) -> None:
        self.write("Sources/Kit/Kit.docc/Kit.md", "# ``Kit``\n\n```swift\nBox(1)\n```\n")
        self.write("Sources/Kit/Kit.docc/Theme.md", "# ``Kit/Theme``\n\n```swift\nTheme()\n```\n")
        self.assertEqual(self.problems(), [])

    def test_an_exception_covers_swift_typed_into_a_page(self) -> None:
        self.write("Sources/Kit/Kit.docc/Extensions/Box.md", f"{PAGE}\n```swift\nBox(1)\n```\n")
        self.write(COVERAGE.EXCEPTIONS, "Kit/Box#swift shows an error\n")
        self.assertEqual(self.problems(), [])

    def test_a_page_without_a_card_is_reported(self) -> None:
        page = PAGE.replace("purpose: card", "purpose: icon")
        self.write("Sources/Kit/Kit.docc/Extensions/Box.md", page)
        [problem] = self.problems()
        self.assertTrue(problem.startswith("Kit/Box#card is missing"), problem)

        self.write(COVERAGE.EXCEPTIONS, "Kit/Box#card draws nothing\n")
        self.assertEqual(self.problems(), [])

    def test_a_view_outside_the_lists_of_the_gallery_is_reported(self) -> None:
        self.write(COVERAGE.GALLERY, "# Gallery\n\nSee ``/Kit/Box``.\n")
        [problem] = self.problems()
        self.assertTrue(problem.startswith("Kit/Box#gallery is missing"), problem)

        self.write(COVERAGE.EXCEPTIONS, "Kit/Box#gallery draws nothing\n")
        self.assertEqual(self.problems(), [])

    def test_a_slice_and_a_file_that_no_page_quotes_are_reported(self) -> None:
        self.write(
            "Snippets/Kit/Boxes.swift",
            "// snippet.plain\nBox(1)\n// snippet.end\n// snippet.titled\nBox(2)\n// snippet.end\n",
        )
        self.write("Snippets/Kit/Whole.swift", "Box(3)\n")
        self.assertEqual(
            self.problems(),
            ["Snippets/Kit/Boxes#titled is on no page", "Snippets/Kit/Whole is on no page"],
        )

    def test_a_page_that_quotes_a_whole_file_quotes_its_slices(self) -> None:
        page = PAGE.replace(', slice: "plain"', "")
        self.write("Sources/Kit/Kit.docc/Extensions/Box.md", page)
        self.assertEqual(self.problems(), [])

    def test_an_exception_covers_what_is_missing(self) -> None:
        self.symbols.append(symbol("card", "swift.struct", "Card"))
        self.relations.append(relation("conformsTo", "card", COVERAGE.VIEW))
        self.write(COVERAGE.EXCEPTIONS, "Kit/Card has no page yet\n")
        self.assertEqual(self.problems(), [])

    def test_an_exception_that_is_no_longer_needed_is_reported(self) -> None:
        self.write(COVERAGE.EXCEPTIONS, "Kit/Box has no page yet\nKit/Gone was renamed\n")
        self.assertEqual(
            self.problems(),
            [
                f"{COVERAGE.EXCEPTIONS}: Kit/Box is no longer needed; delete it",
                f"{COVERAGE.EXCEPTIONS}: Kit/Gone is no longer needed; delete it",
            ],
        )

    def test_an_exception_without_a_reason_is_refused(self) -> None:
        self.write(COVERAGE.EXCEPTIONS, "Kit/Box\n")
        with self.assertRaisesRegex(ValueError, "exceptions.txt:1: Kit/Box needs a reason"):
            self.problems()

    def test_the_newest_symbol_graph_is_read(self) -> None:
        self.symbols.append(symbol("old", "swift.struct", "Old"))
        self.relations.append(relation("conformsTo", "old", COVERAGE.VIEW))
        os.utime(self.write_graph("x86_64-unknown-linux-gnu"), (1, 1))
        del self.symbols[-1], self.relations[-1]
        self.assertEqual(self.problems(), [])

    def test_a_module_without_a_symbol_graph_is_an_error(self) -> None:
        with self.assertRaisesRegex(FileNotFoundError, "no symbol graph of Kit"):
            COVERAGE.problems(self.root / "build", self.root)


if __name__ == "__main__":
    unittest.main()
