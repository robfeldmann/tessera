"""Tests for the docs check: link and anchor validation, and the scoped `--fix`."""

from __future__ import annotations

import contextlib
import importlib.util
import io
import shutil
import tempfile
import unittest
from pathlib import Path
from unittest import mock

SPEC = importlib.util.spec_from_file_location(
    "check_iwe", Path(__file__).with_name("check-iwe.py")
)
assert SPEC and SPEC.loader
IWE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(IWE)


class Workspace(unittest.TestCase):
    """A scratch repository with a `docs/` workspace inside it."""

    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.docs = self.root / "docs"
        self.docs.mkdir()

    def write(self, relative: str, text: str) -> Path:
        path = self.root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        return path


class ValidateLinksTests(Workspace):
    def setUp(self) -> None:
        super().setUp()
        self.write(
            "docs/target.md",
            "# Target\n\n## `code` heading\n\n```sh\n# Fenced comment\n```\n",
        )

    def errors(self, page: str) -> list[str]:
        self.write("docs/page.md", page)
        return IWE.validate_links(self.root, self.docs)

    def test_link_inside_code_span_is_ignored(self) -> None:
        self.assertEqual(self.errors("# Page\n\nWrote `[x](missing.md)`.\n"), [])

    def test_code_span_with_backticks_inside_is_ignored(self) -> None:
        page = "# Page\n\nWrote ``[`foo` bar](missing.md)``.\n"
        self.assertEqual(self.errors(page), [])

    def test_link_inside_fence_is_ignored(self) -> None:
        page = "# Page\n\n````md\n```\n[x](missing.md)\n```\n````\n"
        self.assertEqual(self.errors(page), [])

    def test_broken_link_beside_code_span_is_reported(self) -> None:
        errors = self.errors("# Page\n\nRun `iwe` and see [x](missing.md).\n")
        self.assertEqual(errors, ["docs/page.md: missing link target: missing.md"])

    def test_unmatched_backtick_does_not_hide_a_later_link(self) -> None:
        errors = self.errors("# Page\n\nA stray ` tick.\n\nSee [x](missing.md) `ok`.\n")
        self.assertEqual(errors, ["docs/page.md: missing link target: missing.md"])

    def test_unclosed_fence_hides_the_rest_of_the_page(self) -> None:
        self.assertEqual(self.errors("# Page\n\n```\n[x](missing.md)\n"), [])

    def test_heading_with_code_span_keeps_its_anchor(self) -> None:
        self.assertEqual(self.errors("# Page\n\n[x](target.md#code-heading)\n"), [])

    def test_fenced_comment_is_not_an_anchor(self) -> None:
        errors = self.errors("# Page\n\n[x](target.md#fenced-comment)\n")
        self.assertEqual(
            errors, ["docs/page.md: missing link anchor: target.md#fenced-comment"]
        )

    def test_link_to_a_file_outside_docs_but_inside_the_repository_resolves(self) -> None:
        self.write("Sources/Tessera/View.swift", "struct View {}\n")
        self.write("README.md", "# Readme\n\n## Install\n")
        page = "# Page\n\n[v](../Sources/Tessera/View.swift) [r](../README.md#install)\n"
        self.assertEqual(self.errors(page), [])

    def test_missing_target_outside_docs_is_reported(self) -> None:
        errors = self.errors("# Page\n\n[v](../Sources/Gone.swift)\n")
        self.assertEqual(
            errors, ["docs/page.md: missing link target: ../Sources/Gone.swift"]
        )

    def test_missing_anchor_in_a_page_outside_docs_is_reported(self) -> None:
        self.write("README.md", "# Readme\n")
        errors = self.errors("# Page\n\n[r](../README.md#install)\n")
        self.assertEqual(
            errors, ["docs/page.md: missing link anchor: ../README.md#install"]
        )

    def test_link_out_of_the_repository_is_reported(self) -> None:
        outside = Path(self.temp.name).parent / "outside-the-repository.md"
        errors = self.errors(f"# Page\n\n[o](../../{outside.name})\n")
        self.assertEqual(
            errors,
            [f"docs/page.md: link escapes the repository: ../../{outside.name}"],
        )

    def test_external_and_same_page_links_are_not_checked(self) -> None:
        page = "# Page\n\n[e](https://example.com/x) [m](mailto:a@b.c) [s](#page)\n"
        self.assertEqual(self.errors(page), [])


class PageKeysTests(Workspace):
    def test_a_page_key_is_its_path_under_docs_without_the_extension(self) -> None:
        keys = IWE.page_keys(
            self.root,
            self.docs,
            [str(self.docs / "plans/one.md"), str(self.docs / "index.md")],
        )
        self.assertEqual(keys, ["index", "plans/one"])

    def test_schemas_and_config_are_not_pages(self) -> None:
        keys = IWE.page_keys(
            self.root,
            self.docs,
            [str(self.docs / ".iwe/schemas/plan.yaml"), str(self.docs / ".iwe/config.toml")],
        )
        self.assertEqual(keys, [])

    def test_a_path_outside_docs_is_refused(self) -> None:
        with self.assertRaises(ValueError):
            IWE.page_keys(self.root, self.docs, [str(self.root / "README.md")])


class FixTests(Workspace):
    def setUp(self) -> None:
        super().setUp()
        if shutil.which("iwe") is None:
            self.skipTest("iwe is not on PATH")
        self.write("docs/.iwe/config.toml", 'version = 4\nformat = "markdown"\n')
        self.messy = "# Page\n\n* one\n* two\n\n\n\nText\n"
        self.write("docs/touched.md", self.messy)
        self.write("docs/untouched.md", self.messy)

    def run_main(self, *arguments: str) -> tuple[int, str]:
        stderr = io.StringIO()
        with (
            mock.patch.object(IWE, "__file__", str(self.root / "scripts/check-iwe.py")),
            contextlib.redirect_stdout(io.StringIO()),
            contextlib.redirect_stderr(stderr),
        ):
            try:
                code = IWE.main(list(arguments))
            except SystemExit as error:
                code = int(error.code or 0)
        return code, stderr.getvalue()

    def test_fix_normalizes_only_the_named_pages(self) -> None:
        code, _ = self.run_main("--fix", str(self.docs / "touched.md"))
        self.assertEqual(code, 0)
        self.assertNotEqual((self.docs / "touched.md").read_text(), self.messy)
        self.assertEqual((self.docs / "untouched.md").read_text(), self.messy)

    def test_fix_without_paths_is_refused_and_changes_nothing(self) -> None:
        code, message = self.run_main("--fix")
        self.assertNotEqual(code, 0)
        self.assertIn("unscoped", message)
        self.assertEqual((self.docs / "touched.md").read_text(), self.messy)
        self.assertEqual((self.docs / "untouched.md").read_text(), self.messy)

    def test_check_names_every_page_an_unscoped_normalize_would_change(self) -> None:
        code, message = self.run_main()
        self.assertEqual(code, 1)
        self.assertIn("touched.md", message)
        self.assertIn("untouched.md", message)
        self.assertEqual((self.docs / "untouched.md").read_text(), self.messy)

    def test_check_passes_once_every_page_is_normalized(self) -> None:
        IWE.run_iwe("normalize", cwd=self.docs)
        code, _ = self.run_main()
        self.assertEqual(code, 0)


if __name__ == "__main__":
    unittest.main()
