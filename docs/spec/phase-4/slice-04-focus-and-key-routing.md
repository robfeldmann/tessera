---
type: spec
description: Focus and key routing (the responder system)
---

# Focus and key routing (the responder system)

## What this proves

Input routing is explicit and inspectable: there is a focus list you can print, a documented routing order, and nothing else.

Focus identity, traversal, and key routing are built, for the cells surface. Handler modifiers and `KeyLegend` are built too. Focus appearance and focus scopes are not built yet; the sections below that describe them are marked as such. The keyboard paths of components are part of this contract too, and land with the components.

## Focus model

The graph owns focus. A described view takes part through three members of its hook, each with a default that takes no part:

```swift
package protocol DescribedView: View {
    var isFocusable: Bool { get }                  // a field, a list, a pane; never a button
    var declaredKeys: [KeyDeclaration] { get }     // key, legend label, described event
    func describedEvent(for input: InputEvent) -> DescribedEvent?
    func receive(_ event: DescribedEvent) -> EventDisposition
}

package struct KeyDeclaration { let key: KeyPattern; let label: String; let event: DescribedEvent }

extension EnvironmentValues { package var isFocused: Bool { get } }

extension ViewGraph {
    package var focusedIdentity: NodeIdentity? { get }
    package var focusOrder: [NodeIdentity] { get }      // document order
    package func focus(_ identity: NodeIdentity) -> Bool
    package func advanceFocus(_ direction: FocusDirection)
    package var focusChangesThisStep: [FocusChange] { get }   // the current step's changes
    package func beginStep()                                  // forgets the previous step's
}
```

A kind states the first two once, through the shared `InteractiveKind` hook: whether it takes focus (`takesFocus`) and which keys it handles (`keyBindings`, so a kind keeps `keys` for its own prop). A kind whose `disabled` prop holds a value takes no focus and declares no keys. A view inside `inert()` takes no part in input and draws as it is: it and every view in it take no focus, are offered no key, paste or pointer event, and capture nothing, so a program can show a live sample of a kind and keep the keys for itself. Fields, lists and panes take focus. A button does not: focus moves among the things a person works in, and an action is reached by the key it declares, which the key legend shows. A focusable view reads `isFocused` from the environment in its body to draw its focused form; the graph reconciles the views that gain and lose focus on the next update, even under a view it would otherwise skip as unchanged.

Focus identity is the node's identity, which follows its place and key, so a keyed row keeps focus when rows reorder. A view is visible when the layout places it and its own clip is not empty, which is when the graph draws it. The focus order is the depth-first document order, after layout, of the focusable views that are visible or that only a scroll view holds out of sight; a view sharing an identity with one earlier in the order is left out, so each identity appears once and only its first view is drawn focused. A view the layout does not place, such as a hidden kind or an unchosen `ViewThatFits` candidate, is not in the order, nor is one inside a zero-width or zero-height frame, nor is one that a view that does not scroll clips wholly away. A view scrolled out of sight is in the order, and when focus lands on it the scroll views that hold it bring it into sight, while a press, hover, and default focus reach only what is visible. A focused view out of sight keeps focus: it and the views that hold it keep their keys, so a scroll view that moves on a key keeps the focused child it scrolls away. Tab moves on from that child to the next view of the order, and from a focused view that is not in the order to the views around its place in it.

**While a view of the focus order is visible, one view has focus**, unless every visible one is held by a scroll view the user moved last, or focus left a collapsing pane of a split for [no view](../../design/kinds/split.md#focus-collapse-and-restoration). When no view has it, as at launch, the graph gives focus to the view that has it by default and records the change with the cause `defaultFocus`. That view is the first visible view of the focus order inside a `prefersDefaultFocus()`, and in no nearer `prefersDefaultFocus(false)`, or, when no view is, the first visible view of the order; a preference holds only while its view is on screen, so the content of each tab can name its own; while no view has focus, a view held by a scroll view the user moved last is passed over, so a scroll alone gives focus to nothing, and that scroll view stops counting as moved by the user once its content no longer overflows it. When the focused view can no longer take focus, because it was removed, disabled, hidden, or left without room, focus goes to the view that has it by default, passing over none, or to `nil` when no view of the order is visible, and the change is recorded with the cause `removed`; the graph does not guess a neighbor. After each layout the scroll views that hold the focused view bring it into sight when focus lands on it, when its `revealRect` moves, and when the layout hid what showed at the last one, as the [scroll kind](../../design/kinds/scroll.md#key-table) sets out; a scroll by the user reveals nothing. A focused view clipped out of sight keeps focus, as above, even when the order then holds no view: Tab and Shift-Tab are then ordinary keys, and the view's keys still reach it, but for those that would only scroll it, which go on to the views in sight. That check runs after every layout pass, a resize included, not only after an update. `focus(_:)`, `advanceFocus(_:)`, `focusedIdentity`, `focusOrder`, and `keyDeclarations()` lay out first when layout is pending, as `dispatch` does. Each change is recorded in `focusChangesThisStep`, which holds the changes of the current step: the host's step calls `beginStep()` before it delivers its event, so the list holds what that event moved and what the step's update and the render's layout moved, `removed` and `defaultFocus` changes included. Reading it does not consume it, so every reader of a step sees the same list, and it never holds more than one step's changes.

**A program names views with a focus value.** `.focused(_:equals:)` gives a view a name in a `Binding` to an optional value of the program:

```swift
extension View {
    public func focused<Value: Hashable>(_ focus: Binding<Value?>, equals value: Value) -> some View
}
```

A named view holds focus while it, a view in it, or a layer opened from it has focus. While a layer has focus, the views focus goes back to are held as well. The graph keeps each value and focus in step, after every update and every focus move, once layout has placed the views and before the next event and the drawing:

1. **The program's change comes first.** A value that has changed to the name of a view asks for that view, and the change is recorded with the cause `programmatic`. Of the views of that name, the first in document order that takes focus, or holds one that does, is given it; a group gives it to its default field. The view is brought into sight, also when it has focus already. A value set to what it was asks for nothing. A focused view that is built anew, such as under a new `id`, is brought into sight again.
2. **The holder's name is written.** A value that does not read the name of the innermost view that holds focus is set to it, and to `nil` when no view named in it holds focus. A move between two views of one value is one write. A `nil` set by the program, and a name no view on screen can take focus by, move nothing and are replaced in this way.
3. **The setter has the last word.** A setter that keeps another value has changed it, so step 1 applies to that value, for two rounds at most. A write the setter refused is not repeated until focus moves or the value changes.

A primary press writes the names before a view is offered it: those the values have once that view takes the press and [click to focus](slice-05-mouse-and-hit-testing.md#pointer-routing-normative) has moved focus. What the press runs therefore reads where focus goes, and a name it sets, also the one the value had before the press, is the program's change for step 1. Each value is written once for a press, but for two cases in which focus stays after all and what the value was is written back, so that its setter runs twice:

- The view the press is meant for declines it, whether or not a view around it then takes it. The value is what it was before the next view is offered the press, a name that waits for a layer to close still waits, and an answer of the setter to the name taken back moves no focus. A built-in kind that takes focus takes the first plain press on any of its cells, but for those it disables. When the owner of a layer is asked last, the name is written again for it, and taken back when it declines too.
- The view takes the press and by it stops taking focus. What the press runs reads the view's name.

A value the program changed since the last round is left to step 1, as is one it changes while the press is offered. A press reads the values with the bindings of the last update: nothing tells the graph that the program changed something since, and a host updates after each event.

Wherever the graph places focus itself (at launch, when the focused view is gone, when a layer opens, when a screen shows), the view the value names comes before the view that has focus by default. A view under a layer that takes the keys waits when it is asked for, and the value keeps its name; it has focus once the layer closes, unless the value changed before. A pushed screen takes focus from the page, so the value is `nil` until the page is back. Two values are taken for one when they are of one type, read alike before and after a write, and have never differed, since a `Binding` has no identity. The value of a view that is removed is read and cleared once more when it has the view's name, and is not read again otherwise. On a described surface values are neither read nor written. Of nested views that the value names, the graph takes the innermost, and one that shows before one scrolled away.

**Tab and Shift-Tab move focus.** While the focus order is not empty, the graph takes Tab and Shift-Tab before any view sees them and moves focus forward or back, wrapping at the ends. With no view focused, Tab takes the first visible view of the order and Shift-Tab the last; when none is visible, Tab takes the first view after what is in sight, going round to the first of the order when none is, and Shift-Tab the view before that one. With an empty order they are ordinary keys. No other key moves focus implicitly, except in a focus group.

**A focus group is one Tab stop, and the arrows move in it.** `focusGroup()` makes one stop of the views below it that take focus. Use it for a run of views that belong together, such as the messages of a conversation, so that Tab passes them in one step. It is a modifier that any container takes, not a conversation feature, and it is not SwiftUI's `focusSection()`, whose Tab still visits every view. It starts with no options.

- **Entering and leaving.** Tab and Shift-Tab into the group focus the view that last had focus there, whatever gave it focus and whether or not it is in sight. When none has, Tab focuses the first view in sight and Shift-Tab the last, and a view that already shows is not scrolled, so a conversation scrolled to its end stays there. The next Tab or Shift-Tab leaves the group. When the remembered view is gone or takes no focus any more, its nearest neighbor takes its place, the one after it before the one ahead of it; when none of its neighbors is left, the first view does. A focused view that goes hands its focus on in the same way, unless a focus value names another view. A group with no view that takes focus is no stop.
- **Arrows.** An arrow that neither the focused view nor a view around it inside the group takes moves focus to the next or previous view, in the order of Tab: Down and Right forward, Up and Left back. The layout decides which arrows count: Up and Down when some view stands above or below the one before it, Left and Right when two stand side by side, so in a plain column Left and Right are not the group's. Focus does not wrap: at an end, and across the group's direction, the key goes on to the views around the group.
- **Letters.** `h`, `j`, `k` and `l` do what the arrows do, also where an arrow scrolls the view around the group. They come after every view and the program, and before the keys of a scroll view, and never act while the focused view or one around it takes text. A program that needs one of them binds it with `keyBinding`. The repeats of a held letter that moved focus are not typed into the field focus arrives at; a new press is. Where the terminal sends a repeat as plain text, this holds once it has reported a release, and a letter that comes more than one second after its press, or more than 200 ms after a repeat, is a new press.
- **Scrolling.** A view an arrow leads to is brought into sight. Where that would pass rows not seen yet, the scroll view around the views scrolls first, one row for each key, and focus moves once the edge of the focused view is in sight. Focus that comes back from the next view shows the end of a view too large to be seen at once. When the focused view is wholly out of sight, an arrow goes to the nearest view in sight in its direction, and never back to where focus was; when none is in sight there, the scroll view scrolls as above.
- **Groups in groups.** A group in a group is one of the outer group's views. An arrow along the inner group enters it at its near end, one across it at the view that last had focus, and at its end the arrow is the outer group's.
- **Layers.** The content of a layer is no part of the group its owner is in. While a layer that takes the keys is open, no group under it has any.
- **Legend.** The key legend lists each arrow that a group answers first, as `move`, after the focused view's keys. It lists no such arrow for a view or the program that would be offered it later.

## Event routing (normative)

`graph.dispatch(event)` for a key or a paste lays out first when layout is pending, so the event meets the views as they are drawn, and then:

1. A view that captures input (`capturesInput`, which an open menu sets while it is open) takes the event before anything else. Of the visible views that capture input, the last in document order is asked for the described event the input sends it, as in step 3, and takes it in its `receive` when it gives one. Either way the graph answers `.handled` at the stage `inputCapture`, with that view as the handler: no other view is offered the event, `Application.apply` does not see it, and Tab does not move focus, so focus stays where it was and returns to a normal route when the view stops capturing. Meanwhile the focused view, unless it is the capturing view, draws as unfocused: its `isFocused` reads `false` until the capture ends. A hidden view, and a disabled kind, capture nothing. Ctrl-C is never captured, so an app that quits on it stays leavable; every other key, `q` included, goes to the capturing view. The keys the graph reports as declared, which the key legend and the legend checks read, are the capturing view's alone while the capture holds. Pointer input is not captured.
2. Tab and Shift-Tab move focus, as above. An arrow or a letter that moves focus in a focus group comes later, where the paragraph on groups says.
3. The focused view, then each described view that holds it, innermost first, is asked for the described event the input sends it (`describedEvent(for:)`, which by default gives none; when it gives none for a key, the graph falls back to the event of the view's first declared key that matches, so a view that overrides it for a paste keeps its declared keys) and, when it gives one, takes that event in its `receive`.
4. For a key, each visible view that declares a matching key and was not asked in step 3, in document order, takes the declared event in its `receive`, except a view that takes focus. A view that takes focus is offered its declared keys only in step 3, while it is focused or holds the focused view, so two focusable views that declare one key give it to the focused one only, and a lone list, which has focus from launch, answers its keys there; the views that take no focus are offered theirs whatever has focus. This is the set of keys the key legend lists. A view is visible as defined above, so a scrolled-away view is not offered a key here, except a button a scroll view alone has scrolled out of sight, which is offered its key after every visible view and before the program's `keyBinding`s, and so never takes one from a view on screen, and is never offered a key that a scroll view that holds it declares, which that scroll view keeps; the focused view and the views that hold it are asked in step 3 wherever they are, and the legend lists their keys. On a tie, two views declaring the same key, the first in document order whose `receive` answers `.handled` takes it; a view that answers `.ignored` passes it to the next.
5. Otherwise the event is `.ignored`, and the step hands it to `Application.apply`, where the app decides what unhandled events mean (quit keys, global shortcuts). The graph never exits the process.

A held key does not go on to a view that did not take its press. A repeat is offered as a new press is to the focused view, the views that hold it and the program's `keyBinding`s. A view of step 4 takes it only when that same view took the press, and so does a view that takes a key only as a last resort; a button takes it also when another button took the press. So a held key that opens a preview or a fold presses no default button, and one held on a default button keeps pressing it, and then the one that takes its place. A repeat whose press nothing took presses none either. A terminal that sends repeats as presses does not tell the two apart, so there each is a new press:

- **The main Enter** is always such a key with the keyboard flags Tessera asks for. The kitty protocol sends it as a plain `\r` for the press and for every repeat, and its release not at all, unless a program asks for all keys as escape codes. So an Enter held to open a preview goes on to press the default button. The keypad's Enter reports its repeats.
- **A character** such as Space comes as text each time, but its release is reported. Once the terminal has reported a release, of any key, the same character with no release between is a repeat when it comes at most one second after the press, or at most 200 ms after another repeat. Where a release is lost, a real press in that time is therefore taken for a repeat, and presses no default button; the next one, more than 200 ms later, does. A keyboard set to wait or to pause longer than that has its repeats taken for presses.

A key matches a declaration when the base key and the modifiers agree; Caps Lock and Num Lock never count, and a kitty release event matches nothing. Where Shift gives a character without case, the layout decides what it gives, so Shift does not count: a shifted character matches its shifted form with Shift removed. For a letter, the capital and the small letter with Shift are one key, whichever the terminal sends, so `A` matches Shift-a under the legacy `A` and under the kitty protocol's base key with Shift, with or without the shifted alternate. In a chord with Ctrl, Alt, Super, Meta or Hyper, Shift counts: Ctrl-z is not Ctrl-Shift-z, and a letter is named by its base key, since a layout's capital can belong to another letter. A bare small letter is the exception: it still matches when the terminal reports the small letter with Shift and no shifted alternate.

Ctrl-minus stands in for Ctrl-`_`, because the legacy encoding sends one byte for both and a terminal may report Ctrl-Shift-minus without the shifted character. For a key reported as `-` with Ctrl, no other modifier but Shift and the locks, and no shifted character, routing offers Ctrl-`_` as well: with Shift held, Ctrl-`_` first and Ctrl-minus when nothing takes it; without Shift, Ctrl-minus first and Ctrl-`_` when nothing takes that. "Takes" counts only the views the key can reach, so under an open layer the layer's. A number pad key reaches `apply` as the main block's key it stands for, so a program cannot tell the pad from the main block. The standard form of a key is not public API. Only Ctrl chords go by place, and only where the layout gives a letter or mark of another script: a chord whose key gives a sign there, as the Q key does on Greek and Hebrew layouts, and chords with Alt or Super are not mapped.

The first `receive` that answers `.handled` ends routing. Whichever view takes the input turns it into a described event and passes it to its own `receive`, the one place a kind changes the app's state, so a key and a described event delivered by identity end in the same model.

Non-key events: `.resize` is never routed. The host calls `resize(to:)` and then hands the event to the app, so the app sees every resize through `apply` whatever `dispatch` returned (the [canonical step](../phase-5-runtime-and-polish.md#the-canonical-step)), and routing work cannot take resizes away from apps; a paste routes through steps 1, 3 and 5: it never moves focus and matches no declared key, as declared keys cannot spell it; mouse routing is described in [mouse and hit testing](slice-05-mouse-and-hit-testing.md); terminal focus-gained and focus-lost events are not routed: `dispatch` answers `.ignored` and the step hands them to `apply`.

Routing is for the cells surface. On a described surface the host turns the graph's input routing off, so `dispatch` answers every event `.ignored` and the step hands each input to `Application.apply`: no Tab handling, no focused or declaring view takes it, no view declares a key to a legend, and `isFocused` stays false.

**An open layer keeps focus and keys.** While a layer that takes focus is open, the focus order is that of the topmost one, and a key or a paste is routed from its root, so no view and no `keyBinding` of the page is offered one. Opening it moves focus to the view in it that has focus by default, or, when none can take focus, to the view that owns the layer, which then has the layer's keys though it may not be focusable. Closing it gives focus back to the view that had it, even one scrolled out of sight, which is then revealed; when that view is gone, to the default focus of what is below. A view owns Ctrl-Z, and so keeps it from pausing the program, when it would take the key, disabled or not: a menu row only while the menu is open, a toast's button, and a table's button in the cursor row or the bar. A view under `inert(_:)` owns nothing, and neither does a key that is only written out, as in an item's hint or a `Kbd`.

The graph records what it did for the tooling: per node whether it is focusable and focused, the focus order, the keys the visible views declare with the routing stage each is offered at, each dispatch's disposition with the node that took it and every view offered it in order, and each focus change with its cause (`tab`, `arrow`, `click`, `removed`, `programmatic`, `paneCollapsed` and `paneReopened`, which a trace writes `pane collapsed` and `pane reopened`, `defaultFocus`, which a trace writes `default`, `layerOpened` and `layerClosed`, which it writes `layer opened` and `layer closed`, and `screenShown` and `screenReturned`, which it writes `screen shown` and `screen returned`).

## Handler modifiers and `ResponderContext`

This section describes a planned API. `ResponderContext` and `LeafView.handleEvent` exist, but `dispatch` calls neither, and `onKey` does not exist.

```swift
extension View {
    public func onKey(
        _ handler: @escaping (KeyEvent, inout ResponderContext) -> EventDisposition
    ) -> some View
    public func onKey(_ pattern: KeyPattern,
                      perform: @escaping (inout ResponderContext) -> Void) -> some View
}

public struct ResponderContext: ~Copyable {
    public mutating func setNeedsDisplay()
    public mutating func setNeedsLayout()
    public mutating func focus(_ id: NodeIdentity?)
    public mutating func focusAdvance(_ direction: FocusDirection)
    public var nodeBounds: Rect { get }
    public var isFocused: Bool { get }
}
```

`KeyEvent`/`KeyPattern` build on the input decoder's `Key`/`Modifiers`. `ResponderContext` deliberately cannot render, cannot reach a `Frame`, cannot touch terminal modes, and cannot see app state — it is UI-scoped capability lending, per the ownership thesis. Handlers run synchronously inside `dispatch`; async work belongs in the app's own machinery after `dispatch` returns.

## Focus appearance, focus scopes, and declared key bindings

Focus appearance and focus scopes are not built. Focus appearance is delegated: a focus-appearance host, such as a bordered container or a control that paints its own focus cue, applies the focus border while focus is on it or within it. A focus scope traps traversal inside an overlay: `focusAdvance` cycles within the scope while it is presented, and dismissing the overlay restores focus to where it was ([docs/design/inbox.md](../../design/inbox.md)).

Views declare the keys they handle, each with a key legend label and the described event the key sends. A declaration is what the view does with the key: the graph routes the key to the view and hands the declared event to its `receive`, and the same declaration feeds `keyDeclarations()`, which lists the declared keys of the visible views, and through it [`KeyLegend`](../../design/widgets/key-legend.md), which renders the declared keys of the visible views, `plain` by default with `keycaps` as an option, and drops whole entries by priority when narrow.

## Terminal requirements aggregation

```swift
public struct TerminalRequirements: Sendable, Equatable {
    public var wantsKeyboardEnhancement: Bool   // Kitty protocol, if available
    public var wantsMouse: Bool                 // set by mouse handlers
    public var wantsBracketedPaste: Bool
    public var wantsFocusReporting: Bool
    public static func union(_ a: Self, _ b: Self) -> Self
}
```

Recomputed during reconciliation as the union over live nodes (an `.onTap` anywhere ⇒ `wantsMouse`). Live means present in the graph, not placed: because requirements are recomputed before layout chooses, an unchosen `ViewThatFits` candidate or a Table scrolled out of view still contributes, a resize never toggles a terminal mode, and a component that requests a mode "while it is on screen" requests it while it is live. The app forwards `graph.terminalRequirements` to the session, which checks capabilities/configuration and applies deltas through `ModeLifecycle`. Views still never touch modes; this is the declarative-requirements design from the ownership thesis made concrete.

## Controls and focused viewport interaction

None of this is built yet.

[`Button`](../../design/kinds/button.md), `Toggle`, and `Picker` are controlled responders: their catalog-owned contracts receive current values through `Binding` and report a user action by writing that binding or invoking their documented action. The graph supplies focus and routing only; it never manufactures a model value or interprets an unhandled key.

[`TextField`](../../design/kinds/input.md) lands whole on a shared text editing core (grapheme-safe cursor, selection, and reveal). It participates in document-order focus, receives focused key and paste routing, and redraws through the focus change and its own described events; its controlled editing contract is on its design page. This preserves the rule that `NodeState` contains only ephemeral UI state.

The [`ScrollView`](../../design/kinds/scroll.md) viewport gains keyboard movement as the program's keys, offered after every other view's: the arrows, Page Up, Page Down, Home, and End change its offset (the binding's, or its node's) and clamp it to content bounds. The viewport takes no focus; its keys are on offer only while its content overflows, and a key that moves nothing goes on to the next view offered it. The viewports that hold the focused view come first, the innermost first; a key none of those declares goes to the first viewport in sight that declares it, wherever focus is on its surface, but not beside a companion layer. No viewport takes a letter while a view takes text, nor the repeats of a held key whose press something else took ([scroll](../../design/kinds/scroll.md#key-table)). Moving focus into hidden content scrolls that content into view. The [`SplitView`](../../design/kinds/split.md) divider gains focused keyboard resize, writing its controlled pane state through the final layout negotiation.

## Tests

- Routing tables: synthetic trees with recording handlers; assert exact delivery order for focused/bubble/unhandled cases.
- Focus lifecycle: advance wraps both directions; focus is placed by default at launch and moves to the default view when the focused node is removed; `focusOrder` matches document order across relayouts.
- Requirements aggregation: adding/removing an `.onTap`-bearing subtree toggles `wantsMouse` across updates.
- All driven through `graph.dispatch` with constructed `InputEvent`s — no terminal, no sleeps, no `Task.yield()`.

## Definition of done

1. Graph-owned focus, the focus and key members of the described-view hook, and `EventDisposition` ship with the normative routing order tested.
2. The graph consumes no key but Tab and Shift-Tab, and those only while something can take focus and no view captures input; while a view captures input, the graph answers every key and paste itself, on that view's behalf, except Ctrl-C.
3. Button, Toggle, Picker, MultiPicker, Stepper, TextField, ScrollView keyboard movement, and focused-divider SplitView keyboard resize obey their controlled binding and routing rules.
4. `TerminalRequirements` aggregation works end-to-end against a real `TerminalSession` in the focus demo (focus two widgets, Tab between them).
5. A focus scope traps traversal and restores focus on dismissal, and `KeyLegend` renders the declared keys of the visible views.

## Things to flag

1. **Resist a global keymap table in the graph.** Key→action indirection belongs in apps (or a future opt-in module). The graph routes; it does not interpret.
2. **`handleEvent` on `LeafView` vs `.onKey` ordering** (leaf first, then its wrapping handlers, then ancestors) must be pinned by a test once either is called by routing; it is the kind of rule that silently flips during refactors.

------------------------------------------------------------------------
