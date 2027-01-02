"""Tests for the gate runner: what fails a lane, and what a stopped gate leaves behind."""

from __future__ import annotations

import contextlib
import io
import json
import os
import signal
import subprocess
import sys
import tempfile
import textwrap
import threading
import time
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build  # noqa: E402
import gate  # noqa: E402
import listing  # noqa: E402
import selftest  # noqa: E402

SUITE = "Core.FooTests"


def events(*tests: str, cut: bool = False, fail: str | None = None) -> list[str]:
    """The event stream of a process that ran `tests`, the last cut short when `cut`."""

    def line(record: str, **payload: object) -> str:
        return json.dumps({"kind": record, "payload": payload, "version": 0})

    lines = [line("test", kind="suite", id=SUITE)]
    lines += [line("test", kind="function", id=f"{t}/Foo.swift:1:2") for t in tests]
    for index, test in enumerate(tests):
        identifier = f"{test}/Foo.swift:1:2"
        lines.append(line("event", kind="testStarted", testID=identifier))
        if test == fail:
            lines.append(
                line(
                    "event",
                    kind="issueRecorded",
                    testID=identifier,
                    issue={"isKnown": False},
                    messages=[{"symbol": "fail", "text": "1 is not 2"}],
                )
            )
        if cut and index == len(tests) - 1:
            return [*lines, '{"kind":"ev']
        lines.append(line("event", kind="testEnded", testID=identifier))
    return [*lines, line("event", kind="runEnded")]


class JudgeTests(unittest.TestCase):
    def test_a_bundle_that_dies_after_another_ended_is_a_problem(self) -> None:
        started = json.dumps({"kind": "event", "payload": {"kind": "runStarted"}})
        lines = [started, *events("A.one()"), started]
        self.assertIn(
            "the test process ended before its run did",
            gate.judge_tests(gate.read_events(lines)),
        )

    def judged(self, lines: list[str]) -> list[str]:
        return gate.judge_tests(gate.read_events(lines))

    def test_tests_that_all_ended_pass(self) -> None:
        self.assertEqual(self.judged(events(f"{SUITE}/a()", f"{SUITE}/b()")), [])

    def test_a_filter_that_matches_nothing_fails(self) -> None:
        self.assertEqual(self.judged(events()), ["no test ran"])

    def test_a_process_that_died_names_the_test_it_was_in(self) -> None:
        problems = self.judged(events(f"{SUITE}/a()", f"{SUITE}/b()", cut=True))
        self.assertEqual(
            problems,
            [
                "the test process ended before its run did",
                f"{SUITE}/b(): started and did not end",
            ],
        )

    def test_an_issue_is_named_with_its_test(self) -> None:
        self.assertEqual(
            self.judged(events(f"{SUITE}/a()", fail=f"{SUITE}/a()")),
            [f"{SUITE}/a(): 1 is not 2"],
        )


class CompareTests(unittest.TestCase):
    def test_a_test_that_shares_its_name_and_did_not_run_is_missed(self) -> None:
        same = events(f"{SUITE}/a()")
        moved = [line.replace("Foo.swift:1:2", "Foo.swift:9:2") for line in same]
        listed, ran = gate.read_events([*same, *moved]).found, gate.read_events(same).started
        self.assertEqual(
            gate.compare("test", listed, ran), [f"test did not run: {SUITE}/a()/Foo.swift:9:2"]
        )

    def test_a_name_that_ran_never_twice_or_unlisted_is_a_problem(self) -> None:
        self.assertEqual(
            gate.compare("test", ["a", "b", "c"], ["b", "b", "c", "d"]),
            ["test did not run: a", "test is not listed: d", "test ran 2 times: b"],
        )


class SelectTests(unittest.TestCase):
    LANES = [
        gate.Lane("build/tests", ()),
        gate.Lane("tests/a", (), needs=("build/tests",)),
        gate.Lane("tests/b", (), needs=("build/tests",)),
        gate.Lane("lint", ()),
    ]

    def names(self, *only: str) -> list[str]:
        return [lane.name for lane in gate.select(self.LANES, only)]

    def test_a_group_brings_its_lanes_and_what_they_need(self) -> None:
        self.assertEqual(self.names("tests"), ["build/tests", "tests/a", "tests/b"])
        self.assertEqual(self.names("tests/b"), ["build/tests", "tests/b"])

    def test_an_unknown_lane_is_an_error(self) -> None:
        with self.assertRaises(ValueError):
            self.names("test")


class TallyTests(unittest.TestCase):
    def test_a_skipped_group_is_not_counted_from_an_earlier_run(self) -> None:
        results = {lane.name: gate.Result("SKIP") for lane in gate.lanes()}
        self.assertEqual(gate.tally(results), (gate.Result("PASS"), {}))


class ShardTests(unittest.TestCase):
    def test_a_test_runs_in_the_first_shard_that_matches_it(self) -> None:
        shards = (gate.Shard("a", "A"), gate.Shard("b", "B"))
        with mock.patch.dict(gate.SHARDS, {"tests": shards}):
            chosen = [
                [a for a in lane.command if a in ("--filter", "--skip", "A", "B")]
                for lane in gate.test_lanes("tests")
            ]
        self.assertEqual(
            chosen,
            [["--filter", "A"], ["--filter", "B", "--skip", "A"], ["--skip", "A", "--skip", "B"]],
        )


class TreeTests(unittest.TestCase):
    def setUp(self) -> None:
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = Path(folder.name)
        patch = mock.patch.object(gate, "ROOT", self.folder)
        patch.start()
        self.addCleanup(patch.stop)
        self.git("init", "--quiet")
        (self.folder / "a").write_text("1")
        self.commit()

    def git(self, *arguments: str) -> None:
        identity = ("-c", "user.name=t", "-c", "user.email=t@t", "-c", "commit.gpgsign=false")
        hooks = ("-c", "core.hooksPath=/dev/null")
        subprocess.run(["git", *identity, *hooks, *arguments], cwd=self.folder, check=True)

    def commit(self) -> str:
        self.git("add", "--all")
        self.git("commit", "--quiet", "--message", "c")
        return gate.tree_state().commit

    def test_a_file_that_changed_came_or_went_fails(self) -> None:
        (self.folder / "b").write_text("1")
        before = gate.tree_state()
        self.assertEqual(gate.tree_result(before, gate.tree_state()).status, "PASS")
        (self.folder / "a").write_text("2")
        (self.folder / "b").unlink()
        (self.folder / "c").write_text("1")
        self.assertEqual(
            gate.tree_result(before, gate.tree_state()).problems,
            [f"changed during the gate: {name}" for name in ("a", "b", "c")],
        )

    def test_a_commit_fails_and_names_what_it_changed(self) -> None:
        before = gate.tree_state()
        (self.folder / "a").write_text("2")
        after = self.commit()
        self.assertEqual(
            gate.tree_result(before, gate.tree_state()).problems,
            [
                f"the commit changed during the gate: {before.commit[:12]} to {after[:12]}",
                "changed during the gate: a",
            ],
        )


class RunTests(unittest.TestCase):
    def setUp(self) -> None:
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = Path(folder.name)
        patch = mock.patch.object(gate, "OUT", self.folder)
        patch.start()
        self.addCleanup(patch.stop)

    def run_lanes(self, *lanes: gate.Lane, pool: int = 4, limit: float = 30) -> dict[str, str]:
        results = gate.run(lanes, pool, dict(os.environ), lambda *_: None, limit)
        return {name: result.status for name, result in results.items()}

    def shell(self, name: str, script: str, **options: object) -> gate.Lane:
        return gate.Lane(name, ("/bin/sh", "-c", script), **options)

    def test_every_lane_ends_whatever_another_does(self) -> None:
        self.assertEqual(
            self.run_lanes(
                self.shell("bad", "exit 3"),
                self.shell("good", "true"),
                self.shell("lost", "true", needs=("bad",)),
                self.shell("judged", "true", judge=lambda: ["no test ran"]),
                self.shell("killed", "kill -SEGV $$"),
            ),
            {"bad": "FAIL", "good": "PASS", "judged": "FAIL", "killed": "FAIL", "lost": "SKIP"},
        )

    def test_a_lane_that_hangs_fails_and_is_ended(self) -> None:
        marker = self.folder / "pid"
        lane = self.shell("slow", f"sleep 60 & echo $! > {marker}; wait")
        self.assertEqual(self.run_lanes(lane, limit=0.5), {"slow": "FAIL"})
        self.assertNotIn(int(marker.read_text()), gate.process_table())

    def test_a_pool_of_one_runs_one_lane_at_a_time(self) -> None:
        held = self.folder / "held"
        script = f"mkdir {held} && sleep 0.2 && rmdir {held}"
        lanes = [self.shell(name, script) for name in "abc"]
        self.assertEqual(set(self.run_lanes(*lanes, pool=1).values()), {"PASS"})

    def test_a_lane_that_found_the_build_database_busy_runs_again(self) -> None:
        script = f"mkdir {self.folder}/ran || exit 0; echo error: {gate.DATABASE_BUSY}; exit 1"
        with contextlib.redirect_stdout(io.StringIO()) as printed:
            self.assertEqual(self.run_lanes(self.shell("a", script)), {"a": "PASS"})
        self.assertEqual(printed.getvalue().count("AGAIN a: "), 1)

    def test_a_lane_that_always_finds_the_build_database_busy_fails_at_its_limit(self) -> None:
        script = f"echo error: {gate.DATABASE_BUSY}; sleep 0.2; exit 1"
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(self.run_lanes(self.shell("a", script), limit=1), {"a": "FAIL"})


class ListingTests(unittest.TestCase):
    def setUp(self) -> None:
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.path = Path(folder.name) / "list.jsonl"

    def test_every_bundle_of_a_listing_keeps_its_events(self) -> None:
        # Each test bundle writes the stream from the start.
        with listing.collected(self.path) as pipe:
            for test in ("A.one()", "B.two()"):
                pipe.write_text("\n".join(events(test)) + "\n")
        found = gate.read_events(self.path.read_text().splitlines()).found
        self.assertEqual(found, {"A.one()/Foo.swift:1:2", "B.two()/Foo.swift:1:2"})

    def test_a_printed_test_without_events_fails_the_listing(self) -> None:
        run = gate.read_events(events("A.Suite/one()"))
        printed = "[xq] swift test: done\nA.Suite/one()\nB.`two words`(value:)\n"
        self.assertEqual(
            gate.judge_listing(run, printed),
            ["test is printed and not in the events: B.`two words`(value:)"],
        )


    def test_a_name_printed_with_its_location_is_compared_too(self) -> None:
        # Swift 6.3 prints where each test is.
        run = gate.read_events(events("A.Suite/one()"))
        printed = "A.Suite/one()/Foo.swift:1:2\nA.Suite/two()/Foo.swift:3:4\n"
        self.assertEqual(
            gate.judge_listing(run, printed),
            ["test is printed and not in the events: A.Suite/two()"],
        )


class BuildTests(unittest.TestCase):
    """The layout and plan of SwiftPM's native build system."""

    def setUp(self) -> None:
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.scratch = Path(folder.name).resolve()
        self.products = self.scratch / "arm64/debug"
        (self.products / "Modules").mkdir(parents=True)

    def plan(self, *products: str) -> None:
        lines = [f'"{self.products}/{product}"' for product in products]
        (self.scratch / "debug.yaml").write_text("\n".join(lines))

    def test_what_the_last_build_does_not_list_is_stale(self) -> None:
        for name in ("Modules/A.swiftmodule", "Modules/Gone.swiftmodule", "app", "gone"):
            (self.products / name).touch(0o755)
        (self.products / "notes").touch(0o644)
        self.plan("Modules/A.swiftmodule", "app")
        self.assertEqual(
            build.stale(self.scratch, self.products),
            ["Modules/Gone.swiftmodule", "gone"],
        )

    def test_a_discarded_folder_leaves_nothing(self) -> None:
        build.discard(self.scratch, self.products)
        self.assertEqual(list((self.scratch / "arm64").iterdir()), [])


class SwiftBuildTests(unittest.TestCase):
    """The layout and plan of Swift Build."""

    def setUp(self) -> None:
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.scratch = Path(folder.name).resolve()
        self.products = self.scratch / "out/Products/Debug"
        self.products.mkdir(parents=True)

    def test_what_the_last_build_does_not_list_is_stale(self) -> None:
        for name in ("A_B.swiftmodule", "Gone.swiftmodule"):
            (self.products / name).mkdir()
        for name in ("app", "gone"):
            (self.products / name).touch(0o755)
        plan = [
            {"type": "project", "contents": {}},
            {"type": "target", "contents": {"name": "A-B"}},
            {
                "type": "target",
                "contents": {
                    "name": "app-product",
                    "productTypeIdentifier": "com.apple.product-type.tool",
                },
            },
        ]
        (self.scratch / "manifest.pif").write_text(json.dumps(plan))
        self.assertEqual(
            build.stale(self.scratch, self.products), ["Gone.swiftmodule", "gone"]
        )

    def test_a_program_whose_target_is_now_a_library_is_stale(self) -> None:
        (self.products / "tool-x").touch(0o755)
        library = "com.apple.product-type.library.static"
        plan = [
            {"type": "target", "contents": {"name": "tool-x"}},
            {
                "type": "target",
                "contents": {
                    "name": "tool-x-product",
                    "productTypeIdentifier": library,
                },
            },
        ]
        (self.scratch / "manifest.pif").write_text(json.dumps(plan))
        self.assertEqual(build.stale(self.scratch, self.products), ["tool-x"])

    def test_a_discarded_folder_takes_the_record_of_its_build_with_it(self) -> None:
        (self.scratch / "out/Intermediates.noindex").mkdir()
        build.discard(self.scratch, self.products)
        self.assertEqual(list(self.scratch.iterdir()), [])


class ProcessTableTests(unittest.TestCase):
    def test_a_process_that_ended_is_not_in_the_table(self) -> None:
        # Nothing waits for the child before the end, so it stays listed as ended.
        child = subprocess.Popen(["/bin/sleep", "60"])
        self.addCleanup(child.wait)
        self.assertIn(child.pid, gate.process_table())
        child.kill()
        deadline = time.monotonic() + 5
        while child.pid in gate.process_table() and time.monotonic() < deadline:
            time.sleep(0.01)
        self.assertNotIn(child.pid, gate.process_table())


class StopTests(unittest.TestCase):
    # A lane whose child leads a session of its own and ignores the polite signal.
    CHILD = "import os, signal, time; signal.signal(signal.SIGTERM, signal.SIG_IGN); time.sleep(60)"

    def gate_process(self, folder: str, leader: str) -> tuple[subprocess.Popen[bytes], int]:
        """A process that runs one lane, and the process that lane started.

        `leader` is what the lane's own process does once it has started the other.
        """
        marker = Path(folder) / "pid"
        lane = textwrap.dedent(f"""
            import subprocess, sys, time
            child = subprocess.Popen([sys.executable, "-c", {self.CHILD!r}], process_group=0)
            time.sleep(0.3)
            open({str(marker)!r}, "w").write(str(child.pid))
            {leader}
        """)
        runner = textwrap.dedent(f"""
            import os, signal, sys
            from pathlib import Path
            sys.path.insert(0, {str(Path(gate.__file__).parent)!r})
            import gate
            gate.OUT = Path({folder!r})
            gate.stop.__defaults__ = (0.5,)
            for number in (signal.SIGINT, signal.SIGTERM):
                signal.signal(number, gate.cancel)
            lane = gate.Lane("lane", (sys.executable, "-c", {lane!r}))
            other = gate.Lane("other", ("/bin/sleep", "60"))
            try:
                gate.run([lane, other], 2, dict(os.environ), lambda *_: None)
            except gate.Cancelled:
                sys.exit(130)
        """)
        process = subprocess.Popen([sys.executable, "-c", runner])
        deadline = time.monotonic() + 10
        while not (marker.exists() and marker.read_text()) and time.monotonic() < deadline:
            time.sleep(0.05)
        child = int(marker.read_text())
        self.addCleanup(self.end, child)
        return process, child

    @staticmethod
    def end(pid: int) -> None:
        with contextlib.suppress(ProcessLookupError):
            os.kill(pid, signal.SIGKILL)

    def cancelled(self, *signals: int, leader: str) -> bool:
        """Whether the process a lane started is gone once the gate is."""
        with tempfile.TemporaryDirectory() as folder:
            process, child = self.gate_process(folder, leader)
            for number in signals:
                process.send_signal(number)
                time.sleep(0.05)
            self.assertEqual(process.wait(timeout=10), 130)
            return child not in gate.process_table()

    def test_a_cancelled_gate_ends_what_its_lanes_started(self) -> None:
        for number in (signal.SIGINT, signal.SIGTERM):
            with self.subTest(number):
                self.assertTrue(self.cancelled(number, leader="child.wait()"))

    # `xq` passes one Ctrl-C on as two interrupts.
    def test_a_second_signal_does_not_cut_the_ending_short(self) -> None:
        self.assertTrue(self.cancelled(signal.SIGINT, signal.SIGINT, leader="child.wait()"))

    def test_what_a_lane_left_behind_when_it_ended_is_ended(self) -> None:
        self.assertTrue(self.cancelled(signal.SIGINT, leader="sys.exit()"))


class SelftestTests(unittest.TestCase):
    def test_every_lane_owns_a_fault(self) -> None:
        owners = {fault.lane for fault in selftest.FAULTS}
        lanes = {lane.name for lane in gate.lanes()}
        self.assertEqual(
            {n for n in lanes if not {n, n.split("/")[0]} & owners}, {"list/examples", "list/tests"}
        )

    # The self-test runs these tests too, while the file of a fault has it.
    @unittest.skipIf(selftest.SEEDED in os.environ, "a fault is seeded")
    def test_every_fault_finds_the_text_it_changes(self) -> None:
        for fault in selftest.FAULTS:
            text = (gate.ROOT / fault.path).read_text(encoding="utf-8")
            with self.subTest(fault.name):
                self.assertNotEqual(fault.seeded(text), text)


class SeededTests(unittest.TestCase):
    def setUp(self) -> None:
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        for name, value in {"ROOT": self.root, "OUT": self.root}.items():
            patch = mock.patch.object(gate, name, value)
            patch.start()
            self.addCleanup(patch.stop)
        self.file = self.root / "a"
        self.file.write_text("one")
        self.file.chmod(0o755)
        self.fault = selftest.Fault("f", "lint", "a", "one", "two", "said")

    def test_a_fault_is_taken_back(self) -> None:
        with selftest.seeded(self.fault):
            self.assertEqual(self.file.read_text(), "two")
        self.assertEqual((self.file.read_text(), self.file.stat().st_mode & 0o777), ("one", 0o755))

    def test_an_edit_made_while_a_fault_is_seeded_is_kept(self) -> None:
        with self.assertRaisesRegex(SystemExit, "a was edited"), selftest.seeded(self.fault):
            self.file.write_text("two and mine")
        self.assertEqual(self.file.read_text(), "two and mine")

    def test_text_that_a_passing_log_holds_proves_nothing(self) -> None:
        (self.root / "lint.log").write_text("it said so")
        self.assertEqual(selftest.unproving([self.fault]), ["f: `said` is in a log that passed"])


class MainTests(unittest.TestCase):
    def setUp(self) -> None:
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.out = Path(folder.name)
        lanes = [gate.Lane("lint", ("true",)), gate.Lane("docs", ("sleep", "30"))]
        for name, value in {
            "OUT": self.out,
            "join_queue": lambda: None,
            "lanes": lambda: lanes,
            "received": [],
            "refuse_network_volume": lambda: None,
            "tally": lambda _: (gate.Result("PASS"), {}),
            "tree_state": lambda: gate.Tree("c0ffee", {}),
        }.items():
            patch = mock.patch.object(gate, name, value)
            patch.start()
            self.addCleanup(patch.stop)
        for number in (signal.SIGHUP, signal.SIGINT, signal.SIGTERM):
            self.addCleanup(signal.signal, number, signal.getsignal(number))

    def test_a_run_of_some_lanes_never_says_the_gate_passed(self) -> None:
        with contextlib.redirect_stdout(io.StringIO()) as output:
            self.assertEqual(gate.main(["--only", "lint"]), 0)
        self.assertNotIn("GATE", output.getvalue())
        self.assertIn("LANES PASSED (lint)", output.getvalue())
        summary = json.loads((self.out / "summary.json").read_text())
        self.assertEqual((summary["commit"], summary["only"]), ("c0ffee", ["lint"]))

    def test_a_cancelled_gate_leaves_no_summary_of_the_one_before(self) -> None:
        (self.out / "summary.json").write_text("{}")
        threading.Timer(0.5, os.kill, (os.getpid(), signal.SIGTERM)).start()
        with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(gate.main([]), 130)
        self.assertFalse((self.out / "summary.json").exists())


class ReportTests(unittest.TestCase):
    def test_a_lane_prints_its_status_name_and_seconds(self) -> None:
        with (
            tempfile.TemporaryDirectory() as folder,
            mock.patch.object(gate, "OUT", Path(folder)),
            contextlib.redirect_stdout(io.StringIO()) as output,
        ):
            gate.printed("docs", gate.Result("PASS", 12.4))
            gate.printed("lint", gate.Result("FAIL", 3, ["exit status 1"]))
            gate.printed("tests", gate.Result("SKIP", problems=["build failed"]))
        self.assertEqual(
            output.getvalue(),
            "PASS  docs (12s)\nFAIL  lint (3s)\n      exit status 1\nSKIP  tests (build failed)\n",
        )


if __name__ == "__main__":
    unittest.main()
