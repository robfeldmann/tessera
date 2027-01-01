# ``TesseraWidgets/ScrollIndicator``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "indicator-card", alt: "Four bees in a list, with a bar beside them whose thumb is a little below the top.")
}

A bar that shows which part of something longer is in view.

## Overview

![Four bees, numbers 1 to 4, with a thin vertical track beside them and a thick thumb at its top.](indicator-window)

Mostly you never write this view. A ``ScrollView``, a ``List``, a ``Table``, and other views that scroll place one themselves when their content does not fit, and take it away when it does.

Place one yourself when your program does the scrolling: it keeps the position, and draws only the rows in view. Give the bar the number of rows there are, the number in view, and the first one in view:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ScrollIndicatorViews", slice: "window")

The same view nine bees later has its thumb at the end of the track:

![Bees 9 to 12, with the thumb at the bottom of the track.](indicator-window-end)

The bar only shows. It takes no focus, key, or click, so moving `first` is up to your program.

Two things a scroll view does for you are yours to do here:

- **Leave the bar out when everything fits.** It does not check, and draws a thumb as long as the track.
- **Say how long it is.** It takes all the room offered along its length, which in a tall window is more than your rows. Here `frame(height:)` holds it to four.

To move a scroll view's own bar somewhere else, hide it with `scrollIndicators(.hidden)`, read the position with `onScrollGeometryChange(for:of:action:)`, and place a bar with those numbers.

### Show a position in a row

A horizontal bar is one row high. With one cell in view at a time it shows which of several you are at:

![The words Stop 3 of 5: the aquarium, over a horizontal track with its thumb in the middle fifth.](indicator-position)

@Snippet(path: "tessera/Snippets/TesseraWidgets/ScrollIndicatorViews", slice: "position")

### Choose a style

`scrollIndicatorStyle(_:)` chooses the thumb and the track of every bar in a view, those placed by a scroll view or a list included. Here are the eight styles in a row:

![Eight horizontal bars, named standard, thin, inner, outer, dashed, dotted, heavy, and thumbOnly, which has no track.](indicator-styles)

@Snippet(path: "tessera/Snippets/TesseraWidgets/ScrollIndicatorViews", slice: "styles")

Some styles differ more in a column than in a row, or only with a Nerd Font: without one, `heavy` in a row looks like `standard`. A terminal that shows only ASCII draws every thumb as `#`.

## Topics

### Creating a scroll indicator

- ``init(axis:contentExtent:viewportExtent:effectiveOffset:)``

### Choosing a style

- ``ScrollIndicatorStyle``

### Related modifiers

- ``TesseraCore/View/scrollIndicatorStyle(_:)``
