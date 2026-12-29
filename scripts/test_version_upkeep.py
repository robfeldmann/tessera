"""Tests of `version_upkeep.py` against trimmed answers of its sources, recorded."""

from __future__ import annotations

import contextlib
import datetime
import io
import json
import sys
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import version_upkeep as upkeep  # noqa: E402

TODAY = datetime.date(2026, 12, 28)

VERSIONS = {
    "newest": {
        "swift": {"version": "6.4.4"},
        "xcode": {"version": "27.3"},
        "macos": {"version": "27.3.1", "runners": ["xcode-27"]},
        "ubuntu": {"version": "26.04", "runners": ["ubuntu-26.04"]},
        "windowsServer": {"version": "2025", "runners": ["windows-2025"]},
        "windows11": {"version": "26H2"},
    },
    "older": {
        "swift": {"version": "6.3.3"},
        "xcode": {"version": "26.6"},
        "macos": {"version": "26.7.5", "runners": ["macos-26"]},
        "ubuntu": {"version": "24.04", "runners": ["ubuntu-24.04"]},
        "windowsServer": {"version": "2022", "runners": ["windows-2022"]},
        "windows11": {"version": "25H2", "runners": ["windows-11-arm"]},
    },
}

RAW = "https://raw.githubusercontent.com/actions/runner-images/main/images/macos/"
BLOB = "https://github.com/actions/runner-images/blob/main/images/macos/"

README = f"""## Available Images

| Image | Architecture | YAML Label | Included Software |
| ----- | ------------ | ---------- | ----------------- |
| Ubuntu 26.04 | x64 | `ubuntu-latest` or `ubuntu-26.04` | [ubuntu-26.04] |
| Xcode 27<br>![badge](x) | arm64 | `xcode-27-xlarge` or `xcode-27` | [xcode-27] |
| macOS 26 Arm64 | arm64 | `macos-latest`, `macos-26` | [macOS-26-arm64] |

[ubuntu-26.04]: https://github.com/actions/runner-images/blob/main/ubuntu.md
[xcode-27]: {BLOB}xcode-27-arm64-Readme.md
[macOS-26-arm64]: {BLOB}macos-26-arm64-Readme.md
"""


def image(*rows: str) -> str:
    table = "\n".join(f"| {row} | build | /Applications/Xcode.app |" for row in rows)
    return f"""# macOS
### Xcode
| Version        | Build   | Path |
| -------------- | ------- | ---- |
{table}

#### Installed SDKs
| SDK | SDK Name | Xcode Version |
"""


def cycle(name, released="2024-01-01", ends=None, lts=True, latest=None, ended=False):
    return {
        "name": name,
        "releaseDate": released,
        "isLts": lts,
        "isEol": ended,
        "eolFrom": ends,
        "latest": {"name": latest or name},
    }


class Sources:
    """The sources' answers, which a test changes before it asks."""

    def __init__(self) -> None:
        self.swift = ["6.3.3", "6.4.3", "6.4.4"]
        self.xcode_27 = ["27.3", "27.2", "27.1 (default)"]
        self.xcode_26 = ["26.6 (default)", "26.5"]
        self.cycles = {
            "macos": [
                cycle("27", "2026-09-14", lts=False, latest="27.3.1"),
                cycle("26", "2025-09-15", lts=False, latest="26.7.5"),
                cycle("10.15", lts=False, latest="10.15.8", ended=True),
            ],
            "ubuntu": [
                cycle("26.10", "2026-10-15", "2027-07-15", lts=False),
                cycle("26.04", "2026-04-23", "2031-05-29"),
                cycle("24.04", "2024-04-25", "2029-05-31"),
            ],
            "windows-server": [
                cycle("2025", "2024-11-01", "2034-11-14"),
                cycle("23h2-ac", "2023-10-24", "2026-05-12", lts=False),
                cycle("2022", "2021-08-18", "2031-10-14"),
                cycle("2008-r2-sp1", "2011-02-22", "2020-01-14", ended=True),
            ],
            "windows": [
                cycle("11-26h2-e", "2026-09-29", "2029-10-09", lts=False),
                cycle("11-26h2-w", "2026-09-29", "2028-10-10", lts=False),
                cycle("11-26h1-w", "2026-02-10", "2028-03-14", lts=False),
                cycle("11-25h2-w", "2025-09-30", "2027-10-12", lts=False),
                cycle("11-24h2-iot-lts", "2024-10-01", "2034-10-10"),
            ],
        }
        self.answers: dict[str, str] = {}

    def get(self, url: str) -> str:
        if url in self.answers:
            return self.answers[url]
        if url == upkeep.SWIFT_RELEASES:
            return json.dumps([{"name": name} for name in self.swift])
        if url == upkeep.IMAGES:
            return README
        if url == f"{RAW}xcode-27-arm64-Readme.md":
            return image(*self.xcode_27)
        if url == f"{RAW}macos-26-arm64-Readme.md":
            return image(*self.xcode_26)
        for product, releases in self.cycles.items():
            if url == upkeep.END_OF_LIFE.format(product):
                return json.dumps({"result": {"releases": releases}})
        raise AssertionError(url)

    def find(self, today: datetime.date = TODAY) -> upkeep.Findings:
        return upkeep.find(VERSIONS, self.get, today)


class FindTests(unittest.TestCase):
    def setUp(self) -> None:
        self.sources = Sources()

    def test_nothing_is_due_when_the_file_names_the_latest_releases(self) -> None:
        self.assertFalse(self.sources.find())

    def test_a_newer_minor_release_is_a_move_and_not_a_patch(self) -> None:
        self.sources.swift += ["6.5.0", "6.5.1"]
        found = self.sources.find()
        self.assertEqual(
            found.new, ("Swift 6.5.1 is out; the newest here is 6.4.4.",)
        )
        self.assertEqual(found.patches, ())

    def test_a_newer_patch_release_replaces_the_one_in_its_set(self) -> None:
        self.sources.swift += ["6.3.4", "6.4.5"]
        self.sources.cycles["macos"][1]["latest"]["name"] = "26.8"
        found = self.sources.find()
        self.assertEqual(found.new, ())
        self.assertEqual(
            found.patches,
            (
                "Swift 6.4.5 replaces 6.4.4 in the newest set.",
                "Swift 6.3.4 replaces 6.3.3 in the older set.",
                "macOS 26.8 replaces 26.7.5 in the older set.",
            ),
        )

    def test_versions_compare_by_number(self) -> None:
        self.sources.swift += ["6.4.10", "6.4.9", "6.10.0", "6.9.0"]
        found = self.sources.find()
        self.assertEqual(
            found.new,
            (
                "Swift 6.9.0 is out; the newest here is 6.4.4.",
                "Swift 6.10.0 is out; the newest here is 6.4.4.",
            ),
        )
        self.assertEqual(
            found.patches, ("Swift 6.4.10 replaces 6.4.4 in the newest set.",)
        )

    def test_an_older_set_that_skips_a_release_is_reported(self) -> None:
        self.sources.swift.append("6.5.0")
        versions = json.loads(json.dumps(VERSIONS))
        versions["newest"]["swift"]["version"] = "6.5.0"
        self.assertEqual(
            upkeep.find(versions, self.sources.get, TODAY).new,
            (
                "Swift 6.3.3 is in the older set, but the release before 6.5.0 "
                "is 6.4.4.",
            ),
        )

    def test_two_sets_on_one_release_are_reported(self) -> None:
        versions = json.loads(json.dumps(VERSIONS))
        versions["older"]["windows11"]["version"] = "26H2"
        self.assertEqual(
            upkeep.find(versions, self.sources.get, TODAY).new,
            (
                "Windows 11 26H2 is in the older set, but the release before 26H2 "
                "is 25H2.",
            ),
        )

    def test_an_xcode_counts_once_an_image_has_it_outside_beta(self) -> None:
        self.sources.xcode_27 += ["27.4 (beta)", "28.0 (beta)"]
        self.assertFalse(self.sources.find())
        self.sources.xcode_27 += ["27.4"]
        self.assertEqual(
            self.sources.find().patches,
            ("Xcode 27.4 replaces 27.3 in the newest set.",),
        )

    def test_only_long_term_and_yearly_releases_count(self) -> None:
        self.sources.cycles["ubuntu"].append(cycle("27.04", "2027-04-20", lts=False))
        self.sources.cycles["windows"].append(cycle("11-27h1-w", lts=False))
        self.assertFalse(self.sources.find(datetime.date(2027, 5, 1)))
        self.sources.cycles["ubuntu"].append(cycle("28.04", "2028-04-20"))
        self.sources.cycles["windows"].append(cycle("11-27h2-w", "2027-09-28"))
        self.assertFalse(self.sources.find(datetime.date(2027, 5, 1)))
        self.assertEqual(
            self.sources.find(datetime.date(2028, 5, 1)).new,
            (
                "Ubuntu 28.04 is out; the newest here is 26.04.",
                "Windows 11 27H2 is out; the newest here is 26H2.",
            ),
        )

    def test_support_that_ends_soon_is_said_weeks_ahead(self) -> None:
        end = datetime.date(2027, 10, 12)
        before = end - upkeep.WARNING - datetime.timedelta(days=1)
        self.assertEqual(self.sources.find(before).ending, ())
        self.assertEqual(
            self.sources.find(end - upkeep.WARNING).ending,
            ("Windows 11 25H2 (older set) loses support on 2027-10-12.",),
        )

    def test_support_that_has_ended_is_said_as_over(self) -> None:
        self.sources.cycles["macos"][1]["isEol"] = True
        found = self.sources.find(datetime.date(2027, 10, 12))
        self.assertEqual(
            found.ending,
            (
                "macOS 26.7.5 (older set) is out of support.",
                "Windows 11 25H2 (older set) is out of support since 2027-10-12.",
            ),
        )

    def test_a_malformed_source_is_an_error_and_not_nothing_new(self) -> None:
        ubuntu = upkeep.END_OF_LIFE.format("ubuntu")
        xcode = f"{RAW}xcode-27-arm64-Readme.md"
        for url, answer in (
            (upkeep.SWIFT_RELEASES, "<html>"),
            (upkeep.SWIFT_RELEASES, "[]"),
            (upkeep.SWIFT_RELEASES, '[{"tag": "swift-6.4.4-RELEASE"}]'),
            (upkeep.IMAGES, "## Available Images\n"),
            (upkeep.IMAGES, README.replace("`xcode-27`", "`xcode-27-new`")),
            (xcode, "# macOS\n"),
            (xcode, image("27.3", "27.4 Release Candidate")),
            (ubuntu, '{"result": {"releases": []}}'),
            (ubuntu, '{"result": {"releases": [{"name": "26.04"}]}}'),
        ):
            with self.subTest(url=url, answer=answer):
                self.sources.answers = {url: answer}
                with self.assertRaises(upkeep.SourceError):
                    self.sources.find()

    def test_a_missing_end_of_support_is_an_error_except_for_macos(self) -> None:
        self.assertIsNone(self.sources.cycles["macos"][0]["eolFrom"])
        self.sources.cycles["windows"][3]["eolFrom"] = None
        with self.assertRaises(upkeep.SourceError):
            self.sources.find()

    def test_a_source_that_does_not_answer_is_an_error(self) -> None:
        refused = OSError("refused")
        with mock.patch("urllib.request.urlopen", side_effect=refused):
            with self.assertRaises(upkeep.SourceError):
                upkeep.fetch(upkeep.SWIFT_RELEASES)

    def test_a_source_that_fails_fails_the_run(self) -> None:
        failure = upkeep.SourceError("gone")
        with mock.patch.object(upkeep, "fetch", side_effect=failure):
            with contextlib.redirect_stderr(io.StringIO()):
                self.assertEqual(upkeep.main(["--dry-run"]), 1)

    def test_an_image_without_a_link_is_an_error(self) -> None:
        readme = README.replace("[xcode-27]: ", "[other]: ")
        self.sources.answers = {upkeep.IMAGES: readme}
        with self.assertRaisesRegex(upkeep.SourceError, "no link for the image"):
            self.sources.find()

    def test_a_source_without_a_version_the_file_names_is_an_error(self) -> None:
        for change in (
            lambda: self.sources.swift.remove("6.4.4"),
            lambda: self.sources.xcode_26.remove("26.6 (default)"),
            lambda: self.sources.cycles["windows-server"].pop(2),
        ):
            self.sources = Sources()
            change()
            with self.assertRaises(upkeep.SourceError):
                self.sources.find()


def issue(number: int, body: str, title: str = upkeep.TITLE) -> dict:
    return {"number": number, "title": title, "body": body}


class IssueTests(unittest.TestCase):
    def test_findings_open_one_issue(self) -> None:
        other = issue(3, "x", title="Another report")
        self.assertEqual(
            upkeep.decide("body\n", [other]), [("create", None, "body\n")]
        )

    def test_the_same_findings_leave_the_open_issue_alone(self) -> None:
        self.assertEqual(upkeep.decide("a\n- b\n", [issue(7, "a\r\n- b")]), [])

    def test_added_findings_edit_the_oldest_issue_and_comment(self) -> None:
        self.assertEqual(
            upkeep.decide("- new\n- kept", [issue(9, "x"), issue(7, "- kept")]),
            [
                ("edit", 7, "- new\n- kept"),
                ("comment", 7, "New since the last text:\n\n- new"),
                ("close", 9, None),
            ],
        )

    def test_findings_that_only_leave_are_edited_without_a_comment(self) -> None:
        self.assertEqual(
            upkeep.decide("- kept", [issue(7, "- gone\n- kept")]),
            [("edit", 7, "- kept")],
        )

    def test_nothing_due_closes_only_the_jobs_own_issue(self) -> None:
        open_issues = [issue(7, "old"), issue(3, "x", title="Another report")]
        self.assertEqual(upkeep.decide(None, open_issues), [("close", 7, None)])
        self.assertEqual(upkeep.decide(None, []), [])

    def test_the_jobs_open_issues_are_listed_then_written(self) -> None:
        listing = json.dumps([issue(7, "- old")])
        with mock.patch.object(upkeep, "gh", return_value=listing) as gh:
            with contextlib.redirect_stdout(io.StringIO()):
                upkeep.file_issue("- new")
        self.assertEqual(
            [call.args for call in gh.call_args_list],
            [
                (
                    *("list", "--state", "open", "--author", "github-actions[bot]"),
                    *("--limit", "100", "--json", "number,title,body"),
                ),
                ("edit", "7", "--body", "- new"),
                ("comment", "7", "--body", "New since the last text:\n\n- new"),
            ],
        )

    def test_the_issue_says_each_kind_apart_and_links_to_the_guide(self) -> None:
        body = upkeep.issue_body(upkeep.Findings(("A.",), (), ("B.",)), "o/r")
        self.assertIn("## A new release, so the oldest leaves\n\n- A.", body)
        self.assertIn("## Support ends\n\n- B.", body)
        self.assertNotIn("patch", body)
        self.assertIn("https://github.com/o/r/blob/main/docs/guides/", body)


if __name__ == "__main__":
    unittest.main()
