"""Unit tests for the public API listings."""

from __future__ import annotations

import importlib.util
import json
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).with_name("public-api.py")
SPEC = importlib.util.spec_from_file_location("public_api", SCRIPT)
assert SPEC and SPEC.loader
api = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(api)


def symbol(
    path: str,
    declaration: str,
    kind: str = "swift.struct",
    precise: str | None = None,
    access: str = "public",
    constraints: list[dict] | None = None,
) -> dict:
    found = {
        "identifier": {"precise": precise or path},
        "kind": {"identifier": kind},
        "pathComponents": path.split("."),
        "accessLevel": access,
        "declarationFragments": [{"spelling": declaration}],
    }
    if constraints:
        found["swiftExtension"] = {"constraints": constraints}
    return found


def conforms(source: str, protocol: str) -> dict:
    return {
        "kind": "conformsTo",
        "source": source,
        "target": f"s:{protocol}",
        "targetFallback": protocol,
    }


def graph(*symbols: dict, relationships: list[dict] | None = None) -> dict:
    return {"symbols": list(symbols), "relationships": relationships or []}


class ListingTests(unittest.TestCase):
    def test_members_stand_under_their_type_sorted(self) -> None:
        built = api.listing(
            [
                graph(
                    symbol("TextSpan", "struct TextSpan"),
                    symbol("Text", "struct Text"),
                    symbol("Text.init(_:)", "init(_ content:\n    String)", "swift.init"),
                    symbol("Text.Body", "typealias Body = Never", "swift.typealias"),
                    symbol("Ratio", "typealias Ratio = Double", "swift.typealias"),
                )
            ]
        )
        self.assertEqual(
            built.splitlines(),
            [
                "Ratio  typealias Ratio = Double",
                "Text  init(_ content: String)",
                "Text  struct Text",
                "Text  typealias Body = Never",
                "TextSpan  struct TextSpan",
            ],
        )

    def test_what_a_program_cannot_use_or_did_not_get_by_name_is_left_out(self) -> None:
        built = api.listing(
            [
                graph(
                    symbol("Text", "struct Text"),
                    symbol("Text.engine", "var engine: Int", access="package"),
                    symbol(
                        "Text.bold()",
                        "func bold()",
                        "swift.method",
                        precise="s:bold::SYNTHESIZED::s:Text",
                    ),
                    relationships=[
                        conforms("Text", "Swift.Sendable"),
                        conforms("Text", "Swift.SendableMetatype"),
                        conforms("Text", "Swift.Copyable"),
                        conforms("Text", "TesseraCore._Copyable"),
                        conforms("Text", "TesseraCore.View"),
                    ],
                )
            ]
        )
        self.assertEqual(
            built.splitlines(),
            ["Text  : Sendable", "Text  : View", "Text  struct Text"],
        )

    def test_a_line_does_not_depend_on_which_toolchain_wrote_the_graph(self) -> None:
        def graphed(body: str) -> str:
            declared = f"func draw(_ body: {body})"
            return api.listing(
                [graph(symbol("Frame.draw(_:)", declared, "swift.method"))]
            )

        self.assertEqual(
            graphed("@_lifetime(0: copy 0) (inout Region) -> Void"),
            graphed("(inout Region) -> Void"),
        )

    def test_an_extensions_constraints_are_part_of_the_line(self) -> None:
        optional = symbol("Optional", "extension Optional", "swift.extension")
        relation = conforms("Optional", "TesseraCore.View")
        relation["swiftConstraints"] = [
            {"kind": "conformance", "lhs": "Wrapped", "rhs": "View"}
        ]
        member = symbol(
            "Optional.body",
            "var body: Never { get }",
            "swift.property",
            constraints=[{"kind": "sameType", "lhs": "Wrapped", "rhs": "Text"}],
        )
        built = api.listing([graph(optional, member, relationships=[relation])])
        self.assertEqual(
            built.splitlines(),
            [
                "Optional  : View where Wrapped: View",
                "Optional  var body: Never { get } where Wrapped == Text",
            ],
        )


class NameTests(unittest.TestCase):
    def test_a_top_level_name_in_two_modules_is_refused(self) -> None:
        modules = {
            "TesseraLayout": [graph(symbol("Alignment", "struct Alignment"))],
            "TesseraWidgets": [
                graph(
                    symbol("Alignment", "enum Alignment", "swift.enum"),
                    symbol("Card.Alignment", "struct Alignment"),
                )
            ],
        }
        (problem,) = api.name_problems(modules)
        self.assertIn("`Alignment` is public in TesseraLayout and TesseraWidgets", problem)

    def test_extending_another_modules_type_does_not_declare_its_name(self) -> None:
        modules = {
            "TesseraCore": [graph(symbol("View", "protocol View", "swift.protocol"))],
            "TesseraLayout": [
                graph(symbol("View", "extension View", "swift.extension"))
            ],
        }
        self.assertEqual(api.name_problems(modules), [])


class RunTests(unittest.TestCase):
    def setUp(self) -> None:
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.symbols = self.root / "scratch"
        self.source("Tessera", "@_exported import TesseraTerminal\n")
        self.source(
            "TesseraTerminal", "@_exported import TesseraANSI\n@_exported import WinSDK\n"
        )
        self.source("TesseraANSI", "")
        self.build("Tessera")
        self.build("TesseraTerminal", symbol("Session", "class Session", "swift.class"))
        self.build("TesseraANSI", symbol("Color", "struct Color"))

    def source(self, module: str, text: str) -> None:
        directory = self.root / "Sources" / module
        directory.mkdir(parents=True)
        (directory / f"{module}.swift").write_text(text, encoding="utf-8")

    def build(self, module: str, *symbols: dict) -> None:
        directory = self.symbols / "triple" / "extracted-symbols" / "p" / module
        directory.mkdir(parents=True, exist_ok=True)
        (directory / f"{module}.symbols.json").write_text(
            json.dumps(graph(*symbols)), encoding="utf-8"
        )

    def test_a_facades_listing_holds_what_it_re_exports(self) -> None:
        self.assertEqual(api.run(self.root, self.symbols, check=False), [])
        self.assertEqual(
            (self.root / "api" / "TesseraTerminal.txt").read_text(encoding="utf-8"),
            "Color  struct Color\nSession  class Session\n",
        )

    def test_a_stale_listing_fails_the_check_with_the_line_and_the_command(self) -> None:
        api.run(self.root, self.symbols, check=False)
        self.assertEqual(api.run(self.root, self.symbols, check=True), [])
        self.build(
            "TesseraANSI",
            symbol("Color", "struct Color"),
            symbol("Hidden", "struct Hidden"),
        )
        difference, command = api.run(self.root, self.symbols, check=True)
        self.assertEqual(
            difference,
            "api/TesseraTerminal.txt differs from the build:\n+Hidden  struct Hidden",
        )
        self.assertIn("mise run quality:api", command)
        self.assertNotIn(
            "Hidden",
            (self.root / "api" / "TesseraTerminal.txt").read_text(encoding="utf-8"),
        )


if __name__ == "__main__":
    unittest.main()
