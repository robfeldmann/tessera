---
kind: widget
status: wireframed
---

# RadioGroup

Two to five options of which one holds, all in sight, each with a round mark: `(●)` the chosen one, `( )` the others. The program owns the choice; the group draws it and asks for another.

Use a [`Select`](../kinds/select.md) for more than five options or where one row must do, a [`Switch`](../kinds/switch.md) or a [`Checkbox`](checkbox.md) for yes or no, and checkboxes where several can hold. [`Picker`](picker.md#radio-group) has a presentation called radio group too: a row of chips with no marks, for short words.

## Prior art

- **SwiftUI.** [`Picker` with `.radioGroup`](https://developer.apple.com/documentation/swiftui/pickerstyle/radiogroup) is meant for two to five options, and `horizontalRadioGroupLayout()` puts them in a row. Copy the range and the two layouts. [`.inline`](https://developer.apple.com/documentation/swiftui/pickerstyle/inline) sets the options among the views around the picker; reject it, since a group here is one stop for Tab. The [Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/toggles) call a mixed radio button rarely useful; there is none here.
- **W3C.** In the [radio group pattern](https://www.w3.org/WAI/ARIA/apg/patterns/radio/) Tab enters and leaves the group once, an arrow moves to the next option and chooses it, past the last to the first, and Space chooses the focused option. Copy it whole.
- **Textual.** [`RadioSet`](https://github.com/Textualize/textual/blob/main/src/textual/widgets/_radio_set.py) takes the focus as one view, and its arrows go round. Copy that. Its arrows move only a cursor, and Enter or Space chooses (see [Open questions](#open-questions)).
- **Terminal.Gui.** [`OptionSelector`](https://github.com/gui-cs/Terminal.Gui/blob/main/Terminal.Gui/Views/Selectors/OptionSelector.cs) chooses with Space, and with Enter chooses and accepts. Copy the idea that Enter goes on to the form.
- **Ratatui.** It has no radio button of its own. [rat-widget's `Radio`](https://github.com/thscharler/rat-salsa/blob/master/rat-widget/src/radio.rs) chooses with all four arrows, Home and End, in a column or a row. Copy the keys; reject Delete, which clears the choice.
- **huh and Ink UI.** Neither has radio buttons: [huh](https://github.com/charmbracelet/huh/blob/main/keymap.go) and [Ink UI](https://github.com/vadimdemedes/ink-ui/blob/main/source/components/select/select-option.tsx) have a list with a pointer, where Enter takes the row.

## API direction

```swift
RadioGroup(
    "Theme", selection: $settings.theme,
    options: [
        RadioOption("Light", value: .light),
        RadioOption("Dark", value: .dark),
        RadioOption("Same as the terminal", value: .terminal),
    ])

Field("Keep logs") {
    RadioGroup(
        selection: settings.retention,
        options: [
            RadioOption("For a week", value: .week).hint("Enough to look into a failure"),
            RadioOption("For ever", value: .forever)
                .disabled(reason: "Your plan keeps logs for 30 days"),
        ]
    )
    .onChange { retention in model.setRetention(retention) }
}
.required()
```

```swift
public struct RadioGroup<Value: Hashable>: View {
    public init(_ label: String? = nil, selection: Value?, options: [RadioOption<Value>])
    public init(_ label: String? = nil, selection: Binding<Value>, options: [RadioOption<Value>])
    public init(_ label: String? = nil, selection: Binding<Value?>, options: [RadioOption<Value>])

    public func axis(_ axis: Axis) -> Self
    public func disabled(_ disabled: Bool = true) -> Self
    public func disabled(reason: String) -> Self
    public func onChange(_ perform: @escaping (Value) -> Void) -> Self
}

public struct RadioOption<Value: Hashable> {
    public init(_ label: String, value: Value)

    public func hint(_ hint: String) -> Self
    public func disabled(_ disabled: Bool = true) -> Self
    public func disabled(reason: String) -> Self
}
```

- The group is one view with a list of options, as `Select` is, and not a set of single buttons: one of them alone has no meaning, and the choice, the focus and the arrows belong to the group.
- An optional selection can start as `nil`, for a question that must be answered. Nothing in the group sets it back to `nil`.
- `axis` is `.vertical` unless it is set.

## Anatomy

```wireframe 40x4 id=anatomy
Theme
( ) Light
(●) Dark
( ) Same as the terminal
```

```text
Callouts (40x4, 0-based):
1. r0 c0-c4  Group label -- `primary`, over the options
2. r2 c0-c2  Mark, chosen -- `(●)`, brackets in `accent`, the dot in `accent` bold
3. r1 c0-c2  Mark, empty -- `( )`, brackets in `secondary`
4. r1-r3 c0-c23  Options -- one row each, a mark, one blank and an option label
```

```text
── chars ──
Theme
( ) Light
(●) Dark
( ) Same as the terminal
── style ──
ppppp
b.b.ppppp
aAa.pppp
b.b.pppp.pp.ppp.pppppppp
── legend ──
.  default
b  fg=secondary -- the brackets of an empty mark
a  fg=accent -- the brackets of a filled mark
A  fg=accent bold -- the sign inside a filled mark
p  fg=primary -- a label
```

- **Mark.** Three cells in every charset, so nothing shifts: round brackets around a dot or a blank. The dot says the choice without colour, and the round brackets tell a radio button from the square ones of a [`Checkbox`](checkbox.md).
- **Option label.** It wraps and is never cut.
- **Group label.** It names the group. Inside a [`Field`](../kinds/field.md) leave it out: the field's label names the group and stands in the same place.
- **Hint and reason.** Under the option they belong to; the reason for the whole group being disabled stands under the last option.

## States

### In a row

`axis(.horizontal)` puts the options side by side, three blanks apart. A mark stands one blank from its own label, so the wider gap shows which label it belongs to.

```wireframe 40x2 id=row-40
Theme
( ) Light   (●) Dark   ( ) System
```

```text
Callouts (40x2, 0-based):
1. r1 c0-c8  Option -- a mark, one blank and its label
2. r1 c12-c19  Option, chosen -- three blanks after the one before it
```

```text
── chars ──
Theme
( ) Light   (●) Dark   ( ) System
── style ──
ppppp
b.b.ppppp...aAa.pppp...b.b.pppppp
── legend ──
.  default
b  fg=secondary -- the brackets of an empty mark
a  fg=accent -- the brackets of a filled mark
A  fg=accent bold -- the sign inside a filled mark
p  fg=primary -- a label
```

A row that does not hold every option stands as a column, never as two half rows, so the order stays plain:

```wireframe 28x4 id=row-narrow-28
Theme
( ) Light
(●) Dark
( ) System
```

```text
Callouts (28x4, 0-based):
1. r1-r3 c0-c9  Options -- 33 columns do not fit in 28, so every option takes its own row
```

```text
── chars ──
Theme
( ) Light
(●) Dark
( ) System
── style ──
ppppp
b.b.ppppp
aAa.pppp
b.b.pppppp
── legend ──
.  default
b  fg=secondary -- the brackets of an empty mark
a  fg=accent -- the brackets of a filled mark
A  fg=accent bold -- the sign inside a filled mark
p  fg=primary -- a label
```

A group with a hint or a reason on an option always stands as a column.

### Focused

```wireframe 40x4 id=focused-40
Theme
( ) Light
(●) Dark
( ) Same as the terminal
```

```text
Callouts (40x4, 0-based):
1. r0 c0-c4  Group label -- `focus`, bold
2. r2 c4-c7  Option label -- the current option: `focus`, bold and underlined
```

```text
── chars ──
Theme
( ) Light
(●) Dark
( ) Same as the terminal
── style ──
fffff
b.b.ppppp
aAa.FFFF
b.b.pppp.pp.ppp.pppppppp
── legend ──
.  default
b  fg=secondary -- the brackets of an empty mark
a  fg=accent -- the brackets of a filled mark
A  fg=accent bold -- the sign inside a filled mark
p  fg=primary -- a label
F  fg=focus bold underline -- the label that has the focus
f  fg=focus bold -- the name of the field or group that has the focus
```

After ↓, which moves the focus and the choice together:

```wireframe 40x4 id=focused-down-40
Theme
( ) Light
( ) Dark
(●) Same as the terminal
```

```text
Callouts (40x4, 0-based):
1. r3 c0-c23  Option -- ↓ chose it, and the focus is on it
```

```text
── chars ──
Theme
( ) Light
( ) Dark
(●) Same as the terminal
── style ──
fffff
b.b.ppppp
b.b.pppp
aAa.FFFFFFFFFFFFFFFFFFFF
── legend ──
.  default
b  fg=secondary -- the brackets of an empty mark
a  fg=accent -- the brackets of a filled mark
A  fg=accent bold -- the sign inside a filled mark
p  fg=primary -- a label
F  fg=focus bold underline -- the label that has the focus
f  fg=focus bold -- the name of the field or group that has the focus
```

### Nothing chosen

```wireframe 40x4 id=no-choice-40
Theme
( ) Light
( ) Dark
( ) Same as the terminal
```

```text
Callouts (40x4, 0-based):
1. r1 c4-c8  Option label -- the first option that can be chosen has the focus; nothing is chosen until a key or a press
```

```text
── chars ──
Theme
( ) Light
( ) Dark
( ) Same as the terminal
── style ──
fffff
b.b.FFFFF
b.b.pppp
b.b.pppp.pp.ppp.pppppppp
── legend ──
.  default
b  fg=secondary -- the brackets of an empty mark
p  fg=primary -- a label
F  fg=focus bold underline -- the label that has the focus
f  fg=focus bold -- the name of the field or group that has the focus
```

### Hover

A radio group has no hover look, as a switch and a field have none: nothing changes under the pointer until a press.

### Hints and a disabled option

```wireframe 40x8 id=hints-40
Keep logs
(●) For a week
    Enough to look into a failure
( ) For a month
    Counts towards the storage of your
    team
( ) For ever
    Your plan keeps logs for 30 days
```

```text
Callouts (40x8, 0-based):
1. r2 c4-c32  Hint -- `secondary`, from the first column of the option label
2. r4-r5 c4-c39  Hint -- wraps as the label does
3. r6 c0-c11  Option, disabled -- `disabled`; the arrows pass it by
4. r7 c4-c35  Reason -- `disabled` in italic, where its hint would stand
```

```text
── chars ──
Keep logs
(●) For a week
    Enough to look into a failure
( ) For a month
    Counts towards the storage of your
    team
( ) For ever
    Your plan keeps logs for 30 days
── style ──
pppp.pppp
aAa.ppp.p.pppp
....dddddd.dd.dddd.dddd.d.ddddddd
b.b.ppp.p.ppppp
....dddddd.ddddddd.ddd.ddddddd.dd.dddd
....dddd
x.x.xxx.xxxx
....iiii.iiii.iiiii.iiii.iii.ii.iiii
── legend ──
.  default
b  fg=secondary -- the brackets of an empty mark
a  fg=accent -- the brackets of a filled mark
A  fg=accent bold -- the sign inside a filled mark
p  fg=primary -- a label
d  fg=secondary -- a hint
x  fg=disabled -- disabled
i  fg=disabled italic -- the reason something is disabled
```

### Disabled

```wireframe 40x4 id=disabled-40
Theme
( ) Light
(●) Dark
Set by your team
```

```text
Callouts (40x4, 0-based):
1. r0-r2 c0-c8  Group, disabled -- label, marks and options in `disabled`; the dot still says the choice
2. r3 c0-c15  Group reason -- `disabled` in italic, under the options
```

```text
── chars ──
Theme
( ) Light
(●) Dark
Set by your team
── style ──
xxxxx
x.x.xxxxx
xxx.xxxx
iii.ii.iiii.iiii
── legend ──
.  default
x  fg=disabled -- disabled
i  fg=disabled italic -- the reason something is disabled
```

### Long labels

```wireframe 40x4 id=wrap-40
(●) Stop at the first test that fails
    and show its output
( ) Run every test and list the failures
    at the end
```

```text
Callouts (40x4, 0-based):
1. r0-r1 c4-c39  Option label -- wraps between words, under its own first column
2. r2 c0-c2  Mark -- on the first row of its option
```

```text
── chars ──
(●) Stop at the first test that fails
    and show its output
( ) Run every test and list the failures
    at the end
── style ──
aAa.pppp.pp.ppp.ppppp.pppp.pppp.ppppp
....ppp.pppp.ppp.pppppp
b.b.ppp.ppppp.pppp.ppp.pppp.ppp.pppppppp
....pp.ppp.ppp
── legend ──
.  default
b  fg=secondary -- the brackets of an empty mark
a  fg=accent -- the brackets of a filled mark
A  fg=accent bold -- the sign inside a filled mark
p  fg=primary -- a label
```

### Error in a field

```wireframe 40x4 id=field-error-40
Keep logs *
( ) For a week
( ) For a month
✘ Choose how long to keep them
```

```text
Callouts (40x4, 0-based):
1. r0 c0-c10  Field label -- `error`, with the required mark; the group has no label of its own here
2. r1-r2 c0-c2  Marks -- brackets in `error` while the field has one
3. r3 c0-c29  Message -- the field draws it, with its mark
```

```text
── chars ──
Keep logs *
( ) For a week
( ) For a month
✘ Choose how long to keep them
── style ──
eeee.eeee.e
e.e.ppp.p.pppp
e.e.ppp.p.ppppp
e.eeeeee.eee.eeee.ee.eeee.eeee
── legend ──
.  default
p  fg=primary -- a label
e  fg=error -- an error
```

### Narrow

```wireframe 12x4 id=narrow-12
Theme
( ) Light
(●) Same as
    terminal
```

```text
Callouts (12x4, 0-based):
1. r2-r3 c4-c11  Option label -- wraps under itself
```

```text
── chars ──
Theme
( ) Light
(●) Same as
    terminal
── style ──
ppppp
b.b.ppppp
aAa.pppp.pp
....pppppppp
── legend ──
.  default
b  fg=secondary -- the brackets of an empty mark
a  fg=accent -- the brackets of a filled mark
A  fg=accent bold -- the sign inside a filled mark
p  fg=primary -- a label
```

### Minimum

A group needs five columns: a mark, a blank and one column of label. In three or four columns the marks stand alone, and the group label is not drawn.

```wireframe 3x2 id=min-3
( )
(●)
```

```text
Callouts (3x2, 0-based):
1. r0-r1 c0-c2  Marks -- alone, one per option
```

```text
── chars ──
( )
(●)
── style ──
b.b
aAa
── legend ──
.  default
b  fg=secondary -- the brackets of an empty mark
a  fg=accent -- the brackets of a filled mark
A  fg=accent bold -- the sign inside a filled mark
```

### ASCII

```wireframe 40x6 id=ascii-40
Theme
( ) Light
(*) Dark
( ) Same as the terminal

( ) Light   (*) Dark   ( ) System
```

```text
Callouts (40x6, 0-based):
1. r2 c0-c2  Mark, chosen -- `*` for the dot
2. r1 c0-c2  Mark, empty -- the same
3. r5 c0-c32  A row -- the same marks and gaps
```

```text
── chars ──
Theme
( ) Light
(*) Dark
( ) Same as the terminal

( ) Light   (*) Dark   ( ) System
── style ──
ppppp
b.b.ppppp
aAa.pppp
b.b.pppp.pp.ppp.pppppppp

b.b.ppppp...aAa.pppp...b.b.pppppp
── legend ──
.  default
b  fg=secondary -- the brackets of an empty mark
a  fg=accent -- the brackets of a filled mark
A  fg=accent bold -- the sign inside a filled mark
p  fg=primary -- a label
```

### Without colour

```wireframe 40x5 id=no-colour-40
Theme
( ) Light
(●) Dark
( ) High contrast
    Needs 256 colours
```

```text
Callouts (40x5, 0-based):
1. r0 c0-c4  Group label -- bold
2. r2 c0-c2  Mark, chosen -- the dot is bold, the brackets plain
3. r2 c4-c7  Option label -- focused: bold and underlined
4. r3-r4 c0-c20  Option, disabled -- dim, its reason dim and italic
```

```text
── chars ──
Theme
( ) Light
(●) Dark
( ) High contrast
    Needs 256 colours
── style ──
MMMMM

.M..UUUU
m.m.mmmm.mmmmmmmm
....IIIII.III.IIIIIII
── legend ──
.  default
M  bold -- the sign inside a filled mark, or the name that has the focus
U  bold underline -- the label that has the focus
m  dim -- a hint, or something disabled
I  dim italic -- the reason something is disabled
```

## State model

| State            | Owner       | Type          | Reset or clamp rule                                                                                                                          |
| ---------------- | ----------- | ------------- | -------------------------------------------------------------------------------------------------------------------------------------------- |
| selection        | Binding     | `Value?`      | The program's. Read on every draw; the group only asks for another option. A value that no option has draws no dot and is left as it is.     |
| current option   | derived     | `Int?`        | The chosen option when it is enabled, otherwise the first enabled one; `nil` when none is. It shows the focus, and the arrows start from it. |
| layout           | derived     | column or row | From `axis`, the width, and whether an option has a hint or a reason.                                                                        |
| pressed option   | NodeState   | `Int?`        | Set from a press to its release; cleared when the option is disabled or gone.                                                                |
| is focused       | Environment | `Bool`        | One stop for the whole group; a group with no enabled option takes no focus.                                                                 |
| field is invalid | Environment | `Bool`        | Set by the field while it has an error; colours the marks.                                                                                   |

There is no cursor beside the choice, so once an enabled option is chosen, the focus and the dot always point at the same one.

## Key table

| Key            | Precondition                       | Effect                                                                            | Consumed |
| -------------- | ---------------------------------- | --------------------------------------------------------------------------------- | -------- |
| ↓, →           | focused                            | asks for the next enabled option after the current one; after the last, the first | yes      |
| ↑, ←           | focused                            | asks for the enabled option before the current one; before the first, the last    | yes      |
| Home, End      | focused                            | asks for the first or the last enabled option                                     | yes      |
| Space          | focused, current option not chosen | asks for the current option                                                       | yes      |
| Space          | focused, current option chosen     | none                                                                              | yes      |
| Enter          | focused, current option not chosen | asks for the current option                                                       | yes      |
| Enter          | focused, current option chosen     | none; goes on to the program, which can send the form                             | no       |
| Tab, Shift-Tab | always                             | none; focus leaves the group for the next or previous view                        | no       |
| any other key  | always                             | none                                                                              | no       |

All four arrows work in a column and in a row, so a row that turns into a column keeps its keys. A move that ends on the chosen option, as in a group with one enabled option, asks for nothing.

## Mouse table

| Event | Region                               | Precondition             | Effect                                                                              | Consumed |
| ----- | ------------------------------------ | ------------------------ | ----------------------------------------------------------------------------------- | -------- |
| click | Mark, Option label                   | option enabled           | moves focus to the group, then asks for that option; nothing more when it is chosen | yes      |
| click | Mark, Option label                   | option or group disabled | none; the click falls through to the views behind                                   | no       |
| click | Group label, Field label             | group enabled            | moves focus to the group and chooses nothing                                        | yes      |
| click | Hint, Reason                         | always                   | none; the click falls through                                                       | no       |
| click | the gap between two options of a row | always                   | none                                                                                | no       |
| drag  | Mark, Option label                   | pressed                  | let go off that option: asks for nothing                                            | yes      |
| wheel | any                                  | always                   | none; the view around it scrolls                                                    | no       |

A click is a press and its release on the same option. The blank between a mark and its label belongs to the target, and so do all rows of a wrapped label.

## Description

What a test and an assistive tool read. The label is the group's own, or that of the field around it when it has none.

| Part     | Group                                   | Option                                        |
| -------- | --------------------------------------- | --------------------------------------------- |
| role     | `radiogroup`                            | `radio`                                       |
| label    | `Theme`                                 | `Dark`                                        |
| value    | the label of the chosen option, or none | `on` for the chosen one, `off` for the others |
| hint     | the group's reason while disabled       | its hint, or its reason while disabled        |
| disabled | `true` while it is                      | `true` while it or the group is               |
| action   | `choose`, with the option it asks for   | `choose`                                      |

The options are described in order inside the group, so a reader can say "2 of 3".

## Sizing

The options are `Light`, `Dark` and `System`, with no group label.

| Proposal                 | Result | Rule                                           |
| ------------------------ | ------ | ---------------------------------------------- |
| nil x nil                | 10x3   | one row for each option, as wide as the widest |
| nil x nil, `.horizontal` | 33x1   | the options and three blanks between them      |
| 33 x 1, `.horizontal`    | 33x1   | fits exactly                                   |
| 28 x nil, `.horizontal`  | 10x3   | does not fit, so it stands as a column         |
| 200 x nil                | 10x3   | never grows past its content                   |
| 4 x nil                  | 3x3    | under five columns the marks stand alone       |
| 1 x nil                  | 1x3    | under three columns the dot or a blank         |

## Environment

Dark and light terminals draw the same cells; the roles take their colours from the terminal's own. The values are those of the Miniwinter themes in the [reference values](../tokens.md#reference-values).

| Part                                 | Role                         | Dark         | Light        | `NO_COLOR`                         |
| ------------------------------------ | ---------------------------- | ------------ | ------------ | ---------------------------------- |
| label                                | `primary`                    | default text | default text | plain                              |
| label with the focus                 | `focus`, bold and underlined | `#d8d4cd`    | `#312e29`    | bold and underlined                |
| brackets, empty                      | `secondary`                  | `#888e8d`    | `#646562`    | plain                              |
| brackets, filled                     | `accent`                     | `#a6e1e2`    | `#005657`    | plain                              |
| sign                                 | `accent`, bold               | `#a6e1e2`    | `#005657`    | bold                               |
| hint                                 | `secondary`                  | `#888e8d`    | `#646562`    | dim                                |
| brackets and sign in a failing field | `error`                      | `#fac5c7`    | `#5c1b24`    | plain; the field's message says it |
| anything disabled                    | `disabled`                   | `#6b7475`    | `#7e807f`    | dim                                |
| reason                               | `disabled`, italic           | `#6b7475`    | `#7e807f`    | dim and italic                     |

## Primitive dependencies

[Text](../primitives/text.md) draws the labels and hints and wraps them. [Linear stacks](../primitives/stacks.md) set the options in a column or a row, and [ViewThatFits](../primitives/view-that-fits.md) picks between the two. [Field](../kinds/field.md) names the group in a form and carries its error.

## Requirements

- `mark keeps three cells in every charset` (anatomy; states: ASCII)
- `row that does not fit stands as a column` (states: In a row; sizing: 28 x nil)
- `option with a hint makes the group a column` (state model: layout)
- `value that no option has draws no dot` (state model: selection)
- `marks turn to the error colour in a failing field` (states: Error in a field)
- `description names the chosen option` (description: value)

### Focus

- `tab visits the group once` (key table: Tab)
- `arrow asks for the next option` (key table: ↓, →)
- `arrow passes a disabled option by` (key table: ↓, →)
- `arrow goes round at the ends` (key table: ↓, →; ↑, ←)
- `space chooses the first option when nothing is chosen` (key table: Space)
- `enter goes on to the program once there is a choice` (key table: Enter)
- `group with no enabled option takes no focus` (state model: is focused)

### Pointer

- `press on a wrapped label row chooses its option` (mouse table: click, Option label)
- `press on the group label chooses nothing` (mouse table: click, Group label)
- `release off the option asks for nothing` (mouse table: drag)

## Degradation

- **`NO_COLOR`.** The dot says the choice, bold and underline say the focus, dim says disabled. No cell moves.
- **ASCII.** The dot is `*`. The brackets and the blank stay.
- **Narrow.** A row becomes a column, then labels wrap; under five columns the marks stand alone.

## Open questions

### What an arrow does

Proposed: A. The group has the focus on `Light`, and a person presses ↓ once:

```text
A   before          after ↓
    (●) Light       ( ) Light
    ( ) Dark        (●) Dark     chosen
    ( ) System      ( ) System

B   before          after ↓      after Space
    ❯ (●) Light       (●) Light    ( ) Light
      ( ) Dark      ❯ ( ) Dark   ❯ (●) Dark
      ( ) System      ( ) System   ( ) System
```

This page draws A, the recommendation: it is what a web form and the chips of [`Picker`](picker.md#radio-group) do, it takes one key instead of two, and there is no second mark to explain. B is Textual's and Terminal.Gui's way. It is safer where a choice starts something slow, but a person who presses ↓ and Tab leaves without having chosen, and the group needs two more columns for the pointer.

The look of the marks and the public names are decided together with the [checkbox](checkbox.md#open-questions).
