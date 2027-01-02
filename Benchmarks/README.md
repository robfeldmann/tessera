# Benchmarks

What Tessera costs, measured through its public API with [`ordo-one/benchmark`](https://github.com/ordo-one/benchmark). [Measuring Tessera's performance](../docs/research/measuring-performance.md) has the first results and says which numbers to trust, and [the plan](../docs/plans/performance-baseline.md) what comes next.

Run these in this folder. The checkout's folder cannot itself be called `benchmark` or `benchmarks`: SwiftPM names a package after its folder, and that name would clash with the library or with this package. The library builds in release by itself. Swift is the one of `mise`'s environment: in a shell without it, write `mise exec --` before each command.

Counting allocations slows every one of them, so the benchmarks run twice: once with the library's allocation counter, for allocations and bytes written, and once built without it, for time, instructions, and bytes. The second build needs its own folder.

```sh
swift package --only-use-versions-from-resolved-file benchmark
BENCHMARK_DISABLE_MALLOC_INTERPOSER=1 swift package --scratch-path .build/times --only-use-versions-from-resolved-file benchmark
swift package --only-use-versions-from-resolved-file benchmark --filter "parse/.*" # some of them
swift package --only-use-versions-from-resolved-file benchmark run --allocation-stacks --filter "parse/paste.*" # where it allocates
```

## Before and after a change

Save both runs before the change, and check both after it. A saved run holds for one machine and one compiler, and is not committed.

```sh
swift package --only-use-versions-from-resolved-file --allow-writing-to-package-directory benchmark baseline update before
BENCHMARK_DISABLE_MALLOC_INTERPOSER=1 swift package --scratch-path .build/times --only-use-versions-from-resolved-file --allow-writing-to-package-directory benchmark baseline update before-times
```

```sh
swift package --only-use-versions-from-resolved-file benchmark baseline check before
BENCHMARK_DISABLE_MALLOC_INTERPOSER=1 swift package --scratch-path .build/times --only-use-versions-from-resolved-file benchmark baseline check before-times
```

A check exits non-zero when a number moves past its limit in `Benchmarks.swift`, in **either** direction. The last lines say which: the new run is `WORSE` than the saved one, or `BETTER`. A gain you meant is not a failure: save the run again, so that the next check holds it.

Check `before` with the counter and `before-times` without it. The wrong pair passes while it compares almost nothing, and says so only in its lines "not found in both baselines, skipping it".

Allocations and bytes written repeat exactly, and instructions nearly: the system places a program's memory anew in each process, and the work of finding things by their address moves with it. So a long scroll lets 8% of instructions pass, a frame 3%, and parsing 1%, and a smaller slowdown shows in its allocations or not at all. Time is judged by the fastest run of each benchmark and lets 20% pass. It still fails unchanged code while something else keeps the machine busy, such as a build: check times on a quiet one, and read a failure of time alone, with instructions within their limits, as a reason to run it again.

## Linux: counts for a virtual machine

Most virtual machines have no counter for instructions, which `swift package benchmark` then leaves out. Valgrind counts the instructions and allocations of each benchmark without one. It does not run on macOS. Counts repeat to about 0.2%, or 1% in the longer scroll rows, where time can differ by 20% between two copies of one program. Names after the program choose the benchmarks that start with them.

```sh
swift build --only-use-versions-from-resolved-file -c release --product tessera-count
python3 measure.py count "$(swift build --only-use-versions-from-resolved-file -c release --show-bin-path)/tessera-count" parse frame/n
```

## A running app

`measure.py` also watches a running app, which shows what no benchmark does, such as how often an idle one wakes. On macOS it counts the wakeups the system charges to the process: `interrupt_wakeups`, each time an interrupt, a timer's included, woke one of its threads, and `package_idle_wakeups`, those that also woke the processor from idle. Linux has neither, so there it counts `voluntary_switches`, how often a thread gave up the processor to wait.

```sh
swift build --only-use-versions-from-resolved-file -c release --package-path ../Examples --product tessera
TESSERA="$(swift build --only-use-versions-from-resolved-file -c release --package-path ../Examples --show-bin-path)/tessera"
python3 measure.py live "$TESSERA" # CPU, wakeups, bytes, and memory
python3 measure.py latency "$TESSERA" # start to first frame, and key to screen
```

- Measure on a quiet machine, and compare a machine only with itself.
- Nothing here runs on Windows.

The work itself is in `Workloads`. `Benchmarks/TesseraBenchmarks` hands it to the library, and `Tools/Count` does it a given number of times for `measure.py count`.
