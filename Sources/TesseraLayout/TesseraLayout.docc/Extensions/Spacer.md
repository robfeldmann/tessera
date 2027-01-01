# ``TesseraLayout/Spacer``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "spacer-card", alt: "A box titled Tonight, with names at its left edge and times at its right.")
}

Empty space that grows to fill a row or a column.

## Overview

![A box titled Tonight with two reminders, their times against the trailing edge.](spacer-push)

Put a spacer in an ``HStack`` to push the views after it to the trailing edge, or in a ``VStack`` to push them to the bottom:

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "push")

### Share the space

Several spacers split the room evenly, and the earlier one takes the odd cell. Two of them put a view between the others:

![A row with Aviary at the start, Apiary in bold between two gaps, and Aquarium at the end.](spacer-share)

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "share")

### Keep a gap when space runs out

A spacer can shrink to nothing. Give it a `minLength` to keep its neighbors apart, and the text beside it is shortened instead:

![The same reminder at two widths. The narrow one is cut short with an ellipsis, two columns before the time.](spacer-minimum)

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "minimum")

### Add a gap of a fixed size

![Honeybee and hare, a wide gap, then owl and octopus.](spacer-fixed)

A spacer with a named size doesn't grow. It sets two groups apart in a stack whose children are otherwise evenly spaced:

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "fixed")

The stack's own spacing is still added on both sides, so the gap here is six columns.

## Topics

### Creating a spacer

- ``init(minLength:)``
- ``init(_:)``
- ``Spacing``

### Related modifiers

- ``TesseraCore/View/layoutPriority(_:)``
