---
type: plan
stage: done
created: 2026-12-24
completed: 2026-12-24
order: 41
description: Cut the gate a change passes before review from about 25 minutes to under 8 cold and about 5 warm, with every test, scenario, and check it runs today.
---

# Make the gate fast

Goal: a change's whole gate takes about 5 minutes on a warm checkout and under 8 on a cold one, against 24.6 minutes today, and still fails on everything today's gate fails on. One command, `mise run ci:gate`, runs it anywhere; a set of seeded faults proves that each check still catches what it is there for.

## Progress

- [x] 1 Seeded faults: 24 faults, each caught by the lane that owns it with one lane at a time (`mise run ci:gate-selftest`), and 19 of them caught by the older tasks without the runner (the other five repeat a task already shown). The checkout was unchanged after each run. At `2382cc9c`, all 29 faults were caught by their lanes in one run of 17.6 minutes on the MacBook Pro.
- [x] 2 One configuration: 1085 s cold on the work Mac, setup included, against 1475 s; 4715 tests in 296 suites, 143 in 22, and 393 scenarios, as in the baseline.
- [x] 3 Lanes and shards: 356 to 379 s cold on the work Mac in three runs (404 to 474 with setup) and 141 to 145 s warm, against 1085 s in one lane; on the MacBook Pro 164 s cold and 80 to 117 s warm, against 535 s. The counts were the baseline's in every run. The timing lane passed 20 of 20 beside 27 busy loops on the MacBook Pro. The faults were each caught by their lane, 27 in one run and the last one alone after its seed was corrected.
- [x] 4 A warm checkout and a queue: a second gate of the same commit was ready in 0 s, compiled only SwiftPM's command plugins, and took 141 s with the cold gate's counts. A gate of another name waited its turn, a newer commit of the same name cancelled the older one, and closing the connection, in setup and in the middle of the tests, left no process behind. At `2382cc9c`, setup included: 440 s cold and 139 to 145 s warm in three runs on the work Mac; 185 s cold and 84 and 87 s warm on the MacBook Pro, which the same runner serves with `--here`. The counts were the baseline's in every run.
- [x] 5 Trims: `ReplayRoundTripTests` and `TernRecordingTests` take about 9 s together against 28, the viewport test 9.3 against 10.6, `GoldenTests` 31 against 33. No golden, test, or case changed.
- [x] 6 A ratchet on test time: `mise run ci:gate-times <before> <after>...`. Replayed over the 112 recorded gates that ran the root suite twice, it names the picker's search (33 of the 39 s its change added) and the pause tests' waits; two runs of one commit, 224 comparisons, name a suite in 4, all from three gates the machine slowed. A second run rules out such a suite unless the machine slows that run too, as it did in one of them.
- [x] 7 Autoresearch: fifteen runs cut the instructions the corpus takes from 2195 to 1137 billion, and 1135 with review's fixes. A quarter of the corpus in a release build went from 9.2 to 4.9 s. The work is the branch `draw-cost`, which passed the gate at `adb42d20` in 175 s on the work Mac with the baseline's checks: 4725 tests in 298 suites, 143 in 22, and 393 scenarios. A review in three rounds found one regression, fixed with a test, and that a disabled `Input` or `Editor` lost its place as its field's control, which is older than the branch and fixed there too.

Next: nothing; `draw-cost` lands after this branch.

## Approach

Baseline: the gate of `8008a9f1` on the work Mac (M3 Pro, 6 performance and 6 efficiency cores), 1475 s: setup 85, `quality:format` 21, `core:test` 340 (build 114, tests 226), `quality:lint` 59, `ci:build-test` 741 (builds and test builds 121, root tests 225, Examples tests 111, corpus about 273), repeated kinds, wireframes, and conform checks 26, `docs:lint` 203. The counts then: 4715 tests in 296 suites in the package, 143 in 22 in the Examples, 393 scenarios.

Where it goes: the root suite runs twice; `TESSERA_WARNINGS_AS_ERRORS` changes three times and recompiles the project's targets each time; every gate builds its dependencies cold; and 631 s of test work runs on one thread.

- Shards are separate processes over one build, because most slow suites are on the main actor and gain little from parallelism inside a process. `swift test --skip-build --ignore-lock` runs them; `--ignore-lock` never goes on a command that builds.
- Shards are named `--filter` patterns plus a rest shard that skips all of them, so a new test cannot fall through.
- Suites that depend on real time (`PauseTerminalTests`, `LiveHostTerminalTests`, the `TesseraTerminalIO` live suites) have a process of their own.
- DocC builds in its own scratch path, so it neither waits for the main build's lock nor disturbs its products.
- Ten test files bake `#filePath` into the binary, so a `.build` is never copied to another path for a gate: the warm checkout stays at one fixed path.

Not in scope: dropping `--repeat 2`, cutting a search's depth, golden widths, or a timeout, release-mode tests, hosted CI's caches, and skipping a check by the paths a change touches.

## Slices

### 1 Seeded faults

Delivers: `mise run ci:gate-selftest` seeds about 15 one-line faults, one at a time (a warning in the package and in the Examples, a failing test per shard, a drifted golden, a missing pin, a broken DocC link, a misspelling, and so on), and requires the lane that owns each to fail. Verify: it passes against the serial gate and against the sharded one, and leaves the tree as it found it.

### 2 One configuration

Delivers: `mise run ci:gate` builds once with warnings as errors, runs each suite once, and drops the repeated checks; formatting is checked, not applied. Verify: the counts equal the baseline's, and it is under 19 minutes cold.

### 3 Lanes and shards

Delivers: the root suite, the Examples suite, the corpus, lint, and DocC run side by side, printing `PASS|FAIL <lane> (<s>s)` for each and writing logs and test events under `.build/gate/`. Verify: the shards' test identifiers together equal `swift test list`; the lane of timing suites passes 20 times under load; the seeded faults all fail their lane.

### 4 A warm checkout and a queue

Delivers: the work Mac's gate reuses one checkout at a fixed path, runs one gate at a time, cancels a run a newer commit of the same branch replaces, and starts when review starts; `--cold` builds from nothing. Verify: a second gate of the same commit compiles nothing, and a warm gate of a different commit gives the cold gate's counts.

### 5 Trims

Delivers: `ReplayRoundTripTests` and `TernRecordingTests` record each page once, `CounterDemoTests` leaves out catalogue states `GoldenTests` already compares, and `GoldenTests` measures each state and width once. Verify: the same tests and cases, no golden changed, and each suite faster.

### 6 A ratchet on test time

Delivers: a report that names the new tests a change adds and their time, and any suite that grew by more than half relative to the rest; advisory. Verify: replaying recorded logs names the picker's search and stays silent on a noisy run.

### 7 Autoresearch

Delivers: a capped run that looks for more time in the corpus, the root suite, and the Examples suite, measured by a script outside the checkout it edits, which prints no number when a test, a case, a golden, a scenario, or an assertion went missing. Verify: what it keeps passes the unsharded gate, the seeded faults, and review.

## Acceptance

- [x] A cold gate under 8 minutes and a warm one of about 5 on the work Mac, three runs each: 404 to 474 s cold and 139 to 145 s warm, setup included. On the MacBook Pro, a commit that changes one body in `TesseraCore` and one in `TesseraWidgets` takes 88 s warm.
- [x] The same tests, cases, scenarios, and checks as the baseline, less only what a Decision names
- [x] The seeded faults each fail the lane that owns them
- [x] The old serial gate passes on the branch's tip: at `745c84f3`, in 1383 s on the work Mac
- [x] `AGENTS.md` and `CONTRIBUTING.md` name the one command

## Decisions

- 2026-12-24 The gate checks formatting instead of applying it, because each fixing step has a strict checking twin and a gate that edits what it judges passes a commit nobody made. (lead)
- 2026-12-24 `quality:format`, `core:test`, and `quality:lint` stay as they are for contributors; `ci:gate` joins them, because small focused runs are still how work is done between gates. (lead)
- 2026-12-24 A test lane passes on its test events, not on its exit status, and a `tally` compares what ran with `swift test list` and the scenario files, because `swift test` exits 0 when a filter matches nothing. (lead)
- 2026-12-24 The gate fails when a file of the checkout changes while it runs. The alternative is to let an edit during a gate pass unnoticed, which judges a commit nobody made. (owner to weigh)
- 2026-12-24 The gate runs as many lanes at once as the machine has cores, longest first, because the lanes are mostly single threads and a smaller pool left cores idle. (lead)
- 2026-12-24 `docs:lint` runs in every gate, although it bounds a cold one: 355 to 379 s beside the other lanes, 220 s alone, where the next longest path is a build and its longest shard. Warm it takes 114 to 130 s, about as long as the longest test shard. The alternative is to run it only when a change touches documentation, which misses a symbol that is renamed or removed under a link. (owner to weigh)
- 2026-12-24 The report on test time advises and fails nothing, and names a change's new tests when they take over 10 s together. The alternatives are another budget, or a gate that fails over it. (owner to weigh)
- 2026-12-24 The corpus runs in four shards, each twice in one process (`--repeat 2`), so state that one scenario leaks into another is caught within a shard and not across shards. The alternative is one lane for the whole corpus, which would then bound a warm gate. (owner to weigh)
- 2026-12-24 `ci:gate` and its self-test refuse to run on a network volume, also for `--only`, since every lane builds or needs a build. Work done in such a checkout is gated as a commit, in a warm checkout on a local disk. `docs:lint` refuses there too, so a commit there that touches a DocC catalog skips the hook's `docc` step. The alternative is to keep its build folders on a local disk through links, which writes outside the checkout. (owner to weigh)
- 2026-12-24 A build that leaves products its package no longer makes deletes the build folder and builds again, because only a clean build shows what still names them. It costs one cold build after a target or product is removed or renamed. (lead)
- 2026-12-24 A lane that fails because SwiftPM's build database was busy starts again within its one limit, because SwiftPM waits five seconds for it and gives no option to wait longer. (lead)
- 2026-12-24 The cheaper drawing is its own branch and pull request, `draw-cost`, because it changes the library and this one changes how it is checked. The alternative is one pull request for both. (owner to weigh)
- 2026-12-24 On `draw-cost`, an optional view that holds a view behaves as that view does, also under modifiers such as `hidden` and `frame`, where it used to be treated as a view of another kind in a few cases. The alternative is to keep the old difference. (owner to weigh)
- 2026-12-24 `Input` and `Editor` get no `disabled` parameter of their own, because Tern's `input` and `editor` have none; a field or a disabled subtree disables them. The alternative is to add one that Tern's reference lacks. (owner to weigh)

## Discoveries

- The corpus runs on one thread: a sample used 9.41 s of CPU in 9.57 s.
- The registry's `kinds/` names are not all catalogue states: 21 driven pages, such as `kinds/menu/driven`, have no golden, so the viewport test leaves out the catalogue's states by name and still draws those pages.
- Each page's recording has the same bytes every time it is made, in either order of the pages, so a test that reads a shared one sees what a fresh one would show.
- SwiftPM keeps the products of a removed target. With the module of a deleted target still in the build folder, `build/tests` passed a source that imported it, and the corpus passed on the `tessera` program after its product was renamed. `debug.yaml` lists what the last build makes, dependencies too, so what is not in it is stale.
- On an ovnfs copy's network volume, DocC failed 7 of 12 runs, and cold builds of the Examples 3 of 6: a module cache cut short, and a library that could not be copied.
- Instructions are the measure for a drawing cost: they repeat within a fraction of a percent, where the wall time of the same corpus moves by several.
- `TesseraTern` tells a block nothing about an `Input` or `Editor` that is disabled, because Tern's tables for them have no such entry (from reading, not run).
- `ci:gate-times` compares each suite with the rest of its run, so between two runs that hold only one suite of 0.5 s or more it cannot see that suite grow. It is for whole gates.

## Outcome

`mise run ci:gate` is the whole gate in one command, with every check the serial one ran. On the work Mac it takes 440 s cold and about 140 s on a warm checkout, or 196 s when the core changed, against 1475 s. On the MacBook Pro it takes 185 s cold and 80 to 88 s warm. `mise run ci:gate-selftest` seeds 29 faults and requires the lane that owns each to fail, and `mise run ci:gate-times` reports the test time a change adds.
