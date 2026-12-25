# ``TesseraLayout/ZStack``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
}

A pile of views that share the same space.

## Overview

@TabNavigator {
    @Tab("Color") {
        ![A box of two reminders with a bright red badge, 2 due, on its top edge.](zstack-badge)
    }
    @Tab("No color") {
        ![The same box without color.](zstack-badge-mono)
    }
    @Tab("ASCII") {
        ![The same box in ASCII.](zstack-badge-ascii)
    }
}

Use a `ZStack` to draw one view over another, as this card draws a badge over its box. Later children are in front:

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "badge")

A child covers only the cells it draws. The spaces around `2 due` are part of its text, so they cut a gap in the border, while the padding after it draws nothing and leaves the corner alone.

### Place the layers

A stack is as wide as its widest child and as tall as its tallest. Smaller children start at the top leading corner unless you pass another ``Alignment``:

@TabNavigator {
    @Tab("Color") {
        ![Three cyan ponds: a nautilus at the top leading corner of the first, an octopus in the center of the second, and a starfish at the bottom trailing corner of the third.](zstack-alignment)
    }
    @Tab("No color") {
        ![The same ponds without color.](zstack-alignment-mono)
    }
    @Tab("ASCII") {
        ![The same ponds in ASCII.](zstack-alignment-ascii)
    }
}

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "layerAlignment")

To put a layer over or under one view without letting it change that view's size, use `overlay(alignment:_:)` or `background(alignment:background:)`.

## Topics

### Creating a pile

- ``init(alignment:content:)``
- ``Alignment``

### Related modifiers

- ``TesseraCore/View/overlay(alignment:_:)``
- ``TesseraCore/View/background(alignment:background:)``
- ``TesseraCore/View/padding(_:)-(Int)``
- ``TesseraCore/View/frame(width:height:alignment:)``
