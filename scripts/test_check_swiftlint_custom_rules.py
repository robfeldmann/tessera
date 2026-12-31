"""Tests for check_swiftlint_custom_rules.py."""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import check_swiftlint_custom_rules as custom_rules  # noqa: E402

CONFIG = Path(__file__).resolve().parent.parent / ".swiftlint.yml"


class RepositoryRules(unittest.TestCase):
    def setUp(self) -> None:
        self.rules = custom_rules.parse_rules(CONFIG.read_text(encoding="utf-8"))

    def found(self, source: str) -> list[tuple[int, str]]:
        return [
            (line, rule.identifier)
            for line, rule in custom_rules.violations(source, self.rules)
        ]

    def test_each_rule_finds_its_violation(self) -> None:
        source = "// Copyright 2026\n@Test\nfunc thingWorks() {}\nprint(1)\n"
        self.assertEqual(
            self.found(source),
            [
                (1, "no_file_header"),
                (2, "swift_testing_sentence_test_names"),
                (4, "no_print"),
            ],
        )

    def test_accepted_code_passes(self) -> None:
        self.assertEqual(self.found("@Test\nfunc `thing works`() {}\nlog(1)\n"), [])

    def test_a_disabled_region_ends_where_the_rule_is_enabled(self) -> None:
        source = (
            "// swiftlint:disable no_print\nprint(1)\n"
            "// swiftlint:enable no_print\nprint(2)\n"
        )
        self.assertEqual(self.found(source), [(4, "no_print")])

    def test_a_command_for_one_line_covers_that_line_only(self) -> None:
        source = (
            "print(1)  // swiftlint:disable:this no_print\nprint(2)\n"
            "// swiftlint:disable:next no_print\nprint(3)\n"
            "print(4)\n// swiftlint:disable:previous no_print\n"
        )
        self.assertEqual(self.found(source), [(2, "no_print")])

    def test_disabling_another_rule_changes_nothing(self) -> None:
        source = "// swiftlint:disable force_try\nprint(1)\n"
        self.assertEqual(self.found(source), [(2, "no_print")])


class Configuration(unittest.TestCase):
    def test_an_unknown_setting_is_an_error(self) -> None:
        config = "custom_rules:\n  one:\n    regex: 'a'\n    match_kinds: comment\n"
        with self.assertRaisesRegex(ValueError, "match_kinds is not supported"):
            custom_rules.parse_rules(config)

    def test_a_configuration_without_custom_rules_is_an_error(self) -> None:
        with self.assertRaisesRegex(ValueError, "found no custom rules"):
            custom_rules.parse_rules("disabled_rules:\n  - todo\n")


if __name__ == "__main__":
    unittest.main()
