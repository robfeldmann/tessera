# ``TesseraWidgets/TimelineView``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "timeline-card", alt: "A line that reads Octopus at large: 0 s.")
}

A view that draws its content again as time passes.

## Overview

![The line Octopus at large: 42 s.](timeline-clock)

It draws nothing of its own. Use it for whatever changes because time goes by: a clock, a countdown, an age. Your program needs no timer. Give the view a schedule, and it hands its content the time at each beat:

@Snippet(path: "tessera/Snippets/TesseraWidgets/TimelineViews", slice: "clock")

`context.now` is the time since the program's first frame, not the time of day.

### Know how often it draws

With `.every(.seconds(1))` the content is made again once a second, and `.at(_:)` makes it once more at one instant. A change in your program makes it again too. Views with the same interval beat together: the beats are whole multiples of the interval from the first frame, so the first one after a view appears can come sooner than the interval. An interval shorter than a frame a person can see only costs processor time.

A view that is hidden, or scrolled or clipped out of sight, asks for no beats, and shows the present time when it comes back.

### Count from when it appeared

`context.appeared` is when this view first showed, so `now - appeared` is how long it has been there. To start again, give the view a new `id(_:)`. Here the count of meals is the id:

![The line Meals: 1. Last one 90 s ago.](timeline-waiting)

After a press on f, the next meal starts the count again:

![The line Meals: 2. Last one 0 s ago.](timeline-fed)

@Snippet(path: "tessera/Snippets/TesseraWidgets/TimelineViews", slice: "since")

Because the beats do not start when the view does, the seconds shown can be up to one behind.

### Stop it

Give the schedule an end with `until:`. It beats one last time at that instant, so the finished state is drawn, and then asks for nothing more:

![The line Supper in 7 s.](timeline-countdown)

![The line Supper. The goat was early, in bold.](timeline-served)

@Snippet(path: "tessera/Snippets/TesseraWidgets/TimelineViews", slice: "countdown")

The schedule `.none` never beats, for something that is paused. A program chooses it as it chooses any other value, and picks the beats up again when it goes back to `.every`. `reducesMotion()` does not stop a timeline view, since what it shows is content and not decoration.

## Topics

### Creating a timeline view

- ``init(_:content:)``

### Reading the time

- ``TimelineContext``
