---
type: research
observed: 2026-12-21
status: resolved
description: 'How ViewGraph splits into types that own their state: focus and keys, the pointer, and scrolling'
---

# Splitting ViewGraph by owner of state

## Question

`Sources/TesseraCore/Runtime/ViewGraph.swift` is 4,043 lines and one class holds 41 stored properties for six concerns. How does it split into types that each own their state (focus and key routing, the pointer, scrolling) while `ViewGraph` keeps building, layout, and drawing? A split into extension files is ruled out: an extension in another file can reach a stored property only when the property stops being `private`, which opens the state to the whole module.

Line numbers without a path are in `Sources/TesseraCore/Runtime/ViewGraph.swift` at commit `a912057c`. No Swift was built or run for this record; what is marked as inference was read from the code and not observed running.

## Findings

- The class already sorts its stored properties into six marked groups: Graph (13), Focus (11), Keys (3), Layout (4), Pointer (4), Scrolling (6), at lines 31 to 180. The groups are close to the owners, with four corrections, listed under the state map.
- Three concerns cross the groups through only a handful of values: where focus is, the press being held, whether a held press put a reveal off, and whether a wheel turn was taken since the last reveal. Everything else they share is a field of `RuntimeNode` (`frame`, `clip`, `isHidden`, `hitBounds`, `isHitTarget`, `isScrolledByUser`, `needsFocusUpdate`), which layout and the collection walk write and routing reads. The node tree is the medium; no type needs another's stored state beyond those few values.
- Routing never reconciles. `receive(_:at:view:)` at line 881 hands an event to a view, keeps the changed view on the node, and notes the node in `stateChangedNodes`; the bodies run later, from `update()` or `layoutIfNeeded()`. Every reconcile that focus or scrolling brings about (lines 2149, 2173, 2233, 2730, 3826) happens between routing calls. So the routing types need the tree and a way to hand an event to a view, and nothing else of the graph.
- One walk over the tree after each layout, `collectInputTargets` at line 2989, serves all three concerns and layout at once: the focus order, the view that captures input, the pointer interest, the views that ask for presses outside them, each node's `isHitTarget` and `hitBounds`, the geometry told to each `SizeAwareView`, and the scroll ports to report. Tests pin its cost at one visit per node (`Tests/TesseraRuntimeTests/FocusRoutingTests.swift:966`, `Tests/TesseraRuntimeTests/PointerRoutingTests.swift:698`, `Tests/TesseraWidgetsTests/Input/KeyBindingTests.swift:847`). It must stay one walk.
- Focus and key routing are one concern in the code: every key decision reads the focus chain, the focus order, or the capturing view (`route` at line 2416, `keyOffers` at line 2094, `collectKeyDeclarations` at line 2268). They stay together in one type.
- A struct held in a property of the class would turn each mutating call into a modify access to that property for the length of the call. The calls run view and program code (`receive`, a scroll view's binding, a port observer), so a read of the same property from inside one would trap at run time, with nothing at compile time to catch it. Final classes keep today's behaviour, where each access to a stored property is instantaneous.

## The state map

"Outside" lists the functions of another concern that read (R) or write (W) the property today.

### Focus and keys, to `FocusRouter`

| Property                             | Line | Outside its concern today                                                                                                                                                                                                          |
| ------------------------------------ | ---- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `focusIdentity`                      | 90   | R `startingViewState` 796 and `reconcilingViewState` 855 (build); R `childEnvironment` 2788 (build); R `dispatch` 480 and `revealFocus` 3707 (scrolling); R `collectInputTargets` 2989 (the walk); R `focusOnPress` 3458 (pointer) |
| `focusNode`                          | 93   | W `destroy` 1064 (build); R `appendDiagnostics` 1722; R `revealFocus` 3707 (scrolling)                                                                                                                                             |
| `focusableNodes`                     | 82   | R `dump` 496; R `isInFocusOrder` 3502 (pointer)                                                                                                                                                                                    |
| `focusSlot`                          | 104  | none                                                                                                                                                                                                                               |
| `focusArrival`                       | 86   | none; `sendFocusArrival` 2190 sends it through `receive`                                                                                                                                                                           |
| `focusSettlingNodes`                 | 100  | drained by `settleFocusMove` 2730, which reconciles (build)                                                                                                                                                                        |
| `focusChangesSinceUpdate`            | 88   | taken by `update` 243 into `statistics`                                                                                                                                                                                            |
| `stepFocusChanges`                   | 110  | none                                                                                                                                                                                                                               |
| `focusOrderBeforeUserScroll`         | 97   | W `noteUserScroll` 3613, called from the wheel (pointer) and from a program key                                                                                                                                                    |
| `userScrolledSinceWalk`              | 112  | W `noteUserScroll` 3613; R the walk 2989                                                                                                                                                                                           |
| `scrolledIntoOrder`                  | 108  | W the walk 2989                                                                                                                                                                                                                    |
| `inputCapturer` (grouped under Keys) | 122  | R `childEnvironment` 2788 (build)                                                                                                                                                                                                  |

The three properties about a user's scroll decide only which view takes default focus, so they are focus state, though a wheel turn writes them.

### Pointer, to `PointerRouter`

| Property                 | Line | Outside its concern today                                                                                                                                                                             |
| ------------------------ | ---- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `pointerCapture`         | 151  | W `destroy` 1064 (build); W `refreshInputTargets` 2660 (dropped when no view asks for pointer input); W `route` 2416 (a key or a paste ends its hold on the reveal); R `revealFocus` 3707 (scrolling) |
| `lastPress`              | 146  | none                                                                                                                                                                                                  |
| `outsideNodes`           | 149  | W `refreshInputTargets` 2660                                                                                                                                                                          |
| `visiblePointerInterest` | 153  | W `refreshInputTargets` 2660                                                                                                                                                                          |

### Scrolling, to `ScrollSettler`

| Property                      | Line | Outside its concern today                                                                                                  |
| ----------------------------- | ---- | -------------------------------------------------------------------------------------------------------------------------- |
| `lastReveal`                  | 166  | none                                                                                                                       |
| `revealIsOwed`                | 172  | R `settleWithoutLayout` 267 (settle order); R `dispatch` 480                                                               |
| `focusTookInput`              | 163  | W `dispatch` 480                                                                                                           |
| `wheelTurnedSinceReveal`      | 179  | W `routePointer` 3328 (cleared at a new press, set when a wheel turn is taken)                                             |
| `unreportedScrollPorts`       | 176  | R `update` 243 and `layoutIfNeeded` 339 (its count, into `statistics`); W the walk through `noteUnreportedScrollPort` 2209 |
| `observedScrollPortObservers` | 169  | W the walk through `noteUnreportedScrollPort` 2209                                                                         |

### What `ViewGraph` keeps

| Property                                                                                                                         | Line       | Why it stays                                                                                                                        |
| -------------------------------------------------------------------------------------------------------------------------------- | ---------- | ----------------------------------------------------------------------------------------------------------------------------------- |
| `baseEnvironment`, `environmentOverrideNames`, `makeRoot`, `now`, `rootNode`, `size`, `statistics`, `viewportChangedSinceRender` | 34 to 74   | Building, layout, drawing, and their counts                                                                                         |
| `stateChangedNodes`                                                                                                              | 69         | Written by `receive` 881, drained by `reconcileChangedViewStates` 296, both of which stay                                           |
| `inputTargetsAreStale`                                                                                                           | 40         | Written by `reconcile` 674 and `receive` 881, read by `settleWithoutLayout` 267: it says when the walk must run, and the walk stays |
| `routesInput`                                                                                                                    | 65         | One switch read by all three concerns; the graph passes its effect to each call                                                     |
| `lastDispatch`                                                                                                                   | 47         | The record of the whole dispatch, whichever router made it                                                                          |
| `inputWalkVisits`                                                                                                                | 45         | Becomes the sum of the walk's own count and the two routers' counts                                                                 |
| `declaredKeySnapshot`, `keyReaders`                                                                                              | 119, 125   | See "What stays in ViewGraph"                                                                                                       |
| `layoutPass`, `movedScrollEdgeRiders`, `subviewSpreads`, `subviewSpreadVisits`                                                   | 133 to 139 | Layout                                                                                                                              |

The four corrections to the marked groups: `inputCapturer` is focus state; the three user-scroll properties are focus state; `declaredKeySnapshot` and `keyReaders` are build state; and `inputTargetsAreStale` and `inputWalkVisits`, grouped under Graph, are the collection walk's.

## The types

Three final classes, each in its own file in `Sources/TesseraCore/Runtime/`, each internal to `TesseraCore`, with every stored property `private` or `private(set)`. `ViewGraph` holds them as `private let focusRouter`, `private let pointerRouter`, and `private let scrollSettler`, assigned in its designated initializer before `_ = rootNode` at line 227, because building the root already asks whether a view draws focus. No code outside `ViewGraph.swift` can reach an instance, so an internal entry point on a router opens nothing to the module; the state itself is closed to `ViewGraph` too.

**Reference types.** The reason is the finding on exclusivity above. The cost is three allocations when a graph is made and one pointer hop per call.

**Isolation.** None, as `ViewGraph` and `RuntimeNode` have none: nonisolated, not `Sendable`, confined by whoever owns the graph. Nothing in them is `async`.

**Reaching the tree.** A router is handed, on each call that needs them, the root node and a non-escaping closure that hands an event to a view:

```swift
/// Hands an event to a view of a node and answers whether the view took it.
typealias EventReceiver = (DescribedEvent, RuntimeNode, any DescribedView) -> EventDisposition
```

`ViewGraph` passes `rootNode` and its own `receive(_:at:view:)`. No router holds the graph, a protocol of it, or a stored closure: a back reference would let a router call anything, a protocol would make the graph's private members internal, and a stored closure would allocate and keep the graph alive in a cycle. The root is passed on each call and never kept, since `reconcile` can replace it. Nodes the routers do keep (the focused node, the focus order, the capturing view, the view holding a press) are kept as they are today and dropped through `forget(_:)` when `destroy` runs.

**Between the routers.** `PointerRouter` is made with the other two, `PointerRouter(focus:scrolling:)`, and keeps them as `private let`, because a press moves focus and a wheel turn is noted for both. `FocusRouter` and `ScrollSettler` know no other type; `ViewGraph` passes `ScrollSettler` the focused view and whether a press holds the reveal as arguments. There is no cycle of references.

### `FocusRouter` (`FocusRouter.swift`, about 800 lines)

Stored, all from `ViewGraph`: `identity` (was `focusIdentity`), `node`, `order` (was `focusableNodes`), `slot`, `arrival`, `settlingNodes`, `changesSinceUpdate`, `stepChanges`, `orderBeforeUserScroll`, `userScrolledSinceWalk`, `scrolledIntoOrder`, `capturer` (was `inputCapturer`), and a new `walkVisits` counter. `identity`, `node`, `order`, `capturer`, `stepChanges`, and `walkVisits` are `private(set)`; the rest are `private`.

| Entry point                                                                                                                 | Called from                                                                      | What it replaces                                                                                                                             |
| --------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------- |
| `drawsFocus(_ node: RuntimeNode) -> Bool`                                                                                   | `childEnvironment`                                                               | The three-part test at lines 2806 to 2808                                                                                                    |
| `forget(_ node: RuntimeNode)`                                                                                               | `destroy`                                                                        | `focusNode = nil` at lines 1065 to 1067                                                                                                      |
| `collect(_ node:, _ view: any DescribedView, isFocusable: Bool, preferring: Bool, userScrolled: Bool, into: inout Targets)` | the walk, for a visible described view that is not inert                         | Lines 3018 to 3036 and the capture test at lines 3041 to 3048                                                                                |
| `collectUnseen(_ node:, into: inout Targets)`                                                                               | the walk, for a node that is not visible and not inert                           | The kept focus at lines 3057 to 3061                                                                                                         |
| `adopt(_ targets: Targets, placingDefault: Bool) -> Bool`                                                                   | `refreshInputTargets`                                                            | Lines 2665 to 2723 less the pointer and stale-flag lines; answers whether focus changed, which the graph counts in `statistics.focusChanges` |
| `hasSettlingNodes`, `takeSettlingNodes() -> [RuntimeNode]`                                                                  | `settleFocusMove`                                                                | The list at line 2734; the graph sorts by depth and reconciles                                                                               |
| `takeArrival() -> (node: RuntimeNode, view: any DescribedView, event: DescribedEvent)?`                                     | `sendFocusArrival`                                                               | Lines 2191 to 2201; the graph calls `receive` with what it answers                                                                           |
| `takeChangesSinceUpdate() -> Int`                                                                                           | `update`                                                                         | Lines 245 and 246                                                                                                                            |
| `route(_ event: InputEvent, key: Key?, root:, receive:) -> DispatchRecord`                                                  | `route`, for a key or a paste, after the graph lays out                          | Lines 2436 to 2479                                                                                                                           |
| `keyOffers(for:root:)`, `keyDeclarations(root:)`                                                                            | the package functions of the same names, and `settleKeyReaders`                  | Lines 2099 to 2113 and 2272 to 2328; the graph keeps the `routesInput` guard and the layout before them                                      |
| `focus(_ identity:) -> Bool`, `advance(_:cause:)`, `beginStep()`                                                            | the package functions `focus(_:)`, `advanceFocus(_:)`, `beginStep()`             | Lines 2037 to 2059, 2632                                                                                                                     |
| `move(to node: RuntimeNode, cause: FocusChange.Cause)`, `isInOrder(_ node:) -> Bool`                                        | `PointerRouter`, for a press                                                     | `changeFocus(to:cause:inPass: false)` and `isInFocusOrder` 3502                                                                              |
| `noteUserScroll(of node:)`                                                                                                  | `PointerRouter`, for a wheel turn; itself, for a program key a scroll view takes | Line 3613                                                                                                                                    |

`Targets` is a struct nested in `FocusRouter` with the focus half of today's `InputTargets` (line 2888): the order, its identities, the three default-focus candidates, the kept focus, and the capturing view. Its fields are `fileprivate`, so only `FocusRouter` writes them, and it has an explicit `init()` the graph can call. `adopt` holds the whole decision that follows a walk: the new order, the capture change and what it owes (`settleFocusDrawing`, the arrival that returns focus when a capture ends), and the default placement when focus is nowhere or its view left the order.

Moved with it: `changeFocus`, `advanceFocus`, `settleFocusDrawing`, `markNeedsFocusUpdate`, `focusChain`, `offered`, `isAnsweredBeforeProgram`, `forEachRouteCandidate`, both `forEachVisibleDescribedNode`, `collectKeyDeclarations`, the static functions `declaredEvent`, `focusDirection`, `isReservedFromCapture`, `isHeldByScrollView`, and `standIn`, the `ProgramKeyNode` alias, and the `RuntimeNode` helpers `room`, `offerIfScrolledAway`, and `childRoom` (lines 3978 to 4027), which stay `fileprivate` in the new file.

### `PointerRouter` (`PointerRouter.swift`, about 750 lines)

Stored: `capture` (was `pointerCapture`), `lastPress`, `outside` (was `outsideNodes`), `interest` (was `visiblePointerInterest`, `private(set)`), `walkVisits` (`private(set)`), and `private let focus: FocusRouter`, `private let scrolling: ScrollSettler`.

| Entry point                                                                                                                           | Called from                                                            | What it replaces                                   |
| ------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------- | -------------------------------------------------- |
| `route(_ event: InputEvent, _ mouse: MouseEvent, at time: Duration?, root:, receive:) -> DispatchRecord`                              | `route`, for a mouse event, after the graph lays out                   | `routePointer` 3328 less its `layoutIfNeeded()`    |
| `holdsReveal: Bool`                                                                                                                   | `revealFocus`                                                          | `pointerCapture?.holdsReveal == true` at line 3715 |
| `endRevealHold()`                                                                                                                     | `route`, for a paste or a key that is not a release                    | Line 2433                                          |
| `forget(_ node:)`                                                                                                                     | `destroy`                                                              | Lines 1069 to 1071                                 |
| `Targets`, with `mutating collect(_ node:, asking: PointerInterest)` and `mutating noteWheel()`                                       | the walk                                                               | Lines 3037, 3049 to 3051, 3065                     |
| `adopt(_ targets: Targets)`                                                                                                           | `refreshInputTargets`                                                  | Lines 2683, 2684, 2686 to 2689                     |
| `interest`, `captureIdentity`, `hitPath(at:root:)`, `pressEvent(at:to:root:)`, `nearPress(at:root:)`, `static let multiClickInterval` | the package members of the same names, which lay out first and forward | Lines 2919, 2927, 2949, 3157, 3175, 3236           |

Moved with it: `PointerCapture`, `PressRecord`, `ClickCount`, `pointerEvent`, `deepestTarget`, `hitChain`, `nearTarget`, `isRowBlank`, `pressReaches`, `activates`, `routePress`, `focusOnPress`, `continuedPress`, `offer`, `offerOutside`, `offerCaptured`, `offerWheel`. Hit testing reads `hitBounds` and `isHitTarget` from the nodes, which the walk in `ViewGraph` wrote; it writes nothing to the tree.

### `ScrollSettler` (`ScrollSettler.swift`, about 380 lines)

Stored: `lastReveal`, `revealIsOwed` (`private(set)`), `focusTookInput`, `wheelTurnedSinceReveal`, `unreportedPorts`, `observedObservers`.

| Entry point                                                                      | Called from                                                            | What it replaces                                                                                                            |
| -------------------------------------------------------------------------------- | ---------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------- |
| `revealFocus(identity: NodeIdentity?, node: RuntimeNode?, isHeld: Bool) -> Bool` | `revealFocus` in the graph                                             | Lines 3707 to 3772 and the loop of `move` at lines 3828 to 3840; answers whether a port moved through the program's binding |
| `noteDispatch(_ record: DispatchRecord, focused: NodeIdentity?)`                 | `dispatch`                                                             | Lines 483 to 491                                                                                                            |
| `notePressBegan()`, `noteWheelTurn()`                                            | `PointerRouter`                                                        | Lines 3349 and 3405                                                                                                         |
| `beginCollection()`, `collect(port node: RuntimeNode)`                           | `refreshInputTargets` and the walk, the latter only when `routesInput` | Lines 2662, 2663, and `noteUnreportedScrollPort` 2209                                                                       |
| `reportPorts() -> Bool`                                                          | `reportScrollPorts` in the graph                                       | Lines 2150 to 2163; answers whether the program ran                                                                         |
| `unreportedPortCount: Int`                                                       | `update`, `layoutIfNeeded`                                             | Lines 247 and 387                                                                                                           |

Moved with it: `RevealRecord`, `PortMove`, `reveal(_:of:keeping:into:)`, `portOffsets`, `movedPorts`, `shift`, `revealDistance`, and `Rect.offset(by:)` (line 3954), which only the reveal uses.

Revealing the focused view and reporting ports share no stored property. They are one type because both act on scroll ports from the frames of the layout just finished, both run from the same settle sequence, and the reporting half is about sixty lines; a fourth type for it would be all interface.

## The shared values

| Value                                               | Owner                                                               | How another concern reaches it                                                                                                                                                                                                                                   |
| --------------------------------------------------- | ------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Where focus is                                      | `FocusRouter`                                                       | `focusRouter.identity` and `focusRouter.node`, read by the graph for view state, diagnostics, and the reveal; `drawsFocus(_:)` for the environment. Only `FocusRouter` writes it, through its private `changeFocus`; `PointerRouter` asks with `move(to:cause:)` |
| The focus order                                     | `FocusRouter`                                                       | `order`, read by the graph for `focusOrder` and `dump`; `isInOrder(_:)` for a press                                                                                                                                                                              |
| The capturing view                                  | `FocusRouter`                                                       | `capturer`, private to routing; the graph sees it only through `drawsFocus(_:)`                                                                                                                                                                                  |
| The press being held                                | `PointerRouter`                                                     | `captureIdentity` for tools; `holdsReveal` for the reveal; `endRevealHold()` and `forget(_:)` to end it from outside                                                                                                                                             |
| The reveal a held press put off                     | `ScrollSettler`                                                     | `revealIsOwed`, read by `settleWithoutLayout`; set and cleared only in `revealFocus`, which is told `isHeld`                                                                                                                                                     |
| Whether the wheel turned since the last reveal      | `ScrollSettler`                                                     | Written through `notePressBegan()` and `noteWheelTurn()`; never read outside                                                                                                                                                                                     |
| Whether the focused view took the last event        | `ScrollSettler`                                                     | Written through `noteDispatch(_:focused:)`; never read outside                                                                                                                                                                                                   |
| Frames, clips, hit bounds, a port's offset and size | `RuntimeNode` fields, written by layout and the walk in `ViewGraph` | Read from the node: `node.frame`, `node.clip`, `node.hitBounds`, `(node.view as? any _ScrollPortView)?.port`. A scroll offset is written only through the view's own `wheel(_:)` and `scroll(to:)`                                                               |
| Whether the user moved a port last                  | `RuntimeNode.isScrolledByUser`                                      | Set by `FocusRouter.noteUserScroll(of:)`, cleared by the reveal's moves and by the walk when a port stops overflowing                                                                                                                                            |
| Whether the graph routes input                      | `ViewGraph.routesInput`                                             | Passed as an effect: the graph does not call a router's `route`, passes `placingDefault: routesInput` to `adopt`, passes a `nil` identity to `revealFocus`, and skips `collect(port:)`                                                                           |

The graph's `revealFocus` becomes:

```swift
private func revealFocus() -> Bool {
  let movedProgram = scrollSettler.revealFocus(
    identity: routesInput ? focusRouter.identity : nil, node: focusRouter.node,
    isHeld: pointerRouter.holdsReveal)
  if movedProgram {
    rootNode = reconcile(
      node: rootNode, view: makeRoot(), environment: baseEnvironment, environmentOverrides: [])
    reconcileChangedViewStates()
  }
  return rootNode.needsLayout
}
```

Today the early exits answer `false` and the rest answers `rootNode.needsLayout`. The two agree because no layout is pending when the step starts: `settleAfterLayout` (line 2125) reaches it only after `settleFocusMove` answered `false` on a pass that had just cleared the layout flags, and `settleWithoutLayout` (line 277) guards the call with `!rootNode.needsLayout`. An `assert(!rootNode.needsLayout)` at the top of the graph's `revealFocus` states that.

## Where the next pieces attach

**Hover.** In `PointerRouter`. The `.move` case of `route` (line 3396) already finds the chain under the pointer; the hovered node becomes a stored property there, set in that case, dropped in `forget(_:)`, and settled again in `adopt(_:)`, since a layout can move a view from under a pointer that did not move. The views whose drawing changes are handed to the graph the way focus hands its own: a `takeSettlingNodes()` on `PointerRouter`, drained beside the focus list in `settleFocusMove`, and `childEnvironment` asks `pointerRouter.isHovered(node)` beside `focusRouter.drawsFocus(node)`. Settling hover again after a layout walks the tree, so it adds to `inputWalkVisits`; the tests that pin that count change with hover, not with this split.

**A layer above the page that takes focus and gives it back.** In `FocusRouter.adopt`. It is already the one place that decides what a capture's arrival and departure do to focus: the change of the capturing view at lines 2671 and 2672, and the arrival owed to the focused view when a capture ends at lines 2677 to 2680. A layer adds the identity that focus returns to, stored in `FocusRouter`, set when `adopt` first sees the layer and used when it sees it gone. The walk in `ViewGraph` is where a layer's subtree is recognised, the way `_InertView` and `_DefaultFocusPreferring` are at lines 2994 to 2996, and where it limits what goes into `Targets`. For the pointer, the views that ask for presses outside them (`outside`, offered the last in document order first) are the existing way a layer hears a press on the page under it. Because every router call takes its root, the same routing can be handed a layer's root. Drawing the layer over the page is `ViewGraph.render`.

**Text editing keys.** In `FocusRouter.route`, whose stages are in one function: capture, Tab, the focus chain, declared keys, program keys. An editor's keys arrive on the focus chain as described events, as typed text does today (`isAnsweredBeforeProgram`, line 2381). A key an editor must take before the graph, such as Tab, is one rule in three functions that all move to `FocusRouter`: `route`, `keyOffers`, and `isAnsweredBeforeProgram`. Keeping the caret in sight needs nothing new: a view that moves its `revealRect` on an event it took is revealed through every port, which `ScrollSettler.noteDispatch` records. A terminal cursor drawn at the caret is drawing, so `ViewGraph` reads `focusRouter.node` when it renders.

## The order of steps

Each step is one commit that builds, passes the focused tests, and leaves the scenario traces byte for byte as they were.

**The check.** A trace is one JSON line per step with the dispatch record (stage, path, handler), the focus moves, the state, the nodes, the drawn rows, and the step's cost: bodies evaluated, bytes, measurements, placements, and renders (`Sources/TesseraHarness/Trace/Trace.swift:11` and `:281`). It carries no durations, so two runs of one build should give identical files (inference from the schema). Before step 1, in the implementer's checkout:

```sh
mise run dev:run Examples/Scenarios --trace /tmp/viewgraph-split/base
mise run dev:run Examples/Scenarios --trace /tmp/viewgraph-split/base-again
diff -r /tmp/viewgraph-split/base /tmp/viewgraph-split/base-again
```

The `diff` must print nothing; if it prints a field that varies between runs, remove that field from both sides with `jq` in every later comparison and say so in the commit. After each step, write the traces to a new directory and `diff -r` it against `base`. The corpus is the 290 scenarios under `Examples/Scenarios`. The focused tests, which hold the pinned walk counts, are:

```sh
swift test --filter 'FocusRouting|PointerRouting|KeyBinding|Reveal|ScrollPort|ScrollView|LegendKeys|LaidOutSize|StepTests|WrappedList|NodeStateLifetime|Diagnostics'
```

The whole gate runs once, after the last step.

1. **Node helpers.** Move `isVisible` (line 1921) and `takesWheel` (line 3606) to an extension of `RuntimeNode` in `RuntimeNode.swift`, as `var isVisible: Bool` and `var takesWheel: Bool`, and change their six call sites. They read only the node, and both the graph and the routers will call them.
2. **`ScrollSettler`.** It has the fewest ties: it is told where focus is and whether a press holds. Move the six properties and the functions listed above. `ViewGraph` still owns focus and the pointer at this step, so it passes `focusIdentity`, `focusNode`, and `pointerCapture?.holdsReveal == true`, and `routePointer` calls `notePressBegan()` and `noteWheelTurn()` itself.
3. **`FocusRouter`.** Move the twelve properties and the functions listed above; split `InputTargets` into `FocusRouter.Targets` and what is left; split `refreshInputTargets`, `settleFocusMove`, `sendFocusArrival`, and the key half of `route` at the seams the entry points name. The pointer functions still in `ViewGraph` call `focusRouter.isInOrder`, `move(to:cause:)`, and `noteUserScroll(of:)`. `inputWalkVisits` becomes a computed sum.
4. **`PointerRouter`.** Move the four properties and the functions listed above; what is left of `InputTargets` becomes `struct InputTargets { var focus = FocusRouter.Targets(); var pointer = PointerRouter.Targets() }`. The calls to the other two routers move with the functions that make them.
5. **Tidy.** Regroup the stored properties that remain under their marks, keep each `swiftformat:sort` block sorted, give each new file the imports it uses (`TesseraTerminalCore`, `TesseraTerminalInput`), and add the three files to the listing of `Runtime/` in `docs/spec/module-and-file-layout.md`.

Within a step, keep the order in which a function reads a view's properties and writes a node. One reordering is forced and safe: in the walk, the capture test now runs inside `focusRouter.collect`, before the pointer interest is added to its targets; both only read the view.

### Performance risks

- **Calls in the walk.** The walk makes up to three calls into the routers per visible described node where it wrote fields before. They are direct calls on final classes in one module, so an optimized build can inline them (inference); a debug build pays for each. No new tree walk is added, which the pinned visit counts check.
- **Calls in building.** `childEnvironment` runs for every node reconciled and now calls `drawsFocus(_:)` for a focusable view; `destroy` calls two `forget(_:)` per node. Each is a few comparisons.
- **The receiver closure.** It is not escaping, so it needs no allocation (inference); it must not be stored. Pass `receive(_:at:view:)` itself; do not wrap it in a second closure.
- **Copies of value state.** Hand `Targets` to `adopt` by value once per walk: the arrays move, they are not copied, as long as the graph does not use `targets` afterwards. Implement `takeSettlingNodes()` by swapping the list with an empty one so the buffer moves out. `order` and `stepChanges` are read through `private(set)` properties, which share the buffer and copy nothing. Do not pass `statistics` or a router's property `inout` into a router; answer a value and let the owner write it.
- **Exclusivity checks.** Stored properties of a class are checked at run time where the compiler cannot prove the accesses apart. The split keeps every access as short as it is now and adds none that spans a call. The one pattern to refuse in review is `inout` access to a router's stored property held across a call that can run view code.
- **Measuring.** `mise run dev:run Examples/Scenarios --timing` before step 1 and after step 5 shows the wall clock of each scenario; the trace costs show that the work done is the same.

## What stays in ViewGraph

- **The collection walk** (`refreshInputTargets`, `collectInputTargets`, `tellLaidOut`). It writes `isHitTarget` and `hitBounds` on every node, tells each `SizeAwareView` its geometry before anything reads the view, and feeds three owners in one pass. Giving it to one router would make that router the writer of layout results and the caller of the other two. The graph walks and hands each router its share.
- **`receive(_:at:view:)`.** It looks like routing, but it writes `stateChangedNodes` and `inputTargetsAreStale`, which decide what is reconciled and when the walk runs again. It is passed to the routers as the closure.
- **The settle order** (`settleWithoutLayout`, `settleAfterLayout`, `reevaluateRoot`, the `Settling` enum, the pass counting in `layoutIfNeeded`). It is the sequence across the owners: focus moves, then the reveal, then the arrival, then the port reports, then the key readers. One reader must be able to see that order in one place.
- **Every reconcile.** `settleFocusMove`, the root reconcile after a reveal moved a program's binding, `reevaluateRoot` after port reports: the router answers what changed, the graph builds.
- **`keyReaders`, `declaredKeySnapshot`, and `settleKeyReaders`.** They are named for keys, but `buildNode` and `destroy` write the list, `childEnvironment` reads the snapshot while building, and settling reconciles each reader in place. The graph asks `focusRouter.keyDeclarations(root:)` for the keys and does the rest.
- **`childEnvironment`, `startingViewState`, `reconcilingViewState`.** They read focus while building; they ask `FocusRouter` and stay.
- **`movedScrollEdgeRiders`, the scroll edge hosting, and the place where layout gives a scroll view its port.** They are scrolling by name and layout by what they do: they run inside `measure` and `place`.
- **`routesInput`, `lastDispatch`, `dispatch`, and the top of `route`.** One switch and one record for all routing; `route` keeps the guard, the layout, and the choice of router.
- **The package members tools call** (`focusedIdentity`, `focusOrder`, `hitPath(at:)`, `pointerInterest`, and the rest). They lay out first and then forward, so the harness, the runtime, and the tests keep one object to ask.
- **`handlerKinds`, diagnostics, `dump`, `ScrollPort.stateDescription`, `Rect.union`, `depth(of:)`.** They describe or serve the tree, not input.

## Conclusion

`ViewGraph` splits into three final classes that own their state, `FocusRouter`, `PointerRouter`, and `ScrollSettler`, and keeps building, layout, drawing, the one walk that collects input targets, the order of settling, and every reconcile. Focus and key routing stay together. The routers reach the tree through a root node and a receiver closure handed in on each call, and reach each other only where a press moves focus or a wheel turn is noted. The file falls from 4,043 lines to about 2,000 (estimate). Five steps make the move, each checked by the focused tests and by scenario traces that must not change by a byte.

Three choices are open, each with the alternative:

- The names. `FocusRouter`, `PointerRouter`, `ScrollSettler` say what each does; `GraphFocus`, `GraphPointer`, `GraphScrolling` would say whose they are.
- Port reporting inside `ScrollSettler`. The alternative is to leave `unreportedScrollPorts`, `observedScrollPortObservers`, and their two functions in `ViewGraph`, since reporting ends in a root reconcile; that keeps about sixty lines and two properties of scrolling state in the graph.
- `keyReaders` and `declaredKeySnapshot` in `ViewGraph`. The alternative moves the snapshot into `FocusRouter` with a `declaredKeys` property the graph reads while building; it puts the keys in one place and makes a router hold a result of settling.
