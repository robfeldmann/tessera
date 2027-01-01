# Scenarios

A scenario is a plain text file that drives one app and says what the screen should show. It is a test, a bug report, and a fixture at once: a person or an agent can write it without reading Tessera's source, and `tessera run` runs it the same way on macOS, Linux, and Windows. This file is the grammar's single source. The design behind it is [Developer tooling](../../docs/architecture/developer-tooling.md), and the `tessera` skill is how to use it, with `tessera-contributing` for this repository's corpus and `mise` tasks.

```sh
mise run dev:run Examples/Scenarios            # every scenario under a directory
mise run dev:run Examples/Scenarios/counter-basics.scn --pretty
```

`tessera run PATH...` takes `.scn` files and directories. A directory contributes every `.scn` file under it, in sorted order. Each scenario starts a fresh app and a fresh virtual terminal, so scenarios share no state.

## A scenario

```text
# The counter steps on `+` and `-`, resets on `0`, and ignores everything else.
app counter
size mobile
term colors=256 theme=dark

expect screen <<EOF
Counter
────────────────────────────────────────
Count                                  0
────────────────────────────────────────
+ up   - down   0 reset   q quit
EOF

type "++"
bytes "+\x1b[A"
paste "+++"
expect text 2 "Count                                  3"
shot after-steps
```

A scenario has a header and a body. The header is the `app`, `size`, and `term` statements; it binds the app, the terminal size, and the terminal before anything runs, and it must come before the first body statement. The body is everything else, run in order. A failed `expect` or `shot` is recorded with the screen as it was, and the run continues, so one run reports every failure.

## Statements

One statement per line. Blank lines are ignored.

| Group | Statement | What it does |
| --- | --- | --- |
| Header | `app NAME` | Selects the registered app (`tessera apps` lists them). Required. |
| Header | `size desktop\|mobile\|mobileScreen\|WxH` | The size the app starts at. `desktop` when omitted. |
| Header | `term colors=none\|16\|256\|true glyphs=unicode\|nerdfont\|ascii theme=light\|dark\|probe\|COLORS motion=on\|off` | The terminal the app runs on. Every option is optional; see [The `term` header](#the-term-header). |
| Input | `resize WxH` | Resizes the terminal. Both numbers are at least 1. |
| Input | `key NAME` | One key press, such as `key Tab` or `key Shift+Tab`. |
| Input | `type "text"` | One key press per character. |
| Input | `paste "text"` | One paste event holding the whole text. |
| Input | `bytes "\x1b[A"` | Raw terminal input, parsed as a terminal's input would be. |
| Input | `event SEL NAME [VALUE]` | A described event, `NAME` with an optional `VALUE`, delivered to the one described node `SEL` selects; see [Events to a node](#events-to-a-node). |
| Input | `focus SEL` | Gives focus to the one focusable node `SEL` selects; see [Focus](#focus). |
| Input | `click [MODIFIERS+][BUTTON] TARGET [at TIME]` | A press and a release of `BUTTON` (`left` when omitted, or `middle` or `right`), held with `MODIFIERS`, on `TARGET`, a cell `X,Y` (column, then row) or a selector; see [Pointer](#pointer). |
| Input | `double-click [MODIFIERS+][BUTTON] TARGET [at TIME]` | Two clicks 100 ms apart, so the second press carries click count 2; see [Pointer](#pointer). |
| Input | `wheel [MODIFIERS+]up\|down\|left\|right [N] TARGET [at TIME]` | `N` wheel turns (1 when omitted) over `TARGET`; see [Pointer](#pointer). |
| Input | `drag [MODIFIERS+][BUTTON] TARGET to TARGET [at TIME]` | A press on the first target, a drag to the second, and a release there; see [Pointer](#pointer). |
| Input | `move [MODIFIERS] TARGET [at TIME]` | The pointer moves to `TARGET` with no button held and rests there; see [Pointer](#pointer). |
| Time | `wait DURATION` | Moves the views' clock on by `DURATION` (`80ms` or `2s`, in whole numbers, from 1 ms to a day), one step to each tick the views ask for on the way and one to the end; see [Time](#time). |
| Time | `settle` | Moves the clock from tick to tick until no view asks for one that comes to an end, and fails after 60 s of the clock; see [Time](#time). |
| Observe | `shot NAME` | Takes the screen as two goldens (see [Goldens](#goldens)). |
| Observe | `tree` | Adds the node tree to the report's observations. |
| Observe | `dump` | Adds the whole [projection](#the-projection) to the report's observations, as a JSON object. |
| Assert | `expect text [ROW] "text"` | With a ROW (counted from 0), that row, without its trailing spaces, is exactly the text. Without one, some row contains the text. |
| Assert | `expect screen <<WORD` | The screen is the lines that follow, up to a line holding only WORD. Trailing spaces on a row and trailing empty rows are not compared. |
| Assert | `expect node SEL frame X,Y,WxH` | The one node `SEL` selects has this frame, in screen cells. `X,Y WxH` is also accepted. |
| Assert | `expect node SEL visible\|clipped` | The one node `SEL` selects shows at least one cell of its frame (`visible`), or its clip cuts its frame so that some cell of it is not shown (`clipped`). A node whose frame lies wholly outside its clip is both `clipped` and not `visible`. |
| Assert | `expect focused SEL\|none` | The node `SEL` selects holds focus, or with `none` no node does, which is so only when no view takes focus; see [Focus](#focus). |
| Assert | `expect state SEL KEY VALUE` | The node `SEL` selects holds the state `KEY` of its view with the value `VALUE`, written as the projection writes it; see [State](#state). |
| Assert | `expect hit X,Y SEL` | A press at the cell `X,Y` reaches the one view `SEL` selects, as the innermost described view there; see [Pointer](#pointer). |
| Assert | `expect mouse-tracking none\|buttons\|motion` | The application has asked the terminal for no pointer input, for presses, releases, drags, and the wheel, or for those and motion; see [Pointer](#pointer). |
| Assert | `expect clipboard "text"` | The last text the application had put on the clipboard, in the run so far, is exactly the text; `""` says it had none put there. See [Clipboard](#clipboard). |
| Assert | `expect ticks none\|every DURATION\|at DURATION` | What the earliest tick the views ask for is: none at all, beats of that interval, or that instant of the clock; see [Time](#time). |
| Assert | `expect cost NAME<=N…` | The last step took no more than each `<=` bound and no less than each `>=` one; see [Cost](#cost). |
| Assert | `expect cell ROW,COL WORD…` | The cell at ROW,COL (both from 0) has every style word: `fg=ROLE`, `bg=ROLE`, `bold`, `dim`, `italic`, `underline`, `reverse`, `strikethrough`; `default` says it has no style. The colour words need `term colors=true theme=probe`; see [Pictures](#pictures). `COLORS` lists the 18 colours of any terminal's theme as `#rrggbb`, with commas and no spaces between them: the foreground, the background, and slots 0 to 15. |
| Assert | `expect wireframe PATH REF [at SEL]` | The screen, or the frame of the node `SEL` selects, is the wireframe fence `REF` (its `id`, or its 0-based position) of the design page `PATH`, cell for cell; see [Pictures](#pictures). |
| Assert | `check [RULE...]` | The named invariant rules hold, or every rule when none is named; see [Checks](#checks). |

### Quoting and comments

Words are separated by whitespace. `"…"` groups a word and accepts the escapes `\n`, `\t`, `\"`, `\\`, and `\xHH`, where HH is two hex digits from 00 to 7f. `'…'` groups a word literally. A `#` at the start of a word begins a comment that runs to the end of the line. Lines end at `\n`, and a `\r` before it is whitespace, so a file checked out with CRLF line endings parses as one with LF; a leading byte order mark is ignored.

Lines between `expect screen <<WORD` and the closing line are not tokenized: quotes, `#`, and leading spaces are part of the row. The closing line holds only WORD, and trailing spaces or tabs after it are ignored. Pick a WORD (letters, digits, `_`) that no row equals, since a row that equals it ends the screen.

### Input is events, not bytes

`key`, `type`, and `paste` deliver typed input events, the same ones the terminal's input parser produces, so a scenario states what happened and not how a particular terminal encoded it. `bytes` is the escape hatch for the case where the encoding is the point: its text is parsed by the same parser a live session uses, and a lone `\x1b` at the end becomes the Escape key. `type` sends characters as key presses, not as a paste.

### Events to a node

`event SEL NAME [VALUE]` is not input: it hands a described event straight to the `receive` of the node `SEL` selects, the call a kind's own key and pointer handling makes and a described surface's wire event makes, so a scenario can drive a kind without knowing which keys it binds. `event role=list select b` selects the item `b`; `event role=slider change 40` sets a value. `NAME` is one unquoted word that holds no `=`, since a word with one is a selector term. `VALUE` is at most one word: `true` and `false` are booleans; digits with an optional leading minus that fit an `Int` are an integer; digits, a point, and digits with an optional leading minus are a number; anything else is a string, so `0x10`, `1e3`, `+4`, `1.`, `nan`, and an integer too large for an `Int` are text. A quoted word is always a string, so `"3"` is the text 3. The step then runs an update, as any change does, so the next `expect` sees the result.

Only described nodes are candidates for `event`, and a kind inside a `ZStack` or an app's own `Layout` is one, so the label a kind shows in its own cells does not make `label=Save` match the kind and its `Text`. `nth` counts described nodes for `event`, and an `nth` past them fails saying how many described nodes match. The step fails, naming the locator and the node, when `SEL` matches no described node or several, when it matches only nodes drawn as cells (a plain `Text`, a cells node, a kind inside another kind's own body, a node the layout did not place), when the node has left the tree, when several nodes share its identity (rows of a `ForEach` given the same id), and when the node's view did not take the event. The message for a node drawn as cells says why when it can: inside a kind's own body, or not placed. Such a node takes no events whatever the selector. A part (see [Pointer](#pointer)) is not a described node: `event` on one fails naming it as a part of its owner and saying to send the event to the owner, and parts do not count towards `nth` for `event`. The trace records each delivered event with the node's identity and the event's name and value (a number in plain decimal form, never with an exponent: `0.00001`, not `1e-05`, and the shortest digits that read back as the same number); a trace that holds one cannot be replayed.

### When the app finishes

An app that reports it is finished (`isFinished`, which is how a demo quits) ends a live run: in a terminal nothing after it can happen. A scenario obeys the same rule. The statement that finishes the app, `key q` for the counter, is the last one that runs, and the rest of its input is not delivered, so `type "q+"` stops after the `q`. Any statement after that fails with its own verb (statements that assert the finish itself may be added later), and its failure has a message that names the line that finished the app and carries no `screen`. The run ends there: no later `expect`, `shot`, or `tree` is evaluated. An app that is already finished when the scenario starts fails its first statement the same way. Assert what the app shows before the statement that finishes it.

### Focus

The graph owns focus. A view that takes focus (a field, a list, a pane) is *focusable*, and a focusable view that is visible and has room, or that only a scroll view holds out of sight, is in the *focus order*, which is the tree's document order. `key Tab` and `key Shift+Tab` move focus along it, wrap around, and a scroll view brings the view that takes focus into sight. A `focusGroup()` is one stop, in which the arrow keys move focus with the cause `arrow`. While a view of the order shows, one view has focus, from launch on: the first visible one that a `prefersDefaultFocus()` marks, or else the first visible one of the order, and the trace records that move with the cause `default`. When the focused view goes, as a tab's content does when another tab is chosen, focus goes to that view again, with the cause `removed`. A focused view scrolled out of sight keeps focus and its keys, but for those that would only scroll it. While a view captures input, as an open menu or a confirm does, the focused view keeps focus, so `expect focused` still names it, and draws as unfocused until the capture ends. When a split's pane collapses with focus in it, focus goes to the first view of the next open pane, else of the one before, never to a divider, else to none, or in a layer to the layer's owner, with the cause `pane collapsed`; when the pane opens while no view has focus, or as another collapses and sends focus to it, the view that had it takes it back, with the cause `pane reopened`. So `expect focused none` holds only on a screen where no view takes focus, or after a collapse that found no view beside the pane, until a view is given focus. A button takes no focus: it is reached by the key it declares, and a view in an `inert()` takes no focus and no key at all.

`focus SEL` gives focus to the view `SEL` selects, directly, not by pressing Tab, and the trace records the move with the cause `programmatic`. Only focusable nodes are candidates, so `nth` counts focusable nodes. The step fails, naming the locator and the node, when `SEL` matches no node, matches several focusable ones, matches only nodes that take no focus, or matches a focusable node that is not in the focus order because it is hidden or has no room. A node only a scroll view holds out of sight takes focus and is scrolled into sight. `expect focused SEL` holds when `SEL` selects the node that has focus, out of sight too, and `expect focused none` when no node does; they fail with the same messages as `focus`, or with the identity that does hold focus. Both are checked against the last completed step, so a `key Tab` or `focus` before them is already committed.

`tessera tree` marks each focusable node `focusable` and the focused one `focused`, and ends with a line `focus order=[…] focused=…` when the app has a focus order. The locator keys `focused=true` and `focusable=true` select by these flags (`false` selects the others).

`tessera coverage NAME [SIZE]` finds the keys that reach each focusable view. At each state it presses Tab, Shift-Tab, the keys the views declare, and the keys named with `--key NAME` (repeatable), and prints each focusable view on one line with its locator and the shortest route, as the `key` statements a scenario would write: `role=field label=email  key Tab, key Tab`. A view that appears only after a declared key, such as a tab switch, is listed with the key that reveals it. A key an app handles without declaring it, such as PageDown in a scroll view, is tried only when named with `--key`. Before it prints a route, the command plays it: each route runs from a fresh launch through the key path a scenario takes, and the view must hold focus where `expect focused` finds it, so a view is `reached` only when its lines pasted into a scenario followed by `expect focused LOCATOR` hold. A route that does not hold gives the view the status `unverified` and no route, because the application's response to a key depends on state the screen does not show. A view that is shown in some visited state and that no route focuses is `unreachable`, as a focusable view clipped out of the screen is, which says that no route over Tab, Shift-Tab, the declared keys, and the keys given reaches it; a view that no visited state shows is not listed. Any view that is not `reached` fails the command (exit 1). With `--json`, each view's `route` is a list with one statement per entry and `null` for a view that is not `reached`, and `status` is `reached`, `unreachable`, `unverified`, or `unsearched`. The search stops at `--depth N` keys in a route (no bound by default), `--states N` distinct states (default 200), and `--launches N` started applications (default 100), which the playing of routes counts against too, and the report says how many it used and which bound it reached. A view without a route, or whose route was not played, is then `unsearched`, not `unreachable`, since the search did not run to its end, and the command still exits 1: raise the bound the note names. When a bound stops the search, each route is the shortest found, not necessarily the shortest, and the search has expanded the states fewest keys from the launch first.

### Pointer

`click`, `double-click`, `wheel`, `drag`, and `move` deliver mouse events, the same ones the terminal's input parser produces. A `TARGET` is a cell `X,Y`, counted from 0 as column and then row, or a selector. A selector names one node, and the step presses a cell inside the node's frame where a press would hit that view: the node's centre when a press there reaches it, otherwise the first such cell in row order. A view that no press reaches fails the step, and the message names the cell it tried (its centre, or its first visible cell when the centre is not visible) and the view that covers that cell. A cell off the screen fails the step too.

A press is hit-tested like a live one: it reaches the innermost view under the cell that asks for presses, focuses the focusable view it lands in, and goes to a view that asked for presses outside itself first, so `click` on a list closes the open menu above it. A left press that none of these takes goes to a button on the row directly below the cell, or else directly above it, where the app sets `buttonPressArea(.adjacentRows)` and the pressed row is blank across the button's width. A `drag` is a press, a drag to the second target, and a release there, and only the view that took the press sees the drag and the release, wherever they end. A button acts on the release, when it lands where a press would press that button, so a `click` acts and a `drag` off the button takes the press back.

`MODIFIERS` are `Ctrl`, `Alt`, `Meta`, `Shift`, and `Super`, spelled as the `key` step spells them and joined to the button with `+`: `click Shift+left label=go`, `click Ctrl+Alt+right 3,1`. A modifier with no button takes the left button (`click Shift label=go`), and a `wheel` takes them before its direction (`wheel Ctrl+down 3 0,0`). The press, release, drag, and wheel events all carry them.

The pointer clock is the host's input clock, which starts at 0 for a scenario. A step has no time unless it says `at TIME` (`250ms` or `2s`, in whole numbers, at most a day), and the graph counts every press that carries none as a single click, so two plain `click` steps are two single clicks. A step with `at TIME` delivers all its events at that time: two clicks `at 0ms` and `at 200ms` make a double click, and `at 0ms` and `at 2s` make two single clicks. An untimed `double-click` passes times of its own, a day before 0 for the first click and 100 ms later for the second, inside the click interval, so the second press carries count 2; no click before or after it is within the click interval of them, so the count starts again at 1 with the next click, timed or not. A `double-click` with `at TIME` plays its clicks at `TIME` and 100 ms after it.

`expect hit X,Y SEL` reads what a press at the cell reaches without pressing it, which for a button is what a click there acts on, on its release: the innermost described view under the cell, which is the one a kind draws as a whole, must be the node `SEL` selects. Where the app lets a button take a press from the blank row beside it and no other view takes the press, the cell reaches that button instead. `tessera hit NAME X,Y [SIZE]` prints the same reading for a fresh app: the view reached, the chain of views that hold the cell, innermost first, and the views a press is offered to in order, each with the pointer input it asks for (`presses`, `motion`, `wheel`, `hover`, `outside-presses`, `outside-wheel`). A button beside the cell is not on the chain: it comes last in the views offered the press, marked `(near)` in text and `"near": true` in JSON. Add `--pretty` for text; the default is JSON.

A `move` rests the pointer on its target, and the view there shows its hover look, or the row, title, or tab of it that holds the cell does. The pointer stays where the last mouse event put it, so a later step that scrolls, resizes, or changes the page moves the look to what lies under that cell.

`expect mouse-tracking none|buttons|motion` reads the mode the driver last asked the terminal for, after the last step: `none` while no visible view asks for pointer input, `motion` while one draws hover or asks for motion, and otherwise `buttons`, which covers presses, releases, drags, and the wheel. A scenario uses it to show that tracking is on only while a view wants it.

### Clipboard

`expect clipboard "text"` reads the last text a view asked its host to put on the clipboard and the session wrote, as a control does when the user copies a selection. The text stays until another copy replaces it, whatever is drawn or typed between. The scenario's session writes the clipboard under the default policy, so a text over 64 KiB is denied: the statement then fails and names the reason. A failure prints a control character in a text as its escape. A text copied from a view that holds a secret is in no record, so no text matches it, and the failure does not print it.

### Time

A view that draws by the clock asks for the instant it wants to be drawn again: one instant, or beats at an interval, with or without an end. The clock starts at 0 with the first frame, and in a scenario only `wait` and `settle` move it. Nothing sleeps, so a scenario plays the same way at any speed. A view asks only while a cell of it is in sight.

`wait DURATION` moves the clock to each instant asked for before `DURATION` has passed, and then to its end. Each is one step with its own record in the trace, so `expect cost` after a `wait` reads the last of them, which draws nothing when no view asked for that instant, and passes every `<=` bound.

A tick that finishes the application ends the `wait` or `settle` there, as it ends a live program, and a statement after it fails.

`settle` moves the clock from tick to tick while some view asks for one that comes to an end, such as a notice that expires or an animation with a last frame. Beats without an end, such as a spinner's, pass on the way and do not keep it waiting. When a view still asks after 60 s of the clock, the statement fails and names what was asked for. It takes no step when nothing asks for an end.

`expect ticks` reads what is asked for now, without moving the clock. `expect ticks every 80ms` holds when the earliest tick is one of beats 80 ms apart, whether or not they end. `expect ticks at 2s` holds when the earliest is the one instant 2 s after the first frame, and `expect ticks none` when no view asks for any.

The `at TIME` of a pointer step is a time on the host's input clock, which counts double clicks. It does not move the views' clock.

### Key names

Key names follow Playwright and are case sensitive: `Enter`, `Escape`, `Tab`, `Space`, `Backspace`, `Delete`, `Home`, `End`, `PageUp`, `PageDown`, `ArrowUp`, `ArrowDown`, `ArrowLeft`, `ArrowRight`, `F1` to `F12`, or one character. Modifiers `Ctrl` (or `Control`), `Alt`, `Meta`, `Shift`, and `Super` join with `+`: `Ctrl+C`, `Shift+Tab`. A letter with `Ctrl`, `Alt`, `Meta`, or `Super` is reported in lower case, as terminals report it, so `key Ctrl+C` is the key `c` with Control. An unknown name is a parse error that lists the accepted ones.

### Sizes

| Size | Meaning |
| --- | --- |
| `desktop` | 80x24. |
| `mobile` | 40 columns at the height the app's content needs. An app whose content grows to any height it is offered has no such height, and the scenario fails at its `size` line with an error that names `mobileScreen`. |
| `mobileScreen` | 40x16, for apps that fill the screen. |
| `WxH` | Any size, both numbers at least 1. |

### Locators

A selector, written `SEL` above, is a list of `key=value` words that choose nodes in the app's view tree: `type=Text` (the short type name, without module or generics, including framework-private names such as `_LayoutContainer`), `layout=_FrameLayout` (the short name of the algorithm of a `_LayoutContainer`, which is what `frame`, `padding`, and an app's own `Layout` are; `layout=_PaddingLayout` is `padding`), `role=row` (the node's role, exactly: a described view's, such as `row` for an `HStack`, `col` for a `VStack`, `spacer`, or `rule` for a `Divider`, or for a leaf or an app's own view its short type name with leading underscores dropped and its first word lowercased, a leading acronym being one word, such as `text`, `zStack`, `urlBar` for `URLBar`, or `ids` for `IDs`, and for an app's own `Layout` the layout's type, such as `myGrid` for `MyGrid`; the library's view lists, slots, modifiers, identity wrappers, `frame`, and `padding` have none, so `role=` never matches them; an app's `struct Row` has the role `row` as an `HStack` does, so `role=row` matches both and a locator that needs one says more, such as `type=Row`), `label="Save"` (the node's label, exactly: a described view's, or for a `Text` the text it shows; glyphs a view draws, such as a divider's line, are never a label), `id=a` (the id the app gave the node, the `X` of `.id(X)` or of a `ForEach` key, or else the node's full identity path, `id=root/index(2)/id(catalog)`), `focused=true` (the node that holds focus; `focused=false` every other node), `focusable=true` (the nodes that ask for focus, whether or not they are in the focus order; `false` the rest), `text="Submit"` (the text the node itself shows on screen contains `Submit`: a substring of the cells of its own leaf, so a container has none, and text that a later layer paints over does not match; `text="atus"` finds `status` under an `OK` that covers its first two cells, and `text="OKatus"` finds nothing), and `nth=2` (the zero-based pick among the matches, in tree order). A key with an empty value (`text=""`) is a parse error. Every word narrows the match. A selector that matches nothing is a failure that names the node types and layouts present, and one that matches several without `nth` is a failure that says to add it; neither is an empty result. A selector is re-resolved at every statement. `tessera tree NAME` prints the nodes and their identities, with a container's layout in parentheses. Prefer `type=`, `layout=`, `role=`, or `id=` with a user id to an `id=` path that names a framework-private node.

A kind that draws several things in one run of cells lists them as `parts`, and a selector matches a part as it matches a node: `role=tab label=Checks`, `role=menuRow label="Open…"`, `role=tableRow label=billing`. A part has an `owner`, the node of the kind that draws it, a `type` of `part`, a `path` of the owner's with `#role(index)` added, a `frame` and `clip` in screen cells (the clip is the owner's clip cut to the part's frame), the `label` the kind shows for it, `props`, and `press`, the screen cell a click on it presses (absent when other targets of the kind cover every cell of the part, so a click on it fails), and `pressEvent`, the name of the event a click on that cell sends the owner, its release's where the owner acts on the release, as a table's buttons do (in a `dump` and for `check` only, as reading it asks the owner about every part); it takes no focus and no event of its own. A part names the one cell a press on it lands on, a cell of it that no other target of the kind owns (the cells of a table row outside its buttons, a tree row's label, a tree fold's chevron), so `click` presses that cell, never the middle of the part, and the owner receives the press; a click fails when that cell is outside the clip or another view covers it. `expect hit X,Y SEL` with a part for `SEL` requires `X,Y` to be a cell of the part's clip and the owner to be the view the press reaches. `nth` counts in the order `tree` lists, each node followed by its parts. The roles are `tab` and `tabArrow`, the chevron of a strip too narrow for its tabs (labelled `previous` or `next`) (Tabs); `menuTitle` and `menuRow` (MenuBar); `navPill` and `navItem` (Nav); `pagerArrow` (labelled `previous` or `next`), `pageSlot` (labelled with the page number) and `moreChip` (Pagination); `crumb`, `foldChip`, and `foldRow` (Breadcrumb); `headerCell` (labelled with the column's head) and `tableRow` (labelled with the row's id; a disabled row is a part with `disabled: true` in its `props`, and a click on it does nothing) (Table); `treeRow` and `treeFold` (Tree). A list row (`item`) and a button of a group (`button`) are nodes of their own, so they have no parts. A step that needs one part among several of a role, as a page shows several pagers, says `nth`; a part a kind does not draw now, such as the rows of a menu that is closed, is not listed.

### The projection

`dump` and `check` read the projection: the app's view graph as of the last completed step, joined to the screen that step drew. It is sorted-key JSON with a `version`, it holds no reflected type name and no duration, and two runs of a scenario give the same bytes. A node has its identity `path`, `parent`, `children`, `depth`, `paintOrder` (its position among its parent's children, which is the order they paint in), `type`, `module` (the module that declares the type, such as `TesseraLayout` for a `VStack` or the app's own module), `layout` (when it has one), `role` (when it has one), `label` (when it has one), `props` (for a described view, each value written as text, such as `cells(1)` or `{title: "Name", width: cells(8)}`), `proposal` (the size it was offered; an axis nobody constrained is left out), `measured`, `frame`, `clip`, `needsLayout`, `needsRender`, `environmentOverrides`, `handlerKinds`, `requirements`, and, for a leaf, the `text` it shows. Each node also has `focusable` (the view asks for focus) and `focused` (the graph's focused view is this node), and in a `dump` a node whose view asks for presses has `pressEvent`, the name of the event a click on the middle of its clip sends it. The top level adds `declarations` (in a `dump`: every key a visible view declares, whether or not the legend lists it, or while a view captures input, as an open menu does, that view's keys alone: its `key`, `label`, the `node` that declares it, the name of the `event` it sends, the routing `stage`, which is `program` for a key the program declares, and the `handler`, the view routing hands the key to first, left out when the graph answers the key itself), `parts` (the parts of the views, listed as nodes; see [Pointer](#pointer)), `focus` (`order`, the identity paths of the focus order, and `focused`, the identity path of the focused view, left out when none is), `pass` (the step the projection is of: 0 is the first frame and each event adds one), `requirements`, `screen` (`columns`, `cursor`, `rows`, and `styles`, the runs of non-default style), and `statistics` (the pass's counters and its `invalidationReasons`). The projection is for reading and is free to change; its `version` says when.

### State

A kind that owns state (a list's cursor, a field's text) names what tools should see of it, and the projection carries that as the node's `state`: an object of names to values, written as text the way a description writes a value (`2`, `true`, `[a, b]`, `"a string"`). A node whose view names no state has no `state` key. `tessera tree` ends the line of such a node with `state={cursor=2, selected=[a]}`, the names in sorted order.

`expect state SEL KEY VALUE` reads the state `KEY` of the one node `SEL` selects, among the nodes that hold state, and compares its value with `VALUE`, the rest of the line written exactly as `tree` and `dump` write the value (`2`, `true`, `[1, 2]`, `["a", "b"]`, `"a string"`, `name(top)`). A trailing `# comment` ends the value as it does any statement, while a `#` inside quotes or a `[…]` is part of it. Quotes and spaces in it are part of the value and compared as printed, so a string is written with its quotes and the line needs no shell quoting; the selector words come first and a selector with spaces quotes them as everywhere else (`label="Tag box"`). A mismatch fails with the actual value (``state `cursor` of `root/index(0)` is 2``); a node with no such state names the state it does hold, and a node with none says its view names none. The statement reads the last completed step. A trace record has `state` when the step changed any: for each change the `node`, the `key`, and the value `from` before and `to` after, for the nodes that were in the tree both before and after the step.

The legend a `KeyLegend` would draw is in the projection too, as `legend`: one entry for each key it lists at this frame, with the `key`, its `label`, the `node` that declares it, whether the declaring view `drawn` it itself, and, when routing offers the key to a view, the `handler` node and the `stage` at which routing reaches it. `legend-keys-handled` reads those entries, see [Checks](#checks); it counts a key as handled when the first view routing offers it to is the view that declares it, because whether that view then takes the event, or an earlier one declines it, is its own code and is known only by pressing the key. Where the program binds a key that a row of a closed menu takes first, the entry is the row's: its label, and the menu as its `node`. While a visible view captures input, such as an open menu, routing offers every key but Ctrl-C to that view alone at the stage `inputCapture`, and the legend lists that view's keys alone, so the rule passes while the menu is open.

### Checks

`check` runs invariant rules over the projection. Each rule is a pure function that returns violations, each with the rule's stable kebab-case id, the node at fault, and what is wrong. `check` alone runs every rule; `check RULE...` runs the rules it names, in the order given.

| Rule | Severity | Catches |
| --- | --- | --- |
| `no-dirty-after-pass` | error | a node still marked for layout or rendering after the pass that drew the screen |
| `frame-inside-clip` | warning | a leaf whose frame reaches past its clip, so some of its content is not drawn; leaves under the library's `ScrollView` and `Carousel` are skipped, and an app's own type of either name is not one |
| `measured-within-proposal` | error | a node that measured more than the size it was offered on a constrained axis; a node that was never placed is skipped |
| `siblings-disjoint` | error | two children of one container that show a cell in common (a child shows its frame clipped to its clip), such as every `ForEach` item on one frame; the library's `ZStack` is exempt (an app's own type or `Layout` named `ZStack` is not), as is a `Carousel`, whose rings lie under its slides, and a `Questions`, whose written answer is typed over the line its figure keeps for it, and the ring of a `Split`, which stands around its panes, and so are the layers a `ForEach`, an `if`, or a group of views builds under one, since layout looks through a list to the container that places it |
| `requirements-aggregate` | error | a terminal requirement that a node asks for and the graph does not request, or one the graph requests that no node asks for |
| `exactly-one-focus` | error | more than one node flagged focused, a flagged node that is not the graph's focused view, or a focused view no node is flagged for; no node focused passes |
| `focus-resolves` | error | the graph's focused view, or a view of its focus order, that is not a node of the projection |
| `scroll-offset-within-content` | error | a node whose state shows `scroll`, `content`, and `viewport` (or `scrollColumns`, `contentColumns`, and `viewportColumns`) with an offset outside `0...max(content - viewport, 0)`; a node that shows all three keys of an axis is judged on it, a node that shows fewer is not |
| `focused-visible` | warning | a focused node whose frame cut by its clip shows no cell, so focus is where the user cannot see it; a focused view scrolled out of sight keeps focus, so this can be on purpose, and it is not reported when the node, or a node that holds it, shows `wheeled` as `true` in its state, because the user scrolled it away |
| `selection-visible` | warning | a focused node that shows a cell and whose state shows `selectedRow`, `scroll`, `viewport`, and `wheeled`, with the selected row outside the viewport's rows (`scroll` up to `scroll + viewport`), or drawn on a line its clip cuts; the row is drawn on the frame line `viewportLine` (a state key, 0 when not shown; a table with a header shows 2) plus its distance from `scroll`; not judged when the node's own `wheeled` is `true`, or when its state does not show `wheeled`; when a scroll view that holds it shows `wheeled` as `true`, only the clip is not judged |
| `tab-cycle-terminates` | error | a focus order Tab cannot cycle through: a view listed twice, a view that does not ask for focus, a view that shows no cell and that no scrolling can bring into sight, or a focused view that shows a cell and is not in the order; an empty focus order passes |
| `unique-collection-ids` | error | two children of one collection with the same id, such as two `ForEach` items keyed alike; the violation is on the collection and names the id and how many children carry it. It reads the ids the graph keys children by, so a repeat a kind holds only in its own state is not seen |
| `presses-have-keys` | warning | a part, or a view that draws no parts, that a press acts on and no key reaches: the view the press goes to is not in the focus order and does not hold the keys of an open layer, as an open picker with a search does, and no key that it or a view inside it declares, and that routing hands to the declaring view, sends an event of the press's name; a key routing hands to a view around the declaring view counts when that view declares the same key and the declaring view is the first inside it to declare the key, as a button group presses the first of its buttons with the key. Events match by name only: `[` and `]` count for every tab, as each sends `select` as a press on a tab does, and a key that reaches a part by another event does not count, so a pager's next arrow beside a table is flagged though the table's Page Down turns the same page, and a button inside a view that captures input, such as a confirm's, is flagged though the capturing view declares the button's key and sends it under its own event name. A key declared around the view and not inside it does not count. A key that sends the event from a view counts for every part of that view whose press sends that event, so a keyed tab counts for every tab. A press that sends `consume` changes nothing and is skipped. While a view captures input, only presses on or inside it are judged. Parts of one view, one role and one event are reported once, on the view, with the first as the example. The message names the keys the program declares on or around the view, whose code the rule cannot see into |
| `legend-keys-handled` | error | a key the `KeyLegend` lists that the view it names never sees: the graph answers it by moving focus (Tab and Shift-Tab while any view takes focus), or routing offers it first to another view, such as an earlier focusable view that declares the same key or a focused view that takes typed characters without declaring them; the message names the key, the declaring view, and the view that takes it |

An error fails the statement (exit 1) and names the rule and the node in the failure's `rule` and `node`. A warning does not fail a bare `check`: it is listed in the statement's observation and, in the text form, under the scenario's `PASS` or `FAIL` line as `line N: warning RULE NODE: DETAIL`, because what it flags can be meant: content clipped on purpose, a focused view scrolled out of sight, a control a kind offers only to the pointer. Naming a rule asks for it to hold, so `check frame-inside-clip` fails on a warning. Every `check` writes an observation that names the rules it ran, so a pass is never silent.

A rule can fire by contract. A fixed `frame(width:)` is wider than the width its parent offered. A scenario that shows such a thing on purpose names the rules that must hold (`check no-dirty-after-pass siblings-disjoint`), and a bare `check` covers an app that clips nothing. A body of several views with no container around them (`Text("a"); Text("b")` as a view's body or at the root) is placed on one frame by the library's own placement, so `siblings-disjoint` reports it, and that is a true positive: put the views in a stack. Only the library's own lists are looked through, so a view of your own that is named `ForEach` is an ordinary view. `tessera check NAME [SIZE]` runs every rule over an app at a size with no input.

### Cost

`expect cost NAME<=N…` says that the last step took no more than N of each counter named: `bodies` (view bodies evaluated), `bytes` (bytes the frame wrote to the terminal; 0 when nothing was drawn), `measures`, `placements`, and `renders` (leaf nodes painted). The step is the last event the scenario delivered (a `type` of several characters is several events) or the last tick of a `wait` or `settle`, or the first frame before any. `NAME>=N` says that it took at least N, which is how a scenario says the step it bounds is not an empty one. Both are written without spaces, and no count is compared exactly: the counts are the library's work, they fall when the library does less of it, and a bound that is not exact stays true across that change. A failure names the step, the counter, and every count, so the next bound can be written from what the step took.

### The trace

A run can write what each step did. `tessera run --trace DIR` writes one JSON line per step for each scenario to `DIR/PATH.trace.jsonl`, and `tessera launch` writes the file the environment variable `TESSERA_TRACE` names. A record has `seq` (0 is the first frame), `event` (a `key`, `paste`, `resize`, or `mouse`, spelled as the statement spells it, a `mouse` event with its `kind` (`press`, `release`, `drag`, `move`, or `scroll`), `button` or `direction`, `position` (`COLUMN,ROW`), `modifiers`, and `at`, its time in whole nanoseconds when the step gave one (a mixed queue of keys and mouse events keeps each event's own time), a `focus` with the `node` that was given focus, or `focusGained` or `focusLost`, which a live terminal sends and no statement says yet; an `event` statement is `event` with the `node` that received it, its `name`, and its `value`; a `tick` is the clock moving to `at`, in whole nanoseconds since the first frame; any other event, such as a terminal reply, is `other`), `drew`, `reasons` (why the frame was drawn: the library's invalidation reasons, such as `layoutViewportChanged` for a resize), `nodes` (the identity paths added, changed, and removed), `rows` (the screen rows whose text changed), `cost` (the counters `expect cost` reads), `dispatch` (one entry for each key, paste, or mouse event the step routed, absent when none: the `event`, its `disposition`, `handled` or `ignored`; the node that took it, `handledBy`; the `stage` that took it, `inputCapture`, `focused`, `ancestor`, or `declared` for a key or a paste, `hit`, `ancestor`, `captured`, `outside`, or `near` (a button pressed from the blank row beside it) for a mouse event, or `focusMove`; the `described` event the node received; and the `path` of every node offered it, in order, which `replay` does not compare), `focus` (each move of focus the step made, with `from`, `to`, and its `cause`; absent when there were none), and a `version`. A live session's step also takes the events already waiting behind its event and draws one frame for all of them; those are its `queued` list, absent when there were none, and its `cost` and `reasons` cover all of them. `tessera replay FILE --app NAME` delivers a trace's events again, a step's queued events in one step, and fails any step whose queued events, reasons, nodes, rows, or cost differ from the recording; the bytes a frame wrote are not compared, because they depend on the terminal. A trace that holds an `event`, a `focus`, or an `other` event, or a mouse event recorded before version 4, which kept no cell or time, cannot be replayed, and `replay` refuses it (exit 2) before it runs anything. `replay` also fails a step whose routing or focus moves differ from a recording of version 3 or later, and a mouse event is replayed with the time it was recorded at, so its click count is the recorded one. The trace is free to change with its `version`; `replay` reads versions 1 to 7.

A record has `copied` when a view asked during the step for text to be put on the clipboard: the `text`, whole, as a `paste` keeps its own, and the `result`, `sent` when the terminal was sent it and otherwise why it was not (`disabledByConfiguration`, `nestedTerminal`, `payloadTooLarge`, or `failed` for a write the terminal did not take). The `text` is left out when the view, or one that holds it, says before or after the step that it holds a secret, and when the view is in the tree at neither time.

`replay` also fails a step whose state changes differ from a recording of version 5 or later, which is the first to hold the `state` of a step; an older recording promises no state, so replay does not compare it.

It fails a step that copies another text than a recording of version 6 or later, the first to hold `copied`. It does not compare the `result`, which depends on the terminal and its session.

Version 7 is the first to hold `tick` steps and `advancesClock`, which is `true` on a step of a live session whose event times moved the views' clock. A replay moves the clock at the same steps, so the views draw the same frames.

### The `term` header

`term` says what kind of terminal the app runs on, and nothing about the machine running the scenario.

| Option | Meaning |
| --- | --- |
| `colors=none\|16\|256\|true` | The colour level the session renders with. `none` when omitted: plain cells. |
| `glyphs=unicode\|nerdfont\|ascii` | The glyph family the views draw in. `unicode` when omitted. `nerdfont` draws the icons that have a Nerd Font codepoint as that private-use glyph and one blank cell, and every other family as `unicode` does. `ascii` draws every border, rule, and other glyph family in its ASCII form, so a frame of ASCII text holds no byte above `0x7E`. |
| `theme=light\|dark\|probe\|COLORS` | The colour scheme the harness reports when the session asks the terminal for its colours (OSC 10, OSC 11, and OSC 4 for slots 0 to 15). Without a `theme` the colours are unknown: the harness answers no colour query, as a terminal that cannot report colours does. `probe` needs `colors=true` and reports a palette in which every style role resolves to a colour of its own, so a cell's colour names the role that drew it; see [Pictures](#pictures). |
| `motion=on\|off` | Whether the person at the terminal lets things move for looks. `on` when omitted. `off` starts the session with `TESSERA_REDUCE_MOTION` set, so a spinner keeps its first frame, a shimmer has no band, a skeleton neither sweeps nor pulses, and a rate goes to its value at once; a timer, a `TimelineView`, and a toast still ask for their instants, and a view's `reducesMotion(_:)` still wins. |

The harness answers colour queries itself, from these fixed values and never from the virtual terminal's own defaults, so a golden does not depend on any real terminal's palette. `dark` reports foreground `#d4d4d4` and background `#1e1e1e`, `light` reports `#1e1e1e` on `#ffffff`, and both report xterm's default values for slots 0 to 15; a list reports what it says. The harness always answers the primary device attributes query, so a probe round ends at once instead of at its timeout, and ignores every other query.

### Pictures

A scenario can check how a screen looks, not only what it says.

`expect cell ROW,COL WORD...` asserts the style of one cell. A word is `bold`, `dim`, `italic`, `underline`, `reverse`, `strikethrough`, `fg=ROLE`, or `bg=ROLE`; the cell must have every word named, and may have more. `default` says the cell has no style at all. `ROLE` is a role of [the design tokens](../../docs/design/tokens.md), such as `fg=success` or `bg=selection.fill`, and only `term colors=true theme=probe` tells roles apart (text in the terminal's default foreground is `fg=primary`, a label on a `solid` fill is `fg=contrast`, and `fg=default` still names the default foreground), so a colour word under any other terminal is a parse error. A failing cell lists the style it has: `expect cell 0,0 fg=error` on a cell drawn in `success` fails with ``cell 0,0 (`+`): the cell is `fg=success`, missing `fg=error` ``, then the words expected and the style the cell has.

`expect wireframe PATH REF [at SEL]` compares the screen with a wireframe fence of a design page, cell for cell. `PATH` is the page's path from the repository root, `REF` is the fence's `id` or its position among the page's `wireframe` fences (counted from 0), and `at SEL` compares the frame of the one node `SEL` selects instead of the whole screen. The failure names the first cell that differs and shows the expected and the actual row. A fence with a `── style ──` grid and a `── legend ──` under its text also compares each cell's style, and then needs `term colors=true theme=probe`. A fence that a scenario or a test pins this way is _pinned_; `tessera conform` lists which fences of a page are pinned and which are held.

`tessera run --svg DIR` writes the screen of every `shot` as `DIR/PATH/NAME.svg`, and `tessera shot NAME --svg FILE` writes one app's screen. The picture is the same bytes for the same screen: a cell is 10 by 20 units, a box-drawing line, a block, a half-block cap, a scroll mark, a shade, and an underline are rectangles on the cell grid so no font can misplace them (a rounded corner and a Powerline separator are paths, and every edge of a light line, a block, and a shade is a whole unit, so they are exact in any converter), the rest is `<text>` with one element for each word and each glyph outside ASCII, each starting on its column with a `textLength` of its cells, and nothing carries a time or an id. Colours are those of the terminal the picture is drawn in: for `run`, the one the scenario's `term` header names, so a probe run draws each role in its own colour and a scenario without `colors=` draws none; for `shot`, a dark terminal with true colour (`term colors=true theme=dark`), in which the app starts a second time, so the picture can differ from the printed text where the app draws differently with colour. Each word starts on its column; the shapes of the letters come from the converter's font, and `rsvg-convert` ignores `textLength`, so a word drifts from its column as far as its font's advance differs from a cell: under a cell in 20 letters with Menlo, DejaVu Sans Mono, Liberation Mono, or Courier New, the first four of the stack, and more with a font of another advance, as Consolas is (its letters end 1.7 cells short in 20). An underline is a straight line even where it is curly, at the 17th to 18th unit of the cell's 20.

`tessera conform PATH... [--pins DIR]... [--scenarios DIR]` reads the design pages under each `PATH` and reports, in JSON or text, every wireframe fence as pinned (with the `FILE:LINE` of each `expect wireframe` step of a scenario that parses under a `--pins DIR`, which may repeat and defaults to the current directory, or under `--scenarios DIR`) or held, matching a pin to its page by the file its path resolves to. It exits 1 when a page whose `status` is `implemented` holds a fence, when a pin names a fence its page does not have, or when a scenario under `DIR` does not parse.

## Goldens

`shot NAME` takes the screen after the statements before it and compares it with two committed text files, its goldens. For a scenario `counter-basics.scn`, they are in a directory named like the file without its extension, beside it: `counter-basics/NAME.txt` and `counter-basics/NAME.grid.txt`. A shot name is letters, digits, `.`, `_`, and `-`, and is unique within its scenario ignoring case: goldens are files, and the file systems CI runs on (macOS and Windows) fold case, so `shot a` and `shot A` in one scenario is a parse error.

`NAME.txt` is the screen as text: every row with its trailing spaces removed, trailing empty rows dropped, rows joined by `\n`, and one `\n` at the end. A wide grapheme is one character in its row, so `東京` reads as two characters over four columns. `NAME.grid.txt` is the same screen as the catalog's styled grid: three sections, `── chars ──` (the rows of `NAME.txt`, and below them an empty row for each blank row that has a style, down to the last styled row, so a background below the text is not lost and the grid never has more style rows than chars rows), `── style ──` (one letter under each cell the row's characters cover, `.` for the default style, trailing default cells left off, so a screen with no styled cell has no style rows), and `── legend ──`, which names each letter in reading order (`A  fg=#ff0000 bold`). A grid has 62 letters (`A-Z`, `a-z`, `0-9`), one for each distinct style; a screen with more fails its `shot` as a harness error (exit 3, in both modes), and does not write a letter that names two styles. A colour is spelled `#rrggbb` or `indexed(N)`, and an attribute is one of `bold`, `dim`, `italic`, `underline` (`underline=curly` and the other styles when it is not a single line), `reverse`, and `strikethrough`; hyperlinks are not in the grid. Text goldens are the only artefacts a scenario run commits.

- **Drift fails.** If the screen differs from a golden, the `shot` statement fails with the first differing row of the first golden that differs (the text before the grid), the expected and actual text of that row, and the whole screen. Nothing is rewritten. A `shot` with no golden, or whose golden is not UTF-8 text, fails too, with a message that says what to do and no `expected`, `actual`, or `screen`, since there is nothing to compare; the screen is in the shot's observation.
- **`--record` writes goldens.** `tessera run --record` creates or replaces the goldens of the `shot` statements it runs and lists what changed. It records every `shot` the run reaches, including one after a failed expectation; the run still fails, so recording never turns a failing run green, but review the files it wrote. Never record to make a failing run pass: a failing run means the app changed, and the question is whether the change is intended.
- **LF line endings.** Goldens are LF files and are compared byte for byte. A golden checked out with CRLF fails with a message that says so, whether or not the screen has also changed, so a repository sets `*.txt text eol=lf` for its golden directories and `*.scn text eol=lf` for scenarios, as this one does in `.gitattributes`. A library rendering change (a widget drawing differently) drifts goldens like any other change; the release notes say so.

## Reports and exit codes

Each scenario produces one report, printed for a person or as JSON. `tessera run` writes the human form when standard output is a terminal and one JSON object otherwise; `--pretty` and `--json` force either.

```text
PASS Examples/Scenarios/counter-basics.scn
FAIL Examples/Scenarios/split-looks.scn
  line 22: shot narrow
    shot `narrow` differs from `Examples/Scenarios/split-looks/narrow.txt` at row 4: …
    expected: │ ▌ Old Mole  │ The old mole at dusk  │
    actual:   │   Old Mole  │ The old mole at dusk  │
    screen:
      0| s Style hairline   l Layout nested
      …
```

```json
{"command":"run","exitCode":1,"scenarios":[{"failures":[{"actual":"…","expected":"…","line":22,"message":"…","screen":["…"],"statement":"shot narrow","verb":"shot"}],"observations":[{"line":22,"lines":["…"],"name":"narrow","verb":"shot"}],"passed":false,"scenario":"Examples/Scenarios/split-looks.scn"}]}
```

The object has `command`, `exitCode`, and `scenarios`, one report per scenario in the order they ran. A report has `scenario` (the file's path, as the command was given it), `passed`, `failures`, and `observations`, plus `recorded` when `--record` wrote goldens (a list of `{"change": "created" or "updated", "path": …}`, a shot's two files each listed) and `seconds` (one per run) under `--timing`. A failure has `line`, `statement`, `verb`, and `message`, plus `expected`, `actual`, and `screen` when the statement compares values (`expect text`, `expect screen`, `expect node`, `expect cost`, and a drifted `shot`), and `rule` and `node` when a `check` rule did not hold. A failure that belongs to a file or a command rather than to a line (a path that is not a scenario, a file that cannot be read, a name registered twice) has `line` 0 and an empty `statement`, and a `repeat` failure has `line` 0 and `--repeat N` as its `statement`. An observation has `line`, `verb` (`shot`, `tree`, `dump`, or `check`), the `lines` it saw, for a shot its `name`, and for a `dump` the `projection` object in place of lines. Fields are sorted by name, and nothing in the output varies from run to run, so two runs of the same scenarios give the same bytes; only `--timing` adds numbers that differ.

A scenario that does not parse is not run. Its report is one failure with `verb` `parse`, the line, the offending `statement`, and the message; the human form prints it as `FILE:LINE: error: message`. The first error ends the parse, so a file with several mistakes reports them one at a time.

A failure's `verb` says what kind it is, and so what a command exits with:

| Exit | Meaning | Failure verbs |
| --- | --- | --- |
| 0 | Every scenario passed. | None. |
| 1 | An expectation did not hold. | The statement's own verb (`expect text`, `expect screen`, `expect node`, `shot`), `size` (the app cannot take the size), and `repeat` (a run differed from the first). |
| 2 | A scenario did not parse, or a path is not a scenario, or the command line is wrong. | `parse`, `usage`. |
| 3 | The harness failed: a name registered twice, a host that could not deliver an event, a golden that could not be written. | `harness`. |

When several apply, the highest wins. `--repeat N` runs each scenario N times and adds a `repeat` failure for each run whose report differs from the first, which is how a nondeterministic app shows up.

## Not yet expressible

These forms are part of the language's design and the harness cannot honour them yet. Each one is a parse error that lists the accepted statements, never a statement that is skipped. A scenario that uses one fails loudly on a harness that does not have it.

| Form | Waits for |
| --- | --- |
| `expect node SEL count N` | a later release of the locator language |
| `shot NAME SEL` | region shots, with catalog conformance |
| `tree SEL` | a later release of the locator language |
| `term keyboard=` | key routing that depends on the protocol |

## Stability

Tessera 1.0 promises a small surface to app authors and their CI, and leaves everything else free to change.

Within a major version these stay as they are:

- **The grammar.** Every statement, header key, `term` option, locator key, key name, and check rule id in this file keeps its syntax and meaning. Additions are additive, and an unknown statement stays a parse error (exit 2), so a scenario that uses a newer statement fails loudly on an older harness. `type=` values are public view type names, and `layout=` values are the names of an app's own `Layout` types; framework-private names (`_LayoutContainer`, `_FrameLayout`, `_PaddingLayout`) are not covered.
- **The exit codes**: 0 pass, 1 an expectation or check failed, 2 a usage or parse error, 3 a harness error.
- **The JSON report's fields.** Fields are added, never removed, renamed, or retyped, and consumers ignore fields they do not know.
- **The commands and flags**: `apps`, `launch`, `run`, `shot`, `tree`, `hit`, `check`, `coverage`, `replay`, `conform`, and `help`, with `--record`, `--repeat N`, `--timing`, `--json`, and `--pretty`.
- **The golden file formats.** `NAME.txt` and `NAME.grid.txt` keep their format, so a harness upgrade alone never drifts an app's goldens.
- **The check rule ids.** A rule added in a minor version runs when named and joins bare `check` only at the next major.

Free to change in any release, each carrying a version field where it has a schema: the node tree text that `tree` prints, the projection that `dump` prints, and the trace with `--trace`, `TESSERA_TRACE`, and `replay`; the numbers `expect cost` compares (its syntax is promised, the counts are the library's work); SVG and PNG pictures, `coverage` output, `conform`, and the live-inspection socket protocol.
