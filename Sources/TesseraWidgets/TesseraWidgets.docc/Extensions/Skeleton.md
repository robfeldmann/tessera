# ``TesseraWidgets/Skeleton``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "skeleton-card", alt: "A square beside two lines, and three rows of blocks under them.")
}

A placeholder shaped like what is being loaded.

## Overview

![A square beside two short lines, then three rows of blocks, each with a mark at its start and a short block at its end, with a band of light passing over them.](skeleton-page)

Use `Skeleton` while the content of a page is on its way and you know its shape, so that nothing jumps when it arrives:

@Snippet(path: "tessera/Snippets/TesseraWidgets/WaitingViews", slice: "page")

### Pick a shape

![Two lines of blocks, two tiles side by side, and a block three rows high.](skeleton-shapes)

``SkeletonShape/text``, the default, is ragged lines, and `lines(_:)` says how many. ``SkeletonShape/card`` stands for a row of ``Stats``, counted by `tiles(_:)`; ``SkeletonShape/rows`` for the rows of a list or a table, counted by `rows(_:)`; ``SkeletonShape/avatar`` for a portrait with a name; and ``SkeletonShape/block`` fills the room it gets:

@Snippet(path: "tessera/Snippets/TesseraWidgets/WaitingViews", slice: "shapes")

### Keep it still

![The same square and rows as above, drawn in dashes.](skeleton-wire)

`skeletonStyle(_:)` sets the look of every skeleton under it. ``SkeletonStyle/shimmer``, the default, passes a band of light over the blocks, ``SkeletonStyle/pulse`` brightens them every other second, and ``SkeletonStyle/wire`` draws dashes that never move:

@Snippet(path: "tessera/Snippets/TesseraWidgets/WaitingViews", slice: "wire")

Where motion is reduced, the blocks are plain whatever the style. For words that say what is happening, use a ``Shimmer`` or a ``ProgressView``.

## Topics

### Creating a skeleton

- ``init(_:)``
- ``SkeletonShape``
- ``lines(_:)``
- ``rows(_:)``
- ``tiles(_:)``

### Choosing how it looks

- ``SkeletonStyle``
- ``TesseraCore/View/skeletonStyle(_:)``
