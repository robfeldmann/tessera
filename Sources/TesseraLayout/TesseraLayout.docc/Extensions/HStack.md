# ``TesseraLayout/HStack``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "hstack-card", alt: "A checkbox, Mist the chameleon, and the time, in one row.")
}

A row of views, from leading to trailing.

## Overview

![A reminder in one row: a checkbox, Mist the chameleon, and the time.](hstack-row)

Use an `HStack` to put views side by side. Each child takes the width it needs, and `spacing` sets the space between neighbors, as a number of columns or as a name such as `.sm`. The default is none, so ask for the gaps you want:

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "row")

### Line up children of different heights

A row is as tall as its tallest child. Shorter children are centered within the row unless you pass another ``VerticalAlignment``. A row that is the whole screen stands at the top of it:

![Three boxes, each beside a label: the first label at the top, the second in the center, the third at the bottom.](hstack-alignment)

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "rowAlignment")

### Make the children equally tall

![Two boxes of the same height, with blank rows under what they hold. Owl holds one line, and Hare holds three.](hstack-stretch)

A frame with a `maxHeight` of ``FrameLimit/infinity`` takes all the height the row is offered. In a scroll view, which offers none, it is as tall as the tallest child. A box is as tall as what it holds, so the frame goes inside it, and inside every box that should be as tall as the others:

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "rowStretch")

For panes that fill the screen between a title and a footer, see ``VStack``.

### Share the width

When a row has room to spare, only a child that can grow takes it. ``Spacer`` always can, `grow(_:)` lets any other view, and so does a frame with a `maxWidth` of ``FrameLimit/infinity``, as long as no sibling has `grow(_:)`, which takes all the room:

![A box titled Due, 12 columns wide, and a box titled Chameleon that takes the rest of the row.](hstack-grow)

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "grow")

Children that grow start from their own width and share only what is left. To divide as much of the row as possible by weight, give them a `basis` of 0. Each then starts from the least width it can have:

![Two boxes in one row, Tank 1 and Tank 2, the second about twice as wide.](hstack-weights)

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "weights")

Write `grow(_:)` after `border()`, because a border hides it from the row. In a column, a row that grows takes the rows but stays as tall as its tallest child; see ``VStack``.

When there isn't enough room, the row squeezes the children that can shrink, those with the lowest `layoutPriority(_:)` first.

### Move the space between the children

![Three feeding times, the first at the leading edge, the last at the trailing edge, and equal gaps between.](hstack-justify)

`justify(_:)` places the children in the width that is left: `.between` spreads them across it, and `.end` moves them all to the trailing edge.

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "rowJustify")

### Go on to another line

![Nine animal tags in three lines, with a blank row between the lines.](hstack-wrap)

`wrap(_:)` moves the children that don't fit to a new line. Lines are half the spacing apart, because a cell is about twice as tall as it is wide:

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "wrap")

## Topics

### Creating a row

- ``init(alignment:content:)``
- ``init(alignment:spacing:content:)``
- ``VerticalAlignment``

### Related modifiers

- ``TesseraCore/View/layoutPriority(_:)``
- ``TesseraCore/View/padding(_:)-(Int)``
- ``TesseraCore/View/frame(width:height:alignment:)``
