---
type: spec
description: Phase 4 performance posture
---

# Phase 4 performance posture

- Budgets (same spirit as Phase 2 Slice 4): full update+layout+render of a 200-node tree at 200×50 in well under a frame at 60 Hz on a laptop; `statistics` records pass durations and work counters so regressions are measurable, not vibes.
- A node keeps what it measured at each proposal until it is marked for layout, and marking clears every ancestor, so a move of a scroll view measures nothing that has not changed.
- A changed leaf that keeps its size lays out nothing. Most changes, such as a counter going from 1 to 2, move nothing, and laying the page out for them costs battery and heat even where the frame is within its budget.
  - The rule: the graph asks the changed leaf for its size again at each proposal it was measured at. When every answer is the same, the leaf is marked for render and not for layout, and all that follows a layout still runs: focus, reveals, ticks, and input targets. These questions are not counted in `statistics.measurements`, which counts what a layout measures, and they are bounded: a leaf that keeps more than eight sizes is not asked, and the page is laid out, which drops them.
  - The page is laid out as before when the leaf tells the layouts around it more than its size (a layout value, the rows it takes itself, a fraction, an edge of a scroll view, a layout mark, a pane).
  - For a view that is never placed, such as a choice `ViewThatFits` passes over, `dump()` may show an older `proposal=` and `measured=` than it would had every change been laid out.
  - `Tests/TesseraWidgetsTests/PaintInSightTests.swift` holds that frames, picture, focus, and ticks are the same as when every change is laid out.
- The deliberate simplicities — full relayout once anything can move, full repaint into the buffer, existential reconciliation — are recorded here as the future optimization surface (dirty-subtree layout, render skipping with overlap analysis, reconciler devirtualization, `@inlinable` audit). None of them may be taken early without a benchmark showing the simple pass missing budget, and any optimization must preserve the same `dump()`/`statistics` observability.
- The paint pass skips what is out of sight. The bound: a frame in which one spinner cell changes takes a median under 1 ms in a release build, however many lines a log beside it keeps.
  - The rule: each view knows the range of its children from the first to the last that draws a cell, or holds one that does, and the paint pass visits only that range. The walk that ends a layout finds it from the clips of the leaves, not from the frames or the clips of the views around them, since a view can be drawn beyond its parent's frame. A pane counts even when it draws nothing, since the lines around it take their colour from where the focused one is.
  - Between the first and the last child in sight every child is visited, so a view out of sight between two in sight costs a visit. It is not drawn.
  - What is in sight is repainted whole. Layout, reconciliation, ticks, hover, the described tree, and `dump()` cover every view.
  - What a frame costs at 120×40 on an M5 Max, timed without the harness: a median of 0.58 ms with one spinner cell changing beside a log of 250 lines, 0.59 ms beside one of 1,000 lines, and 0.52 ms on a page of 886 views that are all in sight. `Tests/TesseraWidgetsTests/PaintInSightTests.swift` holds that the picture is the same as when every view is visited.
- General animation (transitions and interpolated presentation values) is not Phase 4; only the clock-driven motion views above are. If it lands later, app/model state jumps to the destination, presentation state is derived from an explicit animation record and deterministic clock, and tests sample the presentation values. A terminal runtime has no Core Animation render server, so it must not promise off-main-thread animation smoothness.
