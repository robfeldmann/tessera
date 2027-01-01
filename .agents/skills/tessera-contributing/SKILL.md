---
name: tessera-contributing
description: Use Tessera's own demos, scenario corpus, and developer tools while working in this repository. Use when running `mise run dev:*`, launching, picturing, checking, tracing, or snapshot-testing a demo, adding a demo and its scenarios, running `Examples/Scenarios`, or fixing a library defect a demo shows. Read with the `tessera` skill, which it extends.
version: 0.3.1
---

# Contributing to Tessera with the developer tools

Everything in the [`tessera` skill](../tessera/SKILL.md) applies here: the `tessera` commands, the scenario grammar, goldens, checks, traces, the exit codes, and the pty recipe. This skill adds what only a Tessera contributor has: the `mise` tasks, the demos, the scenario corpus, and the demo snapshot tests. [Developer tooling](../../../docs/architecture/developer-tooling.md) is the design behind the tools.

## Commands

| mise | tessera | Does |
| --- | --- | --- |
| `mise run dev:apps` | `tessera apps` | List the registered demos: name, minimum size, viewports. |
| `mise run dev:launch NAME` | `tessera launch NAME` | Run one demo in this terminal until it quits. With `TESSERA_TRACE=FILE` it writes the session's trace. |
| `mise run dev:demos` | `tessera launch demos` | Browse the demos, open one in a pane beside, and approve it. See [Browse and approve demos](#browse-and-approve-demos). |
| `mise run dev:launch`, `dev:shot`, `dev:tree`, `dev:check`, or `dev:replay` | `tessera help COMMAND`, then `tessera apps` | With no name (or, for `dev:replay`, no file), print the command's help and the demos. At a terminal that is the answer and the task exits 0; in a pipe or a script nothing ran and it exits 2, as `tessera` does. `dev:run` with no path prints its help the same way. |
| `mise run dev:run PATH...` | `tessera run PATH...` | Run scenario files or directories of them, with `--record`, `--repeat N`, `--timing`, `--trace DIR`, and `--svg DIR`. |
| `mise run dev:shot NAME [SIZE]` | `tessera shot NAME [SIZE]` | Print one demo's screen as text. |
| `mise run dev:tree NAME [SIZE]` | `tessera tree NAME [SIZE]` | Print one demo's node tree. |
| `mise run dev:check NAME [SIZE]` | `tessera check NAME [SIZE]` | Run every invariant rule over one demo at a size, with no input. |
| none (no mise task) | `tessera hit NAME X,Y [SIZE]` | Print the view a press at one cell reaches, the chain of views that hold it, and the views the press is offered to, in order. |
| none (no mise task) | `tessera coverage NAME [SIZE]` | Find the shortest key route to each focusable view (`--key NAME`, `--depth N`, `--states N`, `--launches N`); exit 1 when a view is not reached. |
| `mise run dev:replay FILE --app NAME` | `tessera replay FILE --app NAME` | Run a recorded trace again against a demo and report what differs. |
| `mise run quality:conform` | `tessera conform docs/design/kinds docs/design/primitives --pins Tests --pins Examples/Tests --scenarios Examples/Scenarios` | List which wireframe fences of the design pages a scenario or test pins; fails when a page marked `implemented` holds one, when a pin names a missing fence, or when a scenario does not parse. Add `expect wireframe PAGE REF` to a scenario, or call `Wireframe.fence("PAGE", "REF")` in a test (a `package` API of `TesseraHarness`), to pin a fence. |
| `mise run dev:gallery [KIND...]` | none (`python3 -m gallery.renders`, in `DevTools/`) | Fill the gallery's Current and Previous slots under `.build/tessera/`: each state of each kind drawn from its golden in the working tree and at the merge base (the styled `.grid.txt` when there is one); `python3 scripts/gallery-serve.py` shows them beside the wireframes. |
| `mise run dev:help [COMMAND]` | `tessera help [COMMAND]` | Print the commands, or one command's usage. |
| `mise run tern:record [DIR]` | none (a `swift test` run of `TernRecordingTests`) | Record each catalogue page over a scripted Tern session: `NAME.raw` beside `NAME.jsonl` in `DIR`, `.build/tern-recordings` when omitted. |

`mise run dev:*` builds the `tessera` executable once, quietly (`swift build --quiet --package-path Examples --product tessera`), and runs the binary it built, so a build that succeeds prints nothing and one that fails still prints its errors; the binary keeps the task's terminal, and `--json` and `--pretty` go through to it. It is the product of `Examples/Sources/TesseraDev`, whose registry is `Demos.registry()` from `Examples/Sources/DemoSupport`, so the apps it lists are Tessera's demos.

With mise's shell completions enabled, `mise run dev:launch <Tab>` offers the demo names, `dev:shot`, `dev:tree`, and `dev:check` offer them too and then the sizes, `dev:replay` offers them after `--app`, and `dev:run` offers `.scn` files and directories. Completion never builds: `scripts/dev-app-names.sh` asks the `Examples/.build/debug/tessera` that an earlier `dev:*` run built, and offers nothing before there is one. Run `mise run dev:apps` once after a fresh checkout, or after registering a demo. To complete `tessera` itself in your shell, see the `tessera` skill.

## The loop

The `tessera` skill's loop, through `mise`: `dev:launch NAME` or `dev:shot NAME mobile` to see the demo; `dev:run Examples/Scenarios/NAME-looks.scn` to read the report; `dev:tree NAME mobile` and a `dump` statement for the nodes and the projection; `dev:run … --trace DIR` for why a step redrew; `dev:check NAME` for the broken invariant. Step 6 is to fix the library, never the demo, and rerun. `dev:run Examples/Scenarios/NAME-looks.scn --trace /tmp/traces` writes `/tmp/traces/Examples/Scenarios/NAME-looks.trace.jsonl`, and a live trace is `TESSERA_TRACE=/tmp/live.jsonl mise run dev:launch NAME`, which `dev:replay /tmp/live.jsonl --app NAME` runs again headless.

## Run a demo

`mise run dev:launch counter` opens the counter in your terminal. The demos quit on `q`, declared with `keyBinding` or matched by `isQuitKey` in `Examples/Sources/DemoSupport`, and on Ctrl-C. An agent without a terminal uses the pty recipe from the `tessera` skill with `mise run dev:launch counter` in place of `swift run tessera launch counter`; `mise run dev:shot` or a scenario is the cheaper way to read a screen.

## Browse and approve demos

`mise run dev:demos` opens the app `demos`, which lists every hand-written demo with what it shows and whether it has been looked at: new, changed, seen, or approved. A demo is changed when the files its `sources` name read differently than when it was last marked; a change in the library, or in code every demo shares, is not seen. Enter or a press opens the selected demo, `n` the next one waiting, `a` approves it and takes the approval back, and `[` and `]` switch between all, to look at, and approved. Marks are saved at once to `~/.local/state/tessera/demo-review.json` (or the file `TESSERA_DEMO_REVIEW` names).

In Rex the demo opens in a pane to the right, through `scripts/demo-launch.sh`, and the pane of the demo opened before it is closed. Elsewhere the screen names the command to type. The app opens nothing without `TESSERA_DEMO_LAUNCHER`, which only the task sets, so `dev:launch demos`, the tests, and the checks start no process. Under the task, anything that presses keys for you opens real panes.

## Pick between two looks

When a design page leaves a look undecided and the owner will see it, put it to him in the `looks` program instead of describing the options: each open look is drawn twice by the kind itself, `A · as drawn` over `B · alternative`, on the same data, and his picks are saved to `~/.local/state/tessera/looks-picks.json` (or the file `TESSERA_LOOKS_PICKS` names) as he goes. `mise run dev:launch looks` runs it. [Choosing between looks](../../../docs/guides/choosing-between-looks.md) says when to use it, how to add a question, and how to apply the picks. The program's own tests and `looks-*` scenarios turn `LooksTestPages`, so adding or settling a look changes none of them.

## Replay a recording

The replay bench shows what a program said to a terminal as the kind views of Tessera. `TESSERA_RECORDINGS=DIR` names a folder of `.jsonl` recordings, and `Demos.registry()` registers each one that has a step as the app `replay/NAME`, at the width of the terminal it was recorded against and the height its last shown surface measures to at that width. Every `dev:*` task that takes an app name then takes it: `TESSERA_RECORDINGS=.build/tern-recordings mise run dev:shot replay/tessera-kinds-text`, `dev:tree`, `dev:check`, and `dev:apps` to list them. A folder or recording that cannot be read is named on standard error and nothing is registered; with the variable unset the registry holds the demos alone. `mise run tern:record` writes the folder to start from. A node of a kind Tessera leaves out draws as a dashed box headed by its wire name; `TESSERA_RECORDINGS=DIR swift test --package-path Examples --filter RecordingFolderTests` checks that nothing else does, that no message breaks an invariant rule, and that every prop left untaken is pinned with a reason. The code is `Examples/Sources/ReplayBench` (reading a recording, decoding its nodes) and `Examples/Sources/DemoSupport/ReplayApp.swift`; it is not the trace `dev:replay` runs again, which is a `tessera` trace of a session. [Developer tooling](../../../docs/architecture/developer-tooling.md) lists it among the tools. `TESSERA_RECORDINGS=DIR swift test --package-path Examples --filter RecordingFolderTests` replays every recording in the folder; with the variable unset, as in the gate, the suite does not run. Recordings from outside the repository are not part of the gate, since CI has no copy of them; check them by hand. The folder test checks every message of a recording and fails on an error rule or a fallback box; warnings do not fail it, since they judge the recorded program's own choices. A message that draws more rows than that is cut off at the bottom, not squeezed.

## The scenario corpus

`Examples/Scenarios` holds Tessera's scenarios, `NAME.scn` with its goldens (`NAME.txt` and `NAME.grid.txt` for each `shot`) in `NAME/` beside it. A demo has one scenario per behavior, `NAME-BEHAVIOR.scn` (`split-keys.scn`), and `NAME-looks.scn`, which takes a `shot` and runs the checks at each size the demo must hold at. `mise run dev:run Examples/Scenarios --repeat 2 --pretty` runs all of it twice, as CI does on macOS, Linux, and Windows, and `ScenarioCorpusTests` in `Examples/Tests/DemoSupportTests` runs a few of the same files through `ScenarioRunner`. `Examples/Scenarios/README.md` is the grammar's source; the `tessera` skill carries the part an app author needs, so a change to the grammar updates both. A new `shot` needs one run with `--record`, and the goldens it writes are reviewed and committed with the scenario. Assert the numbers the catalog doc gives (its sizing tables and allocation fixtures), not the numbers you saw. The corpus is the examples to copy: `counter-basics.scn` drives input, `expect screen`, and a `shot`.

## Snapshot-test a demo

A demo's snapshot test is a few lines in `Examples/Tests/DemoSupportTests`, run by `swift test --package-path Examples`:

```swift
@Test @MainActor
func `the counter counts`() async throws {
  try await Demos.registry().withHeadlessHost("counter", at: .mobile) { host in
    try await host.send(.key(Key(code: .character("+"))))
    #expect(host.screenRows[2].hasSuffix("1"))
  }
}
```

`withHeadlessHost` opens a terminal session over a headless device, steps the demo through the same driver as `launch`, and feeds every frame to one Ghostty virtual terminal, so `host.screenRows` is the screen a terminal would show. `host.projection` is the projection and `host.records` the trace. `@testable import TesseraHarness` reaches them; they are not API for app authors, who run their scenarios through the public `ScenarioRunner`. The viewport names are the ones the `tessera` skill lists.

## Add a demo

A demo is one screen that shows a view at its best. [Demos are showcases](../tui-design/tessera.md#demos-are-showcases) in the `tui-design` skill says what it holds, how its keys work, and at which sizes it must hold. Sketch a demo with that skill before writing it, and review the built demo with it; the same goes for a change to a demo's screen.

1. Write a `final class` conforming to `Demo` in `Examples/Sources/DemoSupport`: a kebab-case `name`, a `summary` of at most 37 characters, the `views` it is about, the `sources` it is written in (paths from `Examples/Sources`), a `minimum` size, `viewports`, and `fixtures` (empty when there are none). None has a default. Name the class so it does not shadow a library view (`TextDemo`, not `Text`).
2. Quit on `q`: declare it with `keyBinding("q", label: "quit")` so the legend lists it, or match it with `isQuitKey` in `apply(_:)`, and report it through `isFinished`.
3. Add it to `Demos.handMade`, which `Demos.registry()` registers and the `demos` app lists.
4. Add its scenarios to `Examples/Scenarios` and a snapshot test beside the others: one scenario for each behavior, named `NAME-BEHAVIOR.scn`, and a `NAME-looks.scn` with a `shot` of each style and of the smallest size. End each with `check`, and `check` the demo at 40x12, 40x20, 80x24, and 100x14.

A root built by a `@ViewBuilder` body is clean after a step that changes nothing, so a demo's draw count shows whether its state changed: an idle step reports `drew: false`.

`IdleTests` in `Examples/Tests/DemoSupportTests` leaves every registered demo alone at its narrowest viewport, the last it lists, and watches a second of its own time at the start and a second after a minute. It fails when more than one wake-up in either second changes no cell; waste that begins only after input is not seen. When it names your demo, ask for a beat only when the picture changes: beat at the pace of what is shown, end the schedule with `until:`, or use `.none` while nothing is due.

## Rules

- A demo names in `views` only the views it is about, by Swift type name, and `docs/design/coverage.md` shows the views no demo names, so render it again with `python3 scripts/view_coverage.py` after adding or renaming a demo or changing its `views`.
- When a demo shows a library defect, fix the library and add a regression test. Never bend the demo to hide it, and never loosen a scenario until it passes. Keep counts of kinds, states, and fallbacks in tests and generated pages, not in prose, where they go stale. Never record a golden to make a failing run pass: record only after reviewing that the new output is what was intended.
- A failing check rule is the library's finding: fix the library and add a regression test. Some rules fire by contract: a fixed `frame(width:)` wider than its parent offered. A scenario that shows that on purpose names the rules that must hold, such as `check no-dirty-after-pass siblings-disjoint requirements-aggregate`.
- A name registered twice fails every command that reads the registry. Never rely on the later registration winning.
- `--record` writes goldens from what the demo does now; it is for a new `shot` and a reviewed, intended change, never for a failing run you do not understand.
- The projection, the tree text, the trace, and the `expect cost` counts are free to change between releases; the scenario grammar, the rule ids, the exit codes, the report's fields, and the two golden formats are not.
