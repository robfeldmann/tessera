# ``TesseraLayout/VStack``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
}

A column of views, from top to bottom.

## Overview

@TabNavigator {
    @Tab("Color") {
        ![A bold heading, Morning rounds, over two reminders, the finished one green.](vstack-column)
    }
    @Tab("No color") {
        ![The same column without color.](vstack-column-mono)
    }
    @Tab("ASCII") {
        ![The same column in ASCII.](vstack-column-ascii)
    }
}

Use a `VStack` to put views one under another. Children sit on neighboring rows and start at the leading edge:

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "column")

### Line up children of different widths

A column is as wide as its widest child. Pass a ``HorizontalAlignment`` to center the narrower ones or move them to the trailing edge:

@TabNavigator {
    @Tab("Color") {
        ![Three columns of two animals each, aligned to the leading edge, the center, and the trailing edge.](vstack-alignment)
    }
    @Tab("No color") {
        ![The same columns without color.](vstack-alignment-mono)
    }
    @Tab("ASCII") {
        ![The same columns in ASCII.](vstack-alignment-ascii)
    }
}

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "columnAlignment")

### Leave blank rows

`spacing` is a number of rows. A terminal has few of them, so the default is none, and one is usually plenty:

@TabNavigator {
    @Tab("Color") {
        ![Two notes about the octopus and its jar, with a blank row between them.](vstack-spacing)
    }
    @Tab("No color") {
        ![The same notes without color.](vstack-spacing-mono)
    }
    @Tab("ASCII") {
        ![The same notes in ASCII.](vstack-spacing-ascii)
    }
}

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "columnSpacing")

A column taller than the terminal is cut off at the bottom. Put it in a scroll view to reach the rest.

## Topics

### Creating a column

- ``init(alignment:spacing:content:)``
- ``HorizontalAlignment``

### Related modifiers

- ``TesseraCore/View/layoutPriority(_:)``
- ``TesseraCore/View/flex(_:)``
- ``TesseraCore/View/padding(_:)-(Int)``
- ``TesseraCore/View/frame(width:height:alignment:)``
