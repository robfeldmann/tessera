# ``TesseraLayout/Divider``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
}

A line one cell thick between views.

## Overview

@TabNavigator {
    @Tab("Color") {
        ![Two notes from the day shift and the night shift, with a horizontal line between them.](divider-rule)
    }
    @Tab("No color") {
        ![The same notes without color.](divider-rule-mono)
    }
    @Tab("ASCII") {
        ![The same notes in ASCII.](divider-rule-ascii)
    }
}

Put a divider between the children of a ``VStack`` to draw a line across it:

@Snippet(path: "tessera/Snippets/TesseraLayout/AdaptiveViews", slice: "rule")

### Divide a row

The stack around a divider decides its direction, so the same `Divider()` stands upright in an ``HStack``:

@TabNavigator {
    @Tab("Color") {
        ![Two columns of animals, Day and Night, with a vertical line between them.](divider-upright)
    }
    @Tab("No color") {
        ![The same columns without color.](divider-upright-mono)
    }
    @Tab("ASCII") {
        ![The same columns in ASCII.](divider-upright-ascii)
    }
}

@Snippet(path: "tessera/Snippets/TesseraLayout/AdaptiveViews", slice: "upright")

### Limit its length

A divider is as long as the space it is offered, which can be more than its neighbors use. In a tall container, an upright divider runs all the way down. Give the stack a `frame(width:height:alignment:)` to stop it sooner.

A divider draws in the style around it, so `foreground(_:)` colors it.

## Topics

### Creating a divider

- ``init()``

### Related modifiers

- ``TesseraCore/View/frame(width:height:alignment:)``
- ``TesseraCore/View/padding(_:)-(Int)``
