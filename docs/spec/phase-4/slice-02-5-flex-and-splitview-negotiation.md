---
type: spec
description: 'Phase 2.5: Final SplitView negotiation'
---

# Phase 2.5: Final SplitView negotiation

This geometry stabilization lands immediately after Slice 2. It ensures that later style, keyboard, and pointer work consume one final SplitView geometry path.

## Sharing a length (normative)

`SpaceResolver` in `TesseraLayout` shares a length out among items that each have an ideal and limits. It is visible to the package only: a program shares room through the stacks, with `Spacer`, `grow`, and `layoutPriority`.

| Item field  | Means                                                        |
| ----------- | ------------------------------------------------------------ |
| `ideal`     | the cells it has when there are neither too many nor too few |
| `floor`     | the fewest cells it shrinks to                               |
| `growthCap` | the most cells it grows to; nil is unbounded                 |
| `priority`  | the higher grows first and shrinks last                      |

With no length to share, every item has its ideal. Otherwise every item starts from its ideal, and:

- Cells left over go to the items of the highest priority in equal parts, each up to its cap, and reach a lower priority only when every item above it is at its cap. Of cells that do not divide evenly, earlier items get one more.
- Cells short are taken from the items of the lowest priority in equal parts, each down to its floor, before a higher priority gives any. Of cells that do not divide evenly, later items give one more.
- A deficit left when all items are at their floors stays in the reported length, and the parent clips the trailing children. No item is negative, and sums saturate at `Int.max`.

`.layoutPriority(_:)` is the one priority API; there is no priority that belongs to a pane alone.

## Final controlled SplitView sizing

```swift
public struct SplitViewPaneSizing: Hashable, Sendable {
    public enum Minimum: ExpressibleByIntegerLiteral, Hashable, Sendable {
        case cells(Int)
        case content
    }

    public init(minimum: Minimum = .cells(0), ideal: Int, defaultIdeal: Int? = nil, maximum: Int? = nil)
}
```

Construction clamps instead of failing: a negative `.cells` minimum is 0, a maximum below it is raised to it, and `ideal` and `defaultIdeal` (which is `ideal` when `nil`) are held between the two; a nil maximum is unbounded. A `.content` minimum is the content's natural size along the axis, measured at every layout and capped at the maximum, and is never stored. Each visible pane lowers this range to the resolver's `floor`, `ideal` (raised to the floor), and `growthCap`. `defaultIdeal` is no resolver field. The child view's existing `layoutPriority` remains separate priority metadata. SplitView reserves one divider cell per adjacent visible pair before resolution. It grows higher-priority panes toward maxima and compresses lower-priority panes toward minima; earliest children receive positive remainder and later children yield compression remainder first.

Collapsed panes retain their complete bound sizing but contribute no resolver item, rect, divider, or hit region. Effective negotiation never writes back to the binding. Keyboard and pointer resizing in later slices update only the adjacent pair's controlled ideals, preserve their pair total whenever both ranges permit, and use the immutable resolved frames from this single geometry path.

## Definition of done for Phase 2.5

1. Table tests cover the resolver's priority, remainder, cap, floor, deficit, and overflow rules.
2. Final SplitView negotiation deletes the static allocator and has exact min/ideal/max, collapse, clipping, resize, and controlled-state tests.
3. Pane-set breakpoints (which panes show at which width) are application policy, not SplitView contract; the SplitView demo carries SplitView's fixtures at the canonical 40x16 and 80x24 sizes.
4. Grid and Table remain Slice 6 consumers of this established geometry rather than pulling their unrelated scope forward.

------------------------------------------------------------------------
