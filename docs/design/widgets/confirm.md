---
kind: widget
status: implemented
swift: Confirm
---

# Confirm

`Confirm` is the question a program asks in the dock before a change: a strip with the question, a button that makes the change, and a Cancel button. It takes the keyboard while it shows, so a stray key cannot act on the page under a question that has not been answered. The program owns whether a confirm shows, its question and whether the change destroys something; the confirm owns which of its buttons is highlighted, and places the highlight again when the question or its tone changes. It takes the keyboard as a modal layer does, and gives focus back to the view that had it when it ends.

The confirm covers the dock's rows while it is open ([guide](../guide.md#page-structure)). It is not a dialog: a dialog over the page is the `overlay` kind.

## Prior art

- The deploy dashboard (`Examples/Sources/DemoSupport/DashboardPages.swift`) built its confirm by hand from a [`Status`](../kinds/status.md) strip and two [`Button`](../kinds/button.md)s with the keys `y` and Esc. The keys stayed with the page under it, so `q`, the arrows and Enter acted while it asked; the owner's review (2026-12-19) asked for a confirm that takes the keyboard.
- Gum's `confirm` (`charmbracelet/gum`, `confirm/confirm.go`) highlights one of two buttons, moves the highlight with Left, Right and Tab, presses it with Enter, and answers on `y` and `n` wherever the highlight is. Tessera copies the highlight and its keys, and keeps Esc for Cancel as the [guide](../guide.md#keyboard) backs out one layer on Esc.
- macOS alerts put the default button on the safe choice when the action destroys something (Human Interface Guidelines, Alerts). Tessera starts the highlight on Cancel for a destructive ask.

## API

```swift
Confirm("Roll back v2.14.0?", isPresented: $asking, action: "Roll back", role: .destructive) {
  rollBack()
}

Confirm(item: $branch, action: "Delete", role: .destructive) {
  "Delete \($0.name)?"
} perform: {
  delete($0)
}
```

```swift
public struct Confirm: InteractiveKind {
  public init(
    _ question: some SpansConvertible, isPresented: Binding<Bool>? = nil, action: String,
    role: ButtonRole? = nil, perform: (() -> Void)? = nil)
  public init<Item: Identifiable>(
    item: Binding<Item?>, action: String, role: ButtonRole? = nil,
    question: (Item) -> some SpansConvertible, perform: @escaping (Item) -> Void)
  public init<Item: Identifiable>(
    _ question: some SpansConvertible, item: Binding<Item?>, action: String,
    role: ButtonRole? = nil, perform: @escaping (Item) -> Void)
  public func keyboardShortcut(_ first: String, _ more: String...) -> Self
  public func keyboardShortcut(_ keys: [String]) -> Self
  public func onCancel(_ perform: @escaping () -> Void) -> Self
}
```

The call mirrors [`Button`](../kinds/button.md) and `Overlay`. The binding is `false` again once the confirm is answered or cancelled. Without a binding the confirm asks for as long as it is in the tree: once answered it is closed until it leaves the tree or asks something else.

A confirm about an item is open while `item` has a value. It hands `perform` that value, and every answer sets `item` to `nil`. The question is written from the item by `question`, or is the same for every item.

An ordinary ask has the accent tone and a `primary` confirming button; the `destructive` role gives the error tone and a `danger` button, the pair the [guide](../guide.md#buttons) names. The confirming key is `y` unless `keyboardShortcut(_:)` gives another; Cancel's key is Esc. The key must be one the confirm can read, a named key such as `f5` or a single character, and not one it keeps for itself, Left, Right, Tab, Enter or Esc: any other key is a programmer error, and `keyboardShortcut(_:)` traps. A confirm with neither a question nor an action is not presented.

The confirm is a layer on the bottom edge of the window: where it is written in the tree it occupies no cells, and it is drawn above every modal overlay already open, whose focus it gives back when it ends. A screen shows one confirm at a time.

## Anatomy

An ordinary ask at 60 columns, the highlight on its confirming button.

```wireframe 60x2
────────────────────────────────────────────────────────────
 ⚠ Promote v2.14.0 to 50%?  ❯ ▐Promote  y▌   Cancel  esc
```

```text
Callouts (60x2, 0-based):
1. r0 c0-c59   Rule -- the strip's rule, `border`
2. r1 c0-c59   Row -- the whole row in the tone's faint fill
3. r1 c1-c25   Question -- the tone's icon, then the question in `primary`, which sets no colour of its own in the stock themes, so the question draws in the tone's colour
4. r1 c28      Highlight -- the cursor `❯` in `focus`, before the highlighted button; the cursor alone marks it. `focus` is bold and sets no colour of its own, so the cursor draws in the tone's colour
5. r1 c30-c41  Confirming button -- a solid chip, `accent` for an ordinary ask and `destructive` for a destructive one, its key drawn on it
6. r1 c45-c55  Cancel button -- `quiet`, its label in `primary` as the question is, its key `esc` in `secondary`
```

```text
── chars ──
────────────────────────────────────────────────────────────
 ⚠ Promote v2.14.0 to 50%?  ❯ ▐Promote  y▌   Cancel  esc
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
BBBCCCCCCCCCCCCCCCCCCCCCCCBBDBBEEEEEEEFFFBBDBCCCCCCGGGGGBBBB
── legend ──
.  default
A  fg=border
B  fg=accent bg=faint(accent)
C  fg=primary bg=faint(accent)
D  fg=focus bg=faint(accent) bold
E  fg=contrast bg=accent bold
F  fg=contrast bg=accent
G  fg=secondary bg=faint(accent)
```

## States

### Destructive

The error tone and a `danger` button drawn as a solid `destructive` chip, as the ordinary ask's button is a solid `accent` one, so it stands apart from the row's faint fill. The highlight starts on Cancel, so Enter alone never destroys.

```wireframe 60x2
────────────────────────────────────────────────────────────
 ⚠ Roll back v2.14.0?    ▐Roll back  y▌ ❯ Cancel  esc
```

```text
── chars ──
────────────────────────────────────────────────────────────
 ⚠ Roll back v2.14.0?    ▐Roll back  y▌ ❯ Cancel  esc
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
BBBCCCCCCCCCCCCCCCCCCBBDBEFFFFFFFFFGGGEBDBCCCCCCHHHHHBBBBBBB
── legend ──
.  default
A  fg=border
B  fg=error bg=faint(error)
C  fg=primary bg=faint(error)
D  fg=focus bg=faint(error) bold
E  fg=destructive bg=faint(error)
F  fg=contrast bg=destructive bold
G  fg=contrast bg=destructive
H  fg=secondary bg=faint(error)
```

### Mobile (40 columns)

The question and the buttons stay side by side while the question fits whole beside them. When it does not, the question takes rows of its own above the buttons, in place of the rule, and wraps. The buttons, their keys and their tap targets are the same on either layout, the buttons are built once, and the tone's fill runs every row. `Promote v2.14.0 to 50%?` fits beside its buttons from 57 columns up, and `Roll back v2.14.0?` from 54.

```wireframe 40x2
 ⚠ Roll back v2.14.0?
   ▐Roll back  y▌ ❯ Cancel  esc
```

```text
── chars ──
 ⚠ Roll back v2.14.0?
   ▐Roll back  y▌ ❯ Cancel  esc
── style ──
AAABBBBBBBBBBBBBBBBBBAAAAAAAAAAAAAAAAAAA
ACADEEEEEEEEEFFFDACAGGGGGGBBBBBAAAAAAAAA
── legend ──
.  default
A  fg=error bg=faint(error)
B  fg=secondary bg=faint(error)
C  fg=focus bg=faint(error) bold
D  fg=destructive bg=faint(error)
E  fg=contrast bg=destructive bold
F  fg=contrast bg=destructive
G  fg=primary bg=faint(error)
```

A question wider than the row wraps, and the buttons stay below it:

```wireframe 40x3
 ⚠ Promote v2.14.0 to 50% of
   production?
 ❯ ▐Promote  y▌   Cancel  esc
```

### Narrow

Where the two buttons do not fit one row, they take a row each, and then drop their keys and wrap their labels, so no label is cut. In a window with too few rows the buttons keep theirs and the question is cut with `…`:

```wireframe 20x4
 ⚠ Promote v2.14.0
   to 50%?
 ❯ ▐Promote  y▌
   Cancel  esc
```

## State model

| State          | Owner       | Type            | Reset or clamp rule                                                                                                                                   |
| -------------- | ----------- | --------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------- |
| shown          | Binding     | `Bool`, item    | app-owned, set `false` by an answer; an item is set `nil` by one; without a binding, the confirm is closed once answered until it asks something else |
| question       | Binding     | `Spans`         | app-owned; a new question, or one about another item, places the highlight again                                                                      |
| action         | Binding     | `String`        | app-owned                                                                                                                                             |
| destructive    | Binding     | `Bool`          | app-owned; a change of tone places the highlight again                                                                                                |
| confirming key | Binding     | `[String]`      | app-owned, `y` unless set                                                                                                                             |
| highlighted    | NodeState   | `ConfirmChoice` | starts on the confirming button, or on Cancel when destructive; reset by a new ask                                                                    |
| charset        | Environment | `Charset`       | the cursor `❯`, `>` in ASCII                                                                                                                          |

## Key table

| Key       | Precondition                                              | Effect                                                                               | Consumed |
| --------- | --------------------------------------------------------- | ------------------------------------------------------------------------------------ | -------- |
| Left      | shown                                                     | moves highlighted to the confirming button in NodeState; stops there, never wrapping | yes      |
| Right     | shown                                                     | moves highlighted to Cancel in NodeState; stops there, never wrapping                | yes      |
| Tab       | shown                                                     | swaps highlighted to the other button in NodeState                                   | yes      |
| Shift-Tab | shown                                                     | swaps highlighted to the other button in NodeState                                   | yes      |
| Enter     | shown                                                     | calls the highlighted button's action                                                | yes      |
| Enter     | shown, no key releases reported, soon after another Enter | none: the press starts the pause again, so a held Enter does not answer              | yes      |
| `y`       | shown                                                     | calls `perform` (the confirming key)                                                 | yes      |
| Esc       | shown                                                     | calls onCancel                                                                       | yes      |
| any other | shown                                                     | none: the key reaches nothing under the confirm                                      | yes      |
| Ctrl-c    | shown                                                     | none: Ctrl-C passes to the program, as it passes every capture                       | no       |

Without key releases a held key arrives as one press after another, so Enter waits until about 600 ms have passed since the last Enter, and so does the confirming key of a destructive confirm after a press of the same key. With releases reported its repeats are marked and nothing waits.

The confirming key may be any one key the confirm can read but those the table gives it: `keyboardShortcut(_:)` traps on Left, Right, Tab, Enter or Esc, and on a key it cannot read, such as `shift-tab` or an empty string.

## Mouse table

| Event      | Region            | Precondition                    | Effect                                             | Consumed |
| ---------- | ----------------- | ------------------------------- | -------------------------------------------------- | -------- |
| click      | Confirming button | shown                           | calls `perform` once, on the release on the button | yes      |
| click      | Cancel button     | shown                           | calls onCancel once, on the release on the button  | yes      |
| click      | anywhere          | shown                           | outside the confirm: calls onCancel once, as Esc   | yes      |
| click      | anywhere          | shown, soon after another press | none: the rest of a double click answers nothing   | yes      |
| wheel-up   | anywhere          | shown                           | none: the wheel reaches nothing under the confirm  | yes      |
| wheel-down | anywhere          | shown                           | none: the wheel reaches nothing under the confirm  | yes      |

## Sizing

The confirm itself measures nothing where it is written. The strip spans the window's width on its bottom edge, and takes as many rows as the question and the buttons need.

| Window | Rows | Rule                                                                 |
| ------ | ---- | -------------------------------------------------------------------- |
| 60     | 2    | the rule over the question beside its buttons                        |
| 40     | 2    | a question that does not fit beside the buttons takes the rule's row |
| 40     | 3    | a longer question wraps above the buttons                            |
| 20     | 4    | the buttons take a row each                                          |
| 200    | 2    | fills the width; the question sits left, the buttons after it        |

## Environment

`border` for the rule; `faint(accent)` or `faint(error)` for the row; `accent` or `error` for the icon; `primary` for the question and Cancel's label; bold `focus` for the cursor; the solid `accent` and `destructive` chips, `contrast` on the role, for the confirming button; the `quiet` button look; `secondary` for Cancel's key. All are in [tokens.md](../tokens.md).

## Primitive dependencies

[`Status`](../kinds/status.md) and its segments, [`Button`](../kinds/button.md), [Divider](../primitives/divider.md), [Linear stacks](../primitives/stacks.md).

## Requirements

- `the question takes a row above the buttons where it does not fit beside them` (Mobile)
- `a question wider than the row wraps above the buttons` (Mobile)
- `a narrow window wraps the question and cuts neither button` (Narrow)
- `a confirm that is asking follows the window's size` (sizing)
- `a confirm with neither a question nor an action is not presented` (API)
- `a question that fits beside the buttons keeps the rule above its one row` (Anatomy)
- `a confirm holds one Cancel button whatever its width` (Mobile)
- `a destructive ask keeps the highlight on Cancel where the question has its own row` (Mobile; Destructive)
- `the highlighted button has the cursor before it, with or without colour` (Anatomy: Highlight; Degradation)
- `a destructive ask's button is a solid chip that stands apart from the row` (Destructive; Anatomy: Confirming button)
- `with no colour the confirming button is unreversed on the reversed row` (Degradation)
- `a new question places the highlight again` (state: highlighted)
- `a key the confirm keeps for itself or cannot read is refused` (state: confirming key; key table: Left, Right, Tab, Enter, Esc)
- `a key the confirm can read and does not keep is accepted` (state: confirming key)
- `a refused key traps before the confirm draws` (state: confirming key)

### Focus

- `the highlight starts on the confirming button for an ordinary ask` (state: highlighted)
- `every ending sets the binding back and answers once` (state: shown)
- `a confirm with no binding stays closed until it asks something else` (state: shown)
- `a confirm over nested overlays takes the keys and gives them back` (API)
- `a press above the buttons presses neither where buttons take adjacent rows` (Narrow)
- `the highlight starts on Cancel for a destructive ask` (Destructive; state: highlighted)
- `Left and Right move the highlight to the button on that side` (key table: Left, Right)
- `Tab and Shift-Tab move the highlight to the other button` (key table: Tab, Shift-Tab)
- `Enter presses the highlighted button` (key table: Enter)
- `Enter on a destructive ask cancels until the highlight moves` (key table: Enter; Destructive)
- `a held Enter does not answer the question it asked` (key table: Enter)
- `an ignored Enter starts the pause again` (key table: Enter)
- `Enter answers at once a question a click asked` (key table: Enter)
- `Enter answers at once a question the program asked` (key table: Enter)
- `with releases reported a quick second press answers` (key table: Enter)
- `a repeat of Enter does not answer` (key table: Enter)
- `an Enter without a time answers` (key table: Enter)
- `the confirming key is not made to wait` (key table: `y`)
- `the buttons' own keys answer wherever the highlight is` (key table: `y`, Esc)
- `every other key is taken and nothing under the confirm moves` (key table: any other)
- `the keys reach the page again once the confirm is answered` (state: shown)

### Pointer

- `a press outside the confirm cancels it and reaches nothing under it` (mouse table: click anywhere)
- `a press on a button let go on the other or off the confirm answers nothing` (mouse table: click Confirming button, Cancel button)
- `a press and a release outside the confirm cancel it once` (mouse table: click anywhere)
- `a click on each button answers once with a press and a release` (mouse table: click Confirming button, Cancel button)
- `the wheel is taken and moves nothing under the confirm` (mouse table: wheel-up, wheel-down)
- `the wheel over the confirm's own row is taken and applies nothing` (mouse table: wheel-up, wheel-down)
- `the wheel reaches the page again once the confirm is answered` (state: shown)

## Degradation

With no colour, the faint fill is reverse video across the row, as the [degradation ladder](../tokens.md#degradation-ladder) draws `faint`. A solid chip is reverse video too, so on that row the confirming button draws without it, bold between brackets, for an ordinary and a destructive ask alike; the cursor is what tells the highlighted button apart.

```wireframe 60x2
────────────────────────────────────────────────────────────
 ⚠ Roll back v2.14.0?    [Roll back  y] ❯ Cancel  esc
```

```text
── chars ──
────────────────────────────────────────────────────────────
 ⚠ Roll back v2.14.0?    [Roll back  y] ❯ Cancel  esc
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
BBBBBBBBBBBBBBBBBBBBBBBCBDDDDDDDDDDDDDDBCBBBBBBBEEEEEBBBBBBB
── legend ──
.  default
A  dim
B  reverse
C  bold reverse
D  bold
E  dim reverse
```

ASCII draws the cursor `>` and the chips in brackets:

```text
------------------------------------------------------------
 [!] Roll back v2.14.0?    [Roll back  y] > Cancel  esc
```

## Open questions

None open. The key legend is hidden while a confirm shows, because the confirm has the dock's two rows.

## Inspiration
