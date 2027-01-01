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

`spacing` is a number of rows, or a name such as `.sm`. A name leaves fewer rows in a column than columns in a row: `.sm` is one row here, and two columns in an ``HStack``. A terminal has few rows, so the default is none, and one is usually plenty:

![Two notes about the octopus and its jar, with a blank row between them.](vstack-spacing)

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "columnSpacing")

A column taller than the terminal is cut off at the bottom. Put it in a scroll view to reach the rest.

### Fill the screen with panes

![A feeding plan: two bordered panes of the same width, which reach down to the last line.](vstack-fill)

A frame whose `maxWidth` or `maxHeight` is ``FrameLimit/infinity`` takes all the space it is offered along that axis. Two of them side by side share the width equally, however long their texts are:

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "columnFill")

The frame's `alignment` places the view in it. Write `border()` after the frame to draw it around all the space. In a scroll view, which offers no height, the frame is as tall as its view, or as the tallest view of the row it is in. Views that share a column get equal heights too, except that one with more lines than its share takes the rows it needs while there are any.

A sibling with `grow(_:)` takes the spare room instead of the frame. What a `Card` or a `Section` holds fills its width but not its height, and a view in a row that wraps keeps its own width.

### Use the rows that are left

![Night log at the top, a note at the bottom, and two blank rows between.](vstack-justify)

A column is as tall as its children, so there are rows to spare only when you give it a height. With `justify(_:)`, `.between` puts them between the children, and `.end` above them all:

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "columnJustify")

A child with `grow(_:)` takes the rows to spare, again only in a column that has a height, such as one from a `frame` with a `height` or a `minHeight`; a `maxHeight` in rows gives none, and one of ``FrameLimit/infinity`` gives all it is offered. The column around your whole screen is offered the height of the terminal but not given it, so write `.frame(minHeight: .fraction(1))` on it to share out every row.

A ``Spacer`` or a scroll view that scrolls up and down needs no frame, because it also fills a height that is only offered. A spacer above the last child is enough to move that child to the bottom of the screen.

Growing gives a child rows; whether it fills them is up to the child. A `VStack` does, and a `Box` does when what it holds does. A text, a `Card`, or an ``HStack`` stays as tall as its content, at the top of its rows, and so does a border around it. To draw the border around all the rows, give what is inside it the height, as in `.frame(minHeight: .fraction(1)).border().grow()`. `grow(_:)` comes last, because a border hides it from the column.

### Keep a footer in sight

![A list of animals to count, cut off after four of them, over a last line that says 0 of 6 counted.](vstack-footer)

To hold a line of keys, a message field, or a title in place while a list scrolls, add it to the list with `safeAreaInset(edge:alignment:spacing:content:)`. The inset stands on the last rows, or on the first with an `edge` of `.top`, and the list ends where it begins:

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "columnFooter")

An inset that reaches the edge of the terminal window also keeps toasts and windows that open at that edge off its rows. A line that is only the last child of a column does not.

The view and its inset are together no taller than they need. A list or a scroll view that scrolls up and down fills the window, so its inset is on the last row. Give any other view a `maxHeight` of ``FrameLimit/infinity`` before the inset.

## Topics

### Creating a column

- ``init(alignment:content:)``
- ``init(alignment:spacing:content:)``
- ``HorizontalAlignment``

### Holding a view at an edge

- ``TesseraCore/View/safeAreaInset(edge:alignment:spacing:content:)``

### Related modifiers

- ``TesseraCore/View/layoutPriority(_:)``
- ``TesseraCore/View/padding(_:)-(Int)``
- ``TesseraCore/View/frame(width:height:alignment:)``
- ``TesseraCore/View/frame(minWidth:maxWidth:minHeight:maxHeight:alignment:)-(_,FrameLimit?,_,_,_)``
