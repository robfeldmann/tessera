---
type: spec
description: Identity model
---

# Identity model

Identity is the part of SwiftUI people debug by superstition. Tessera writes it down.

A node's identity is its **path of slots from the root**:

```swift
public struct NodeIdentity: Hashable, Sendable, CustomStringConvertible {
    // conceptually: [Slot]
}

enum Slot: Hashable, Sendable {
    case body                 // composite view → its body
    case index(Int)           // position in a TupleView / fixed container
    case id(AnyHashable)      // ForEach element, keyed by the element's id
    case branch(Bool)         // if/else: true and false branches are DIFFERENT identities
    case explicit(AnyHashable) // .id(_:) modifier resets the path below it
}
```

The rules, exhaustively:

1. **Structural by default.** A view's identity is where it sits in its parent's children. Reordering siblings reorders identities.
2. **`ForEach` is always keyed.** Elements identify by `Identifiable` id or an explicit `id:` key path. Moves preserve node state; there is no index-keyed `ForEach` over non-identifiable data without an explicit key path.
3. **`if`/`else` branches are distinct.** Switching branches destroys the old subtree (and its `NodeState`) and builds the new one. Same as SwiftUI, but stated.
4. **`.id(_:)` resets identity.** Changing the value tears down and rebuilds the subtree. This is the explicit "reset this widget" lever. The explicit value is scoped by the structural path above it; duplicate `.id("row")` values in different parents are distinct, not aliased globally.
5. **Type change is identity change.** If the view type at a slot differs from last update, the old node is discarded.
6. **Identity loss is observable.** The graph can report created/destroyed node counts per update (`graph.statistics`), and `graph.dump()` prints every node's identity path, so "why did my text field lose its cursor" is answerable by looking.

On a described surface each described node also has a wire id. The emitter derives it by calling swift-tern-sdk's `SurfaceRegions.childID`, never by restating its rule: the parent's wire id and then the node's `key` prop, or, without one, the node's index among its siblings on the wire. A `ForEach` element's key is the protocol's `key` for its node, so a keyed node keeps its wire id across a move as it keeps its node state. An unkeyed node's wire id follows its position on the wire, not its identity: it changes when a sibling before it appears or goes, as when an `if` before it switches on, though the node keeps its identity; and a node whose identity was reset at the same position, by `.id(_:)` or a type change, takes the old node's wire id. The app's ids and the emitter's positions share one namespace, so the app's win: when a sibling's key is an unkeyed node's position, or a slot's name, the unkeyed node or the slot is sent `0#1`, `aside#1`, with the smallest number from 1 that no sibling's key uses, and the keyed node's wire id stays what its element's id gives it. A wire event names a wire id, and the emitter delivers it to the node that held that id in the last frame it sent ([the emitter](the-kind-layer.md#the-emitter)).
