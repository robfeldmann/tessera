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
        "newest": {
            "swift": system(swift),
            "xcode": system(xcode),
            "macos": system("27.2", runners=["xcode-27"]),
            "ubuntu": system("26.04", runners=["ubuntu-26.04"]),
            "windowsServer": system("2025", runners=["windows-2025"]),
            "windows11": system("26H2", tested=False),
        },
        "older": {
            "swift": system("6.3.3"),
            "xcode": system("26.6"),
            "macos": system("26.6.2", runners=["macos-26"]),
            "ubuntu": system("24.04", runners=["ubuntu-24.04"]),
            "windowsServer": system("2022", tested=False),
            "windows11": system("25H2", runners=["windows-11-arm"], tested=False),
        },
    }


FILES = {
    ".swift-version": "6.4.1\n",
    ".github/workflows/ci.yml": textwrap.dedent(
        """\
        include:
          - name: ubuntu-latest / swift-6.4.1
            os: ubuntu-26.04
            swift-version: "6.4.1"
          - name: xcode-27
            os: xcode-27
            xcode: "27.2"
        """
    ),
    "README.md": textwrap.dedent(
        """\
        Swift 6.3 or later; Swift 6.4 (Xcode 27.2) on macOS 27.2 is also tested.
        The newest toolchain is Swift 6.4.1 (Xcode 27.2).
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
                (finding.path, finding.line, finding.says, finding.instead)
                for finding in supported.check(root, files, allowed)
            ]

    def test_files_that_agree_pass(self) -> None:
        self.assertEqual(self.findings(versions(), FILES), [])

    def test_a_changed_version_names_every_stale_place(self) -> None:
        ci = ".github/workflows/ci.yml"
        swift = "supported: 6.4.4, 6.3.3"
        xcode = "supported: 27.3, 26.6"

        self.assertEqual(
            self.findings(versions(swift="6.4.4", xcode="27.3"), FILES),
            [
                (".swift-version", 1, "6.4.1", "should say `6.4.4`"),
                (ci, 2, "swift-6.4.1", swift),
                (ci, 4, 'swift-version: "6.4.1', swift),
                (ci, 7, 'xcode: "27.2', xcode),
                ("README.md", 1, "Xcode 27.2", xcode),
                ("README.md", 2, "Swift 6.4.1", "the newest is 6.4.4"),
                ("README.md", 2, "Xcode 27.2", "the newest is 27.3"),
            ],
        )

    def test_a_copy_of_the_newest_must_be_the_newest_not_just_supported(
        self,
    ) -> None:
        files = {
            ".swift-version": "6.3.3\n",
            "CONTRIBUTING.md": (
                "- Swift 6.3.3 (`.swift-version`), the newest toolchain: Xcode 26.6 on "
                "macOS. Xcode 27.2 is its successor.\n"
                "Swift 6.3 or later; `.swift-version` names the newest.\n"
            ),
        }

        self.assertEqual(
            self.findings(versions(), files),
            [
                (".swift-version", 1, "6.3.3", "should say `6.4.1`"),
                ("CONTRIBUTING.md", 1, "Swift 6.3.3", "the newest is 6.4.1"),
                ("CONTRIBUTING.md", 1, "Xcode 26.6", "the newest is 27.2"),
            ],
        )

    def test_lines_that_only_look_like_versions_pass(self) -> None:
        for line in (
            "if #available(macOS 26.4, *) {",
            '.package(url: "https://github.com/x/swift-foo", from: "6.1.0")',
            'swiftlint = "6.2.1"',
            "// Decodes windows-1252 input.",
        ):
            with self.subTest(line=line):
                self.assertEqual(self.findings(versions(), {"a": f"{line}\n"}), [])

    def test_the_next_major_swift_is_caught(self) -> None:
        self.assertEqual(
            [says for _, _, says, _ in self.findings(versions(), {"a": "Swift 7.0\n"})],
            ["Swift 7.0"],
        )

    def test_files_that_keep_their_own_copy_are_compared(self) -> None:
        for path, line, says in (
            (
                "mise-tasks/vm/macos-base",
                '#USAGE   choices "15" "27"',
                '#USAGE   choices "15" "27"',
            ),
            (
                "mise-tasks/vm/linux-start",
                '#USAGE   choices "22.04" "26.04"',
                '#USAGE   choices "22.04" "26.04"',
            ),
            (
                "scripts/config/lima/linux.yaml",
                "noble/release-20000101/ubuntu-24.04-server-cloudimg-arm64.img",
                "/release-20000101/ubuntu-24.04-server",
            ),
            (
                "mise.toml",
                'DEVELOPER_DIR = "/Applications/Xcode-26.6.0.app"',
                "Xcode-26.6.0",
            ),
        ):
            with self.subTest(path=path):
                self.assertEqual(
                    [
                        found
                        for _, _, found, _ in self.findings(
                            versions(), {path: f"{line}\n"}
                        )
                    ],
                    [says],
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
            [("b.md", 1, "Xcode 26.4", "supported: 27.2, 26.6")],
        )

    def test_an_allowed_entry_nothing_needs_is_reported(self) -> None:
        allowed = (supported.Allowed("a.md", "Xcode 26.4", "when a feature arrived"),)

        self.assertEqual(
            [
                (path, says)
                for path, _, says, _ in self.findings(
                    versions(), {"a.md": "No version.\n"}, allowed
                )
            ],
            [("a.md", "ALLOWED entry Xcode 26.4")],
        )

    def test_a_runner_no_version_names_is_caught(self) -> None:
        files = {".github/workflows/docs.yml": "    runs-on: macos-15\n"}

        self.assertIn(
            (".github/workflows/docs.yml", 1, "macos-15", "supported: macos-26"),
            self.findings(versions(), files),
        )

    def test_the_static_sdk_table_has_exactly_the_supported_swifts(self) -> None:
        files = {supported.SWIFT_SDKS: json.dumps({"6.3.2": {}, "6.3.3": {}})}

        self.assertEqual(
            [says for _, _, says, _ in self.findings(versions(), files)],
            ["no entry for Swift 6.4.1", "an entry for Swift 6.3.2"],
        )

    def test_a_set_gets_a_job_for_each_tested_system(self) -> None:
        data = versions()
        older = data["older"]
        older["macos"]["runners"] = ["macos-26", "macos-26-intel"]

        outputs = supported.matrix(older)

        def jobs(key: str) -> list[tuple[str, str]]:
            return [(job["name"], job["os"]) for job in json.loads(outputs[key])["include"]]

        # Windows Server and Windows 11 are not tested in this data.
        self.assertEqual(
            jobs("test"),
            [
                ("macOS", "macos-26"),
                ("macOS, Examples", "macos-26"),
                ("Ubuntu", "ubuntu-24.04"),
                ("Ubuntu, Examples", "ubuntu-24.04"),
            ],
        )
        self.assertEqual(
            jobs("consumer"),
            [
                ("macOS, Intel", "macos-26-intel"),
                ("macOS", "macos-26"),
                ("Ubuntu", "ubuntu-24.04"),
            ],
        )


if __name__ == "__main__":
    unittest.main()
