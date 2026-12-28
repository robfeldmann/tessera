---
type: research
observed: 2026-12-18
status: resolved
description: Nine techniques of Rattle's skill page for an agent checking its own work, each checked against the harness, the two skills, and the developer tooling page; Tessera has one, has four in part, and lacks four.
---

# Checking one's own work: Rattle's skill page against Tessera

## Question

[Rattle's skill page](https://github.com/anthropics/rattle/blob/main/skills/rattle/SKILL.md) teaches an agent to write and prove programs in one language. Which of its techniques are general to an agent checking its own work, where does Tessera stand on each, and which should Tessera adopt? Tessera here is the harness in `Sources/TesseraHarness`, the skills `.agents/skills/tessera/SKILL.md` and `.agents/skills/tessera-contributing/SKILL.md`, and [Developer tooling](../architecture/developer-tooling.md).

## Findings

Every command below ran at commit `9c78e075` with the `tessera` of the Examples package (`Examples/.build/debug/tessera`), headless, against scratch scenario files kept outside the repository. Quoted output is the `--pretty` form; an identity path is cut to `…`, and so is a long list. "Code only" marks a claim that was read and not run. `SKILL` is the `tessera` skill and `CONTRIB` the `tessera-contributing` skill. A path that starts `Scenarios/`, and a bare `HarnessCLI.swift`, `ApplicationRegistry.swift`, or `LiveHost.swift`, is under `Sources/TesseraHarness`; one that starts `Data/`, `Lists/`, or `Shared/` is under `Sources/TesseraWidgets`.

### The techniques

The page is mostly a manual for proofs in one language. Nine of its techniques do not depend on that language.

|     | Technique                                        | Rattle's words                                                                                                                                                                                |
| --- | ------------------------------------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| a   | Errors name what exists and give text to paste   | "The output names each open goal, the facts that it may use, and the text to paste. Never guess a name: copy it."                                                                             |
| b   | A deliberately wrong name lists the valid ones   | "A wrong field, such as `known.zzz`, lists them all." "`record { zzz = tt }` lists a record's fields, and importing `f-zzz` lists names that begin alike."                                    |
| c   | The fast loop gives no verdict; one command does | "You are done when `bazel build` exits with 0. `.dev` gives no verdict".                                                                                                                      |
| d   | A table from the task to the example to copy     | The "What to copy" table, from "Claims about standard input and output" to "Existing Rust code", each with the folder to start from.                                                          |
| e   | How to read a failure                            | "Real values mean a bug or a weak invariant, and impossible ones mean that a fact is missing." "If `grind` stops at its own limit, that says nothing of the goal."                            |
| f   | Break it on purpose                              | "A contract can be too weak and still prove. Cover each case of the result and the new state, then break the body on purpose and check that the build refuses it."                            |
| g   | Never get a pass by weakening the check          | "Never get a pass by weakening a contract, strengthening a `requires`, or adding `proved = False`, `unproved` or `axioms`", and "If a claim can't be proved, say which goal is open and why." |
| h   | Habits from the familiar framework that fail     | The list "Rust habits that fail", seven habits that compile and then go wrong.                                                                                                                |
| i   | What a pass claims and what it does not          | "What a verdict claims, and contracts that mislead", a pointer to a threat model.                                                                                                             |

### Standing

|     | Technique                     | Standing | In short                                                                                                                                                                                                  |
| --- | ----------------------------- | -------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| a   | Errors name what exists       | partly   | Every word of the grammar, every app, state key, wireframe, and cost counter is listed on a miss. A wrong `role=` or `label=` lists 57 type names and no role or label; a wrong event name lists nothing. |
| b   | A wrong name as discovery     | partly   | It works wherever (a) holds. The skill states the property and never tells an agent to use it; roles, labels, and events cannot be found that way.                                                        |
| c   | One command gives the verdict | partly   | `AGENTS.md` says focused checks are not a pass, and its gate leaves out the scenario corpus. The `tessera` skill never says what done is, and a `--record` run prints `PASS`.                             |
| d   | Task to example table         | lacks    | One sentence in `CONTRIB` names one scenario. The corpus holds 229.                                                                                                                                       |
| e   | How to read a failure         | partly   | The skill maps a failure's `verb` to its kind. Eight exit 1 messages that mean the scenario is wrong carry the same verb as an app defect.                                                                |
| f   | Break it on purpose           | lacks    | No rule and no tool. The nearest sentence asks for an `expect` that only the click makes true.                                                                                                            |
| g   | Never weaken the check        | has it   | Five sentences in `SKILL`, two in `CONTRIB`, two principles in the design.                                                                                                                                |
| h   | Habits that fail              | lacks    | No list. Three habits are scattered through the skills; five more were verified here.                                                                                                                     |
| i   | What a pass does not claim    | lacks    | The skill says a check renders what a terminal shows. No page says what a pass leaves unshown.                                                                                                            |

### a. Errors name what exists and give text to paste

A statement the parser refuses exits 2 and lists the accepted words. Each row ran.

| Wrong input                     | Message                                                                                                                                               | Source                               |
| ------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------ |
| `assert text "x"`               | ``unknown statement `assert`; accepted: app, size, term, resize, key, …, expect state, expect mouse-tracking`` (all 28)                               | `Scenarios/ScenarioParser.swift:407` |
| `expect txt "x"`                | ``unknown expectation `txt`; accepted: text, screen, node, focused, cost, cell, wireframe, hit, state, mouse-tracking``                               | `Scenarios/ScenarioParser.swift:475` |
| `key Esc`, `key enter`          | ``unknown key `Esc`; accepted: ArrowDown, …, Escape, …, F12, a single character; modifiers: Alt, Control, Ctrl, Meta, Shift, Super joined with `+` `` | `Scenarios/KeyName.swift:69`         |
| `app deploy-dashbord`           | ``unknown app `deploy-dashbord`; accepted: counter, counter-high, deploy-dashboard, …`` (every registered app)                                        | `Scenarios/ScenarioParser.swift:212` |
| `tessera shot counters`         | the same list, as text or as the `message` of the JSON object                                                                                         | `ApplicationRegistry.swift:88`       |
| `tessera rn Examples/Scenarios` | ``unknown command `rn`; accepted: apps, launch, run, shot, tree, hit, check, coverage, replay, conform, help``                                        | `HarnessCLI.swift:232`               |
| `click rol=tree`                | ``unknown locator key `rol`; accepted: type, layout, role, label, id, text, focused, focusable, nth``                                                 | `Scenarios/Locator.swift:86`         |
| `check no-such-rule`            | ``unknown check rule `no-such-rule`; accepted: no-dirty-after-pass, …, unique-collection-ids`` (all eleven)                                           | `Scenarios/ScenarioParser.swift:768` |
| `term colours=true`             | ``unknown term option `colours`; accepted keys: colors, glyphs, theme``                                                                               | `Scenarios/ScenarioParser.swift:277` |
| `expect cost bodys<=5`          | ``unknown cost counter `bodys`; accepted: bodies, bytes, measures, placements, renders``                                                              | `Scenarios/ScenarioParser.swift:747` |
| `expect cell 0,0 fg=primry`     | ``unknown role `primry`; accepted: accent, border, contrast, …``                                                                                      | `Scenarios/CellStyleSpec.swift:39`   |
| `click mid 1,1`                 | ``locator term `mid` is not key=value; accepted keys: type, layout, …`` (the locator keys, not the three buttons)                                     | `Scenarios/Locator.swift:54`         |

A statement that parses and names something the app does not have exits 1. Four kinds of miss print the names that exist, as text that can be pasted into the statement:

```text
  line 5: expect state role=tree cursr "checkout-7d9f-8mzp"
    `root/…/index(0)` holds no state `cursr`
    expected: cursr="checkout-7d9f-8mzp"
    actual:   {cursor="checkout-7d9f-8mzp", open=["node-a1", "node-b1", "zone-a", "zone-b"]}
```

```text
  line 4: expect wireframe docs/design/kinds/list.md default-81
    `docs/design/kinds/list.md` has no wireframe `default-81`; it has default-80, default-40, default-ascii-40, default-step-1-80, …
```

```text
  line 4: expect cost bytes<=1
    step 1 (key +) took 18 bytes, above the bound 1
    expected: bytes<=1
    actual:   bodies=0 bytes=18 measures=50 placements=10 renders=6
```

```text
  line 4: expect cell 0,0 fg=accent bold
    cell 0,0 (`C`): the cell is `default`, missing `fg=accent`, `bold`
```

They come from `Scenarios/ScenarioPlayer.swift:661` (the state a node holds), `Scenarios/Wireframe.swift:71` (a page's fences), and `Scenarios/ScenarioPlayer.swift:797` (every count of the step).

A locator that matches nothing is the exception, and it is the miss a scenario for a control makes most, since "Scenarios for controls use `role=` and `label=`, never coordinates" (`docs/architecture/developer-tooling.md:139`). On the deploy dashboard's Pods tab a wrong label, a wrong role, and a wrong button label print the same list:

```text
  line 5: click role=treeRow label="checkout-nope"
    locator `role=treeRow label="checkout-nope"` matches no node, so there is nothing to press
    actual:   (no node; types: KeyBindingView, _KindFrame, _CommonPropsModifier, Col, TupleView, KindStack, …, ViewThatFits, Spacer; layouts: _LineLayout, _PaddingLayout, DashboardAside, …, _FrameLayout)
```

The list holds 57 type names and 12 layout names, and neither a role nor a label. `click role=treeRows label="checkout-6c1e-r5tw"`, `click role=button label=Restrt`, `expect node id=nope frame 0,0,1x1`, and `expect node type=Txt frame 0,0,1x1` print it too, and `focus role=trees` prints it followed by the focus order. Seven sites build it from two helpers that read only `type` and `layout`: `Scenarios/ScenarioPlayer.swift:530`, `:594`, `:654`, `:730`, `:772` and `Scenarios/ScenarioPlayer+Pointer.swift:146`, `:240`, over `distinctTypes` (`ScenarioPlayer.swift:823`) and `layoutsSuffix` (`:833`). The projection of that screen held what the failing locators needed: a `dump` step of the same state lists the part roles `crumb`, `menuTitle`, `tab`, `treeFold`, and `treeRow`, twelve `treeRow` labels (`checkout-7d9f-8mzp` and `checkout-6c1e-r5tw` among them), and the button labels `Refresh` and `Restart`. `SKILL:212` promises "A selector that matches nothing, or several without `nth`, is a failure that names what is present"; for a role or a label what it names is types.

A wrong event name lists nothing, at `Scenarios/ScenarioPlayer.swift:236`:

```text
  line 3: event role=list nth=0 choose f4
    `root/…/index(0)` (role list) did not take the event `choose` with value "f4"
    actual:   (ignored)
```

A described view declares no list of the events it takes (`Sources/TesseraCore/Description/ViewDescription.swift:130`, code only); the one place an event's name can be read is a declared key, whose `KeyDeclaration` carries its `event` (`Sources/TesseraCore/Input/KeyDeclaration.swift:59`, code only).

Where a role and a label can be read today:

- `dump`, a scenario statement, holds `role` and `label` for every node and part. Run on the counter, it gave `col`, `text` with `Counter`, `rule`, `row`, and `spacer`.
- `tessera coverage kinds/list/default --pretty` prints a locator and its `key` statements for each focusable view, ready to paste: `role=list nth=0  key Tab` and `role=list nth=1  key Shift+Tab`.
- `tessera hit kinds/list/default 3,1 80x6 --pretty` ends its `reaches:` line with `(Item, role item) label "fix-login"`.
- `tessera tree` prints a node's type and not its role: no line of `tessera tree kinds/list/default 80x6 --pretty` holds `role=`. A part's line shows its role inside its path and then its label: `…/index(0)#tab(0) part frame=0,4,12x1 label="Deploys 48"` (`treeLine`, `Scenarios/ScenarioPlayer.swift:854`).

The identity path a message quotes is long enough to bury the rest. `expect state role=button label=Restart cursor 1` printed a message of 976 characters, `expect focused role=button label=Restart` a message of 1,002 and an `actual` of 929, and the ambiguous `click role=treeRow` an `actual` of 5,508, twelve paths. Principle 5 of the design asks that a field "lets an agent find and fix a problem in fewer turns with less context" (`docs/architecture/developer-tooling.md:24`).

### b. A deliberately wrong name lists the valid ones

The evidence is that of (a). A wrong word discovers the statements, the expectations, the key names, the apps, the commands, the locator keys, the check rules, the `term` options, the cost counters, the style roles, a node's state keys, and a page's wireframes. It does not discover a role, a label, an id, or an event name.

The skill states the property and does not teach it as a method. `SKILL:120` says an exit 2 message "lists the accepted commands or app names, or the command's usage", `SKILL:161` that an unknown app "lists the registered names", `SKILL:198` that `expect state` fails with "the state it does hold when it has not `KEY`", and `SKILL:216` that statements outside the table are "parse errors (exit 2) that name what is accepted". No sentence tells an agent to write a wrong name to see the right ones. The skill's method of discovery is a command: `tessera apps`, `tessera tree`, `tessera coverage`, and `dump`.

### c. The fast loop gives no verdict; one command does

The `tessera` skill gives the exit codes (`SKILL:120`) and never says which command and which exit code mean done. "The loop" (`SKILL:148` to `SKILL:157`) opens "When an app looks wrong" and is a loop for finding a cause. The steps of "Write a scenario" (`SKILL:218` to `SKILL:221`) end at reviewing a recorded golden. Nothing says that `shot`, `tree`, `hit`, and a run of one file show a state and judge nothing else.

A `--record` run is a pass that compared nothing for the shots it wrote. A scenario of `app counter`, `size mobile`, `shot nope`, with no golden, exits 1 without `--record` and 0 with it:

```text
PASS /tmp/verify-research/36-shot-missing.scn
  recorded /tmp/verify-research/36-shot-missing/nope.txt (created)
  recorded /tmp/verify-research/36-shot-missing/nope.grid.txt (created)
1 scenario, 1 passed, 0 failed
```

A failed `expect` in the same run still fails it: with `expect text 0 "Nope"` before the `shot`, the `--record` run printed `FAIL` and exited 1.

For a contributor `AGENTS.md:20` has the rule: "never hand off or commit on the strength of focused checks alone", followed by the gate. The gate's test step is `mise run core:test`, which is `swift test` of the root package (`mise-tasks/core/test:6`); it runs neither the Examples tests nor the scenario corpus. `mise run ci:build-test` runs both (`mise-tasks/ci/build-test:8` and `:9`), and no line of `AGENTS.md`, either skill, or the developer tooling page names it. `CONTRIB:50` says `mise run dev:run Examples/Scenarios --pretty` "runs all of it, as CI does" and does not call it the verdict. The plan log shows what leads do in practice: each landing of `docs/plans/kind-layer.md:480` to `:503` records "the gate with `ci:build-test`".

### d. A table from the task to the example to copy

The `tessera` skill has one worked scenario, the counter's, inline (`SKILL:165`). `CONTRIB:50` has one sentence: "The corpus is the examples to copy: `counter-basics.scn` drives input, `expect screen`, and a `shot`." Neither maps a kind of screen or a kind of check to the demo and scenario to start from.

The corpus has the material. `Examples/Scenarios` holds 229 scenarios, 126 of them `kind-*`, and a search of them by statement gives the start of a table. Each file below exists and uses the statement named.

| Task                                                | Start from                                    |
| --------------------------------------------------- | --------------------------------------------- |
| Check a kind's node frames, and bound a step's cost | `foreach-desktop.scn`, `flex-desktop.scn`     |
| Click a part of a kind by role and label            | `dashboard-pods.scn`, `dashboard-pointer.scn` |
| Drive by keys, and assert focus and a kind's state  | `dashboard-keys.scn`, `dashboard-focus.scn`   |
| Pin a design page's wireframe                       | `kind-table-pods.scn`                         |
| Read what a press at a cell reaches                 | `locator-table.scn`, `locator-tabs.scn`       |
| Resize                                              | `dashboard-resize.scn`                        |
| Run with ASCII glyphs                               | `dashboard-ascii.scn`                         |
| Run with no colour                                  | `dashboard-no-color.scn`                      |
| Send a described event to a kind                    | `kind-list-keys-and-clicks.scn`               |
| Assert a cell's style role                          | `dashboard-pod-dots.scn`                      |
| Turn the wheel, and assert mouse tracking           | `dashboard-wheel.scn`                         |
| Type, paste, send raw bytes, and compare a screen   | `counter-basics.scn`                          |

No scenario of the corpus uses `drag`, `focus`, or `dump`, so those three statements have no example to copy.

### e. How to read a failure

The skill reads a failure by its `verb`. `SKILL:242`: "A statement's own verb (`expect text`, `expect screen`, `expect node`, `expect cost`, `check`, `shot`) means the app did not do what the scenario said", and `parse` "means the scenario file is wrong at that line". `SKILL:262` adds that a failing rule "is a finding about your app, or about Tessera when the node it names is a Tessera view", `SKILL:157` that the fix is to the app or a report of a Tessera bug, and `CONTRIB:34` that for a contributor the fix is to the library.

That reading puts every exit 1 failure on the app. Eight messages that ran here most often mean the scenario is wrong, and each carries its statement's verb and exits 1:

| Message                                                                                   | What it usually means                                           | Source                             |
| ----------------------------------------------------------------------------------------- | --------------------------------------------------------------- | ---------------------------------- |
| ``locator `…` matches no node``                                                           | a misspelt role or label, or a state the scenario did not reach | `ScenarioPlayer.swift:729`         |
| ``locator `…` matches 12 nodes; add nth=``                                                | the locator is too wide                                         | `ScenarioPlayer+Pointer.swift:139` |
| ``holds no state `cursr` ``                                                               | a misspelt state key                                            | `ScenarioPlayer.swift:661`         |
| `(Button) is not focusable: it takes no focus and Tab does not reach it`                  | the scenario asks for focus on a kind that takes none           | `ScenarioPlayer.swift:582`         |
| ``did not take the event `choose` ``                                                      | a wrong event name                                              | `ScenarioPlayer.swift:236`         |
| ``shot `nope` has no golden at `…`; run with --record to create it, and review the file`` | a new shot                                                      | `Goldens.swift:112`                |
| ``the application finished at line 3 (`key q`), and in a terminal nothing after it runs`` | statements written after the one that quits                     | `ScenarioPlayer.swift:181`         |
| ``no design page `docs/design/kinds/lst.md` found from the working directory up``         | a wrong path                                                    | `Wireframe.swift:150`              |

Each of them can also be an app defect: a button whose label changed matches no node. No guidance says how to tell the two apart, which Rattle does in one sentence per case.

### f. Break it on purpose

No rule asks for it. A search of both skills, `AGENTS.md`, `docs/architecture`, `docs/guides`, and `Examples/Scenarios/README.md` for "mutation", "on purpose", "fail first", "fails without the fix", and "revert the fix" found nothing. The nearest sentences ask for a strong check and not for a trial of it:

- `SKILL:214`: "The scenario step after a `click` on a part should be an `expect` that only that click makes true."
- `SKILL:223`: "Assert the numbers your design gives, not the numbers you saw."
- `SKILL:246`: a `check` "never passes by checking nothing, because every `check` names the rules it ran."

No tool supports it. The grammar has no statement that must fail (the statements `tessera` lists in (a), and the table of forms not yet expressible at `Examples/Scenarios/README.md:248`), and `run` takes `--record`, `--repeat N`, `--timing`, `--trace DIR`, and `--svg DIR` (`SKILL:107`). The repository does keep one check of this kind for the compiler: `scripts/check-isolation-fixtures.sh:4` typechecks fixtures that "must fail with its expected diagnostic", each with "a positive control" that must compile (code only).

The cheapest form needs no harness work. A scenario is a file given by path with its goldens beside it, so the scenario of a fix can be run by the `tessera` built from the commit before the fix, and must exit 1 there.

### g. Never get a pass by weakening the check

Tessera has the rule, in the terms of its own checks:

- `SKILL:157`: "Never `--record` to make a failing run pass."
- `SKILL:216`: "Do not work around one with a different statement."
- `SKILL:231`: "Never use `--record` to make a failing run pass, and never edit a golden by hand to match a run."
- `SKILL:295`: `--record` "is for a new `shot` and a reviewed, intended change, never for a failing run you do not understand."
- `SKILL:296`: "Never loosen a scenario until it passes."
- `CONTRIB:81`: "Never bend the demo to hide it, and never loosen a scenario until it passes."
- `docs/architecture/developer-tooling.md:25` and `:26`: "drift fails unless `--record` is passed", and "a demo is never bent to make a run pass".

What Rattle adds is the list of the moves. The skill itself grants three looser forms and does not say when each is a loosening: naming rules after `check` for content clipped on purpose (`SKILL:262`), `expect text` without a row (`SKILL:190`), and a loose `expect cost` bound (`SKILL:264`).

### h. Habits from the familiar framework that fail

The `tessera` skill has no list of SwiftUI habits; the word SwiftUI is in neither skill. Three habits are stated where their subject is: the harness has no quit key (`SKILL:13`), a body of several views with no container is placed on one frame (`SKILL:262`), and `Text` does not wrap (`CONTRIB:82`). `docs/spec/phase-4/what-tessera-keeps-from-swiftui.md:17` is a table of concepts kept and rejected, not of habits.

Five candidates from recent work hold:

| Habit                                              | What happens                                                                                                                      | Evidence                                                                                                                                                                                                                                                                                                                                                                                   |
| -------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Tint an icon with `Icon(x).tone(t)`                | It compiles, and the icon is drawn in the text colour.                                                                            | Ran: on `status-page` at 60x44 under `theme=probe`, `expect cell 14,30 fg=success` fails with ``cell 14,30 (`✔`): the cell is `default` ``, and the badge of the same row is `fg=contrast bg=success bold`. `Data/Icon.swift:23` reads only the charset; `Shared/CommonProps.swift:350` puts `tone` on every view; the call is `Examples/Sources/DemoSupport/StatusPageContent.swift:151`. |
| Expect a first responder                           | Nothing has focus at launch, and the first Tab focuses the first view.                                                            | Ran: `expect focused none` passes as the first statement on `deploy-dashboard`. Pinned by `Examples/Scenarios/dashboard-keys.scn:14`; decided at `docs/plans/kind-layer.md:470`.                                                                                                                                                                                                           |
| Change the model and expect a redraw               | A host draws after an input event and observes no model.                                                                          | Code only: the live loop steps on `session.nextTimedEvent()` alone (`LiveHost.swift:67`), and "observation lives on the model, not on the host" (`Sources/TesseraRuntime/Application.swift:39`).                                                                                                                                                                                           |
| Tab to a button                                    | A button takes no focus, and its key is on offer from anywhere.                                                                   | Ran: `focus role=button label=Restart` fails with `(Button) is not focusable: it takes no focus and Tab does not reach it`. `docs/design/kinds/button.md:72`.                                                                                                                                                                                                                              |
| Move a table's or a tree's cursor with `j` and `k` | A list, a table and a tree bind the arrows and `j` and `k` too (`g` and `G` go where Home and End go); a menu binds none of them. | Ran before the table and the tree took the letters: on `deploy-dashboard` the tree's `cursor` is unchanged after `key j` and moves after `key ArrowDown`, and so does the table's (`v2.14.0`, then `v2.13.2`). `Data/TableState.swift:366`, `Data/Tree.swift:80`, `Lists/List.swift:158` to `:177`, through `Shared/RowKeys.swift`.                                                        |

The library itself writes the first habit three times, at `Sources/TesseraWidgets/Layout/Rule.swift:109`, `:142`, and `:199`; [the plan for the public views](../plans/public-views.md) leaves the choice between an icon that takes a tone and a modifier refused on kinds that have none to the owner.

### i. What a pass claims and what it does not

No page says what a passing scenario or a passing `tessera check` leaves unshown. The skill claims the opposite in its first paragraph: the harness runs an app "live in a terminal and headlessly in tests and scenarios, through one driver, so what a check renders is what a terminal shows" (`SKILL:9`). The limits are stated only where each mechanism is described:

- **Environment.** The `term` header "names the terminal the app runs on, not the machine running the scenario" (`docs/architecture/developer-tooling.md:128`), and its keys are `colors`, `glyphs`, and `theme` (`Scenarios/ScenarioParser.swift:277`). `Examples/Scenarios/dashboard-no-color.scn:8` forces `colors=none`, which its comment at `:2` calls "the state `NO_COLOR=1` leaves a session in"; the reading of the variable itself (`Sources/TesseraTerminal/TerminalApplicationConfiguration.swift:412`) is not reached by a scenario [INFERENCE from the three keys].
- **The emulator.** Every frame goes to one Ghostty virtual terminal (`docs/architecture/developer-tooling.md:95`), and the harness answers colour queries itself, "so a golden does not depend on any real terminal's palette" (`Examples/Scenarios/README.md:189`). What another emulator draws from the same bytes is not shown [INFERENCE].
- **The live input path.** The live host draws one frame for an event and every event queued behind it (`LiveHost.swift:36`, code only), which a scenario, one statement a step, does not do. A pty, a slow link, and SSH are reached only by the pty recipe of `SKILL:139`.
- **Time.** "No step sleeps" (`docs/architecture/developer-tooling.md:23`), and `wait` and `settle` are refused until the schedulable clock exists (`Examples/Scenarios/README.md:254`), so nothing that depends on time passing is checked.
- **A phone.** `mobile` is a width of 40 columns (`SKILL:14`) and nothing else of a phone [INFERENCE].

## Conclusion

Tessera has one of the nine techniques (g), has four in part (a, b, c, e), and lacks four (d, f, h, i). The harness already does the hard half of the first two: twelve kinds of wrong name answer with the right ones. The gaps are one harness message, one process rule, and documentation.

Recommendations, by value for cost. Each is a proposal; nothing was built.

| Rank | Recommendation                                            | Kind          | Serves |
| ---- | --------------------------------------------------------- | ------------- | ------ |
| 1    | Say what done is, and what gives no verdict               | documentation | c      |
| 2    | A locator that matches nothing lists the roles and labels | harness       | a, b   |
| 3    | Break it on purpose                                       | process rule  | f      |
| 4    | A list of SwiftUI habits that fail                        | documentation | h      |
| 5    | A table of exit 1 messages and what each means            | documentation | e      |
| 6    | A table from the task to the scenario to copy             | documentation | d      |
| 7    | A section on what a pass does not show                    | documentation | i      |
| 8    | Three smaller messages                                    | harness       | a, c   |
| 9    | Name the looser forms of a check                          | documentation | g      |

1. **Say what done is.** In the `tessera` skill, after the steps of "Write a scenario": done is `swift run tessera run Scenarios` exiting 0, run without `--record` and after the last edit; `shot`, `tree`, `hit`, `coverage`, and a run of one file show a state and give no verdict on the app; a `--record` run prints `PASS` for a shot it has just written. In `tessera-contributing`: the verdict on the corpus is `mise run ci:build-test`. Whether the gate of `AGENTS.md:20` should run the Examples tests and the corpus, which it does not, is a call on the gate's time (owner to weigh); the task's time was not measured here.

2. **A locator miss lists roles and labels.** In `Scenarios/ScenarioPlayer.swift`, replace `distinctTypes` and `layoutsSuffix` at the seven sites with one function of the locator and the projection that answers in the locator's own keys: drop the locator's keys from the last to the first until something matches, then list the distinct values of the dropped key among those matches, capped with a count. The two messages of (a) would read as below, with the labels and the 55 roles the `dump` of that screen holds; `SKILL:212` and the Locators section of `Examples/Scenarios/README.md:129` then say what the failure lists. The same change can put `role=` and `label=` on a described node's line of `tessera tree` (`treeLine`, `ScenarioPlayer.swift:854`); the tree's text is "free to change in any release" (`Examples/Scenarios/README.md:276`).

   ```text
     line 5: click role=treeRow label="checkout-nope"
       locator `role=treeRow label="checkout-nope"` matches no node: 12 nodes have role=treeRow, none with this label
       actual:   (labels of role=treeRow: "eu-west-1a", "node-a1", "checkout-7d9f-2kq4", "checkout-7d9f-8mzp", "checkout-6c1e-r5tw", …)
   ```

   ```text
     line 5: click role=treeRows label="checkout-6c1e-r5tw"
       locator `role=treeRows label="checkout-6c1e-r5tw"` matches no node: no node has the role `treeRows`
       actual:   (55 roles: background, badge, borderRing, box, …, tabs, tabsLeaf, text, textLeaf, tree, treeFold, treeRow, viewThatFits, zStack)
   ```

3. **Break it on purpose.** A rule in both skills, as the last step of writing a scenario: break the behaviour the scenario pins, run it, and read exit 1 with the failure at the `expect` written for that behaviour; then restore the app. A scenario that still passes pins something else. For a fix in this repository the break is the code before the fix: build `tessera` in a checkout of the parent commit (`ovnfs new --rev`) and give it the new scenario by path [INFERENCE: not run]. A reviewer asks for the failing run. No harness work is needed; if the rule turns out to be skipped, the smallest tool is a `mise` task that does those two steps and fails when the scenario passes.

4. **A list of habits.** A section "SwiftUI habits that fail" in the `tessera` skill holding the five rows of (h) and the three the skills already state. The first row waits on the owner's call at [the plan for the public views](../plans/public-views.md): if the modifier comes to be refused on kinds without a tone, the row goes.

5. **A table of messages.** In "Read a run" of the `tessera` skill, the table of (e) with a third column, what to check before changing the app: picture the state with `shot` at that step, read the names with `dump` or `coverage`, and change the scenario only when the picture shows what the design asks for.

6. **A table to copy from.** The table of (d) in `tessera-contributing`, beside the sentence at `CONTRIB:50`, and a scenario each for `drag`, `focus`, and `dump` when one is next written.

7. **What a pass does not show.** A section of [Developer tooling](../architecture/developer-tooling.md) holding the five limits of (i), each with the check that does cover it (the pty recipe, a real terminal, the Windows guest), and one sentence in the skill's first paragraph that points to it.

8. **Three smaller messages.** An ignored event lists the events of the node's declared keys (`ScenarioPlayer.swift:236`, from `KeyDeclaration.event`), which covers only the events a key sends. A `--record` run prints `RECORDED` where it prints `PASS` for a scenario whose shots it wrote, the exit code unchanged, since the exit codes are promised (owner to weigh). A message quotes an identity path once and by its last components.

9. **Name the looser forms.** One sentence in the skill's Rules: naming rules after `check`, dropping the row of an `expect text`, and raising an `expect cost` bound are loosening unless the design asks for them.

Not verified: the claim that a host does not observe a model and the isolation fixtures were read and not run; `mise run ci:build-test` and the whole corpus were not run; the pages Rattle's skill points to (its error reference and threat model) and the `windows-smoke-testing` skill were not read.
