# ``TesseraLayout/Background``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "background-card", alt: "A bordered sign, The owl is asleep, over rows of the letter z.")
}

A view with another view drawn behind it.

## Overview

![A rounded box around the words The owl is asleep. The rows around the words are filled with the letter z.](background-sleeping)

Use a background for what belongs behind a view and should be exactly its size: a pattern, a drawing, a note in a corner. Write it with the `background(alignment:background:)` modifier:

@Snippet(path: "tessera/Snippets/TesseraLayout/BackgroundViews", slice: "sleeping")

The view in front decides the size. The background is offered that size and cut off at its edges, so these rows of 80 cells add nothing to the sign. Here `truncationMode(.clip)` cuts them without the `…` that text otherwise ends in.

`Background` is the type that the modifier makes. It has an initializer that takes both views, but you rarely need it: the modifier reads in the order you think, first the view and then what goes behind it.

The front view covers only the cells it draws. A space in a `Text` is drawn, and hides what is behind it, while the cells that padding adds are left as they were. So the words above stand in a clear strip, and the z's show around them.

### Put it in a corner

A background smaller than the view stands at its top leading corner unless you give an `alignment`. To put it in another corner, give the view room with a frame first:

![A rounded box with Octopus in its top left corner and arms: 8 in its bottom right corner.](background-corner)

@Snippet(path: "tessera/Snippets/TesseraLayout/BackgroundViews", slice: "corner")

### Put the padding first

A background is as large as the view you put it on. Put padding before the background and the background fills the padding too. Put it after, and the background is only as large as the words, which cover all of it:

![Two bordered boxes of one size. In the first, slashes surround the word Hare. The second, around the word Goat, is empty.](background-padding)

@Snippet(path: "tessera/Snippets/TesseraLayout/BackgroundViews", slice: "padding")

### Fill it with a color

`background(_:)` takes a color and fills every cell of the view, the padding included:

![A yellow sign with the words Do not feed the heron in the middle.](background-color)

@Snippet(path: "tessera/Snippets/TesseraLayout/BackgroundViews", slice: "color")

The sign sets both its colors as exact RGB values, because a terminal theme decides how `.ansi(.yellow)` looks, and some themes make it too dark to read on. A view inside with a background color of its own keeps it. `style(_:)` with a background color is different: it colors the cells that text is written in, and not the padding around them. A terminal without color shows no fill, so let the words or a border say what the color says.

## Topics

### Creating a background

- ``init(alignment:background:content:)``

### Related modifiers

- ``TesseraCore/View/background(_:)``
- ``TesseraCore/View/background(alignment:background:)``
- ``TesseraCore/View/overlay(alignment:_:)``
