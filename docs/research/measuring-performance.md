---
type: research
observed: 2027-01-01
status: resolved
description: What Tessera costs today, what to measure on each system, and which numbers are steady enough to hold or to improve against.
---

# Measuring Tessera's performance

## Question

What should Tessera measure so that it does not get slower or keep a computer warm, how does that differ between macOS, Linux, and Windows, and which of those numbers can an agent improve against without supervision?

## Findings

### Where the numbers come from

- Everything below was measured at `f56324e9` with Swift 6.4.4, release builds unless it says otherwise, in a Linux virtual machine with 4 cores of a 2.1 GHz Xeon. They are a baseline for that machine only. A recent Mac is several times faster, and nothing was measured on macOS or Windows.
- Times are medians by [`ordo-one/benchmark`](https://github.com/ordo-one/benchmark) in the [`Benchmarks`](../../Benchmarks/README.md) package, which uses public API only and so sees what an app sees. Instructions and allocations are counted by valgrind: `Benchmarks/measure.py count` runs each benchmark for 4 rounds and for 8 and divides the difference, which leaves out the start of the process. The library counted the same allocations. `measure.py live` and `measure.py latency` read the cost of a running app from outside its process. Neither was ever run on macOS.

### An idle app wakes 80 times a second

- `counter`, a screen on which nothing moves, wrote 0 bytes in 10 seconds and was woken 80 times in each of them, at 0.7% of a core.
- The cause is the input reader. `POSIXInputLoop.InputSource` calls `poll` with a timeout of 25 ms (`Sources/TesseraTerminalIO/POSIXInputLoop.swift:315`), 40 times a second, and passes each timeout on as an empty chunk, which wakes a second thread. `strace` shows both halves: `poll(…, 2, 25) = 0 (Timeout)` on the reader's thread, and a `futex` on a pool thread after each.
- The timeouts are there to tell a lone Escape from the start of a sequence, which matters only for 25 ms after an Escape. They also let a pause reach the reader (`parkIfAsked`), so a reader that waits without a limit needs another way to be woken for that; it already has a pipe that wakes it to end.
- `WindowsInputLoop` has the same 25 ms default (`Sources/TesseraTerminalIO/WindowsInputLoop.swift:51`). That it costs the same there is inference.
- The comment on `LiveHost.drive` says that such a screen "wakes for nothing". It holds for drawing and not for the process.
- This is the fault the release notes of other terminal programs describe. [gitpane](https://docs.rs/crate/gitpane/0.7.7/source/CHANGELOG.md) stopped redrawing every 250 ms while idle, and [FTXUI 7.0.2](https://newreleases.io/project/github/ArthurSonzogni/FTXUI/release/v7.0.2) ended a loop that redrew at about 60 frames a second. Tessera does not redraw, which is the worse half, but it does wake.

### A moving app

| App           | CPU, % of a core | Wakeups a second | Writes a second | Bytes a second | Peak memory |
| ------------- | ---------------- | ---------------- | --------------- | -------------- | ----------- |
| `counter`     | 0.7              | 80               | 0               | 0              | 34 MB       |
| `status-page` | 5.1              | 277              | 12              | 521            | 42 MB       |
| `aquarium`    | 2.7              | 143              | 4               | 3,503          | 39 MB       |

- A write of `status-page` is about 42 bytes, so the diff does its work.
- From start to first frame: 32 ms. From a key to the screen: a median of 2.9 ms and a 99th percentile of 3.9 ms, with a terminal that answers at once.

### The stages

The screen is 200 by 50, and the tree is 200 nodes except in the scroll rows. Instructions and allocations are for one iteration.

| Benchmark                      | Time    | Instructions | Allocations |
| ------------------------------ | ------- | ------------ | ----------- |
| `parse/typing-1k-keys`         | 0.15 ms | 1.8 M        | 2,011       |
| `parse/mouse-1k-moves`         | 1.41 ms | 16.7 M       | 18,291      |
| `parse/kitty-1k-keys`          | 1.07 ms | 11.4 M       | 16,011      |
| `parse/paste-100kB`            | 3.39 ms | 53.5 M       | 102,411     |
| `graph/build-200-nodes`        | 5.9 ms  | 74.2 M       | 28,128      |
| `graph/update-nothing-changed` | 0.76 ms | 7.1 M        | 2,496       |
| `frame/nothing-changed`        | 2.14 ms | 22.3 M       | 4,308       |
| `frame/one-text-changed`       | 3.20 ms | 30.0 M       | 7,748       |
| `frame/every-row-changed`      | 6.8 ms  | 70.0 M       | 19,455      |
| `frame/every-width-changed`    | 5.7 ms  | 61.2 M       | 17,129      |
| `frame/buttons-changed`        | 8.8 ms  | 70.4 M       | 18,179      |
| `frame/scroll-100-lines`       | 1.98 ms | 21.3 M       | 3,506       |
| `frame/scroll-1000-lines`      | 9.2 ms  | 78.7 M       | 26,914      |
| `frame/scroll-10000-lines`     | 117 ms  | 1,045.2 M    | 260,924     |

- **The budget holds.** The [posture](../spec/phase-4/performance-posture.md) asks for 200 nodes at 200 by 50 well within the 16.7 ms of a frame. The costliest frame of that tree takes 8.8 ms on this slow machine.
- **A scroll costs what the log holds, not what is in sight.** One notch of the wheel takes 2 ms over 100 lines and 117 ms over 10,000, in a `ScrollView` of a `ForEach` whose offset the program keeps. The posture's bound, a spinner beside a log, is a frame that does not build the root again; any event the program handles does.
- **A paste allocates once for every byte.** `InputParser.feed(contentsOf:)` is a public generic that other modules call, so it runs unspecialized, and each byte is read through a witness that allocates.

### Compiling

- The `tessera` program of the Examples takes six and a half minutes to build in release from nothing. It was built once, so read that as a size and not as a baseline.
- `TesseraWidgets` is 102,000 of the 166,000 lines under `Sources`, in one module. A release build compiles it on one core while the others wait.
- The tests compile `swift-syntax` from source. SwiftPM asks `download.swift.org` for a prebuilt copy and gets a 404 for `swift-syntax` 604.0.0 with Swift 6.4.4 on Ubuntu 24.04 (x86_64). Whether there is one for macOS was not tried; `swift package -v resolve` with a new `--scratch-path` says.

### Which numbers can be trusted

| Number        | Spread between runs here                    | Good for                      |
| ------------- | ------------------------------------------- | ----------------------------- |
| Allocations   | None or a few in the count of a benchmark   | Failing a change              |
| Instructions  | Under 0.2%                                  | Failing a change, and a climb |
| Bytes written | None                                        | Failing a change              |
| Wakeups       | About 1%                                    | Failing a change              |
| Time          | Up to 20% between two copies of one program | Confirming a large gain       |

- **Time misled here.** Two copies of one file, run in turns 15 times and compared by their fastest run, differed by 20% in `parse/kitty-1k-keys` and by 16% the other way in `parse/paste-100kB`, and did so again in a second run. Each run of a copy agrees with itself, so repeating it does not show the error. `frame/` benchmarks differed by up to 6%.
- Others found the same. [The Rust project](https://internals.rust-lang.org/t/what-is-perf-rust-lang-org-measuring-and-why-is-instructions-u-the-default/9815) tracks its compiler by instructions because time "bubbles up and down". [Gungraun](https://gungraun.github.io/gungraun/latest/html/comparison/criterion.html) counts instructions for CI and says to confirm with time. [CodSpeed](https://codspeed.io/blog/benchmarks-in-ci-without-noise), which sells a remedy, measured a variation of 2.66% on GitHub's hosted machines, enough for a 2% limit to fail 45% of the time without cause.
- Instructions miss what waits: cache misses, locks, sleeping, and wakeups. An idle app that wakes 80 times a second looks perfect to them.
- This repository had already found it: [the gate's plan](../plans/faster-gate.md) notes that instructions repeat where time does not.

### What each system offers

| Measure               | macOS                                               | Linux                                                | Windows                                   |
| --------------------- | --------------------------------------------------- | ---------------------------------------------------- | ----------------------------------------- |
| Instructions          | `/usr/bin/time -l`                                  | `perf stat` on real hardware, valgrind anywhere      | Cycles, by `QueryProcessCycleTime`        |
| Allocations           | Instruments, or a `malloc` interposer               | valgrind, or a `malloc` interposer                   | Event Tracing for Windows                 |
| CPU time, peak memory | `wait4`                                             | `wait4`                                              | `GetProcessTimes`, `GetProcessMemoryInfo` |
| Wakeups               | `powermetrics --samplers tasks`, or `wait4`         | `wait4`, `powertop`                                  | Event Tracing for Windows                 |
| Energy                | `powermetrics --show-process-energy`, a rough proxy | `perf stat -a -e power/energy-pkg/`, whole processor | `powercfg /srumutil`, for each app        |

- Sources: [Mozilla on powermetrics](https://firefox-source-docs.mozilla.org/performance/powermetrics.html), [Mozilla on perf](https://firefox-source-docs.mozilla.org/performance/perf.html), [Microsoft on powercfg](https://devblogs.microsoft.com/sustainable-software/measuring-your-application-power-and-carbon-impact-part-1/). The Windows column but for `powercfg`, `powertop`, and the macOS and Windows allocation entries are from general knowledge and were not looked up or tried.
- Nobody compares these numbers between systems. Each system is compared with its own past.
- The energy tools need an administrator, and measure a whole processor or a rough proxy. Wakeups and CPU time of an idle app say nearly as much, for one process, without either.
- This machine has no hardware counter, as is usual for a virtual machine, so the library leaves instructions out here. The same is likely on GitHub's hosted machines, and was not tried. Where they are missing, allocations and bytes still decide.
- `ordo-one/benchmark` is the Swift library that the [Composable Architecture's benchmarks](https://github.com/pointfreeco/swift-composable-architecture/blob/main/Benchmarks/Package.swift) use, under its earlier name `package-benchmark`. Its README names macOS and Linux only. Its check was tried with the limits in `Benchmarks`: unchanged code passed in every run, and a seeded 50 allocations on top of 2,011 failed it.

### What is easy to forget

- **Idle cost**, which no benchmark of a stage sees.
- **Scaling**: one size hides a cost that grows with the data. Three sizes show it.
- **The slow tail**: a median hides the one frame in a hundred that a person feels.
- **Bytes written**, which are work for the terminal and time over SSH. A program can be cheap and still make the terminal hot.
- **Floods**: pointer moves, a resize by dragging, a fast log, and a terminal that reads slowly.
- **Memory over hours**, not its peak in a minute.
- **Debug builds**, in which people who build apps with Tessera spend their day.
- **The build of an app that uses Tessera**, and the size of its program.

## Conclusion

Hold allocations, instructions, bytes, and idle wakeups on every change; use time to confirm a gain; and compare a system only with itself. Fix the idle wakeups before any climb, since no climb would find them. [The plan](../plans/performance-baseline.md) turns this into a baseline, a check, and the first climb.
