---
kind: primitive
status: ready
swift: []
---

# Padding

`padding` is a stateless layout modifier that reserves empty cells around one child. It reduces the child's proposal by its insets, reports the child's measured size plus those insets, and places the child at the inset origin. It draws nothing, owns no input, and never creates Button-specific content insets; a padded Button label therefore composes as `Button { Text("Save").padding(1) }` to render `[ Save ]`.

## Prior art

- Ratatui `Layout`: `~/Developer/ratatui/ratatui/main/ratatui-core/src/layout/layout.rs` — copy explicit integer-cell constraints and rectangle partitioning. Reject a separate visual chrome concept for ordinary content insets.
- Apple SwiftUI [View.padding](https://developer.apple.com/documentation/swiftui/view/padding(_:)) — copy a composable modifier that changes layout rather than its child's content model.
- Tessera [Slice 2](../../spec/phase-4/slice-02-layout-protocol-and-stacks.md) — `padding` is one public layout modifier; parent-frame clipping remains normative there.
- omp2 has no padding component. Its counterparts are the `pad`, `pad-x`, and `pad-y` attributes ([vocab/lib.rs](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/vocab/src/lib.rs#L25-L30)); `pad="y x"` sets both axes ([props.rs](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/props.rs#L701-L724)), and `Cached` adds the insets around the content together with the border ([component.rs](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/component.rs#L947-L955)). The [translation key](../translation-key.md#b-attributes) makes them `.padding(_:)`, a wrapper node with edge insets rather than a chrome inset (keys B3 and G3): `pad="y x"` is `.padding(EdgeInsets(top: y, leading: x, bottom: y, trailing: x))`. Reject the shared chrome inset: Padding knows nothing of borders, and modifier order puts it inside or outside one.

## Anatomy

A one-cell all-edge inset around `Text("Go")`:

```wireframe 4x3

 Go

```

```text
Callouts (4x3, 0-based):
1. r0, r2, c0, c3 Inset cells -- allocated empty cells owned by Padding; no glyph is drawn.
2. r1 c1-c2 Child region -- child receives origin (1, 1) and its reduced proposal.
```

## Variants

| Configuration                                                      | Insets                             | Behavior                                                 |
| ------------------------------------------------------------------ | ---------------------------------- | -------------------------------------------------------- |
| `.padding()` / `.padding(1)`                                       | top, leading, bottom, trailing = 1 | Default uniform one-cell inset.                          |
| `.padding(n)`                                                      | every edge = `n`                   | Non-negative `n` reserves `2n` cells per axis.           |
| `.padding(EdgeInsets(top: t, leading: l, bottom: b, trailing: r))` | explicit `t`, `l`, `b`, `r`        | Each non-negative edge is independently applied.         |
| Negative inset                                                     | none                               | Rejected by `precondition` before layout; never clamped. |

Nested Padding composes outside-in: each modifier reserves its own cells, reduces the next child proposal, and adds its own insets to the resulting size. There is no margin-collapse rule.

## Sizing

For `Text("Go").padding(1)`, the intrinsic child is `2x1`. Padding subtracts horizontal and vertical inset totals from finite proposals, and proposes at least one cell unless it was offered zero, which asks a view for its least length; it reports the child's measured size plus the totals. A too-small parent allocation is not silently shrunk: the parent assigns its final frame and clipping hides the excess.

| Proposal                                      | Result | Rule                                                                                                                     |
| --------------------------------------------- | ------ | ------------------------------------------------------------------------------------------------------------------------ |
| nil x nil                                     | 4x3    | Ideal is the intrinsic `2x1` child plus one cell on all four edges.                                                      |
| 4x3                                           | 4x3    | Tight fit leaves the child its exact `2x1` reduced proposal.                                                             |
| 1x1                                           | 4x3    | Insets leave no room, so the child is offered `1x1`; intrinsic measurement still reports the uncompressed layout extent. |
| 80x24                                         | 4x3    | Extra proposal does not stretch Padding or its non-flexible Text child.                                                  |
| `Text("Go").padding(1).padding(1)`, nil x nil | 6x5    | Nested layers each add one cell on every edge; there is no margin collapse.                                              |
| `Text("Save").padding(1)`, nil x nil          | 6x3    | A Button may compose this padded label; its style adds brackets, yielding `[ Save ]`.                                    |

Placement offsets the child's absolute origin by `(leading, top)`. Padding's own final frame, rather than the child's intrinsic bounds, is the region inherited by later rendering and hit-testing clipping. This follows the [Slice 2 placement contract](../../spec/phase-4/slice-02-layout-protocol-and-stacks.md).

## Environment

Padding consumes no environment token and has no state model. `EdgeInsets`, alignment, and final allocated frames are layout values supplied by Slice 2, not environment configuration.

## Requirements

- `uniform padding reports child size plus all insets` (sizing: nil x nil).
- `padding reduces a finite child proposal without going negative` (sizing: 1x1).
- `padding rejects negative insets before layout` (variants: Negative inset).
- `padding offsets its child by leading and top insets` (anatomy: Child region).
- `nested padding preserves each inset layer` (sizing: `Text("Go").padding(1).padding(1)`, nil x nil).
- `parent frame clips padded content outside its allocation` (sizing: 1x1).
- `padding inside a button label creates compact interior space` (sizing: `Text("Save").padding(1)`, nil x nil).

### Pointer

- `padding hit testing clips to its own final frame and owns no input` (Sizing; placement: final frame)

## Degradation

Padding has no glyph, style, color, or capability dependency. ASCII-only, `NO_COLOR`, and reduced-color terminals preserve the same integer geometry and clipping.

## Decisions

`EdgeInsets` rejects a negative edge with `precondition` before layout, as fixed by [catalog layout decisions](../../spec/phase-4/slice-02-layout-protocol-and-stacks.md#catalog-layout-decisions). Padding never clamps an invalid inset, so no negative proposal or inverted frame can arise.

Reviewed against the [Phase 4 theses](../../spec/phase-4.md): Padding is a value-type modifier lowered to one wrapper node, its insets are deterministic integer geometry that `dump()` shows, it holds no state, and it touches no terminal capability.

## Inspiration

Use Padding to separate semantic content from structural whitespace. A Button style may draw brackets around a padded label, but it must not duplicate this modifier's geometry.
