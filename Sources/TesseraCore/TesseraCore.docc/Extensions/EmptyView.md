# ``TesseraCore/EmptyView``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "emptyview-card", alt: "Two boxes. The one that uses EmptyView has one blank row between its lines, the one with empty text has three.")
}

Nothing: a view that draws no cells and takes no room.

## Overview

![Two boxes about a chameleon. With EmptyView, one blank row separates the name from the food. With an empty text, three rows do.](emptyview-gap)

Use `EmptyView` where the code must return a view and there is nothing to show, such as the case of a `switch` in which all is well:

@Snippet(path: "tessera/Snippets/TesseraCore/NothingViews", slice: "warning")

The chameleon is at home, so `Warning` is nothing at all. The stack doesn't even leave its spacing around it. An empty `Text` is different: it is a row with nothing written on it, and the stack puts its spacing above and below, as in the second box:

@Snippet(path: "tessera/Snippets/TesseraCore/NothingViews", slice: "blank")

An `if` with no `else` is already nothing when its condition is false, so it needs no `EmptyView`. Neither does an empty view builder, which makes one for you. You may also see the type in another view's: a `Box` with no title is a `Box` whose title is an `EmptyView`.

A `frame` around an `EmptyView` is a view like any other. It has a place in the stack and gets the stack's spacing.

## Topics

### Creating nothing

- ``init()``
