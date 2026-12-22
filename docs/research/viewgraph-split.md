---
type: research
observed: 2026-12-21
status: resolved
description: 'How ViewGraph splits into types that own their state: focus and keys, the pointer, and scrolling'
---

# Splitting ViewGraph by owner of state

## Question

`ViewGraph` serves six concerns: building, layout, drawing, focus and key routing, the pointer, and scrolling. How are they divided into types that each own their state, while `ViewGraph` keeps building, layout, and drawing? Extension files do not answer it: an extension in another file reaches a stored property only when the property stops being `private`, which opens the state to the whole module.

The code is in `Sources/TesseraCore/Runtime/`. What is marked as inference was read from the code and not observed running.

## Findings

- **Few values cross the concerns:** where focus is, the press being held, whether a held press put a reveal off, and whether a wheel turn was taken since the last reveal. Everything else they share is a field of `RuntimeNode` (`frame`, `clip`, `isHidden`, `hitBounds`, `isHitTarget`, `isScrolledByUser`, `needsFocusUpdate`), which layout and the collection walk write and routing reads. The node tree is the medium.
- **Routing never reconciles.** `ViewGraph.receive(_:at:view:)` hands an event to a view, keeps the changed view on the node, and notes the node in `stateChangedNodes`; the bodies run later, from `update()` or `layoutIfNeeded()`. Every reconcile that focus or scrolling brings about happens between routing calls. So a router needs the tree and a way to hand an event to a view, and nothing else of the graph.
- **One walk after each layout serves every concern.** `collectInputTargets` collects the focus order, the view that captures input, the pointer interest, and the views that ask for presses outside them, writes each node's `isHitTarget` and `hitBounds`, tells each `SizeAwareView` its geometry, and notes the scroll ports to report. The tests that read `inputWalkVisits` (`FocusRoutingTests`, `PointerRoutingTests`, `KeyBindingTests`) pin its cost at one visit per node. It must stay one walk.
- **Focus and key routing are one concern.** Every key decision reads the focus chain, the focus order, or the capturing view.
- **The owners are classes.** A struct held in a property of the graph would turn each mutating call into a modify access to that property for the length of the call. The calls run view and program code (`receive`, a scroll view's binding, a port observer), so a read of the same property from inside one would trap at run time, with nothing at compile time to catch it. In a final class each access to a stored property is instantaneous.

## The types

Three final classes, each in its own file and internal to `TesseraCore`, with every stored property `private` or `private(set)`. `ViewGraph` holds them as `private let focusRouter`, `pointerRouter`, and `scrollSettler`, assigned in its designated initializer before it builds the root, because building asks whether a view draws its focus. Nothing outside `ViewGraph.swift` reaches an instance, so an internal entry point opens nothing to the module.

**Isolation.** None, as `ViewGraph` and `RuntimeNode` have none: nonisolated, not `Sendable`, confined by whoever owns the graph. Nothing in them is `async`.

**Reaching the tree.** A router is handed, on each call that needs them, the root node and a non-escaping closure that hands an event to a view:

```swift
/// Hands an event to a view of a node and answers whether the view took it.
typealias EventReceiver = (DescribedEvent, RuntimeNode, any DescribedView) -> EventDisposition
```

`ViewGraph` passes `rootNode` and its own `receive(_:at:view:)`. No router holds the graph, a protocol of it, or a stored closure: a back reference would let a router call anything, a protocol would make the graph's private members internal, and a stored closure would allocate and keep the graph alive in a cycle. The page's root is passed on each call and never kept, since `reconcile` can replace it. `FocusRouter` keeps the root nodes of the open layers that take focus, only to tell one layer from the next, until the walk after the layer closed. The nodes a router does keep (the focused node, the focus order, the capturing view, the view holding a press) are replaced by the next collection or dropped through `forget(_:)` when `destroy` runs.

**Between the routers.** `PointerRouter` is made with the other two, because a press moves focus and a wheel turn is noted for both. `FocusRouter` and `ScrollSettler` know no other type; `ViewGraph` passes `ScrollSettler` the focused view and whether a press holds the reveal as arguments. There is no cycle of references.

### `FocusRouter`

It stores where focus is (`identity`, `node`, `slot`), what focus moves through (`order`, `orderBeforeUserScroll`, `scrolledIntoOrder`, `userScrolledSinceWalk`), what a move owes (`arrival`, `settlingNodes`, `changesSinceUpdate`, `stepChanges`), the view that captures input (`capturer`), the open layers with the view each gives focus back to (`scopes`), the view remembered in each region and the region to restore (`regionFocus`, `restoring`), and its count of `walkVisits`. The three properties about a user's scroll decide only which view takes default focus, so they are focus state, though a wheel turn writes them.

| Entry point                                              | Called from                                                                                                                        |
| -------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------- |
| `drawsFocus(_:)`                                         | `childEnvironment`, while building                                                                                                 |
| `forget(_:)`                                             | `destroy`                                                                                                                          |
| `collect(_:_:isFocusable:preferring:userScrolled:into:)` | the walk, for a visible described view that is not inert                                                                           |
| `collectUnseen(_:into:)`                                 | the walk, for a node that is neither visible nor inert                                                                             |
| `adopt(_:placingDefault:)`                               | `refreshInputTargets`; answers whether focus changed, which the graph counts in `statistics.focusChanges`                          |
| `hasSettlingNodes`, `takeSettlingNodes()`                | `settleFocusMove`, which sorts the nodes by depth and reconciles them                                                              |
| `takeArrival()`                                          | `sendFocusArrival`, which hands the event it answers to `receive`                                                                  |
| `takeChangesSinceUpdate()`                               | `update`                                                                                                                           |
| `route(_:key:root:page:receive:)`                        | `route`, for a key or a paste, after the graph lays out                                                                            |
| `keyOffers(for:root:page:)`, `keyDeclarations(root:)`    | the package functions of the same names and `settleKeyReaders`; the graph keeps the `routesInput` guard and the layout before them |
| `focus(_:)`, `advance(_:cause:)`, `beginStep()`          | the package functions `focus(_:)`, `advanceFocus(_:)`, `beginStep()`                                                               |
| `move(to:cause:)`, `isInOrder(_:)`                       | `PointerRouter`, for a press                                                                                                       |
| `noteUserScroll(of:)`                                    | `PointerRouter`, for a wheel turn; itself, for a program key a scroll view takes                                                   |

`FocusRouter.Targets` is what one walk collects for it. Its fields are `fileprivate`, so only `FocusRouter` reads or writes them. `adopt` holds the whole decision that follows a walk: the new order, the change of the capturing view and what it owes, and the default placement when focus is nowhere or its view left the order.

A focus change made in a walk is counted by the graph through the answer of `adopt`; one made by `move(to:cause:)` is counted in `changesSinceUpdate`, which the next update takes. The private `changeFocus(to:cause:)` under both only answers whether focus moved.

### `PointerRouter`

It stores the press being held (`capture`), the last press (`lastPress`), what the views ask for (`interest`, `outside`), its count of `walkVisits`, and the two other types.

| Entry point                                                                                    | Called from                                                                        |
| ---------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------- |
| `route(_:_:at:on:receive:)`                                                                    | `route`, for a mouse event, after the graph lays out                               |
| `holdsReveal`                                                                                  | `revealFocus`                                                                      |
| `heldButton`, `dropPress()`                                                                    | `route`, for a mouse event outside a layer that takes the keys                     |
| `endRevealHold()`                                                                              | `route`, for a paste or a key that is not a release                                |
| `forget(_:)`                                                                                   | `destroy`                                                                          |
| `Targets.collect(_:asking:)`, `Targets.noteWheel()`, `Targets.noteLayer()`                     | the walk                                                                           |
| `follow(_:)`                                                                                   | `route`, for a press outside a layer, which no view gets                           |
| `adopt(_:surface:)`                                                                            | `refreshInputTargets`; drops the held press when no view asks for pointer input    |
| `interest`, `captureIdentity`, `hitPath(at:on:)`, `pressEvent(at:to:on:)`, `nearPress(at:on:)` | the package members for the same questions, which lay out first where they need to |

A `PointerSurface` says what an event at one cell can reach: the views under one root, the owner of an open layer alone, or none. `ViewGraph` chooses it in `pointerSurface(at:)`, so the router knows no layers.

Hit testing reads `hitBounds` and `isHitTarget` from the nodes, which the walk in `ViewGraph` writes; it writes nothing to the tree.

### `ScrollSettler`

It stores what the last reveal found and what is owed (`lastReveal`, `revealIsOwed`, `focusTookInput`, `wheelTurnedSinceReveal`) and the ports to report (`unreportedPorts`, `observedObservers`).

| Entry point                           | Called from                                                                            |
| ------------------------------------- | -------------------------------------------------------------------------------------- |
| `revealFocus(identity:node:isHeld:)`  | `revealFocus` in the graph; answers whether a port moved through the program's binding |
| `revealIsOwed`                        | `settleWithoutLayout`                                                                  |
| `noteDispatch(_:focused:)`            | `dispatch`                                                                             |
| `notePressBegan()`, `noteWheelTurn()` | `PointerRouter`                                                                        |
| `beginCollection()`, `collect(port:)` | `refreshInputTargets` and the walk, the latter only when the graph routes input        |
| `reportPorts()`                       | `reportScrollPorts` in the graph; answers whether the program ran                      |
| `unreportedPortCount`                 | `update` and `layoutIfNeeded`, into `statistics`                                       |

Revealing the focused view and reporting ports share no stored property. They are one type because both act on scroll ports from the frames of the layout just finished, both run from the same settle sequence, and a fourth type for the reporting would be all interface.

## The shared values

| Value                                                        | Owner                                                               | How another concern reaches it                                                                                                                                                                                                           |
| ------------------------------------------------------------ | ------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Where focus is                                               | `FocusRouter`                                                       | `identity` and `node`, read by the graph for view state, diagnostics, and the reveal; `drawsFocus(_:)` for the environment. Only `FocusRouter` writes it, through its private `changeFocus`; `PointerRouter` asks with `move(to:cause:)` |
| The focus order                                              | `FocusRouter`                                                       | `order`, read by the graph for `focusOrder` and `dump`; `isInOrder(_:)` for a press                                                                                                                                                      |
| The capturing view                                           | `FocusRouter`                                                       | Private to it; the graph sees it only through `drawsFocus(_:)`                                                                                                                                                                           |
| The press being held                                         | `PointerRouter`                                                     | `captureIdentity` for tools; `holdsReveal` for the reveal; `endRevealHold()` and `forget(_:)` to end it from outside                                                                                                                     |
| The reveal a held press put off                              | `ScrollSettler`                                                     | `revealIsOwed`, read by `settleWithoutLayout`; set and cleared only in `revealFocus`, which is told `isHeld`                                                                                                                             |
| Whether the wheel turned since the last reveal               | `ScrollSettler`                                                     | Written through `notePressBegan()` and `noteWheelTurn()`; never read outside                                                                                                                                                             |
| Whether the focused view took the last event                 | `ScrollSettler`                                                     | Written through `noteDispatch(_:focused:)`; never read outside                                                                                                                                                                           |
| Frames, clips, hit bounds, a port's offset and size          | `RuntimeNode` fields, written by layout and the walk in `ViewGraph` | Read from the node. A scroll offset is written only through the view's own `wheel(_:)` and `scroll(to:)`                                                                                                                                 |
| Whether a node is visible, and whether the wheel can move it | `RuntimeNode`                                                       | `isVisible` and `takesWheel`, computed from its fields                                                                                                                                                                                   |
| Whether the user moved a port last                           | `RuntimeNode.isScrolledByUser`                                      | Set by `FocusRouter.noteUserScroll(of:)`, cleared by the reveal's moves and by the walk when a port stops overflowing                                                                                                                    |
| Whether the graph routes input                               | `ViewGraph.routesInput`                                             | Passed as an effect: the graph does not call a router's `route`, passes `placingDefault: routesInput` to `adopt`, passes a `nil` identity to `revealFocus`, and skips `collect(port:)`                                                   |

## What ViewGraph keeps

- **The collection walk** (`refreshInputTargets`, `collectInputTargets`, `tellLaidOut`). It writes `isHitTarget` and `hitBounds` on every node, tells each `SizeAwareView` its geometry before anything reads the view, and feeds three owners in one pass. Giving it to one router would make that router the writer of layout results and the caller of the other two. The graph walks and hands each router its share.
- **`receive(_:at:view:)`.** It looks like routing, but it writes `stateChangedNodes` and `inputTargetsAreStale`, which decide what is reconciled and when the walk runs again.
- **The settle order** (`settleWithoutLayout`, `settleAfterLayout`, `reevaluateRoot`, the `Settling` enum, the pass counting in `layoutIfNeeded`). It is the sequence across the owners: focus moves, then the reveal, then the arrival, then the port reports, then the key readers. One reader must be able to see that order in one place.
- **Every reconcile.** The routers answer what changed; the graph builds. The graph's `revealFocus` asserts that no layout is pending when it starts, so `layoutIsPending` at its end says whether the reveal itself left one.
- **`keyReaders`, `declaredKeySnapshot`, and `settleKeyReaders`.** They are named for keys, but `buildNode` and `destroy` write the list, `childEnvironment` reads the snapshot while building, and settling reconciles each reader in place.
- **`childEnvironment`, `startingViewState`, `reconcilingViewState`.** They read focus while building; they ask `FocusRouter`.
- **`movedScrollEdgeRiders`, the scroll edge hosting, and the place where layout gives a scroll view its port.** They are scrolling by name and layout by what they do: they run inside `measure` and `place`.
- **`routesInput`, `lastDispatch`, `dispatch`, and the top of `route`.** One switch and one record for all routing; `route` keeps the guard, the layout, and the choice of router.
- **The package members tools call** (`focusedIdentity`, `focusOrder`, `hitPath(at:)`, `pointerInterest`, and the rest). They lay out first and then forward, so the harness, the runtime, and the tests keep one object to ask. `inputWalkVisits` is the sum of the walk's own count and the two routers' counts.
- **`handlerKinds`, diagnostics, `dump`, `ScrollPort.stateDescription`, `Rect.union`, `depth(of:)`.** They describe or serve the tree, not input.

## Hover

`PointerRouter` holds what the pointer rests on: a node, and the number its view gives the part under the pointer, since many kinds draw their rows or titles in one leaf. It also holds the pointer's last position. `route` sets both from the chain it finds for the event; `adopt(_:surface:)` finds the chain again after a layout, which can move a view from under a pointer that did not move, or open a layer over it; `forget(_:)` drops the node when it is destroyed. The position stays private: `adopt` takes a function from a position to a `PointerSurface`, which `ViewGraph` answers from `pointerSurface(at:)` and which is asked only while there is a position. So nothing here knows about layers, and the view a press would reach is the one that is hovered.

The nodes whose drawing changes go to the graph the way focus hands over its own: `takeSettlingNodes()`, which `ViewGraph.settleHover()` drains and brings up to date in place. `childEnvironment` asks `pointerRouter.hoveredPart(of:)` beside `focusRouter.drawsFocus(_:)`. Until the pointer has moved over a tree that asks for hover there is no position, so a layout finds nothing again and `inputWalkVisits` counts nothing more. A move no view and no program takes runs `updateHover()` instead of `update()`: the root is not evaluated.

## Where the next pieces attach

**A layer above the page that takes focus and gives it back.** A layer is a second root beside the page, with no parent, in a list `ViewGraph` holds, laid out in the page's pass loop. The walk over the input targets visits the page and then each layer, tells `FocusRouter.Targets` where each one that takes focus starts (`beginScope`), and walks everything under the topmost one as inert. `FocusRouter.adopt`, the one place that decides what a capture's arrival and departure do to focus, compares the layers it was told of with those it knows, by root node, and holds the identity that focus returns to. Routing keys takes the root to read and hit testing takes a `PointerSurface`, so `ViewGraph` chooses both and `PointerRouter` knows no layers. The views that ask for presses outside them (`outside`) stay as they are, for a view inside the page such as `Confirm`.

**Text editing keys.** In `FocusRouter.route`, whose stages are in one function: capture, Tab, the focus chain, declared keys, program keys. An editor's keys arrive on the focus chain as described events, as typed text does (`isAnsweredBeforeProgram`). A key an editor must take before the graph, such as Tab, is one rule in three functions of `FocusRouter`: `route`, `keyOffers`, and `isAnsweredBeforeProgram`. Keeping the caret in sight needs nothing new: a view that moves its `revealRect` on an event it took is revealed through every port, which `ScrollSettler.noteDispatch` records. A terminal cursor drawn at the caret is drawing, so `ViewGraph` reads `focusRouter.node` when it renders.

## Keeping behaviour and cost

**Traces show a change of behaviour.** A trace is one JSON line per step with the dispatch record (stage, path, handler), the focus moves, the state, the nodes, the drawn rows, and the step's cost: bodies evaluated, bytes, measurements, placements, and renders. It carries no durations, and two runs of one build over `Examples/Scenarios` give identical files. A change to these types that is meant to change nothing leaves this `diff` empty:

```sh
mise run dev:run Examples/Scenarios --trace /tmp/traces/before
mise run dev:run Examples/Scenarios --trace /tmp/traces/after
diff -r /tmp/traces/before /tmp/traces/after
```

The focused tests, which hold the pinned walk counts, are:

```sh
swift test --filter 'FocusRouting|PointerRouting|KeyBinding|Reveal|ScrollPort|ScrollView|LegendKeys|LaidOutSize|StepTests|WrappedList|NodeStateLifetime|Diagnostics'
```

**Rules that keep the calls cheap and safe:**

- The receiver closure is not escaping, so it allocates nothing: a press of Tab, which hands it to `FocusRouter.route`, makes no allocation in a release build, and a routed key, a wheel notch and a move make as many as before the state had owners of its own. Pass `receive(_:at:view:)` itself; do not wrap it in a second closure, and never store it.
- Hand `Targets` to `adopt` by value once per walk and do not use it afterwards. `takeSettlingNodes()` swaps the list with an empty one, so the buffer moves out. `order` and `stepChanges` are read through `private(set)` properties, which share the buffer and copy nothing.
- Do not pass `statistics` or a router's property `inout` into a router; answer a value and let the owner write it. Refuse `inout` access to a router's stored property held across a call that can run view code, which would trap when that code reads the property.
- `childEnvironment` runs for every node reconciled and calls `drawsFocus(_:)` for a focusable view; `destroy` calls two `forget(_:)` per node. Keep each a few comparisons.

Release builds of `tessera run --timing`, eight runs each, alternating between a `ViewGraph` that holds all of this code in one file and this one, on a Mac that was also doing other work, show no slowdown:

| Scenario                             | Single file, seconds: fastest, median | Split, seconds: fastest, median |
| ------------------------------------ | ------------------------------------- | ------------------------------- |
| Scroll demo, 1,080 wheel notches     | 2.51, 2.85                            | 2.46, 2.77                      |
| Deploy dashboard, 160 presses of Tab | 2.48, 2.78                            | 2.41, 2.56                      |

Runs of one build differ by up to 40 %, more than the builds differ from each other, so the table rules out a large slowdown, not a small one.

## Conclusion

`ViewGraph` keeps building, layout, drawing, the one walk that collects input targets, the order of settling, and every reconcile. Three final classes own the rest of the state: `FocusRouter`, `PointerRouter`, and `ScrollSettler`. Focus and key routing stay together. The routers reach the tree through a root node and a receiver closure handed in on each call, and reach each other only where a press moves focus or a wheel turn is noted.

Three choices have an alternative that was weighed:

- **The names.** `FocusRouter`, `PointerRouter`, and `ScrollSettler` say what each does; `GraphFocus`, `GraphPointer`, and `GraphScrolling` would say whose they are.
- **Port reporting inside `ScrollSettler`.** It could sit in `ViewGraph`, since reporting ends in a root reconcile; that would keep two properties of scrolling state in the graph.
- **`keyReaders` and `declaredKeySnapshot` in `ViewGraph`.** Moving the snapshot into `FocusRouter`, with a `declaredKeys` property the graph reads while building, would put the keys in one place and make a router hold a result of settling.
