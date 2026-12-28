---
type: spec
description: Motion views and the tick requirement
---

# Motion views and the tick requirement

Phase 4 has one motion path. A motion view works out its frame from the clock and stores no timer: the indeterminate [`ProgressView`](../../design/kinds/progress.md) spinner draws frame `(now / interval) mod frames.count`. It declares a tick requirement, so whoever drives the graph knows when to redraw. The rules every kind that moves follows are in [motion](../../design/tokens.md#motion).

## The clock

The clock is zero at the first frame and counts from it. The graph owns it and the environment holds it as an object, so a tick invalidates nothing by itself. Reading the clock subscribes to nothing; only a requirement brings the next frame. For that reason the reading is not public, and a program gets the time together with the ticks, from `TimelineView`.

## The tick requirement

```swift
public enum TickRequirement: Equatable, Sendable {
    case none
    /// Every multiple of the interval, counted from time zero, ending with one beat at `until`.
    case every(Duration, until: Duration? = nil)
    /// One wake-up at an instant.
    case at(Duration)
}
```

- **Who is asked.** The walk that collects the input targets also collects the requirement of every node that is not hidden and either has a cell in sight or is a view with a body whose frame has no cells. A view with cells that are all scrolled or clipped away asks for nothing; a view under a layer still does. A view with a body and no cells, such as one that is empty until its instant or one that only holds a layer open, has nothing to clip away, so it ticks while nothing hides it. A leaf of no cells asks for nothing, since time never changes its size.
- **When the host wakes.** At the earliest instant any of them asks for. No common interval is worked out. With no requirement the host waits for input alone, and the process sleeps. `TimelineContext` has no public initializer, so a program's test cannot build one.
- **How a schedule ends.** `every(_:until:)` beats once more at `until`, whether or not that is a multiple of the interval, so a program always draws its finished state (owner decision, 2026-12-27). The last beat may follow the one before it by less than the interval.
- **What a tick does.** It sets the clock, draws the leaves whose instant has come, and evaluates again the views with a body whose instant has come. The root is not evaluated and `apply` is not called. A host that wakes late advances once, to the present; the beats it missed are skipped.
- **On a described surface** the host wakes for any requirement that is left, and sends the page again when a tick changes it. The motion kinds, [`elapsed`](../../design/kinds/elapsed.md), [`rate`](../../design/kinds/rate.md) and the [toast](../../design/kinds/toast.md) ask for none there, since the surface counts for itself; each reads from the environment which sort of surface it is on ([cells nodes](the-kind-layer.md#cells-nodes)). A program's `TimelineView` does ask.
- **In tests** the clock stands at zero until the test sets it. Nothing sleeps.

## Time in a program

`TimelineView` is the one way a program reads time:

```swift
public struct TimelineView<Content: View>: View {
    public init(
        _ schedule: TickRequirement,
        @ViewBuilder content: @escaping (TimelineContext) -> Content
    )
}

public struct TimelineContext {
    /// The time since the first frame.
    public var now: Duration { get }
    /// The time at which this view appeared.
    public var appeared: Duration { get }
}
```

The content is evaluated at each beat of the schedule. Because the time comes with the schedule, no view can draw a time that stands still. `appeared` starts again when the view gets a new `id(_:)`, so "since the retry" needs no timer in the model: it is `now - appeared`.

## Motion off

A person turns motion off for every Tessera program with the environment variable `TESSERA_REDUCE_MOTION`, which the host reads at the start. A program sets it for a view and everything in it with a modifier, which wins over the variable:

```swift
extension View {
    public func reducesMotion(_ reducesMotion: Bool = true) -> some View
}
```

With motion off, no kind asks for ticks to decorate: a spinner keeps its first frame, a shimmer and a skeleton have no band, and a rate goes to its value at once. `Elapsed`, `TimelineView` and a toast still get theirs, because there the change is the content.
