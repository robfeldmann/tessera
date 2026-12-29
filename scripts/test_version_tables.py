"""Tests for the version tables: a changed file fails the check, and rendering updates them."""

from __future__ import annotations

import contextlib
import importlib.util
import io
import json
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).with_name("version_tables.py")
SPEC = importlib.util.spec_from_file_location("version_tables", SCRIPT)
assert SPEC and SPEC.loader
tables = importlib.util.module_from_spec(SPEC)
# `dataclass` looks its module up by name.
sys.modules[SPEC.name] = tables
SPEC.loader.exec_module(tables)


def versions() -> dict:
    def release(*numbers: str) -> dict:
        entries = {
            key: {"version": number} for (key, _), number in zip(tables.ROWS, numbers)
        }
        for key in ("macos", "ubuntu", "windowsServer", "windows11"):
            entries[key]["runners"] = [f"{key}-runner"]
        return entries

    return {
        "newest": release("6.4.4", "27.3", "27.3", "26.04", "2025", "26H2"),
        "older": release("6.3.3", "26.6", "26.6.2", "24.04", "2022", "25H2"),
    }


# The jobs `versions()` makes in the newest set.
REQUIRED_CHECKS = """Every pull request must pass these required checks:

- `CI gate`
- `newest / test (macOS)`, `newest / test (macOS, Examples)`
- `newest / test (Ubuntu)`, `newest / test (Ubuntu, Examples)`
- `newest / test (Windows Server)`, `newest / test (Windows Server, Examples)`
- `newest / test (Windows 11)`, `newest / test (Windows 11, Examples)`
- `newest / version consumer (macOS)`, `newest / version consumer (Ubuntu)`
- `newest / version consumer (Windows Server)`, `newest / version consumer (Windows 11)`
- `newest / static Linux SDK`
"""


class VersionTablesTests(unittest.TestCase):
    def setUp(self) -> None:
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        for page in tables.PAGES:
            # The table of the section after is not the script's.
            self.write(
                page.path,
                f"{page.heading}\n\nBefore.\n\n| old |\n| --- |\n\nAfter.\n\n"
                "## Next\n\n| keep |\n| --- |\n"
                + (REQUIRED_CHECKS if page.path == tables.CONTRIBUTING else ""),
            )
        self.write(tables.VERSIONS, json.dumps(versions()))
        self.assertEqual(self.run_script()[0], 0)

    def write(self, path: str, text: str) -> None:
        file = self.root / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(text, encoding="utf-8")

    def pages(self) -> dict[str, str]:
        return {page.path: (self.root / page.path).read_text("utf-8") for page in tables.PAGES}

    def run_script(self, *argv: str) -> tuple[int, str]:
        errors = io.StringIO()
        with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(errors):
            status = tables.main(list(argv), root=self.root)
        return status, errors.getvalue()

    def test_rendering_twice_changes_nothing(self) -> None:
        rendered = self.pages()
        self.assertEqual(self.run_script()[0], 0)
        self.assertEqual(self.pages(), rendered)
        self.assertEqual(self.run_script("--check"), (0, ""))
        for text in rendered.values():
            self.assertIn("Before.", text)
            self.assertIn("After.\n\n## Next\n\n| keep |\n| --- |\n", text)

    def test_a_changed_version_or_tested_flag_updates_every_table(self) -> None:
        version = versions()
        version["older"]["ubuntu"]["version"] = "22.04"
        flag = versions()
        flag["older"]["windows11"]["tested"] = False
        for name, data in (("version", version), ("tested", flag)):
            with self.subTest(name):
                self.write(tables.VERSIONS, json.dumps(versions()))
                self.run_script()
                before = self.pages()
                self.write(tables.VERSIONS, json.dumps(data))
                status, errors = self.run_script("--check")
                self.assertEqual(status, 1)
                for path in before:
                    self.assertIn(path, errors)
                self.assertEqual(self.pages(), before, "--check must not write")
                self.assertEqual(self.run_script()[0], 0)
                for path, text in self.pages().items():
                    self.assertNotEqual(text, before[path], path)
                self.assertEqual(self.run_script("--check")[0], 0)

    def test_macos_is_named_by_its_yearly_release(self) -> None:
        for path, text in self.pages().items():
            rows = [line.split() for line in text.splitlines() if line.startswith("| macOS")]
            self.assertEqual(len(rows), 1, path)
            self.assertIn("27", rows[0], path)
            self.assertIn("26", rows[0], path)
            self.assertNotIn("26.6.2", text, path)
        # A point release is no change to the tables.
        data = versions()
        data["older"]["macos"]["version"] = "26.7"
        self.write(tables.VERSIONS, json.dumps(data))
        self.assertEqual(self.run_script("--check"), (0, ""))

    def test_an_untested_entry_names_no_check(self) -> None:
        data = versions()
        data["older"]["windows11"]["tested"] = False
        data["newest"]["macos"]["tested"] = False
        self.assertEqual(tables.covered_by(data, "older", "windows11"), tables.UNTESTED)
        self.assertEqual(tables.covered_by(data, "newest", "xcode"), tables.UNTESTED)
        self.assertEqual(
            tables.covered_by(data, "newest", "ubuntu"),
            "`newest / test (Ubuntu)`, `newest / test (Ubuntu, Examples)`",
        )

    def test_reformatted_spacing_is_not_stale(self) -> None:
        for path, text in self.pages().items():
            self.write(path, text.replace("  ", " "))
        self.assertEqual(self.run_script("--check"), (0, ""))

    def test_a_page_without_its_table_fails(self) -> None:
        page = tables.PAGES[0]
        self.write(page.path, f"{page.heading}\n\n## Next\n\n| keep |\n| --- |\n")
        for argv in ((), ("--check",)):
            status, errors = self.run_script(*argv)
            self.assertEqual(status, 1)
            self.assertIn(page.path, errors)

    def test_a_required_check_list_that_differs_from_the_jobs_fails(self) -> None:
        self.run_script()
        path = tables.CONTRIBUTING
        text = self.pages()[path]
        self.write(
            path,
            text.replace("`newest / test (Ubuntu)`", "`newest / test (Haiku)`"),
        )

        for argv in (("--check",), ()):
            status, errors = self.run_script(*argv)

            self.assertEqual(status, 1)
            self.assertIn("lack `newest / test (Ubuntu)`", errors)
            self.assertIn("name `newest / test (Haiku)`, which", errors)


if __name__ == "__main__":
    unittest.main()
