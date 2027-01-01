---
type: spec
description: Mouse and hit testing
---

# Mouse and hit testing

## What this proves

Pointer input takes the same path as keys: the graph finds the view under the pointer, offers it the event, and the view that takes it turns it into a described event for its own `receive`, so a click and the key that does the same end in the same model.

Hit testing, pointer routing, click-to-focus, pointer capture, hover, and the tracking request are built, for the cells surface. The handler modifiers and the components' pointer paths are not built yet; the sections below that describe them are marked as such.

## Pointer model

A described view takes part through two members of its hook, each with a default that takes no part:

```swift
package protocol DescribedView: View {
    var pointerInterest: PointerInterest { get }   // presses, motion, wheel, outsidePresses, outsideWheel, hover
    func describedEvent(for pointer: PointerEvent) -> DescribedEvent?
    func hoverPart(at pointer: PointerEvent) -> Int?
    func drawsHover(in environment: EnvironmentValues) -> Bool
}

package struct PointerEvent {
    var kind: MouseEventKind        // press, release, drag, move, scroll
    var position: TerminalPosition  // relative to the view's top-left cell
    var size: TerminalSize          // the view's frame
    var modifiers: Modifiers
    var clickCount: Int             // 1, 2 for a double click, 3 for a triple
    var isInside: Bool { get }
}

extension ViewGraph {
    package static let multiClickInterval: Duration  // 500 ms
    package func dispatch(_ event: InputEvent, at time: Duration?) -> EventDisposition
    package func hitPath(at position: TerminalPosition) -> [NodeIdentity]  // innermost first
    package var pointerInterest: PointerInterest { get }   // of the visible views
    package var pointerTracking: PointerTracking { get }   // none, buttons, motion
    package var pointerCaptureIdentity: NodeIdentity? { get }
}
```

A kind states its interest once, through the shared `InteractiveKind` hook (`pointerEvents`), and works out which of its parts a pointer event hit from the event's position: a list maps a row, a menu bar a title. A kind whose `disabled` prop holds a value asks for no pointer input.

`presses` covers presses and the drags and releases that follow them; `motion` covers movement with no button held; `wheel` covers scrolling; `outsidePresses` asks for presses that land elsewhere, as an open menu does to close; `outsideWheel` asks for the wheel turned elsewhere, as a confirm does so that the wheel moves nothing under it while it asks; `hover` asks to draw what is under the pointer, as [Hover](#hover) says.

## Click count

The graph counts clicks, so a kind with a double-click row reads `clickCount` and keeps no memory of earlier presses. A press continues the previous press as its next click when that press went to the same view, was of the same button, on the same cell, and came no more than `multiClickInterval` (500 ms) before it; any other press starts again at 1, so a press another view took, such as the outside press that closed a menu, never counts toward the next view's clicks. The drags and the release that follow a press carry its count, and a move or a wheel event carries 1. The time comes in with the event from the host, as a duration on its input clock from any origin it keeps fixed, and the graph reads no clock of its own, so a test or a scenario sets it. A press with no time is a single click. The headless hosts pass no time, so repeated presses on one cell never count up by accident, and the public `dispatch(_:)` passes none either; a test supplies times explicitly to make a double click, as a scenario step will. The live host stamps each event when it reads it from the terminal, not when it applies it, so clicks that waited behind a slow step keep the interval between them and are not counted as a double click.

## Hit testing

The view under a position is the deepest hit target there. A hit target is a visible node that draws cells, takes focus, or asks for pointer input; a layout container, a frame, a view list, or a spacer draws nothing of its own, so a press on its cells passes through to what is drawn beneath, and a bar laid over a page in a `ZStack` leaves the page clickable around it. A view that must block what is under it, such as a modal, asks for presses. A node is hit where its clip, the part of its frame its ancestors leave on screen, covers the position, so a press on a part a scroll view or a frame clips away hits what is drawn there instead. A leaf counts as drawing every cell of its clip. A hidden node, and everything a hidden view holds, is never hit. The search follows the renderer's order: where siblings overlap, the later one, drawn over the earlier, is hit, so a `ZStack`'s last child is on top, and a child is hit over its parent. A node is searched below even when its own clip misses the position, because a wrapper places its children with the clip it was given. This is the same visibility the focus order uses.

The hit targets, the pointer interest of the visible views, and the views that ask for outside presses or the outside wheel are collected in the one walk that collects the focus order, after each layout and after an update that changes what a view asks for. Each node keeps the bounds of the hit targets below it, so the hit test enters only the branch under the pointer, and reading the tracking request walks no tree.

## Pointer routing (normative)

`graph.dispatch(event)` for a mouse event lays out first when layout is pending, and then:

1. A press with no press held first goes to each visible view that asks for `outsidePresses` and is not under the pointer, the last in document order first; the first that takes it ends routing and holds the press.
2. A wheel event first goes to each visible view that asks for `outsideWheel` and is not under the pointer, the last in document order first; the first that takes it ends routing.
3. A press, a move, or a wheel event goes to the views under the pointer that ask for its kind (`presses`, `motion`, `wheel`), innermost first: each is asked for the described event the pointer sends it and, when it gives one, takes that event in its `receive`. The first that answers `.handled` ends routing, and for a press holds it.
4. Click to focus: after a primary-button press is offered, the innermost focusable view under the pointer takes focus with the cause `click` when it or a view inside it took the press, or when it asks for no presses; a press that no view took but that moved focus to a focusable view that asks for none is handled by the graph. A press a focusable view declines, such as one on a disabled row or one with a modifier the view lets through, moves no focus. The program's [focus values](slice-04-focus-and-key-routing.md#focus-model) name the view that is to take focus before a view is offered the press.
5. Pointer capture: the view that holds a press receives the drags, the release, and any other button's press that follow it, even outside its frame or clip, and no other view does, until the release of the button that started it. A new press of that button ends a capture whose release never came and routes as a press with no press held. The capture ends with the view: when the view leaves the graph, or when no visible view asks for pointer input any more, so that the host turns reporting off and the release cannot come, the capture is dropped; while the view is only hidden, the gesture's drags and release reach no view. A drag or a release with no press held reaches no view, so a release after a press that closed a menu acts on nothing beneath it.
6. Otherwise the event is `.ignored`, and the step hands it to `Application.apply`.

On a described surface the host turns the graph's input routing off, so `dispatch` answers every mouse event `.ignored` and the step hands it to `Application.apply`: no view is hit, focus does not move, nothing is captured, and the graph asks the terminal for no mouse tracking.

## Tracking request

The graph asks the terminal to report the pointer only while a visible view asks for pointer input. `pointerTracking` is `none` while none asks, `motion` while one asks for `motion` or `hover`, and otherwise `buttons`: presses, releases, drags with a button held, and the wheel. After each step the host compares it with what it last asked for and changes the session's mouse tracking when it changed: `buttons` is `MouseTrackingMode.buttonEvents`, `motion` is `.anyEvent`, and `none` is `.disabled`. A view scrolled out of sight asks for nothing but `hover`, so scrolling a row in and out does not switch the terminal's reporting back and forth. The host never asks for less than the tracking the session was configured with, so an application that configures tracking keeps it. An application whose views ask for no pointer input leaves the terminal's own text selection alone, and a launched application gets wheel events while a view that asks for the wheel is on screen.

`TerminalRequirements.wantsMouse` is not set by the graph; the tracking request above is how an application gets pointer input.

## Diagnostics

The graph records what it did for the tooling: per node the pointer input its view asks for, with `pointer` among its handler kinds when it asks for any; the view under a position (`hitPath(at:)`); the tracking request and the held press; and for each dispatched mouse event its disposition, the described views under the pointer innermost first, every view offered it in order, the view that took it, and the stage it took it at (`hit` for the innermost view offered, `ancestor` for one that holds it, `captured` for the view holding the press, `outside` for a view that asked for presses or the wheel elsewhere, `focusMove` for a press the graph took by moving focus to a view that asks for no presses, `hover` for a move the graph kept). The harness drives and reads this through the scenario statements `click`, `double-click`, `wheel`, `drag`, `expect hit`, and `expect mouse-tracking`, the `tessera hit` command, and the `mouse` events of a trace, which `tessera replay` delivers again.

## Hover

A view that draws what is under the pointer asks for `hover` and names its parts by number in `hoverPart(at:)`: a table its rows, a menubar its titles, a button itself. The view's body reads the part the pointer rests on from the environment, as `hoveredPart`, and reads `nil` while the pointer rests on none of its parts. Hover changes how a view looks and never its size. `drawsHover(in:)` answers `false` where the view's environment turns its hover off, and the view then asks for nothing.

The view hovered is found through the hit test a press uses, so what draws as hovered is what a press would act on:

- The innermost view under the pointer that asks for `hover` and names a part, or that asks for `presses`, settles it. A card draws nothing while the pointer is on a button inside it.
- While a view that is not under the pointer asks for `outsidePresses`, nothing is hovered, since a press would only close that view.
- While a press is held only the view holding it can be hovered, or a view in it that leaves its presses to it, as a row of a list does: a button keeps its look while the pointer is on it and loses it when the pointer leaves, where a release does nothing.

Hover is found again after each move, press, drag, release and turn of the wheel, and after each layout, so it follows a row that is removed, scrolled away, covered or resized from under a still pointer. The pointer's position is known from its first move on, and is forgotten on `focusLost` and when no view asks for `hover` any more, or would were it not disabled: terminals report no pointer leaving. Moving within one part evaluates no body and draws nothing; moving between two parts brings only the views they belong to up to date. A row of a list asks for `hover` itself, so moving from one row to another evaluates the bodies of those two rows, however many the list holds; the rows of a table and of a tree are parts of one view, which draws them again.

A key pressed or repeating, or a paste, takes the hover away from every view, whether or not one takes it: a terminal may hide the pointer while its user types, so a lit row would have no cause in sight. A key let go, or a modifier or lock key alone, leaves the hover. Nothing is hovered again until the pointer is reported by a move, a press, a drag, a release or a turn of the wheel, so no layout, scroll or closing layer brings it back. A move to the cell the pointer was on counts, since terminals report movement only between cells. A turn of the wheel hovers what the pointer itself reaches there, not what the turn reaches. `hoverWithin` follows the same rule. The held press is untouched: its drags and release still reach the view that took it.

A move that no view takes goes on to the program only when the program itself configured the session to report every movement; otherwise it reached the graph only for hover, and the graph keeps it.

`hoverEffectDisabled(_:)` on a view takes `hover`, `hoverWithin` and `motion` out of what every view in it asks for, in `pointerInterest(in:)`, which the router reads, so no view checks for itself. A page inside it asks for `buttons`. Presses, drags, the wheel and focus are untouched, and a layer opened from inside it follows it. Like `disabled(_:)`, it cannot be undone further in. The pointer's last known position is kept while a view is only disabled, so enabling the effect lights what a still pointer rests on; a page that was disabled from its start knows no position until the pointer is next reported.

The rows of a [Table](../../design/kinds/table.md) that is neither `selectable` nor `multi` take no press, and draw no hover either.

## Handler modifiers

This section describes a planned API; none of it is built.

```swift
extension View {
    public func onTap(
        perform: @escaping (inout ResponderContext) -> Void) -> some View
    public func onMouse(
        _ handler: @escaping (MouseEvent, inout ResponderContext) -> EventDisposition
    ) -> some View
    public func onHover(
        perform: @escaping (_ isHovered: Bool, inout ResponderContext) -> Void
    ) -> some View
    public func allowsHitTesting(_ enabled: Bool) -> some View
}
```

`.onTap` is press and release of the primary button within the same node (no drag threshold cleverness: cells are coarse). `.onMouse` exposes the raw stream (move, drag, scroll, per Phase 3's bounded-coalescing policy); `.move` events are delivered only while any-event tracking is active. `.allowsHitTesting(false)` removes a subtree from hit testing.

`onHover` derives enter and exit from hit-testing incoming `.move` positions against the node's frame; it never receives raw mouse events. Because `.move` only exists while any-event tracking is active, a view with an `onHover` handler asks for motion. It leaves when the view's hover would.

## Text selection

Application-owned text selection and copy ([Text selection](../../design/primitives/text-selection.md)) is not built, and whether it is part of 1.0 is [still open](../../plans/version-1-0.md). Until a view asks for pointer input the terminal keeps its own selection, and while one asks many terminals still select with Shift held.

## Tests

- Hit-test tables over constructed layouts: overlapping `ZStack` children, clipped overflow, nesting that bubbles to an ancestor.
- Hit-test tables over a layout container laid over a view, and a view its layout stops placing.
- Routing tables for presses, wheel, motion, and presses and the wheel outside a view, two views asking for them in order; click-to-focus with its cause, and a declined or modified press that moves no focus; pointer capture through drags and the release, outside the frame, through a second button, after the holder leaves, and none without a press; click counts across cells, buttons, and the interval; the nodes a pointer event visits.
- A click and the matching key end in equal models for a kind; an unhandled event reaches `apply`; a described surface stays unrouted.
- The tracking request turns on when a view that asks appears and off when the last one goes, asserted on the bytes the host sends the terminal, and never drops below the configured tracking.

## Pointer cutover for controls, fields, panes, and viewports

Control clicks, the text field's click-to-caret, the split view's divider drag, and the scroll view's wheel are built.

Control clicks activate the focused responder through the same controlled binding/action path as keyboard activation. [`TextField`](../../design/kinds/input.md) gains the click-to-caret substrate: hit testing maps the visible grapheme-cell position to its ephemeral caret state without capturing the bound text. The [`SplitView`](../../design/kinds/split.md) divider gains pointer drag; the drag holds pointer capture and writes the controlled pane state through Phase 2.5's final negotiation.

[`ScrollView`](../../design/kinds/scroll.md) gains pointer input. It is no described view: the graph offers a turn of the wheel to each scroll view on the chain under the pointer in the order it offers it to the views that ask for `wheel`, innermost first, and while a scroll view's content overflows it, the pointer anywhere over its viewport, blank cells included, puts it on that chain and turns on button tracking. A turn moves the offset one row, or one column for a sideways turn when it scrolls columns, through its binding or the offset it keeps itself. At a boundary, on an axis it does not scroll, or when the binding refuses the move, it returns `.ignored` and the next scroll view out is offered the turn. `List` and `Table` return `.ignored` to a turn that moves no row, so a list at its end passes the turn to the scroll view that holds it. This makes nested viewport boundaries explicit rather than silently swallowing motion. Its indicators stay output-only in 1.0: clicks and drags on them return `.ignored`.

## Definition of done

1. Hit testing, pointer routing, click-to-focus, and pointer capture match the table tests, and a click and the matching key end in equal models.
2. The tracking request turns the session's mouse tracking on when a view asks for pointer input and off when the last one goes, mid-run, and asks for motion only while a view asks for it or for hover.
3. A pointer demo mixes keyboard and mouse focus.
4. Hover state clears correctly on focus loss and when motion tracking turns off.
5. Control clicks, TextField click-to-caret, SplitView divider drag, and ScrollView wheel input with boundary bubbling have deterministic routing tests.

------------------------------------------------------------------------
