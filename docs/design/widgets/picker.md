---
kind: widget
status: implemented
swift: Picker
---

# Picker

A choice of one from a set of options, with a label. The program owns the choice; a picker draws it and asks for another. Its style says how it looks: a menu that opens from one row, radio buttons that keep every option in sight, or named segments in a row.

Use radio buttons for two to five options that a person should compare, and segments for two to four short words. Use the menu, which is the default, for more options or where one row must do. A yes or a no is a [`Toggle`](toggle.md), and several choices at once are checkboxes or a [`MultiPicker`](multi-picker.md). A long list to search, with a preview, is a [`SearchPanel`](../kinds/picker.md), which opens a window over the screen.

This page has the names, the styles, and everything about the radio group and the segments. How the menu is drawn, how its search works, and what is sent to a terminal that draws its own controls, is on the [Select](../kinds/select.md) page. How a program writes a picker is in the documentation of [`Picker`](../../../Sources/TesseraWidgets/TesseraWidgets.docc/Extensions/Picker.md).

## Prior art

- **SwiftUI.** [`Picker`](https://developer.apple.com/documentation/swiftui/picker) is one control with styles, set by [`pickerStyle(_:)`](https://developer.apple.com/documentation/swiftui/view/pickerstyle%28_:%29) for one picker or a whole screen. Copy the name, the modifier and the styles `.menu`, `.radioGroup` and `.segmented`. The options are tagged texts, as there, but the builder makes `Choice` values of them, not views, because a menu, its search and a terminal that draws its own controls need them as data. A tag of another type than the selection's does not compile; SwiftUI leaves such an option unselectable. [`.radioGroup`](https://developer.apple.com/documentation/swiftui/pickerstyle/radiogroup) is meant for two to five options, and `horizontalRadioGroupLayout()` puts them in a row; copy the range and both layouts. [`.inline`](https://developer.apple.com/documentation/swiftui/pickerstyle/inline) sets the options among the views around the picker; reject it, since a group here is one stop for Tab. The [Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/toggles) call a mixed radio button rarely useful; there is none here.
- **W3C.** In the [radio group pattern](https://www.w3.org/WAI/ARIA/apg/patterns/radio/) Tab enters and leaves the group once, an arrow moves to the next option and chooses it, past the last to the first, and Space chooses the focused option. Copy it whole.
- **Textual.** [`RadioSet`](https://github.com/Textualize/textual/blob/main/src/textual/widgets/_radio_set.py) takes the focus as one view, and its arrows go round. Copy that. Its arrows move only a cursor, and Enter or Space chooses; reject that, since a person who presses ↓ and Tab would leave without having chosen, and the cursor needs a mark of its own.
- **Terminal.Gui.** [`OptionSelector`](https://github.com/gui-cs/Terminal.Gui/blob/main/Terminal.Gui/Views/Selectors/OptionSelector.cs) chooses with Space, and with Enter chooses and accepts. Copy the idea that Enter goes on to the form.
- **Ratatui.** It has no radio button of its own. [rat-widget's `Radio`](https://github.com/thscharler/rat-salsa/blob/master/rat-widget/src/radio.rs) chooses with all four arrows, Home and End, in a column or a row. Copy the keys; reject Delete, which clears the choice.
- **huh and Ink UI.** Neither has radio buttons: [huh](https://github.com/charmbracelet/huh/blob/main/keymap.go) and [Ink UI](https://github.com/vadimdemedes/ink-ui/blob/main/source/components/select/select-option.tsx) have a list with a pointer, where Enter takes the row.

## API direction

```swift
Picker("Theme", selection: $settings.theme) {
    Text("Light").tag(.light)
    Text("Dark").tag(.dark)
    Text("Same as the terminal").tag(.terminal)
}

Field("Keep logs") {
    Picker(selection: settings.retention) {
        Text("For a week").tag(.week).hint("Enough to look into a failure")
        Text("For ever").tag(.forever).disabled(reason: "Your plan keeps logs for 30 days")
    }
    .onChange { retention in model.setRetention(retention) }
    .pickerStyle(.radioGroup)
}
.required()

Picker("Region", selection: $region) {
    Section("West") {
        Text("Oregon").tag("us-west-2")
    }
    Section("East") {
        ForEach(eastern) { region in Text(region.name).tag(region.id) }
    }
}
.placeholder("Pick a region")
.searchable()
```

```swift
public struct Picker<Value: Hashable>: View {
    public init(
        _ label: String? = nil, selection: Value?,
        @ChoiceBuilder<Value> options: () -> ChoiceGroup<Value>)
    public init(
        _ label: String? = nil, selection: Binding<Value>,
        @ChoiceBuilder<Value> options: () -> ChoiceGroup<Value>)
    public init(
        _ label: String? = nil, selection: Binding<Value?>,
        @ChoiceBuilder<Value> options: () -> ChoiceGroup<Value>)

    public func placeholder(_ text: String) -> Self
    public func disabled(_ disabled: Bool = true) -> Self
    public func disabled(reason: String) -> Self
    public func onChange(_ perform: @escaping (Value) -> Void) -> Self

    // Radio group
    public func axis(_ axis: Axis) -> Self

    // Menu
    public func controlSize(_ size: ControlSize) -> Self
    public func searchable(_ searchable: Bool = true) -> Self
    package func query(_ query: String) -> Self
    package func cursor(_ offset: Int) -> Self
    package func total(_ total: Int) -> Self
    package func emptyText(_ text: String) -> Self
    package func active(_ value: Value?) -> Self
    package func open(_ open: Bool = true) -> Self
    package func onToggle(_ perform: @escaping (Bool) -> Void) -> Self
    package func onEdit(_ perform: @escaping (String, Int) -> Void) -> Self
}

extension Text {
    public func tag<Value: Hashable>(_ value: Value) -> Choice<Value>
}

public struct Choice<Value: Hashable> {  // shared with TabBar and Question
    public func id(_ id: String) -> Self
    public func icon(_ icon: IconName) -> Self
    public func hint(_ hint: String) -> Self
    public func disabled(_ disabled: Bool = true) -> Self
    public func disabled(reason: String) -> Self
}

public struct PickerStyle: Hashable, Sendable {  // no public initializer
    public static let automatic: PickerStyle
    public static let menu: PickerStyle
    public static let quietMenu: PickerStyle
    public static let radioGroup: PickerStyle
    public static let segmented: PickerStyle
}

extension View {
    public func pickerStyle(_ style: PickerStyle) -> some View
}
```

- The choice comes in as a value with `onChange`, or as a `Binding`. With both, the binding is written first. An optional one can start as `nil`, for a question that must be answered; nothing in the picker sets it back to `nil`.
- A value can be of any `Hashable` type. An option is a `Text` tagged with its value. `ChoiceBuilder` takes `if`, `switch`, `for`, `ForEach` and `Section`, whose heading only a menu draws; a text with no tag does not compile. Of two options with one value, the first is offered.
- A value that no option has is left as it is. The radio group and the segments then show nothing chosen. The menu shows a `String` as it is written and the `placeholder` for any other type.
- Options may show the same label: their values tell them apart, and the menu's cursor and a press stay on the option they were on when the list changes. `id(_:)` names an option [on the wire](#on-the-wire); only one whose label changes on screen, and whose value is no text, needs it.
- Modifiers for one style do nothing in the others, so a screen can change its style and keep its pickers as they are. The picker with the focus keeps it, and an open menu closes when the new style has none.
- A picker holds one value. An answer that is not in the list belongs in an [`Input`](../kinds/input.md) beside it.
- `pickerStyle` works on any view, so it comes after the modifiers that belong to `Picker`.

### Styles

| Style         | Drawing                        | Width                                   | Use                         |
| ------------- | ------------------------------ | --------------------------------------- | --------------------------- |
| `.automatic`  | the menu                       | as the menu                             | the default                 |
| `.menu`       | `Theme  Dark           ▾`      | [the menu's](../kinds/select.md#sizing) | many options, or one row    |
| `.quietMenu`  | `Dark ▾`                       | its content                             | toolbars, and inside a line |
| `.radioGroup` | `○ Light` over `◉ Dark`        | its content                             | two to five to compare      |
| `.segmented`  | `Theme    Light ▐Dark▌ System` | fills its row                           | two to four short words     |

What each draws of an option and of the picker:

| Part                 | Menus                        | Radio group           | Segments        |
| -------------------- | ---------------------------- | --------------------- | --------------- |
| label of the picker  | muted, before the value      | over the options      | at the left     |
| `placeholder`        | while nothing is chosen      | not drawn             | not drawn       |
| `hint` of an option  | at the right edge of its row | under its label       | not drawn       |
| reason of an option  | in place of its hint         | in place of its hint  | not drawn       |
| reason of the picker | under it                     | under the last option | under the label |
| `icon`, `group`      | in the list                  | not drawn             | not drawn       |

### Which style draws

1. The nearest `pickerStyle` wins: the one on the picker itself, else the one on its closest ancestor. One modifier can set a whole screen, and one picker in it can differ.
2. With none set, the style is `.automatic`, which is the menu, inside a [`Field`](../kinds/field.md) too. A [form](form.md#choice-row) draws the row of a picker itself, with its list under the row.
3. `.pickerStyle(.automatic)` nearer to the picker takes back a style set further out.

The styles are built in. A program cannot draw its own in 1.0, as it can for a [`Toggle`](toggle.md#your-own-style): a menu, a group and a row of segments each move the focus in their own way, and a drawing alone does not describe that. `PickerStyle` has no public initializer, so a way to make one can be added later and every call above stays as it is.

### On the wire

Every style describes the same [`select`](../kinds/select.md) kind, with the label, the options, the value and the disabling:

| Style                       | `variant` sent | A terminal that draws its own controls shows |
| --------------------------- | -------------- | -------------------------------------------- |
| `.automatic`, `.menu`       | none           | its menu                                     |
| `.quietMenu`                | `quiet`        | its quiet menu                               |
| `.radioGroup`, `.segmented` | none           | its menu                                     |

There is no radio group and no segmented kind, so such a terminal shows a menu with the same options, and a choice there arrives as it does from a radio button. The search, the query and the open state are sent only by the menu styles.

The kind's values are texts, and no two options of a list have the same one. An option's text is its `id`, else a `String` value as it is, else a `String` raw value, else its label. Where an earlier option has that text, a number follows it: `Work`, `Work 2`. It is never the option's place in the list, because an answer can arrive after the list has changed.

An option named by its label is known by its value. It keeps its text while the list is sorted, filtered or loaded again, and the text of an option that has left is kept from the others. Where all the values of one label leave the list and as many arrive in it at once, they are the same options with new contents and keep their texts. The texts of options that left are remembered up to the number of those listed, or 32 in a shorter list, the oldest being forgotten first.

- **An answer** chooses the option of the present list that has its text. When none has it any more, the answer is dropped and nothing changes. An option whose label changes while the picker is on screen is sent under a new text, so an answer for `Dark (2)` chooses nothing once it reads `Dark (3)`.
- **A choice that no option has** is sent as it is when it is a `String` that is no other option's text. Anything else sends no value, and the terminal shows its placeholder.

A [`SearchPanel`](../kinds/picker.md) is not a style of `Picker`: it sends the kind `picker`, and has rows, a preview and a window of its own.

### From `Select`

`Picker` replaces the view `Select`; the kind on the wire keeps its name. The window that was called `Picker` is `SearchPanel`.

| `Select`                                                          | `Picker`                                                                                                |
| ----------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------- |
| `Select(options, selection: value)`                               | `Picker(selection: value) { … }`                                                                        |
| `label("Theme")`                                                  | the first argument, `Picker("Theme", …)`                                                                |
| `SelectOption("eu", …)`, or a string literal                      | `Text("Europe").tag("eu")`                                                                              |
| an option's `icon`, `group`                                       | `icon(_:)` on the option, `Section(_:)` around it                                                       |
| an option's `detail`                                              | `hint(_:)` on the option                                                                                |
| an option's `disabled`                                            | `disabled()`, or now with a reason                                                                      |
| `variant(.field)`, `variant(.quiet)`                              | `pickerStyle(.menu)`, `pickerStyle(.quietMenu)`                                                         |
| `placeholder`, `controlSize`, `disabled`, `onChange`              | the same; `onChange` gets the program's value                                                           |
| `active(value)`, which takes `nil` too                            | the same, with a value of the program's type                                                            |
| `open`, `query`, `cursor`, `total`, `emptyText`                   | the same                                                                                                |
| `search`                                                          | `searchable`                                                                                            |
| `onToggle`, `onEdit`                                              | the same                                                                                                |
| a selection with no option shows its text                         | the same for a `String`, else the `placeholder`                                                         |
| a press on the label of its field                                 | the same for the menus: it opens the list. A radio group and segments take the focus and choose nothing |
| the window `Picker`                                               | `SearchPanel`                                                                                           |
| `PickerItem`, `PickerAction` and every other `Picker…` type of it | `SearchPanelItem`, `SearchPanelAction` and so on                                                        |
| not there                                                         | a `Binding`, any value type, `axis`, two styles                                                         |

## Anatomy

### Radio group

```wireframe 40x4 id=anatomy
Theme
○ Light
◉ Dark
○ Same as the terminal
```

```text
Callouts (40x4, 0-based):
1. r0 c0-c4  Group label -- `primary`, over the options
2. r2 c0  Mark, chosen -- `◉` in `accent` bold
3. r1 c0  Mark, not chosen -- `○` in `secondary`
4. r1-r3 c0-c21  Options -- one row each, a mark, one blank and an option label
```

```text
── chars ──
Theme
○ Light
◉ Dark
○ Same as the terminal
── style ──
ppppp
b.ppppp
A.pppp
b.pppp.pp.ppp.pppppppp
── legend ──
.  default
b  fg=secondary -- the mark of an option that is not chosen
A  fg=accent bold -- the mark of the chosen option
p  fg=primary -- a label
```

- **Mark.** One cell, `◉` for the chosen option and `○` for the others, so its label starts in the third column. The dot says the choice without colour, and a round mark tells a radio button from the square brackets of a [checkbox](toggle.md#anatomy). In [ASCII](#ascii) the marks are three cells, `(*)` and `( )`.
- **Option label.** It wraps and is never cut.
- **Group label.** It names the group. Inside a [`Field`](../kinds/field.md) leave it out: the field's label names the group and stands in the same place.
- **Hint and reason.** Under the option they belong to; the reason for the whole group being disabled stands under the last option.

### Segments

```wireframe 40x1 id=segments-40
Theme               Light ▐Dark▌ System
```

```text
Callouts (40x1, 0-based):
1. r0 c0-c4  Label -- `primary`, at the left
2. r0 c26-c31  Segment, chosen -- `solid(accent)` between caps
3. r0 c19-c25  Segment -- `secondary` on `surface`, one blank on each side of its name
```

```text
── chars ──
Theme               Light ▐Dark▌ System
── style ──
ppppp..............ssssssscAAAAcssssssss
── legend ──
.  default
p  fg=primary -- a label
s  fg=secondary bg=surface -- a segment that is not chosen, on the well
c  fg=accent -- the caps of the chosen segment
A  fg=contrast bg=accent bold -- the chosen segment, `solid(accent)`
```

This is the segmented control of a [`Toggle`](toggle.md#styles), with any number of names. It has the same colours, caps and width: a segment never changes its width when it is chosen. Without a label the segments stand alone, as wide as their names, and the current one shows the focus: the chosen segment is filled in `focus`, and while nothing is chosen the first enabled one has its name in `focus`, bold and underlined. With `NO_COLOR` the chosen one is underlined too, since both fills are reverse video there. It is not a [`StatusItem`](../kinds/seg.md), which is one part of a status line and shows a fact, not a choice.

## States

The first states are the radio group's, the last three the segments'. The menu's are on the [Select](../kinds/select.md#states) page.

### In a row

`axis(.horizontal)` puts the options side by side, three blanks apart. A mark stands one blank from its own label, so the wider gap shows which label it belongs to.

```wireframe 40x2 id=row-40
Theme
○ Light   ◉ Dark   ○ System
```

```text
Callouts (40x2, 0-based):
1. r1 c0-c6  Option -- a mark, one blank and its label
2. r1 c10-c15  Option, chosen -- three blanks after the one before it
```

```text
── chars ──
Theme
○ Light   ◉ Dark   ○ System
── style ──
ppppp
b.ppppp...A.pppp...b.pppppp
── legend ──
.  default
b  fg=secondary -- the mark of an option that is not chosen
A  fg=accent bold -- the mark of the chosen option
p  fg=primary -- a label
```

A row that does not hold every option stands as a column, never as two half rows, so the order stays plain:

```wireframe 24x4 id=row-narrow-24
Theme
○ Light
◉ Dark
○ System
```

```text
Callouts (24x4, 0-based):
1. r1-r3 c0-c7  Options -- 27 columns do not fit in 24, so every option takes its own row
```

```text
── chars ──
Theme
○ Light
◉ Dark
○ System
── style ──
ppppp
b.ppppp
A.pppp
b.pppppp
── legend ──
.  default
b  fg=secondary -- the mark of an option that is not chosen
A  fg=accent bold -- the mark of the chosen option
p  fg=primary -- a label
```

A group with a hint or a reason on an option always stands as a column.

### Focused

```wireframe 40x4 id=focused-40
Theme
○ Light
◉ Dark
○ Same as the terminal
```

```text
Callouts (40x4, 0-based):
1. r0 c0-c4  Group label -- `focus`, bold
2. r2 c2-c5  Option label -- the current option: `focus`, bold and underlined
```

```text
── chars ──
Theme
○ Light
◉ Dark
○ Same as the terminal
── style ──
fffff
b.ppppp
A.FFFF
b.pppp.pp.ppp.pppppppp
── legend ──
.  default
b  fg=secondary -- the mark of an option that is not chosen
A  fg=accent bold -- the mark of the chosen option
p  fg=primary -- a label
F  fg=focus bold underline -- the label that has the focus
f  fg=focus bold -- the name of the field or group that has the focus
```

After ↓, which moves the focus and the choice together:

```wireframe 40x4 id=focused-down-40
Theme
○ Light
○ Dark
◉ Same as the terminal
```

```text
Callouts (40x4, 0-based):
1. r3 c0-c21  Option -- ↓ chose it, and the focus is on it
```

```text
── chars ──
Theme
○ Light
○ Dark
◉ Same as the terminal
── style ──
fffff
b.ppppp
b.pppp
A.FFFFFFFFFFFFFFFFFFFF
── legend ──
.  default
b  fg=secondary -- the mark of an option that is not chosen
A  fg=accent bold -- the mark of the chosen option
p  fg=primary -- a label
F  fg=focus bold underline -- the label that has the focus
f  fg=focus bold -- the name of the field or group that has the focus
```

### Nothing chosen

```wireframe 40x4 id=no-choice-40
Theme
○ Light
○ Dark
○ Same as the terminal
```

```text
Callouts (40x4, 0-based):
1. r1 c2-c6  Option label -- the first option that can be chosen has the focus; nothing is chosen until a key or a press
```

```text
── chars ──
Theme
○ Light
○ Dark
○ Same as the terminal
── style ──
fffff
b.FFFFF
b.pppp
b.pppp.pp.ppp.pppppppp
── legend ──
.  default
b  fg=secondary -- the mark of an option that is not chosen
p  fg=primary -- a label
F  fg=focus bold underline -- the label that has the focus
f  fg=focus bold -- the name of the field or group that has the focus
```

### Hover

No style has a hover look of its own beyond the menu's rows: nothing changes under the pointer until a press.

### Hints and a disabled option

```wireframe 40x8 id=hints-40
Keep logs
◉ For a week
  Enough to look into a failure
○ For a month
  Counts towards the storage of your
  team
○ For ever
  Your plan keeps logs for 30 days
```

```text
Callouts (40x8, 0-based):
1. r2 c2-c30  Hint -- `secondary`, from the first column of the option label
2. r4-r5 c2-c37  Hint -- wraps as the label does
3. r6 c0-c9  Option, disabled -- `disabled`; the arrows pass it by
4. r7 c2-c33  Reason -- `disabled` in italic, where its hint would stand
```

```text
── chars ──
Keep logs
◉ For a week
  Enough to look into a failure
○ For a month
  Counts towards the storage of your
  team
○ For ever
  Your plan keeps logs for 30 days
── style ──
pppp.pppp
A.ppp.p.pppp
..dddddd.dd.dddd.dddd.d.ddddddd
b.ppp.p.ppppp
..dddddd.ddddddd.ddd.ddddddd.dd.dddd
..dddd
x.xxx.xxxx
..iiii.iiii.iiiii.iiii.iii.ii.iiii
── legend ──
.  default
b  fg=secondary -- the mark of an option that is not chosen
A  fg=accent bold -- the mark of the chosen option
p  fg=primary -- a label
d  fg=secondary -- a hint
x  fg=disabled -- disabled
i  fg=disabled italic -- the reason something is disabled
```

### Disabled

```wireframe 40x4 id=disabled-40
Theme
○ Light
◉ Dark
Set by your team
```

```text
Callouts (40x4, 0-based):
1. r0-r2 c0-c6  Group, disabled -- label, marks and options in `disabled`; the marks still says the choice
2. r3 c0-c15  Group reason -- `disabled` in italic, under the options
```

```text
── chars ──
Theme
○ Light
◉ Dark
Set by your team
── style ──
xxxxx
x.xxxxx
x.xxxx
iii.ii.iiii.iiii
── legend ──
.  default
x  fg=disabled -- disabled
i  fg=disabled italic -- the reason something is disabled
```

### Long labels

```wireframe 40x4 id=wrap-40
◉ Stop at the first test that fails and
  show its output
○ Run every test and list the failures
  at the end
```

```text
Callouts (40x4, 0-based):
1. r0-r1 c2-c38  Option label -- wraps between words, under its own first column
2. r2 c0  Mark -- on the first row of its option
```

```text
── chars ──
◉ Stop at the first test that fails and
  show its output
○ Run every test and list the failures
  at the end
── style ──
A.pppp.pp.ppp.ppppp.pppp.pppp.ppppp.ppp
..pppp.ppp.pppppp
b.ppp.ppppp.pppp.ppp.pppp.ppp.pppppppp
..pp.ppp.ppp
── legend ──
.  default
b  fg=secondary -- the mark of an option that is not chosen
A  fg=accent bold -- the mark of the chosen option
p  fg=primary -- a label
```

### Error in a field

```wireframe 40x4 id=field-error-40
Keep logs *
○ For a week
○ For a month
✘ Choose how long to keep them
```

```text
Callouts (40x4, 0-based):
1. r0 c0-c10  Field label -- `error`, with the required mark; the group has no label of its own here
2. r1-r2 c0  Marks -- in `error` while the field has one
3. r3 c0-c29  Message -- the field draws it, with its mark
```

```text
── chars ──
Keep logs *
○ For a week
○ For a month
✘ Choose how long to keep them
── style ──
eeeeeeeeeee
e.ppp.p.pppp
e.ppp.p.ppppp
eeeeeeeeeeeeeeeeeeeeeeeeeeeeee
── legend ──
.  default
p  fg=primary -- a label
e  fg=error -- an error
```

### Narrow

```wireframe 12x4 id=narrow-12
Theme
○ Light
◉ Same as
  terminal
```

```text
Callouts (12x4, 0-based):
1. r2-r3 c2-c9  Option label -- wraps under itself
```

```text
── chars ──
Theme
○ Light
◉ Same as
  terminal
── style ──
ppppp
b.ppppp
A.pppp.pp
..pppppppp
── legend ──
.  default
b  fg=secondary -- the mark of an option that is not chosen
A  fg=accent bold -- the mark of the chosen option
p  fg=primary -- a label
```

### Minimum

A radio group needs three columns: a mark, a blank and one column of label. In one or two columns the marks stand alone, and the group label is not drawn. In ASCII a mark is three cells, so the group needs five.

```wireframe 1x2 id=min-1
○
◉
```

```text
Callouts (1x2, 0-based):
1. r0-r1 c0  Marks -- alone, one per option
```

```text
── chars ──
○
◉
── style ──
b
A
── legend ──
.  default
b  fg=secondary -- the mark of an option that is not chosen
A  fg=accent bold -- the mark of the chosen option
```

### ASCII

ASCII has no round marks of one cell, so a mark is three and every label starts two columns further in.

```wireframe 40x6 id=ascii-40
Theme
( ) Light
(*) Dark
( ) Same as the terminal

( ) Light   (*) Dark   ( ) System
```

```text
Callouts (40x6, 0-based):
1. r2 c0-c2  Mark, chosen -- `(*)`, brackets in `accent`, the `*` in `accent` bold
2. r1 c0-c2  Mark, not chosen -- `( )`, brackets in `secondary`
3. r5 c0-c32  A row -- the same gaps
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
○ Light
◉ Dark
○ High contrast
  Needs 256 colours
```

```text
Callouts (40x5, 0-based):
1. r0 c0-c4  Group label -- bold
2. r2 c0  Mark, chosen -- bold
3. r2 c2-c5  Option label -- focused: bold and underlined
4. r3-r4 c0-c18  Option, disabled -- dim, its reason dim and italic
```

```text
── chars ──
Theme
○ Light
◉ Dark
○ High contrast
  Needs 256 colours
── style ──
MMMMM

M.UUUU
m.mmmm.mmmmmmmm
..IIIII.III.IIIIIII
── legend ──
.  default
M  bold -- the mark of the chosen option, or the name that has the focus
U  bold underline -- the label that has the focus
m  dim -- a hint, or something disabled
I  dim italic -- the reason something is disabled
```

### Segments with the focus

```wireframe 40x1 id=segments-focused-40
Theme               Light ▐Dark▌ System
```

```text
Callouts (40x1, 0-based):
1. r0 c0-c4  Label -- `focus`, bold and underlined
2. r0 c19-c39  Segments -- the names that are not chosen turn `primary`; the chosen one keeps its colours
```

```text
── chars ──
Theme               Light ▐Dark▌ System
── style ──
FFFFF..............qqqqqqqcAAAAcqqqqqqqq
── legend ──
.  default
F  fg=focus bold underline -- the label that has the focus
q  fg=primary bg=surface -- a segment that is not chosen, while focused
c  fg=accent -- the caps of the chosen segment
A  fg=contrast bg=accent bold -- the chosen segment, `solid(accent)`
```

### Segments with nothing chosen, or disabled

```wireframe 40x4 id=segments-states-40
Theme               Light  Dark  System

Theme               Light ▐Dark▌ System
Set by your team
```

```text
Callouts (40x4, 0-based):
1. r0 c19-c39  Segments -- none has caps while nothing is chosen
2. r0 c33-c39  Segment, disabled -- `disabled` on `surface`; the arrows pass it by
3. r2 c0-c39  Picker, disabled -- the label and every segment in `disabled`, the chosen one reversed
4. r3 c0-c15  Reason -- `disabled` in italic, under the label
```

```text
── chars ──
Theme               Light  Dark  System

Theme               Light ▐Dark▌ System
Set by your team
── style ──
ppppp..............sssssssssssssXXXXXXXX

xxxxx..............XXXXXXXxRRRRxXXXXXXXX
iii.ii.iiii.iiii
── legend ──
.  default
p  fg=primary -- a label
s  fg=secondary bg=surface -- a segment that is not chosen, on the well
x  fg=disabled -- disabled
X  fg=disabled bg=surface -- a segment that is not chosen, disabled
R  fg=disabled reverse -- the chosen segment, disabled
i  fg=disabled italic -- the reason something is disabled
```

### Segments that do not fit

Segments that do not fit beside their label stand under it, at the right edge. In a row that does not hold them all the picker draws the [menu](../kinds/select.md), with the menu's keys and clicks, so every option can still be reached with a mouse (owner to weigh; the alternative draws the chosen segment alone, and only an arrow key changes it). It turns back into segments when there is room, and an open list closes then. A segmented [`Toggle`](toggle.md#mixed-in-the-other-styles) has only two sides, so it stays a toggle.

```wireframe 24x2 id=segments-under-24
Theme
    Light ▐Dark▌ System
```

```text
Callouts (24x2, 0-based):
1. r1 c3-c23  Segments -- 28 columns do not fit in 24, so they take the next row
```

```text
── chars ──
Theme
    Light ▐Dark▌ System
── style ──
ppppp
...ssssssscAAAAcssssssss
── legend ──
.  default
p  fg=primary -- a label
s  fg=secondary bg=surface -- a segment that is not chosen, on the well
c  fg=accent -- the caps of the chosen segment
A  fg=contrast bg=accent bold -- the chosen segment, `solid(accent)`
```

```wireframe 16x1 id=segments-menu-16
 Theme  Dark  ▾
```

```text
Callouts (16x1, 0-based):
1. r0 c1-c5  Label -- in the menu's own place and colour
2. r0 c14  Marker -- the menu's trigger, as wide as the row
```

```text
── chars ──
 Theme  Dark  ▾
── style ──
uvvvvvuuuuuuuuvu
── legend ──
.  default
u  fg=primary bg=surface -- the menu's trigger
v  fg=secondary bg=surface -- the label and the marker
```

## State model

The radio group and the segments; the menu adds its [open state, cursor and query](../kinds/select.md#state-model).

| State            | Owner       | Type          | Reset or clamp rule                                                                                                                             |
| ---------------- | ----------- | ------------- | ----------------------------------------------------------------------------------------------------------------------------------------------- |
| selection        | Binding     | `Value?`      | The program's. Read on every draw; a picker only asks for another option. A value that no option has shows nothing chosen and is left as it is. |
| current option   | derived     | `Int?`        | The chosen option when it is enabled, otherwise the first enabled one; `nil` when none is. It shows the focus, and the arrows start from it.    |
| layout           | derived     | column or row | A radio group's: from `axis`, the width, and whether an option has a hint or a reason.                                                          |
| style            | Environment | `PickerStyle` | The nearest one set; `.automatic` when none is.                                                                                                 |
| pressed option   | the press   | `String?`     | The text of the option a press began on, which the press holds until its release; nothing is asked for when that option is disabled or gone.    |
| is focused       | Environment | `Bool`        | One stop for the whole group; a group with no enabled option takes no focus, nor does a picker over a constant binding.                         |
| field is invalid | Environment | `Bool`        | Set by the field while it has an error; colours the marks.                                                                                      |

There is no cursor beside the choice, so once an enabled option is chosen, the focus and the choice are always on the same one.

A picker over a `.constant` binding shows its value and never changes, in every style: it takes no focus, key or click, does not call `onChange`, and its menu stays shut even with `open`. It draws and is described as an enabled one, since nothing says it is disabled; the program adds `disabled` when it should look so. It is still its field's control, so it has the field's name. The alternatives are to draw it disabled, or to keep it live and only call `onChange` (owner to weigh).

## Key table

The radio group; the [menu](../kinds/select.md#key-table) has its own.

| Key                 | Precondition                       | Effect                                                                            | Consumed |
| ------------------- | ---------------------------------- | --------------------------------------------------------------------------------- | -------- |
| ↓, →, `j`, `l`      | focused                            | asks for the next enabled option after the current one; after the last, the first | yes      |
| ↑, ←, `k`, `h`      | focused                            | asks for the enabled option before the current one; before the first, the last    | yes      |
| Home, End, `g`, `G` | focused                            | asks for the first or the last enabled option                                     | yes      |
| Space               | focused, current option not chosen | asks for the current option                                                       | yes      |
| Space               | focused, current option chosen     | none                                                                              | yes      |
| Enter               | focused, current option not chosen | asks for the current option                                                       | yes      |
| Enter               | focused, current option chosen     | none; goes on to the program, which can send the form                             | no       |
| Tab, Shift-Tab      | always                             | none; focus leaves the group for the next or previous view                        | no       |
| any other key       | always                             | none                                                                              | no       |
| any key             | over a constant binding            | none; it has no focus, so no key reaches it                                       | no       |

All four arrows, and `h`, `j`, `k` and `l`, work in a column and in a row, so a row that turns into a column keeps its keys. A move that ends on the chosen option, as in a group with one enabled option, asks for nothing.

Segments take the same keys, with two differences: ←, →, `h` and `l` stop at the first and the last segment, as they do on a segmented [`Toggle`](toggle.md#key-table), and ↑, ↓, `j` and `k` do nothing and go on. While segments that do not fit are drawn as the menu, the menu's keys apply.

## Mouse table

The radio group; the [menu](../kinds/select.md#mouse-table) has its own.

| Event | Region                               | Precondition                                         | Effect                                                                              | Consumed                           |
| ----- | ------------------------------------ | ---------------------------------------------------- | ----------------------------------------------------------------------------------- | ---------------------------------- |
| click | Mark, Option label                   | option enabled                                       | moves focus to the group, then asks for that option; nothing more when it is chosen | yes                                |
| click | Mark, Option label                   | option or group disabled, or over a constant binding | none; the click falls through to the views behind                                   | no                                 |
| click | Group label                          | group enabled                                        | moves focus to the group and chooses nothing                                        | yes                                |
| click | Field label                          | group enabled                                        | moves focus to the group and chooses nothing                                        | the press, when it moves the focus |
| click | Field label                          | over a constant binding                              | none, and no other control in the field takes it                                    | no                                 |
| click | Hint, Reason                         | always                                               | none; the click falls through                                                       | no                                 |
| click | the gap between two options of a row | always                                               | none                                                                                | no                                 |
| drag  | Mark, Option label                   | pressed                                              | let go off that option: asks for nothing                                            | yes                                |
| wheel | any                                  | always                                               | none; the view around it scrolls                                                    | no                                 |

A click is a press and its release on the same option. The blank between a mark and its label belongs to the target, and so do all rows of a wrapped label.

A segment answers as an option does, its two blanks included.

## Description

What a test and an assistive tool read, the same in every style. The label is the picker's own, or that of the field around it when it has none.

| Part     | Value                                                           |
| -------- | --------------------------------------------------------------- |
| role     | `select`                                                        |
| label    | `Theme`                                                         |
| value    | the label of the chosen option, or none                         |
| options  | in order: label, hint or reason, and whether each can be chosen |
| hint     | the picker's reason while disabled                              |
| disabled | `true` while it is                                              |
| action   | `choose`, with the option it asks for                           |

## Sizing

The options are `Light`, `Dark` and `System`, with no label. The [menu's sizes](../kinds/select.md#sizing) are on its own page.

| Proposal                              | Result | Rule                                           |
| ------------------------------------- | ------ | ---------------------------------------------- |
| nil x nil, `.radioGroup`              | 8x3    | one row for each option, as wide as the widest |
| nil x nil, `.radioGroup`, horizontal  | 27x1   | the options and three blanks between them      |
| 24 x nil, `.radioGroup`, horizontal   | 8x3    | does not fit, so it stands as a column         |
| 200 x nil, `.radioGroup`              | 8x3    | never grows past its content                   |
| 2 x nil, `.radioGroup`                | 1x3    | under three columns the marks stand alone      |
| nil x nil, `.radioGroup`, ASCII       | 10x3   | a mark is three cells                          |
| nil x nil, `.segmented`               | 21x1   | each name with one blank on each side          |
| 40 x nil, `.segmented`, label `Theme` | 40x1   | fills its row                                  |
| 24 x nil, `.segmented`, label `Theme` | 24x2   | the segments go under the label                |
| 16 x nil, `.segmented`                | 16x1   | does not hold them all: the menu               |

## Environment

The colours of a radio group. The segments have those of the [switch's sides](../kinds/switch.md#colour), and the menu has [its own](../kinds/select.md#colour).

Dark and light terminals draw the same cells; the roles take their colours from the terminal's own. The values are those of the Miniwinter themes in the [reference values](../tokens.md#reference-values).

| Part                     | Role                         | Dark         | Light        | `NO_COLOR`          |
| ------------------------ | ---------------------------- | ------------ | ------------ | ------------------- |
| label                    | `primary`                    | default text | default text | plain               |
| label with the focus     | `focus`, bold and underlined | `#d8d4cd`    | `#312e29`    | bold and underlined |
| mark, not chosen         | `secondary`                  | `#888e8d`    | `#646562`    | plain               |
| mark, chosen             | `accent`, bold               | `#a6e1e2`    | `#005657`    | bold                |
| hint                     | `secondary`                  | `#888e8d`    | `#646562`    | dim                 |
| marks in a failing field | `error`, the chosen one bold | `#fac5c7`    | `#5c1b24`    | the chosen one bold |
| anything disabled        | `disabled`                   | `#6b7475`    | `#7e807f`    | dim                 |
| reason                   | `disabled`, italic           | `#6b7475`    | `#7e807f`    | dim and italic      |

## Primitive dependencies

[Text](../primitives/text.md) draws the labels and hints and wraps them. [Linear stacks](../primitives/stacks.md) set the options in a column or a row, and [ViewThatFits](../primitives/view-that-fits.md) picks between the two. [Field](../kinds/field.md) names a picker in a form and carries its error.

## Requirements

- `mark is one cell, and three in ascii` (anatomy; states: ASCII)
- `nearest style wins over an ancestor's` (state model: style)
- `picker with no style draws the menu` (state model: style)
- `every style describes a select` (description: role)
- `value of any type comes back from its option` (state model: selection)
- `answer from an older list chooses the option it named` (on the wire)
- `answer that no option has any more changes nothing` (on the wire)
- `segments go under their label, then become the menu` (states: Segments that do not fit)
- `row that does not fit stands as a column` (states: In a row; sizing: 28 x nil)
- `option with a hint makes the group a column` (state model: layout)
- `value that no option has shows nothing chosen` (state model: selection)
- `marks turn to the error colour in a failing field` (states: Error in a field)
- `the chosen mark stays bold in a failing field` (states: Error in a field)
- `description names the chosen option` (description: value)

### Focus

- `tab visits the group once` (key table: Tab)
- `arrow asks for the next option` (key table: ↓, →)
- `arrow passes a disabled option by` (key table: ↓, →)
- `arrow goes round at the ends` (key table: ↓, →; ↑, ←)
- `arrow stops at the last segment` (key table: ↓, →)
- `segments with no label show the focus on the current one` (anatomy: Segments)
- `space chooses the first option when nothing is chosen` (key table: Space)
- `enter goes on to the program once there is a choice` (key table: Enter)
- `group with no enabled option takes no focus` (state model: is focused)
- `a constant binding takes no focus, key or click` (state model: is focused)

### Pointer

- `press on a wrapped label row chooses its option` (mouse table: click, Option label)
- `press on the group label chooses nothing` (mouse table: click, Group label)
- `a picker over a constant stays its field's control` (mouse table: click, Field label)
- `release off the option asks for nothing` (mouse table: drag)

## Degradation

- **`NO_COLOR`.** The dot of `◉` and the brackets around a segment say the choice, bold and underline say the focus, dim says disabled. No cell moves.
- **ASCII.** The marks are `(*)` and `( )`, so labels start two columns further in. The caps of a segment are `[` and `]`.
- **Narrow.** A row of radio buttons becomes a column, then labels wrap; under three columns the marks stand alone. Segments go under their label, then the picker draws the menu.
