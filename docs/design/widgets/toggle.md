---
kind: widget
status: specified
---

# Toggle

A setting or an answer that is on or off, with its label beside it. The program owns the value; a toggle draws it and asks for the other one. Its style says how it looks: a switch, a checkbox, two named sides, or a drawing of the program's own.

Use a switch for a setting that takes effect at once. Use a checkbox for an answer that is read when a form is sent, for several choices that do not exclude each other, and for a parent that stands for the boxes under it. When exactly one of several can hold, use a [`Picker`](picker.md). A long list to pick several from is a [`MultiPicker`](multi-picker.md).

This page has the names, the styles and everything about the checkbox. How the switch looks are drawn, and what is sent to a terminal that draws its own controls, is on the [Switch](../kinds/switch.md) page.

## Prior art

- **SwiftUI.** [`Toggle` with `.checkbox`](https://developer.apple.com/documentation/swiftui/togglestyle/checkbox) puts the box before its label, and [`toggleStyle(_:)`](https://developer.apple.com/documentation/swiftui/view/togglestyle%28_:%29) sets a style for one toggle or for a whole screen. [`Toggle(sources:isOn:)`](https://developer.apple.com/documentation/swiftui/toggle/init%28sources:ison:label:%29) makes one control of a collection of values. [`ToggleStyle`](https://developer.apple.com/documentation/swiftui/togglestyle) lets a program draw its own. Copy all four; the drawing gets the state to read and not a binding to write, because Tessera keeps the keys and the clicks. The [Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/toggles) give the box its three signs (nothing, a tick, a dash), show a hierarchy by indenting the children, and introduce a group with a label. Copy all three.
- **W3C.** The [checkbox pattern](https://www.w3.org/WAI/ARIA/apg/patterns/checkbox/) changes the box on Space and gives the parent the value `mixed` when its children differ. Copy it.
- **Textual.** [`ToggleButton`](https://github.com/Textualize/textual/blob/main/src/textual/widgets/_toggle_button.py), which `Checkbox` and `RadioButton` share, takes Enter and Space and a click anywhere on it. Copy the keys and the target. Reject its box, a filled `▐X▌` checked or not, whose state rests on the colour of the `X`, and its label, one row cut with an ellipsis.
- **Terminal.Gui.** [`CheckBox`](https://github.com/gui-cs/Terminal.Gui/blob/main/Terminal.Gui/Views/CheckBox.cs) has a third state that a person can reach only when `AllowCheckStateNone` is set, and leaves it for checked. Copy the way out; reject the way in, since a parent is mixed only because its children differ.
- **Ratatui.** It has no checkbox of its own. [rat-widget](https://github.com/thscharler/rat-salsa/blob/master/rat-widget/src/checkbox.rs) draws `[✓]` and `[ ]` and takes Enter and Space; copy both. [tui-checkbox](https://github.com/sorinirimies/tui-checkbox/blob/main/src/symbols.rs) draws `☑` and `☐`; reject them, since one small cell has to carry the whole difference and ASCII widens it to three.
- **huh and Ink UI.** Both have a list to pick from and no single checkbox: [huh](https://github.com/charmbracelet/huh/blob/main/keymap.go) flips a row with Space or `x` and leaves with Enter, and [Ink UI](https://github.com/vadimdemedes/ink-ui/blob/main/source/components/multi-select/use-multi-select.ts) flips with Space and submits with Return. That is a list's behaviour; reject it for a form's boxes.

## API direction

```swift
Toggle("Wrap text", isOn: $settings.wrapsText)
    .hint("Fold lines to fit the pane")

Toggle("Sync settings", isOn: settings.syncs)
    .disabled(reason: "Managed by your team")
    .onChange { isOn in model.setSyncs(isOn) }

Toggle("Telemetry", isOn: $settings.sendsTelemetry)
    .labels(off: "Never", on: "Always")
    .toggleStyle(.segmented)

Field("Notify me about") {
    VStack {
        Toggle("All events", sources: $events, isOn: \.notifies)
        ForEach(events) { event in
            Toggle(event.name, isOn: event.notifies)
                .onChange { isOn in model.setNotifies(isOn, for: event.id) }
                .padding(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 0))
        }
    }
}
.toggleStyle(.checkbox)
```

```swift
public struct Toggle: View {
    public init(_ label: String? = nil, isOn: Bool)
    public init(_ label: String? = nil, isOn: Binding<Bool>)
    public init<Element>(
        _ label: String? = nil, sources: Binding<[Element]>, isOn: WritableKeyPath<Element, Bool>)

    public func mixed(_ isMixed: Bool = true) -> Self
    public func hint(_ hint: String) -> Self
    public func labels(off: String, on: String) -> Self
    public func disabled(_ disabled: Bool = true) -> Self
    public func disabled(reason: String) -> Self
    public func onChange(_ perform: @escaping (Bool) -> Void) -> Self
}

extension View {
    public func toggleStyle(_ style: some ToggleStyle) -> some View
}
```

- The value comes in as a `Bool` with `onChange`, or as a `Binding`. With both, the binding is written first.

- `$settings.wrapsText` is a binding to one field of the value `$settings` binds. `Binding` gets this with Toggle, as [SwiftUI's](https://developer.apple.com/documentation/swiftui/binding/subscript%28dynamicmember:%29) has it (owner to weigh; the alternative leaves `Binding` alone and writes `Binding(get:set:)` in every example):

  ```swift
  @dynamicMemberLookup
  @propertyWrapper
  public struct Binding<Value> {
      public subscript<Member>(dynamicMember path: WritableKeyPath<Value, Member>) -> Binding<Member> { get }
  }
  ```

  A member of a `.constant` binding is constant too. A split view reads this to draw a divider that cannot be dragged.

- `sources` derives the parent's state: on when every element is on, off when none is or the collection is empty, mixed otherwise. A change writes every element. A parent that must leave some children alone, such as disabled ones, uses `isOn`, `mixed` and `onChange` instead, and the program decides.

- `labels` names the two sides of `.segmented`, off first; `Off` and `On` stand in when it is absent. The other styles ignore it.

- `toggleStyle` works on any view, so it comes after the modifiers that belong to `Toggle`.

- A group is a [`Field`](../kinds/field.md) with a stack of toggles in it, not a view of its own: the field already draws the name, the hint and the error, and the children are indented with padding. The stack keeps them in a column, since a field sets several controls side by side.

### Styles

| Style            | Drawing                    | Width         | Use                                               |
| ---------------- | -------------------------- | ------------- | ------------------------------------------------- |
| `.automatic`     | a switch, or a word        | as drawn      | the default ([below](#which-style-draws))         |
| `.switch`        | `Wrap text            ▐✓▌` | fills its row | a settings row, with the switch at the right edge |
| `.compactSwitch` | `▐✓▌ Auto-scroll`          | its content   | dense lists and toolbars                          |
| `.checkbox`      | `[✓] Show hidden files`    | its content   | answers in a form, and groups                     |
| `.segmented`     | `Telemetry      ▐Off▌ On`  | fills its row | two sides that need names                         |

The five are values of one public type, which has no public initializer:

```swift
public struct BuiltInToggleStyle: ToggleStyle, Equatable, Sendable {
    public func makeBody(configuration: Configuration) -> some View
}

extension ToggleStyle where Self == BuiltInToggleStyle {
    public static var automatic: Self { get }
    public static var `switch`: Self { get }
    public static var compactSwitch: Self { get }
    public static var checkbox: Self { get }
    public static var segmented: Self { get }
}
```

### Which style draws

1. The nearest `toggleStyle` wins: the one on the toggle itself, else the one on its closest ancestor. A style is a value in the environment, so one modifier can set a whole screen and one toggle in it can differ.
2. With none set, the style is `.automatic`. A toggle with no label inside a [`Field`](../kinds/field.md), and one in a bool row of a [form](form.md), then draws the word `true` or `false`, because the label stands beside it and the value column holds words. Anywhere else it draws the switch.
3. Any other style wins over the word, wherever it was set: `.toggleStyle(.checkbox)` on a form draws a box in every bool row. `.toggleStyle(.automatic)` nearer to the toggle brings the word back.

### Your own style

A program can draw a toggle its own way and use the result as it uses a built-in style:

```swift
struct LampToggleStyle: ToggleStyle, Equatable {
    func makeBody(configuration: Configuration) -> some View {
        let marksLamp = configuration.isFocused && configuration.label == nil
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 1) {
                Text(configuration.isMixed ? "-" : configuration.isOn ? "●" : "○")
                    .bold(marksLamp)
                    .underline(marksLamp)
                if let label = configuration.label {
                    Text(label)
                        .bold(configuration.isFocused)
                        .underline(configuration.isFocused)
                }
                if !configuration.isEnabled {
                    Text("(off limits)")
                }
            }
            if let hint = configuration.hint {
                Text(hint).italic()
            }
        }
    }
}

extension ToggleStyle where Self == LampToggleStyle {
    static var lamp: Self { Self() }
}

Toggle("Recording", isOn: $isRecording)
    .toggleStyle(.lamp)
```

Declare the style `Equatable`. A style that is not counts as a new one at every update, so everything below the view it is set on is drawn again.

```swift
public protocol ToggleStyle {
    associatedtype Body: View
    typealias Configuration = ToggleStyleConfiguration

    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

public struct ToggleStyleConfiguration {  // no public initializer
    public let label: String?
    public let hint: String?
    public let isOn: Bool
    public let isMixed: Bool
    public let isFocused: Bool
    public let isEnabled: Bool
}
```

| Given       | Meaning                                                                      |
| ----------- | ---------------------------------------------------------------------------- |
| `label`     | the toggle's own label; `nil` when it has none, as in a field that draws one |
| `hint`      | the line to draw with it: the hint, or the reason while disabled             |
| `isOn`      | the program's value; `false` while mixed                                     |
| `isMixed`   | the children differ, and the drawing must show it                            |
| `isFocused` | the toggle has the focus, and the drawing must show it                       |
| `isEnabled` | `false` while disabled, and the drawing must show it                         |

- **It returns a view** that is the drawing and nothing more. The toggle is as large as that view, which gets the size the toggle was offered.
- **Tessera keeps the rest**, the same for every style: the focus, [Space and Enter](#key-table), a [click](#mouse-table) anywhere on the drawing, the change it asks for, and the [description](#description). A style cannot ask for a change. A button or an input inside the drawing takes no focus, keys or clicks, and it draws as disabled while the toggle is.
- **Inside it the style is `.automatic` again.** A `Toggle` in the drawing takes the default look and not the style that is drawing it, so the style does not call itself for ever. That `Toggle` shows the focus of the one it stands in. A style that wants another look sets it there.
- **It can wrap a built-in look.** `BuiltInToggleStyle.switch.makeBody(configuration: configuration).border()` is the switch in a frame. The look gets the whole configuration, so it draws a mixed state, the names from `labels`, and a reason in its own style. A `Toggle` written in the drawing gets only what the style gives it. A wrapped `.segmented` is a drawing like any other: it has no sides to press and no arrow keys, so a click on either side asks for the other state.
- **It holds no state of the toggle.** A change of style redraws the toggle and keeps its focus and a press under way.
- **It can grow.** The configuration has no public initializer, so a later version can give a style more, such as the names from `labels` or whether the field around it has an error, and styles written before go on compiling. It is not `Equatable`, so that it can hold what cannot be compared.
- **It cannot read everything yet.** The charset, the colour roles, reduced motion and the error of the field around it are out of its reach, as they are for any view of a program, so it cannot draw another sign in ASCII, for one.

### On the wire

Every style, the program's own included, describes the same [`switch`](../kinds/switch.md) kind. A style changes only the `variant` sent, because the toggle reads its style from the environment before it builds the kind:

| Style                                | `variant` sent | A terminal that draws its own controls shows |
| ------------------------------------ | -------------- | -------------------------------------------- |
| `.automatic`, `.switch`, a program's | none           | its switch                                   |
| `.compactSwitch`, `.checkbox`        | `compact`      | its switch before the label                  |
| `.segmented`                         | `segment`      | its two sides, with the names from `labels`  |

There is no checkbox kind, so such a terminal shows a small switch where Tessera draws a box; the label, the hint, the reason and the changes are the same. The kind has no mixed state either: a mixed toggle is sent as off, the nearest value it has, and a press there asks for on, as it does here.

### From `Switch`

`Toggle` replaces the view `Switch`; the kind on the wire keeps its name.

| `Switch`                           | `Toggle`                             |
| ---------------------------------- | ------------------------------------ |
| `Switch("Wrap", isOn: value)`      | `Toggle("Wrap", isOn: value)`        |
| `onChange` alone                   | `onChange`, or a `Binding`, or both  |
| `hint`, `disabled`, `labels`       | the same                             |
| `variant(.default)`                | `toggleStyle(.switch)`               |
| `variant(.compact)`                | `toggleStyle(.compactSwitch)`        |
| `variant(.segment)`                | `toggleStyle(.segmented)`            |
| no variant and no label in a field | no style: the word, as before        |
| a press on the label of its field  | changed, see below                   |
| not there                          | `.checkbox`, `mixed`, `sources`, own |

A press on the label of a [`Field`](../kinds/field.md) flipped any `Switch` in it. A `Toggle` that has a label of its own only takes the focus from that press, in every style; one without a label is still flipped. The label of a field often names a group, and a press on the group must not change its first member.

## Anatomy

The checkbox; the other built-in looks are on the [Switch](../kinds/switch.md#anatomy) page.

```wireframe 40x2 id=anatomy
[✓] Send a weekly summary
    Mondays at 9:00, by email
```

```text
Callouts (40x2, 0-based):
1. r0 c0-c2  Box -- `[✓]` checked, `[ ]` empty, `[-]` mixed
2. r0 c4-c24  Label -- `primary`, one blank after the box
3. r1 c4-c28  Hint -- `secondary`, from the first column of the label
```

```text
── chars ──
[✓] Send a weekly summary
    Mondays at 9:00, by email
── style ──
aAa.pppp.p.pppppp.ppppppp
....ddddddd.dd.ddddd.dd.ddddd
── legend ──
.  default
a  fg=accent -- the brackets of a filled mark
A  fg=accent bold -- the sign inside a filled mark
p  fg=primary -- a label
d  fg=secondary -- a hint
```

- **Box.** Three cells in every charset, so nothing shifts: square brackets around a tick, a dash or a blank. The sign says the state without colour. Square brackets mean that several can be checked; a round [radio button](picker.md#radio-group) means that one can.
- **Label.** It wraps and is never cut.
- **Hint.** One plain sentence about the choice. A reason for being disabled takes its place.
- **One mark everywhere.** A task in [Markdown](../kinds/md.md) and a row of a [`MultiPicker`](multi-picker.md) draw the same marks in the same colours ([Marks](../tokens.md#marks)).
- **Beside a compact switch.** That is a filled box, `▐✓▌`. Without colour and in ASCII it draws the same three cells as a checkbox; both then say the same thing, on or off, and take the same keys.

## States

The states below are the checkbox's, and the [mixed state](#mixed-in-the-other-styles) of every other built-in style. The switch, the compact switch, the segments and the word are drawn on, off, focused and disabled on the [Switch](../kinds/switch.md#states) page.

### Checked, empty, mixed and disabled

```wireframe 40x10 id=states-40
[✓] Show hidden files

[ ] Follow symbolic links

[-] All file types

[✓] Sync settings
    Managed by your team

[ ] Offline mode
```

```text
Callouts (40x10, 0-based):
1. r0 c0-c2  Box, checked -- brackets in `accent`, the tick in `accent` bold
2. r2 c0-c2  Box, empty -- brackets in `secondary`
3. r4 c0-c2  Box, mixed -- a dash where the tick would be, in the same colours
4. r6 c0-c16  Disabled -- box and label in `disabled`; the tick still says the state
5. r7 c4-c23  Reason -- `disabled` in italic, where a hint would stand
```

```text
── chars ──
[✓] Show hidden files

[ ] Follow symbolic links

[-] All file types

[✓] Sync settings
    Managed by your team

[ ] Offline mode
── style ──
aAa.pppp.pppppp.ppppp

b.b.pppppp.pppppppp.ppppp

aAa.ppp.pppp.ppppp

xxx.xxxx.xxxxxxxx
....iiiiiii.ii.iiii.iiii

x.x.xxxxxxx.xxxx
── legend ──
.  default
b  fg=secondary -- the brackets of an empty mark
a  fg=accent -- the brackets of a filled mark
A  fg=accent bold -- the sign inside a filled mark
p  fg=primary -- a label
x  fg=disabled -- disabled
i  fg=disabled italic -- the reason something is disabled
```

### Mixed in the other styles

A mixed toggle never looks off. A switch, a compact switch, two sides, and the word of a toggle in a field:

```wireframe 40x7 id=mixed-styles-40
Word wrap                            ▐-▌

▐-▌ Auto-scroll

Telemetry                    Off ▐-▌ On

mixed
```

```text
Callouts (40x7, 0-based):
1. r0 c37-c39  Box -- filled as when on, with a dash for the tick; `[-]` in ASCII and without colour
2. r2 c0-c2  Box -- the same before its label
3. r4 c28-c39  Sides -- neither is chosen; a filled dash stands between them, three cells more than on or off takes
4. r6 c0-c4  Word -- `mixed` in `accent`, where `true` or `false` would stand
```

```text
── chars ──
Word wrap                            ▐-▌

▐-▌ Auto-scroll

Telemetry                    Off ▐-▌ On

mixed
── style ──
pppp.pppp............................cAc

cAc.ppppppppppp

ppppppppp...................ssssscAcssss

aaaaa
── legend ──
.  default
p  fg=primary -- a label
c  fg=accent -- the caps of a filled box
A  fg=contrast bg=accent bold -- the dash of a filled box, `solid(accent)`
s  fg=secondary bg=surface -- a side that is not chosen, on the well
a  fg=accent -- the word `mixed`
```

Where the two sides do not fit beside the label they stand under it, mixed or not. A row that does not hold both sides and the dash draws the dash alone, as it draws the chosen side alone when on or off. Focused and disabled, a dash takes the colours of a tick, and the word those of `true`.

### Focused

One checkbox has the focus at a time; three are drawn together to compare them.

```wireframe 40x6 id=focused-40
[✓] Show hidden files

[ ] Follow symbolic links
    Slower on network drives

[✓]
```

```text
Callouts (40x6, 0-based):
1. r0 c4-c20  Label -- focused: `focus`, bold and underlined; the box keeps its colours
2. r2 c4-c24  Label -- the same on an empty box; the hint does not change
3. r5 c0-c2  Box with no label -- all three cells on `solid(focus)`
```

```text
── chars ──
[✓] Show hidden files

[ ] Follow symbolic links
    Slower on network drives

[✓]
── style ──
aAa.FFFFFFFFFFFFFFFFF

b.b.FFFFFFFFFFFFFFFFFFFFF
....dddddd.dd.ddddddd.dddddd

HHH
── legend ──
.  default
b  fg=secondary -- the brackets of an empty mark
a  fg=accent -- the brackets of a filled mark
A  fg=accent bold -- the sign inside a filled mark
d  fg=secondary -- a hint
F  fg=focus bold underline -- the label that has the focus
H  fg=contrast bg=focus bold -- a focused box with no label
```

### Hover

No built-in style has a hover look: nothing changes under the pointer until a press.

### A group with a parent

The parent is mixed while its children differ, and here it has the focus.

```wireframe 40x5 id=group-mixed-40
Notify me about
[-] All events
    [✓] Failed runs
    [ ] Finished runs
    [✓] New releases
```

```text
Callouts (40x5, 0-based):
1. r0 c0-c14  Field label -- the name of the group, in `focus` bold while a box in it has the focus
2. r1 c0-c13  Parent -- one checkbox that stands for the three under it
3. r2-r4 c4-c20  Children -- one checkbox each, indented by the width of a box and a blank
```

```text
── chars ──
Notify me about
[-] All events
    [✓] Failed runs
    [ ] Finished runs
    [✓] New releases
── style ──
fffffffffffffff
aAa.FFFFFFFFFF
....aAa.pppppp.pppp
....b.b.pppppppp.pppp
....aAa.ppp.pppppppp
── legend ──
.  default
b  fg=secondary -- the brackets of an empty mark
a  fg=accent -- the brackets of a filled mark
A  fg=accent bold -- the sign inside a filled mark
p  fg=primary -- a label
F  fg=focus bold underline -- the label that has the focus
f  fg=focus bold -- the name of the field or group that has the focus
```

After Space, or a press on the parent:

```wireframe 40x5 id=group-checked-40
Notify me about
[✓] All events
    [✓] Failed runs
    [✓] Finished runs
    [✓] New releases
```

```text
Callouts (40x5, 0-based):
1. r1 c0-c2  Parent -- a press on the mixed box checks every child
2. r2-r4 c4-c6  Children -- all checked, so the parent draws the tick
```

```text
── chars ──
Notify me about
[✓] All events
    [✓] Failed runs
    [✓] Finished runs
    [✓] New releases
── style ──
fffffffffffffff
aAa.FFFFFFFFFF
....aAa.pppppp.pppp
....aAa.pppppppp.pppp
....aAa.ppp.pppppppp
── legend ──
.  default
a  fg=accent -- the brackets of a filled mark
A  fg=accent bold -- the sign inside a filled mark
p  fg=primary -- a label
F  fg=focus bold underline -- the label that has the focus
f  fg=focus bold -- the name of the field or group that has the focus
```

### Long labels

```wireframe 40x7 id=wrap-40
[✓] Send a weekly summary of failed runs
    to everyone on the team
    People who left the team in the last
    week still get one

[ ] Include the full log of every failed
    step in the message
```

```text
Callouts (40x7, 0-based):
1. r0 c0-c2  Box -- stays on the first row
2. r0-r1 c4-c39  Label -- wraps between words; later rows start under its first column
3. r2-r3 c4-c39  Hint -- wraps the same way
```

```text
── chars ──
[✓] Send a weekly summary of failed runs
    to everyone on the team
    People who left the team in the last
    week still get one

[ ] Include the full log of every failed
    step in the message
── style ──
aAa.pppp.p.pppppp.ppppppp.pp.pppppp.pppp
....pp.pppppppp.pp.ppp.pppp
....dddddd.ddd.dddd.ddd.dddd.dd.ddd.dddd
....dddd.ddddd.ddd.ddd

b.b.ppppppp.ppp.pppp.ppp.pp.ppppp.pppppp
....pppp.pp.ppp.ppppppp
── legend ──
.  default
b  fg=secondary -- the brackets of an empty mark
a  fg=accent -- the brackets of a filled mark
A  fg=accent bold -- the sign inside a filled mark
p  fg=primary -- a label
d  fg=secondary -- a hint
```

### Error in a field

A checkbox does not judge its own value. The field that holds it carries the error, and the box shows which answer is meant.

```wireframe 40x4 id=field-error-40
Terms *
[ ] I have read and accept the terms of
    use
✘ Accept the terms to go on
```

```text
Callouts (40x4, 0-based):
1. r0 c0-c6  Field label -- `error`, with the required mark
2. r1 c0-c2  Box -- brackets in `error` while the field that holds it has one
3. r1-r2 c4-c39  Label -- stays `primary`
4. r3 c0-c26  Message -- the field draws it, with its mark
```

```text
── chars ──
Terms *
[ ] I have read and accept the terms of
    use
✘ Accept the terms to go on
── style ──
eeeeeee
e.e.p.pppp.pppp.ppp.pppppp.ppp.ppppp.pp
....ppp
eeeeeeeeeeeeeeeeeeeeeeeeeee
── legend ──
.  default
p  fg=primary -- a label
e  fg=error -- an error
```

### Narrow

```wireframe 12x5 id=narrow-12
[✓] Show
    dotfiles

[-] All
    types
```

```text
Callouts (12x5, 0-based):
1. r0-r1 c4-c11  Label -- wraps under itself
2. r3 c0-c2  Box -- never wraps away from the first row of its label
```

```text
── chars ──
[✓] Show
    dotfiles

[-] All
    types
── style ──
aAa.pppp
....pppppppp

aAa.ppp
....ppppp
── legend ──
.  default
a  fg=accent -- the brackets of a filled mark
A  fg=accent bold -- the sign inside a filled mark
p  fg=primary -- a label
```

### Minimum

A checkbox with a label needs five columns: the box, a blank and one column of label. In three or four columns, or without a label, the box stands alone.

```wireframe 3x1 id=min-3
[✓]
```

```text
Callouts (3x1, 0-based):
1. r0 c0-c2  Box -- alone
```

```text
── chars ──
[✓]
── style ──
aAa
── legend ──
.  default
a  fg=accent -- the brackets of a filled mark
A  fg=accent bold -- the sign inside a filled mark
```

### ASCII

```wireframe 40x8 id=ascii-40
Notify me about
[-] All events
    [x] Failed runs
    [ ] Finished runs
    [x] New releases

[x] Sync settings
    Managed by your team
```

```text
Callouts (40x8, 0-based):
1. r1 c0-c2  Box, mixed -- the same dash
2. r2 c4-c6  Box, checked -- `x` for the tick
3. r3 c4-c6  Box, empty -- the same
```

```text
── chars ──
Notify me about
[-] All events
    [x] Failed runs
    [ ] Finished runs
    [x] New releases

[x] Sync settings
    Managed by your team
── style ──
pppppp.pp.ppppp
aAa.ppp.pppppp
....aAa.pppppp.pppp
....b.b.pppppppp.pppp
....aAa.ppp.pppppppp

xxx.xxxx.xxxxxxxx
....iiiiiii.ii.iiii.iiii
── legend ──
.  default
b  fg=secondary -- the brackets of an empty mark
a  fg=accent -- the brackets of a filled mark
A  fg=accent bold -- the sign inside a filled mark
p  fg=primary -- a label
x  fg=disabled -- disabled
i  fg=disabled italic -- the reason something is disabled
```

### Without colour

```wireframe 40x8 id=no-colour-40
Notify me about
[-] All events
    [✓] Failed runs
    [ ] Finished runs
    [✓] New releases

[✓] Sync settings
    Managed by your team
```

```text
Callouts (40x8, 0-based):
1. r0 c0-c14  Field label -- bold while a box in it has the focus
2. r1 c4-c13  Label -- focused: bold and underlined
3. r2 c4-c6  Box -- the sign is bold, the brackets are plain
4. r6-r7 c0-c23  Disabled -- dim, the reason dim and italic
```

```text
── chars ──
Notify me about
[-] All events
    [✓] Failed runs
    [ ] Finished runs
    [✓] New releases

[✓] Sync settings
    Managed by your team
── style ──
MMMMMMMMMMMMMMM
.M..UUUUUUUUUU
.....M

.....M

mmm.mmmm.mmmmmmmm
....IIIIIII.II.IIII.IIII
── legend ──
.  default
M  bold -- the sign inside a filled mark, or the name that has the focus
U  bold underline -- the label that has the focus
m  dim -- a hint, or something disabled
I  dim italic -- the reason something is disabled
```

## State model

| State            | Owner       | Type             | Reset or clamp rule                                                            |
| ---------------- | ----------- | ---------------- | ------------------------------------------------------------------------------ |
| isOn             | Binding     | `Bool`           | The program's. Read on every draw; a toggle only asks for the other value.     |
| sources          | Binding     | `[Element]`      | The program's. A change writes the asked value to every element.               |
| state            | derived     | off, on or mixed | From `isOn` and `mixed`, or from `sources`. `mixed` wins over `isOn`.          |
| style            | Environment | a `ToggleStyle`  | The nearest one set; `.automatic` when none is.                                |
| pressed          | NodeState   | `Bool`           | True from a press to its release; cleared when the toggle is disabled or gone. |
| is focused       | Environment | `Bool`           | A disabled toggle takes no focus, nor does one over a constant binding.        |
| field is invalid | Environment | `Bool`           | Set by the field while it has an error; colours a checkbox's box.              |

A person never makes a toggle mixed: from mixed, a change asks for on.

A toggle over a [`.constant`](#api-direction) binding shows its value and never changes: it takes no focus, key or click, and does not call `onChange`. It draws and is described as an enabled one, since nothing says it is disabled; the program adds `disabled` when it should look so. It is still its field's control, so it has the field's name. The same holds for `sources` over a constant array, unless its elements are objects, which can change behind it. The alternatives are to draw it disabled, or to keep it live and only call `onChange` (owner to weigh).

## Key table

| Key                   | Precondition            | Effect                                         | Consumed |
| --------------------- | ----------------------- | ---------------------------------------------- | -------- |
| Space, Enter          | focused, off or mixed   | asks for on                                    | yes      |
| Space, Enter          | focused, on             | asks for off                                   | yes      |
| Tab, Shift-Tab        | always                  | none; focus moves to the next or previous view | no       |
| arrows, any other key | always                  | none                                           | no       |
| any key               | over a constant binding | none; it has no focus, so no key reaches it    | no       |

These keys are the same in every style, a program's own included. `.segmented` also takes the left and right arrows, and `h` and `l`, by the rules of the [Switch key table](../kinds/switch.md#key-table); while mixed, the left arrow or `h` asks for off and the right arrow or `l` for on.

Every toggle is its own stop for Tab, in a group too, because each is its own answer. A form is sent from its button or its own key, not by Enter on a toggle.

## Mouse table

This is the checkbox's. The switch looks answer on their own parts as the [Switch mouse table](../kinds/switch.md#mouse-table) says, and a program's own style answers on all of its drawing. The two rows for the Field label hold in every style, in place of the row for it on the Switch page.

| Event | Region       | Precondition                                | Effect                                                         | Consumed                           |
| ----- | ------------ | ------------------------------------------- | -------------------------------------------------------------- | ---------------------------------- |
| click | Box, Label   | enabled                                     | moves focus to it, then asks for the other value as Space does | yes                                |
| click | Hint, Reason | always                                      | none; the click falls through to the views behind              | no                                 |
| click | Field label  | enabled, the toggle has no label of its own | the same as on the box                                         | yes                                |
| click | Field label  | enabled, the toggle has its own label       | moves focus to the first toggle and changes nothing            | the press, when it moves the focus |
| click | Field label  | over a constant binding                     | none, and no other control in the field takes it               | no                                 |
| click | Box, Label   | disabled, or over a constant binding        | none; the click falls through                                  | no                                 |
| drag  | Box, Label   | pressed                                     | let go off the checkbox: asks for nothing                      | yes                                |
| wheel | any          | always                                      | none; the view around it scrolls                               | no                                 |

A click is a press and its release on the same checkbox. The blank between the box and its label belongs to the target, and so do all rows of a wrapped label. A press on the name of a group must not check its first box, which is why a toggle with its own label only takes the focus from it. While `.segmented` is mixed, a click on a side asks for that side, and one on the dash asks for on.

## Description

What a test and an assistive tool read, the same in every style. The label is the toggle's own, or that of the field around it when it has none.

| Part     | Value                                  |
| -------- | -------------------------------------- |
| role     | `switch`                               |
| label    | `Send a weekly summary`                |
| value    | `off`, `on` or `mixed`                 |
| hint     | the hint, or the reason while disabled |
| disabled | `true` while it is                     |
| action   | `toggle`, with the value it asks for   |

## Sizing

The checkbox; the [Switch](../kinds/switch.md#sizing) page has the other looks.

| Proposal                   | Result | Rule                                                     |
| -------------------------- | ------ | -------------------------------------------------------- |
| nil x nil, `Show dotfiles` | 17x1   | box, one blank, label                                    |
| 40 x 1, `Show dotfiles`    | 17x1   | hugs its content and leaves the rest                     |
| 12 x nil, `Show dotfiles`  | 12x2   | the label wraps                                          |
| 200 x nil, `Show dotfiles` | 17x1   | never grows past its content                             |
| 4 x nil, `Show dotfiles`   | 3x1    | under five columns the box stands alone                  |
| 1 x 1                      | 1x1    | under three columns the sign alone: `✓`, `-`, or a blank |

## Environment

The colours of a checkbox; the [Switch](../kinds/switch.md#colour) page has those of the other looks.

Dark and light terminals draw the same cells; the roles take their colours from the terminal's own. The values are those of the Miniwinter themes in the [reference values](../tokens.md#reference-values).

| Part                                 | Role                         | Dark         | Light        | `NO_COLOR`                                          |
| ------------------------------------ | ---------------------------- | ------------ | ------------ | --------------------------------------------------- |
| label                                | `primary`                    | default text | default text | plain                                               |
| label with the focus                 | `focus`, bold and underlined | `#d8d4cd`    | `#312e29`    | bold and underlined                                 |
| brackets, empty                      | `secondary`                  | `#888e8d`    | `#646562`    | plain                                               |
| brackets, filled                     | `accent`                     | `#a6e1e2`    | `#005657`    | plain                                               |
| sign                                 | `accent`, bold               | `#a6e1e2`    | `#005657`    | bold                                                |
| hint                                 | `secondary`                  | `#888e8d`    | `#646562`    | dim                                                 |
| brackets and sign in a failing field | `error`, a set sign bold     | `#fac5c7`    | `#5c1b24`    | plain, a set sign bold; the field's message says it |
| anything disabled                    | `disabled`                   | `#6b7475`    | `#7e807f`    | dim                                                 |
| reason                               | `disabled`, italic           | `#6b7475`    | `#7e807f`    | dim and italic                                      |

## Primitive dependencies

[Text](../primitives/text.md) draws the label and the hint and wraps them. [Linear stacks](../primitives/stacks.md) set a group in a column, and [Padding](../primitives/padding.md) indents its children. [Field](../kinds/field.md) names a group and carries its error.

## Requirements

- `box keeps three cells in every charset` (states: Checked, empty, mixed and disabled; ASCII)
- `wrapped label starts under its first column` (states: Long labels)
- `parent is mixed while its children differ` (state model: state)
- `parent of no children is off` (state model: state)
- `mixed is not drawn as off in any built-in style` (states: Mixed in the other styles)
- `toggle inside an own style draws the automatic look` (state model: style)
- `an own style that draws a built-in look draws all of it` (state model: style)
- `a toggle an own style disables shows no focus` (state model: is focused)
- `what an own style draws ticks on a terminal and not on a described surface` (description)
- `equal style set again leaves the views below it alone` (state model: style)
- `binding to a field reads and writes that field` (state model: isOn)
- `a member of a constant binding is constant` (state model: isOn)
- `a constant binding takes no focus, key or click` (state model: is focused)
- `a press on a field's label passes a constant toggle by for no other control` (mouse table: click, Field label)
- `box stands alone under five columns` (sizing: 4 x nil)
- `a box with no room for its label shows the focus` (sizing: 4 x nil)
- `a box whose label draws nothing shows the focus` (states: Focused)
- `box turns to the error colour in a failing field` (states: Error in a field)
- `sign takes the error colour in a failing field` (states: Error in a field)
- `description says mixed` (description: value)
- `nearest style wins over an ancestor's` (states: Checked, empty, mixed and disabled)
- `style set on a form wins over the word` (state model: style)
- `toggle in a field with no label and no style draws the word` (state model: style)
- `every style describes a switch` (description: role)

### Focus

- `own style keeps the focus and takes space` (key table: Space, Enter)
- `change of style keeps the focus` (state model: style)
- `space and enter ask for the other value` (key table: Space, Enter)
- `mixed parent asks for on` (key table: Space, Enter)
- `each checkbox of a group is a stop for tab` (key table: Tab)
- `disabled checkbox takes no focus` (state model: is focused)

### Pointer

- `press anywhere on an own style asks for the other value` (mouse table: click, Box)
- `press on a wrapped label row checks the box` (mouse table: click, Label)
- `press on the hint does nothing` (mouse table: click, Hint)
- `press on the name of a group changes nothing in any style` (mouse table: click, Field label)
- `release off the checkbox asks for nothing` (mouse table: drag)

## Degradation

- **`NO_COLOR`.** The three signs say the state, bold and underline on the label say the focus, dim says disabled. A checkbox with no label, or no room for it, is reversed and bold while it has the focus. No cell moves. The filled box of a mixed switch draws `[-]`.
- **ASCII.** The tick is `x`. The dash, the brackets and the blank stay.
- **Narrow.** Labels, hints and reasons wrap; under five columns the box stands alone, and under three its sign. The box or the sign then shows the focus, as it does with no label.
