"""Tests for the check that finds words a program cannot replace."""

from __future__ import annotations

import importlib.util
import sys
import unittest
from pathlib import Path

WORDS_PATH = Path(__file__).with_name("words.py")
SPEC = importlib.util.spec_from_file_location("words", WORDS_PATH)
assert SPEC and SPEC.loader
words = importlib.util.module_from_spec(SPEC)
sys.modules["words"] = words
SPEC.loader.exec_module(words)


class WordsTests(unittest.TestCase):
    def texts(self, source: str) -> list[str]:
        return [text for _, text in words.findings(source)]

    def test_words_written_into_a_view_are_found_with_their_line(self) -> None:
        source = 'let one = "a"\nText("Running")\nText("more lines")\n'
        self.assertEqual(words.findings(source), [(2, "Running"), (3, "more lines")])

    def test_words_around_an_interpolation_are_found_and_code_in_it_is_not(self) -> None:
        self.assertEqual(self.texts('Text("\\(rows.count(of: "x")) more lines")'), [r"\(…) more lines"])

    def test_a_lower_case_word_beside_a_value_is_found(self) -> None:
        self.assertEqual(self.texts('let a = "\\(place + 1) of \\(total)"'), [r"\(…) of \(…)"])
        self.assertEqual(self.texts('let a = "\\(rows) selected"'), [r"\(…) selected"])
        self.assertEqual(self.texts('let a = "\\(id)-head"; let b = "row\\(id)"'), [])

    def test_a_lone_word_drawn_as_text_is_found(self) -> None:
        self.assertEqual(self.texts('Text("free"); Button("OK") {}; Tag("free")'), ["OK", "free"])

    def test_a_word_inside_an_interpolation_is_found(self) -> None:
        self.assertEqual(self.texts('Text("\\(isOpen ? "Open" : name)")'), ["Open"])

    def test_a_lone_lower_case_word_counts_only_as_a_label(self) -> None:
        self.assertEqual(self.texts('key("a", "tabs")\nkey("b", label: "close")'), ["close"])
        self.assertEqual(self.texts('key(label: isOpen ? "close" : word)'), ["close"])

    def test_a_key_no_legend_lists_keeps_its_label(self) -> None:
        source = 'key(f(1), label: "close", isListed: false)\nkey(label: "shut", isListed:false)\nkey(label: "open", isListed: true)'
        self.assertEqual(self.texts(source), ["open"])

    def test_comments_and_messages_to_a_developer_are_not_read(self) -> None:
        source = """
        /// Draws "No results" when `"Nothing found"`.
        precondition(rows > 0, "A table needs rows")
        """
        self.assertEqual(self.texts(source), [])

    def test_a_string_that_holds_a_comment_mark_does_not_end_the_line(self) -> None:
        self.assertEqual(self.texts('Text("https://x"); Text("Not found")'), ["Not found"])

    def test_raw_and_multiline_literals_are_read_to_their_end(self) -> None:
        source = 'let a = #"say "Yes" now"#\nlet b = """\n  No "rows"\n  """\nlet c = "x"'
        self.assertEqual(len(self.texts(source)), 2)


if __name__ == "__main__":
    unittest.main()
