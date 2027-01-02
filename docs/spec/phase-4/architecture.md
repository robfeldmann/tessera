---
type: spec
description: 'Architecture: three layers, four passes'
---

# Architecture: three layers, four passes

```text
                ┌──────────────────────────────────────────────┐
   declarative  │ App views: value types, body, modifiers      │  app-owned state
                └──────────────────┬───────────────────────────┘
                                   │ 1. update pass (body evaluation + reconciliation)
                ┌──────────────────▼───────────────────────────┐
   explicit     │ ViewGraph: RuntimeNode tree                  │  identity, NodeState,
                │  • 2. layout pass (propose → size → place)   │  frames, focus,
                │  • 3. render pass (RenderRegion → Buffer)    │  handlers, environment
                └──────────────────┬───────────────────────────┘
                                   │ 4. present (session draw transaction)
                ┌──────────────────▼───────────────────────────┐
   substrate    │ TesseraTerminal: Frame/Buffer → damage       │  bytes, modes,
                │ renderer → ANSIEncoder → PlatformIO          │  lifecycle
                └──────────────────────────────────────────────┘
```

Input flows the opposite direction and never bypasses the graph:

```text
PlatformIO bytes → InputParser → InputEvent → graph.dispatch(event)
  → Tab/Shift-Tab move focus, or focused view → its ancestors → a view declaring the key
  → that view's receive(described event) → app mutates its own state
  → unrouted input → Application.apply → graph.update() → passes 2–4 on the next draw
```

Each pass is synchronous and pure-ish over the tree:

1. **Update** re-evaluates the root view value and reconciles it against the existing node tree. Output: an updated tree plus `needsLayout`/`needsRender` flags.
2. **Layout** runs top-down proposals and bottom-up sizes through the `Layout` protocol, then assigns each node an absolute `Rect`. Phase 4 keeps this deliberately simple: any `needsLayout` triggers a full relayout from the root, memoized per pass, and a changed leaf that keeps its size sets none ([performance posture](performance-posture.md)). Terminal trees are small; partial relayout is a Phase 5 performance-pass option, not a correctness feature.
3. **Render** walks the tree painter's-algorithm order and draws every node in sight into a clipped `RenderRegion` over the frame's `Buffer`. Phase 4 repaints everything in sight each frame, and skips what is out of sight ([performance posture](performance-posture.md)); minimal terminal output is already guaranteed by the Phase 2 buffer-diff renderer, so skipping more is an optimization, not a requirement.
4. **Present** is Phase 2's existing draw transaction: buffer diff → damage → bytes.

This split is the transparency story: correctness lives in simple full passes plus the buffer diff; cleverness is opt-in later and always observable via diagnostics.

## Where the description is read

On a described surface the same three layers and the first two passes run unchanged: every step runs update and then layout over the whole tree. In place of present, the walk of [the kind layer](the-kind-layer.md#slots) reads each described node's description, the render pass draws only the opaque cells nodes into rows at the surface's width, and the `TesseraTern` emitter sends the described tree through swift-tern-sdk. Input from a described surface enters as a wire event that the emitter turns into a described event for one node, the same event a kind makes of the key or pointer input the graph routes to it in cells, so both surfaces change app state through the kind's one event path.

## Implementation order

The catalog and the kind pages own each kind's contract. Kinds land in groups that each end in a demo page, and each group brings the substrate its kinds need, under the rule in [Prerequisites and scheduling](prerequisites-and-scheduling.md).
