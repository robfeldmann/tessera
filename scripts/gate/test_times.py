"""Tests for the report of the test time a change adds."""

from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import times  # noqa: E402


def suites(**seconds: float) -> dict[tuple[str, str], float]:
    return {(f"Core.{suite}", "`a test`()"): time for suite, time in seconds.items()}


class ReadTimes(unittest.TestCase):
    def test_a_test_keeps_its_name_when_its_line_moves_and_a_slash_in_it_parts_nothing(self):
        def stream(line: int) -> str:
            name = "`draws kinds/menu`()"
            test = f"Core.Outer/Inner/{name}/Foo.swift:{line}:4"
            suite = {"id": "Core.Outer/Inner", "kind": "suite", "name": "Inner"}
            records = [
                {"kind": "test", "payload": suite},
                {"kind": "test", "payload": {"id": test, "kind": "function", "name": name}},
            ]
            for kind, instant in (("testStarted", 10.0), ("testEnded", 12.5)):
                payload = {"instant": {"absolute": instant}, "kind": kind, "testID": test}
                records.append({"kind": "event", "payload": payload})
            return "\n".join(map(json.dumps, records)) + '\n{"kind": "ev'

        with tempfile.TemporaryDirectory() as folder:
            for line in (12, 40):
                (Path(folder) / "tests.jsonl").write_text(stream(line))
                self.assertEqual(
                    times.read_times(Path(folder)),
                    {("Core.Outer/Inner", "`draws kinds/menu`()"): 2.5},
                )


class Report(unittest.TestCase):
    def test_new_tests_are_named_only_over_the_budget(self):
        before = suites(Old=5)
        after = before | {("Core.Old", "`searches`()"): 9.0, ("Core.New", "`b`()"): 2.0}
        self.assertEqual(times.report(before, after, 12), ["2 new tests take 11.0 s"])
        self.assertEqual(
            times.report(before, after, 10),
            [
                "2 new tests take 11.0 s, over the budget of 10 s; the slowest:",
                "     9.0 s  Core.Old/`searches`()",
                "     2.0 s  Core.New/`b`()",
            ],
        )

    def test_a_suite_that_grew_is_named_and_a_slower_run_is_not(self):
        before = suites(A=4, B=8, C=6, D=0.1)
        slower = {test: seconds * 1.6 for test, seconds in before.items()}
        self.assertEqual(times.report(before, slower, 10), ["0 new tests take 0.0 s"])
        self.assertEqual(
            times.report(before, slower | suites(A=16), 10)[1:],
            ["Core.A grew to 16.0 s, where the rest of the run suggests 6.4 s"],
        )

    def test_a_suite_slow_in_one_run_only_is_not_named(self):
        before = suites(A=4, B=8, C=6)
        after = times.fastest([suites(A=16, B=8, C=6), suites(A=4.2)])
        self.assertEqual(times.report(before, after, 10), ["0 new tests take 0.0 s"])


if __name__ == "__main__":
    unittest.main()
