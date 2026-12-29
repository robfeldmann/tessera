# ``TesseraLayout/Box``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "box-card", alt: "A box titled Feeding time around three reminders.")
}

A ring around its content, with an optional title in its top edge.

## Overview

![A rounded box titled Feeding time around three reminders, the first one checked.](box-titled)

Use a box to set a group of views apart and give the group a name. A box draws its ring in the surrounding theme's border role, keeps one column of padding inside each side, and stacks its children from top to bottom. A title that is a plain string goes to `init(title:border:content:)`, which comes with `TesseraWidgets`:

@Snippet(path: "tessera/Snippets/TesseraLayout/BoxViews", slice: "titled")

### Choose a border

A box is rounded unless you pass another ``BorderStyle``. Every style but ``BorderStyle/custom(_:)`` has an ASCII form, which the box draws where the terminal can't show the lines. Those forms can look alike, so don't let a border alone carry meaning.

@TabNavigator {
    @Tab("Unicode") {
        ![Three titled boxes side by side: Dawn with a rounded border, Noon with a heavy one, and Dusk with a double one.](box-borders)
    }
    @Tab("ASCII") {
        ![The same three boxes, whose borders look alike in ASCII.](box-borders-ascii)
    }
}

@Snippet(path: "tessera/Snippets/TesseraLayout/BoxViews", slice: "borders")

### Style the title

A title is a view, so it can carry its own style. It starts out bold in the theme's primary role, and whatever you set on it wins:

@TabNavigator {
    @Tab("Color") {
        ![A box whose title, Overdue, is red.](box-styled-title)
    }
    @Tab("No color") {
        ![The same box without color, its title bold.](box-styled-title-mono)
    }
}

@Snippet(path: "tessera/Snippets/TesseraLayout/BoxViews", slice: "styledTitle")

Some terminals show no color. The word `Overdue` still says what the red does.

### When space runs out

A title stays on one line. When the top edge is too narrow for it, the title is truncated at its end, a plain string after a whole word where it can, and a box shorter than two rows, or with no room for a character and the truncation mark, drops it.

### Scroll inside a box

A scroll view that overflows takes a column for its indicator. Inside a box a `ScrollView` doesn't have to: the box draws the thumb on its own right edge, and the content keeps the column. `scrollIndicatorPlacement(.border)` asks the same of a list or a table.

@TabNavigator {
    @Tab("Unicode") {
        ![A box titled Night rounds around a scrolling list, with a thick thumb on the box's right edge.](box-scroll-border)
    }
    @Tab("ASCII") {
        ![The same box in ASCII.](box-scroll-border-ascii)
    }
}

With `.reserved`, the indicator stays inside the ring:

![The same box with the indicator in a column of its own, just inside the right edge.](box-scroll-reserved)

@Snippet(path: "tessera/Snippets/TesseraLayout/BoxViews", slice: "scroll")

The ring's own edge is the track, so the box shows a thumb only while there is more to scroll to.

## Topics

### Creating a box

- ``init(border:content:)``
- ``init(border:content:title:)``

### Choosing a border

- ``BorderStyle``
- ``BorderGlyphs``

### Related modifiers

- ``TesseraCore/View/border(_:_:)``
- ``TesseraCore/View/padding(_:)-(Int)``
- ``TesseraCore/View/frame(width:height:alignment:)``
- ``TesseraCore/View/background(alignment:background:)``
- ``TesseraCore/View/overlay(alignment:_:)``
