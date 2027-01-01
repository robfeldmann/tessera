# ``TesseraWidgets/Elapsed``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "elapsed-card", alt: "Three times after their names: 2h 15m, 2:30, and 7.5s.")
}

A running timer, for how long something has taken or, stopped, how long it took.

## Overview

![Three rows: Koala's nap 2h 15m, Seal's swim 2:30, and Breakfast took 7.5s.](elapsed-times)

Use `Elapsed` beside work that is going on. Give it the time that has passed already, and it counts on from there:

@Snippet(path: "tessera/Snippets/TesseraWidgets/WaitingViews", slice: "times")

``ElapsedFormat/short``, the default, reads like a sentence, with tenths under a minute. ``ElapsedFormat/clock`` reads like a stopwatch. The time stands at the right of seven cells, so what follows it does not move while it counts.

### Start again

An age that is another one than the last starts the count again from it. The same age leaves the count running, so a timer that stays at age zero does not restart when the next run begins. Give each run its own identity:

@Snippet(path: "tessera/Snippets/TesseraWidgets/WaitingViews", slice: "again")

### Stop it

`Elapsed(stopped:)` stands at the time something took and asks for no ticks. A running timer keeps counting where motion is reduced, since the time is content.

The words for the units are `Wording.units`, and the mark before the tenths is `Wording.decimalSeparator`.

## Topics

### Creating a timer

- ``init(_:)``
- ``init(stopped:)``

### Choosing how it reads

- ``format(_:)``
- ``ElapsedFormat``
