# ``TesseraWidgets/Empty``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "empty-card", alt: "A tray icon over the words No visitors yet and The gate opens at nine.")
}

What a place says while it holds nothing: an icon, a title, a quiet line, and what a person can do about it.

## Overview

![A tray icon over the words No visitors yet, in bold, and The gate opens at nine.](empty-visitors)

Use an `Empty` where a list or a pane has nothing to show, so that a person knows it isn't broken:

@Snippet(path: "tessera/Snippets/TesseraWidgets/CardViews", slice: "empty")

It fills the room it gets and centers itself there. Centered and without an `icon`, it draws a tray. `EmptyView` is something else: it draws nothing and takes no room.

### Say what to do about it

![A clock over the words No reminders and Even the owl is fed, and below them the key N and New reminder.](empty-action)

The views you pass go in one row below the words:

@Snippet(path: "tessera/Snippets/TesseraWidgets/CardViews", slice: "action")

### Fit it in one row

![A framed row: a red cross, Camera off, The octopus did it, and the key R at the end.](empty-inline)

The style `inline` is for a place too small for a column. `framed(_:)` draws a border around the row. The `error` and `warning` tones bring their own icon when you name none:

@Snippet(path: "tessera/Snippets/TesseraWidgets/CardViews", slice: "inline")

### Answer a search

![The words No results for unicorn, and Check the spelling or try a new search.](empty-search)

`search(text:)` writes the words for you. They are in the `empty` group of `Wording`, for an app in another language:

@Snippet(path: "tessera/Snippets/TesseraWidgets/CardViews", slice: "search")

### Ask for a file

@TabNavigator {
    @Tab("Waiting") {
        ![Add a photo, Drop it here, in a dashed border.](empty-drop)
    }
    @Tab("Over it") {
        ![The same words. The dashed border is heavy and in the accent color.](empty-over)
    }
}

`dropZone(_:)` only draws the place. Your app receives the file, and says with `over(_:)` that one is held above it:

@Snippet(path: "tessera/Snippets/TesseraWidgets/CardViews", slice: "drop")

## Topics

### Creating an empty state

- ``init(_:icon:text:)``
- ``init(_:icon:text:content:)``
- ``search(text:)``

### Changing its look

- ``framed(_:)``
- ``dropZone(_:)``
- ``over(_:)``
- ``TesseraCore/View/emptyStyle(_:)``
- ``EmptyStyle``

### Related modifiers

- ``TesseraCore/View/tone(_:)``
