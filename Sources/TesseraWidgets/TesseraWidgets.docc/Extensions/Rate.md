# ``TesseraWidgets/Rate``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "rate-card", alt: "Three rates in a column: 42.3 nibble/min, 125 nibble/min, and a dash.")
}

A figure that keeps changing, such as a speed, which glides to each new value.

## Overview

![Three rows: Rabbit 42.3 nibble/min, Goat 125 nibble/min, and Sloth with a dash before nibble/min.](rate-figures)

Use `Rate` for a number that changes while a person watches it, such as tokens each second. Give it the value and the unit:

@Snippet(path: "tessera/Snippets/TesseraWidgets/WaitingViews", slice: "figures")

Numbers under 100 keep one decimal; from 100 they are whole, with `Wording.groupingSeparator` in the thousands. The number stands at the right of four cells, so the unit does not move as it changes. Without a value it draws a dash, which says that nothing is known, not that nothing arrives.

When the value changes, the number travels to it in 420 ms. With motion off it changes at once. It eases from the number the view showed, so it needs the same identity from one value to the next.

The mark before the decimal is `Wording.decimalSeparator`.

## Topics

### Creating a rate

- ``init(_:unit:)``
