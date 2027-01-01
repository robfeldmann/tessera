# ``TesseraWidgets/Shimmer``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "shimmer-card", alt: "The words Waking the sloth, gently, with a band of light over part of them.")
}

A label with a band of light passing over it, for a message that says work is going on.

## Overview

![The words Waking the sloth, gently, with a few of the letters lit brighter than the rest.](shimmer-label)

Use `Shimmer` for a short line about what the program is doing, where a bar would have nothing to measure:

@Snippet(path: "tessera/Snippets/TesseraWidgets/WaitingViews", slice: "label")

The text wraps as ``Text`` does, and the band is a column over every row. It passes once in two seconds. Where motion is reduced the text stands still in its own colors.

`shimmerStyle(_:)` sets how the band moves: ``ShimmerStyle/classic``, the default, travels to the end and starts again from the left, and ``ShimmerStyle/kitt`` bounces back and forth.

## Topics

### Creating a shimmer

- ``init(_:)``

### Choosing how it moves

- ``ShimmerStyle``
- ``TesseraCore/View/shimmerStyle(_:)``
