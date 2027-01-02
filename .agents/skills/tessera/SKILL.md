---
name: tessera
description: Drive and check an app built on Tessera with the `tessera` command line. Use when writing a Tessera `Application`, registering it in an `ApplicationRegistry`, wiring the executable that calls `HarnessCLI.main(registry:)`, launching it, picturing its screen or node tree, writing or running a scenario with `tessera run`, running invariant checks, or reading what the harness reports about it: its failures, its checks, its cost, or its trace.
version: 0.3.0
---

# Tessera for app authors

`TesseraHarness` runs a Tessera app live in a terminal and headlessly in tests and scenarios, through one driver, so what a check renders is what a terminal shows. The `tessera` command line is how you and an agent reach it: you register your apps, wire one executable, and run commands against it. Use only the commands listed here.

## Wire the executable

1. Conform your app to `Application` where the type is declared: a `final class` with a `body`, an `apply(_:)` that receives each input event the views left unhandled (and every resize), and an `isFinished` that tells the harness to stop. The app decides which key quits. In a live session Ctrl-C ends the app too, unless a view takes the key (over selected text it copies); in a scenario it does not. `Tessera` does not re-export `Observation`, so a file with an `@Observable` model imports `Observation` beside `Tessera`.
2. Register it in an `ApplicationRegistry` under a kebab-case name, with its minimum size and the viewports it is checked at. A viewport is `.desktop` (80x24), `.mobile` (40 columns at the height the app's content needs), `.mobileScreen` (40x16), or `.custom(TerminalSize)`. There is no default viewport list. An app whose content grows to any height it is offered has no natural height, so `.mobile` fails and names `.mobileScreen`.
3. Build the registry in one function, so the executable and your tests register the same apps.
4. Make an executable whose body is `HarnessCLI.main(registry:)`, and name its product `tessera` so every command below runs as `swift run tessera COMMAND`.

```swift
// Package.swift
let package = Package(
  name: "MyApplication",
  platforms: [.macOS(.v26)],
  products: [.executable(name: "tessera", targets: ["MyAppDev"])],
  dependencies: [
    .package(url: "https://github.com/robfeldmann/tessera.git", branch: "main")
  ],
  targets: [
    .target(
      name: "MyApp",
      dependencies: [
        .product(name: "Tessera", package: "tessera"),
        .product(name: "TesseraHarness", package: "tessera"),
      ]
    ),
    .executableTarget(
      name: "MyAppDev",
      dependencies: ["MyApp", .product(name: "TesseraHarness", package: "tessera")]
    ),
    .testTarget(
      name: "MyAppTests",
      dependencies: ["MyApp", .product(name: "TesseraHarness", package: "tessera")]
    ),
  ]
)
```

A test target that uses the virtual terminal of `TesseraTerminalSnapshotSupport` on Linux or Windows also links the product `IssueReportingTestSupport` of `https://github.com/pointfreeco/xctest-dynamic-overlay`. Without it, a problem the virtual terminal reports there is printed and the test passes.

```swift
// Sources/MyApp/Counter.swift
import Tessera

public final class Counter: Application {
  public private(set) var count = 0
  public private(set) var isFinished = false

  public init() {}

  public var body: some View {
    VStack {
      Text("Count: \(count)")
      Text("+ up   q quit")
    }
  }

  public func apply(_ event: InputEvent) {
    guard case .key(let key) = event, key.kind == .press else { return }
    switch key.code {
    case .character("+"): count += 1
    case .character("q"): isFinished = true
    default: break
    }
  }
}
```

```swift
// Sources/MyApp/Registry.swift
import Tessera
import TesseraHarness

public func makeRegistry() -> ApplicationRegistry {
  var registry = ApplicationRegistry()
  registry.register(
    "counter",
    minimum: TerminalSize(columns: 20, rows: 3),
    viewports: [.desktop, .mobile]
  ) { Counter() }
  return registry
}
```

```swift
// Sources/MyAppDev/main.swift
import MyApp
import TesseraHarness

await HarnessCLI.main(registry: makeRegistry())
```

To send focus to a view, or to know which view has it, keep an optional value in the app and name the views with it:

```swift
enum FormField: Hashable { case name, email }

var focus: FormField?

// In `body`:
let focus = Binding(get: { self.focus }, set: { self.focus = $0 })
nameInput.focused(focus, equals: .name)
emailInput.focused(focus, equals: .email)
```

Setting `focus = .email` gives that field focus and scrolls to it; Tab and a click set `focus` to the name of the view they reach, or to `nil` for a view with no name. Only a change asks, so setting the value it already has does nothing, and setting `nil` takes focus from no view. A scenario checks the move with `expect focused SEL`.

The factory closure runs on the main actor once per run, so every run starts from a fresh app. A further registration of the same app in another starting state is one more `register` call under another name. `register("counter-two", after: ["type \"++\""], viewports: [.desktop]) { Counter() }` registers the app as it is after those scenario statements: every headless run plays them first, and fails at a step that changes nothing on the screen.

## Commands

| tessera | Does |
| --- | --- |
| `tessera apps` | List the registered apps: name, minimum size, viewports. |
| `tessera launch NAME` | Run one app in this terminal until the app quits. It asks the terminal for its colours before the first frame; one that answers nothing, such as a bare pty, starts about two seconds later and draws in ANSI slots. With `TESSERA_TRACE=FILE` it writes the session's trace. |
| `tessera run PATH...` | Run scenario files (`.scn`) or directories of them, with `--record`, `--repeat N`, `--timing`, `--trace DIR`, and `--svg DIR`. |
| `tessera shot NAME [SIZE]` | Print one app's screen as text; `--svg FILE` also writes it as an SVG picture in a dark true-colour terminal's colours, from a second start of the app, so where the app draws differently with colour (a key bar's keycaps) the picture differs from the text. SIZE is `desktop` (the default), `mobile`, `mobileScreen`, or `WxH`. |
| `tessera tree NAME [SIZE]` | Print one app's node tree, one line per node: identity, type, layout, frame, clip, whether it is focusable or focused, and `state={name=value}` for a node whose kind owns state (a list's cursor), then one line per open layer (see [Layers](#layers)). |
| `tessera hit NAME X,Y [SIZE]` | Print the view a press at one cell (column, then row) reaches, the chain of views that hold the cell, and the views a press is offered to, in order; a button pressed from the blank row beside it (`buttonPressArea(.adjacentRows)`) comes last, marked `near`. At a cell of an open layer it says which layer; where a press would close one, it says so and lists the views under the cell that the press does not reach. `--pretty` for text. |
| `tessera check NAME [SIZE]` | Run every invariant rule over one app at a size, with no input. |
| `tessera coverage NAME [SIZE]` | Find the shortest key route to each focusable view: it presses Tab, Shift-Tab, the declared keys, and each `--key NAME` (repeatable, for keys the app handles without declaring, such as PageDown), bounded by `--depth N` (none by default), `--states N` and `--launches N`. One line per view with its locator and `key` statements, each route played from a fresh launch before it is printed, so `reached` means the lines followed by `expect focused LOCATOR` hold; or `unreachable` (the search ended with no route over those keys), `unverified` (a route did not hold on a fresh launch: the app's response to a key depends on state the screen does not show), or `unsearched` (a bound stopped the search or the playing of routes; raise the bound the note names). Each fails the command (exit 1). Under a bound, routes are the shortest found. With `--json`, `route` is one scenario statement per entry, `null` unless `reached`. A view no visited state shows is not listed. |
| `tessera replay FILE --app NAME` | Run a recorded trace again against an app and report what differs. |
| `tessera conform PATH... [--pins DIR]... [--scenarios DIR]` | List the wireframe fences of the design pages under each PATH as pinned (by an `expect wireframe` step of a scenario that parses under a `--pins DIR`, which may repeat and defaults to the current directory, or under `--scenarios DIR`) or held; exit 1 when a page whose `status` is `implemented` holds a fence, when a pin names a fence its page lacks, or when a scenario under DIR does not parse. |
| `tessera help [COMMAND]` | Print the commands, or one command's usage. `tessera COMMAND --help` prints the same. |
| `tessera --generate-completion-script SHELL` | Print a completion script for `fish`, `zsh`, or `bash`. |

Every command takes `--json` or `--pretty` to force the JSON object or the text form. Standard output is one JSON object when it is not a terminal, and text when it is. `apps` prints `{"apps": [{"minimum", "name", "viewports"}], "command": "apps"}`, sorted by name, where `minimum` is `null` for an app that declares none. A failed command prints `{"command", "exitCode", "message"}`.

Exit codes: 0 success, 1 an expectation or check failed, 2 a usage or parse error (an unknown command, app name, or flag, a missing or extra argument, a flag that takes a value given twice, `--json` with `--pretty`, a bad path, a scenario that does not parse, a trace that is not one; the message lists the accepted commands or app names, or the command's usage), 3 a harness error (a name registered twice, `launch` without a terminal, a golden that cannot be written). A `launch` ended with Ctrl-C ends as an interrupt, which a shell reports as 130. `--json` and `--pretty` go after the command or before it.

## Complete commands and app names

The executable prints a completion script that completes the commands, their flags, and the registered app names, so `tessera launch <Tab>` offers your apps. Install it once per shell, with `tessera` on your `PATH` (the script runs it to ask for the names):

```sh
# fish
tessera --generate-completion-script fish > ~/.config/fish/completions/tessera.fish
# zsh: a directory on $fpath, then restart the shell
tessera --generate-completion-script zsh > ~/.zfunc/_tessera
# bash: with bash-completion's per-command directory
tessera --generate-completion-script bash > ~/.local/share/bash-completion/completions/tessera
```

The script names the executable as it was invoked, so a product that is not called `tessera` generates a script for its own name. The names come from the executable you built, so rebuild after registering an app.

## Run the app

`swift run tessera launch counter` opens the app in your terminal. It needs a real terminal on standard input and output. An agent without one runs it under a pty, after building so compiler output stays out of the capture:

```sh
swift build --product tessera
expect -c 'set timeout 20; spawn sh -c "stty rows 24 cols 80; exec swift run tessera launch counter"; expect "Count"; send "+"; send "q"; expect eof'
```

Read the screen from the bytes the run wrote: cursor addressing, then text. `tessera shot` and a scenario are the cheaper way to read a screen.

## The loop

When an app looks wrong, work down this list and stop at the first step that names the cause:

1. `tessera launch NAME` to see it, or `tessera shot NAME mobile` to read the screen without a terminal.
2. `tessera run Scenarios/NAME.scn` and read the report: each failure's `line`, `statement`, `message`, and `expected` against `actual`.
3. `tessera tree NAME mobile` for the nodes and their frames, and a `dump` statement for everything the projection holds.
4. `tessera run … --trace DIR` and read the trace: which step redrew, and the `reasons` the library gave.
5. `tessera check NAME` (or a `check` statement) for the broken invariant, with the rule and the node. `tessera coverage NAME` for a focusable view the keyboard cannot reach.
6. Fix the app and rerun, or, when the fault is Tessera's, report a Tessera bug. Never `--record` to make a failing run pass.

## Picture a state

`tessera shot counter mobile --pretty` prints the screen the way a golden holds it, and `tessera tree counter mobile --pretty` prints the nodes with their identities and frames. Both start a fresh app at that size and need no scenario, so they are the quickest way to see a failing state before writing the expectation that pins it. The JSON forms are `{"app", "command": "shot", "exitCode", "rows", "size"}` and `{"app", "command": "tree", "exitCode", "lines", "size"}`. An unknown app is a usage error that lists the registered names, and so is a size the app cannot take. The text `tree` prints is for reading; do not parse it.

## Write a scenario

A scenario is a text file, `Scenarios/NAME.scn`, that drives one app and says what the screen should show. One statement per line; blank lines are ignored; a `#` at the start of a word begins a comment. The header (`app`, `size`, `term`) comes first, then the body runs in order.

```text
# Scenarios/counter.scn
app counter
size desktop

expect text 0 "Count: 0"
type "++"
expect text 0 "Count: 2"
shot after-steps
key q
```

| Statement | Does |
| --- | --- |
| `app NAME` | Select the registered app. Required. |
| `size desktop\|mobile\|mobileScreen\|WxH` | The size the app starts at. `desktop` when omitted. |
| `term colors=none\|16\|256\|true theme=light\|dark\|COLORS motion=on\|off` | The terminal the app runs on; every option optional. `theme` is what the harness reports when the app asks the terminal for its colours. `motion=off` runs the app with motion turned off, as `TESSERA_REDUCE_MOTION` does. |
| `resize WxH` | Resize the terminal. |
| `key NAME` | One key press: `key Tab`, `key Shift+Tab`, `key Ctrl+C`. |
| `type "text"` | One key press per character. |
| `paste "text"` | One paste event holding the whole text. |
| `bytes "\x1b[A"` | Raw terminal input, parsed as a terminal's input would be. |
| `event SEL NAME [VALUE]` | A described event delivered to the one described node `SEL` selects, as `event role=list select b`. `VALUE` is one word: `true` and `false` are booleans, `-?[0-9]+` that fits an `Int` an integer, `-?[0-9]+.[0-9]+` a number, and anything else (`0x10`, `1e3`, `+4`) or any quoted word a string. Only described nodes are candidates. The step fails when `SEL` matches no described node, when it matches only nodes drawn as cells (a kind under a `ZStack` or an app's own `Layout`, or inside another kind's own body, is one), when several nodes share the identity, or when the node does not take the event; the trace names the node it reached. |
| `expect text [ROW] "text"` | With a ROW (from 0), that row without its trailing spaces is exactly the text. Without one, some row contains it. |
| `expect screen <<WORD` | The screen is the lines that follow, up to a line holding only WORD. Trailing spaces and trailing empty rows are not compared. |
| `focus SEL` | Gives focus to the one focusable node `SEL` selects, directly and not by pressing Tab; the trace records the move with the cause `programmatic`. Only focusable nodes are candidates, so `nth` counts them. It fails when `SEL` matches no node, several focusable ones, only nodes that take no focus, or a node that is hidden or has no room. A node only a scroll view holds out of sight takes focus and is scrolled into sight. |
| `expect focused SEL\|none` | The node `SEL` selects holds focus, or with `none` no node does, which is so only on a screen where no view takes focus: one that does has focus from launch. It reads the last completed step, passes on the focused node out of sight too, and fails with the same messages as `focus`, or with the identity that does hold focus. |
| `click [MODIFIERS+][BUTTON] TARGET [at TIME]` | A press and a release on `TARGET`, a cell `X,Y` (column, then row) or a selector; `BUTTON` is `left` (the default), `middle`, or `right`; `MODIFIERS` are `Ctrl`, `Alt`, `Meta`, `Shift`, `Super` joined with `+` (`Shift+left`, or `Shift` alone for the left button). A selector presses a cell of the node where a press hits that view, its centre when that hits it; a view that is covered fails the step and names the cell it tried and what covers it. |
| `double-click [MODIFIERS+][BUTTON] TARGET [at TIME]` | Two clicks 100 ms apart with times, so the second press carries count 2. |
| `wheel [MODIFIERS+]up\|down\|left\|right [N] TARGET [at TIME]` | `N` wheel turns (1 by default) over `TARGET`. |
| `drag [MODIFIERS+][BUTTON] TARGET to TARGET [at TIME]` | A press on the first target, a drag to the second, and a release there; only the view that took the press sees the drag and the release. A button acts on the release, so a drag that ends off it takes the press back. |
| `move [MODIFIERS] TARGET [at TIME]` | The pointer moves to `TARGET` with no button held and rests there, so what it rests on shows its hover look. |
| `wait DURATION` | Move the views' clock on by `DURATION` (`80ms` or `2s`, whole numbers, 1 ms to a day): one step to each tick the views ask for on the way, and one to the end. Nothing sleeps. |
| `settle` | Move the clock from tick to tick until no view asks for one that comes to an end (beats without an end, a spinner's, do not count); fails after 60 s of the clock. |
| `expect state SEL KEY VALUE` | The one node `SEL` selects among the nodes that hold state has the state `KEY` with the value `VALUE`, which is the rest of the line, written as `dump` and `tree` write it (`2`, `true`, `[1, 2]`, `["a", "b"]`, `"a string"`, `name(top)`); a trailing `# comment` is not part of it, but a `#` inside quotes or a `[…]` is; quotes and spaces in it are part of the value and compared as printed, so a string is written with its quotes and the line needs no shell quoting. It fails with the value the node holds, the state it does hold when it has not `KEY`, or that its view names no state. |
| `expect hit X,Y SEL` | A press at the cell reaches the one view `SEL` selects, as the innermost described view there, or as the button that takes the press from the blank row beside it. |
| `expect mouse-tracking none\|buttons\|motion` | The pointer reporting the driver last asked the terminal for: `none` while no view asks for pointer input, `motion` while one asks for hover, otherwise `buttons`. |
| `expect clipboard "TEXT"` | The last text a view had put on the clipboard, in the run so far, is `TEXT`, or `""` when none did. A copy the session denied does not count, and the failure says why it was denied. |
| `expect ticks none\|every DURATION\|at DURATION` | The earliest tick the views ask for now: none at all, beats of that interval, or that instant after the first frame. |
| `expect node SEL frame X,Y,WxH` | The one node `SEL` selects has this frame, in screen cells. |
| `expect node SEL visible\|clipped` | The one node `SEL` selects shows at least one cell (`visible`), or its clip cuts its frame so that some cell of it is not shown (`clipped`). |
| `expect cost NAME<=N...` | The last step took no more than each `<=` bound and no less than each `>=` one; see [Check an app](#check-an-app). |
| `check [RULE...]` | The named invariant rules hold, or every rule when none is named. |
| `shot NAME` | Compare the screen with the goldens `NAME.txt` and `NAME.grid.txt`. |
| `tree` | Add the node tree to the report's observations. |
| `dump` | Add the whole projection, as a JSON object, to the report's observations. |

A scroll view's node holds `scroll`, `content` and `viewport` in rows, `scrollColumns`, `contentColumns` and `viewportColumns` when it scrolls columns, and `wheeled`, whether the user moved it last; a list, table or tree that scrolls also holds `selectedRow` and `viewportLine`, the line its first row is drawn on.

Only `wait` and `settle` move the views' clock, which starts at 0 with the first frame; a view asks for a tick only while a cell of it is in sight. A pointer step passes no time unless it says `at TIME` (`250ms` or `2s`, at most a day, on a clock that starts at 0), and an untimed press counts as a single click, so two plain `click` steps are two single clicks; `click ... at 0ms` and `click ... at 200ms` make a double click, and `at 0ms` and `at 2s` do not. An untimed `double-click` plays a day before 0, so the count starts again after it. A press outside an open menu is offered to the menu first, so clicking a view under an open menu may only close it.

Key names are case sensitive: `Enter`, `Escape`, `Tab`, `Space`, `Backspace`, `Delete`, `Home`, `End`, `PageUp`, `PageDown`, `ArrowUp`, `ArrowDown`, `ArrowLeft`, `ArrowRight`, `F1` to `F12`, or one character; modifiers `Ctrl`, `Alt`, `Meta`, `Shift`, and `Super` join with `+`. Inside `"…"`, `\n`, `\t`, `\"`, `\\`, and `\xHH` (00 to 7f) are escapes; `'…'` is literal. Lines between `expect screen <<WORD` and the closing line are not tokenized, so pick a WORD no row equals.

A selector `SEL` is `key=value` words that narrow the nodes: `type=Text` (the short type name), `layout=_FrameLayout` (the short name of the layout of a container, which `tree` prints in parentheses; `frame` and `padding` are layout containers), `role=row` (the node's role, exactly: a described view's, such as `row`, `col`, `spacer`, or `rule`, or for a leaf or an app's own view the short type name with leading underscores dropped and its first word lowercased, a leading acronym being one word, such as `text` or `urlBar`, and for an app's own `Layout` the layout's type, such as `myGrid`; view lists, slots, modifiers, identity wrappers, `frame`, and `padding` have none; an app's `struct Row` has the role `row` as an `HStack` does, so `role=row` matches both and a locator that needs one adds `type=`), `label="Save"` (the node's label, exactly: a described view's, or for a `Text` the text it shows, never glyphs such as a divider's line), `id=a` (the id the app gave the node with `.id(X)` or a `ForEach` key, or else the full identity path `tree` prints, `id=root/index(2)/id(catalog)`), `text="Submit"` (the text the node itself shows on screen contains `Submit`; a container shows none, and text that a later layer paints over does not match), and `focused=true` and `focusable=true` (the node holds focus, or its view asks to be in the focus order; `false` selects the others), and `nth=2` (the zero-based pick among the matches). An empty value is a parse error. A selector that matches nothing, or several without `nth`, is a failure that names what is present.

The parts a kind draws in one run of cells are addressable as `role=tab label=Checks`, `role=menuRow label="Open…"`. The roles are `tab` (a `More` entry too), `tabMenuItem`, `menuTitle`, `menuRow`, `pagerArrow`, `pageSlot`, `moreChip`, `crumb`, `foldChip`, `foldRow`, `headerCell`, `tableRow` (a disabled row too, with `disabled: true` in its props), `treeRow`, `treeFold`, `jsonRow`, and `jsonFold`, each with its `owner`, the node of the kind that draws it. A part has no event and no focus of its own: `click role=tableRow label=api` presses the one cell the part names as its own, a cell no other target of the kind owns (a table row's cell outside its buttons, a tree row's label), and the owner receives the press; a part whose every cell holds another target (a row of buttons) names none, and a click on it fails; a click on a part the kind does not act on, such as a disabled row, does nothing. `expect hit X,Y role=tab label=Checks` requires the cell to be a cell of the part, and `event` on a part fails saying it is a part of its owner: send the event to the owner. `tessera tree` lists a node's parts right after it, `nth` counts in that order, and a page that draws several of a role needs `nth=`. The scenario step after a `click` on a part should be an `expect` that only that click makes true.

Statements outside this table are parse errors (exit 2) that name what is accepted. Do not work around one with a different statement.

1. Picture the state with `tessera shot` or `tessera tree`.
2. Write the statements: input to drive, `expect` and `check` to assert, `shot` for a golden.
3. Run it with `tessera run Scenarios/counter.scn --pretty`. A failed `expect` or `shot` is recorded with the screen as it was, and the run continues, so one run reports every failure.
4. The first run of a new `shot` fails for lack of goldens. Run once with `--record`, open the two files it wrote (`shot after-steps` in `Scenarios/counter.scn` writes `Scenarios/counter/after-steps.txt` and `after-steps.grid.txt`), and confirm they show what you meant.

An app that finishes ends the scenario, as it ends a live run: `key q` is the last statement that runs against the counter, and the next statement fails with a message naming the line that finished the app. Assert what the app shows before the statement that quits it. Assert the numbers your design gives, not the numbers you saw. A shot name is letters, digits, `.`, `_`, and `-`, and differs from the others in its scenario by more than case.

## Pictures

`term colors=true theme=probe` gives every style role a colour of its own, so `expect cell ROW,COL fg=ROLE` (also `bg=ROLE`, `bold`, `dim`, `italic`, `underline`, `reverse`, `strikethrough`, or `default`) asserts that a cell was drawn in a role rather than in an RGB value (text in the terminal's default foreground is `fg=primary`, and a label on a `solid` fill is `fg=contrast`); a cell that has the wrong role fails naming the style it has. `expect wireframe PATH REF [at SEL]` compares the screen, or the frame of the node `SEL` selects, cell for cell with a wireframe fence of a design page (the characters, and the styles too when the fence has a styled grid, which needs the probe theme), and a failure names the first differing cell and shows both rows. `tessera run --svg DIR` and `tessera shot NAME --svg FILE` write the screen as an SVG picture, byte for byte the same for the same screen; every glyph is placed in its own column, and only its shape depends on the viewer's font. Examples/Scenarios/README.md has the full forms.

## Goldens

A shot has two goldens. `NAME.txt` is the screen as text: every row without its trailing spaces, trailing empty rows dropped, one `\n` at the end, no colours or styles. `NAME.grid.txt` is the same screen with its styles: `── chars ──` (the rows), `── style ──` (one letter under each cell, `.` for the default style), and `── legend ──` (what each letter means, such as `A  fg=#ff0000 bold`). Goldens are the only artefacts a scenario commits, in a directory named like the scenario file, beside it. When a golden drifts, the app changed: decide whether the change is intended. If it is, rerun with `--record` and review the diff. **Never use `--record` to make a failing run pass**, and never edit a golden by hand to match a run. Goldens are compared byte for byte, so a repository checks them out with LF line endings: `*.scn text eol=lf` and `*.txt text eol=lf` for the golden directories in `.gitattributes`.

## Read a run

```sh
swift run tessera run Scenarios --pretty
swift run tessera run Scenarios/counter.scn
```

A directory runs every `.scn` under it in sorted order. With `--pretty`, or on a terminal, each scenario prints `PASS` or `FAIL` and each failure's line, statement, expected and actual values, and the screen. Without a terminal the output is one JSON object, `{"command": "run", "exitCode", "scenarios": [REPORT...]}`, and each report is `{"failures", "observations", "passed", "scenario"}`, plus `recorded` under `--record` and `seconds` under `--timing`. A failure is `{"line", "statement", "verb", "message"}` and, when the statement compares values, `expected`, `actual`, and `screen` (the whole screen at that moment); a failed `check` adds `rule` and `node`. Read a failure from its `line` and `statement`, its `message`, and `expected` against `actual`. Two runs give the same bytes; `--repeat N` runs each scenario N times and fails a run that differs from the first.

A failure's `verb` is the kind of failure. A statement's own verb (`expect text`, `expect screen`, `expect node`, `expect cost`, `check`, `shot`) means the app did not do what the scenario said; `size` means the app cannot take the size (use `mobileScreen` for an app that fills the screen); `parse` means the scenario file is wrong at that line, and the message names what is accepted; `repeat` means a run differed from the first; `replay` means a replayed step differed from the recording. A scenario that does not parse is not run, and the first error ends its parse. When several failures apply, the command exits with the highest code: 1 for an expectation, 2 for `parse` or `usage`, 3 for `harness`.

## Check an app

`check` runs invariant rules over the projection: the app's view graph as of the last completed step, joined to the screen that step drew. It never passes by checking nothing, because every `check` names the rules it ran. `check` alone runs all fifteen, `check RULE...` the ones named, and `tessera check NAME [SIZE]` runs all fifteen over an app at a size with no input.

| Rule | Severity | Catches |
| --- | --- | --- |
| `no-dirty-after-pass` | error | a node still marked for layout or rendering after the pass that drew the screen |
| `frame-inside-clip` | warning | a leaf whose frame reaches past its clip, so some of its content is not drawn (leaves under the library's `ScrollView` are skipped; an app's own type of that name is not one) |
| `measured-within-proposal` | error | a node that measured more than the size it was offered on a constrained axis |
| `siblings-disjoint` | error | two children of one container that show a cell in common, such as every `ForEach` item on one frame; the library's `ZStack`, the ring of a border, and the layer of a background or overlay are exempt (an app's own type or `Layout` of those names is not), and so are the layers a `ForEach`, an `if`, or a group of views builds under one |
| `requirements-aggregate` | error | a terminal requirement that a node asks for and the graph does not request, or one the graph requests that no node asks for |
| `exactly-one-focus` | error | more than one node flagged focused, a flagged node that is not the graph's focused view, or a focused view no node is flagged for; no node focused passes, and so does a layer's owner that holds the layer's keys and asks for no focus |
| `focus-resolves` | error | the graph's focused view, or a view of its focus order, that is not a node of the projection |
| `scroll-offset-within-content` | error | a node whose state shows `scroll`, `content`, and `viewport` (or the same three for columns) and whose offset is not in `0...max(content - viewport, 0)`; a node that shows fewer keys of an axis is not judged on it |
| `focused-visible` | warning | a focused node whose frame cut by its clip shows no cell, such as a field scrolled away, which keeps focus and its keys; not reported when the node, or a scroll view that holds it, shows `wheeled` as `true`, because the user scrolled it away |
| `selection-visible` | warning | a focused list or table that shows a cell and whose state shows `selectedRow`, `scroll`, `viewport`, and `wheeled`, with `selectedRow` outside the `viewport` rows from `scroll`, or drawn on a line its clip cuts; the row is drawn on the frame line `viewportLine` (0 when not shown; a table with a header shows 2) plus its distance from `scroll`; not judged when the node's own `wheeled` is `true`, or when its state does not show `wheeled`; when a scroll view that holds it shows `wheeled` as `true`, only the clip is not judged |
| `tab-cycle-terminates` | error | a focus order Tab cannot cycle through: a view listed twice, a view that does not ask for focus, a view that shows no cell and that no scrolling can bring into sight, or a focused view that shows a cell and is not in the order (while a layer has the keys the order is that layer's, and an owner that holds them and asks for no focus is not missing from it); an empty order passes |
| `layer-has-way-out` | error | an open exclusive layer that has the keys and declares Escape nowhere, so no key leaves it: a view in it that captures input gets every key, and only that view's own Escape counts |
| `layer-anchor-resolves` | warning | a layer that opened in the last step beside a name no view has given itself with `overlayAnchor(_:)`, so it closed, or beside one that more than one view in sight has, so it is beside the first |
| `unique-collection-ids` | error | two children of one collection with the same id, such as two `ForEach` items keyed alike, which share one identity so no event, focus, or state can tell them apart; the violation is on the collection and names the id and how many children carry it |
| `legend-keys-handled` | error | a key the `KeyLegend` lists that the view it names never sees: the graph answers it by moving focus (Tab and Shift-Tab while any view takes focus), or routing offers it first to another view (an earlier focusable view that declares the same key, a focused view that takes typed characters it does not declare); the message names the key, the declaring view, and the view that takes it. Handled means the first view routing offers the key to is the declaring view; whether that view's `receive` takes it is known only by pressing the key, so `key` the key and read the `dispatch` of the trace for that |
| `presses-have-keys` | warning | a part, or a view that draws no parts, that a press acts on and no key reaches: the view the press goes to is not in the focus order, and no key that it or a view inside it declares, and that routing hands to it (or to a group around it declaring the same key, when it is the group's first view with that key), sends an event of the press's name; a key declared around the view does not count. Events match by name only (`[` and `]` count for every tab; a pager's next arrow beside a table whose Page Down turns the page is still flagged, and so is a button inside a view that captures input, such as a confirm's, whose key the capturing view declares and sends under its own event name). A press that sends `consume` is skipped, and so is a press on the owner of an open layer that has the keys, also where the owner holds them itself, as an open picker with a search does; while a view captures input only presses inside it are judged. Parts of one view, role and event are reported once; the message names the program's keys on or around the view |

An error fails the statement (exit 1) and names the rule and the node. A warning is listed and does not fail a bare `check`, because what it flags can be meant: content clipped on purpose, a focused view scrolled out of sight, a control a kind offers only to the pointer; naming a rule asks for it to hold, so `check frame-inside-clip` fails on a warning. A rule can fire by contract: a fixed `frame(width:)` wider than the width its parent offered measures more than it was offered. A scenario that shows such a thing on purpose names the rules that must hold (`check no-dirty-after-pass siblings-disjoint requirements-aggregate`). A body of several views with no container around them is placed on one frame, so `siblings-disjoint` reports it, and that is a true positive: put the views in a stack. A failing rule is a finding about your app, or about Tessera when the node it names is a Tessera view: in that case report a Tessera bug.

`expect cost bodies<=5 bytes<=40` bounds the last step's work: `bodies` (view bodies evaluated), `bytes` (bytes written to the terminal; 0 when nothing was drawn), `measures`, `placements`, and `renders` (leaves painted). The step is the last event the scenario delivered or the last tick of a `wait` or `settle`, or the first frame before any. `<=` and `>=` are accepted, written without spaces: the counts are the library's work, so bound them loosely and never assert an exact number. A `wait` that ends between beats ends on an empty step, which passes every `<=` bound and fails `bytes>=1`. A failure prints every count, so the next bound can be written from what the step took. `dump` puts the projection in the step's observation: sorted-key JSON with a `version` (6), a top-level `layers` (see [Layers](#layers)), a top-level `parts` (each part of a view as a node with its `owner`, `type` `part`, `role`, `label`, `frame`, `clip`, `props`, the screen cell `press` a click lands on, and the `pressEvent` a click there sends), a top-level `legend` (each key a `KeyLegend` would list: `key`, `label`, the declaring `node`, `drawn`, and the `handler` and `stage` routing gives it), a top-level `declarations` (every key a visible view declares: `key`, `label`, `node`, the `event` it sends, and its `stage`, `program` for the program's own and `layer` for the Escape that closes a layer), per node its `state` (what the node's own kind says it holds, such as a cursor; absent when none) and its `path`, `parent`, `children`, `type`, `layout`, `proposal`, `measured`, `frame`, `clip`, dirty flags, and, for a leaf, the `text` it shows.

## Layers

A layer is what a view draws over the page with `layer(isOpen:policy:placement:closeEvent:content:)`, such as a menu or a confirm. An exclusive layer takes focus and keys while it is open: Tab moves within it, a press outside it asks its owner to close it, and the page under it gets nothing. Escape asks too, shown as `close` in the key legend, unless a view in the layer declares Escape itself or captures input. When it closes, focus goes back to the view that had it.

The other policies leave the page its input:

- A `shared` layer takes focus as it opens and has the keys while focus is in it; Tab moves on to the page and back, and a press on the page goes to the page. Escape closes it while it has the keys.
- A `companion` layer stands beside a view that keeps focus. The up and down arrows, PageUp, PageDown, Enter, Tab and Escape go to the layer first, at the stage `companion`; a page key only when a view in the layer takes it, and every other key to the view. A press beside it closes it and goes on.
- A `passive` layer takes no focus and no key and is drawn above every other. A press on it goes to the view in it that takes one, and otherwise closes it; the wheel goes to what is under it.

What the harness shows of the open ones:

- `tree` ends with a line per layer in the order they are drawn: `layer 1 exclusive owner=PATH root=PATH frame=X,Y,WxH keys=PATH returns=PATH`. `keys` is the view that holds the layer's keys, `returns` the view focus goes back to, and `frame` reads `not drawn` for a layer that shows nothing.
- A layer whose owner is in an `inert()` view reads `inert` after its policy, and `"inert": true` in a `dump`, as its nodes do. It is drawn, has no `keys`, and neither closes on a press nor keeps the page from its input; a press on its own cells reaches nothing.
- A name a layer opened beside that no view has, or that several views have, is a last line of `tree` and an entry of `layerAnchorProblems` in a `dump`, in the step the layer was laid out.
- `dump` lists the same under `layers`, and each node of a layer has its number as `layer`; the page's nodes have none. `screen.cursor` is where the caret is, with `visible` `false` while an open layer hides it: the caret of a view under a layer shows only while that view owns the layer and holds its keys.
- `check` judges each layer on its own, so a layer over the page is not an overlap, while two views that overlap inside a layer are.
- `hit` and a failed `click` say when a press closes a layer, or lands on an inert one, instead of reaching the view under the cell. `hit` also names the companion layers a press beside them closes.
- A trace gives the stage `layer` to an event a layer kept, and to the drag and the release after a press it kept; `handledBy` is absent when no view was told.

A scenario needs no new statement: open the layer with its key or a click, then use `expect`, `dump`, and `check` as on the page.

## Read a trace

`tessera run Scenarios/counter.scn --trace /tmp/traces` writes `/tmp/traces/Scenarios/counter.trace.jsonl`, one JSON line per step; a live session writes the same with `TESSERA_TRACE=/tmp/live.jsonl swift run tessera launch NAME`. Read each line's `event` and `reasons` first: they say why the frame was drawn (`layoutViewportChanged` for a resize, `layoutViewChanged` for a changed view). Stacks hand each child a rebuilt environment on every update, so `layoutEnvironmentChanged` and `renderEnvironmentChanged` appear on every step of an app that has a stack; read the other reasons. Then `dispatch` (for each key, paste, or mouse event the step routed: its `disposition`, `handledBy`, `stage` (`inputCapture`, `focused`, `ancestor`, or `declared` for a key or a paste, `companion` for a key a layer beside the focused view was offered first, or `layer` when an open layer kept it from the page or closed on it; `hit`, `ancestor`, `captured`, `outside`, `layer`, or `near` (a button pressed from the blank row beside it) for a mouse event), the `described` event, and the `path` of every node offered it) and `focus` (each move of focus, with `from`, `to`, and `cause`: `tab`, `click`, `programmatic`, `default` (given at launch, to the first view `prefersDefaultFocus()` marks or else the first of the order), `layer opened`, `layer closed`, or `removed` (the focused view went, and focus went to that default view)), which say which node took a key and why focus moved. Then `drew` (a step that leaves the graph clean draws nothing), `nodes` (identity paths added, changed, removed), `rows` (screen rows whose text changed), and `cost`. `tessera replay /tmp/live.jsonl --app NAME` runs a trace again headless and fails the first step whose routing outcome (`disposition`, `handledBy`, `stage`, `described`; not the `path` of nodes offered the event), focus moves, reasons, nodes, rows, or cost differ; the bytes a frame wrote are not compared, because they depend on the terminal. Keys, pastes, resizes, mouse events, and the terminal's focus changes replay, a mouse event with the time it was recorded at; a trace that holds a terminal reply, or a mouse event recorded before trace version 4, is refused by name (exit 2).

A trace record (version 7) of a `tick` step, which `wait` and `settle` take, has the clock's new time in `event.at`, in nanoseconds; a live step whose event times moved the clock has `advancesClock`, and `replay` moves it too. A record has `copied` when a view asked for text to be put on the clipboard: the `text`, left out for a view that holds a secret, and the `result`, `sent` or why not (`disabledByConfiguration`, `nestedTerminal`, `payloadTooLarge`, `failed`). Read it for "why did nothing copy". It has `state` when the step changed what a kind holds: each change names the `node`, the `key`, and the value `from` and `to`; read it for "which key moved the cursor". `replay` compares it too. Added and removed nodes carry no state change.

## Run scenarios from `swift test`

`ScenarioRunner` is what `tessera run` calls, so a test and the command line run the same scenarios the same way. The path is relative to the directory `swift test` runs in, the package root:

```swift
// Tests/MyAppTests/ScenarioTests.swift
import MyApp
import TesseraHarness
import Testing

@Test @MainActor
func `the scenarios pass`() async {
  let reports = await ScenarioRunner(registry: makeRegistry()).run("Scenarios")
  #expect(reports.filter { !$0.passed }.isEmpty, "\(reports)")
}
```

A `ScenarioReport` has `scenario`, `passed`, `failures`, `description` (the text form), and `json`.

## Rules

- When Tessera itself misbehaves (a crash, a wrong render, an input it drops), report a Tessera bug with the command, its output, and the smallest app or scenario that shows it. Do not work around it in the app or the scenario.
- A name registered twice fails every command that reads the registry. Never rely on the later registration winning.
- `--record` writes goldens from what the app does now; it is for a new `shot` and a reviewed, intended change, never for a failing run you do not understand.
- Never loosen a scenario until it passes.
- The node tree text, the projection, the trace, and the `expect cost` counts are for reading and change between releases; do not parse them.
