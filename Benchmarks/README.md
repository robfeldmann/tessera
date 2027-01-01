# Benchmarks

What Tessera costs, measured through its public API. [Measuring Tessera's performance](../docs/research/measuring-performance.md) has the first results and says which numbers to trust, and [the plan](../docs/plans/performance-baseline.md) what comes next.

```sh
swift build -c release --package-path Benchmarks
swift build -c release --package-path Examples --product tessera

BENCHMARKS=$(swift build -c release --package-path Benchmarks --show-bin-path)/tessera-benchmarks
TESSERA=$(swift build -c release --package-path Examples --show-bin-path)/tessera

"$BENCHMARKS" time                                       # time of each benchmark
python3 Benchmarks/measure.py count "$BENCHMARKS"        # instructions and allocations
python3 Benchmarks/measure.py live "$TESSERA"            # CPU, wakeups, bytes, and memory of running apps
python3 Benchmarks/measure.py latency "$TESSERA"         # start to first frame, and key to screen
```

- Measure release builds on a quiet machine, and compare a machine only with itself.
- `count` needs valgrind on Linux. On macOS it reads the processor's own counter and reports no allocations. That path has not been run yet.
- `measure.py` opens no window, and does not run on Windows.
