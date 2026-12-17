---
type: spec
description: 'Slice 4: Focus and key routing (the responder system)'
---

# Slice 4: Focus and key routing (the responder system)

## What this slice proves

Input routing is explicit and inspectable: there is a focus list you can print, a documented routing order, and nothing else.

This slice delivers focus identity, traversal, and responder routing; focus appearance and focus scopes; and `KeyLegend` from declared key bindings. The keyboard paths of components are this slice's contract too, but land with the components.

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
    package private(set) var focusedIdentity: NodeIdentity?
    package var focusOrder: [NodeIdentity] { get }      // document order
    package func focus(_ identity: NodeIdentity?) -> Bool
    package func advanceFocus(_ direction: FocusDirection)
}
```

A kind states the first two once, through the shared `InteractiveKind` hook: whether it takes focus and which keys it handles. A kind whose `disabled` prop holds a value takes no focus and declares no keys. Fields, lists and panes take focus. A button does not: focus moves among the things a person works in, and an action is reached by the key it declares, which the key legend shows. A focusable view reads `isFocused` from the environment in its body to draw its focused form; the graph reconciles the views that gain and lose focus on the next update, even under a view it would otherwise skip as unchanged.

Focus identity is the node's identity, which follows its place and key, so a keyed row keeps focus when rows reorder. The focus order is the depth-first document order, after layout, of the focusable views that are placed and have room, along with every view that holds them. A view the layout does not place, such as a hidden kind or an unchosen `ViewThatFits` candidate, is not in the order, nor is one inside a zero-width or zero-height frame; a view clipped out of sight, such as a field scrolled away, stays in. When the focused view leaves the order, because it was removed, hidden, or left without room, focus clears to `nil` and the change is recorded with the cause `removed`; the graph does not guess a neighbor. That check runs after every layout pass, a resize included, not only after an update. Nothing takes focus at launch; the first Tab focuses the first view of the order.

**Tab and Shift-Tab move focus.** While the focus order is not empty, the graph takes Tab and Shift-Tab before any view sees them and moves focus forward or back, wrapping at the ends; with nothing focused, Tab focuses the first view and Shift-Tab the last. With an empty order they are ordinary keys. No other key moves focus implicitly.

## Event routing (normative)

`graph.dispatch(event)` for a key or a paste lays out first when layout is pending, so the event meets the views as they are drawn, and then:

1. Tab and Shift-Tab move focus, as above.
2. The focused view, then each described view that holds it, innermost first, is asked for the described event the input sends it (`describedEvent(for:)`, which by default is the event of its first declared key that matches) and, when it gives one, takes that event in its `receive`.
3. For a key, each visible view that declares a matching key and was not asked in step 2, in document order, takes the declared event in its `receive`. A view is visible when it is placed and has room along with every view that holds it. On a tie, two views declaring the same key, the first in document order whose `receive` answers `.handled` takes it; a view that answers `.ignored` passes it to the next.
4. Otherwise the event is `.ignored`, and the step hands it to `Application.apply`, where the app decides what unhandled events mean (quit keys, global shortcuts). The graph never exits the process.

The first `receive` that answers `.handled` ends routing. Whichever view takes the input turns it into a described event and passes it to its own `receive`, the one place a kind changes the app's state, so a key and a described event delivered by identity end in the same model.

Non-key events: `.resize` is never routed. The host calls `resize(to:)` and then hands the event to the app, so the app sees every resize through `apply` whatever `dispatch` returned (the [canonical step](../phase-5-runtime-and-polish.md#the-canonical-step)), and routing work cannot take resizes away from apps; a paste routes like a key through steps 2 and 4, as declared keys cannot spell it; mouse is slice 5; focus-in/out terminal events are surfaced as graph-level callbacks, not routed.

The graph records what it did for the tooling: per node whether it is focusable and focused, the focus order, the keys the visible views declare with the routing stage each is offered at, each dispatch's disposition with the node that took it and every view offered it in order, and each focus change with its cause (`tab`, `click`, `removed`, `programmatic`).

## Handler modifiers and `ResponderContext`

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
    public mutating func focus(_ id: FocusID?)
    public mutating func focusAdvance(_ direction: FocusDirection)
    public var nodeBounds: Rect { get }
    public var isFocused: Bool { get }
}
```

`KeyEvent`/`KeyPattern` build on Phase 2 Slice 5's `Key`/`Modifiers`. `ResponderContext` deliberately cannot render, cannot reach a `Frame`, cannot touch terminal modes, and cannot see app state — it is UI-scoped capability lending, per the ownership thesis. Handlers run synchronously inside `dispatch`; async work belongs in the app's own machinery after `dispatch` returns.

## Focus appearance, focus scopes, and declared key bindings

Focus appearance is delegated: a focus-appearance host, such as a bordered container or a control that paints its own focus cue, applies the Slice 3 focus border while focus is on it or within it. A focus scope traps traversal inside an overlay: `focusAdvance` cycles within the scope while it is presented, and dismissing the overlay restores focus to where it was ([docs/design/inbox.md](../../design/inbox.md)).

Views declare the keys they handle, each with a key legend label and the described event the key sends. A declaration is what the view does with the key: the graph routes the key to the view and hands the declared event to its `receive`, and the same declaration feeds [`KeyLegend`](../../design/widgets/key-legend.md), which renders the declared keys of the visible views, `plain` by default with `keycaps` as an option, and drops whole entries by priority when narrow.

## Terminal requirements aggregation

```swift
public struct TerminalRequirements: Sendable, Equatable {
    public var wantsKeyboardEnhancement: Bool   // Kitty protocol, if available
    public var wantsMouse: Bool                 // set by slice 5 handlers
    public var wantsMouseMotion: Bool           // slice 5 hover handlers and row hover
    public var wantsBracketedPaste: Bool
    public var wantsFocusReporting: Bool
    public static func union(_ a: Self, _ b: Self) -> Self
}
```

Recomputed during reconciliation as the union over live nodes (an `.onTap` anywhere ⇒ `wantsMouse`). Live means present in the graph, not placed: because requirements are recomputed before layout chooses, an unchosen `ViewThatFits` candidate or a Table scrolled out of view still contributes, a resize never toggles a terminal mode, and a component that requests a mode "while it is on screen" requests it while it is live. The app forwards `graph.terminalRequirements` to the session, which checks capabilities/configuration and applies deltas through `ModeLifecycle`. Views still never touch modes; this is the declarative-requirements design from the ownership thesis made concrete.

## Controls and focused viewport interaction

[`Button`](../../design/kinds/button.md), `Toggle`, and `Picker` are controlled responders: their catalog-owned contracts receive current values through `Binding` and report a user action by writing that binding or invoking their documented action. The graph supplies focus and routing only; it never manufactures a model value or interprets an unhandled key.

[`TextField`](../../design/kinds/input.md) lands whole on a shared text editing core (grapheme-safe cursor, selection, and reveal). It participates in document-order focus, receives focused key and paste routing, and requests redraw through `ResponderContext`; its controlled editing contract is in Slice 7. This preserves the rule that `NodeState` contains only ephemeral UI state.

The Slice 2 [`ScrollView`](../../design/kinds/scroll.md) viewport gains keyboard movement. Focused movement changes its controlled offset (or its ephemeral offset where the catalog permits one) and clamps it to content bounds; the viewport takes focus only while it can scroll, and moving focus into hidden content scrolls that content into view. The [`SplitView`](../../design/kinds/split.md) divider gains focused keyboard resize, writing its controlled pane state through Phase 2.5's final negotiation.

## Tests

- Routing tables: synthetic trees with recording handlers; assert exact delivery order for focused/bubble/unhandled cases.
- Focus lifecycle: advance wraps both directions; focused-node removal clears focus; `focusableIDs` matches document order across relayouts.
- Requirements aggregation: adding/removing an `.onTap`-bearing subtree toggles `wantsMouse` across updates.
- All driven through `graph.dispatch` with constructed `InputEvent`s — no terminal, no sleeps, no `Task.yield()`.

## Definition of done for slice 4

1. Graph-owned focus, the focus and key members of the described-view hook, `onKey`, `ResponderContext`, `EventDisposition` ship with the normative routing order tested.
2. The graph consumes no key but Tab and Shift-Tab, and those only while something can take focus.
3. Button, Toggle, Picker, MultiPicker, Stepper, TextField, ScrollView keyboard movement, and focused-divider SplitView keyboard resize obey their controlled binding and routing rules.
4. `TerminalRequirements` aggregation works end-to-end against a real `TerminalSession` in the focus demo (focus two widgets, Tab between them).
5. A focus scope traps traversal and restores focus on dismissal, and `KeyLegend` renders the focused chain's declared bindings.

## Things to flag

1. **Resist a global keymap table in the graph.** Key→action indirection belongs in apps (or a future opt-in module). The graph routes; it does not interpret.
2. **`handleEvent` on `LeafView` vs `.onKey` ordering** (leaf first, then its wrapping handlers, then ancestors) must be pinned by a test — it is the kind of rule that silently flips during refactors.

------------------------------------------------------------------------
