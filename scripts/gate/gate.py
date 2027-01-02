#!/usr/bin/env python3
"""Run Tessera's whole gate: every check a change passes before review.

    mise run ci:gate [--only LANE]... [--pool N] [--list]

A lane is one command. Lanes run in the order they are listed, as many at a time as the
pool holds, each once the lanes it needs have passed. Each prints one line when it ends:

    PASS  lint (31s)
    FAIL  docs (12s)          followed by what it reported
    SKIP  tests (build failed)

A lane that fails stops no other, but a failed build skips the lanes that run what it builds.
The exit status is 1 when any failed. Logs, test events, and `summary.json` are in
`.build/gate/`.

An exit status alone does not pass a test lane: `swift test` succeeds when its filter
matches nothing, so the lane's test events must show tests that all ran to their end. The
`tally` lane then holds what ran against what exists: every test `swift test list` finds and
every scenario file, each once. The `tree` lane fails a run that changed a file of the
checkout, or during which somebody else did.

Everything is built with warnings as errors, and once: the test lanes run what the build
lane built, with `--skip-build`. A package's tests are split over the processes that `SHARDS`
names, since most of the slow ones hold the main actor and gain nothing from running side by
side in one process.
"""

from __future__ import annotations

import argparse
import contextlib
import fcntl
import hashlib
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import time
from collections import Counter
from collections.abc import Callable, Iterable, Iterator, Mapping, Sequence
from dataclasses import dataclass, field
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / ".build" / "gate"
SCENARIOS = Path("Examples/Scenarios")
TESSERA = Path("Examples/.build/debug/tessera")

# Swift 6.3 would otherwise rewrite the Swift 6.4 `Package.resolved`
# (docs/architecture/toolchain-lanes.md).
RESOLVED = "--only-use-versions-from-resolved-file"

# Variables that make a comparison write what it should compare.
RECORDING_VARIABLES = (
    "SNAPSHOT_TESTING_RECORD",
    "TESSERA_RECORD_GOLDENS",
    "TESSERA_TERN_RECORDINGS",
)

# Longer than any lane takes on a loaded machine; a lane that reaches it hangs.
LANE_LIMIT = 1800.0

# What SwiftPM says when other builds and tests of the package kept its build database for the
# five seconds that it waits.
DATABASE_BUSY = "unable to attach DB"
# How many lines of a failed lane's log are printed.
LOG_LINES = 40


@dataclass(frozen=True)
class Lane:
    """One command of the gate.

    `judge` reads what the command left in `OUT` and returns a line for each thing wrong that
    its exit status does not tell.
    """

    name: str
    command: tuple[str, ...]
    needs: tuple[str, ...] = ()
    judge: Callable[[], list[str]] = field(default=lambda: [])


@dataclass
class Result:
    status: str
    seconds: float = 0.0
    problems: list[str] = field(default_factory=list)


class Cancelled(Exception):
    """The gate was told to stop, or the process that started it is gone."""


# MARK: - What ran


def file_stem(name: str) -> str:
    """The name of a lane's files in `OUT`."""
    return name.replace("/", "-")


@dataclass
class TestRun:
    """The tests one process ran, read from its Swift Testing event stream."""

    ended: set[str] = field(default_factory=set)
    failures: list[str] = field(default_factory=list)
    # A process that runs several test bundles has a run for each.
    runs_started: int = 0
    runs_ended: int = 0
    found: set[str] = field(default_factory=set)
    cases: int = 0
    skipped: set[str] = field(default_factory=set)
    started: set[str] = field(default_factory=set)
    suites: set[str] = field(default_factory=set)


# A test's name as `swift test list` prints it: `Module.Suite/test()`, which Swift 6.3
# follows with where the test is.
NAME = re.compile(r"^\w+\..*\)(?:/[^/\n]+\.swift:\d+:\d+)?$", re.MULTILINE)
# The end of `Module.Suite/test()/File.swift:12:4`, which tells apart tests that share a name.
LOCATION = re.compile(r"/[^/]+\.swift:\d+:\d+$")


def read_events(lines: Iterable[str]) -> TestRun:
    """Read a Swift Testing event stream, cut short or not."""
    run = TestRun()
    for line in lines:
        try:
            record = json.loads(line)
        except json.JSONDecodeError:
            # A process that dies leaves its last record half written, and no end of its run.
            continue
        payload = record["payload"]
        kind = payload["kind"]
        test = payload.get("id") or payload.get("testID") or ""
        if record["kind"] == "test":
            (run.found if kind == "function" else run.suites).add(test)
        elif kind == "testCaseStarted":
            run.cases += 1
        elif kind == "testStarted" and test in run.found:
            run.started.add(test)
        elif kind == "testEnded" and test in run.found:
            run.ended.add(test)
        elif kind == "testSkipped" and test in run.found:
            run.skipped.add(test)
        elif kind == "issueRecorded" and not payload.get("issue", {}).get("isKnown"):
            messages = [m["text"] for m in payload.get("messages", [])]
            run.failures.append(f"{LOCATION.sub('', test)}: {' '.join(messages)}")
        elif kind == "runStarted":
            run.runs_started += 1
        elif kind == "runEnded":
            run.runs_ended += 1
    return run


def judge_tests(run: TestRun) -> list[str]:
    """What is wrong with a test process, whatever its exit status."""
    problems = list(run.failures)
    if run.runs_ended < max(run.runs_started, 1):
        problems.append("the test process ended before its run did")
        problems += [f"{LOCATION.sub('', test)}: started and did not end" for test in unended(run)]
    if not run.started:
        problems.append("no test ran")
    return problems


def unended(run: TestRun) -> list[str]:
    return sorted(run.started - run.ended)


def lane_events(name: str) -> TestRun:
    path = OUT / f"{file_stem(name)}.jsonl"
    if not path.exists():
        return TestRun()
    with path.open(encoding="utf-8") as lines:
        return read_events(lines)


SCENARIO_LINE = re.compile(r"^(?:PASS|FAIL) (\S.*?\.scn)\b", re.MULTILINE)


def judge_listing(run: TestRun, printed: str) -> list[str]:
    """What is wrong with a listing: its events must hold every name it printed."""
    if not run.found:
        return ["no test is listed"]
    listed = {LOCATION.sub("", test) for test in run.found}
    names = {LOCATION.sub("", name) for name in NAME.findall(printed)}
    missing = sorted(names - listed)
    return [f"test is printed and not in the events: {name}" for name in missing]


def lane_log(name: str) -> str:
    path = OUT / f"{file_stem(name)}.log"
    return path.read_text(encoding="utf-8", errors="replace") if path.exists() else ""


def lane_scenarios(name: str) -> list[str]:
    """The scenarios a corpus lane reported, from `tessera run --pretty`."""
    return SCENARIO_LINE.findall(lane_log(name))


def compare(what: str, expected: Iterable[str], ran: Iterable[str]) -> list[str]:
    """A line for each expected name that did not run exactly once, or ran unexpected."""
    wanted, counts = set(expected), Counter(ran)
    problems = [f"{what} did not run: {name}" for name in sorted(wanted - set(counts))]
    problems += [f"{what} is not listed: {name}" for name in sorted(set(counts) - wanted)]
    problems += [
        f"{what} ran {count} times: {name}"
        for name, count in sorted(counts.items())
        if count > 1 and name in wanted
    ]
    return problems


# MARK: - Lanes


def swift(package: str, *arguments: str) -> tuple[str, ...]:
    """A SwiftPM command on the root package or on `Examples`."""
    path = () if package == "tests" else ("--package-path", "Examples")
    return ("swift", *arguments, RESOLVED, *path)


@dataclass(frozen=True)
class Shard:
    """The tests of a package that one process runs: those whose name `pattern` matches."""

    name: str
    pattern: str


# A test runs in the first shard that matches it, and in `rest` when none does, so a new test
# always runs. The tests of `timing` wait on a clock or a real terminal device.
SHARDS = {
    "tests": (
        Shard(
            "timing",
            r"PauseTerminalTests|LiveHostTerminalTests|TesseraTerminalIOTests"
            r"|TerminalSessionSuspendTests",
        ),
        Shard("picker", r"TesseraWidgetsTests\.`SearchPanel"),
        Shard("tern", r"TesseraTernTests"),
        Shard("harness", r"TesseraHarnessTests"),
    ),
    "examples": (Shard("goldens", r"a state matches its goldens"),),
}

# How many processes the scenarios are dealt to.
CORPUS_SHARDS = 4


def event_stream(name: str) -> tuple[str, ...]:
    path = str(OUT / f"{file_stem(name)}.jsonl")
    return ("--event-stream-output-path", path, "--event-stream-version", "0")


def test_lanes(package: str) -> list[Lane]:
    shards = SHARDS[package]
    patterns = [shard.pattern for shard in shards]
    chosen = [
        test_lane(package, shard.name, ("--filter", shard.pattern), patterns[:index])
        for index, shard in enumerate(shards)
    ]
    return [*chosen, test_lane(package, "rest", (), patterns)]


def test_lane(package: str, shard: str, chosen: tuple[str, ...], skipped: Sequence[str]) -> Lane:
    name = f"{package}/{shard}"
    return Lane(
        name,
        (
            *swift(package, "test", "--skip-build", "--no-parallel", "--ignore-lock"),
            *chosen,
            *(argument for pattern in skipped for argument in ("--skip", pattern)),
            *event_stream(name),
        ),
        needs=(f"build/{package}",),
        judge=lambda: judge_tests(lane_events(name)),
    )


def build_lane(package: str) -> Lane:
    return Lane(f"build/{package}", (sys.executable, "scripts/gate/build.py", package))


def list_lane(package: str) -> Lane:
    """Every test of a package, which `tally` compares with those that ran.

    It takes them from the events: `swift test list` can lose some of the names it prints.
    """
    name = f"list/{package}"
    return Lane(
        name,
        (sys.executable, "scripts/gate/listing.py", package),
        needs=(f"build/{package}",),
        judge=lambda: judge_listing(lane_events(name), lane_log(name)),
    )


def corpus_lane(name: str, files: Sequence[Path]) -> Lane:
    """The scenarios in `files`, twice over: a second pass that differs from the first fails."""
    return Lane(
        name,
        # `env` says so, and fails, when there is no such program.
        ("env", str(TESSERA), "run", "--repeat", "2", "--pretty", *map(str, files)),
        needs=("build/examples",),
        judge=lambda: [] if lane_scenarios(name) else ["no scenario ran"],
    )


def scenario_files() -> list[Path]:
    return sorted(p.relative_to(ROOT) for p in (ROOT / SCENARIOS).rglob("*.scn"))


def lanes() -> list[Lane]:
    """Every lane. After the builds, the longest come first, so that none starts last."""
    files = scenario_files()
    *shards, rest = test_lanes("tests")
    return [
        build_lane("tests"),
        build_lane("examples"),
        # Builds in a folder of its own, so it waits for no build and changes none.
        Lane(
            "docs/site",
            ("mise", "run", "docs:lint"),
        ),
        # Builds the samples in a folder of their own, and draws apps of the built Examples.
        Lane(
            "docs/pictures",
            ("mise", "run", "docs:pictures", "--check"),
            needs=("build/examples",),
        ),
        rest,
        # Some of its checks build, in the folders the build lanes fill. `summary` prints the
        # output of the checks that failed alone.
        Lane(
            "lint",
            ("mise", "run", "--continue-on-error", "--output", "summary", "quality:lint"),
            needs=("build/tests", "build/examples"),
        ),
        *(
            corpus_lane(f"corpus/{index + 1}", files[index::CORPUS_SHARDS])
            for index in range(CORPUS_SHARDS)
        ),
        *test_lanes("examples"),
        *reversed(shards),
        list_lane("tests"),
        list_lane("examples"),
    ]


def select(all_lanes: Sequence[Lane], only: Sequence[str]) -> list[Lane]:
    """The lanes named by `only`, or in a group it names, and those they need."""
    if not only:
        return list(all_lanes)
    by_name = {lane.name: lane for lane in all_lanes}
    wanted: set[str] = set()
    for name in only:
        found = [n for n in by_name if n == name or n.startswith(f"{name}/")]
        if not found:
            raise ValueError(f"no lane is called {name}; see --list")
        wanted.update(found)
    for name in tuple(wanted):
        wanted.update(by_name[name].needs)
    return [lane for lane in all_lanes if lane.name in wanted]


# MARK: - Running


def process_table() -> dict[int, int]:
    """Each running process's parent. One that ended stays listed until its parent collects
    it, which takes a moment on some machines, and is left out."""
    # In a session of its own, so that a Ctrl-C does not end `ps` too.
    listing = subprocess.run(
        ["ps", "-axo", "pid=,ppid=,stat="],
        capture_output=True,
        text=True,
        check=True,
        start_new_session=True,
    ).stdout
    rows = (line.split(maxsplit=2) for line in listing.splitlines())
    return {int(pid): int(parent) for pid, parent, state in rows if state[0] != "Z"}


def in_sessions(leaders: set[int], pids: Iterable[int]) -> set[int]:
    """The processes of `pids` whose session one of `leaders` leads, or led before it ended."""

    def session(pid: int) -> int | None:
        with contextlib.suppress(ProcessLookupError, PermissionError):
            return os.getsid(pid)
        return None

    return {pid for pid in pids if session(pid) in leaders}


def family(roots: Iterable[int], table: dict[int, int]) -> set[int]:
    """`roots` and every process they started, down to the last."""
    members = set(roots)
    while grown := {pid for pid, parent in table.items() if parent in members} - members:
        members |= grown
    return members


def stop(processes: Sequence[subprocess.Popen[bytes]], grace: float = 5.0) -> None:
    """End `processes`, which lead a session each, and all they started.

    SwiftPM gives its children process groups of their own, so a signal to a group does not
    reach them. They stay in the lane's session, which tells whose they are once their parent
    is gone.
    """
    leaders = {process.pid for process in processes}
    members: set[int] = set()
    for number in (signal.SIGTERM, signal.SIGKILL):
        told: set[int] = set()
        deadline = time.monotonic() + grace
        while time.monotonic() < deadline:
            for process in processes:
                process.poll()
            table = process_table()
            members = family((members & table.keys()) | in_sessions(leaders, table), table)
            if not members:
                return
            for pid in members - told:
                with contextlib.suppress(ProcessLookupError, PermissionError):
                    os.kill(pid, number)
            told |= members
            time.sleep(0.1)


@dataclass
class Running:
    lane: Lane
    process: subprocess.Popen[bytes]
    began: float


def start(lane: Lane, environment: dict[str, str], began: float | None = None) -> Running:
    stem = file_stem(lane.name)
    for suffix in ("jsonl", "log"):
        (OUT / f"{stem}.{suffix}").unlink(missing_ok=True)
    with (OUT / f"{stem}.log").open("wb") as log:
        process = subprocess.Popen(
            lane.command,
            cwd=ROOT,
            env=environment,
            stdin=subprocess.DEVNULL,
            stdout=log,
            stderr=subprocess.STDOUT,
            # A Ctrl-C reaches the gate alone, which then ends its lanes itself.
            start_new_session=True,
        )
    return Running(lane, process, time.monotonic() if began is None else began)


def database_was_busy(lane: Lane) -> bool:
    log = (OUT / f"{file_stem(lane.name)}.log").read_text(encoding="utf-8", errors="replace")
    return DATABASE_BUSY in log


def finish(running: Running) -> Result:
    seconds = time.monotonic() - running.began
    code = running.process.returncode
    problems = running.lane.judge()
    if code < 0:
        problems.append(f"ended by {signal.Signals(-code).name}")
    elif code > 0:
        problems.append(f"exit status {code}")
    return Result("FAIL" if problems else "PASS", seconds, problems)


def run(
    selected: Sequence[Lane],
    pool: int,
    environment: dict[str, str],
    report: Callable[[Lane, Result], None],
    limit: float = LANE_LIMIT,
) -> dict[str, Result]:
    """Run the lanes and return how each ended. Raises `Cancelled` with none left running.

    A lane that failed because the build database was busy starts again, within its one limit.
    """
    parent = os.getppid()
    waiting = list(selected)
    running: list[Running] = []
    results: dict[str, Result] = {}

    def settle(lane: Lane, result: Result) -> None:
        results[lane.name] = result
        report(lane, result)

    try:
        while waiting or running:
            raise_if_cancelled()
            if os.getppid() != parent:
                raise Cancelled("the process that started the gate is gone")
            for entry in list(running):
                if entry.process.poll() is not None:
                    result = finish(entry)
                    stop([entry.process])
                    running.remove(entry)
                    if result.status == "FAIL" and database_was_busy(entry.lane):
                        busy = f"the build database was busy after {result.seconds:.0f}s"
                        print(f"AGAIN {entry.lane.name}: {busy}", flush=True)
                        running.append(start(entry.lane, environment, entry.began))
                    else:
                        settle(entry.lane, result)
                elif time.monotonic() - entry.began > limit:
                    stop([entry.process])
                    running.remove(entry)
                    problem = f"still running after {limit:.0f}s"
                    settle(entry.lane, Result("FAIL", limit, [problem]))
            for lane in list(waiting):
                needs = [results.get(name) for name in lane.needs]
                failed = [
                    name
                    for name, need in zip(lane.needs, needs, strict=True)
                    if need and need.status != "PASS"
                ]
                if failed:
                    waiting.remove(lane)
                    settle(lane, Result("SKIP", problems=[f"{failed[0]} failed"]))
                elif all(needs) and len(running) < pool:
                    waiting.remove(lane)
                    running.append(start(lane, environment))
            time.sleep(0.05)
    except BaseException:
        stop([entry.process for entry in running])
        raise
    return results


# MARK: - The checks of the whole run


def tally(results: Mapping[str, Result]) -> tuple[Result, dict[str, int]]:
    """Compare what ran with what exists, for each group whose lanes all ran.

    A lane that was skipped may have left files of an earlier run.
    """
    present = {name for name, result in results.items() if result.status != "SKIP"}
    problems: list[str] = []
    counts: dict[str, int] = {}
    every = [lane.name for lane in lanes()]
    for package in ("tests", "examples"):
        group = [n for n in every if n.split("/")[0] == package]
        if not present.issuperset([f"list/{package}", *group]):
            continue
        runs = [lane_events(name) for name in group]
        problems += compare(
            f"{package}: test",
            lane_events(f"list/{package}").found,
            [test for run in runs for test in run.started | run.skipped],
        )
        counts[f"{package}.tests"] = sum(len(r.started | r.skipped) for r in runs)
        counts[f"{package}.suites"] = len(set().union(*(r.suites for r in runs)))
        counts[f"{package}.cases"] = sum(r.cases for r in runs)
        counts[f"{package}.skipped"] = sum(len(r.skipped) for r in runs)
    group = [n for n in every if n.split("/")[0] == "corpus"]
    if present.issuperset(group):
        ran = [scenario for name in group for scenario in lane_scenarios(name)]
        problems += compare("scenario", map(str, scenario_files()), ran)
        counts["scenarios"] = len(ran)
    return Result("FAIL" if problems else "PASS", problems=problems), counts


@dataclass(frozen=True)
class Tree:
    """What a checkout holds: a commit, and a hash of each file that differs from it or is new."""

    commit: str
    files: Mapping[str, str]


def git(*arguments: str) -> str:
    # In a session of its own, so that a Ctrl-C does not end it too.
    return subprocess.run(
        ["git", *arguments],
        cwd=ROOT,
        capture_output=True,
        text=True,
        check=True,
        start_new_session=True,
    ).stdout


def tree_state() -> Tree:
    listing = git("status", "--porcelain", "-z", "--untracked-files=all", "--no-renames")
    files: dict[str, str] = {}
    for entry in filter(None, listing.split("\0")):
        path = ROOT / entry[3:]
        digest = hashlib.sha256(path.read_bytes()).hexdigest() if path.is_file() else "gone"
        files[entry[3:]] = digest
    return Tree(git("rev-parse", "HEAD").strip(), files)


def tree_result(before: Tree, after: Tree) -> Result:
    """Fails when the checkout's files or its commit are not what they were.

    It compares the two ends of the run, so an edit undone before the end passes.
    """
    problems = []
    names = before.files.keys() | after.files.keys()
    changed = {name for name in names if before.files.get(name) != after.files.get(name)}
    if before.commit != after.commit:
        problems.append(
            f"the commit changed during the gate: {before.commit[:12]} to {after.commit[:12]}"
        )
        listing = git("diff", "--name-only", "--no-renames", "-z", before.commit, after.commit)
        changed.update(filter(None, listing.split("\0")))
    problems += [f"changed during the gate: {name}" for name in sorted(changed)]
    return Result("FAIL" if problems else "PASS", problems=problems)


# MARK: - Command line


def printed(name: str, result: Result) -> None:
    if result.status == "SKIP":
        print(f"SKIP  {name} ({result.problems[0]})", flush=True)
        return
    print(f"{result.status}  {name} ({result.seconds:.0f}s)", flush=True)
    if result.status == "PASS":
        return
    for problem in result.problems[:LOG_LINES]:
        print(f"      {problem}")
    if len(result.problems) > LOG_LINES:
        print(f"      and {len(result.problems) - LOG_LINES} more")
    log = OUT / f"{file_stem(name)}.log"
    if log.exists():
        print(f"      --- the end of {log.relative_to(ROOT)}")
        text = log.read_text(encoding="utf-8", errors="replace")
        for line in text.splitlines()[-LOG_LINES:]:
            print(f"      {line}")
    sys.stdout.flush()


@contextlib.contextmanager
def only_gate_here() -> Iterator[None]:
    """Hold this checkout's gate lock, which a gate that dies gives back."""
    OUT.mkdir(parents=True, exist_ok=True)
    with (OUT / "lock").open("w") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            raise SystemExit("gate: another gate is running in this checkout") from None
        yield


def refuse_network_volume() -> None:
    """Every lane builds or needs a build, and compilers and DocC share files that they still write."""
    if subprocess.run(["/bin/df", "-l", str(ROOT)], capture_output=True, check=False).returncode:
        raise SystemExit(
            "gate: this checkout is on a network volume, where builds and DocC fail at random; "
            "commit, and run the gate on that commit in a checkout on a local disk"
        )


def join_queue() -> None:
    """Start over inside one turn of `xq`, where an agent's builds wait for a turn each.

    There `swift` queues every build and test by itself, so lanes would wait for one another.
    """
    queues = "XQ_JOB_ID" not in os.environ and {"CLAUDECODE", "OMPCODE"} & os.environ.keys()
    if queues and shutil.which("xq"):
        label = f"gate ({ROOT.name})"
        command = ["xq", "run", "--no-auto-sim", "--label", label, "--"]
        os.execvp("xq", [*command, sys.executable, *sys.argv])


# The signals that told the gate to stop.
received: list[str] = []


def cancel(number: int, _frame: object) -> None:
    """Note the signal. Raising here would cut short whatever runs, the ending of lanes too."""
    received.append(signal.Signals(number).name)


def raise_if_cancelled() -> None:
    if received:
        raise Cancelled(received[0])


def main(arguments: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="ci:gate", description="Run the whole gate.")
    parser.add_argument("--only", action="append", default=[], metavar="LANE")
    parser.add_argument("--pool", type=int, default=os.cpu_count() or 1, metavar="N")
    parser.add_argument("--list", action="store_true", help="print the lanes and stop")
    options = parser.parse_args(arguments)
    if options.pool < 1:
        parser.error("--pool needs at least 1")
    try:
        selected = select(lanes(), options.only)
    except ValueError as error:
        parser.error(str(error))
    if options.list:
        print("\n".join(lane.name for lane in selected))
        return 0

    refuse_network_volume()
    join_queue()
    environment = {k: v for k, v in os.environ.items() if k not in RECORDING_VARIABLES}
    environment["TESSERA_WARNINGS_AS_ERRORS"] = "1"
    for number in (signal.SIGHUP, signal.SIGINT, signal.SIGTERM):
        signal.signal(number, cancel)
    began = time.monotonic()
    with only_gate_here():
        (OUT / "summary.json").unlink(missing_ok=True)
        before = tree_state()
        try:
            results = run(
                selected, options.pool, environment, lambda lane, r: printed(lane.name, r)
            )
            tallied, counts = tally(results)
            if counts:
                results["tally"] = tallied
                printed("tally", tallied)
            results["tree"] = tree_result(before, tree_state())
            printed("tree", results["tree"])
            raise_if_cancelled()
        except Cancelled as reason:
            print(f"gate: cancelled ({reason})", file=sys.stderr)
            return 130
        seconds = time.monotonic() - began
        summary = {
            "commit": before.commit,
            "counts": counts,
            "lanes": {
                name: {"seconds": round(r.seconds, 1), "status": r.status}
                for name, r in results.items()
            },
            "only": options.only,
            "pool": options.pool,
            "seconds": round(seconds, 1),
        }
        (OUT / "summary.json").write_text(json.dumps(summary, indent=2) + "\n")
    for name, count in counts.items():
        print(f"{count:6} {name}")
    passed = all(result.status == "PASS" for result in results.values())
    verdict = "PASSED" if passed else "FAILED"
    if options.only:
        print(f"LANES {verdict} ({', '.join(options.only)}) ({seconds:.0f}s)")
    else:
        print(f"GATE {verdict} ({seconds:.0f}s)")
    return 0 if passed else 1


if __name__ == "__main__":
    sys.exit(main())
