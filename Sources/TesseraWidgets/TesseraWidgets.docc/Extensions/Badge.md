# ``TesseraWidgets/Badge``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "badge-card", alt: "Three animals, each with a badge: owl awake in green, otter moulting in gray, goat missing in red.")
}

A short label on a colored fill.

## Overview

![Owl with a green badge, awake. Otter with a gray badge, moulting. Goat with a red badge, missing.](badge-residents)

Use a badge for the state of the thing beside it, in a word or two. The `tone` picks the color:

@Snippet(path: "tessera/Snippets/TesseraWidgets/TextViews", slice: "badges")

### Choose a tone

![Nine badges. Plain, accent, info, success, warning, and error have a strong fill. Pending, muted, and user have a faint one.](badge-tones)

A strong fill draws the eye, so keep it for what a person should notice. `pending`, `muted`, and `user` have a faint fill for the rest:

@Snippet(path: "tessera/Snippets/TesseraWidgets/TextViews", slice: "tones")

Some terminals have no color. There the word is all that tells one badge from another, so never write a badge that means something only by its color. A terminal that draws only ASCII sets the label in square brackets:

@TabNavigator {
    @Tab("No color") {
        ![The three badges in reverse video, awake and missing in bold.](badge-residents-mono)
    }
    @Tab("ASCII") {
        ![The three labels in square brackets, in their colors and without a fill.](badge-residents-ascii)
    }
}

### Keep the label short

![A badge cut to moulti and an ellipsis.](badge-narrow)

A badge never wraps. When the row is too narrow, the label is cut and ends in `…`.

## Topics

### Creating a badge

- ``init(_:)``

### Coloring it

- ``TesseraCore/View/tone(_:)``
- ``Tone``
