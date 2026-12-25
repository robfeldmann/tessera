# ``TesseraLayout/Spacer``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
}

Empty space that grows to fill a row or a column.

## Overview

@TabNavigator {
    @Tab("Color") {
        ![A box titled Tonight with two reminders, their times in cyan against the trailing edge.](spacer-push)
    }
    @Tab("No color") {
        ![The same box without color.](spacer-push-mono)
    }
    @Tab("ASCII") {
        ![The same box in ASCII.](spacer-push-ascii)
    }
}

Put a spacer in an ``HStack`` to push the views after it to the trailing edge, or in a ``VStack`` to push them to the bottom:

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "push")

### Share the space

Several spacers split the room evenly, and the earlier one takes the odd cell. Two of them put a view between the others:

@TabNavigator {
    @Tab("Color") {
        ![A row with Aviary at the start, Apiary in bold between two gaps, and Aquarium at the end.](spacer-share)
    }
    @Tab("No color") {
        ![The same row without color.](spacer-share-mono)
    }
    @Tab("ASCII") {
        ![The same row in ASCII.](spacer-share-ascii)
    }
}

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "share")

### Keep a gap when space runs out

A spacer can shrink to nothing. Give it a `minLength` to keep its neighbors apart, and the text beside it is shortened instead:

@TabNavigator {
    @Tab("Color") {
        ![The same reminder at two widths. The narrow one is cut short with an ellipsis, two columns before the time.](spacer-minimum)
    }
    @Tab("No color") {
        ![The same reminders without color.](spacer-minimum-mono)
    }
    @Tab("ASCII") {
        ![The same reminders in ASCII.](spacer-minimum-ascii)
    }
}

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "minimum")

## Topics

### Creating a spacer

- ``init(minLength:)``

### Related modifiers

- ``TesseraCore/View/layoutPriority(_:)``
- ``TesseraCore/View/flex(_:)``
