# ``TesseraWidgets/SplitView``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "split-card", alt: "A frame split by a line: three animals on the left, a text about the octopus on the right.")
}

Panes side by side or one under another, with dividers that a person can move.

## Overview

![A frame with a line down the middle. Hare, Octopus, and Owl stand on the left, and a text about an octopus is wrapped on the right.](split-animals)

Use a split for two or three things that are read together, such as a list and what is selected in it. Every view in it gets a pane:

@Snippet(path: "tessera/Snippets/TesseraWidgets/SplitViews", slice: "animals")

`sizes` has one share for each pane. Without it, the panes are equal. This split has nowhere to write new sizes, so its divider doesn't move.

### Let a person move the divider

![The split with its divider in focus: a heavy line with a grip, and 30% and 70% above it.](split-moves)

Pass a binding, and the divider can be dragged, or moved with the arrow keys while it has focus:

@Snippet(path: "tessera/Snippets/TesseraWidgets/SplitViews", slice: "moves")

An arrow moves it by one cell, and with Shift by five. `=` or a double click puts the two panes back. After Shift and Right, the list has 43%:

![The divider five cells further right, with 43% and 57% above it.](split-moved)

`minimum(_:)` keeps every pane at 10 columns or more, and `minimums(_:)` takes one limit for each pane. When the terminal is too narrow for all of them, the last pane is cut off. Nothing collapses or stacks by itself, so show one pane at a time there.

To save the sizes once a move is over, rather than at every step of a drag, use `onChange(_:)`. It also works without a binding: the split then keeps the sizes itself.

### Choose between sizes and panes

![A split with Octopus and Goldfish on the left, and a text about the two on the right. Its divider is in focus, and says 37% and 63%.](split-panes)

With `sizes`, the panes share the room, and keep their shares when the terminal gets wider. That is enough for most splits.

Use `panes` when a pane should ask for a number of cells, have limits of its own, or be hidden for a while. Your app keeps a ``SplitViewPane`` for each:

@Snippet(path: "tessera/Snippets/TesseraWidgets/SplitViews", slice: "panes")

Here the tanks ask for 12 columns and the notes for 22. In a wider terminal the panes share the columns that are left over, up to the `maximum` of each.

After `t`, the tanks are gone and the notes have all the room. Another `t` brings them back as wide as they were:

![The same split with only the text about the octopus and the goldfish, over the whole width.](split-panes-collapsed)

### Stack the panes

![Two panes one above the other with a line between them, seven rows tall in all.](split-height)

@Snippet(path: "tessera/Snippets/TesseraWidgets/SplitViews", slice: "height")

A stacked split with `sizes` is 12 rows tall, if it is offered that many, unless `height(_:)` says otherwise, and one side by side is as tall as its tallest pane. A split with `panes` takes the height it is offered.

A pane with more rows than it has room for scrolls.

### Let the content touch the edges

![Two panes whose words start right at the lines.](split-inset)

A pane leaves an empty column at each side. `inset()` leaves that out, for content that draws its own:

@Snippet(path: "tessera/Snippets/TesseraWidgets/SplitViews", slice: "inset")

### Change how it looks

![Two separate frames, Hare and Octopus, with a grip in the gap between them.](split-gutter)

`splitViewStyle(.gutter)` draws a frame around each pane, and a grip between them:

@Snippet(path: "tessera/Snippets/TesseraWidgets/SplitViews", slice: "gutter")

`.tiles` draws the frames with an empty gap, which shows its grip only while the divider is in use. `.hairline` is the look of the other pictures.

## Topics

### Creating a split view

- ``init(_:sizes:content:)-(_,[Double],_)``
- ``init(_:sizes:content:)-(_,Binding<[Double]>,_)``
- ``init(axis:panes:content:)``
- ``SplitViewPane``
- ``SplitViewPaneSizing``

### Sizing the panes

- ``height(_:)``
- ``minimum(_:)``
- ``minimums(_:)``
- ``onChange(_:)``

### Changing its look

- ``inset(_:)``
- ``TesseraCore/View/splitViewStyle(_:)``
- ``SplitViewStyle``
