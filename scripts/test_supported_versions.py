"""Tests for the supported-versions check: what it reports as stale, and what it leaves."""

from __future__ import annotations

import importlib.util
import json
import sys
import tempfile
import textwrap
import unittest
from pathlib import Path

SCRIPT = Path(__file__).with_name("supported_versions.py")
SPEC = importlib.util.spec_from_file_location("supported_versions", SCRIPT)
assert SPEC and SPEC.loader
supported = importlib.util.module_from_spec(SPEC)
# `dataclass` looks its module up by name.
sys.modules[SPEC.name] = supported
SPEC.loader.exec_module(supported)


def versions(swift: str = "6.4.1", xcode: str = "27.2") -> dict:
    def system(version: str, **fields: object) -> dict:
        return {"version": version, **fields}

    return {
        "baseline": "older",
        "newest": {
            "swift": system(swift),
            "xcode": system(xcode),
            "macos": system("27.2", runners=["xcode-27"]),
            "ubuntu": system("26.04", runners=["ubuntu-latest"]),
            "windowsServer": system("2025", runners=["windows-latest"]),
            "windows11": system("25H2"),
        },
        "older": {
            "swift": system("6.3.3"),
            "xcode": system("26.6"),
            "macos": system("26.6.2", runners=["macos-26"]),
            "ubuntu": system("24.04", runners=["ubuntu-24.04"]),
            "windowsServer": system("2022", tested=False),
            "windows11": system("24H2", tested=False),
        },
    }


FILES = {
    ".swift-version": "6.3.3\n",
    ".github/workflows/ci.yml": textwrap.dedent(
        """\
        include:
          - name: ubuntu-latest / swift-6.4.1
            os: ubuntu-latest
            swift-version: "6.4.1"
          - name: xcode-27
            os: xcode-27
            xcode: "27.2"
        """
    ),
    "README.md": textwrap.dedent(
        """\
        Swift 6.3 or later; Swift 6.4 (Xcode 27.2) on macOS 27.2 is also tested.
        The baseline toolchain is Swift 6.3.3 (Xcode 26.6).
        """
    ),
}


class SupportedVersionsTests(unittest.TestCase):
    def findings(
        self, data: dict, files: dict[str, str], allowed: tuple = ()
    ) -> list[tuple[str, int, str, str]]:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            for path, text in {supported.VERSIONS: json.dumps(data), **files}.items():
                (root / path).parent.mkdir(parents=True, exist_ok=True)
                (root / path).write_text(text, encoding="utf-8")
            return [
                (finding.path, finding.line, finding.says, finding.should)
                for finding in supported.check(root, files, allowed)
            ]

    def test_files_that_agree_pass(self) -> None:
        self.assertEqual(self.findings(versions(), FILES), [])

    def test_a_changed_version_names_every_stale_place(self) -> None:
        ci = ".github/workflows/ci.yml"

        self.assertEqual(
            self.findings(versions(swift="6.4.4", xcode="27.3"), FILES),
            [
                (ci, 2, "swift-6.4.1", "swift-6.4.4"),
                (ci, 4, 'swift-version: "6.4.1', 'swift-version: "6.4.4'),
                (ci, 7, 'xcode: "27.2', 'xcode: "27.3'),
                ("README.md", 1, "Xcode 27.2", "Xcode 27.3"),
            ],
        )

    def test_a_copy_of_the_baseline_must_be_the_baseline_not_just_supported(
        self,
    ) -> None:
        files = {
            ".swift-version": "6.4.1\n",
            "README.md": "The baseline toolchain is Swift 6.4.1.\n",
        }

        self.assertEqual(
            [(path, should) for path, _, _, should in self.findings(versions(), files)],
            [
                (".swift-version", "6.3.3"),
                ("README.md", "baseline toolchain is Swift 6.3.3"),
            ],
        )

    def test_an_unregistered_file_with_a_stale_mention_is_caught(self) -> None:
        files = {
            "docs/guides/new.md": "Build with Xcode 26.4 on Ubuntu 22.04.\n",
            "docs/plans/old.md": "Xcode 26.4 was current.\n",
        }

        self.assertEqual(
            [says for _, _, says, _ in self.findings(versions(), files)],
            ["Xcode 26.4", "Ubuntu 22.04"],
        )

    def test_an_allowed_mention_passes_only_in_its_file(self) -> None:
        allowed = (supported.Allowed("a.md", "Xcode 26.4", "when a feature arrived"),)
        text = "Since Xcode 26.4.\n"

        self.assertEqual(
            self.findings(versions(), {"a.md": text, "b.md": text}, allowed),
            [("b.md", 1, "Xcode 26.4", "Xcode 26.6")],
        )

    def test_a_runner_no_version_names_is_caught(self) -> None:
        files = {".github/workflows/docs.yml": "    runs-on: macos-15\n"}

        self.assertIn(
            (".github/workflows/docs.yml", 1, "macos-15", "macos-26"),
            self.findings(versions(), files),
        )

    def test_each_supported_swift_needs_a_static_sdk_entry(self) -> None:
        files = {supported.SWIFT_SDKS: json.dumps({"6.3.2": {}, "6.3.3": {}})}

        self.assertEqual(
            [says for _, _, says, _ in self.findings(versions(), files)],
            ["no entry for Swift 6.4.1"],
        )


if __name__ == "__main__":
    unittest.main()
