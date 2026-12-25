# ``TesseraLayout/HStack``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
}

A row of views, from leading to trailing.

## Overview

@TabNavigator {
    @Tab("Color") {
        ![A reminder in one row: a checkbox, Mist the chameleon, and the time in cyan.](hstack-row)
    }
    @Tab("No color") {
        ![The same row without color.](hstack-row-mono)
    }
    @Tab("ASCII") {
        ![The same row in ASCII.](hstack-row-ascii)
    }
}

Use an `HStack` to put views side by side. Each child takes the width it needs, and `spacing` sets the columns between neighbors. The default is none, so ask for the gaps you want:

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "row")

### Line up children of different heights

A row is as tall as its tallest child. Shorter children start at the top unless you pass another ``VerticalAlignment``:

@TabNavigator {
    @Tab("Color") {
        ![Three boxes, each beside a label: the first label at the top, the second in the center, the third at the bottom.](hstack-alignment)
    }
    @Tab("No color") {
        ![The same rows without color.](hstack-alignment-mono)
    }
    @Tab("ASCII") {
        ![The same rows in ASCII.](hstack-alignment-ascii)
    }
}

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "rowAlignment")

A row never stretches a child to fill its height.

### Share the width

When a row has room to spare, only a child that can grow takes it, such as a ``Spacer``. When there isn't enough room, the row squeezes the children that can shrink, those with the lowest `layoutPriority(_:)` first.

## Topics

### Creating a row

- ``init(alignment:spacing:content:)``
- ``VerticalAlignment``

### Related modifiers

- ``TesseraCore/View/layoutPriority(_:)``
- ``TesseraCore/View/flex(_:)``
- ``TesseraCore/View/padding(_:)-(Int)``
- ``TesseraCore/View/frame(width:height:alignment:)``
