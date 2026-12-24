#!/usr/bin/env python3
"""Prove that the gate still fails on what it is there to catch.

    mise run ci:gate-selftest [--only FAULT]... [--gate lanes|tasks] [--list]

Seeds one fault at a time in this checkout, runs the lane that owns it, and requires that
lane to fail and its output to name the fault. A fault whose lane passes, or fails for
another reason, is a hole in the gate, and the exit status is 1.

`--gate tasks` seeds the same faults and runs the mise task that catches each one without
the gate runner, which shows whether the runner lost a check or none had it.

Every file is put back before the next fault, also after Ctrl-C. A file with changes of its
own is never touched: the self-test stops before it seeds anything.
"""

from __future__ import annotations

import argparse
import contextlib
import json
import os
import shutil
import signal
import subprocess
import sys
import time
from collections.abc import Iterable, Iterator, Sequence
from dataclasses import dataclass
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gate  # noqa: E402

# The `old` of a fault that is added at the end of its file.
END = ""

# Set for what runs while a fault is seeded.
SEEDED = "TESSERA_SEEDED_FAULT"

TASKS = {
    "build": "ci:build-test",
    "tests": "core:test",
    "examples": "ci:build-test",
    "corpus": "ci:build-test",
    "lint": "quality:lint",
    "docs": "docs:lint",
}


@dataclass(frozen=True)
class Fault:
    """An edit to one file, the lane that must fail on it, and what its log must say.

    `lane` may name a group whose lanes share the work by no rule a fault could name.
    """

    name: str
    lane: str
    path: str
    old: str
    new: str
    says: str
    # A module that no target makes, which the fault leaves in the build folder.
    leftover: str = ""

    def seeded(self, text: str) -> str:
        if self.old == END:
            return text + self.new
        if self.old not in text:
            raise ValueError(f"{self.name}: `{self.old}` is not in {self.path}")
        return text.replace(self.old, self.new, 1)


def failing(name: str, lane: str, path: str, suite: str) -> Fault:
    """A test that fails, in a suite that `lane` runs."""
    return Fault(
        name,
        lane,
        path,
        END,
        f"\nextension {suite} {{\n  @Test func `seeded fault`() {{\n"
        '    #expect(Bool(false), "a seeded fault")\n  }\n}\n',
        "a seeded fault",
    )


WARNING = "\nprivate func seededFault() {\n  let unusedByTheFault = 1\n}\n"
WARNED = "'unusedByTheFault' was never used"

FAULTS = [
    Fault(
        "deleted-module",
        "build/tests",
        "Sources/TesseraLayout/Box.swift",
        END,
        "\nimport TesseraDeleted\n",
        "no such module 'TesseraDeleted'",
        leftover="TesseraDeleted",
    ),
    Fault(
        "warning-package",
        "build/tests",
        "Sources/TesseraLayout/Box.swift",
        END,
        WARNING,
        WARNED,
    ),
    Fault(
        "warning-package-test",
        "build/tests",
        "Tests/TesseraLayoutTests/ColumnFitTests.swift",
        END,
        WARNING,
        WARNED,
    ),
    Fault(
        "warning-examples",
        "build/examples",
        "Examples/Sources/DemoSupport/Counter.swift",
        END,
        WARNING,
        WARNED,
    ),
    Fault(
        "warning-examples-test",
        "build/examples",
        "Examples/Tests/DemoSupportTests/QuitKeyTests.swift",
        END,
        WARNING,
        WARNED,
    ),
    failing(
        "test-timing",
        "tests/timing",
        "Tests/TesseraHarnessTests/PauseTerminalTests.swift",
        "PauseTerminalTests",
    ),
    failing(
        "test-picker",
        "tests/picker",
        "Tests/TesseraWidgetsTests/Lists/PickerTests.swift",
        "`Picker rows`",
    ),
    failing("test-tern", "tests/tern", "Tests/TesseraTernTests/ShapeTests.swift", "ShapeTests"),
    failing(
        "test-harness",
        "tests/harness",
        "Tests/TesseraHarnessTests/RegistryTests.swift",
        "ViewportTests",
    ),
    failing(
        "test-rest",
        "tests/rest",
        "Tests/TesseraLayoutTests/DecorationTests.swift",
        "BorderTests",
    ),
    failing(
        "test-examples",
        "examples/rest",
        "Examples/Tests/DemoSupportTests/QuitKeyTests.swift",
        "QuitKeyTests",
    ),
    Fault(
        "test-crash",
        "tests/tern",
        "Tests/TesseraTernTests/ShapeTests.swift",
        END,
        "\nextension ShapeTests {\n  @Test func `seeded crash`() {\n"
        '    fatalError("a seeded crash")\n  }\n}\n',
        "a seeded crash",
    ),
    Fault(
        "golden-kind",
        "examples/goldens",
        "Examples/KindGoldens/tree/tone/40.txt",
        "untoned",
        "untined",
        "tree/tone: shot `",
    ),
    Fault(
        "golden-scenario",
        "corpus",
        "Examples/Scenarios/settings-paste/notes.txt",
        "Region   us-east-1",
        "Region   us-east-2",
        "FAIL Examples/Scenarios/settings-paste.scn",
    ),
    Fault(
        "scenario-assertion",
        "corpus",
        "Examples/Scenarios/counter-basics.scn",
        'expect text 2 "Count                                  3"',
        'expect text 2 "Count                                  4"',
        "FAIL Examples/Scenarios/counter-basics.scn",
    ),
    Fault(
        "wireframe-drawing",
        "corpus",
        "docs/design/kinds/avatar.md",
        "AD  ▐AD▌  ▐ AD ▌  ▐ AD ▌",
        "AD  ▐AE▌  ▐ AD ▌  ▐ AD ▌",
        "FAIL Examples/Scenarios/kind-avatar",
    ),
    Fault(
        "repeat-differs",
        "corpus",
        "Examples/Sources/DemoSupport/Counter.swift",
        "    self.init(count: 0)\n  }\n",
        "    self.init(count: Self.made)\n    Self.made += 1\n  }\n\n"
        "  private nonisolated(unsafe) static var made = 0\n",
        "differs from run 1",
    ),
    Fault(
        "wireframe-unpinned",
        "lint",
        "Examples/Scenarios/kind-avatar-preview.scn",
        "expect wireframe docs/design/kinds/avatar.md preview-80\n",
        "",
        "preview-80",
    ),
    Fault(
        "wireframe-size",
        "lint",
        "docs/design/kinds/avatar.md",
        "```wireframe 80x6 id=sizes-80",
        "```wireframe 80x5 id=sizes-80",
        "avatar.md:58: declared 80x5 but block has 6 rows",
    ),
    Fault(
        "hub-kinds",
        "lint",
        "docs/design/kinds/avatar.md",
        "milestone: 1",
        "milestone: 2",
        "design/kinds.md is stale",
    ),
    Fault("hub-plans", "lint", "docs/plans.md", END, "\nSeeded.\n", "docs/plans.md is stale"),
    Fault(
        "spelling", "lint", "CONTRIBUTING.md", END, "\nWe rec{}ve it.\n".format("ie"), "==> receive"
    ),
    Fault("markdown", "lint", "CONTRIBUTING.md", END, "\n\n\nSeeded.\n", "MD012"),
    Fault(
        "swift-format",
        "lint",
        "Sources/TesseraLayout/Box.swift",
        END,
        "\nprivate let  seeded = 1\n",
        "[Spacing]",
    ),
    Fault(
        "swiftlint",
        "lint",
        "Sources/TesseraLayout/Box.swift",
        END,
        "\nprivate let seeded = [1].filter { $0 == 1 }.isEmpty\n",
        "contains_over_filter_is_empty",
    ),
    Fault(
        "sorted-declarations",
        "lint",
        "Sources/TesseraCore/Runtime/ScrollSettler.swift",
        "  // swiftformat:sort:begin\n",
        "  // swiftformat:sort:begin\n  private var zeroth = 0\n",
        "✗ sort-declarations",
    ),
    # A module that a declared dependency builds, so the compiler accepts the import.
    Fault(
        "undeclared-import",
        "lint",
        "Sources/TesseraLayout/Box.swift",
        END,
        "\nimport TesseraTerminalANSI\n",
        "TesseraLayout: imports TesseraTerminalANSI, not declared",
    ),
    Fault(
        "package-boundary",
        "lint",
        "Package.swift",
        '    name: "TesseraLayout",\n    dependencies: [\n',
        '    name: "TesseraLayout",\n    dependencies: [\n      TesseraTerminalInput,\n',
        "TesseraLayout -> TesseraTerminalInput",
    ),
    Fault(
        "docs-link",
        "docs",
        "Sources/TesseraTern/TesseraTern.docc/TesseraTern.md",
        END,
        "\nSee ``SeededFault``.\n",
        "'SeededFault' doesn't exist",
    ),
]


def check(faults: Sequence[Fault]) -> list[str]:
    """What keeps `faults` from being seeded: a file with changes, or an edit that is lost."""
    paths = sorted({fault.path for fault in faults})
    dirty = subprocess.run(
        ["git", "status", "--porcelain", "--", *paths],
        cwd=gate.ROOT,
        capture_output=True,
        text=True,
        check=True,
    ).stdout
    problems = [f"has changes of its own: {line[3:]}" for line in dirty.splitlines()]
    for fault in faults:
        try:
            fault.seeded((gate.ROOT / fault.path).read_text(encoding="utf-8"))
        except (OSError, ValueError) as error:
            problems.append(str(error))
    return problems


@contextlib.contextmanager
def seeded(fault: Fault) -> Iterator[None]:
    """The checkout with the fault in it, whose file is then put back unless somebody edited it."""
    path = gate.ROOT / fault.path
    before = path.read_bytes()
    faulty = fault.seeded(before.decode()).encode()
    replace(path, faulty)
    module = gate.ROOT / f".build/debug/Modules/{fault.leftover}.swiftmodule"
    try:
        if fault.leftover:
            compile_module(module)
        yield
    finally:
        if fault.leftover:
            module.unlink(missing_ok=True)
        if path.read_bytes() != faulty:
            raise SystemExit(
                f"gate-selftest: {fault.path} was edited while `{fault.name}` was seeded in it; "
                "the file is as you left it, so take the fault out by hand"
            )
        replace(path, before)


def compile_module(path: Path) -> None:
    """Make an empty module, for a system old enough that any target may import it."""
    target = f"{os.uname().machine}-apple-macosx11.0"
    command = ["swiftc", "-emit-module", "-parse-as-library", "-module-name", path.stem]
    command += ["-target", target, "-emit-module-path", str(path), "-"]
    subprocess.run(command, input=b"", cwd=gate.OUT, check=True, capture_output=True)


def replace(path: Path, content: bytes) -> None:
    """Write a file whole or not at all, with its permissions kept."""
    whole = gate.OUT / "selftest.tmp"
    whole.write_bytes(content)
    shutil.copymode(path, whole)
    os.replace(whole, path)


def run(command: Sequence[str], log: Path) -> int:
    """Run `command`, and end it and all it started when this process is told to stop."""
    with log.open("wb") as output:
        process = subprocess.Popen(
            command,
            cwd=gate.ROOT,
            env={**os.environ, SEEDED: "1"},
            stdout=output,
            stderr=subprocess.STDOUT,
            start_new_session=True,
        )
        try:
            while (status := process.poll()) is None:
                gate.raise_if_cancelled()
                time.sleep(0.05)
            return status
        except BaseException:
            gate.stop([process], grace=15)
            raise


def run_lanes(names: Sequence[str]) -> tuple[dict[str, str], str]:
    """How each lane the gate ran ended, and what the gate printed."""
    out = gate.OUT
    (out / "summary.json").unlink(missing_ok=True)
    only = [argument for name in names for argument in ("--only", name)]
    runner = str(Path(gate.__file__).resolve())
    run([sys.executable, runner, *only], out / "selftest.log")
    printed = (out / "selftest.log").read_text(encoding="utf-8", errors="replace")
    if not (out / "summary.json").exists():
        return {}, printed
    lanes = json.loads((out / "summary.json").read_text(encoding="utf-8"))["lanes"]
    return {name: lane["status"] for name, lane in lanes.items()}, printed


def owned(lane: str, names: Iterable[str]) -> list[str]:
    """The names that are `lane` or in the group of that name."""
    return [name for name in names if name == lane or name.startswith(f"{lane}/")]


def said_by(names: Iterable[str]) -> str:
    """What the lanes wrote, in their logs and test events."""
    stems = [gate.file_stem(name) for name in names]
    files = [gate.OUT / f"{stem}.{suffix}" for stem in stems for suffix in ("log", "jsonl")]
    return "".join(
        file.read_text(encoding="utf-8", errors="replace") for file in files if file.exists()
    )


def unproving(faults: Sequence[Fault]) -> list[str]:
    """The faults whose text is in what their lanes wrote without them, so it shows nothing."""
    names = [lane.name for lane in gate.lanes()]
    return [
        f"{fault.name}: `{fault.says}` is in a log that passed"
        for fault in faults
        if fault.says in said_by(owned(fault.lane, names))
    ]


def lane_verdict(fault: Fault) -> str | None:
    """Runs the fault's lane; says what is wrong, or `None` when the lane caught it."""
    results, printed = run_lanes([fault.lane])
    if not results:
        return f"the gate did not end: {printed[-300:]}"
    failed = [name for name in owned(fault.lane, results) if results[name] == "FAIL"]
    if not failed:
        return f"{fault.lane} did not fail: {results}"
    if fault.says not in said_by(failed):
        return f"{fault.lane} failed without saying `{fault.says}`"
    return None


def task_verdict(fault: Fault) -> str | None:
    """As `lane_verdict`, for the mise task that catches the fault without the runner."""
    log = gate.OUT / "selftest.log"
    task = TASKS[fault.lane.split("/")[0]]
    status = run(["mise", "run", "--continue-on-error", task], log)
    if status == 0:
        return f"{task} passed"
    said = log.read_text(encoding="utf-8", errors="replace")
    return None if fault.says in said else f"{task} failed without saying `{fault.says}`"


def main(arguments: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="ci:gate-selftest", description="Seed faults.")
    parser.add_argument("--only", action="append", default=[], metavar="FAULT")
    parser.add_argument("--gate", choices=("lanes", "tasks"), default="lanes")
    parser.add_argument("--list", action="store_true", help="print the faults and stop")
    options = parser.parse_args(arguments)
    known = {fault.name for fault in FAULTS}
    if unknown := sorted(set(options.only) - known):
        parser.error(f"no fault is called {unknown[0]}; see --list")
    faults = [f for f in FAULTS if not options.only or f.name in options.only]
    if options.list:
        print("\n".join(f"{fault.name}: {fault.lane}" for fault in faults))
        return 0
    if problems := check(faults):
        print("\n".join(["the self-test seeded nothing:", *problems]), file=sys.stderr)
        return 2

    gate.refuse_network_volume()
    gate.join_queue()
    for number in (signal.SIGHUP, signal.SIGINT, signal.SIGTERM):
        signal.signal(number, gate.cancel)
    gate.OUT.mkdir(parents=True, exist_ok=True)
    verdict = lane_verdict if options.gate == "lanes" else task_verdict
    before = gate.tree_state()
    missed = 0
    try:
        if options.gate == "lanes":
            began = time.monotonic()
            results, printed = run_lanes(sorted({fault.lane for fault in faults}))
            if set(results.values()) != {"PASS"}:
                print(f"the lanes fail with no fault seeded:\n{printed[-3000:]}")
                return 1
            if problems := unproving(faults):
                print("\n".join(problems))
                return 1
            print(f"passed  without a fault ({time.monotonic() - began:.0f}s)", flush=True)
        for fault in faults:
            began = time.monotonic()
            with seeded(fault):
                problem = verdict(fault)
            missed += problem is not None
            told = f"MISSED  {fault.name}: {problem}" if problem else f"caught  {fault.name}"
            print(f"{told} ({time.monotonic() - began:.0f}s)", flush=True)
    except gate.Cancelled as reason:
        print(f"gate-selftest: cancelled ({reason}); the files are back", file=sys.stderr)
        return 130
    if left := gate.tree_result(before, gate.tree_state()).problems:
        print("\n".join(left))
        return 1
    print(f"{len(faults) - missed} of {len(faults)} faults caught")
    return 1 if missed else 0


if __name__ == "__main__":
    sys.exit(main())
