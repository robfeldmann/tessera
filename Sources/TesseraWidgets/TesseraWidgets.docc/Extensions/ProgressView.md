# ``TesseraWidgets/ProgressView``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "progress-card", alt: "Three bars with their titles: one a quarter full, one nearly empty in orange, one full in green.")
}

How far a task has got, as a bar with its title, or a turning glyph while the end is unknown.

## Overview

![Three bars, each followed by its title: Otters fed a quarter full, Hay stored a tenth full in the warning color, and Gates shut full in the success color.](progress-bars)

Use `ProgressView` when a person waits for something the program is doing. Give it the value and the total in whatever you count, such as 3 of 12 otters, or a fraction of 1:

@Snippet(path: "tessera/Snippets/TesseraWidgets/WaitingViews", slice: "bars")

A value outside 0 to the total fills nothing or everything, and a total that is not above zero fills nothing. A `tone` colors the fill; `.neutral` and no tone draw it in the accent color. The bar takes the width that the title leaves, so bars whose titles differ in length have tracks of different lengths.

### Wait without knowing how long

![Three titles, each after a small glyph: braille dots before Looking for the tortoise, three dots before Counting frogs, and a circling dot before Asking the owl.](progress-unknown)

Leave the value out, or pass `nil` until you know it, and a glyph turns in the bar's place. `spinnerStyle(_:)` picks how it turns:

@Snippet(path: "tessera/Snippets/TesseraWidgets/WaitingViews", slice: "unknown")

The glyph never gives way to the title, which wraps under itself. Where motion is reduced the glyph stands still and asks for no ticks, and one that is scrolled out of sight asks for none either.

To put the shape of what is coming on the screen, use a ``Skeleton``.

## Topics

### Creating a progress view

- ``init()``
- ``init(_:)``
- ``init(value:total:)``
- ``init(_:value:total:)``

### Choosing how it turns

- ``SpinnerStyle``
- ``TesseraCore/View/spinnerStyle(_:)``
