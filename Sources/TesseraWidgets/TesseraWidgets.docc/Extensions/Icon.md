# ``TesseraWidgets/Icon``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "icon-card", alt: "Three lines, each after an icon: a green check, a yellow warning sign, and a gray clock.")
}

A small sign by name, such as a check or a clock.

## Overview

![A green check before Owl counted, a yellow warning sign before Otter pool is low, and a gray clock before Goats at noon.](icon-rounds)

Name the icon, and give it a `tone` for its color:

@Snippet(path: "tessera/Snippets/TesseraWidgets/TextViews", slice: "icons")

Without a tone the icon takes the color of the text around it. A tight row never cuts an icon.

### Know what each terminal draws

The same name draws a different glyph depending on the characters the terminal has:

@TabNavigator {
    @Tab("Unicode") {
        ![A check mark, a warning sign, and a clock, each one column wide.](icon-rounds)
    }
    @Tab("ASCII") {
        ![The three icons as short words and marks in square brackets, each with its own width.](icon-rounds-ascii)
    }
}

Some icons, such as `file`, `folder`, and `search`, have no Unicode glyph: they draw with a Nerd Font, and as marks such as `[F]` in ASCII. The icons of programs, brands, and Material files have no glyph anywhere. An icon without a glyph draws nothing and takes no room, so never let an icon stand alone for something a person has to know.

### Name an icon that stands alone

![Aviary, and after it a crescent moon.](icon-label)

A screen reader or a script can't tell what a bare icon means. Say it with `accessibilityLabel(_:)`:

@Snippet(path: "tessera/Snippets/TesseraWidgets/TextViews", slice: "label")

## Topics

### Creating an icon

- ``init(_:)``
- ``IconName``
- ``AppIcon``

### Coloring and naming it

- ``TesseraCore/View/tone(_:)``
- ``TesseraCore/View/accessibilityLabel(_:)``
