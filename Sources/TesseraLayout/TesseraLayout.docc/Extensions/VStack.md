# ``TesseraLayout/VStack``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "vstack-card", alt: "A bold heading over two reminders.")
}

A column of views, from top to bottom.

## Overview

![A bold heading, Morning rounds, over two reminders, the first one checked.](vstack-column)

Use a `VStack` to put views one under another. Children sit on neighboring rows and start at the leading edge:

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "column")

### Line up children of different widths

A column is as wide as its widest child. Pass a ``HorizontalAlignment`` to center the narrower ones or move them to the trailing edge. They line up within the column, also where its parent is wider. To center the column itself, stand it between two spacers in a row:

![Three columns of two animals each, aligned to the leading edge, the center, and the trailing edge.](vstack-alignment)

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "columnAlignment")

### Leave blank rows

`spacing` is a number of rows. A terminal has few of them, so the default is none, and one is usually plenty:

![Two notes about the octopus and its jar, with a blank row between them.](vstack-spacing)

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "columnSpacing")

A column taller than the terminal is cut off at the bottom. Put it in a scroll view to reach the rest.

## Topics

### Creating a column

- ``init(alignment:content:)``
- ``init(alignment:spacing:content:)``
- ``HorizontalAlignment``

### Related modifiers

- ``TesseraCore/View/layoutPriority(_:)``
- ``TesseraCore/View/flex(_:)``
- ``TesseraCore/View/padding(_:)-(Int)``
- ``TesseraCore/View/frame(width:height:alignment:)``
