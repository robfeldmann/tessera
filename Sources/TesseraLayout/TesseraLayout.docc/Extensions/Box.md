# ``TesseraLayout/Box``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
}

A ring around its content, with an optional title in its top edge.

## Overview

@TabNavigator {
    @Tab("Color") {
        ![A rounded box titled Feeding time around three reminders: the first green, the second magenta.](box-titled)
    }
    @Tab("No color") {
        ![The same box without color, its title still bold.](box-titled-mono)
    }
    @Tab("ASCII") {
        ![The same box drawn with plus signs, hyphens, and bars.](box-titled-ascii)
    }
}

Use a box to set a group of views apart and give the group a name. A box draws its ring in the surrounding theme's border role, keeps one column of padding inside each side, and stacks its children from top to bottom:

@Snippet(path: "tessera/Snippets/TesseraLayout/BoxViews", slice: "titled")

### Choose a border

A box is rounded unless you pass another ``BorderStyle``. Every style but ``BorderStyle/custom(_:)`` has an ASCII form, which the box draws where the terminal can't show the lines. Those forms can look alike, so don't let a border alone carry meaning.

@TabNavigator {
    @Tab("Color") {
        ![Three titled boxes side by side: Dawn with a rounded border, Noon with a heavy one, and Dusk with a double one.](box-borders)
    }
    @Tab("No color") {
        ![The same three boxes without color.](box-borders-mono)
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
        ![A box whose title, Overdue, is bright red.](box-styled-title)
    }
    @Tab("No color") {
        ![The same box without color, its title bold.](box-styled-title-mono)
    }
    @Tab("ASCII") {
        ![The same box drawn in ASCII.](box-styled-title-ascii)
    }
}

@Snippet(path: "tessera/Snippets/TesseraLayout/BoxViews", slice: "styledTitle")

### When space runs out

A title stays on one line. When the top edge is too narrow for it, the title is truncated at its end, and a box shorter than two rows, or with no room for a character and the truncation mark, drops it.

### Scroll inside a box

A scroll view that overflows takes a column for its indicator. Inside a box it doesn't have to: with `scrollIndicatorPlacement(.border)`, the box draws the thumb on its own right edge, and the content keeps the column.

@TabNavigator {
    @Tab("Color") {
        ![A box titled Night rounds around a scrolling list, with a thick thumb on the box's right edge.](box-scroll-border)
    }
    @Tab("No color") {
        ![The same box without color.](box-scroll-border-mono)
    }
    @Tab("ASCII") {
        ![The same box in ASCII.](box-scroll-border-ascii)
    }
}

By default, or with `.reserved`, the indicator stays inside the ring:

@TabNavigator {
    @Tab("Color") {
        ![The same box with the indicator in a column of its own, just inside the right edge.](box-scroll-reserved)
    }
    @Tab("No color") {
        ![The same box without color.](box-scroll-reserved-mono)
    }
    @Tab("ASCII") {
        ![The same box in ASCII.](box-scroll-reserved-ascii)
    }
}

@Snippet(path: "tessera/Snippets/TesseraLayout/BoxViews", slice: "scroll")

The ring's own edge is the track, so the box shows a thumb only while there is more to scroll to.

## Topics

### Creating a box

- ``init(title:border:content:)``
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
