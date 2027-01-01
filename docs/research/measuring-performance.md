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

- Everything below was measured at `579b6d4f` with Swift 6.4.4, release builds unless it says otherwise, in a Linux virtual machine with 4 cores of a 2.1 GHz Xeon. They are a baseline for that machine only. A recent Mac is several times faster, and nothing was measured on macOS or Windows.
- Times and allocations are medians by [`ordo-one/benchmark`](https://github.com/ordo-one/benchmark) in the [`Benchmarks`](../../Benchmarks/README.md) package, which uses public API only and so sees what an app sees. Instructions, and the trial of a climb, were measured with valgrind and a small runner that the library has replaced; both counted the same allocations. `Benchmarks/measure.py` reads the cost of a running app from outside its process. It was never run on macOS.

### An idle app wakes 80 times a second

- `counter`, a screen on which nothing moves, wrote 0 bytes in 10 seconds and was woken 80 times in each of them, at 0.5 to 0.6% of a core. Two runs agreed.
- The cause is the input reader. `POSIXInputLoop.InputSource` calls `poll` with a timeout of 25 ms (`Sources/TesseraTerminalIO/POSIXInputLoop.swift:93`), 40 times a second, and passes each timeout on as an empty chunk, which wakes a second thread. `strace` shows both halves: `poll(…, 2, 25) = 0 (Timeout)` on the reader's thread, and a `futex` on a pool thread after each.
- The timeouts are there to tell a lone Escape from the start of a sequence, which matters only for 25 ms after an Escape. They also let a pause reach the reader (`parkIfAsked`), so a reader that waits without a limit needs another way to be woken for that; it already has a pipe that wakes it to end.
- `WindowsInputLoop` has the same 25 ms default (`Sources/TesseraTerminalIO/WindowsInputLoop.swift:51`). That it costs the same there is inference.
- The comment on `LiveHost.drive` says that such a screen "wakes for nothing". It holds for drawing and not for the process.
- **Fixed since.** The reader now sleeps until there is input, and waits 25 ms only once after some came. `counter` went from 80 wakeups a second to about 1, and from 0.5% of a core to 0.01%. The one left is not Tessera's: on Linux, Dispatch looks at its own pool of threads once a second in every program that uses it (`_dispatch_mgr_invoke`, seen in `gdb` and in a program of five lines). `WindowsInputLoop` waits for a second at a time instead. Its loop was tested here against a stand-in for the console and never run on Windows.
- This is the fault the release notes of other terminal programs describe. [gitpane](https://docs.rs/crate/gitpane/0.7.7/source/CHANGELOG.md) stopped redrawing every 250 ms while idle, and [FTXUI 7.0.2](https://newreleases.io/project/github/ArthurSonzogni/FTXUI/release/v7.0.2) ended a loop that redrew at about 60 frames a second. Tessera does not redraw, which is the worse half, but it does wake.

### A moving app

| App           | CPU, % of a core | Wakeups a second | Frames a second | Bytes a second | Peak memory |
| ------------- | ---------------- | ---------------- | --------------- | -------------- | ----------- |
| `counter`     | 0.5              | 80               | 0               | 0              | 32 MB       |
| `status-page` | 3.6              | 280              | 12.5            | 525            | 42 MB       |
| `live-log`    | 4.1              | 396              | 20              | 1,024          | 40 MB       |

- A frame of `live-log` is about 51 bytes, so the diff does its work. Each costs about 1.8 ms of CPU and 16 wakeups.
- `live-log` grew from 39 to 44 MB in a minute. Its log was still filling, so this shows no leak and rules none out.
- From start to first frame: 20 ms. From a key to the screen: a median of 2.0 ms and a 99th percentile of 2.7 ms, with a terminal that answers at once.

### The stages

The screen is 200 by 50, and the tree is 200 nodes except in the scroll rows. Instructions and allocations are for one iteration.

| Benchmark                      | Time    | Instructions | Allocations |
| ------------------------------ | ------- | ------------ | ----------- |
| `parse/typing-1k-keys`         | 0.19 ms | 1.8 M        | 2,011       |
| `parse/mouse-1k-moves`         | 1.66 ms | 16.6 M       | 18,000      |
| `parse/kitty-1k-keys`          | 1.25 ms | 11.3 M       | 16,000      |
| `parse/paste-100kB`            | 5.38 ms | 52.7 M       | 102,000     |
| `graph/build-200-nodes`        | 8.35 ms | 72.6 M       | 28,000      |
| `graph/update-nothing-changed` | 0.91 ms | 7.0 M        | 2,496       |
| `frame/nothing-changed`        | 2.34 ms | 22.1 M       | 4,307       |
| `frame/one-text-changed`       | 3.46 ms | 29.3 M       | 7,698       |
| `frame/every-row-changed`      | 7.70 ms | 68.4 M       | 19,000      |
| `frame/scroll-100-lines`       | 2.26 ms | 21.1 M       | 3,503       |
| `frame/scroll-1000-lines`      | 10 ms   | 77.5 M       | 27,000      |
| `frame/scroll-10000-lines`     | 106 ms  | 1,023.5 M    | 261,000     |

- **The budget holds.** The [posture](../spec/phase-4/performance-posture.md) asks for 200 nodes at 200 by 50 well within the 16.7 ms of a frame. The worst case takes 7.7 ms on this slow machine.
- **A scroll costs what the log holds, not what is in sight.** One notch of the wheel takes 2 ms over 100 lines and 106 ms over 10,000, in a `ScrollView` of a `ForEach` whose offset the program keeps. The posture's bound, a spinner beside a log, is a frame that does not build the root again; any event the program handles does.
- **A paste allocates once for every byte.** `InputParser.feed(contentsOf:)` is a public generic that other modules call, so it runs unspecialized, and each byte is read through a witness that allocates.

### One step of a climb, tried

In a copy, `feed(contentsOf:)` passed `Array(bytes)` to a private function that is not generic, a change of six lines. All 119 tests of `TesseraTerminalInputTests` passed.

| Benchmark              | Instructions     | Allocations     | Time            |
| ---------------------- | ---------------- | --------------- | --------------- |
| `parse/paste-100kB`    | 52.7 M to 9.6 M  | 102,411 to 3    | 4.36 to 1.14 ms |
| `parse/mouse-1k-moves` | 16.6 M to 11.5 M | 18,291 to 6,011 | 1.44 to 0.96 ms |
| `parse/typing-1k-keys` | 1.8 M to 1.4 M   | 2,011 to 1,011  | 0.17 to 0.13 ms |

The trial showed that the numbers find a fault, and move when it is fixed. The climb below took the change into the library.

### The first climb

Eight experiments in one night, by the rules of [the plan](../plans/performance-baseline.md), of which seven were kept. Instructions and allocations are for one iteration, counted with valgrind. Time is the least of seven runs, before and after in turn, in the same virtual machine.

| Benchmark                      | Instructions     | Allocations      | Time            |
| ------------------------------ | ---------------- | ---------------- | --------------- |
| `parse/typing-1k-keys`         | 1.8 M to 0.6 M   | 2,011 to 11      | 0.17 to 0.06 ms |
| `parse/mouse-1k-moves`         | 16.7 M to 2.3 M  | 18,291 to 1,011  | 1.47 to 0.20 ms |
| `parse/kitty-1k-keys`          | 11.4 M to 7.2 M  | 16,011 to 7,011  | 1.08 to 0.70 ms |
| `parse/paste-100kB`            | 53.5 M to 0.8 M  | 102,411 to 3     | 4.57 to 0.05 ms |
| `graph/build-200-nodes`        | 72.6 M to 26.0 M | 27,923 to 13,275 | 8.48 to 3.77 ms |
| `graph/update-nothing-changed` | 7.0 M to 4.9 M   | 2,496 to 1,971   | 0.87 to 0.69 ms |
| `frame/nothing-changed`        | 22.1 M to 9.1 M  | 4,306 to 2,142   | 2.31 to 1.15 ms |
| `frame/one-text-changed`       | 29.3 M to 13.8 M | 7,699 to 4,264   | 3.38 to 2.01 ms |
| `frame/every-row-changed`      | 68.3 M to 27.0 M | 19,254 to 8,970  | 7.62 to 3.66 ms |
| `frame/scroll-100-lines`       | 21.2 M to 10.5 M | 3,507 to 2,171   | 2.28 to 1.30 ms |
| `frame/scroll-1000-lines`      | 76.4 M to 44.8 M | 26,914 to 19,279 | 9.34 to 6.33 ms |

The medians of `ordo-one/benchmark`, which count the slower runs too, gained less for a frame: 2.34 to 1.52 ms with nothing changed, 7.70 to 3.80 ms with every row changed, and 106 to 62 ms for the scroll over 10,000 lines. Nothing was measured on macOS.

What gave the gains, for whoever climbs next:

- **Asking a value what it conforms to is the dearest thing a frame does.** A cast that fails costs about 1,700 instructions, and a frame made hundreds. `ViewTraits` and `RowTraits` ask once for each type and remember the answer. A cast looks through an `Optional`, so the type of an optional view says nothing about the view in it.
- **Plain ASCII needs no grapheme breaking.** `CharacterSteps` tells it apart, and a cell takes its character from a table instead of building a string.
- **The optimizer drops the checks for overlapping access only for what one module sees.** `RuntimeNode` became `internal` instead of `package`, and most calls of `swift_beginAccess` went away, with the checks still on where they are needed.
- **Most cells of a frame are as they were.** The diff compares a row's bytes before its cells. The bytes between a cell's fields keep what the memory held, so a new buffer starts from zeroed memory. Before that, `frame/nothing-changed` swung between 5 M and 11 M instructions from run to run, by what the allocator handed out.
- **A public generic function runs unspecialized for other modules.** `feed(contentsOf:)` now copies its bytes into an array and hands them to a function that is not generic.

One experiment was undone: making blank cells in place instead of copying one was slower.

### Two slow paths left early

After the climb, two places got a cheap look before the slow work. The writer compares a cell's style with the one before it, and resolves the colors of both only when they differ. The width of a button, a keycap, and a path in a `Text` is the number of bytes when they are plain ASCII, as it already was for rows.

| Benchmark                 | Instructions     |
| ------------------------- | ---------------- |
| `frame/buttons-changed`   | 46.3 M to 42.8 M |
| `frame/every-row-changed` | 27.0 M to 26.2 M |
| `frame/scroll-100-lines`  | 10.5 M to 10.1 M |

`frame/buttons-changed` is new: 40 rows of two buttons and a text, whose labels change.

### Skipping layout after a change that keeps its size

Any changed leaf marks every view above it for layout, though most changes, such as a counter going from 1 to 2, move nothing. Now the graph asks a changed leaf for its size again at each proposal it was measured at. Where every answer is the same, it measures and places nothing, and still runs all that follows a layout: focus, reveals, ticks, and input targets.

| Benchmark                 | Instructions     | Allocations     | Time            |
| ------------------------- | ---------------- | --------------- | --------------- |
| `frame/one-text-changed`  | 13.8 M to 9.7 M  | 4,264 to 2,360  | 1.66 to 1.05 ms |
| `frame/every-row-changed` | 26.2 M to 19.1 M | 8,971 to 4,819  | 2.59 to 2.32 ms |
| `frame/buttons-changed`   | 42.8 M to 26.4 M | 12,292 to 7,277 | 5.74 to 3.02 ms |

- The other benchmarks moved by 0.1% or less.
- **The picture is the same.** Once, in a run of every test, each skipped layout was followed by a full one and the frames compared: 7,298 times, with no difference. A test that stays compares random pages with and without the shortcut. It was run once on 400 pages of ten steps each, and runs on 12.
- **A change that alters a width costs 0.5% more**, since the leaf is asked for its sizes twice. `frame/every-width-changed`, which is new, changes 40 of them in each frame: 21.5 M to 21.6 M.
- A leaf that tells the layouts around it more than its size, as a `Spacer` does, is laid out as before. So is one that has dropped a measurement, since a size kept above it may rest on that one.

### What is left

What is left is spread thin. In a quiet frame no function takes more than a tenth of the instructions. A scroll over a long list still updates and places every line of it, which needs a design and not a climb.

### Compiling

Single runs on the same machine, with other work beside some of them, so read them as sizes and not as a baseline.

| Build                                             | Time  | CPU time |
| ------------------------------------------------- | ----- | -------- |
| The package, debug, cold                          | 128 s | 274 s    |
| Nothing changed                                   | 5 s   | 5 s      |
| A comment at the end of `InputParser.swift`       | 11 s  | 13 s     |
| A line in the body of a function of `TesseraCore` | 15 s  | 17 s     |
| A new private function in `TesseraWidgets`        | 35 s  | 45 s     |
| The tests, after the debug build                  | 307 s | 1,141 s  |
| `tessera` of the Examples, release, cold          | 313 s | 580 s    |

- `TesseraWidgets` is 90,000 of the 151,000 lines under `Sources`, in one module. A release build compiles it on one core while the others wait: the cold build used 1.9 of 4 cores.
- The tests compile `swift-syntax` from source. SwiftPM asks `download.swift.org` for a prebuilt copy and gets a 404 for `swift-syntax` 604.0.0 with Swift 6.4.4 on Ubuntu 24.04 (x86_64). Whether there is one for macOS was not tried; `swift package -v resolve` with a new `--scratch-path` says.
- The stripped `tessera` program is 24 MB, and 97 MB unstripped.

### Which numbers can be trusted

| Number                 | Spread between runs here   | Good for                          |
| ---------------------- | -------------------------- | --------------------------------- |
| Allocations            | At most 1 in 7,700         | Failing a change                  |
| Instructions           | Under 0.2% in three runs   | Failing a change, and a climb     |
| Bytes written, wakeups | None, and about 1%         | Failing a change                  |
| Time                   | 1 to 4% on a quiet machine | Confirming a gain, on one machine |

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
