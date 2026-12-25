# ``TesseraLayout/Flex``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
}

A row or a column whose children say how much space they take.

## Overview

@TabNavigator {
    @Tab("Color") {
        ![Two boxes side by side: a narrow one titled Due, and a wide one titled Chameleon that fills the rest.](flex-panels)
    }
    @Tab("No color") {
        ![The same boxes without color.](flex-panels-mono)
    }
    @Tab("ASCII") {
        ![The same boxes in ASCII.](flex-panels-ascii)
    }
}

In a stack, views take the size of their content. Use a `Flex` when you want to decide the sizes yourself, such as a fixed sidebar beside a panel that fills the rest. Each child names its rule with `flex(_:)`:

@Snippet(path: "tessera/Snippets/TesseraLayout/AdaptiveViews", slice: "panels")

### Choose a rule

| Rule | Cells the child takes |
| --- | --- |
| ``FlexConstraint/length(_:)`` | Exactly this many. |
| ``FlexConstraint/percentage(_:)``, ``FlexConstraint/ratio(_:_:)`` | A part of the whole, after spacing. |
| ``FlexConstraint/max(_:)`` | What its content needs, up to a limit. |
| ``FlexConstraint/min(_:)`` | What its content needs, but at least this many, and it can grow. |
| ``FlexConstraint/fill(_:)`` | What its content needs, plus a share of what is left over. |

A child without a rule takes what its content needs and shares what is left over, unless the `Flex` wraps.

### Share what is left over

The number in ``FlexConstraint/fill(_:)`` is a weight. It divides only the cells left after every child has the size its content needs, so weights of 1 and 3 don't make one child three times as wide as the other:

@TabNavigator {
    @Tab("Color") {
        ![Two tanks side by side. The second is wider than the first, but not three times as wide.](flex-weights)
    }
    @Tab("No color") {
        ![The same tanks without color.](flex-weights-mono)
    }
    @Tab("ASCII") {
        ![The same tanks in ASCII.](flex-weights-ascii)
    }
}

@Snippet(path: "tessera/Snippets/TesseraLayout/AdaptiveViews", slice: "weights")

Here each tank needs 12 cells. Of the 23 left over, the first gets 6 and the second gets 17.

### Wrap onto more lines

Pass ``FlexWrap/wrap`` to start a new line when a child doesn't fit. Add space between the lines with ``FlexWrap/wrap(lineSpacing:)``:

@TabNavigator {
    @Tab("Color") {
        ![Nine animal names as cyan tags, flowing over three lines.](flex-wrap)
    }
    @Tab("No color") {
        ![The same tags without color.](flex-wrap-mono)
    }
    @Tab("ASCII") {
        ![The same tags in ASCII.](flex-wrap-ascii)
    }
}

@Snippet(path: "tessera/Snippets/TesseraLayout/AdaptiveViews", slice: "wrap")

## Topics

### Creating a flexible layout

- ``init(_:spacing:alignment:wrap:content:)``

### Configuring the layout

- ``FlexConstraint``
- ``FlexAlignment``
- ``FlexWrap``

### Related modifiers

- ``TesseraCore/View/flex(_:)``
- ``TesseraCore/View/layoutPriority(_:)``
- ``TesseraCore/View/frame(width:height:alignment:)``
