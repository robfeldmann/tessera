"""Unit tests for the target-import checker."""

from __future__ import annotations

import importlib.util
import io
import tempfile
import unittest
from contextlib import redirect_stderr
from pathlib import Path
from unittest import mock

CHECKER_PATH = Path(__file__).with_name("check-target-imports.py")
SPEC = importlib.util.spec_from_file_location("check_target_imports", CHECKER_PATH)
assert SPEC and SPEC.loader
checker = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(checker)


def target(name: str, sources: dict[str, str], root: Path, **extra: object) -> dict:
    directory = root / name
    directory.mkdir(parents=True, exist_ok=True)
    for file, text in sources.items():
        (directory / file).write_text(text)
    return {
        "name": name,
        "type": extra.pop("type", "library"),
        "path": name,
        "sources": list(sources),
        **extra,
    }


class ImportScannerTests(unittest.TestCase):
    def test_every_import_form_counts(self) -> None:
        text = "\n".join(
            [
                "import A",
                "@testable import B",
                "@_spi(Looks) import C",
                "import struct D.Type",
                "public import E",
                "@_exported import F",
                "  internal import G",
            ]
        )
        self.assertEqual(checker.imports_in(text), set("ABCDEFG"))

    def test_an_import_in_a_comment_or_a_string_does_not_count(self) -> None:
        text = '''import Real
/* import InBlock
   /* import Nested */
   import StillComment */
// import InLine
let a = """
import InString
"""
let b = "import Inline"
let c = #"""
import InRaw
"""#
import Trailing
'''
        self.assertEqual(checker.imports_in(text), {"Real", "Trailing"})

    def test_an_escaped_quote_does_not_end_a_string(self) -> None:
        text = 'let a = "say \\"hi\\""\nimport Real\n'
        self.assertEqual(checker.imports_in(text), {"Real"})


class PackageCheckTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)

    def test_a_gap_is_reported_and_a_declared_import_is_not(self) -> None:
        package = {
            "targets": [
                target("Lib", {"a.swift": "import Other\nimport Declared"}, self.root,
                       target_dependencies=["Declared"]),
                target("Other", {"o.swift": ""}, self.root),
                target("Declared", {"d.swift": "import Lib"}, self.root),
            ]
        }
        self.assertEqual(
            checker.check_package(self.root, package),
            ["Lib: imports Other, not declared", "Declared: imports Lib, not declared"],
        )

    def test_binary_targets_and_system_modules_are_skipped(self) -> None:
        package = {
            "targets": [
                target("Lib", {"a.swift": "import Foundation"}, self.root),
                {"name": "Bin", "type": "binary", "path": "Bin"},
            ]
        }
        self.assertEqual(checker.check_package(self.root, package), [])

    def test_a_product_dependency_declares_a_module(self) -> None:
        package = {
            "targets": [
                target("Lib", {"a.swift": "import Prod"}, self.root,
                       product_dependencies=["Prod"]),
                target("Prod", {"p.swift": ""}, self.root),
            ]
        }
        self.assertEqual(checker.check_package(self.root, package), [])


class ExamplesTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.package = {
            "products": [{"name": "Tessera"}, {"name": "TesseraTerminal"}],
            "targets": [
                {"name": "Tessera", "target_dependencies": ["TesseraWidgets"]},
                {"name": "TesseraTerminal"},
                {"name": "TesseraWidgets"},
                {"name": "TesseraTerminalANSI"},
                {"name": "TesseraTerminalBuffer"},
            ],
        }

    def examples(self, name: str, source: str, **extra: object) -> dict:
        return {"targets": [target(name, {"a.swift": source}, self.root, **extra)]}

    def test_a_root_product_must_be_declared(self) -> None:
        examples = self.examples("Demo", "import TesseraTerminal")
        self.assertEqual(
            checker.check_examples(self.root, examples, self.package),
            ["Demo: imports TesseraTerminal, not declared"],
        )

    def test_a_facade_dependency_is_reached_through_the_facade(self) -> None:
        examples = self.examples("Demo", "import TesseraWidgets", product_dependencies=["Tessera"])
        self.assertEqual(checker.check_examples(self.root, examples, self.package), [])

    def test_the_named_exception_passes_and_a_second_such_import_fails(self) -> None:
        named = self.examples("Phase3ProtocolsDemo", "import TesseraTerminalANSI")
        self.assertEqual(checker.check_examples(self.root, named, self.package), [])
        other = self.examples("OtherDemo", "import TesseraTerminalANSI")
        self.assertEqual(
            checker.check_examples(self.root, other, self.package),
            ["OtherDemo: imports TesseraTerminalANSI, not declared"],
        )
        second = self.examples("Phase3ProtocolsDemo", "import TesseraTerminalBuffer")
        self.assertEqual(
            checker.check_examples(self.root, second, self.package),
            ["Phase3ProtocolsDemo: imports TesseraTerminalBuffer, not declared"],
        )


class HiddenKindsTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)

    def source(self, path: str, text: str) -> None:
        source = self.root / path
        source.parent.mkdir(parents=True, exist_ok=True)
        source.write_text(text)

    def test_the_attribute_fails_in_every_tree(self) -> None:
        self.source("Sources/A.swift", "\n@_spi(Kinds) public struct A {}\n")
        self.source("Tests/B.swift", "@_spi(Kinds) @testable import Tessera\n")
        self.source("Snippets/C.swift", "@_spi(Looks) @_spi( Kinds ) import Tessera\n")
        self.source("Examples/D.swift", "// Write `@_spi(Kinds)` here.\n")
        self.source("Sources/E.docc/E.md", "Import it with `@_spi(Kinds)`.\n")
        found = [gap.split(": ")[0] for gap in checker.check_hidden_kinds(self.root)]
        self.assertEqual(
            found,
            [
                "Sources/A.swift:2",
                "Sources/E.docc/E.md:1",
                "Tests/B.swift:1",
                "Snippets/C.swift:1",
                "Examples/D.swift:1",
            ],
        )

    def test_another_group_and_a_build_folder_pass(self) -> None:
        self.source("Sources/A.swift", "@_spi(Looks) import TesseraWidgets\n")
        self.source("Examples/.build/B.swift", "@_spi(Kinds) import Tessera\n")
        self.assertEqual(checker.check_hidden_kinds(self.root), [])


class MainTests(unittest.TestCase):
    def run_main(self, root: dict, examples: dict, root_gaps: list[str] | None = None) -> tuple[int, str]:
        stderr = io.StringIO()
        with (
            mock.patch.object(checker, "describe", side_effect=[root, examples]),
            mock.patch.object(checker, "check_package", return_value=root_gaps or []),
            mock.patch.object(checker, "check_examples", return_value=[]),
            mock.patch.object(checker, "check_hidden_kinds", return_value=[]),
            redirect_stderr(stderr),
        ):
            return checker.main([]), stderr.getvalue()

    def test_a_gap_prints_and_exits_1(self) -> None:
        code, err = self.run_main({}, {}, ["T: imports X, not declared"])
        self.assertEqual((code, err), (1, "T: imports X, not declared\n"))

    def test_no_gap_exits_0(self) -> None:
        self.assertEqual(self.run_main({}, {})[0], 0)

    def test_a_failing_describe_prints_stderr_and_exits_2(self) -> None:
        stderr = io.StringIO()
        with (
            mock.patch.object(checker, "describe", side_effect=ValueError("boom")),
            redirect_stderr(stderr),
        ):
            code = checker.main([])
        self.assertEqual((code, stderr.getvalue()), (2, "boom\n"))


if __name__ == "__main__":
    unittest.main()
