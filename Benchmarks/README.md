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

To judge a speedup on Linux, count the instructions and allocations of each benchmark, which needs valgrind. Counts repeat to about 0.2%, where time can differ by 20% between two copies of one program. Names after the program choose the benchmarks that start with them.

```sh
swift build -c release --product tessera-count
python3 measure.py count "$(swift build -c release --show-bin-path)/tessera-count" parse frame/n
```

`measure.py` also watches a running app, which shows what no benchmark does, such as how often an idle one wakes:

```sh
swift build -c release --package-path ../Examples --product tessera
TESSERA=$(swift build -c release --package-path ../Examples --show-bin-path)/tessera
python3 measure.py live "$TESSERA"                       # CPU, wakeups, bytes, and memory
python3 measure.py latency "$TESSERA"                    # start to first frame, and key to screen
```

- Measure on a quiet machine, and compare a machine only with itself.
- `swift package benchmark` leaves out instructions in most virtual machines, which have no counter for them. `measure.py count` does not need one.
- Nothing here runs on Windows.

The work itself is in `Workloads`. `Benchmarks/TesseraBenchmarks` hands it to the library, and `Tools/Count` does it a given number of times for `measure.py count`.
