---
type: research
observed: 2026-12-21
status: resolved
description: How a layer above the page and a screen stack work in Tessera; where a layer lives, how focus is taken and given back, what the harness shows, the stack's public surface in four compiled shapes, and the order to build both.
---

# A layer above the page, and a screen stack

## Question

The settings form needs two things that share how focus is taken and given back. A **layer** is drawn after the page, for `overlay`, `picker`, `menu`, `select`, `date` and `toast`: it takes focus while it is open and gives it back when it closes, and a press reaches it first. A **screen stack** shows one screen at a time from a stack the program holds, with a way back and no animation. How does each work inside, what does each need in public, and in which order are they built?

File and line references are to commit `a912057c`. `ViewGraph.swift`, `Focus.swift` and `Checks.swift` stand for `Sources/TesseraCore/Runtime/ViewGraph.swift`, `Sources/TesseraCore/Input/Focus.swift` and `Sources/TesseraHarness/Projection/Checks.swift`. The rules a person meets are those of "The layer rule", "Placement" and "Over the page" on the [overlay page](../design/kinds/overlay.md), read on `kind-layer/m3` at `d12fc7d0`. This record says how to build them and departs from one: a layer whose control is out of sight closes, where "Placement" rule 5 keeps it open ([below](#a-control-out-of-sight)). `FocusRouter`, `PointerRouter`, `ScrollSettler` and their `Targets` are the types that the split of `ViewGraph` makes in slice 3.0a (`docs/research/viewgraph-split.md` on `slice/viewgraph-split`). A claim nobody checked is marked **[INFERENCE]**. A decision where a real alternative existed is marked **(owner to weigh)**.

## Conclusion

- **A layer is a second root, not a child.** The graph keeps a list of open layers beside its page. Each has its own root node with no parent, and the list says which view owns it. No walk of the page, down or up, meets a layer. With no layer open the page is measured, placed and drawn exactly as it is today.
- **Focus gets scopes.** The page is one scope and each open layer that takes focus is another on top. The walk that collects input targets declares them, and focus settles their opening and closing in one place. A scope remembers which view to give focus back to. The screen stack uses the same "remember and give back" operation for its screens, without a scope.
- **A person closes a layer through an event to its owner,** so the kind changes its own state the way it does for every other event.
- **The six kinds need two public modifiers beside themselves:** a name for a control, so an overlay can open beside it, and a mark for the dock, so a toast stays above it.
- **The stack is a view that takes the path as a `Binding`,** with SwiftUI's name `NavigationStack`, a root, and a closure from a path element to its screen. It shows one screen at a time; a wide page that shows two views at once lays them out in the program.
- **Build order:** focus scopes, then the layer with the menubar's menus as its first user, then the harness, then the two modifiers and the remaining policies, then the stack and the dashboard on it.

## Findings

### Menus open inside the page's own tree today

`OwnedMenu.swift` in `Sources/TesseraWidgets/Lists/` holds the state of a menu a kind opens by itself: which one is open, the row under the cursor, and the program's last `open`, so that a person's close holds until the program gives another value (`OwnedMenu.swift:103-120`). `MenuBar`, `Nav`, `Breadcrumb`, `Tabs` and the strips' `More` item use it. That state model is right and stays. The way the menu reaches the screen has these limits:

- **The program must arrange the overlap.** The menu is part of the kind's own drawing, so the kind has to be last in a `ZStack` over the content (`MenuBar.swift:9-12`; the dashboard does it at `DashboardPages.swift:11-16`). In a `VStack` an open menu pushes the page down.
- **It is cut by its parents.** A node's clip is its frame inside its parent's clip (`ViewGraph.swift:1149-1158`). A `select` in a scrolling card would lose the rows that pass the card's edge.
- **It has no nesting.** While a view captures input, the last capturing view in document order gets every key (`ViewGraph.swift:2888`, `:2416-2447`). A dialog around a `select` cannot capture and still let the `select` have its keys, and nothing says which was opened last.
- **It does not take focus.** The focused view keeps focus and is only kept from drawing it; `focusArrival` tells it when the capture ends (`ViewGraph.swift:2660-2688`). That is enough for a menu without focusable rows and not for a dialog with fields.
- **Presses outside are asked for, not owned.** A kind adds `.outsidePresses` while open (`MenuBar.swift:108-111`), and a press is offered to such views before the view it lands on (`ViewGraph.swift:3425`, `:3544`). Each kind has to do this correctly by itself.

### The dashboard's phone pages

`CardScreen` shows a page and a card side by side when `asideWidth` is a number, and one in place of the other when it is `nil` (`DashboardPages.swift:640-660`). The view out of sight is `.hidden()`: it stays mounted, takes no room and gets no events (`CommonProps.swift:376-393`). Esc is declared as "back" at priority 4.5 only while the card is alone (`DashboardPages.swift:656`). The layout puts the card two columns to the right, as tall as its content and at most as tall as the page (`DashboardPages.swift:665-699`). Which tab's card is showing is program state (`DashboardDemo.swift:134`, `:173`, `:396-406`).

Four facts from its scenarios bind the replacement:

- Both arrangements keep the same views in the same place, so a chosen and focused check stays focused when 40x20 becomes 80x16 (`dashboard-phone-deploys.scn`).
- At 40x14 the card opens with nothing focusable in sight, so nothing has focus until `J` scrolls the checks into view (same file).
- Going back focuses the table and scrolls to its cursor row, not to where the wheel had left it (same file, "scroll 2").
- The card opened again starts at its top with the earlier check still chosen (`dashboard-phone-check-kept.scn`); both values are held by the program, not by the card.

The phone goldens are grids of text and style, not traces, so new focus causes move none of them.

### What Tessera lacks that SwiftUI's navigation uses

There is no `@Environment` property wrapper and no preference that a child can send up the tree (searched for in `Sources/`; neither exists). So a view cannot call SwiftUI's [`dismiss`](https://developer.apple.com/documentation/swiftui/dismissaction), and [`navigationDestination(for:destination:)`](https://developer.apple.com/documentation/swiftui/view/navigationdestination(for:destination:)) has nothing to register with. There is a public `Binding` with `init(get:set:)`, a program key declaration (`keyBinding`), and `StatefulView`.

What SwiftUI does, for comparison: [`NavigationStack(path:root:)`](https://developer.apple.com/documentation/swiftui/navigationstack) binds a collection, the root cannot be removed, and going back removes the last element from the program's path. [`sheet`](https://developer.apple.com/documentation/swiftui/view/sheet(ispresented:ondismiss:content:)) and [`popover`](https://developer.apple.com/documentation/swiftui/view/popover(ispresented:attachmentanchor:arrowedge:content:)) are modifiers on the presenting view with an `isPresented` binding. [`NavigationSplitView`](https://developer.apple.com/documentation/swiftui/navigationsplitview) shows columns and collapses into a stack when narrow.

Tessera's kinds follow Tern's inventory instead of `sheet` and `popover`: an `Overlay` is presented by being in the tree, and `Menu`, `Select` and `DatePicker` have an `open` value. That stays.

## The layer: internals

### Where it lives

A kind that opens a layer builds its body from one package-level modifier in `TesseraCore`.

```swift
package enum LayerPolicy: Hashable, Sendable { case exclusive, shared, companion, passive }
package enum LayerSide: Hashable, Sendable { case above, below }
package enum LayerAlignment: Hashable, Sendable { case leading, trailing }
package enum LayerEdge: Hashable, Sendable { case bottom, center, leading, top, trailing }
package enum LayerPlacement: Hashable, Sendable {
  case atCaret(anchor: String, LayerSide)
  case beside(anchor: String, LayerSide)
  case besideOwner(part: String? = nil, LayerSide, alignment: LayerAlignment = .leading)
  case screen(LayerEdge)
}
package struct LayerFrame: Equatable, Sendable {
  package let rect: Rect
  package let side: LayerSide?
}
extension LayerPlacement {
  package func frame(
    size: TerminalSize,
    anchor: Rect?,
    surface: Rect,
    coversAnchorWhenShort: Bool = false,
    avoiding: Rect? = nil
  ) -> LayerFrame?
}
package enum LayerCloseReason: Hashable, Sendable { case escape, outsidePress, anchorHidden }

extension View {
  package func layer<Content: View>(
    isOpen: Bool,
    policy: LayerPolicy,
    placement: LayerPlacement,
    coversAnchorWhenShort: Bool = false,
    avoidsFocus: Bool = false,
    dimsPage: Bool = false,
    closeEvent: @escaping (LayerCloseReason) -> DescribedEvent,
    @ViewBuilder content: () -> Content
  ) -> some View
}
```

A layer's **owner** is the nearest described view around the modifier that is no layout, which is the kind whose body it is written in: a close is an event, and only a described view receives one. A stack is described too, but takes no events, so a kind can put its layer inside one. A menubar draws its titles as parts of one leaf, so `besideOwner` can name the part to open beside, by the label the part is described with.

While `isOpen` is true the graph builds `content` as a root node and keeps it in its own list:

```swift
// In ViewGraph
private struct Layer {
  /// The node of the modifier, which gives the layer its content.
  let opener: RuntimeNode
  /// The root of its content.
  let root: RuntimeNode
  /// The policy, the placement and the `Bool`s of the modifier.
  var options: Options
  /// What it was last placed by: the anchor, the cells to stay clear of, and whether the
  /// opener is hidden.
  var basis: Basis?
  /// Where it was last placed; nil while it is not drawn.
  var frame: LayerFrame?
  /// Whether its owner is still to be asked to close it for want of a place.
  var loss = Loss.none
}
/// The open layers, in the order they are drawn.
private var layers: [Layer] = []
```

- **The list holds the opener, not the owner.** The graph finds the owner by climbing from the opener when a walk needs it, because an owner is not complete while its body is being built. A modifier with no described view around it is a programming error and traps.
- **The root has no `parent`.** Marking a node for layout or drawing, the focus chain, the hit chain and the reveal through scroll ports all climb `parent` (`Sources/TesseraCore/Runtime/RuntimeNode.swift:148`, `:181`; `ViewGraph.swift:2394`, `:3297`, `:3780`). Each stops at the layer's root. So typing in a dialog's field measures no view of the page, no key is offered to the page's views, and no port of the page scrolls to show a view it does not hold.
- **The root is not among the owner's `children`.** Measuring, placing, drawing, hit testing, the focus order and key collection go down through `children`, so none of them meets a layer.
- **It still belongs to the owner.** Identity and environment are handed down when a node is built (`ViewGraph.swift:643`), so the root gets the owner's, with its own slot name in the identity and with `isFocused` and `hasScrollEdgeHost` cleared. When the owner goes, its layers go.
- **A layer with no control of its own takes no room.** `Overlay`, `Picker` and `Toast` are an empty view list in the page. An empty list gives its container no subview (`ViewGraph.swift:1424-1445`), so no stack puts spacing around it.

What stops at the root must be asked for at the root:

- **Pending layout.** `private var layoutIsPending: Bool { rootNode.needsLayout || layers.contains { $0.root.needsLayout } }` takes the place of `rootNode.needsLayout` at its ten reads (`ViewGraph.swift:194`, `:270`, `:277`, `:280`, `:344`, `:2135`, `:2168`, `:2256`, `:2741`, `:3850`). `needsRender` (`:189`) does the same with the roots' own flags.
- **A change of focus inside a layer.** `markNeedsFocusUpdate` climbs `parent` so that the next update reaches the view (`ViewGraph.swift:2003`), and in a layer it ends at the root. An owner that is unchanged is passed over (`:694`), and its layer with it. So one function, `reconcileRoot`, evaluates the page and then reconciles in place each layer whose root has `needsFocusUpdate`. `update`, `reevaluateRoot` and the reveal step all use it.
- **Depth.** `depth(of:)` (`ViewGraph.swift:313`) goes on from a layer's root to its opener, so an owner is always brought up to date before its layer.
- **A layer that goes.** Its cells and its keys were not the owner's, so nothing else says that anything changed: closing marks the owner for drawing and sets `inputTargetsAreStale`, which runs the walk that gives focus back.

The walks that go down from the page's root add the layers, each once:

| Walk                                                                                           | Where a layer comes                                                                                        |
| ---------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------- |
| `describedNodes` (`ViewGraph.swift:547`), `collectParts` (`:1696`)                             | Under its owner                                                                                            |
| `render` (`:1616`), `appendDiagnostics` (`:1722`), `appendDump` (`:1792`)                      | After the page, in the list's order                                                                        |
| `markSubtreeNeedsLayout` (`:1629`), `clearLayoutFlags` (`:1638`), `clearRenderFlags` (`:1645`) | After the page. A resize must reach every layer, since each is placed against the surface                  |
| `aggregateRequirements` (`:1652`), `node(at:)` (`:1681`)                                       | After the page                                                                                             |
| `destroy` (`:1064`)                                                                            | With the owner: it finds the owner's layers behind `guard !layers.isEmpty` and destroys them topmost first |

In the described tree a layer stays where its owner is because Tern draws these kinds itself: `menu`, `select` and `date` keep their `open` prop on the node, and a toast's node stands in its place. An overlay and a picker belong to a TSP surface's `layer` region, which `SurfaceWalk` does not fill (`Sources/TesseraTern/SurfaceWalk.swift:42-75`); that is work for the Tern host and is not needed for cells.

A host that routes no input, as the Tern host does, tells no view where it was laid out. A breadcrumb needs that to know which crumbs its width folded, so a fold the program opens shows in the described tree, which keeps the breadcrumb's `open`, and not in the cells the graph draws (owner to weigh).

Two other places were considered (owner to weigh). **A host view at the root** that layers move into would need content to travel up the tree, which Tessera has no way to do, and would put the layer's state far from its owner. **A child of the owner that the walks draw late** needs a condition in every walk and is still measured by the page's stacks.

### Layout and draw order

Layers are laid out inside the pass loop of `layoutIfNeeded` (`ViewGraph.swift:355-386`), so focus settles once for the page and its layers together. One pass is:

1. The page is measured and placed, if its root needs layout. The guard is needed because `place` visits every node it is given (`ViewGraph.swift:1149`).
2. Each layer in the list's order is measured and placed against the whole surface. Its anchor is the part of the owner, or of the named control, that is in sight, read from the frames step 1 left; its clip is the frame it is given, so content larger than that draws nothing outside it. A layer whose content, anchor and surface are all unchanged is passed over.
3. One `refreshInputTargets` walks the page's root and then each layer's.
4. `settleAfterLayout` runs. When it reveals a view by moving a port of the page, the next pass places the layers again beside their moved controls.

The page is drawn, then each layer in the list's order. When a layer asks for `dimsPage`, as a dialog does and a menu does not, one pass before it is drawn turns the cells under it to `disabled` and removes their fills. The terminal's cursor shows only when it comes from the view that has the keys: a view in the topmost exclusive layer, or the layer's owner while the owner holds them, as an open select whose field takes typing does. The caret of any other view under that layer is not shown, nor is one that a layer is drawn over.

The list is in the order the layers opened, with toasts last. Layers opened in the same update are ordered by their owners' place in the tree, a layer inside another above it.

### Placement

One pure function, `LayerPlacement.frame`, takes the wanted size, the anchor, the surface and two options, and answers a `LayerFrame` or nothing. It follows the overlay page: below the control and level with its left edge, or with its right edge for a layer beside its owner aligned `trailing`, as a menu with `align: end` is; above first when the placement says so (a caret palette opens upward); moved left or right to fit; on the other side when only that side has more room; shorter on the roomier side; nothing when the control is out of sight. It has no graph in it, so every rule is a table test.

- **`LayerFrame`** holds the cells the layer gets and the side of the anchor it is on. The side is nil for a layer on the screen's edge or over its anchor. Fewer rows than were asked for means the head and foot stay and the body scrolls. The function does not know either, so the smallest frame is one row in total and the kind drops its own chrome.
- **Content that asks for no cells** is not drawn, and closes nothing.
- **No free row** on either side of an anchor that is in sight answers nil too, and so closes the layer as a control out of sight does (owner to weigh).
- **`coversAnchorWhenShort`** is the date page's rule: when neither side has the rows, the layer keeps its height and lies over its anchor, moved up until its last row is on the surface.
- **`alongsideOwner`** places a layer level with the part of its owner that has an `id`, as a submenu is beside its item: past the part's trailing side, else its leading side, else above or below it on the side with more room. The kind gives the three measures: the cells between the part and a layer beside it, the rows that layer starts above the part, and the cells by which a layer above or below ends short of the part's trailing edge. The side is nil beside the part.
- **`screen`** places at an edge of the surface it is given or in its middle, so a layer that keeps clear of an edge or of the dock is given the surface without those rows.
- **`avoiding`** holds cells that a layer on the bottom edge must not cover; it goes to the top edge instead.

`layer(…)` must take the two options from the kind, as `coversAnchorWhenShort` and `avoidsFocus`. Only the graph knows where focus is, so it passes the focused view's frame as `avoiding`. Focus in the layer itself, or in a layer opened inside it, moves nothing.

#### A control out of sight

**A layer whose control leaves the screen closes** (owner to weigh). When a resize or the program moves the control out of sight, hides it or removes its name, placement answers nothing and the graph sends the owner `closeEvent(.anchorHidden)`. The same goes for a layer on the screen whose opener the layout hides. A layer of a covered screen that its owner leaves open takes no focus, keys or presses until the screen is shown, so it never holds the keys of the screen above it (owner to weigh). It then starts at its default focus again, not at the view that had focus in it (owner to weigh). The person opens the menu again when the control is back.

- The event is sent in `settleAfterLayout`, after the reveal has answered that it moved nothing, so a control that the reveal can bring back does not close its layer. It is sent once until the layer is drawn again, beside `sendFocusArrival`, and the root is evaluated again as it is there (`ViewGraph.swift:2132-2138`).
- **The alternative** keeps it: the layer stays open, is not drawn, gives up its keys, and is drawn again when the control returns. It can hold only for a layer with focusable views of its own. In a menu, a select or a calendar the owner holds the keys, and a focused owner keeps them out of sight (`ViewGraph.swift:3057`), so an unseen menu would still move its cursor and choose. Giving focus back when the control returns would also break the rule that a person's scroll moves no focus (`scrolledIntoOrder`, `ViewGraph.swift:3022-3026`). Taking the alternative means both rules at once: a layer with its own focus waits, and one whose owner holds the keys closes.

**The dock.** A toast goes on the row above the dock. A dock is any view marked as one whose frame ends on the surface's last row; `Status` marks itself, and `Confirm` draws itself in one. With no dock it goes on the last row. The graph does this for a layer that asks: `clearsDock` keeps a `screen` placement off the dock, `margin` keeps rows and columns free around it, such as a toast's free row at the top, and `avoidsFocus` sends a bottom layer that would cover the focused view to the top edge, where it stays until it closes, so it moves at most once. A dock that covers the whole surface is none to stay clear of.

Tessera has no inline host, so "the terminal's visible rows inline" has nothing to measure yet. When there is one, it gives the graph the visible rows as the surface that layers are placed in **[INFERENCE]**.

### Who has the keys

| Policy      | Used by                                   | Focus                                  | Keys                                                                                                                                                                                                                                                                        | Press outside                          |
| ----------- | ----------------------------------------- | -------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------- |
| `exclusive` | menu, select, date, picker, modal overlay | Moves into the layer                   | All but Ctrl-C                                                                                                                                                                                                                                                              | Closes it and goes no further          |
| `shared`    | overlay with `modal: false`               | Moves into the layer; Tab can leave it | Normal routing; Escape closes it while it has focus                                                                                                                                                                                                                         | Goes to the page; the layer stays open |
| `companion` | overlay at a caret                        | Stays in the field                     | The layer's own keys (↑, ↓, PgUp, PgDn, Enter, Tab, Escape) come before Tab and the field, a page key only when a view in the layer takes it; all others go to it, but, while the layer's owner has the focus, any key a view in the layer declares goes to the layer first | Closes it and goes on                  |
| `passive`   | toast                                     | None                                   | None                                                                                                                                                                                                                                                                        | Goes to the page; one on it closes it  |

**Taking focus.** When a layer opens, its scope remembers the focused view and focus moves to the first of: the view in the layer that prefers default focus, the first focusable view in the layer, the owner. The last case is a menu, a select or a calendar whose rows are not focusable views of their own: the owner then receives the layer's keys, as the kinds do today. If the owner already had focus, no change is recorded.

**Giving it back.** When a layer closes, focus goes to the remembered view if it is still in the tree and can take focus, even if it is scrolled out of sight; it is then scrolled into sight. Otherwise it goes to the default focus of the scope below: the view that prefers it, else the first. The view is remembered by identity and looked up at the close, so an opener that a re-render rebuilt is still found and one that was deleted is not.

- A layer that closes in the middle of the stack passes the view it remembered up to the layer above it.
- When several close at once, only the lowest one's remembered view matters, and one change is recorded.
- A layer open in the program's first frame remembers nothing; closing it gives the page its default focus.

**A key in an exclusive layer** goes through the order every key goes through today (`ViewGraph.swift:2436-2479`), read from the layer's root instead of the page's, with two stages after it:

1. a view in the layer that captures input
2. Tab and Shift-Tab, over the layer's own focus order
3. the focused view and its parents, up to the layer's root; when the owner holds the keys, the owner alone
4. keys declared by views in the layer, then `keyBinding`s written inside it
5. Escape, which closes the layer
6. nothing: the key is reported as handled, by the layer

Stages 1 to 4 are `FocusRouter.route`. Stages 5 and 6 are in `ViewGraph.route`, which has the list of layers, and run when the router answers ignored. Stage 6 matters because the loop hands an ignored event to the program's `apply` (`Sources/TesseraRuntime/Step.swift:57`), so an ignored key would still act on the page. A paste follows the same path, and neither it nor a key release closes anything. A release goes where its key's first press went: one whose press the program got reaches the program past the layer. Because stage 4 comes before stage 5, a Cancel button that shows `esc` runs its own action. Ctrl-C passes, as it passes a capture: what the layer does not take of it goes on to the page's declared keys and `keyBinding`s, read from the page's root, and then to the program.

The program's `keyBinding`s on the page are not offered while an exclusive layer is open, `q` to quit included. A kind that captures input, such as `Confirm`, captures only within its own scope.

**A layer in an inert view** is drawn and takes no part in input, whatever its policy. It opens no scope, so focus and keys stay below it; a press on it reaches no view and closes no `companion` layer under it, and one outside it goes on as though it were closed. Its owner is not asked to close it, for want of a place either, until the view is inert no more. The walk over the input targets notes which layers these are, by climbing from each opener.

### Nested layers

A `select` inside a dialog has its owner in the dialog's layer, so its own layer comes after the dialog in the list and above it. Its anchor is measured in the dialog. Escape and a press outside act on the topmost exclusive layer only: the first closes the menu, the next the dialog. A press on the dialog is outside the menu, so it closes the menu and does nothing else.

Submenus are not nested layers. A menu and its submenus are one layer that draws several panels, so one press outside closes them all. A press in a blank corner between two panels is in the layer's frame and does nothing.

### Escape and a press outside

The graph makes the event with the layer's `closeEvent` and sends it to the owner with `receive(_:at:view:)` (`ViewGraph.swift:881`), the one way a kind changes its own state. The kind marks itself closed, so it is gone in the next frame, and tells the program. It stays closed until the program closes it and opens it again. `OwnedMenuState` already works this way; the part that says "closed by a person until the program's value changes" becomes a small type the six kinds share.

A view in a layer is not under the owner, so an event it makes would end at the layer's root. When no view up to and including that root takes it, the graph hands it to the owner with the same `receive`, and to no view around the owner, before the key is offered to another surface or closes the layer. An owner that declines it and sets `handsDownDeclinedEvents`, as a menu's ring does for the submenu beside it, has the event go on to the owner of its own layer, one layer at a time; so does the event that asks it to close the layer it owns. This is how a menu's rows, which are a view in the layer, choose and move a cursor the kind keeps: a layer stands at its owner's place in the described tree. It holds for a layer of every policy. Only the described event is handed on: the key and the mouse event go where the policy sends them, so a layer that takes the keys lets nothing it declines reach the page or `apply`. An owner in an inert view, or one that takes no focus, declares no key and asks for no pointer input, is handed nothing. The trace names the owner as the taker, at the stage `layer`.

`ViewGraph` chooses which surface a mouse event belongs to, in one private function, `pointerReach(at:isWheel:)`, that `route`, `hitPath`, `pressEvent` and `nearPress` share. `PointerRouter` knows no layers and is given a `PointerSurface`: the views under a root, those of a passive layer, one owner, or none. The surface is the topmost layer whose `frame` holds the position. The frame is used and not the root's `hitBounds`, which leave out blank cells at a dialog's edge (`ViewGraph.swift:3043-3077`), so a press on its padding would close it. A turn of the wheel goes through a `passive` layer to what is under it. When no layer holds the position, a press goes down the list:

| Layer reached          | Press                                                                                                           | Wheel                    |
| ---------------------- | --------------------------------------------------------------------------------------------------------------- | ------------------------ |
| `exclusive`            | Sends the close, calls `dropPress()` so that no drag or double click starts, and ends as handled, stage `layer` | Ends as handled, `layer` |
| `companion`            | Sends the close and goes on                                                                                     | Goes on                  |
| `shared` and `passive` | Goes on                                                                                                         | Goes on                  |
| none left              | Goes to the page                                                                                                | Goes to the page         |

- **The owner's own cells count as inside.** The press is offered to the owner alone, so pressing an open select's field closes it once instead of closing and opening it.
- **A press on a blank cell of the layer** ends as handled, stage `layer`, and closes nothing but a `passive` layer.
- **A press that goes on past a `companion` layer** is the program's too when no view takes it. The layers beside it are asked to close first, the topmost first, so the view that gets the press may already draw without them.
- **The views of a `companion` or a `passive` layer** take presses and draw hover, and a press on one moves no focus. A `passive` layer lies above those of every other policy, so a press on it is not one outside the dialog under it.
- **A held press turns off the table above,** so a drag that began in a dialog and leaves it closes nothing. The view holding the press gets its drags and its release wherever the pointer is; the surface under the pointer decides only whether the release is on that view, which is what a button acts on. A second press of the button being held means that its release was lost, and follows the table. Another button pressed meanwhile closes nothing, and the program is not handed it.
- **What follows a press made under an exclusive layer stays there.** The drags and the release go to the view that took the press. Those it does not take, and those of a press that closed the layer or that no view took, reach neither the page nor the program, though the layer has closed.

What `PointerRouter` has for layers:

```swift
/// The views a pointer event at one cell can reach.
enum PointerSurface {
  /// No view.
  case covered
  /// The view of this node alone, which owns the layer the pointer is outside of.
  case owner(RuntimeNode)
  /// The views at and below this node, the root of a layer that a press on it closes when
  /// no view under the press takes it.
  case passive(RuntimeNode)
  /// The views at and below this node.
  case views(RuntimeNode)
}

// In PointerRouter
/// The button of the press being held, or nil.
var heldButton: MouseButton? { get }
/// Lets go of the press being held and forgets it, so that the next press is no second
/// click.
func dropPress()
/// Notes a press made under a layer, so that its drags and its release are kept from the
/// program when no view takes them.
func keepPress(of button: MouseButton)
/// Whether an event follows such a press.
func followsKeptPress(_ kind: MouseEventKind) -> Bool

// In PointerRouter.Targets
/// Asks the terminal for presses while a layer is open that a press outside closes.
mutating func noteLayer()
```

### What focus has to offer

**The walk declares scopes and `adopt` settles them.** A layer's default focus is known only once the walk has seen its views, and `FocusRouter.adopt` is already where a capture's arrival and departure change focus. So nothing calls "open" or "close": the walk declares every open layer that takes focus, before it enters its root and in the list's order, and `adopt` compares what was declared with what it holds.

```swift
// In FocusRouter.Targets
/// Declares the open layer with this root, which takes focus. `holder` is its owner. The
/// views of a shared layer join the order where `anchor` stands, the control the layer
/// follows: after the last view in it, or at the end of the order when it follows none.
mutating func beginScope(
  _ root: RuntimeNode, holder: RuntimeNode, isShared: Bool, after anchor: RuntimeNode?)

// In FocusRouter
private struct Scope {
  let root: RuntimeNode
  let holder: RuntimeNode
  /// Whether focus can leave the layer for what is below it, which keeps its keys.
  var isShared: Bool
  /// The view focus goes back to.
  var returnTo: NodeIdentity?
}
private var scopes: [Scope] = []

/// Remembers which view in `region` has focus, for when the region is shown again.
func remember(in region: NodeIdentity)
/// Asks the next `adopt` to focus the remembered view of `region`, else its default focus.
func restore(in region: NodeIdentity, cause: FocusChange.Cause)
```

- **What `adopt` does.** Closes come first, from the lowest up, each passing on the view it remembered. Then opens: a new scope remembers the view still being passed on, one that no open layer above the closed one took, else the view that has focus now. Then one change of focus, with the cause `layerClosed` or `layerOpened`. This one rule covers a layer closed and another opened in the same pass, a layer closed in the middle, and several closed at once.
- **Scopes are compared by their root node** with `===`. The node is held, not its `ObjectIdentifier`, because a freed node's address can be used again by the layer that opens in the same update. Their identities would not do either: a layer built again in one update has the identity of the one it replaces, and must take focus as a new layer.
- **Views under the topmost exclusive layer** are walked with the reach `covered`, so they are in no focus order or capture and keep their hit bounds. Of the pointer they still ask for one thing, `hover`, so where the pointer is stays known until the layer closes. Views in a `companion` or a `passive` layer are walked with the reach `pointer`: they ask for presses, the wheel and hover on their own cells and are in no focus order.
- **Default focus is each surface's own.** `Targets` holds a set of candidates for the page and one for each scope. A layer that opens gives focus to its own default. Focus that is lost goes to the default of the surface it was on, so a view removed from a `shared` layer leaves focus in it.
- **An owner that holds the keys keeps focus** though it is not in the layer's order. Without that rule `adopt` would move focus away as `removed` (`ViewGraph.swift:2691-2723`).
- **A view to go back to may be scrolled out of sight.** `collectUnseen` keeps the focused view (`ViewGraph.swift:3057`), and also keeps each view that a scope remembers; else a close could not tell it from one that is gone. It keeps the view remembered in a region being restored for the same reason.
- **Tab leaves a `shared` layer** because its views are in one order with those below it, after the control it follows, or last for a layer on the screen's edge. When no view in it takes focus, its owner has the keys, and Tab and Shift-Tab go on from the layer's place in that order. When a layer closes while focus is elsewhere, focus stays where it is; so does focus in a `shared` layer that is still open when an exclusive layer under it closes.
- **`remember` under a layer** takes the view in the region that a layer gives focus back to, since the focused view is then in the layer. **`restore` under a layer** waits until no layer covers the region. A region with no view that can take focus leaves focus to the rules for a view that is gone.

**What routing reads.** `route`, `keyOffers` and `keyDeclarations` are given a `KeyReach`, which `ViewGraph` makes from its list of layers. It names the surfaces in the order they are asked: the `companion` layers above the surface with focus, topmost first, the root of the surface with focus, then the page or topmost exclusive layer and the `shared` layers above it. The rest is:

- **`chainEnd: RuntimeNode?`**, which `FocusRouter` works out from its scopes, is the last view the focus chain offers a key to. When the owner of an exclusive layer holds the keys it is the owner, so the page's views above it are not asked. The owner is not under the layer's root, so `keyDeclarations` puts its keys before those of the layer.
- **A `shared` layer's Escape** is sent by the graph as that of an exclusive one is, after every view in the layer has been offered the key and before the page's views are. A Cancel button in the overlay that shows `esc` so comes first, and no overlay has to declare the key (owner to weigh).
- **A `companion` layer's keys** are offered in a stage of their own, `DispatchStage.companion`, before Tab moves focus: first to the view in the layer that would have focus and those that hold it, or to the owner when none takes focus, then to the views that declare the key; Escape last closes the layer. A key it does not take goes on to the `companion` layer under it, Escape excepted, and then to Tab and the field.

`FocusChange.Cause` (`Focus.swift:15-32`) gains `layerOpened`, `layerClosed`, `screenShown` and `screenReturned`. `DispatchStage` (`Focus.swift:54-83`) gains `layer`, for a key or press that a layer closed on or swallowed.

### Hover

What is hovered is what a press at the pointer would reach, so hover has no rule of its own for layers:

1. The hovered view is found only through the function that finds the hit chain for a press, on the `PointerSurface` that `ViewGraph` chooses for the position. After a layout it is found again in `adopt(_:surface:)`, never from a stored root. So a layer that opens under a pointer that does not move takes the hover, and closing it gives the hover to what is then under the pointer.
2. A covered page gives an empty chain, so nothing on it is hovered. The owner of the open layer is the exception, on its own cells, since a press there goes to it.
3. The cells of an inert layer hover nothing, neither in the layer nor under it. Those of a `companion` or a `passive` layer hover their own views, over an exclusive layer too.
4. A press outside a layer reaches no view, but says where the pointer is (`follow(_:)`).

The content of a layer is not told what is hovered in its owner. `PointerRouter.forget(_:)` clears the hovered view when its node is destroyed, and the views whose drawing changes are handed to the graph as focus hands its own.

### What the harness shows

- **Projection.** The nodes are listed in draw order: the page, then each layer. This order is needed because the text of a screen is read from the last leaf that covers a cell (`Sources/TesseraHarness/Projection/Projection.swift`, `ScreenText`). A node in a layer has a `layer` number. A new `layers` list gives each layer's owner, policy, frame or "not drawn", whether a covered screen holds it, who holds its keys, and the view focus goes back to. That view is `FocusRouter`'s to answer; the rest is in the list of layers. The version goes from 5 to 6 (`Projection.swift:336`).
- **`tessera hit`.** The reading says which layer a cell belongs to, what a press there does ("closes `select`, reaches nothing") and, under it, the views of the page that it covers. A press outside is the case people will ask it about, so it must not report the page's button as reached (`Sources/TesseraHarness/Scenarios/HitReading.swift:8-45`). A press on a `passive` layer that no view takes reads as closing it. A press beside a `companion` layer names what it reaches and, apart from that, the layers it closes on the way (`closesBeside`).
- **`siblings-disjoint`** (`Checks.swift:91`, `:661-693`) compares only nodes in the same layer. A layer over the page is not an overlap; two views that overlap inside a dialog are.
- **`frame-inside-clip`** uses the surface as a layer's outer clip.
- **`exactly-one-focus`, `focused-visible`, `tab-cycle-terminates`, `legend-keys-handled`, `presses-have-keys`** judge the scope that has the keys. A press on the covered page needs no key, because it only closes the layer. When the owner holds a layer's keys and takes no focus itself, as a menu's trigger, "no focused view" is correct.
- **A new rule, `layer-has-way-out`:** while an exclusive layer is open, Escape is declared in it, by the layer or by a button. The rule fails on a dialog nobody can leave by key.
- **A second rule, `layer-anchor-resolves`,** reports a name a layer opens beside that no view has, or that more than one in sight has. It is a warning, since the named view may leave in the step that closes the layer (owner to weigh). The same line ends a tree, and a dump has it under `layerAnchorProblems`, for the step the layer was laid out in.
- **The legend** lists the keys of the topmost exclusive layer, those of an owner that holds its keys included, and none of the page's. `ViewGraph` adds "close" on Escape at priority 3, the menubar's own (`MenuBar.swift:82-84`), unless a view in the layer declares Escape. With a `companion` layer open it lists the layer's keys and then the field's. A `shared` layer's keys and its "close" come before the page's while it has focus.
- **Traces** record the focus change with its cause, the `layer` stage, and the layer's own measurements and placements in the step's cost.

### Cost with no layer open

- **Two `Bool`s per node,** stored when the node is made, say whether its view can open a layer and whether it is a dock or has a name to open beside, as `holdsScrollPort` does for ports (`RuntimeNode.swift`). Without them every reconcile would need a cast. The graph lists the nodes with the second, so placing a layer walks no tree.
- **Tests of an empty list:** in `layoutIsPending`, `destroy`, the walk, drawing and `route` for the layers, and in `adopt` for the scopes.
- **One node** for the modifier in a kind that can open a layer, open or not. The kinds that open menus today gain it in step L5, so their node counts move there and nowhere else.

Traces of scenarios without such a kind stay byte for byte the same, and so do their counts of bodies, measurements, placements and renders. The scenario corpus checks it.

## Public API beside the six kinds

Two modifiers are needed, both behind `@_spi(Kinds)` with the kinds.

```swift
extension View {
  /// Names this view, so that an overlay can open beside it: `.node(name)` and `.caret(name)`.
  @_spi(Kinds) public func overlayAnchor(_ name: String) -> some View

  /// Marks this view as the window's dock: a toast stays above it.
  @_spi(Kinds) public func dock() -> some View
}
```

- **`overlayAnchor`** is needed because `OverlayAnchor` already has `.node(String, side:)` and `.caret(String)` (`Sources/TesseraWidgets/Chrome/ChromeValues.swift:4-14`) and no view can be given a name for them to find. The strings are node ids of a TSP surface; the Tern host translates the name into the id it gives the node. A name nobody has closes the overlay, as a control out of sight does, and the harness's diagnostics say so. When two views in sight have the same name the first is used, with a diagnostic. A view with no caret in it gives `.caret` no place, so the overlay closes; finding the caret draws the named view once per placement.
- **`dock`** is needed for a page that keeps its own buttons at the bottom, where the toast must not cover Save. `Status`, and with it `Confirm`, needs no mark.

```swift
Row { Button("Region") { self.choosing = true }.overlayAnchor("region") }
if choosing {
  Overlay("Pick a region", anchor: .node("region", side: .below)) { regions }
}
```

Everything else belongs to a kind and is made with it: `Overlay` has no closure for being closed (`Sources/TesseraWidgets/Chrome/Overlay.swift:8`) and needs one, and `Select`, `Menu` and `DatePicker` need theirs for `open`. No public type for layers is needed, and a program cannot make a layer of its own; an `Overlay` holds any content (owner to weigh). Making `layer(…)` public later breaks nothing.

A toast's time (`ttl`) needs a clock that wakes the loop. There is none in the graph or the loop. Until there is one, a toast stays until it is pressed or the program takes it away.

## The screen stack

### What every shape has in common

- **The program holds the state.** The view reads it and, on the way back, writes it. It keeps none of its own but the focus each screen had.
- **Screens under the top one stay mounted and hidden,** so their cursor, scroll and focus are there on return. A screen that is popped is removed with its state. Screens are matched by depth and value, so changing the top element makes a new screen and leaves those below alone.
- **Focus.** Pushing remembers the focus of the screen that is covered and gives the new one its default focus. A push takes focus from a view outside the stack too (owner to weigh). If nothing on the new screen can take focus yet, a view outside the stack takes it (owner to weigh); with none, nothing has focus until something is scrolled into sight, which the dashboard's 40x14 card relies on. Going back focuses the view that last had focus on that screen, which is the control that opened the next one; if it is gone, the screen's default. Replacing the whole path does the same once, for the screen now on top.
- **Way back.** Escape is declared as "back" at priority 4.5 while a covered screen exists, so it comes after a view on the screen that declares Escape, or a `keyBinding` around the focused view, and shows in the legend. It beats an Escape `keyBinding` on a view without focus (owner to weigh). An open layer or menu closes first. The stack draws no title bar and no Back button; a screen puts a `Button("Back", icon: .back)` where it has room, as the dashboard does in its card's head.
- **No scope.** Hidden views take no events, so the screens need no trap; menus, docks and program keys around the stack keep working.
- **No `dismiss`** (owner to weigh). It would need an environment wrapper that views can read, which is a feature of its own. The screen's Back button calls the program, which removes the last element.

### A. A stack with a path

```swift
public struct NavigationStack<Element: Hashable, Root: View, Destination: View>: View {
  public init(
    path: Binding<[Element]>,
    @ViewBuilder root: () -> Root,
    @ViewBuilder destination: @escaping (Element) -> Destination
  )
  public var body: some View { get }
}
```

The dashboard's phone pages:

```swift
enum DashboardScreen: Hashable { case card }

var cardPath: Binding<[DashboardScreen]> {
  Binding(
    get: { self.isCompact && self.cardScreens.contains(self.tab) ? [.card] : [] },
    set: { $0.isEmpty ? self.back() : self.showCard() })
}

var deploysView: some View {
  NavigationStack(path: cardPath) {
    deployTable
  } destination: { _ in
    self.deployCard
  }
}

var podsView: some View {
  NavigationStack(path: cardPath) {
    podTree
  } destination: { _ in
    self.podCard
  }
}
```

**For:** any depth; the whole navigation is one value a program can save, test and set, such as "open the deploy of this event"; it reads as SwiftUI's does. **Against:** the destination is a closure of the stack where SwiftUI registers it with `navigationDestination(for:)`; a program with several kinds of screen writes one enum and a `switch`; showing two views side by side is the program's own layout.

The path's element is `.card` and not the deploy's version: the table's cursor changes the deploy while the wide page shows both, and a new element would build a new card for each row and lose its state.

### B. A main view and a detail

```swift
public enum NavigationSplitViewColumn: Hashable, Sendable { case sidebar, detail }

public struct NavigationSplitView<Sidebar: View, Detail: View>: View {
  public init(
    preferredCompactColumn: Binding<NavigationSplitViewColumn>,
    detailWidth: Int?,
    @ViewBuilder sidebar: () -> Sidebar,
    @ViewBuilder detail: () -> Detail
  )
  public var body: some View { get }
}
```

```swift
var compactColumn: Binding<NavigationSplitViewColumn> {
  Binding(
    get: { self.cardScreens.contains(self.tab) ? .detail : .sidebar },
    set: { $0 == .detail ? self.showCard() : self.back() })
}

var deploysView: some View {
  NavigationSplitView(preferredCompactColumn: compactColumn, detailWidth: cardWidth) {
    deployTable
  } detail: {
    deployCard
  }
}

var podsView: some View {
  NavigationSplitView(preferredCompactColumn: compactColumn, detailWidth: cardWidth) {
    podTree
  } detail: {
    podCard
  }
}
```

**For:** it describes the dashboard exactly, side by side when wide and one at a time when narrow, and the binding needs no case for the wide page. **Against:** two screens and no more, so a settings page inside a settings page needs something else; it is not a stack the program holds. In SwiftUI the sidebar is the narrow column and the detail takes the rest, and here it is the other way round.

### C. A modifier on the view that is covered

```swift
extension View {
  public func navigationDestination<Destination: View>(
    isPresented: Binding<Bool>,
    besideWidth: Int? = nil,
    @ViewBuilder destination: () -> Destination
  ) -> some View
}
```

```swift
var showsCard: Binding<Bool> {
  Binding(
    get: { !self.isCompact || self.cardScreens.contains(self.tab) },
    set: { $0 ? self.showCard() : self.back() })
}

var deploysView: some View {
  deployTable
    .navigationDestination(isPresented: showsCard, besideWidth: cardWidth) { deployCard }
}

var podsView: some View {
  podTree
    .navigationDestination(isPresented: showsCard, besideWidth: cardWidth) { podCard }
}
```

**For:** the shortest; no path and no element type; the name and the first argument are SwiftUI's. **Against:** a deeper stack is one Boolean per level, spread over the views, and "go to this screen" sets several in step. In SwiftUI the modifier works only inside a `NavigationStack`; here it would stand alone, and Apple's page advises binding a path in general.

### D. A path that includes the first screen

```swift
public struct ScreenStack<Screen: Hashable, Content: View>: View {
  public init(
    _ screens: Binding<[Screen]>,
    @ViewBuilder content: @escaping (Screen) -> Content
  )
  public var body: some View { get }
}
```

```swift
enum DeployScreen: Hashable { case table, card }

ScreenStack(screenPath) { screen in
  switch screen {
  case .table: self.deployTable
  case .card: self.deployCard
  }
}
```

The dashboard writes this once for each tab, with a binding that gives `[.table]` or `[.table, .card]`, and needs the same modifier as A for the wide page.

**For:** one enum names every screen and one closure draws them; the name promises nothing of SwiftUI's. **Against:** an empty array has nothing to show, so the first screen can be removed by mistake; SwiftUI's root cannot.

### Recommendation

**A.** It is the only shape that is a stack the program holds, cannot be emptied, and grows from the dashboard's two screens to a settings form with pages inside pages. B can be added later as its own view if a second program wants two columns. The public names are the owner's, in the last section.

The wide page is not the stack's to lay out. The dashboard keeps a stack around the table or tree at every width, leaves the path empty on the wide page, and draws the card beside it. The table keeps its cursor, scroll and focus through a resize. The card is another view on each side of the breakpoint: the program holds its scroll offset and chosen check, so those stay, but focus in the card does not, and goes back to the table when the page widens.

## Order of work

Each step is one commit series that passes its own checks. The layer's steps need slice 3.0a, which gives focus and the pointer types of their own. Files marked "new" do not exist yet. In the lists, `Core/`, `Widgets/` and `Harness/` stand for `Sources/TesseraCore/`, `Sources/TesseraWidgets/` and `Sources/TesseraHarness/`. "The corpus" is `ScenarioCorpusTests` in `Examples/Tests/DemoSupportTests/`.

### The layer (slice 3.3)

**L1. Placement.**

- Files: `Core/Runtime/LayerPlacement.swift` (new), `Tests/TesseraCoreTests/LayerPlacementTests.swift` (new).
- Delivers: `LayerSide`, `LayerEdge`, `LayerPlacement`, `LayerFrame`, and the pure function from wanted size, anchor, surface and placement to a frame, or nothing.
- Check: `swift test --filter LayerPlacementTests`, a table of below, moved left, above, shorter, one row, out of sight, each edge, and a surface smaller than the layer.

**L2. Scopes, seen through a graph.** Scopes exist only through a walk, so this step brings the smallest layer that a walk can meet: a bare view in the list, exclusive, laid out over the whole surface.

- Files: `Core/Runtime/FocusRouter.swift`, `Core/Runtime/ViewGraph.swift`, `Core/Runtime/RuntimeNode.swift`, `Core/Input/Focus.swift`, `Core/Views/Layer.swift` (new: the modifier), `Harness/Trace/Trace.swift` (the names of the two causes), `Tests/TesseraRuntimeTests/LayerFocusTests.swift` (new), `Tests/TesseraCoreTests/FocusRegionTests.swift` (new: `remember` and `restore`, which no view calls yet).
- Delivers: the list of layers and the root without a parent, built and destroyed with its owner and laid out in the page's pass loop, also when only a layer changed or the surface was resized (`layoutIsPending`); layers brought up to date after a change of focus in them, and after their owners; `Targets.beginScope`, `Scope`, the comparison in `adopt`, `chainEnd`, `remember` and `restore`; the causes `layerOpened` and `layerClosed`.
- Check: `swift test --filter LayerFocusTests`: opener gone, opener scrolled away, a middle layer closed, several closed at once, one closed and another opened in the same update, open in the first frame, an owner that holds the keys, a layer built again with the same identity, a move of focus in a layer whose owner did not change. Then `swift test --filter FocusRegionTests`.

**L3. The exclusive layer.**

- Files: `Core/Runtime/ViewGraph.swift`, `Core/Runtime/PointerRouter.swift`, `Core/Views/Layer.swift`, `Core/Input/Focus.swift`, `Tests/TesseraRuntimeTests/LayerTests.swift` (new).
- Delivers: the layers in every walk of the table above that does not have them yet; a close that marks the owner for drawing; L1's placement in the pass loop; drawing, with the page in `disabled`; `closeEvent` for Escape, a press outside and a hidden control; the choice of surface for the pointer; the stage `layer`.
- Check: `swift test --filter LayerTests`: no key reaches the page or `apply`; a press outside closes and does not reach the page; a press on a dialog's blank cell does not close it; a button in a dialog acts on its release; Tab in a layer draws the new focus when the owner did not change; a layer in a layer; a resize places a layer again; typing in a layer measures no view of the page; a control that goes out of sight sends one close. The corpus passes with equal traces and counts.

**L4. The harness.**

- Files: `Harness/Projection/Projection.swift`, `Harness/Projection/Checks.swift`, `Harness/Scenarios/HitReading.swift`, `Harness/HeadlessHost.swift`, and their tests in `Tests/TesseraHarnessTests/` (`ProjectionTests`, `ChecksTests`, `PointerToolsTests`).
- Delivers: projection 6, `hit` with layers, the checks per scope, `layer-has-way-out`, layers in traces.
- Check: `swift test --filter TesseraHarnessTests.ChecksTests`: two views that overlap inside a layer still fail, a layer over the page does not, and the new rule fails on a layer with no Escape.

**L5. The menus that kinds open today.**

- Files: `Widgets/Lists/MenuBar.swift`, `Nav.swift`, `NavMore.swift`, `Breadcrumb.swift`, `Tabs.swift`, their `…Drawing.swift` files and `OwnedMenu.swift`; `Examples/Sources/DemoSupport/DashboardPages.swift`; the tests in `Tests/TesseraWidgetsTests/Lists/`.
- Delivers: each open menu in a layer beside its title; the dashboard without its `ZStack`. `Confirm` still asks for `outsidePresses` (`Widgets/Chrome/Confirm.swift:201`), so the option stays, with `Confirm` its only user.
- Check: `swift test --filter MenuBarTests`, with a new test that an open menu in a `VStack` pushes nothing down. Then the corpus passes with no golden grid changed.

**L6. The other policies.**

- Files: `Core/Runtime/FocusRouter.swift`, `Core/Runtime/ViewGraph.swift`, `Core/Views/Layer.swift`, `Core/Views/LayerAnchors.swift` (new: `overlayAnchor` and `dock`), `Widgets/Chrome/Status.swift`, the harness's projection, checks and `hit`, `Tests/TesseraRuntimeTests/LayerPolicyTests.swift` (new).
- Delivers: `shared` and `companion`, each asked for keys by its place in `KeyReach`, `passive`, and the two modifiers.
- Check: `swift test --filter 'LayerPolicyTests|LayerToolsTests|StatusTests'`: one test per row of the policy table; a toast above a marked dock, above `Status`, with no dock, and with focus under it.

L5 comes before the six kinds because the menubar has goldens already, so a mistake in the layer shows as a changed grid (owner to weigh). Leaving the menus as they are is less work now and keeps two ways to open a menu, with no nesting between them. A docked menubar opens upward, which L1's `above` covers.

The six kinds then use it in slice 3.4: `select` and `menu` first (`besideOwner`), then `overlay` and `picker`, then `date`, whose field and calendar need both, and `toast` last. Each brings a scenario for open, choose, Escape, a press outside, and focus returned; `overlay` brings the select inside a dialog.

### The stack (slice 3.3a)

**S1. The view.**

- Files: `Widgets/Layout/NavigationStack.swift` (new), `Tests/TesseraWidgetsTests/Layout/NavigationStackTests.swift` (new).
- Delivers: path, root and destination; covered screens mounted and hidden; Escape as "back".
- Check: `swift test --filter NavigationStackTests`: push, pop, replace the path, two equal elements at different depths; an empty path has no back; the legend lists "back" only while it works.

**S2. Focus for a screen.**

- Files: `Core/Runtime/FocusRouter.swift`, `Core/Runtime/ViewGraph.swift`, `Core/Input/Focus.swift`, `Widgets/Layout/NavigationStack.swift`, `Tests/TesseraWidgetsTests/Layout/NavigationStackFocusTests.swift` (new).
- Delivers: `remember` when a screen is covered and `restore` when one is shown or returned to, with the causes `screenShown` and `screenReturned`.
- Check: `swift test --filter NavigationStackFocusTests`: focus returns to the control that opened the screen; opener gone; a screen with nothing focusable in sight. Once L3 is in: Escape closes a layer open on a screen before it goes back.

**S3. The dashboard on the stack.**

- Files: `Examples/Sources/DemoSupport/DashboardPages.swift` and `DashboardDemo.swift`.
- Delivers: the dashboard's pages on the stack, with the card beside the table laid out by the demo.
- Check: `mise run dev:run Examples/Scenarios/dashboard-phone-deploys.scn`, which holds the resize from 40x20 to 80x16. Then every other `dashboard-*` scenario.

S1 and S3 do not need a layer. S2 needs only L2, so the stack can be built beside L3 to L6.

## Not verified

- Only the exclusive layer's focus and keys (step L2) were run in a graph, on a Mac and not on Linux or Windows. The public shapes and the two modifiers were compiled as stubs with Swift 6.3.3. The additions to `PointerRouter`, and those the later steps make to `FocusRouter` and `ViewGraph`, were not compiled.
- That traces without a layer stay equal is an expectation with a check in the steps above.
- How the Tern host fills the `layer` and `dock` regions, and turns an anchor's name into a node id, was not designed.
- What the `disabled` pass over a large page costs while a modal layer is open was not measured.

## Questions for the owner

In the examples `path`, `screens`, `column`, `showsPage` and `isChoosing` are `Binding`s to state the program holds. Every option was compiled as a stub.

### 1. What is the screen stack called, and what does a program write?

**(a) `NavigationStack` with a path.** Recommended.

```swift
NavigationStack(path: path) {
  settingsList
} destination: { page in
  self.settingsPage(page)
}
```

For: SwiftUI's name, and its path, root and way back behave the same; the first screen cannot be removed. Against: SwiftUI's has a title bar with a Back button and takes its destinations from `navigationDestination(for:)`; this one has neither, so code copied from SwiftUI needs a change.

**(b) `ScreenStack` with a path.** The same view as (a) under Tessera's own name.

```swift
ScreenStack(path: path) {
  settingsList
} destination: { page in
  self.settingsPage(page)
}
```

For: nobody expects a title bar or `navigationDestination`. Against: one more name to learn for something SwiftUI has a word for.

**(c) `ScreenStack` with every screen in one array,** the first one included.

```swift
ScreenStack(screens) { screen in
  switch screen {
  case .list: self.settingsList
  case .page(let page): self.settingsPage(page)
  }
}
```

For: one enum lists every screen of the program. Against: an empty array shows nothing, so a mistake in the program leaves a blank page.

**(d) `navigationDestination(isPresented:)`,** a modifier with a Boolean for each screen.

```swift
settingsList
  .navigationDestination(isPresented: showsPage) {
    settingsPage
  }
```

For: the shortest for one screen over another; SwiftUI's name. Against: pages inside pages need a Boolean each, and jumping straight to one sets several.

My pick is **(a)**.

### 2. How does a program show the card beside the table on a wide window?

The program lays it out itself (the owner's decision): the stack stays around the table at every width, and the wide page draws the card beside it.

```swift
Row(alignment: .stretch, spacing: .sm) {
  NavigationStack(path: isCompact ? cardPath : .constant([])) {
    deployTable
  } destination: { _ in
    self.deployCard
  }
  .grow()
  if !isCompact { deployCard.frame(width: 40) }
}
```

For: no extra API, and the table keeps its cursor, scroll and focus through a resize. Against: the card is built again at the breakpoint, so focus in it is lost, and nothing lets a program give focus back to it.

### 3. What are the two small modifiers called?

One names a control so that an overlay can open beside it. The other marks the rows at the bottom that a toast must not cover.

**(a) `overlayAnchor(_:)` and `dock()`.** Recommended.

```swift
Button("Region") { self.choosing = true }.overlayAnchor("region")
Overlay("Pick a region", anchor: .node("region")) { regions }

Row { Button("Save") { self.save() } }.dock()
```

For: they match words the kinds already use, `OverlayAnchor` and the dock of the design pages. Against: the name is a string, so a typing mistake shows only when the program runs.

**(b) `popover` on the control, in place of a name.**

```swift
Button("Region") { self.choosing = true }
  .popover(isPresented: isChoosing) {
    regions
  }
Row { Button("Save") { self.save() } }.dock()
```

For: SwiftUI's name and shape, and no string to mistype. Against: a second way to write an `Overlay`, which would also have to take its title, size and footer; an overlay at a caret still needs a name for the field.

**(c) `id(_:)`, one name for every purpose.**

```swift
Button("Region") { self.choosing = true }.id("region")
Overlay("Pick a region", anchor: .node("region")) { regions }

Row { Button("Save") { self.save() } }.dock()
```

For: short, and closest to a node id on Tern. Against: in SwiftUI `id` also gives a view new state when the value changes; this one would not.

My pick is **(a)**.
