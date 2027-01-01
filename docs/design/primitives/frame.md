---
kind: primitive
status: ready
swift: []
---

# Frame

`frame` is a stateless layout modifier that proposes an explicit or bounded rectangle to one child, reports its own resolved layout size, and places the child inside that rectangle using `Alignment`. It neither draws a border nor changes the child's content. Its final allocated frame is the clipping boundary for non-text geometry in rendering and in [Slice 5](../../spec/phase-4/slice-05-mouse-and-hit-testing.md) hit testing. Text is never clipped by it: Text lays out again at whatever width it gets and wraps or marks its last visible row, per [Text](text.md#row-budget) (owner decision, 2026-10-18).

## Prior art

- Ratatui `Rect`: `~/Developer/ratatui/ratatui/main/ratatui-core/src/layout/rect.rs` — copy explicit integer rectangles and intersection-based clipping. Reject hidden floating point placement.
- Apple SwiftUI [View.frame](https://developer.apple.com/documentation/swiftui/view/frame(width:height:alignment:)) — copy fixed and min/max frame vocabulary with child alignment.
- Tessera [Slice 2](../../spec/phase-4/slice-02-layout-protocol-and-stacks.md) — owns the public overloads, top-leading default, and parent-frame clipping contract.
- omp2 has no frame component. Its counterparts are the `w`, `h`, `min`, and `max` attributes ([vocab/lib.rs](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/vocab/src/lib.rs#L33-L40)). The [translation key](../translation-key.md#b-attributes) maps `w` and `h` to `.frame(width:height:)` and `min` and `max` to `.frame(minWidth:maxWidth:)` (key B2); a percent `w` is a frame of a [fraction](#a-bound-that-is-a-fraction) (key G8). Copy the clamp of a width request into `min...max` ([row.rs](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/row.rs#L91-L104)) and the fixed `h` that replaces the measured height ([component.rs](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/component.rs#L268-L274)). Reject the attribute bag: Frame is one wrapper modifier (key B1), and it adds height bounds and alignment from SwiftUI.

## Anatomy

A fixed `8x3` frame aligns `Text("Go")` at `.bottomTrailing`:

```wireframe 8x3


      Go
```

```text
Callouts (8x3, 0-based):
1. r0-r2 c0-c7 Frame region -- the modifier's resolved rectangle and clipping boundary.
2. r2 c6-c7 Child region -- intrinsic `2x1` child placed by `.bottomTrailing`.
```

## Variants

| Configuration                                                                            | Resolved axis                                                                                                                                                                         | Child proposal and placement                                                                                                                                                            |
| ---------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `.frame(width: w, height: h, alignment: a)`                                              | Each non-nil axis is exactly that non-negative integer.                                                                                                                               | Fixed axes are proposed as the fixed extent; `a` places a smaller child in retained slack.                                                                                              |
| `.frame(minWidth: minW, maxWidth: maxW, minHeight: minH, maxHeight: maxH, alignment: a)` | Each bounded axis clamps the child's extent to its declared non-negative interval.                                                                                                    | A present maximum caps the child proposal, and `.max` caps nothing; see [catalog layout decisions](../../spec/phase-4/slice-02-layout-protocol-and-stacks.md#catalog-layout-decisions). |
| `.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: a)`                        | Each infinite axis is as long as it is offered, and as long as the child where it is offered none; a width is never less than the child's, and neither axis is less than its minimum. | The offer goes to the child, and an infinite height is given to it as a fixed one is, so a column in it shares the rows out; `a` places a smaller child.                                |
| Invalid bounds                                                                           | Rejected before layout.                                                                                                                                                               | Every extent is non-negative; a supplied `min` is no greater than its supplied `max`.                                                                                                   |
| Omitted axis                                                                             | Child's measured axis.                                                                                                                                                                | Frame does not invent stretch on that axis.                                                                                                                                             |

`Alignment` defaults to `.topLeading`; `.top`, `.center`, `.bottomTrailing`, and the other public enum cases select the corresponding integer offset. When slack is odd, leading/top receives the lower coordinate and trailing/bottom receives the remainder. A non-text child larger than its frame keeps its measured extent but is clipped by the frame; Frame does not scale, re-measure, or redistribute it. A Text child is proposed the frame's extent, so it wraps instead of overflowing.

Composition order is observable: `content.padding(1).frame(width: 8)` aligns the padded `content` inside eight cells, while `content.frame(width: 8).padding(1)` adds two outer cells and reports width ten.

| Composition                             | Result | Rule                                                                      |
| --------------------------------------- | ------ | ------------------------------------------------------------------------- |
| `Text("Go").padding(1).frame(width: 8)` | 8x3    | Frame aligns the already-padded `4x3` child inside eight cells.           |
| `Text("Go").frame(width: 8).padding(1)` | 10x3   | Padding adds two outer columns after Frame resolves its eight-cell width. |

## Sizing

For `Text("Go").frame(width: 8, height: 3)`, the child is intrinsically `2x1`; a fixed frame reports its fixed dimensions even when the incoming proposal is narrower. Bounded frames use the validation and proposal rules in [catalog layout decisions](../../spec/phase-4/slice-02-layout-protocol-and-stacks.md#catalog-layout-decisions).

| Proposal                                                           | Result | Rule                                                                                                                                            |
| ------------------------------------------------------------------ | ------ | ----------------------------------------------------------------------------------------------------------------------------------------------- |
| `Text("Go").frame(width: 8, height: 3)`, nil x nil                 | 8x3    | Fixed width and height determine the frame's ideal size.                                                                                        |
| `Text("Go").frame(width: 8, height: 3)`, 8x3                       | 8x3    | Tight proposal equals the fixed frame.                                                                                                          |
| `Text("Go").frame(width: 8, height: 3)`, 3x1                       | 8x3    | Fixed frame retains its size; its parent may later clip its assigned frame.                                                                     |
| `Text("Go").frame(width: 8, height: 3)`, 80x24                     | 8x3    | Extra proposal does not enlarge a fixed frame.                                                                                                  |
| `Text("Go").frame(minWidth: 6)`, nil x nil                         | 6x1    | The two-cell child is raised to the declared minimum.                                                                                           |
| `Text("Go").frame(minWidth: 6, maxWidth: 10)`, 8x1                 | 6x1    | Child remains intrinsic and frame clamps its resolved width inside the valid interval.                                                          |
| `Text("Twelve chars").frame(minWidth: 6, maxWidth: 10)`, nil x nil | 6x2    | The cap is proposed to Text, which wraps at ten cells into `Twelve` and `chars`; the widest row is six cells, inside the interval.              |
| `Text("Go").frame(maxWidth: 4)`, nil x nil                         | 2x1    | Max-only frame proposes its finite cap but does not stretch non-flexible Text.                                                                  |
| `Text("Twelve chars").frame(maxWidth: 4)`, nil x nil               | 4x4    | Max-only frame proposes the cap, never an unconstrained width; Text wraps at four cells into `Twel`, `ve`, `char`, `s`, and nothing is clipped. |
| `Text("Go").frame(width: 12).frame(maxWidth: 4)`, nil x nil        | 4x1    | The fixed inner frame keeps `12x1`; the outer max caps the result at four cells and clips that non-text geometry.                               |
| `Text("Go").frame(maxWidth: 4)`, 3x1                               | 2x1    | A finite parent proposal is capped to the smaller of parent and maximum before child measurement.                                               |

### A bound that is a fraction

A bound can be a fraction of a length, such as `.frame(maxHeight: .fraction(0.5))`. It is a fraction of what the frame's parent offers it before siblings share the room out, less what the views in between keep for themselves, and it is taken once. Half of a screen of 20 rows is 10 rows alone, in a stack beside other views, or in a frame around it, and 9 rows inside a border.

| Parent                                               | The fraction is of                                                                                 |
| ---------------------------------------------------- | -------------------------------------------------------------------------------------------------- |
| A stack, a card, a border, padding, or another frame | The room of that parent, less its edges.                                                           |
| A pane of a split view                               | The pane.                                                                                          |
| A layer                                              | The surface, also where the layer is cut to the room beside its owner.                             |
| A scroll view                                        | Along an axis that scrolls there is no length, so the bound does nothing; across it, the viewport. |
| A `Layout` of a program                              | What the layout offers that child when the layout is offered its own whole room.                   |

A program's `Layout` needs to do nothing for this. Where a fraction lies inside it, it is measured once more, at the lengths its own fractions are of, and the last length it offers a child along each axis is the one that child's fractions are of. An offer of 0, of no length or of `.max` asks how far the child can shrink or grow, so it does not count. So a layout that keeps two rows, halves its width, or offers a fixed height gives a fraction the same length in a stack as on its own. Along an axis where it offers a child no other length, the fraction is of the layout's own room. A child it places without measuring takes the fraction of the size it is placed with.

## Alignment fixtures

| Alignment fixture                    | Child frame | Rule                                                          |
| ------------------------------------ | ----------- | ------------------------------------------------------------- |
| fixed `8x3`, `.bottomTrailing`, `Go` | `(6,2) 2x1` | Bottom-trailing placement matches the anatomy's Child region. |
| fixed `6x2`, `.center`, `Go`         | `(2,0) 2x1` | One odd slack cell goes to trailing and one to bottom.        |

## Environment

Frame consumes no environment token and has no state model. Alignment is a Slice 2 layout value, not a style or environment token.

## Requirements

- `fixed frame reports its declared dimensions` (sizing: `Text("Go").frame(width: 8, height: 3)`, nil x nil).
- `fixed frame remains its declared size under a narrow proposal` (sizing: `Text("Go").frame(width: 8, height: 3)`, 3x1).
- `bounded frame raises an undersized child to its minimum` (sizing: `Text("Go").frame(minWidth: 6)`, nil x nil).
- `bounded frame proposes its maximum to Text, which wraps inside the interval` (sizing: `Text("Twelve chars").frame(minWidth: 6, maxWidth: 10)`, nil x nil).
- `max-only frame forwards a finite capped proposal` (sizing: `Text("Go").frame(maxWidth: 4)`, nil x nil).
- `max-only frame wraps an oversized Text at the cap instead of clipping it` (sizing: `Text("Twelve chars").frame(maxWidth: 4)`, nil x nil).
- `bounded frame caps an oversized non-text child at its maximum and clips it` (sizing: `Text("Go").frame(width: 12).frame(maxWidth: 4)`, nil x nil).
- `fills the space between a title and a footer with its border` (variants: infinite maximum).
- `shares a row equally and leaves a fixed neighbor its width` (variants: infinite maximum).
- `is as tall as the tallest view of a row offered no height` (variants: infinite maximum).
- `is as tall as its view when it is offered no height` (variants: infinite maximum).
- `keeps one row of its view in a column that is too short` (variants: infinite maximum).
- `frame rejects inverted or negative bounds before layout` (variants: Invalid bounds).
- `frame aligns an undersized child inside retained slack` (alignment fixture: fixed `8x3`, `.bottomTrailing`, `Go`; anatomy: Child region).
- `odd centered slack assigns the extra cell to trailing and bottom` (alignment fixture: fixed `6x2`, `.center`, `Go`).
- `padding and frame preserve modifier order` (composition fixtures: `Text("Go").padding(1).frame(width: 8)` and `Text("Go").frame(width: 8).padding(1)`).
- `a fraction is of what the parent offers, once` (A bound that is a fraction).
- `a fraction in a program's layout is of what the layout offers of its whole room` (A bound that is a fraction).

### Pointer

- `frame clips hit testing of a non-text child to its final allocated frame` (Overview; Sizing: bounded frame)

## Degradation

Frame draws no glyphs and consumes no style or terminal capability. Its integer sizing, alignment, and clipping remain unchanged in ASCII-only and no-color modes.

## Decisions

Frame validation and bounded-axis proposal rules are fixed in [catalog layout decisions](../../spec/phase-4/slice-02-layout-protocol-and-stacks.md#catalog-layout-decisions): invalid bounds trap before layout, and a max-only axis sends a finite capped proposal to its child. An infinite maximum fills (2026-12-30), as SwiftUI's does. It is a value of `FrameLimit`, a type of its own, and not of `Extent`: an `Extent` is also a label's width and a pane's size, where infinity says nothing, and it goes to a host, which would need the case too. `Int.max` stays a limit that limits nothing. A height is taken exactly as offered, so a column short of rows cuts the frame before a neighbor with a height of its own, but not below its minimum or one row of a view that has any.

Reviewed against the [Phase 4 theses](../../spec/phase-4.md): Frame is a value-type modifier lowered to one wrapper node, its sizing and alignment are deterministic integer math that `dump()` shows, it holds no state, and it touches no terminal capability.

## Inspiration

Frame is allocation and alignment, not decoration. Borders, backgrounds, and hit-target policy are separate later composition layers.
