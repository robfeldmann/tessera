---
kind: view
status: implemented
wire: button
swift: Button
page: Input
group: input
milestone: 2
cells: drawn
described: true
props:
- actions
- busy
- disabled
- icon
- keys
- on
- size
- text
- variant
---

# Button

The thing a person presses to make something happen. It names the action, may put an icon ahead of the name, and shows which key would do it without the pointer.

How a program writes it is in the documentation of [`Button`](../../../Sources/TesseraWidgets/TesseraWidgets.docc/Extensions/Button.md).

TSP reference: `elements/input.md#button`.

Focus passes over buttons: it moves among fields, lists and panes; a button is reached by the key it declares, which it draws after its label, and by the pointer. The key and the click send the same described event, `click`, to the button's `receive`, so an app handles one event whichever way the user chose. The key sends it at once; a click sends it when the pointer is let go on the button, so a press is taken back by dragging off ([Letting go on a button](../guide.md#letting-go-on-a-button)). A button with no key is reached by the pointer alone (see [Keys](#keys)). A button that a terminal draws itself reaches the program in every kind that has one, a menu's row included, whether or not Tessera's own menu is open. An unknown or disabled one is ignored.

## Anatomy

One row: the caps, the icon and one blank cell when there is an icon, the label, and the key two cells after the label, all inside the caps.

```wireframe 14x1 id=anatomy
▐↻ Refresh  r▌
```

```text
Callouts (14x1, 0-based):
1. r0 c0-c13   Button -- the whole button, caps included: the hit target
2. r0 c0, c13  Caps -- the ends, `caps.squared` from the [caps](../tokens.md#caps) tokens, in the fill colour
3. r0 c1       Icon -- `repeat` from the [icon catalog](../tokens.md#icon-catalog), one blank cell before the label
4. r0 c3-c9    Label -- the text, a verb in sentence case
5. r0 c12      Key -- the declared key, two cells after the label; the button binds it
6. c0-c13      Beside -- the blank row directly above r0 and the one directly below it, which draw nothing of the button and take a click for it where the app asks
```

### Shape

Every look is one row high and only as wide as what is in it, whatever room there is. The label is chrome: it never wraps and never truncates, and a button narrower than its content is not drawn narrower; a row too narrow for its buttons clips them at its edge, so a screen that must fit its actions puts them in [`Buttons`](buttons.md), which drops whole buttons by priority instead.

| Look           | Drawing                                    | Why it reads without colour           |
| -------------- | ------------------------------------------ | ------------------------------------- |
| `primary`      | `▐Deploy  ⌘ ⏎▌`, a solid fill              | the label is reversed and bold        |
| `default`      | `▐↻ Refresh  r▌`, a quiet raised fill      | brackets around a plain label         |
| `quiet`        | `More`, the bare label                     | no caps                               |
| `danger`       | `▐Delete▌`, a tinted fill in `destructive` | as `default`: the verb carries it     |
| pressed (`on`) | `▐Follow▌`, a tinted fill in `accent`      | the label is reversed, not bold       |
| disabled       | `[Cancel]`, a dim label in dim brackets    | brackets, icon, label and key are dim |
| disabled quiet | `More`, the bare label, dim                | no caps, as enabled: the label is dim |
| busy           | `▐⠋ Saving▌`, its look's fill              | the spinner frame                     |
| icon only      | `▐⋯▌`                                      | as its look; the icon is the label    |

`primary` and `danger` are the looks of the two roles, `.primary` and `.destructive`, given when the button is made: `Button("Delete", role: .destructive)`. `default` and `quiet` are styles, `.automatic` and `.plain` of `buttonStyle(_:)`, set on one button or on anything that holds buttons; a menu's trigger and a table's buttons take it too. A role wins: a `danger` button under `.buttonStyle(.plain)` draws and is sent as `danger`. The buttons that a view of Tessera draws itself, those of a [confirm](../widgets/confirm.md) or a [toast](toast.md), keep the looks their pages give.

- **Busy.** A spinner stands where the icon stood; with no icon, or with an icon the charset has no glyph for, the key's, since a busy button ignores its key; with neither, it leads the label and the button grows by two cells. A busy button sends nothing and takes its key without the key legend listing it, whether or not the key is drawn.
- **Copy.** Copying a button writes `[Label]`, as the reference does.
- **A button that copies.** The `Copy` button of [Code](code.md#a-copy-button), [Diff](diff.md#a-copy-button) and [Stacktrace](stacktrace.md), and the `copy` action of a [Message](message.md), read `Copied` behind a check mark for two seconds after a copy, by click or by key, and then `Copy` again; a second copy starts the two seconds over. The word says that the text was sent to the terminal: a terminal confirms no clipboard write, so it does not say that the clipboard holds it. A copy the host refused, of a text too long for it or with no clipboard to write, changes nothing. `Copied` is one of the library's replaceable words.
- **Disabled.** A disabled button has no fill. Where an enabled button has caps of its own, whatever its look, the disabled one draws `[` and `]` in their place, in every charset and every colour tier, and the brackets, icon, label and key all draw in `disabled`. The brackets are one cell each, as the caps are, so the disabled button is exactly as wide as the enabled one and nothing moves when it enables. Beside an enabled button's chip it reads as an empty slot, where the look has a fill; where it has none, as `default` has none without colour, the two are brackets around a label and dim ink alone tells them apart. A disabled `quiet` button has no caps to replace: its icon, label and key draw bare in `disabled`, as wide as the enabled one. A disabled button in a joined [`Buttons`](buttons.md) group has no caps of its own either, since the group's caps end the group: it is a segment of the group's fill, and its icon, label and key draw in `disabled` on that fill. A button that is both pressed and disabled draws as disabled, in brackets. The buttons that [Questions](questions.md) draws in its `steps` look are the one exception: where a fill still shows the button, its ends are blank, since brackets are keys there. Its reason, when `disabled` is a string, is kept as its tooltip, shown on hover as `help` is.
- **Icon.** The icon takes its Unicode glyph from the [icon catalog](../tokens.md#icon-catalog) and one blank cell before the label. An icon with no glyph in the charset draws nothing and takes no cell; an icon-only button whose icon has no glyph draws its `title` (`help`) as its label, so it never draws as empty caps.
- **Key.** The key draws two cells after the label, in the glyphs of [KeyCaps](kbd.md), one cell between the keys of a chord (`⌘ ⏎`, `⇧ ⇥`, `esc`) and no keycap fill; a one-letter key draws lower case, as the [keys](../tokens.md#keys) tokens say. A button shows one key; when it declares more, the first is drawn and every one is declared.
- **Size.** `sm` and `md` draw alike: a button is one row at either size, which is the least a button can be. The reference's sizes differ by 6 px of height and 2 px of padding, less than a cell.

### Keys

A key shown on a button is bound by the button: pressing it sends the button's `click`, wherever focus is, unless a view that captures keys is open. This is unlike an [Item's](item.md) hint, which shows a key the program binds. A button takes no focus, so its key is always on offer: a view that takes focus is offered the keys it declares only while it or a view inside it has focus, and a view that captures keys takes every key and only its own are declared. A visible [`Buttons`](buttons.md#fitting) group declares the keys of the children it dropped and passes each to its child. A button a scroll view alone has scrolled wholly out of sight keeps its key, offered after every visible view, so a visible view that declares the same key takes it first, and before the program's `keyBinding`s, but never a key a scroll view that holds it declares while its content overflows, such as Page Down: the scroll view keeps that key until the button is in sight; a button clipped wholly out of sight by anything else declares no key, as no other view out of sight does but the focused one; a button clipped in part keeps its key. The [key legend](../widgets/key-legend.md) reads the keys declared now: it leaves out a key a visible button already shows and lists the key of a button a group dropped or a scroll view scrolled away, so every declared key is on screen once. A button with no action still declares its key and takes it, so the key does nothing; only a disabled button gives its key up, where a list or a table gives up any key nothing reads.

A button with no declared key draws no key, here `Logs`, and is reached by the pointer only; `tessera check` reports it as an action the keyboard cannot reach, so an app gives it a key or puts the same action under a key elsewhere. The alternatives are under [Open questions](#open-questions).

The catalogue's `Deploy` declares Cmd-Enter, which a terminal delivers only under the kitty keyboard protocol; it is drawn because it is the catalogue's data.

```wireframe 80x5 id=keys-80
Deploy vale-api 1.4.2 to production?

▐Deploy  ⌘ ⏎▌  ▐↻ Refresh  r▌  ▐Logs▌

↑↓ move · ⇥ next pane · q quit
```

```text
Callouts (80x5, 0-based):
1. r2 c0-c12   Deploy -- the primary action, its key `⌘ ⏎` on the button
2. r2 c15-c28  Refresh -- a default button with its icon and key `r`
3. r2 c31-c36  Logs -- no declared key: reached by the pointer alone, and reported by `tessera check`
4. r4          Legend -- the screen's other keys; `⌘ ⏎` and `r` are on their buttons, so the legend leaves them out
```

```wireframe 40x5 id=keys-40
Deploy vale-api 1.4.2 to production?

▐Deploy  ⌘ ⏎▌  ▐↻ Refresh  r▌  ▐Logs▌

↑↓ move · ⇥ next pane · q quit
```

```text
Callouts (40x5, 0-based):
1. r2 c0-c36   The buttons fit in 37 cells, so nothing moves to the legend
```

### State model

The button stores nothing; every value is the app's, given again on every update.

| State      | Owner   | Type                             | Reset or clamp rule                                                                        |
| ---------- | ------- | -------------------------------- | ------------------------------------------------------------------------------------------ |
| busy       | Binding | `Bool`                           | app-owned; while true the key and the click send nothing                                   |
| disabled   | Binding | `Bool` or reason string          | app-owned; while set the key and the click send nothing                                    |
| frame      | derived | `Glyph`                          | read at render from the clock; while busy the button asks for the spinner's interval       |
| is hovered | derived | `Bool`                           | read at render from what the graph says the pointer rests on; false while disabled or busy |
| keys       | Binding | declared key chords              | app-owned; the first is drawn, every one is declared                                       |
| on         | Binding | `Bool`                           | app-owned; the button never flips it, the app does in `receive`                            |
| role       | Binding | `primary`, `destructive` or none | app-owned; a role wins over the style                                                      |
| style      | derived | `ButtonStyle`                    | the nearest `buttonStyle(_:)` around the button, `.automatic` where there is none          |

## States

The catalogue's states, drawn at 80 and at 40 columns at their natural height. Icons draw the glyphs of the [icon catalog](../tokens.md#icon-catalog): `repeat` ↻, `more` ⋯ and `rocket` ⇑, which a busy button replaces with the first frame of the braille [spinner](../tokens.md#spinners), `⠋`. The buttons in a row are [`sm`](../tokens.md#spacing-scale) apart and the rows `md` apart.

### default

Every look with a key, a pressed quiet button, a danger and a disabled one; then the compact size with no keys, a busy, a disabled one with a reason, an icon-only button and a pressed quiet button with the accent tone; then a busy primary button and a default one.

```wireframe 80x5 id=default-80
▐Deploy  ⌘ ⏎▌  ▐↻ Refresh  r▌  ▐Follow▌  ▐Delete▌  [Cancel]

▐Approve▌  ▐↻ Retry▌  ▐⠋ Saving▌  [Publish]  ▐⋯▌  ▐Filter▌

▐⠋ Deploying▌  ▐↻ Rerun▌
```

```text
Callouts (80x5, 0-based):
1. r0 c0-c12   Primary -- `Deploy`, a solid accent fill, its key `⌘ ⏎` (`cmd`, `enter`) two cells after the label
2. r0 c15-c28  Default -- `Refresh` on the raised fill, with its icon and its key `r`
3. r0 c31-c38  Pressed -- `Follow`, a quiet button that is `on`: a pressed button takes the accent tint and its caps, whatever its look
4. r0 c41-c48  Danger -- `Delete`, tinted in `destructive`; its `help` is a tooltip and draws nothing here
5. r0 c51-c58  Disabled -- `Cancel`, no fill: `[` and `]` in `disabled` replace the caps, and the label is `disabled` too; the same width as enabled
6. r2 c0-c8    No key -- `Approve`: the caps close on the label; reached by the pointer alone
7. r2 c22-c31  Busy -- `Saving` has no icon and no key, so the spinner leads the label and the button grows by two cells
8. r2 c34-c42  Disabled with a reason -- `Publish` in brackets; `Log in to publish` is its tooltip
9. r2 c45-c47  Icon only -- `more`; its `help`, `Other choices`, is its tooltip, not yet drawn, and its accessible name
10. r2 c50-c57 Pressed, accent -- `Filter`; the accent tone draws as the pressed tint already does
11. r4 c0-c12  Busy primary -- the spinner takes the `rocket` icon's place, so `Deploying` keeps its width
12. r4 c15-c23 Default -- `Rerun` with its icon
```

```text
── chars ──
▐Deploy  ⌘ ⏎▌  ▐↻ Refresh  r▌  ▐Follow▌  ▐Delete▌  [Cancel]

▐Approve▌  ▐↻ Retry▌  ▐⠋ Saving▌  [Publish]  ▐⋯▌  ▐Filter▌

▐⠋ Deploying▌  ▐↻ Rerun▌
── style ──
ABBBBBBCCCCCA..DEFFFFFFFFGGGD..HIIIIIIH..JKKKKKKJ..LLLLLLLL

DFFFFFFFD..DEFFFFFFD..DEFFFFFFFD..LLLLLLLLL..DED..HIIIIIIH

ACCBBBBBBBBBA..DEFFFFFFD
── legend ──
.  default
A  fg=accent -- the caps of a primary button
B  fg=contrast bg=accent bold -- a primary label, `solid(accent)`
C  fg=contrast bg=accent -- a primary button's key, spinner and the gaps around them, not bold
D  fg=surface -- the caps of a default button, in its fill colour
E  fg=accent bg=surface -- an icon or spinner on the raised fill
F  fg=primary bg=surface -- a default label
G  fg=secondary bg=surface -- a default button's key and the gap before it
H  fg=faint(accent) -- the caps of a pressed button
I  fg=accent bg=faint(accent) -- a pressed label, `faint(accent)`
J  fg=faint(destructive) -- the caps of a danger button
K  fg=destructive bg=faint(destructive) -- a danger label, `faint(destructive)`
L  fg=disabled -- a disabled button's brackets, icon, label and key, with no fill
```

```wireframe 40x5 id=default-40
▐Deploy  ⌘ ⏎▌  ▐↻ Refresh  r▌  ▐Follow▌

▐Approve▌  ▐↻ Retry▌  ▐⠋ Saving▌  [Publi

▐⠋ Deploying▌  ▐↻ Rerun▌
```

```text
Callouts (40x5, 0-based):
1. r0 c0-c38   The first three buttons take 39 cells; `Delete` would start at c41, so the row clips it and `Cancel` whole
2. r2 c34-c39  Clipped -- the catalogue's row does not wrap and a button does not narrow, so the row's edge cuts `Publish`; `⋯` and `Filter` fall past it
3. r4          The third row fits
```

Without colour the same state keeps the looks apart by attribute and caps (`NO_COLOR`, `colors=none`):

```wireframe 80x5 id=default-no-color-80
▐Deploy  ⌘ ⏎▌  [↻ Refresh  r]  ▐Follow▌  [Delete]  [Cancel]

[Approve]  [↻ Retry]  [⠋ Saving]  [Publish]  [⋯]  ▐Filter▌

▐⠋ Deploying▌  [↻ Rerun]
```

```text
Callouts (80x5, 0-based):
1. r0 c0-c12   Primary -- reversed and bold, its caps the half blocks in the default foreground
2. r0 c15-c28  Default -- no fill, so `[` and `]` end the label, the icon bold, the key dim; the half blocks would stand as bars
3. r0 c31-c38  Pressed -- reversed, not bold, with half-block caps in the default foreground
4. r0 c41-c48  Danger -- as `default`: brackets and a plain label
5. r0 c51-c58  Disabled -- the same brackets, dim: against `Refresh` it differs in ink alone
```

### busy

A compact primary `Save`, before it is pressed.

```wireframe 80x1 id=busy-80
▐Save▌
```

```text
Callouts (80x1, 0-based):
1. r0 c0-c5    Save -- primary, `sm`, no icon, no key
```

```wireframe 40x1 id=busy-40
▐Save▌
```

```text
Callouts (40x1, 0-based):
1. r0 c0-c5    The same at 40 columns
```

### busy-step-1

Working: the spinner leads the label and the button sends nothing.

```wireframe 80x1 id=busy-step-1-80
▐⠋ Save▌
```

```text
Callouts (80x1, 0-based):
1. r0 c1       Spinner -- `⠋`, the first braille frame, in `contrast` on the accent fill; no icon and no key to replace, so the button grows by two cells
```

```wireframe 40x1 id=busy-step-1-40
▐⠋ Save▌
```

```text
Callouts (40x1, 0-based):
1. r0 c0-c7    The same at 40 columns
```

### busy-step-2

Finished: disabled with the reason `Already saved`, which is its tooltip.

```wireframe 80x1 id=busy-step-2-80
[Save]
```

```text
Callouts (80x1, 0-based):
1. r0 c0-c5    Disabled -- back to its width, the brackets and label in `disabled` with no fill; with colour off it is dim where the enabled `Save` was reversed
```

```wireframe 40x1 id=busy-step-2-40
[Save]
```

```text
Callouts (40x1, 0-based):
1. r0 c0-c5    The same at 40 columns
```

## Key table

The button binds the key it declares and sends the described event `click` (`{ev: "action", act: "click"}`) to its `receive`. The rows use the catalogue's keys: `r` on `Refresh`, Cmd-Enter on `Deploy`. The button sends the event; it changes no prop, so `on` and `busy` change only when the app sets them. A button the row clips out of sight declares no key, as no view out of sight does but the focused view and the views that hold it; a [group](buttons.md) or a [status](status.md) strip stays in sight and still declares the keys of the buttons it drops. A button clipped in part keeps its key, drawn or not.

| Key       | Precondition              | Effect                                                                   | Consumed |
| --------- | ------------------------- | ------------------------------------------------------------------------ | -------- |
| `r`       | not disabled and not busy | sends `click` for `Refresh`                                              | yes      |
| Cmd-Enter | not disabled and not busy | sends `click` for `Deploy`                                               | yes      |
| `r`       | busy                      | none; the key is taken and the legend does not list it                   | yes      |
| `r`       | disabled                  | none; the button declares no key, so the key reaches `Application.apply` | no       |
| Tab       | always                    | none; a button takes no focus                                            | no       |

## Mouse table

| Event | Region | Precondition              | Effect                                                                                                | Consumed |
| ----- | ------ | ------------------------- | ----------------------------------------------------------------------------------------------------- | -------- |
| click | Button | not disabled and not busy | sends `click`, the same as the key                                                                    | yes      |
| click | Button | busy                      | none; the click is taken                                                                              | yes      |
| click | Button | disabled                  | none; the click falls through to the views behind                                                     | no       |
| click | Beside | not disabled and not busy | sends `click`, when nothing else takes the press                                                      | yes      |
| click | Beside | busy                      | none; the click is taken, when nothing else takes it                                                  | yes      |
| click | Beside | disabled                  | none; no other button takes the click                                                                 | no       |
| move  | Button | not disabled and not busy | the label underlines, except on a `danger` button; the tooltip (`help`, or the disabled reason) shows | no       |

The tooltip of the `move` row is specified and not yet built. An icon-only button, having no label to underline, does not change under the pointer. While a press on the button is held it stays hovered as long as the pointer is on it, and nothing else is hovered. A key or a paste takes the hover away until the pointer next moves, presses, drags or turns its wheel ([Hover](../../spec/phase-4/slice-05-mouse-and-hit-testing.md#hover)); a held press is left as it is, and its release still clicks.

A click is a press and its release on the button. The press sends `press`, which the button takes and answers with nothing, or `consume` while it is busy; the release sends `click`, and only when it lands where a press would press this button, on its cells or _Beside_ it. A release anywhere else sends nothing, and neither does one that finds the button disabled, busy, hidden or gone. A button whose label or action changed during the press is the same button, and the action it has at the release runs. A held button draws as it does at rest.

_Beside_ is the row directly above and the row directly below the button, in the button's columns, where every cell of that row across the button's visible width is blank. It takes a press or a release only under `buttonPressArea(.adjacentRows)`, set on the button or on any view that holds it; the default, `.drawn`, leaves the button its own cells. [Pressing a button from the row beside it](../guide.md#pressing-a-button-from-the-row-beside-it) says when to set it and what comes first.

A click never moves focus: the keys stay where they were.

A click lands on the button whose whole box holds the pointer, wherever in the box it falls; no cell inside the box is told apart, so the glyph widths of the charset and the surface's fill never change which button a click reaches. In a [Buttons](buttons.md#mouse-table) group a divider is part of the button after it, and the group's caps are part of no button.

## Colour

The look is set by the role or the style, then by `on`, `disabled` and the pointer, in that order of precedence: a disabled button draws disabled whatever its look or `on`. Roles are those of [tokens](../tokens.md#roles); the fills are the [composite styles](../tokens.md#composite-styles).

| Look                 | Caps                 | Label                             | Icon and spinner        | Key                      | `NO_COLOR`                                        |
| -------------------- | -------------------- | --------------------------------- | ----------------------- | ------------------------ | ------------------------------------------------- |
| `primary`            | `accent`             | `solid(accent)`: `contrast`, bold | `contrast` on `accent`  | `contrast` on `accent`   | reverse and bold; caps in the default foreground  |
| `default`            | `surface`            | `primary` on `surface`            | `accent` on `surface`   | `secondary` on `surface` | no fill: brackets and label plain, key dim        |
| `quiet`              | none                 | `primary`                         | `accent`                | `secondary`              | plain label, key dim                              |
| `danger`             | `faint(destructive)` | `faint(destructive)`              | `destructive`           | `destructive`            | as `default`                                      |
| pressed              | `faint(accent)`      | `faint(accent)`                   | `accent`                | `accent`                 | reverse, not bold; caps in the default foreground |
| disabled             | `disabled` brackets  | `disabled`                        | `disabled`              | `disabled`               | dim, no fill                                      |
| disabled quiet       | none                 | `disabled`                        | `disabled`              | `disabled`               | dim                                               |
| disabled, in a group | none                 | `disabled` on `surface`           | `disabled` on `surface` | `disabled` on `surface`  | dim                                               |
| hovered              | unchanged            | underlined; `danger` unchanged    | unchanged               | unchanged                | underlined; `danger` unchanged                    |

- `danger` without colour draws as `default` rather than as `faint`'s reverse video, which would read as pressed; the verb on the button is the warning.
- `default` is the reference's neutral chip: the keycap's `surface` fill, not an accent tint. Where `surface` has no fill (`NO_COLOR`, the light `slots` tier) its caps are `[` and `]` in the label's ink around a plain label, one cell each as the half blocks are, and as the ASCII look draws them, since half blocks with no fill under them stand as bars at each end of the label. The [key legend's keycaps](../tokens.md#composite-styles) give way there too, to the plain look. The same holds for any look whose fill is absent: `danger` and pressed in the light `slots` tier, where `faint` paints none, draw brackets in their own ink.
- `quiet` is `primary`, not the reference's quieter text, so that without colour a quiet button stays apart from a disabled one.
- A disabled button has no fill, so there is no chip for caps to end: the brackets are `disabled` ink like the rest, never half blocks in a fill colour, which would draw as grey bars beside an unfilled label. Where `default` has no fill either, enabled against disabled is dim alone: both are brackets around a label, and only the ink differs. A group member has a fill under it, the group's, and draws `disabled` on that fill. A disabled button also does not keep a fill, strike its label through, or rely on a stronger enabled `default`: a disabled chip in the default button's fill reads as an enabled button, above all on a phone.
- A busy button keeps the look of its role or its style.

## Degradation

- **`NO_COLOR`.** The looks stay apart by attribute alone: `primary` reversed and bold, pressed reversed, `default` and `danger` between brackets around a plain label, `quiet` a plain label, and disabled dim in the same brackets. Primary against default is reverse against brackets; enabled against disabled is plain or reversed against dim alone. On a fill that reverse video paints, as every fill is without colour, such as a [confirm](../widgets/confirm.md)'s row, a button whose label is reversed, `primary`, a solid `danger` or pressed, draws without reverse video and between brackets instead of caps, its label kept bold where it was, since reversed again it would draw as the fill does. A primary [Buttons](buttons.md) group on such a fill draws the same way, its two caps the brackets; a quiet button has no chip and stays a plain label.
- **ASCII.** The caps become `[` and `]` in the caps' roles, and the fill stays where colour allows. The spinner is the `line` set (`|`), icons take their ASCII forms or none (`repeat` has none, so `Refresh` and `Retry` lose it), and keys take KeyCaps' ASCII words, a chord's words joined by a hyphen (`cmd-enter`). Without colour too, the attributes of `NO_COLOR` tell the looks apart and the brackets mark every button but a quiet one, a reversed button on a fill that reverse video paints among them, unreversed as `NO_COLOR` draws it. The widths change, so the default state at 40 columns clips sooner:

```wireframe 40x5 id=default-ascii-40
[Deploy  cmd-enter]  [Refresh  r]  [Foll

[Approve]  [Retry]  [| Saving]  [Publish

[| Deploying]  [Rerun]
```

```text
Callouts (40x5, 0-based):
1. r0 c0-c18   Primary -- `[` and `]` in `accent`, the label reversed or filled; the key in KeyCaps' ASCII words, two cells after the label
2. r0 c36-c39  Clipped -- `Follow` is cut at the edge
3. r2 c11-c17  No icon -- `repeat` has no ASCII form, so `Retry` draws its label alone
4. r2 c20-c29  Busy -- the `line` spinner `|`
```

## Open questions

- **A clipped key.** Proposed: a button clipped in part keeps its key, and the legend leaves it out as it does a key the button draws, though the clip may have cut the key off. The alternative lists the key of every button clipped in part; a kind sees no clip, so it would need the graph to tell a declaration how much of its view is in sight. (owner to weigh)
- **A disabled button's key.** Proposed: undeclared, so the key falls through to `Application.apply` and the legend lists nothing for it. The alternative declares and consumes it, so the key does nothing rather than reaching another kind, and the legend draws it dim. (owner to weigh)
- **Beyond the reference.** The reference's keys are display only and the program binds them; here the button binds the key it shows and sends `click`, because in a terminal a button without focus is reachable by keyboard only through its key.
- **Busy width.** Proposed: a button with neither an icon nor a key grows by two cells while busy. The alternative keeps its width by drawing the spinner over the leading cap (`⠋Save▌`), which looks broken without colour. (owner to weigh)
- **Buttons with no key.** Proposed: a keyless button is pointer-only and `tessera check` reports it. The alternatives: a hint mode, one key that labels every visible keyless button with a letter for one keypress (as browser link-hint tools do), so every button is reachable without the app's help; or keys assigned by the legend (`1` to `9`) and drawn on the buttons. Both draw a key the app did not choose. (owner to weigh)
- **Danger without colour.** Proposed: as `default`, the verb carries it. The alternative adds the `warn` mark before the label, one more cell, on every danger button. (owner to weigh)
- **A held look.** Proposed: a button that is held draws as it does at rest. The alternative draws it pressed for as long as the pointer stays over it, in the `on` look, and at rest while the pointer is dragged off, so the user sees when letting go acts. (owner to weigh)
- **Keys in the legend.** Whether the legend leaves out a key a visible button shows is the [key legend's](../widgets/key-legend.md#open-questions) open question; this page follows its proposal.
- **Size.** `sm` and `md` draw alike. The alternative pads `md` with one cell inside each cap (`▐ Deploy ▌`), which would widen every button the status page draws. (owner to weigh)
- **Too narrow.** Proposed: a button never narrows and a row clips it. The alternative truncates the label with `…` inside the caps, as a [badge](badge.md) does; a cut verb (`Pub…`) is a weaker action than a clipped row that a screen fixes with `Buttons`. (owner to weigh)

### If a button took focus

If buttons took focus, the page would draw this: `⇥` moves focus through fields, lists and buttons in order; the focused button is `solid(focus)`, a chip in the default foreground with a bold, underlined label, and `⏎` or `space` presses it; buttons draw no key, because `⏎` presses whichever is focused, and the legend shows `⏎ press`. A primary button would lose its fill to the focused one, so primary and focused would differ only in colour, and the screen's main action would need `⇥` presses to reach. Here `Logs` has focus:

```text
▐Deploy▌  ▐↻ Refresh▌  ▐Logs▌

⏎ press · ⇥ next · esc back
```

```text
Callouts (40x3, 0-based):
1. r0 c0-c7    Deploy -- not focused, drawn as `default`: no key on any button
2. r0 c23-c28  Focused -- `Logs` in `solid(focus)`, its label bold and underlined; without colour the underline alone marks focus
3. r2          Legend -- `⏎` presses the focused button, `⇥` moves to the next
```
