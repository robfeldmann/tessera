# Benchmarks

What Tessera costs, measured through its public API with [`ordo-one/benchmark`](https://github.com/ordo-one/benchmark). [Measuring Tessera's performance](../docs/research/measuring-performance.md) has the first results and says which numbers to trust, and [the plan](../docs/plans/performance-baseline.md) what comes next.

Run these in this folder. The library builds in release by itself.

```sh
swift package benchmark                                  # every benchmark
swift package benchmark --filter "parse/.*"              # some of them
swift package benchmark run --allocation-stacks --filter "parse/paste.*"   # where it allocates
```

To see whether a change costs more, save a run before it and check after it. The check fails when a number rises past the limits in `Benchmarks.swift`. A saved run holds for one machine and is not committed.

```sh
swift package --allow-writing-to-package-directory benchmark baseline update before
swift package benchmark baseline check before
```

`measure.py` watches a running app, which shows what no benchmark does, such as how often an idle one wakes:

```sh
swift build -c release --package-path ../Examples --product tessera
TESSERA=$(swift build -c release --package-path ../Examples --show-bin-path)/tessera
python3 measure.py live "$TESSERA"                       # CPU, wakeups, bytes, and memory
python3 measure.py latency "$TESSERA"                    # start to first frame, and key to screen
```

- Measure on a quiet machine, and compare a machine only with itself.
- Instructions are missing in most virtual machines, which have no counter for them.
- Nothing here runs on Windows.
