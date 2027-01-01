---
type: plan
stage: proposed
created: 2027-01-01
order: 55
description: Tessera's cost is known on each system, a change that raises it is caught, and agents can lower it on their own.
---

# Tessera stays fast and cool

You can ask what Tessera costs and get one table, a pull request that makes it slower says so before it lands, and an app that shows nothing new leaves the processor asleep. When you want more speed, you name a number and an agent works it down overnight, with proof that nothing else got worse.

## Steps

- [x] A first measurement, on Linux, and a trial of one climb
- [x] An idle app sleeps, and a test keeps it so
- [x] The benchmarks run on `ordo-one/benchmark`, whose check fails a seeded regression
- [ ] One command, `mise run perf`, prints every number and compares it with a saved run
- [ ] Floods, long data, and hours of running have a measurement
- [ ] A pull request that costs more says so
- [ ] Compile times are measured each night
- [ ] Owner: run it on your Mac, plugged in and otherwise idle (15 minutes)
- [x] The first climb: typed and pasted input
- [x] Equal styles and plain labels leave their slow path early
- [ ] Owner: decide whether a change that keeps its size may skip layout (10 minutes)
- [ ] Owner: choose the next climbs from the table (10 minutes)

## Calls

- Instructions and allocations decide, and time only confirms. The other way: time decides, which needs a machine set aside for it.
- The check on pull requests advises for its first month, then fails. The other way: it fails at once.
- Idle wakeups fail a change from the first day. The other way: they advise like the rest.

## Done when

- `counter` left alone for 10 seconds wakes at most twice a second and writes nothing, on macOS and Linux. Dispatch itself wakes once a second on Linux.
- `mise run perf` on an unchanged commit reports no difference, three times in a row.
- A seeded fault, one more allocation for each cell, is named by the check on a pull request.
- The first climb is merged with its [table of before and after](../research/measuring-performance.md#the-first-climb).

## Not doing

- Windows, for now: the benchmark library does not run there. The owner looks at it later, or someone in the community adds it.
- Comparing systems or machines with each other: a number is compared only with the same machine's past.
- Energy in watts in the check: it needs an administrator and a quiet machine, and idle wakeups say nearly as much.
- A race against Ratatui or Bubble Tea: it would measure the demos more than the libraries.

## Approach

[Measuring Tessera's performance](../research/measuring-performance.md) has the baseline, the reasons, and what each system offers. [`Benchmarks`](../../Benchmarks/README.md) holds the benchmarks, in a package of its own so that no app resolves it. `swift package benchmark` runs them, saves a run as a baseline, and checks another against it. `measure.py` watches a running app, which is where idle wakeups show.

Each kind of number has its limit, set from how much it moves between runs of one commit:

| Number                | A change is named when it            |
| --------------------- | ------------------------------------ |
| Allocations           | adds more than 0.1%                  |
| Instructions          | adds more than 1%                    |
| Bytes written         | adds any, where the picture is equal |
| Idle wakeups          | passes two a second                  |
| Time, memory, compile | adds more than 10%, twice in a row   |

The base and the change are built and measured on the same machine in one job, because hosted machines differ. Hosted machines are virtual and probably count no instructions, so there allocations and bytes decide, and instructions are checked on the owner's Mac.

### How a climb works

An agent repeats one small experiment: change, measure, keep or undo. It is only as good as its score, since an agent improves whatever is counted. Tessera has done this once: [the gate's plan](faster-gate.md) halved the instructions of the scenario corpus in fifteen runs. These rules come from that run and from the published accounts of others:

1. One target, named by the owner, such as the instructions of `parse/paste-100kB`.
2. The scorer is a copy outside the checkout the agent edits. It gives no score when a test, golden, scenario, or benchmark changed or went missing.
3. An experiment is kept when the target falls by 1% or more, no other benchmark passes its limit, and the tests of the targets it touched pass. Otherwise it is undone.
4. Each experiment adds a line to a log: the idea, the numbers, kept or not. The agent reads it before the next one.
5. It stops after eight experiments in a row that gained nothing, or at the limit the owner set.
6. At the end the whole gate passes, time confirms the gain on the owner's Mac, and the scenario corpus, which the agent was not told to improve, has not got slower. A person reads the change, for code that is fast and no longer clear.

### What to climb, in order

The first climb took the input, the frame, and the building of the tree together, because their costs had the same few causes.

| Target                     | Today                                   | Kind of work                               |
| -------------------------- | --------------------------------------- | ------------------------------------------ |
| A scroll over 10,000 lines | 62 ms, and it grows with the log        | A design first: only what is in sight      |
| Building `TesseraWidgets`  | 90,000 lines in one module, on one core | A design first: where the module can split |
| `graph/build-200-nodes`    | 13,000 allocations for 200 nodes        | A climb, with smaller steps than the first |
| `parse/kitty-1k-keys`      | 7 allocations for each key              | A climb                                    |

### Slow paths to leave early

A slow path is often not needed, and a cheap look at the start can tell. Five places where Tessera paid the full price each time, in the order to take them:

| Place                         | The look that avoids it                                                      | State                                           |
| ----------------------------- | ---------------------------------------------------------------------------- | ----------------------------------------------- |
| Writing a cell's style        | Is it the style of the cell before? Then resolve no colors                   | Done: 3% off a frame in which every row changes |
| Counting the cells of a label | Is it all plain ASCII? Then its bytes are its cells                          | Done: 7% off a page of buttons                  |
| Layout                        | Does the changed view take the cells it did? Then nothing around it can move | Tried and left out: waits for the owner         |
| Finding what changed          | Is a whole row equal to what it was? Then look at nothing in it              | Not tried                                       |
| Painting                      | Did anything under these cells change? If not, keep them                     | Not tried, and the riskiest                     |

- **Finding what changed** is about a third of a frame. A `Text` can be compared and an `HStack` or `VStack` cannot, so a change anywhere walks every row. A row that holds a closure, as a button does, can never be compared.
- **Painting** and the blank screen it starts from are about a third of a frame too. Views that overlap make it easy to leave old characters behind, so it needs the full repaint beside it as a check.

## Step notes

### Owner: decide whether a change that keeps its size may skip layout

[The trial](../research/measuring-performance.md#a-trial-of-skipping-layout) took 30% of the instructions off a frame in which one text changes, and 38% off a page of buttons. [The performance posture](../spec/phase-4/performance-posture.md) keeps the full layout until a benchmark shows it missing its budget, and no benchmark does. The reason to change the rule would be battery and heat: a counter, a clock, or a progress figure changes often and seldom changes its size.

If the answer is yes, the step is: put the trial in, change the posture, record the 16 snapshots of work counters again, and add a test that lays out in full after each skipped layout and compares.

### One command, `mise run perf`, prints every number and compares it with a saved run

It builds in release, runs `swift package benchmark baseline check` against a saved run, then `measure.py` with `live` and `latency`. The limits for instructions, allocations, bytes, and time are in `Benchmarks.swift`; those for wakeups and memory are still to add. Neither part has run on macOS.

### Floods, long data, and hours of running have a measurement

A resize at each of 100 sizes, 1,000 pointer moves over a page of buttons, typing in a line of 100 KB, a table and a document at three sizes each, a log that grows as fast as it can, and a terminal that reads slowly. Memory of `live-log` after an hour, once its log is full.

## Decided

- `ordo-one/benchmark` measures the stages (owner, 2027-01-01). Tessera writes no benchmark runner of its own.
