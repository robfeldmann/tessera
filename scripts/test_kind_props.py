"""Tests for the comparison of the kind pages' props with the SDK's builders."""

from __future__ import annotations

import contextlib
import io
import sys
import tempfile
import textwrap
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import kind_props  # noqa: E402

BUILDERS = textwrap.dedent(
    """\
    public struct Col: Sendable {
      init() { anyElement = AnyElement(kind: "col") }
      public func gap(_ gap: Int) -> Self { setting("gap", gap) }
      public func wrap(_ wrap: Bool) -> Self {
        modified { element in element.set("wrap", wrap) }
      }
      func record() { fields.set("hidden", 1) }
    }

    extension Col {
      public func tag(_ name: String) -> Self {
        modified { element in element.setAttribute("attrs", name) }
      }
    }

    public struct SpacerView {
      init() { anyElement = AnyElement(kind: .spacer) }
      func build() { props["size"] = 1; if props["note"] == nil { } }
    }

    public struct Gutter {
      init() { anyElement = AnyElement(
        kind: "spacer", children: []) }
      func build() { props["edge"] = 1 }
    }
    """
)

LEFT_OUT = textwrap.dedent(
    """\
    private let leftOut: [String: [String: String]] = [
      "col": ["hidden": "no modifier keeps a view mounted"],
      "spacer": [
        "note": "a spacer has no note",
      ],
      "toast": ["action": toastButton, "label": toastButton],
      "card": ["lead": "a card has no lead", "tail": toastButton],
    ]
    """
)

COMMON = textwrap.dedent(
    """\
    let commonPropsTable: [TableProp] = [
      TableProp("role", "role", .string),
      TableProp(
        "hidden", "hidden", .bool),
      TableProp("min.w", "minWidth", .record),
    ]

    let commonPropsElsewhere: [String: String] = [
      "hovercard": "left out",
    ]
    """
)

TAKES = textwrap.dedent(
    """\
      private static let everyKindTakes: Set<String> = Set(["actions", "hidden", "hovercard"])
        .intersection(commonPropsTable.flatMap(\\.references))

    private let leftOut: [String: [String: String]] = [
    ]
    """
)


def page(wire: str, swift: str, props: list[str]) -> str:
    items = "".join(f"- {prop}\n" for prop in props) or "props: []\n"
    header = "props:\n" + items if props else items
    return f"---\nkind: view\nwire: {wire}\nswift: {swift}\n{header}---\n\n# {swift}\n"


class KindPropsTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        root = Path(self.temp.name)
        self.sdk = root / "sdk"
        kinds = self.sdk / "Sources/TernSDK/Kinds"
        kinds.mkdir(parents=True)
        (kinds / "Layout.swift").write_text(BUILDERS, encoding="utf-8")
        self.pages = root / "pages"
        self.pages.mkdir()
        self.left_out = root / "PropCoverageTests.swift"
        self.left_out.write_text(LEFT_OUT, encoding="utf-8")
        self.support = root / "KindTestSupport.swift"
        self.support.write_text(COMMON, encoding="utf-8")
        self.write("col", "Col", ["attrs", "gap", "hidden", "wrap"])
        self.write("spacer", "SpacerView", ["edge", "note", "size"])
        self.omitted = root / "omitted-kinds.txt"
        self.omit()
        for patcher in (
            mock.patch.object(kind_props.kinds, "KINDS", self.pages),
            mock.patch.object(kind_props, "LEFT_OUT", self.left_out),
            mock.patch.object(kind_props, "SUPPORT", self.support),
            mock.patch.object(kind_props, "OMITTED", self.omitted),
        ):
            patcher.start()
            self.addCleanup(patcher.stop)

    def write(
        self, wire: str, swift: str, props: list[str], name: str | None = None
    ) -> None:
        (self.pages / f"{name or wire}.md").write_text(page(wire, swift, props), encoding="utf-8")

    def omit(self, *wires: str) -> None:
        lines = "".join(f"{wire}\n" for wire in ("# The omitted kinds.", *wires))
        self.omitted.write_text(lines, encoding="utf-8")

    def run_main(self, *argv: str) -> tuple[int, str]:
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            code = kind_props.main(["--sdk", str(self.sdk), *argv])
        return code, out.getvalue()

    def test_a_page_that_lists_what_the_sdk_writes_passes(self) -> None:
        code, out = self.run_main("--check")
        self.assertEqual(code, 0)
        self.assertIn("list every prop", out)

    def test_a_kind_the_sdk_builds_without_a_page_is_reported_by_name(self) -> None:
        (self.pages / "spacer.md").unlink()
        code, out = self.run_main("--check")
        self.assertEqual(code, 1)
        self.assertIn("spacer: the SDK builds the kind; it has no kind page", out)
        self.assertNotIn("col:", out)

    def test_a_kind_the_list_omits_needs_no_page(self) -> None:
        (self.pages / "spacer.md").unlink()
        self.omit("spacer")
        code, out = self.run_main("--check")
        self.assertEqual(code, 0, out)

    def test_a_listed_kind_with_a_page_is_reported(self) -> None:
        self.omit("spacer")
        code, out = self.run_main("--check")
        self.assertEqual(code, 1)
        self.assertIn("spacer: `omitted-kinds.txt` lists it; it has a kind page", out)

    def test_a_listed_kind_the_sdk_does_not_build_is_reported(self) -> None:
        self.omit("gizmo")
        code, out = self.run_main("--check")
        self.assertEqual(code, 1)
        self.assertIn("gizmo: `omitted-kinds.txt` lists it; the SDK does not build", out)

    def test_an_unsorted_list_is_reported(self) -> None:
        (self.pages / "col.md").unlink()
        (self.pages / "spacer.md").unlink()
        self.omit("spacer", "col")
        code, out = self.run_main("--check")
        self.assertEqual(code, 1)
        self.assertIn("omitted-kinds.txt: not in alphabetical order", out)

    def test_a_prop_the_sdk_writes_and_the_page_lacks_is_reported(self) -> None:
        self.write("col", "Col", ["attrs", "hidden", "wrap"])
        code, out = self.run_main("--check")
        self.assertEqual(code, 1)
        self.assertIn("col: the SDK writes gap; the page does not list it", out)

    def test_a_prop_of_a_page_with_several_wires_may_belong_to_any_of_them(self) -> None:
        (self.pages / "col.md").unlink()
        (self.pages / "spacer.md").unlink()
        props = ["attrs", "edge", "gap", "hidden", "note", "size", "wrap"]
        self.write("\n- col\n- spacer", "Stack", props, name="stack")
        code, out = self.run_main("--check")
        self.assertEqual(code, 0, out)

        self.write("\n- col\n- spacer", "Stack", [*props[1:], "extra"], name="stack")
        code, out = self.run_main("--check")
        self.assertEqual(code, 1)
        self.assertIn("col: the SDK writes attrs", out)
        self.assertIn("col, spacer: the page lists extra", out)

    def test_a_setattribute_call_writes_the_attrs_prop_and_a_props_assignment_its_key(
        self,
    ) -> None:
        sdk = kind_props.sdk_props(self.sdk)
        self.assertEqual(sdk["col"], {"attrs", "gap", "wrap"})

    def test_two_types_building_one_kind_merge_their_props(self) -> None:
        self.assertEqual(kind_props.sdk_props(self.sdk)["spacer"], {"edge", "size"})

    def test_a_prop_the_sdk_does_not_write_is_reported_unless_left_out(self) -> None:
        self.write("col", "Col", ["attrs", "gap", "hidden", "wrap", "extra"])
        code, out = self.run_main("--check")
        self.assertEqual(code, 1)
        self.assertIn("col: the page lists extra; the SDK does not write it", out)
        self.assertNotIn("hidden", out)

    def test_a_listed_prop_the_sdk_does_not_write_is_reported_without_leftout(self) -> None:
        self.left_out.write_text("private let leftOut: [String: [String: String]] = [\n]\n")
        code, out = self.run_main("--check")
        self.assertEqual(code, 1)
        self.assertIn("col: the page lists hidden; the SDK does not write it", out)

    def test_a_common_prop_every_kind_takes_passes_only_when_common_props_holds_it(
        self,
    ) -> None:
        self.left_out.write_text(TAKES, encoding="utf-8")
        self.write("col", "Col", ["attrs", "gap", "hidden", "hovercard", "wrap"])
        code, out = self.run_main("--check")
        self.assertEqual(code, 1)
        self.assertIn("col: the page lists hovercard; the SDK does not write it", out)
        self.assertNotIn("hidden", out)

    def test_a_leftout_entry_names_its_prop_whatever_its_value(self) -> None:
        named = kind_props.left_out(self.left_out)
        self.assertEqual(named["toast"], {"action", "label"})
        self.assertEqual(named["card"], {"lead", "tail"})
        self.assertEqual(named["col"], {"hidden"})

    def test_an_sdk_without_kind_builders_exits_2_naming_the_path(self) -> None:
        err = io.StringIO()
        with contextlib.redirect_stderr(err):
            code, out = self.run_main("--check")
            self.assertEqual(code, 0)
            empty = Path(self.temp.name) / "empty"
            code = kind_props.main(["--sdk", str(empty), "--check"])
        self.assertEqual(code, 2)
        self.assertIn(f"--sdk: no Sources/TernSDK/Kinds/*.swift under {empty}", err.getvalue())

    def test_a_differing_run_without_check_still_exits_zero(self) -> None:
        self.write("col", "Col", ["attrs", "wrap"])
        code, out = self.run_main()
        self.assertEqual(code, 0)
        self.assertIn("the SDK writes gap", out)


if __name__ == "__main__":
    unittest.main()
