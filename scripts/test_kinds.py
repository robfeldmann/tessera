"""Tests for the kinds page renderer: the page is written and checked in `iwe normalize` form."""

from __future__ import annotations

import contextlib
import importlib.util
import io
import sys
import tempfile
import textwrap
import unittest
from pathlib import Path
from unittest import mock

KINDS_PATH = Path(__file__).with_name("kinds.py")
SPEC = importlib.util.spec_from_file_location("kinds", KINDS_PATH)
assert SPEC and SPEC.loader
kinds = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(kinds)

PAGE = textwrap.dedent(
    """\
    ---
    kind: view
    status: sketch
    wire: col
    swift: Col
    page: Layout
    group: layout
    milestone: 1
    cells: fallback
    described: false
    props:
    - grow
    - wrap
    ---

    # Col

    A vertical stack.
    """
)

# Stands in for `iwe normalize -k design/kinds`: refuses any other arguments and marks the
# page, so a test can tell a normalized page from a rendered one.
FAKE_IWE = textwrap.dedent(
    """\
    import sys
    from pathlib import Path

    if sys.argv[1:] != ["normalize", "-k", "design/kinds"]:
        sys.exit("unexpected arguments: " + " ".join(sys.argv[1:]))
    page = Path("design/kinds.md")
    page.write_text(page.read_text() + "<!-- normalized -->\\n")
    """
)


class KindsPageTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        root = Path(self.temp.name)
        self.docs = root / "docs"
        self.pages = self.docs / "design" / "kinds"
        self.pages.mkdir(parents=True)
        (self.pages / "col.md").write_text(PAGE, encoding="utf-8")
        fake = root / "fake_iwe.py"
        fake.write_text(FAKE_IWE, encoding="utf-8")
        self.hub = self.docs / "design" / "kinds.md"
        for patcher in (
            mock.patch.object(kinds, "ROOT", root),
            mock.patch.object(kinds, "DOCS", self.docs),
            mock.patch.object(kinds, "KINDS", self.pages),
            mock.patch.object(kinds, "HUB", self.hub),
            mock.patch.object(kinds, "iwe_command", return_value=[sys.executable, str(fake)]),
        ):
            patcher.start()
            self.addCleanup(patcher.stop)

    def run_main(self, *argv: str) -> tuple[int, str, str]:
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = kinds.main(list(argv))
        return code, out.getvalue(), err.getvalue()

    def edit_page(self, old: str, new: str) -> None:
        path = self.pages / "col.md"
        path.write_text(path.read_text(encoding="utf-8").replace(old, new), encoding="utf-8")

    def test_rewrite_writes_the_normalized_page(self) -> None:
        code, _, _ = self.run_main()
        self.assertEqual(code, 0)
        text = self.hub.read_text(encoding="utf-8")
        self.assertIn("[`col`](kinds/col.md)", text)
        self.assertTrue(text.endswith("<!-- normalized -->\n"))

    def test_the_page_counts_kinds_by_milestone_and_by_cells(self) -> None:
        (self.pages / "row.md").write_text(
            PAGE.replace("wire: col", "wire: row")
            .replace("swift: Col", "swift: Row")
            .replace("milestone: 1", "milestone: 4")
            .replace("status: sketch", "status: implemented")
            .replace("cells: fallback", "cells: drawn"),
            encoding="utf-8",
        )
        self.run_main()
        text = self.hub.read_text(encoding="utf-8")
        self.assertIn("| 1 | 1 |", text)
        self.assertIn("| 4 | 1 |", text)
        self.assertIn("| fallback | 1 |", text)
        self.assertIn("| drawn | 1 |", text)

    def test_check_passes_after_a_rewrite(self) -> None:
        self.run_main()
        code, out, _ = self.run_main("--check")
        self.assertEqual(code, 0)
        self.assertIn("matches", out)

    def test_check_fails_when_frontmatter_changes_without_a_rewrite(self) -> None:
        self.run_main()
        self.edit_page("described: false", "described: true")
        code, _, err = self.run_main("--check")
        self.assertEqual(code, 1)
        self.assertIn("stale", err)

    def test_check_fails_on_a_page_that_is_rendered_but_not_normalized(self) -> None:
        self.hub.write_text(kinds.render(kinds.load_kinds()[0]), encoding="utf-8")
        code, _, err = self.run_main("--check")
        self.assertEqual(code, 1)
        self.assertIn("stale", err)

    def test_check_never_writes_the_workspace(self) -> None:
        self.hub.write_text("stale\n", encoding="utf-8")
        before = sorted((path, path.read_bytes()) for path in self.docs.rglob("*") if path.is_file())
        code, _, _ = self.run_main("--check")
        after = sorted((path, path.read_bytes()) for path in self.docs.rglob("*") if path.is_file())
        self.assertEqual(code, 1)
        self.assertEqual(before, after)

    def test_a_wire_name_that_is_not_the_file_name_is_refused(self) -> None:
        self.edit_page("wire: col", "wire: row")
        code, _, err = self.run_main("--check")
        self.assertEqual(code, 1)
        self.assertIn("wire must be the file name `col`", err)

    def test_a_milestone_outside_the_plan_is_refused(self) -> None:
        self.edit_page("milestone: 1", "milestone: 6")
        code, _, err = self.run_main("--check")
        self.assertEqual(code, 1)
        self.assertIn("milestone must be one of", err)

    def test_a_drawn_kind_that_is_not_implemented_is_refused(self) -> None:
        (self.pages / "badge.md").write_text(
            PAGE.replace("wire: col", "wire: badge")
            .replace("swift: Col", "swift: Badge")
            .replace("cells: fallback", "cells: drawn"),
            encoding="utf-8",
        )
        code, _, err = self.run_main("--check")
        self.assertEqual(code, 1)
        self.assertIn("badge.md: a kind whose cells are drawn must have status implemented", err)

    def test_a_drawn_kind_that_is_implemented_is_accepted(self) -> None:
        (self.pages / "badge.md").write_text(
            PAGE.replace("wire: col", "wire: badge")
            .replace("swift: Col", "swift: Badge")
            .replace("cells: fallback", "cells: drawn")
            .replace("status: sketch", "status: implemented"),
            encoding="utf-8",
        )
        self.run_main()
        code, _, _ = self.run_main("--check")
        self.assertEqual(code, 0)

    def test_an_unknown_cells_value_is_refused(self) -> None:
        self.edit_page("cells: fallback", "cells: box")
        code, _, err = self.run_main("--check")
        self.assertEqual(code, 1)
        self.assertIn("cells must be one of", err)

    def test_a_page_without_props_is_refused(self) -> None:
        self.edit_page("props:\n- grow\n- wrap\n", "")
        code, _, err = self.run_main("--check")
        self.assertEqual(code, 1)
        self.assertIn("props must be a list of prop names", err)

    def test_props_that_are_not_a_list_are_refused(self) -> None:
        self.edit_page("props:\n- grow\n- wrap\n", "props: grow\n")
        code, _, err = self.run_main("--check")
        self.assertEqual(code, 1)
        self.assertIn("props must be a list of prop names", err)

    def test_props_with_no_items_at_the_margin_are_refused(self) -> None:
        for props in ("props:\n", "props:\n  - grow\n"):
            with self.subTest(props=props):
                self.edit_page("props:\n- grow\n- wrap\n", props)
                code, _, err = self.run_main("--check")
                self.assertEqual(code, 1)
                self.assertIn("an empty one written as `props: []`", err)
                self.edit_page(props, "props:\n- grow\n- wrap\n")

    def test_props_out_of_order_or_repeated_are_refused(self) -> None:
        for props in ("- wrap\n- grow\n", "- grow\n- grow\n- wrap\n"):
            with self.subTest(props=props):
                self.edit_page("- grow\n- wrap\n", props)
                code, _, err = self.run_main("--check")
                self.assertEqual(code, 1)
                self.assertIn("props must be sorted and without repeats", err)
                self.edit_page(props, "- grow\n- wrap\n")

    def test_a_prop_name_that_is_not_letters_is_refused(self) -> None:
        self.edit_page("- wrap", "- wrap-up")
        code, _, err = self.run_main("--check")
        self.assertEqual(code, 1)
        self.assertIn("props must be names of letters only", err)

    def test_a_kind_with_no_props_lists_none(self) -> None:
        self.edit_page("props:\n- grow\n- wrap\n", "props: []\n")
        self.run_main()
        code, _, _ = self.run_main("--check")
        self.assertEqual(code, 0)

    def test_a_swift_name_shared_by_two_kinds_is_refused(self) -> None:
        (self.pages / "row.md").write_text(PAGE.replace("wire: col", "wire: row"), encoding="utf-8")
        code, _, err = self.run_main("--check")
        self.assertEqual(code, 1)
        self.assertIn("share swift Col", err)

    def test_a_page_that_lists_several_wires_is_a_row_for_each(self) -> None:
        text = PAGE.replace("wire: col", "wire:\n- nav\n- tabs").replace("Col", "TabBar")
        (self.pages / "tab-bar.md").write_text(text, encoding="utf-8")
        code, _, err = self.run_main()
        self.assertEqual(code, 0, err)
        hub = self.hub.read_text(encoding="utf-8")
        self.assertIn("3 kinds.", hub)
        self.assertIn("[`nav`](kinds/tab-bar.md)", hub)
        self.assertIn("[`tabs`](kinds/tab-bar.md)", hub)

    def test_a_page_with_several_wires_is_named_after_its_swift_type(self) -> None:
        self.edit_page("wire: col", "wire:\n- nav\n- tabs")
        self.edit_page("swift: Col", "swift: TabBar")
        code, _, err = self.run_main("--check")
        self.assertEqual(code, 1)
        self.assertIn("must be named `tab-bar.md`", err)

    def test_a_page_without_kind_frontmatter_is_refused(self) -> None:
        (self.pages / "row.md").write_text("# Row\n", encoding="utf-8")
        code, _, err = self.run_main("--check")
        self.assertEqual(code, 1)
        self.assertIn("needs `kind: view` frontmatter", err)

    def test_a_kind_page_outside_the_kinds_folder_is_refused(self) -> None:
        widgets = self.docs / "design" / "widgets"
        widgets.mkdir()
        (widgets / "row.md").write_text(PAGE.replace("wire: col", "wire: row"), encoding="utf-8")
        code, _, err = self.run_main("--check")
        self.assertEqual(code, 1)
        self.assertIn("belong in design/kinds/", err)

    def test_a_failing_iwe_stops_the_run(self) -> None:
        with mock.patch.object(kinds, "iwe_command", return_value=[sys.executable, "-c", "raise SystemExit(3)"]):
            with self.assertRaises(SystemExit) as raised:
                self.run_main("--check")
        self.assertIn("failed", str(raised.exception))

    def test_a_missing_iwe_stops_the_run(self) -> None:
        with mock.patch.object(kinds, "iwe_command", return_value=["/nonexistent/iwe"]):
            with self.assertRaises(SystemExit) as raised:
                self.run_main("--check")
        self.assertIn("cannot run iwe", str(raised.exception))


if __name__ == "__main__":
    unittest.main()
