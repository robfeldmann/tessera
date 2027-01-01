# ``TesseraWidgets/ScrollView``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "scroll-card", alt: "A box titled Rounds with the first four chores of a longer list, and a scroll bar on its right edge.")
}

A window onto views that may not fit in it, which a person moves with the keys or the mouse wheel.

## Overview

![A box titled Rounds shows the first four of seven chores. The thumb of a scroll bar stands at the top of its right edge.](scroll-rest)

Use a scroll view for content that can be longer than the terminal is tall:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ScrollViews", slice: "rounds")

The view draws a bar only when something is out of sight. In a `Box` or a ``Card`` the bar stands on the frame, and elsewhere in a column of its own. After End, the last chore is in sight:

![The same box shows the last four chores, and the thumb stands at the bottom of the edge.](scroll-end)

The arrow keys, Page Up, Page Down, Home, and End scroll it, and so do `j` and `k`. There is nothing to focus first, and a key that your app or a focused view uses goes there instead.

The views in it stand one under another. A view that scrolls rows takes all the height it is offered; put it in a `frame(maxHeight:)` to have it only as tall as its content, up to that height.

### Leave space between the views

![Three meals with an empty row between them, and a scroll bar in the last column.](scroll-spacing)

@Snippet(path: "tessera/Snippets/TesseraWidgets/ScrollViews", slice: "feeding")

`spacing` takes a number of rows, or a name such as `.sm`, as a `VStack` does.

### Scroll sideways

![A line about four gates that is cut at the right, with a scroll bar under it.](scroll-sideways)

A text in a view that scrolls sideways doesn't wrap. Left and Right move along it:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ScrollViews", slice: "gates")

### Follow a log

![A box titled Night log shows its last four entries, the newest at the bottom.](scroll-log)

With `followsEnd()` the view opens at its end, and new entries push the old ones up:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ScrollViews", slice: "night")

When the octopus's arms have been counted, the log moves up by a row:

![The same box one entry later. Counted its arms: 8 is the last row.](scroll-log-new)

Someone who scrolls up is reading, so the view stops following and keeps their rows where they are. Here two entries came in after one press of Up. A button counts them:

![The box shows the first four entries. A button at the end of its last row says 2 new entries, with an arrow down.](scroll-log-away)

A press on the button, End, or scrolling down to the last row follows the log again.

`noun(_:plural:)` says what the button counts. For a word that only takes an `s`, `noun("line")` is enough, and without a noun the button says `2 new`. In a narrow view the noun goes first, then the number, and the arrow stays.

Give each entry of a `ForEach` an identity of its own, not its position. Then the rows stay where they are when your app drops its oldest entries.

### Know whether it follows

![Four entries of the log, and under them Following the log in green.](scroll-watch)

To show whether the view follows, or to have it follow again, pass a binding to `followsEnd(_:)`:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ScrollViews", slice: "watch")

The view writes `false` when a person scrolls away and `true` when they are back at the end. After Up, the app says so:

![The first four entries. An arrow down stands at the end of the last one, and under them Paused. Press f to follow. in yellow.](scroll-watch-paused)

Setting the value to `true` goes to the end, and setting it to `false` stops where the view stands. A view that starts with `false` opens at its first row. If everything fits, the end is in sight already, so the view writes `true` and follows what comes.

Only rows are followed: a view that scrolls only sideways ignores `followsEnd()`. If you also pass `offset`, a view that follows doesn't write it as content comes in. Writing the offset the binding already holds moves nothing.

### Say how much is left

![Five chores and a scroll bar. The last row is dimmed, and at its end stands 2 more chores with an arrow down.](scroll-fade)

`scrollViewStyle(.fade)` suits a preview, or a list that someone could take for complete. It dims the row at an edge that has more behind it, and counts what is below:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ScrollViews", slice: "fade")

After Down, both edges have more behind them, so both are dimmed:

![The list moved up by one chore. The first and the last rows are dimmed, and the count says 1 more chore.](scroll-fade-middle)

A press on the count moves down a page. A view that follows its end has its button in that place instead.

## Topics

### Creating a scroll view

- ``init(_:offset:content:)``
- ``init(_:offset:spacing:content:)-(_,_,Int,_)``
- ``init(_:offset:spacing:content:)-(_,_,Spacing,_)``

### Following its end

- ``followsEnd()``
- ``followsEnd(_:)``
- ``noun(_:)``
- ``noun(_:plural:)``

### Changing its look

- ``TesseraCore/View/scrollViewStyle(_:)``
- ``ScrollViewStyle``

### Related modifiers

- ``TesseraCore/View/scrollIndicators(_:)``
- ``TesseraCore/View/scrollIndicatorStyle(_:)``
- ``TesseraCore/View/scrollIndicatorPlacement(_:)``
- ``TesseraCore/View/onScrollGeometryChange(for:of:action:)``
