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

- The library was measured at `f56324e9`, on two machines. The Linux one is a virtual machine with 4 cores of a 2.1 GHz Xeon, with Swift 6.4.4. The Mac, measured on 2027-01-01, is an Apple M5 Max with macOS 27.3.1 and Swift 6.4.4 (Xcode 27.3). Release builds unless it says otherwise. Each is a baseline for its own machine only. Nothing was measured on Windows.
- The [`Benchmarks`](../../Benchmarks/README.md) package uses public API only and so sees what an app sees. [`ordo-one/benchmark`](https://github.com/ordo-one/benchmark) runs it. Its allocation counter slows every allocation, so on the Mac time and instructions come from runs built without the counter, and allocations from runs with it. The counter adds about a tenth to the time and instructions of a scroll over 10,000 lines.
- On Linux, instructions and allocations are counted by valgrind: `Benchmarks/measure.py count` runs each benchmark for 4 rounds and for 8 and divides the difference, which leaves out the start of the process. The library counted the same allocations. The Linux times were taken with the counter on, which inflates them, so they are not given here.
- `measure.py live` and `measure.py latency` read the cost of a running app from outside its process.

### An idle app wakes 40 times a second

- `counter`, a screen on which nothing moves, writes 0 bytes. On the Mac it had 40.6 interrupt wakeups a second, at 0.2% of a core. On Linux its threads gave up the processor to wait 80 times a second, at 0.7% of a core.
- The cause is the input reader. `POSIXInputLoop.InputSource` calls `poll` with a timeout of 25 ms (`Sources/TesseraTerminalIO/POSIXInputLoop.swift:315`), 40 times a second, and passes each timeout on as an empty chunk, which wakes a second thread. That is the Mac's 40 wakeups, and the Linux 80 switches of two threads. `strace` shows both halves: `poll(…, 2, 25) = 0 (Timeout)` on the reader's thread, and a `futex` on a pool thread after each.
- The timeouts are there to tell a lone Escape from the start of a sequence, which matters only for 25 ms after an Escape. They also let a pause reach the reader (`parkIfAsked`), so a reader that waits without a limit needs another way to be woken for that; it already has a pipe that wakes it to end.
- `WindowsInputLoop` has the same 25 ms default (`Sources/TesseraTerminalIO/WindowsInputLoop.swift:51`). That it costs the same there is inference.
- The comment on `LiveHost.drive` says that such a screen "wakes for nothing". It holds for drawing and not for the process.
- This is the fault the release notes of other terminal programs describe. [gitpane](https://docs.rs/crate/gitpane/0.7.7/source/CHANGELOG.md) stopped redrawing every 250 ms while idle, and [FTXUI 7.0.2](https://newreleases.io/project/github/ArthurSonzogni/FTXUI/release/v7.0.2) ended a loop that redrew at about 60 frames a second. Tessera does not redraw, which is the worse half, but it does wake.

### A running app

The Mac counts the wakeups the system charges to a process: by an interrupt, and of those the ones that woke the processor from idle. Linux counts how often a thread gave up the processor to wait, which is another number.

| App           | System | CPU, % of a core | Interrupt wakeups a second | Package idle wakeups a second | Switches to wait a second | Writes a second | Bytes a second | Peak memory |
| ------------- | ------ | ---------------- | -------------------------- | ----------------------------- | ------------------------- | --------------- | -------------- | ----------- |
| `counter`     | Mac    | 0.21             | 40.6                       | 0.1                           |                           | 0               | 0              | 21 MB       |
| `counter`     | Linux  | 0.7              |                            |                               | 80                        | 0               | 0              | 34 MB       |
| `status-page` | Mac    | 2.7              | 50.1                       | 0.4                           |                           | 12.6            | 512            | 31 MB       |
| `status-page` | Linux  | 5.1              |                            |                               | 277                       | 12              | 521            | 42 MB       |
| `aquarium`    | Mac    | 1.7              | 41.6                       | 0.1                           |                           | 3.9             | 1,098          | 27 MB       |
| `aquarium`    | Linux  | 2.7              |                            |                               | 143                       | 4               | 3,503          | 39 MB       |

- A write of `status-page` is about 42 bytes, so the diff does its work.
- From start to first frame: 12 ms on the Mac, 32 ms on Linux. From a key to the screen, with a terminal that answers at once: a median of 1.3 ms and a 99th percentile of 2.0 ms on the Mac, over 1,000 keys, and a median of 2.9 ms on Linux, where the slowest of 100 keys took 3.9 ms.

### The stages

The screen is 200 by 50, and the tree is 200 nodes except in the scroll rows. Instructions and allocations are for one iteration.

| Benchmark                      | Time, Mac | Instructions, Mac | Allocations, Mac | Instructions, Linux | Allocations, Linux |
| ------------------------------ | --------- | ----------------- | ---------------- | ------------------- | ------------------ |
| `parse/typing-1k-keys`         | 0.084 ms  | 2.3 M             | 3,011            | 1.8 M               | 2,011              |
| `parse/mouse-1k-moves`         | 0.76 ms   | 23.0 M            | 30,575           | 16.7 M              | 18,291             |
| `parse/kitty-1k-keys`          | 0.55 ms   | 16.8 M            | 24,015           | 11.4 M              | 16,011             |
| `parse/paste-100kB`            | 3.0 ms    | 100.0 M           | 204,927          | 53.5 M              | 102,411            |
| `graph/build-200-nodes`        | 3.1 ms    | 75.5 M            | 27,983           | 74.2 M              | 28,128             |
| `graph/update-nothing-changed` | 0.32 ms   | 8.2 M             | 2,497            | 7.1 M               | 2,496              |
| `frame/nothing-changed`        | 0.84 ms   | 20.5 M            | 4,307            | 22.3 M              | 4,308              |
| `frame/one-text-changed`       | 1.1 ms    | 27.8 M            | 7,699            | 30.0 M              | 7,748              |
| `frame/every-row-changed`      | 2.7 ms    | 62.8 M            | 19,295           | 70.0 M              | 19,455             |
| `frame/every-width-changed`    | 2.2 ms    | 52.7 M            | 16,735           |                     |                    |
| `frame/buttons-changed`        | 2.9 ms    | 68.0 M            | 18,495           | 70.4 M              | 18,179             |
| `frame/scroll-100-lines`       | 0.77 ms   | 18.2 M            | 3,501            | 21.3 M              | 3,506              |
| `frame/scroll-1000-lines`      | 3.1 ms    | 78.4 M            | 26,911           | 78.7 M              | 26,914             |
| `frame/scroll-10000-lines`     | 33 ms     | 758 M             | 260,991          | 1,045.2 M           | 260,924            |

- **The budget holds.** The [posture](../spec/phase-4/performance-posture.md) asks for 200 nodes at 200 by 50 well within the 16.7 ms of a frame. The costliest frame of that tree takes 2.9 ms on the Mac.
- **An update costs what the log holds, not what is in sight.** A `ScrollView` of a `ForEach` builds and places every line each time the root is built again, as it is after any event the program handles. One notch of the wheel is such an update: 0.77 ms over 100 lines and 33 ms over 10,000 on the Mac, two frames at 60 Hz. The same log with its offset left where it was takes 19 ms. The posture's bound, a spinner beside a log, is a frame that does not build the root again.
- **A paste allocates for every byte**, once on Linux and twice on the Mac. `InputParser.feed(contentsOf:)` is a public generic that other modules call, so it runs unspecialized, and each byte is read through a witness that allocates.

### Compiling

- On the Linux machine, the `tessera` program of the Examples takes six and a half minutes to build in release from nothing. It was built once, so read that as a size and not as a baseline.
- `TesseraWidgets` is 102,000 of the 166,000 lines under `Sources`, in one module. A release build compiles it on one core while the others wait.
- The tests compile `swift-syntax` from source. SwiftPM asks `download.swift.org` for a prebuilt copy and gets a 404 for `swift-syntax` 604.0.0 with Swift 6.4.4 on Ubuntu 24.04 (x86_64). Whether there is one for macOS was not tried; `swift package -v resolve` with a new `--scratch-path` says.

### Which numbers can be trusted

| Number               | Between runs of one program                                                                                          | Good for                                    |
| -------------------- | -------------------------------------------------------------------------------------------------------------------- | ------------------------------------------- |
| Allocations          | None on the Mac, none or a few on Linux                                                                              | Failing a change, and a climb               |
| Bytes written        | None                                                                                                                 | Failing a change                            |
| Instructions, Mac    | Under 0.7% for most benchmarks, up to 1.5% over 100 lines and an unchanged tree or frame, up to 5.5% in long scrolls | Failing a change past those                 |
| Instructions, Linux  | About 0.2%, and 1% in the longer scroll rows                                                                         | Failing a change, and a climb               |
| Wakeups and switches | About 1% on Linux                                                                                                    | Failing a change                            |
| Time, Mac            | The fastest run within 7%, 12% for typing, and far further while builds run beside it                                | Failing a large slowdown on a quiet machine |
| Time, Linux          | Up to 20% between two copies of one program                                                                          | Confirming a large gain                     |

- **A Mac places memory anew in each process.** With address randomisation turned off, the count of a scroll over 10,000 lines repeated within 0.2%, and with it on, within 2% in the same runs. A fixed hash seed changed nothing. The limits are set from the spread instead, because a change to the code moves the layout too.
- **A compiler is part of the baseline.** Swift 6.3.3 and 6.4.4 count differently on the same code, by up to 6%.
- **Time misled on Linux.** Two copies of one file, run in turns 15 times and compared by their fastest run, differed by 20% in `parse/kitty-1k-keys` and by 16% the other way in `parse/paste-100kB`, and did so again in a second run. Each run of a copy agrees with itself, so repeating it does not show the error. `frame/` benchmarks differed by up to 6%.
- Others found the same. [The Rust project](https://internals.rust-lang.org/t/what-is-perf-rust-lang-org-measuring-and-why-is-instructions-u-the-default/9815) tracks its compiler by instructions because time "bubbles up and down". [Gungraun](https://gungraun.github.io/gungraun/latest/html/comparison/criterion.html) counts instructions for CI and says to confirm with time. [CodSpeed](https://codspeed.io/blog/benchmarks-in-ci-without-noise), which sells a remedy, measured a variation of 2.66% on GitHub's hosted machines, enough for a 2% limit to fail 45% of the time without cause.
- Instructions miss what waits: cache misses, locks, sleeping, and wakeups. An idle app that wakes 40 times a second looks perfect to them.
- This repository had already found it: [the gate's plan](../plans/faster-gate.md) notes that instructions repeat where time does not.

### What each system offers

| Measure               | macOS                                                                                          | Linux                                                | Windows                                   |
| --------------------- | ---------------------------------------------------------------------------------------------- | ---------------------------------------------------- | ----------------------------------------- |
| Instructions          | `proc_pid_rusage`, `/usr/bin/time -l`                                                          | `perf stat` on real hardware, valgrind anywhere      | Cycles, by `QueryProcessCycleTime`        |
| Allocations           | Instruments, or a `malloc` interposer                                                          | valgrind, or a `malloc` interposer                   | Event Tracing for Windows                 |
| CPU time, peak memory | `wait4`                                                                                        | `wait4`                                              | `GetProcessTimes`, `GetProcessMemoryInfo` |
| Wakeups               | `proc_pid_rusage` (`ri_interrupt_wkups`, `ri_pkg_idle_wkups`), `powermetrics --samplers tasks` | `wait4`, which counts switches, `powertop`           | Event Tracing for Windows                 |
| Energy                | `powermetrics --show-process-energy`, a rough proxy                                            | `perf stat -a -e power/energy-pkg/`, whole processor | `powercfg /srumutil`, for each app        |

- Sources: [Mozilla on powermetrics](https://firefox-source-docs.mozilla.org/performance/powermetrics.html), [Mozilla on perf](https://firefox-source-docs.mozilla.org/performance/perf.html), [Microsoft on powercfg](https://devblogs.microsoft.com/sustainable-software/measuring-your-application-power-and-carbon-impact-part-1/). The Windows column but for `powercfg`, `powertop`, and the macOS and Windows allocation entries are from general knowledge and were not looked up or tried.
- Nobody compares these numbers between systems. Each system is compared with its own past.
- The energy tools need an administrator, and measure a whole processor or a rough proxy. Wakeups and CPU time of an idle app say nearly as much, for one process, without either.
- macOS fills `wait4`'s count of voluntary switches with 0 for these apps, so it says nothing there about waking.
- The Linux machine has no hardware counter, as is usual for a virtual machine, so the library leaves instructions out here. The same is likely on GitHub's hosted machines, and was not tried. Where they are missing, allocations and bytes still decide.
- `ordo-one/benchmark` is the Swift library that the [Composable Architecture's benchmarks](https://github.com/pointfreeco/swift-composable-architecture/blob/main/Benchmarks/Package.swift) use, under its earlier name `package-benchmark`. Its README names macOS and Linux only. Its check was tried with the limits in `Benchmarks`. On Linux, unchanged code passed in every run, and a seeded 50 allocations on top of 2,011 failed it. On the Mac, unchanged code allocated and wrote the same in every run. On a second Mac, an Apple M3 Pro with Swift 6.4.4 and a load average near 5, five checks of it in a row passed on every measure. An earlier check there failed with a limit of 1% for a frame, because the instructions of `frame/one-text-changed` moved by 1.11%; frames have had 3% since.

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
