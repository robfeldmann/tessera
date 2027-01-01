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
"""


def symbol(name: str, kind: str, *path: str, access: str = "public") -> dict:
    return {
        "identifier": {"precise": name},
        "kind": {"identifier": kind},
        "names": {"title": path[-1]},
        "pathComponents": list(path),
        "accessLevel": access,
        "declarationFragments": [{"spelling": f"{name} "}, {"spelling": path[-1]}],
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
        # What DocC made of the page: the members its Topics link, and its blocks of code.
        self.topics = list(members)
        self.code: list[tuple[str | None, list[str]]] = [("swift", ["Box(1)"])]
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
        self.write_graph("Tessera", [], [])
        for module in ("Kit", "Tessera"):
            self.write_front_page(module, "icon", "card")

    def write_front_page(self, module: str, *purposes: str) -> None:
        """A module's front page with these pictures, and the files of both."""
        catalog = f"Sources/{module}/{module}.docc"
        images = "".join(
            f'    @PageImage(purpose: {purpose}, source: "{purpose}-art", alt: "A fox (red).")\n'
            for purpose in purposes
        )
        self.write(f"{catalog}/{module}.md", f"# ``{module}``\n\n@Metadata {{\n{images}}}\n")
        for purpose in ("icon", "card"):
            self.write(f"{catalog}/Resources/{purpose}-art.png", "")

    def write(self, relative: str, text: str) -> Path:
        path = self.root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        return path

    def write_graph(
        self, name: str, symbols: list, relations: list, triple: str = "arm64-apple-macosx"
    ) -> Path:
        module = name.split("@")[0]
        graph = {"module": {"name": module}, "symbols": symbols, "relationships": relations}
        path = f"build/{triple}/extracted-symbols/kit/{module}/{name}.symbols.json"
        return self.write(path, json.dumps(graph))

    def write_kit(self, triple: str = "arm64-apple-macosx") -> Path:
        return self.write_graph("Kit", self.symbols, self.relations, triple)

    def write_page(self) -> None:
        """The page of `Box` as DocC writes it, with a group of its own for every member."""
        folder = "archives/Kit.doccarchive/data/documentation/kit"
        members = [symbol for symbol in self.symbols if symbol["pathComponents"][0] == "Box"]
        names = [member["identifier"]["precise"] for member in members]
        for name in names:
            self.write(f"{folder}/box/{name}.json", json.dumps({"metadata": {"externalID": name}}))
        listings = [
            {"type": "codeListing", "syntax": syntax, "code": code} for syntax, code in self.code
        ]
        page = {
            "topicSections": [
                {"title": "Creating a box", "identifiers": self.topics},
                {"title": "Initializers", "identifiers": names, "generated": True},
            ],
            "references": {name: {"url": f"/documentation/kit/box/{name}"} for name in names},
            "primaryContentSections": [
                {"kind": "content", "content": [{"type": "aside", "content": listings}]}
            ],
        }
        self.write(f"{folder}/box.json", json.dumps(page))

    def problems(self) -> list[str]:
        self.write_kit()
        self.write_page()
        return COVERAGE.problems(self.root / "build", self.root / "archives", self.root)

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

    def test_a_member_the_topics_leave_to_docc_is_reported(self) -> None:
        self.topics.remove("title")
        self.assertEqual(
            self.problems(),
            ["Kit/Box/init(title:) is not in the Topics of its view's page: title init(title:)"],
        )

    def test_the_overload_without_a_link_is_named(self) -> None:
        self.topics.remove("string")
        self.assertEqual(
            self.problems(),
            ["Kit/Box/init(_:) is not in the Topics of its view's page: string init(_:)"],
        )

    def test_a_modifier_of_every_view_needs_its_name_on_some_page(self) -> None:
        self.symbols.append(symbol("id", "swift.method", "View", "id(_:)"))
        self.relations.append(relation("memberOf", "id", COVERAGE.VIEW))
        self.write("Sources/Kit/Kit.docc/Ids.md", "# Ids\n\nA `grid(_:)`.\n")
        self.assertEqual(
            self.problems(), ["TesseraCore/View/id(_:) is named on no page: id id(_:)"]
        )

        self.write("Sources/Kit/Kit.docc/Ids.md", "# Ids\n\nCall `id(_:)`.\n")
        self.assertEqual(self.problems(), [])

    def test_what_a_module_adds_to_the_types_of_another_is_reported(self) -> None:
        self.write_graph(
            "Tessera@Kit",
            [
                symbol("extension", "swift.extension", "Box"),
                symbol("glow", "swift.method", "Box", "glow()"),
                symbol("lid", "swift.struct", "Box", "Lid"),
                symbol("bold", "swift.method", "Theme", "bold()"),
            ],
            [
                relation("extensionTo", "extension", "box"),
                relation("conformsTo", "extension", COVERAGE.VIEW),
                relation("memberOf", "glow", "extension"),
                relation("conformsTo", "lid", COVERAGE.VIEW),
                relation("memberOf", "bold", "theme"),
            ],
        )
        self.assertEqual(
            self.problems(),
            ["Tessera/Kit/Box/Lid has no page", "Kit/Box/glow() is named on no page: glow glow()"],
        )

    def test_code_typed_into_a_views_page_is_reported(self) -> None:
        for language in ("swift", "swift5", "swift, copy", None):
            with self.subTest(language):
                self.code = [("swift", ["Box(1)"]), (language, ["", "  Box(2)", "Box(3)"])]
                [problem] = self.problems()
                self.assertIn(
                    "Kit/Box#code is typed into the view's page, in the block that begins `Box(2)`;",
                    problem,
                )

        self.write(COVERAGE.EXCEPTIONS, "Kit/Box#code shows an error\n")
        self.assertEqual(self.problems(), [])

    def test_the_other_languages_may_be_typed(self) -> None:
        self.code = [("sh", ["swift build"]), ("text", ["Box(2)"])]
        self.assertEqual(self.problems(), [])

    def test_a_quote_may_leave_out_the_markers_and_the_indentation_of_its_sample(self) -> None:
        self.write(
            "Snippets/Kit/Boxes.swift",
            "// snippet.plain\n  VStack {\n    // snippet.hide\n    Secret()\n"
            "    // snippet.show\n    Box(1)\n  }\n// snippet.end\n",
        )
        self.code = [("swift", ["VStack {", "  Box(1)", "}"])]
        self.assertEqual(self.problems(), [])

    def test_a_page_without_a_card_is_reported(self) -> None:
        page = PAGE.replace("purpose: card", "purpose: icon")
        self.write("Sources/Kit/Kit.docc/Extensions/Box.md", page)
        [problem] = self.problems()
        self.assertTrue(problem.startswith("Kit/Box#card is missing"), problem)

        self.write(COVERAGE.EXCEPTIONS, "Kit/Box#card draws nothing\n")
        self.assertEqual(self.problems(), [])

    def test_a_module_without_an_icon_or_a_card_is_reported(self) -> None:
        for missing, present in {"icon": "card", "card": "icon"}.items():
            with self.subTest(missing):
                self.write_front_page("Kit", present)
                [problem] = self.problems()
                self.assertTrue(problem.startswith(f"Kit#{missing} is missing"), problem)
                self.assertIn(f'source: "kit-{missing}"', problem)

        self.write(COVERAGE.EXCEPTIONS, "Kit#card has no art yet\n")
        self.assertEqual(self.problems(), [])

    def test_a_module_without_a_front_page_is_reported(self) -> None:
        (self.root / "Sources/Kit/Kit.docc/Kit.md").unlink()
        found = [problem.split()[0] for problem in self.problems()]
        self.assertEqual(found, ["Kit#icon", "Kit#card"])

    def test_a_module_picture_that_the_catalog_lacks_is_reported(self) -> None:
        (self.root / "Sources/Kit/Kit.docc/Resources/icon-art.png").unlink()
        [problem] = self.problems()
        self.assertTrue(problem.startswith('Kit#icon has no picture "icon-art"'), problem)
        self.assertIn("mise run docs:animals Kit", problem)

    def test_a_module_picture_may_have_an_extension_or_only_a_variant(self) -> None:
        page = self.root / "Sources/Kit/Kit.docc/Kit.md"
        original = page.read_text(encoding="utf-8")
        page.write_text(original.replace('"icon-art"', '"icon-art.png"'), encoding="utf-8")
        self.assertEqual(self.problems(), [])

        page.write_text(original, encoding="utf-8")
        resources = self.root / "Sources/Kit/Kit.docc/Resources"
        picture = resources / "icon-art.png"
        for variant in ("icon-art~dark.png", "icon-art@2x.png", "icon-art~dark@2x.png"):
            with self.subTest(variant):
                picture = picture.rename(resources / variant)
                self.assertEqual(self.problems(), [])

    def test_a_card_that_docc_does_not_see_is_reported(self) -> None:
        image = '@PageImage(purpose: card, source: "box-card", alt: "A box.")'
        for name, page in {
            "outside @Metadata": f"# ``Kit/Box``\n\n@Metadata {{\n}}\n\n{image}\n",
            "in a comment": f"# ``Kit/Box``\n\n@Metadata {{\n    <!-- {image} -->\n}}\n",
        }.items():
            with self.subTest(name):
                snippet = '@Snippet(path: "tessera/Snippets/Kit/Boxes", slice: "plain")\n'
                self.write("Sources/Kit/Kit.docc/Extensions/Box.md", f"{page}\n{snippet}")
                [problem] = self.problems()
                self.assertTrue(problem.startswith("Kit/Box#card is missing"), problem)
                self.assertIn('@PageImage(purpose: card, source: "box-card"', problem)

    def test_a_gallery_line_that_docc_does_not_see_is_reported(self) -> None:
        line = "- ``/Kit/Box``"
        for name, gallery in {
            "in a comment": f"@Links {{\n    <!--\n    {line}\n    -->\n}}\n",
            "in a fence": f"```text\n@Links {{\n    {line}\n}}\n```\n",
            "outside @Links": f"@Links {{\n}}\n\n{line}\n",
        }.items():
            with self.subTest(name):
                self.write(COVERAGE.GALLERY, f"# Gallery\n\n{gallery}")
                [problem] = self.problems()
                self.assertTrue(problem.startswith("Kit/Box#gallery is missing"), problem)
                self.assertTrue(problem.endswith(line), problem)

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
        os.utime(self.write_kit("x86_64-unknown-linux-gnu"), (1, 1))
        del self.symbols[-1], self.relations[-1]
        self.assertEqual(self.problems(), [])

    def test_a_module_without_a_symbol_graph_is_an_error(self) -> None:
        with self.assertRaisesRegex(FileNotFoundError, "no symbol graph of Kit"):
            COVERAGE.problems(self.root / "build", self.root / "archives", self.root)


if __name__ == "__main__":
    unittest.main()
