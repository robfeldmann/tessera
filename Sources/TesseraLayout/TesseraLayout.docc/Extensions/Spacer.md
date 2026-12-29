# ``TesseraLayout/Spacer``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "spacer-card", alt: "A box titled Tonight, with names at its left edge and times at its right.")
}

Empty space in a row or a column: as much as is left, or a named size.

## Overview

![A box titled Tonight with two reminders, their times against the trailing edge.](spacer-push)

Put a spacer in an ``HStack`` to push the views after it to the trailing edge, or in a ``VStack`` to push them to the bottom:

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "push")

A spacer made this way, with no size, is _flexible_.

### Share the space

Several spacers split the room evenly, and the earlier one takes the odd cell. Two of them put a view between the others:

![A row with Aviary at the start, Apiary in bold between two gaps, and Aquarium at the end.](spacer-share)

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "share")

### Keep a gap when space runs out

A spacer can shrink to nothing. Give it a `minLength` to keep its neighbors apart, and the text beside it is shortened instead:

![The same reminder at two widths. The narrow one is cut short with an ellipsis, two columns before the time.](spacer-minimum)

@Snippet(path: "tessera/Snippets/TesseraLayout/StackViews", slice: "minimum")

### Leave a set space

A _fixed_ spacer is made with a named size, as `Spacer(.md)`. It neither grows nor shrinks, so it leaves the same gap however much room there is. In an ``HStack`` it takes columns, and in a ``VStack``, or outside a stack, rows. Cells are about twice as tall as they are wide, so a size gives fewer rows than columns:

| Size    | Columns | Rows |
| ------- | ------- | ---- |
| `.none` | 0       | 0    |
| `.xs`   | 1       | 0    |
| `.sm`   | 2       | 1    |
| `.md`   | 3       | 1    |
| `.lg`   | 4       | 2    |

`Spacer(.md)` is not `Spacer()`, which is flexible.

## Topics

### Creating a spacer

- ``init(minLength:)``

### Related modifiers

- ``TesseraCore/View/layoutPriority(_:)``
- ``TesseraCore/View/flex(_:)``
