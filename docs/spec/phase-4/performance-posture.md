---
type: spec
description: Phase 4 performance posture
---

# Phase 4 performance posture

- Budgets (same spirit as Phase 2 Slice 4): full update+layout+render of a 200-node tree at 200×50 in well under a frame at 60 Hz on a laptop; `statistics` records pass durations and work counters so regressions are measurable, not vibes.
- The deliberate simplicities — full relayout, full repaint into the buffer, existential reconciliation — are recorded here as the future optimization surface (dirty-subtree layout, render skipping with overlap analysis, reconciler devirtualization, `@inlinable` audit). None of them may be taken early without a benchmark showing the simple pass missing budget, and any optimization must preserve the same `dump()`/`statistics` observability.
- Taken: the paint pass skips what is out of sight. The licence is a log of 1,000 lines with 30 in sight, whose frame took a median of 3.83 ms with one spinner cell changing, against a bound of 1 ms.
  - The rule: each view knows the range of its children from the first to the last that draws a cell, or holds one that does, and the paint pass visits only that range. The walk that ends a layout finds it from the clips of the leaves, not from the frames or the clips of the views around them, since a view can be drawn beyond its parent's frame. A pane counts even when it draws nothing, since the lines around it take their colour from where the focused one is.
  - Between the first and the last child in sight every child is visited, so a view out of sight between two in sight costs a visit. It is not drawn.
  - What is in sight is still repainted whole. Layout, reconciliation, ticks, hover, the described tree, and `dump()` are found as before, for every view.
  - The numbers: with the frame timed without the harness, the spinner frame of 1,000 lines fell from a median of 2.31 to 0.59 ms, and that of 250 lines from 0.86 to 0.58 ms, so its cost no longer grows with the log. A page with nothing out of sight takes 0.52 ms, from 0.54. `Tests/TesseraWidgetsTests/PaintInSightTests.swift` holds that the picture is the same as when every view is visited.
- General animation (transitions and interpolated presentation values) is not Phase 4; only the clock-driven motion views above are. If it lands later, app/model state jumps to the destination, presentation state is derived from an explicit animation record and deterministic clock, and tests sample the presentation values. A terminal runtime has no Core Animation render server, so it must not promise off-main-thread animation smoothness.
