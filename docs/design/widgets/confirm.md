---
kind: widget
status: specified
---

# Confirm

`Confirm` is the question a program asks in the dock before a change: a strip with the question, a button that makes the change, and a Cancel button. It takes the keyboard while it shows, so a stray key cannot act on the page under a question that has not been answered. The program owns whether a confirm shows, its question and whether the change destroys something; the confirm owns which of its buttons is highlighted, and places the highlight again when the question or its tone changes.

The dock holds a confirm in place of the key legend while one is open ([guide](../guide.md#page-structure)). It is not a dialog: a dialog over the page is the `overlay` kind.

## Prior art

- The deploy dashboard (`Examples/Sources/DemoSupport/DashboardPages.swift`) built its confirm by hand from a [`Status`](../kinds/status.md) strip and two [`Button`](../kinds/button.md)s with the keys `y` and Esc. The keys stayed with the page under it, so `q`, the arrows and Enter acted while it asked; the owner's review (2026-12-19) asked for a confirm that takes the keyboard.
- Gum's `confirm` (`charmbracelet/gum`, `confirm/confirm.go`) highlights one of two buttons, moves the highlight with Left, Right and Tab, presses it with Enter, and answers on `y` and `n` wherever the highlight is. Tessera copies the highlight and its keys, and keeps Esc for Cancel as the [guide](../guide.md#keyboard) backs out one layer on Esc.
- macOS alerts put the default button on the safe choice when the action destroys something (Human Interface Guidelines, Alerts). Tessera starts the highlight on Cancel for a destructive ask.

## API

```swift
Confirm("Roll back v2.14.0?", action: "Roll back")
    .destructive()
    .onConfirm { rollBack() }
    .onCancel { confirm = nil }
```

```swift
public struct Confirm: View {
    public init(_ question: some SpansConvertible, action: String)
    public func destructive(_ destructive: Bool = true) -> Self
    public func keyboardShortcut(_ key: String) -> Self
    public func onConfirm(_ perform: @escaping () -> Void) -> Self
    public func onCancel(_ perform: @escaping () -> Void) -> Self
}
```

An ordinary ask has the accent tone and a `primary` confirming button; `destructive()` gives the error tone and a `danger` button, the pair the [guide](../guide.md#buttons) names. The confirming key is `y` unless `keyboardShortcut(_:)` gives another; Cancel's key is Esc.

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
3. r1 c1-c25   Question -- the tone's icon, then the question in `primary`
4. r1 c28      Highlight -- the cursor `❯` in bold `focus`, before the highlighted button
5. r1 c30-c41  Confirming button -- `primary` for an ordinary ask, `danger` for a destructive one, its key drawn on it
6. r1 c45-c55  Cancel button -- `quiet`, its key `esc` in `secondary`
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

The error tone and a `danger` button, and the highlight starts on Cancel, so Enter alone never destroys.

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
BBBCCCCCCCCCCCCCCCCCCBBDBEFFFFFFFFFFFFEBDBCCCCCCGGGGGBBBBBBB
── legend ──
.  default
A  fg=border
B  fg=error bg=faint(error)
C  fg=primary bg=faint(error)
D  fg=focus bg=faint(error) bold
E  fg=faint(destructive) bg=faint(error)
F  fg=destructive bg=faint(destructive)
G  fg=secondary bg=faint(error)
```

### Mobile (40 columns)

The question narrows to six cells of text and then drops; the buttons stay, and the fill still runs the whole row.

```wireframe 40x2
────────────────────────────────────────
   ▐Roll back  y▌ ❯ Cancel  esc
```

```text
── chars ──
────────────────────────────────────────
   ▐Roll back  y▌ ❯ Cancel  esc
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
BCBDEEEEEEEEEEEEDBCBFFFFFFGGGGGBBBBBBBBB
── legend ──
.  default
A  fg=border
B  fg=error bg=faint(error)
C  fg=focus bg=faint(error) bold
D  fg=faint(destructive) bg=faint(destructive)
E  fg=destructive bg=faint(destructive)
F  fg=primary bg=faint(error)
G  fg=secondary bg=faint(error)
```

### Min (30 columns)

The two buttons and their marks: 29 cells for `Promote`. Below that the row cuts at its right edge, and the marks stay.

```wireframe 30x2
──────────────────────────────
 ❯ ▐Promote  y▌   Cancel  esc
```

## State model

| State          | Owner       | Type            | Reset or clamp rule                                                                 |
| -------------- | ----------- | --------------- | ----------------------------------------------------------------------------------- |
| shown          | Binding     | `Bool`          | app-owned: the program places the confirm while it asks and removes it on an answer |
| question       | Binding     | `Spans`         | app-owned; a new question places the highlight again                                |
| action         | Binding     | `String`        | app-owned                                                                           |
| destructive    | Binding     | `Bool`          | app-owned; a change of tone places the highlight again                              |
| confirming key | Binding     | `[String]`      | app-owned, `y` unless set                                                           |
| highlighted    | NodeState   | `ConfirmChoice` | starts on the confirming button, or on Cancel when destructive; reset by a new ask  |
| charset        | Environment | `Charset`       | the cursor `❯`, `>` in ASCII                                                        |

## Key table

| Key       | Precondition | Effect                                                         | Consumed |
| --------- | ------------ | -------------------------------------------------------------- | -------- |
| Left      | shown        | moves highlighted to the confirming button in NodeState        | yes      |
| Right     | shown        | moves highlighted to Cancel in NodeState                       | yes      |
| Tab       | shown        | moves highlighted to the other button in NodeState             | yes      |
| Shift-Tab | shown        | moves highlighted to the other button in NodeState             | yes      |
| Enter     | shown        | calls the highlighted button's action                          | yes      |
| `y`       | shown        | calls onConfirm (the confirming key)                           | yes      |
| Esc       | shown        | calls onCancel                                                 | yes      |
| any other | shown        | none: the key reaches nothing under the confirm                | yes      |
| Ctrl-c    | shown        | none: Ctrl-C passes to the program, as it passes every capture | no       |

## Mouse table

| Event | Region            | Precondition | Effect                                      | Consumed |
| ----- | ----------------- | ------------ | ------------------------------------------- | -------- |
| click | Confirming button | shown        | calls onConfirm                             | yes      |
| click | Cancel button     | shown        | calls onCancel                              | yes      |
| click | anywhere          | shown        | outside the confirm: calls onCancel, as Esc | yes      |

## Sizing

| Proposal  | Result | Rule                                                              |
| --------- | ------ | ----------------------------------------------------------------- |
| nil x nil | 57x2   | the natural width of the anatomy's question and buttons; height 2 |
| 60x2      | 60x2   | fills the proposed width, the rule over the row                   |
| 20x2      | 20x2   | under the 29-cell minimum the row cuts at its right edge          |
| 200x2     | 200x2  | fills the width; the question sits left, the buttons after it     |

## Environment

`border` for the rule; `faint(accent)` or `faint(error)` for the row; `accent` or `error` for the icon; `primary` for the question; bold `focus` for the cursor; the `primary`, `danger` and `quiet` button looks; `secondary` for Cancel's key. All are in [tokens.md](../tokens.md).

## Primitive dependencies

[`Status`](../kinds/status.md) and its segments, [`Button`](../kinds/button.md), [Divider](../primitives/divider.md), [Linear stacks](../primitives/stacks.md).

## Requirements

- `measures two rows, as wide as offered or as its parts when nothing is` (sizing: nil x nil, 200x2)
- `the whole row takes the tone's fill where the question no longer fits` (Mobile; Anatomy: Row)
- `the highlighted button has the cursor before it, with or without colour` (Anatomy: Highlight; Degradation)
- `a new question places the highlight again` (state: highlighted)

### Focus

- `the highlight starts on the confirming button for an ordinary ask` (state: highlighted)
- `the highlight starts on Cancel for a destructive ask` (Destructive; state: highlighted)
- `Left and Right move the highlight to the button on that side` (key table: Left, Right)
- `Tab and Shift-Tab move the highlight to the other button` (key table: Tab, Shift-Tab)
- `Enter presses the highlighted button` (key table: Enter)
- `Enter on a destructive ask cancels until the highlight moves` (key table: Enter; Destructive)
- `the buttons' own keys answer wherever the highlight is` (key table: `y`, Esc)
- `every other key is taken and nothing under the confirm moves` (key table: any other)
- `the keys reach the page again once the confirm is answered` (state: shown)

### Pointer

- `a press outside the confirm cancels it and reaches nothing under it` (mouse table: anywhere)

## Degradation

With no colour, the faint fill is reverse video across the row, as the [degradation ladder](../tokens.md#degradation-ladder) draws `faint`; the `primary` chip is bold reverse inside it, and the cursor is what tells the highlighted button apart. ASCII draws the cursor `>` and the chips in brackets:

```text
------------------------------------------------------------
 [!] Roll back v2.14.0?    [Roll back  y] > Cancel  esc
```

## Open questions

- The public name, `Confirm`, is the owner's call (owner to weigh). The alternatives: a form of the status strip, `Status { … }.confirm(…)`, or a default button on `Buttons` with a capture modifier.
- The key legend is hidden while a confirm shows, because the confirm takes the dock's row. A program that wants the legend beside it has no place for it; unblocked by a design for a two-row dock.

## Inspiration
