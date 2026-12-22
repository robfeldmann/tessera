---
type: research
observed: 2026-12-21
status: resolved
description: How a layer above the page and a screen stack work in Tessera; where a layer lives, how focus is taken and given back, what the harness shows, the stack's public surface in four compiled shapes, and the order to build both.
---

# A layer above the page, and a screen stack

## Question

The settings form needs two things that share how focus is taken and given back. A **layer** is drawn after the page, for `overlay`, `picker`, `menu`, `select`, `date` and `toast`: it takes focus while it is open and gives it back when it closes, and a press reaches it first. A **screen stack** shows one screen at a time from a stack the program holds, with a way back and no animation. How does each work inside, what does each need in public, and in which order are they built?

File and line references are to commit `a912057c`. `ViewGraph.swift`, `Focus.swift` and `Checks.swift` stand for `Sources/TesseraCore/Runtime/ViewGraph.swift`, `Sources/TesseraCore/Input/Focus.swift` and `Sources/TesseraHarness/Projection/Checks.swift`. The rules a person meets are those of "The layer rule", "Placement" and "Over the page" on the [overlay page](../design/kinds/overlay.md), read on `kind-layer/m3` at `d12fc7d0`; this record says how to build them and departs from none. A claim nobody checked is marked **[INFERENCE]**. A decision where a real alternative existed is marked **(owner to weigh)**.

## Conclusion

- **A layer is a second root, not a child.** The graph keeps a list of open layers beside its page. Each has its own root node, whose parent is the view that opened it, and no walk of the page ever meets it. With no layer open the page is measured, placed and drawn exactly as it is today.
- **Focus gets scopes.** The page is one scope and each open layer that takes focus is another on top. A scope remembers which view to give focus back to. The screen stack uses the same "remember and give back" operation for its screens, without a scope.
- **The six kinds need two public modifiers beside themselves:** a name for a control, so an overlay can open beside it, and a mark for the dock, so a toast stays above it.
- **The stack is a view that takes the path as a `Binding`,** with SwiftUI's name `NavigationStack`, a root, and a closure from a path element to its screen. A modifier shows the top screen beside the one under it, which is what the dashboard's wide page needs.
- **Build order:** focus scopes, then the layer with the menubar's menus as its first user, then the harness, then the two modifiers and the remaining policies, then the stack and the dashboard on it.

## Findings

### Menus open inside the page's own tree today

`OwnedMenu.swift` in `Sources/TesseraWidgets/Lists/` holds the state of a menu a kind opens by itself: which one is open, the row under the cursor, and the program's last `open`, so that a person's close holds until the program gives another value (`OwnedMenu.swift:103-120`). `Menubar`, `Nav`, `Breadcrumb`, `Tabs` and the strips' `More` item use it. That state model is right and stays. The way the menu reaches the screen has these limits:

- **The program must arrange the overlap.** The menu is part of the kind's own drawing, so the kind has to be last in a `ZStack` over the content (`Menubar.swift:9-12`; the dashboard does it at `DashboardPages.swift:11-16`). In a `VStack` an open menu pushes the page down.
- **It is cut by its parents.** A node's clip is its frame inside its parent's clip (`ViewGraph.swift:1149-1158`). A `select` in a scrolling card would lose the rows that pass the card's edge.
- **It has no nesting.** While a view captures input, the last capturing view in document order gets every key (`ViewGraph.swift:2888`, `:2416-2447`). A dialog around a `select` cannot capture and still let the `select` have its keys, and nothing says which was opened last.
- **It does not take focus.** The focused view keeps focus and is only kept from drawing it; `focusArrival` tells it when the capture ends (`ViewGraph.swift:2660-2688`). That is enough for a menu without focusable rows and not for a dialog with fields.
- **Presses outside are asked for, not owned.** A kind adds `.outsidePresses` while open (`Menubar.swift:108-111`), and a press is offered to such views before the view it lands on (`ViewGraph.swift:3425`, `:3544`). Each kind has to do this correctly by itself.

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

Tessera's kinds follow Tern's inventory instead of `sheet` and `popover`: an `Overlay` is presented by being in the tree, and `Menu`, `Select` and `DateView` have an `open` value. That stays.

## The layer: internals

### Where it lives

A kind that opens a layer builds its body from one package-level modifier in `TesseraCore`. All the signatures in this record were compiled as stubs.

```swift
package enum LayerPolicy: Hashable, Sendable { case exclusive, shared, companion, passive }
package enum LayerSide: Hashable, Sendable { case below, above }
package enum LayerEdge: Hashable, Sendable { case center, top, bottom, leading, trailing }
package enum LayerPlacement: Hashable, Sendable {
  case besideOwner(LayerSide)
  case beside(anchor: String, LayerSide)
  case atCaret(anchor: String)
  case screen(LayerEdge)
}
package enum LayerCloseReason: Hashable, Sendable { case escape, outsidePress }

extension View {
  package func layer<Content: View>(
    isOpen: Bool,
    policy: LayerPolicy,
    placement: LayerPlacement,
    onClose: @escaping (LayerCloseReason) -> Void,
    @ViewBuilder content: () -> Content
  ) -> some View
}
```

The view that carries the modifier is the layer's **owner**. While `isOpen` is true the graph builds `content` as a node whose `parent` is the owner but which is not among the owner's `children`, and adds a record to its list of open layers: owner, root, policy, placement, and the view to give focus back to.

- **Parent, so it belongs to the owner.** Environment, style roles, identity and state follow from the owner, and the layer goes when the owner goes.
- **Not a child, so the page does not know it.** Measuring, placing, drawing, hit testing, the focus order and key collection all go through `children`; none of them meets a layer, and none needs a test for one.
- **A layer with no control of its own takes no room.** `Overlay`, `Picker` and `Toast` are an empty view list in the page. An empty list gives its container no subview (`ViewGraph.swift:1424-1445`), so no stack puts spacing around it.
- **Layout pending inside a layer stops at its root.** Typing in a dialog's field does not measure the page.

A few walks must visit the layers as well as the page: destroying a subtree, finding a node by identity, evaluating changed state, terminal requirements, diagnostics, and the described tree (`ViewGraph.swift:1064`, `:1652`, `:1713`, `:547`). In the described tree a layer stays where its owner is, because Tern draws these kinds itself: `menu`, `select` and `date` keep their `open` prop on the node, and a toast's node stands in its place. An overlay and a picker belong to a TSP surface's `layer` region, which `SurfaceWalk` does not fill (`Sources/TesseraTern/SurfaceWalk.swift:42-75`); that is work for the Tern host and is not needed for cells.

Two other places were considered (owner to weigh). **A host view at the root** that layers move into would need content to travel up the tree, which Tessera has no way to do, and would put the layer's state far from its owner. **A child of the owner that the walks draw late** needs a condition in every walk and is still measured by the page's stacks.

### Layout and draw order

1. The page is laid out as today, including the passes that settle focus and scrolling (`ViewGraph.swift:339`).
2. Each layer is laid out in opening order against the whole surface: its anchor is the part of the owner, or of the named control, that is in sight, and its clip is the surface. A layer whose content, anchor and surface are all unchanged is not measured again.
3. The page is drawn, then each layer in opening order, and toasts last. When a layer is modal, one pass before it is drawn turns the cells under it to `disabled` and removes their fills.

The frame's cursor comes only from the scope that has the keys, so a caret on a covered page is not shown.

Layers opened in the same update are ordered by their owners' place in the tree, a layer inside another above it.

### Placement

One pure function in `TesseraCore` takes the anchor, the wanted size, the surface and the placement, and answers a frame and a side, or nothing. It follows the overlay page: below the control and level with its left edge; moved left to fit; above when there is more room above; shorter on the roomier side; not drawn when the control is out of sight. It has no graph in it, so every rule is a table test. Layers beside the screen's edge use the edge cases of `LayerEdge`.

**A layer that cannot be drawn gives up its keys** (owner to weigh). When a resize or the program moves its control out of sight, or hides it, or makes it inert, the layer stays open, its scope is suspended, and focus goes back as if it had closed; when the control returns, so does the layer's focus. The alternative keeps the keys in a layer nobody can see, where every key but Escape would seem dead.

**The dock.** A toast goes on the row above the dock. A dock is any view marked as one whose frame ends on the surface's last row; `Status` and `Confirm` mark themselves. With no dock it goes on the last row. If the focused view is under that place, it goes to the second row.

Tessera has no inline host, so "the terminal's visible rows inline" has nothing to measure yet. When there is one, it gives the graph the visible rows as the surface that layers are placed in **[INFERENCE]**.

### Who has the keys

| Policy      | Used by                                   | Focus                                  | Keys                                                                                              | Press outside                          |
| ----------- | ----------------------------------------- | -------------------------------------- | ------------------------------------------------------------------------------------------------- | -------------------------------------- |
| `exclusive` | menu, select, date, picker, modal overlay | Moves into the layer                   | All but Ctrl-C                                                                                    | Closes it and goes no further          |
| `shared`    | overlay with `modal: false`               | Moves into the layer; Tab can leave it | Normal routing; Escape closes it while it has focus                                               | Goes to the page; the layer stays open |
| `companion` | overlay at a caret                        | Stays in the field                     | The layer's own keys (↑, ↓, Enter, Tab, Escape) come before the field; all others go to the field | Closes it and goes on                  |
| `passive`   | toast                                     | None                                   | None                                                                                              | Goes to the page; one on it closes it  |

**Taking focus.** When a layer opens, the graph remembers the focused view and moves focus to the first of: the view in the layer that prefers default focus, the first focusable view in the layer, the owner. The last case is a menu, a select or a calendar whose rows are not focusable views of their own: the owner then receives the layer's keys, as the kinds do today. If the owner already had focus, no change is recorded.

**Giving it back.** When a layer closes, focus goes to the remembered view if it is still in the tree and can take focus, even if it is scrolled out of sight; it is then scrolled into sight. Otherwise it goes to the default focus of the scope below: the view that prefers it, else the first. The view is remembered by identity and looked up at the close, so an opener that a re-render rebuilt is still found and one that was deleted is not.

- A layer that closes in the middle of the stack passes the view it remembered up to the layer above it.
- When several close at once, only the lowest one's remembered view matters, and one change is recorded.
- A layer open in the program's first frame remembers nothing; closing it gives the page its default focus.

**A key in an exclusive layer** is offered in this order, and stops at the first that takes it:

1. the focused view and its parents, up to the layer's root; when the owner holds the keys, the owner alone
2. Tab and Shift-Tab, over the layer's own focus order
3. keys declared by views in the layer, then `keyBinding`s written inside it
4. Escape, which closes the layer
5. nothing: the key is reported as handled, by the layer

Reporting the last case as handled matters: the loop hands an ignored event to the program's `apply` (`Sources/TesseraRuntime/Step.swift:57`), so an ignored key would still act on the page. Pastes and key releases follow the same path. Because step 3 comes before step 4, a Cancel button that shows `esc` runs its own action. Ctrl-C passes, as it passes capture today.

The program's `keyBinding`s on the page are not offered while an exclusive layer is open, `q` to quit included. A kind that captures input, such as `Confirm`, captures only within its own scope.

### Nested layers

A `select` inside a dialog has its owner in the dialog's layer, so its own layer comes after the dialog in the list and above it. Its anchor is measured in the dialog. Escape and a press outside act on the topmost exclusive layer only: the first closes the menu, the next the dialog. A press on the dialog is outside the menu, so it closes the menu and does nothing else.

Submenus are not nested layers. A menu and its submenus are one layer that draws several panels, so one press outside closes them all.

### Escape and a press outside

The graph finds the topmost layer that is not a toast and calls its `onClose` with the reason. The kind marks itself closed in its own state, so it is gone in the next frame, and sends its event to the program. It stays closed until the program closes it and opens it again. `OwnedMenuState` already works this way; the part that says "closed by a person until the program's value changes" becomes a small type the six kinds share.

A press on the owner's own cells counts as inside: the owner decides, so pressing an open select's field closes it once instead of closing and opening it. A press outside never starts a drag or a double click on the page. The wheel outside an exclusive layer does nothing and is reported as handled.

### What focus has to offer

These are the operations a layer and a stack need from the type that owns focus. Nothing else about its insides matters here.

```swift
/// Puts a scope on top: focus arrives in `region`, else at `holder`; what had it is remembered.
mutating func openScope(_ id: ScopeID, region: NodeIdentity, holder: NodeIdentity, traps: Bool)
/// Takes a scope away and gives focus back, or passes what it remembered to the one above.
mutating func closeScope(_ id: ScopeID)
/// The scope that has the keys: the topmost one that traps, else the page.
var activeScope: ScopeID? { get }
/// Remembers which view in `region` has focus, for when the region is shown again.
mutating func remember(in region: NodeIdentity)
/// Focuses the remembered view of `region`, else its default focus, else nothing.
mutating func restore(in region: NodeIdentity, cause: FocusChange.Cause)
```

`FocusChange.Cause` exists; the other names are a sketch and were not compiled, because the types they belong to are being made in slice 3.0a. Three behaviours go with them:

- The focus order, the key declarations and the pointer targets are collected per scope: from a root, given by the caller, instead of always from the page's root.
- The chain from the focused view upward can be told where to stop.
- Opening and closing are settled in the same pass that settles focus after layout, so a frame never shows two focused views or none by mistake.

`FocusChange.Cause` (`Focus.swift:15-32`) gains `layerOpened`, `layerClosed`, `screenShown` and `screenReturned`. `DispatchStage` (`Focus.swift:54-83`) gains `layer`, for a key or press that a layer closed on or swallowed.

### What the harness shows

- **Projection.** The nodes are listed in draw order: the page, then each layer. This order is needed because the text of a screen is read from the last leaf that covers a cell (`Sources/TesseraHarness/Projection/Projection.swift`, `ScreenText`). A node in a layer has a `layer` number. A new `layers` list gives each layer's owner, policy, frame or "not drawn", who holds its keys, and the view focus goes back to. The version goes from 5 to 6 (`Projection.swift:336`).
- **`tessera hit`.** The reading says which layer a cell belongs to, what a press there does ("closes `select`, reaches nothing") and, under it, the views of the page that it covers. A press outside is the case people will ask it about, so it must not report the page's button as reached (`Sources/TesseraHarness/Scenarios/HitReading.swift:8-45`).
- **`siblings-disjoint`** (`Checks.swift:91`, `:661-693`) compares only nodes in the same layer. A layer over the page is not an overlap; two views that overlap inside a dialog are.
- **`frame-inside-clip`** uses the surface as a layer's outer clip.
- **`exactly-one-focus`, `focused-visible`, `tab-cycle-terminates`, `legend-keys-handled`, `presses-have-keys`** judge the scope that has the keys. A press on the covered page needs no key, because it only closes the layer. When the owner holds a layer's keys and takes no focus itself, as a menu's trigger, "no focused view" is correct.
- **A new rule, `layer-has-way-out`:** while an exclusive layer is open, Escape is declared in it, by the layer or by a button. The rule fails on a dialog nobody can leave by key.
- **The legend** lists the keys of the active scope, with "close" on Escape at priority 3, the menubar's own (`Menubar.swift:82-84`), and none of the page's. In a `companion` layer it lists the layer's keys and then the field's.
- **Traces** record the focus change with its cause, the `layer` stage, and the layer's own measurements and placements in the step's cost.

### Cost with no layer open

The page's tree has no extra node except the owner's modifier in a kind that can open one. Each update tests one list for being empty, once after layout and once after drawing. No page node gets a new stored property. The scenario corpus proves it: traces of scenarios that open no layer stay byte for byte the same, and so do their counts of bodies, measurements, placements and renders.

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

- **`overlayAnchor`** is needed because `OverlayAnchor` already has `.node(String, side:)` and `.caret(String)` (`Sources/TesseraWidgets/Chrome/ChromeValues.swift:4-14`) and no view can be given a name for them to find. The strings are node ids of a TSP surface; the Tern host translates the name into the id it gives the node. A name nobody has means the overlay is not drawn, and the harness's diagnostics say so. When two views in sight have the same name the first is used, with a diagnostic.
- **`dock`** is needed for a page that keeps its own buttons at the bottom, where the toast must not cover Save. `Status` and `Confirm` need no mark.

```swift
Row { Button("Region") { self.choosing = true }.overlayAnchor("region") }
if choosing {
  Overlay("Choose a region", anchor: .node("region", side: .below)) { regions }
}
```

Everything else belongs to a kind and is made with it: `Overlay` has no closure for being closed (`Sources/TesseraWidgets/Chrome/Overlay.swift:8`) and needs one, and `Select`, `Menu` and `DateView` need theirs for `open`. No public type for layers is needed, and a program cannot make a layer of its own; an `Overlay` holds any content (owner to weigh). Making `layer(…)` public later breaks nothing.

A toast's time (`ttl`) needs a clock that wakes the loop. There is none in the graph or the loop. Until there is one, a toast stays until it is pressed or the program takes it away.

## The screen stack

### What every shape has in common

- **The program holds the state.** The view reads it and, on the way back, writes it. It keeps none of its own but the focus each screen had.
- **Screens under the top one stay mounted and hidden,** so their cursor, scroll and focus are there on return. A screen that is popped is removed with its state. Screens are matched by depth and value, so changing the top element makes a new screen and leaves those below alone.
- **Focus.** Pushing remembers the focus of the screen that is covered and gives the new one its default focus. If nothing on it can take focus yet, nothing has focus until something is scrolled into sight, which the dashboard's 40x14 card relies on. Going back focuses the remembered view, which is the control that opened the screen; if it is gone, the screen's default. Replacing the whole path does the same once, for the screen now on top.
- **Way back.** Escape is declared as "back" at priority 4.5 while a covered screen exists, so it comes after any view on the screen that uses Escape and shows in the legend. An open layer or menu closes first. The stack draws no title bar and no Back button; a screen puts a `Button("Back", icon: .back)` where it has room, as the dashboard does in its card's head.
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
  /// Shows the top screen `width` columns wide beside the one under it; `nil` shows it alone.
  public func topScreenBeside(width: Int?) -> Self
  public var body: some View { get }
}
```

The dashboard's phone pages:

```swift
enum DashboardScreen: Hashable { case card }

var cardPath: Binding<[DashboardScreen]> {
  Binding(
    get: { !self.isCompact || self.cardScreens.contains(self.tab) ? [.card] : [] },
    set: { $0.isEmpty ? self.back() : self.showCard() })
}

var deploysView: some View {
  NavigationStack(path: cardPath) {
    deployTable
  } destination: { _ in
    self.deployCard
  }
  .topScreenBeside(width: cardWidth)
}

var podsView: some View {
  NavigationStack(path: cardPath) {
    podTree
  } destination: { _ in
    self.podCard
  }
  .topScreenBeside(width: cardWidth)
}
```

**For:** any depth; the whole navigation is one value a program can save, test and set, such as "open the deploy of this event"; it reads as SwiftUI's does. **Against:** the destination is a closure of the stack where SwiftUI registers it with `navigationDestination(for:)`; a program with several kinds of screen writes one enum and a `switch`; showing two screens side by side is an addition SwiftUI's stack does not have.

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

`topScreenBeside(width:)` is part of the recommendation because the wide page has to be the same view as the narrow one: a program that swapped a stack for a row at 80 columns would build the card again and lose the focused check. It places the two as `DashboardAside` does: two columns apart, the lower screen as tall as the page, the top one as tall as its content.

One difference from the dashboard's own swap: on the narrow page a card that is not shown is removed, where today it is hidden. The card's scroll offset and chosen check are held by the program, so its phone goldens should not move **[INFERENCE]**; step S3 checks it.

## Order of work

Each step is one commit series that passes its own checks. The layer's steps need slice 3.0a, which gives focus and the pointer types of their own.

### The layer (slice 3.3)

| Step | Work                                                                                                                                          | Checks                                                                                                                                                                                                                          |
| ---- | --------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| L1   | Placement as a pure function                                                                                                                  | Table tests: below, moved left, above, shorter, one body row, out of sight, a surface smaller than the layer                                                                                                                    |
| L2   | Focus scopes: open, close, remember, give back; collecting order, keys and pointer targets from a given root                                  | Tests on the focus type for: opener gone, opener scrolled away, a middle scope closed, several closed at once, open in the first frame. The corpus replays with equal traces                                                    |
| L3   | `layer(…)`, the list of layers, second layout phase, drawing, `exclusive` policy, Escape and outside presses, `disabled` page                 | Graph tests with a bare test view: keys do not reach the page or `apply`; a press outside does not reach the page; a layer in a layer; typing in a layer measures no page node; the corpus replays with equal traces and counts |
| L4   | Projection 6, `hit`, the scoped checks, `layer-has-way-out`, traces                                                                           | Harness tests: two layers in draw order; overlap inside a layer still fails; the new rule fails on a layer with no Escape                                                                                                       |
| L5   | The open menus of `Menubar`, then `Nav`, `Breadcrumb`, `Tabs` and `More`, move into layers; `outsidePresses` goes if nothing else asks for it | Their scenarios and goldens pass with no grid changed; an open menu in a `VStack` pushes nothing down; the dashboard drops its `ZStack`                                                                                         |
| L6   | `shared`, `companion` and `passive`; `overlayAnchor` and `dock`                                                                               | One graph test per row of the policy table; a toast above a marked dock, above `Status`, with no dock, and with focus under it                                                                                                  |

L5 comes before the six kinds because the menubar has goldens already, so a mistake in the layer shows as a changed grid (owner to weigh). Leaving the menus as they are is less work now and keeps two ways to open a menu, with no nesting between them. A docked menubar opens upward, which L1's `above` covers.

The six kinds then use it in slice 3.4: `select` and `menu` first (`besideOwner`), then `overlay` and `picker`, then `date`, whose field and calendar need both, and `toast` last. Each brings a scenario for open, choose, Escape, a press outside, and focus returned; `overlay` brings the select inside a dialog.

### The stack (slice 3.3a)

| Step | Work                                                                                             | Checks                                                                                                                                                                                |
| ---- | ------------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| S1   | The view with path, root, destination; hidden screens; Escape as back                            | Graph tests: push, pop, replace the path, two equal elements at different depths, an empty path has no back; the legend lists "back" only while it works                              |
| S2   | Focus remembered and restored for a screen, with the two causes                                  | Focus returns to the control that opened the screen; opener gone; a screen with nothing focusable in sight. Once L3 is in: Escape closes a layer open on a screen before it goes back |
| S3   | `topScreenBeside(width:)`; the dashboard on the stack, `CardScreen` and `DashboardAside` deleted | Every `dashboard-phone-*` scenario passes with no golden changed; the resize from 40x20 to 80x16 keeps the focused check; the wide dashboard's scenarios unchanged                    |

S1 and S3 do not need a layer. S2 needs only L2, so the stack can be built beside L3 to L6.

## Not verified

- Nothing here was run in a graph. The public shapes, `layer(…)` and the two modifiers were compiled as stubs with Swift 6.3.3 against the `Tessera` product, not on Linux or Windows; the focus operations were not compiled.
- That no phone golden moves with A, and that traces without a layer stay equal, are expectations with a check in the steps above.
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

**(a) A modifier on the stack:** a width puts the top screen beside the one under it, `nil` shows it alone. Recommended.

```swift
NavigationStack(path: cardPath) {
  deployTable
} destination: { _ in
  self.deployCard
}
.topScreenBeside(width: isCompact ? nil : 40)
```

For: one view at every width, so the chosen row, the scroll and the focus survive a resize. Against: SwiftUI's stack has no such thing, and the wide page must keep the card in its path.

**(b) A second view for two columns,** the one SwiftUI has for this.

```swift
NavigationSplitView(preferredCompactColumn: column, detailWidth: isCompact ? nil : 40) {
  deployTable
} detail: {
  deployCard
}
```

For: SwiftUI's name for "two columns, one at a time when narrow", and the dashboard needs nothing more. Against: a second public view to build now; the dashboard would then not use the stack at all, so the stack would have no demo until the settings form.

**(c) The program swaps a row for the stack itself.**

```swift
if isCompact {
  NavigationStack(path: cardPath) { deployTable } destination: { _ in self.deployCard }
} else {
  Row { deployTable.grow(); deployCard }
}
```

For: no extra API. Against: the views are built again at 80 columns, so a resize loses the focused check, which a phone scenario pins today.

My pick is **(a)**. If you prefer another word, `topScreenBeside` is the only name to change.

### 3. What are the two small modifiers called?

One names a control so that an overlay can open beside it. The other marks the rows at the bottom that a toast must not cover.

**(a) `overlayAnchor(_:)` and `dock()`.** Recommended.

```swift
Button("Region") { self.choosing = true }.overlayAnchor("region")
Overlay("Choose a region", anchor: .node("region")) { regions }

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
Overlay("Choose a region", anchor: .node("region")) { regions }

Row { Button("Save") { self.save() } }.dock()
```

For: short, and closest to a node id on Tern. Against: in SwiftUI `id` also gives a view new state when the value changes; this one would not.

My pick is **(a)**.
