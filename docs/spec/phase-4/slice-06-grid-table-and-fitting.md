---
type: spec
description: 'Slice 6: Grid, Table, and fitting'
---

# Slice 6: `Grid`, `Table`, and fitting

Slice 6 consumes the Phase 2.5 [resolver](slice-02-5-flex-and-splitview-negotiation.md#sharing-a-length-normative) and final SplitView geometry; it does not reopen either allocator. It delivers wrapping rows, `ViewThatFits`, `Grid`, and `Table`.

```swift
public struct Grid<Content: View>: View {
    public init(columns: [GridColumnSize], spacing: Int = 0,
                @ViewBuilder content: () -> Content)
}
public struct GridRow<Content: View>: View {
    public init(@ViewBuilder content: () -> Content)
}
```

Columns resolve once per grid through the shared resolver; row heights are the maximum of each row's children at their resolved column widths. No spanning in v1 — say no now, design spanning later if real applications demand it.

Lip Gloss's `Join`/`Place`/`Compose` vocabulary maps onto existing primitives: `JoinHorizontal` is `HStack(alignment:)`, `Place` is `.frame(width:height:alignment:)`, and `Compose` is `ZStack`. Document that mapping in DocC rather than shipping duplicate APIs.

## Flow layout and `ViewThatFits`

A [wrapping `HStack`](../../design/primitives/stacks.md#wrapping) places its children left to right in source order and starts a new line when the next child would pass the proposed width; each child without `grow` keeps its ideal width, capped at the line width, and is never split or stretched. Picker's radio chips wrap this way and never clip. [`ViewThatFits`](../../design/primitives/view-that-fits.md) holds candidate arrangements in order of preference and shows the first whose ideal size fits the proposal on its tested axes, or the last when none fits; it never places the others. Layout priority is read by the parent, never among candidates or the unannotated children of a wrapping row: `.layoutPriority(_:)` on one of them does nothing, while priority on the `ViewThatFits` or the row itself decides, through the allocation of the enclosing stack, which one keeps its preferred arrangement longer. Priority fitting is therefore one shared mechanism rather than per-component rules. Form's stacked layout, the description layouts of Picker and MultiPicker, LabeledContent's stacked form, and ProgressView's label placement all choose through `ViewThatFits`. `HStack` never wraps, so the stack contract stays unchanged.

## Table

[`Table`](../../design/kinds/table.md) resolves its columns through the fit by priority that status lines and key legends share, rather than creating a competing solver. It consumes [`ScrollIndicator`](../../design/primitives/scroll-indicator.md) output with the same overflow geometry as ScrollView, establishing indicator parity. Its styles (`.plain` by default, `.bordered`, and `.grid`), `.alternatingRowBackgrounds()`, sorting by column identity rather than title, and default row hover are catalog contract. The three styles and the alternating rows are not built: [Tessera 1.0](../../plans/version-1-0.md) decides whether they stay.

## NavigationSplitView is post-1.0

[`NavigationSplitView`](../../design/widgets/navigation-split-view.md) moved out of 1.0 (owner decision, 2026-10-09); 1.0 apps compose multi-column layouts from nested `SplitView`s. Its composition contract (generic role children, controlled visibility, and a responsive role policy over final SplitView negotiation) stays in the catalog until it is scheduled.

## Definition of done for slice 6

1. Grid snapshot tests cover resolved columns, row heights, spacing, clipping, and paint order while proving the shared resolver is the only allocator.
2. [`Table`](../../design/kinds/table.md) uses the shared fit by priority for its columns and has ScrollIndicator parity with ScrollView.
3. Wrapping rows and `ViewThatFits` meet their catalog contracts, and the components that choose between arrangements do so only through `ViewThatFits`.

------------------------------------------------------------------------
