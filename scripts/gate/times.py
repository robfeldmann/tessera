#!/usr/bin/env python3
"""Report the test time a change adds, from the test events of two gates.

    mise run ci:gate-times BEFORE AFTER...

BEFORE and AFTER are folders of events, as a gate leaves them in `.build/gate/`: one of the
commit the change is based on and one of the change, from the same machine. It names

- the tests only AFTER has, slowest first, when together they take longer than the budget
- each suite whose other tests take over half as long again as in BEFORE, once the difference
  between the two runs as a whole is taken out, and at least two seconds longer

Other work on the machine can slow one suite alone. Before you trust a suite that grew, run its
lane again (`mise run ci:gate --only LANE`) and give that run's events as another AFTER: each
test counts with its fastest time.

The report is advice: the exit status is 0 whatever it finds. A renamed test counts as new.
"""

from __future__ import annotations

import argparse
import json
import statistics
import sys
from collections import defaultdict
from collections.abc import Mapping, Sequence
from pathlib import Path

from gate import LOCATION

# Seconds that a change's new tests may take together before they are named.
BUDGET = 10.0
# How many of the new tests are named.
NAMED = 10
# A suite has grown when it takes this many times as long, and this many seconds longer.
GROWTH = 1.5
GROWTH_SECONDS = 2.0
# A suite faster than this says nothing about how the speeds of two runs differ.
STEADY_SECONDS = 0.5

# Seconds by suite and test.
Times = Mapping[tuple[str, str], float]


def read_times(folder: Path) -> Times:
    """The seconds each test in the event streams of `folder` took."""
    times: dict[tuple[str, str], float] = defaultdict(float)
    for path in sorted(folder.glob("*.jsonl")):
        functions: dict[str, tuple[str, str]] = {}
        started: dict[str, float] = {}
        for line in path.read_text().splitlines():
            try:
                record = json.loads(line)
            except json.JSONDecodeError:
                # A process that dies leaves its last record half written.
                continue
            payload = record["payload"]
            if record["kind"] == "test":
                if payload["kind"] == "function":
                    name = LOCATION.sub("", payload["id"])
                    suite = name.removesuffix(payload["name"]).rstrip("./")
                    functions[payload["id"]] = (suite, payload["name"])
                continue
            test = payload.get("testID")
            if test not in functions:
                continue
            if payload["kind"] == "testStarted":
                started[test] = payload["instant"]["absolute"]
            elif payload["kind"] == "testEnded" and test in started:
                times[functions[test]] += payload["instant"]["absolute"] - started[test]
    return dict(times)


def fastest(runs: Sequence[Times]) -> Times:
    """Each test's shortest time in any of `runs`."""
    return {test: min(run[test] for run in runs if test in run) for test in set().union(*runs)}


def new_tests(before: Times, after: Times) -> list[tuple[float, str]]:
    """The tests only `after` has, slowest first."""
    added = [(s, f"{test[0]}/{test[1]}") for test, s in after.items() if test not in before]
    return sorted(added, reverse=True)


def grown_suites(before: Times, after: Times) -> list[tuple[str, float, float]]:
    """The suites whose tests in both runs grew more than the rest did, with the seconds each
    would have taken in `after` had it not grown, and those it took."""
    old: dict[str, float] = defaultdict(float)
    new: dict[str, float] = defaultdict(float)
    for test in before.keys() & after.keys():
        old[test[0]] += before[test]
        new[test[0]] += after[test]
    ratios = [new[suite] / old[suite] for suite in old if old[suite] >= STEADY_SECONDS]
    speed = statistics.median(ratios) if ratios else 1.0
    return sorted(
        (suite, old[suite] * speed, new[suite])
        for suite in old
        if new[suite] > old[suite] * speed * GROWTH
        and new[suite] - old[suite] * speed >= GROWTH_SECONDS
    )


def report(before: Times, after: Times, budget: float) -> list[str]:
    added = new_tests(before, after)
    total = sum(seconds for seconds, _ in added)
    lines = [f"{len(added)} new tests take {total:.1f} s"]
    if total > budget:
        lines[0] += f", over the budget of {budget:g} s; the slowest:"
        lines += [f"  {seconds:6.1f} s  {test}" for seconds, test in added[:NAMED]]
    lines += [
        f"{suite} grew to {seconds:.1f} s, where the rest of the run suggests {expected:.1f} s"
        for suite, expected, seconds in grown_suites(before, after)
    ]
    return lines


def main(arguments: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        prog="ci:gate-times", description="Report the test time a change adds."
    )
    parser.add_argument("before", type=Path)
    parser.add_argument("after", nargs="+", type=Path)
    parser.add_argument("--budget", type=float, default=BUDGET, metavar="SECONDS")
    options = parser.parse_args(arguments)
    runs = []
    for folder in (options.before, *options.after):
        times = read_times(folder)
        if not times:
            parser.error(f"{folder} has no test events")
        runs.append(times)
    before, *after = runs
    print("\n".join(report(before, fastest(after), options.budget)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
