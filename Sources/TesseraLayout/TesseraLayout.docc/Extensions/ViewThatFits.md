# ``TesseraLayout/ViewThatFits``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
}

A choice between arrangements of the same content, made by the space there is.

## Overview

@TabNavigator {
    @Tab("Color") {
        ![Three boxes, each narrower than the last. The first says Feed the octopus at 9:00, the second Octopus at 9:00, and the third only 9:00.](fits-wording)
    }
    @Tab("No color") {
        ![The same boxes without color.](fits-wording-mono)
    }
    @Tab("ASCII") {
        ![The same boxes in ASCII.](fits-wording-ascii)
    }
}

A terminal can be any size, and people resize it while your app runs. List the versions of a view from the one you like best to the one that needs the least room, and a `ViewThatFits` shows the first that fits:

@Snippet(path: "tessera/Snippets/TesseraLayout/AdaptiveViews", slice: "wording")

If none fits, it shows the last, so end with one that still makes sense when it is cut short.

### Change the arrangement

The versions don't have to be text. This one puts the same facts in a row where there is room, and in a column where there isn't:

@TabNavigator {
    @Tab("Color") {
        ![Two boxes titled Octopus. The wide one lists mood, arms, and jars opened in a row, and the narrow one lists them in a column.](fits-arrangement)
    }
    @Tab("No color") {
        ![The same boxes without color.](fits-arrangement-mono)
    }
    @Tab("ASCII") {
        ![The same boxes in ASCII.](fits-arrangement-ascii)
    }
}

@Snippet(path: "tessera/Snippets/TesseraLayout/AdaptiveViews", slice: "arrangement")

### Test one direction

A version fits when its content fits without wrapping or being cut. By default both the width and the height have to fit. Pass `in: .horizontal` when only the width matters, as it does above.

The choice is made again each time the layout changes. `layoutPriority(_:)` on a version has no effect, because their order is their priority.

## Topics

### Creating a choice

- ``init(in:content:)``

### Related modifiers

- ``TesseraCore/View/frame(width:height:alignment:)``
- ``TesseraCore/View/layoutPriority(_:)``
