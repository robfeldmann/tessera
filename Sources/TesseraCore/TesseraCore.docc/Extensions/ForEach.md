# ``TesseraCore/ForEach``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "foreach-card", alt: "Three reminders: wake the owl, dry the otter, count the octopus.")
}

A view for each element of a collection, each known by an identifier.

## Overview

![Three reminders, one under another: wake the owl, dry the otter, count the octopus.](foreach-chores)

Use `ForEach` when the views come from data: the chores for today, the animals that are awake. It takes any random-access collection. Elements that are `Identifiable` are known by their `id`:

@Snippet(path: "tessera/Snippets/TesseraCore/ForEachViews", slice: "chores")

### Let the container arrange the views

`ForEach` has no layout of its own. Its views stand where it is written, as if you had typed them one by one, so a `VStack` puts them in rows and an `HStack` side by side, with the stack's spacing between them and between their neighbors:

![The word Awake, then three badges in a row: Owl, Otter, Newt.](foreach-row)

@Snippet(path: "tessera/Snippets/TesseraCore/ForEachViews", slice: "row")

A collection with no elements makes no views and takes no room. In a `List`, a `ForEach` also lets the list build only the rows on screen.

### Know each element by something that stays the same

A view's identity is how Tessera knows it from one update to the next, and it decides which view has focus and where a scroll view is scrolled to. Inside a `ForEach`, the identity is the element's identifier. When the elements aren't `Identifiable`, say which of their values that is, with `id:`.

Here the keeper has moved focus to the otter:

![Supper for three animals: Owl, Otter, and Newt, each with a box to check. Otter has focus.](foreach-supper)

Then the owl goes to bed, so it leaves the list, and the keeper presses Space. Known by name, the otter still has focus and gets the supper:

![Otter and Newt are left. Otter has focus and is checked.](foreach-by-name)

@Snippet(path: "tessera/Snippets/TesseraCore/ForEachViews", slice: "byName")

Known by its place in the array, the second row is still the second row, and it is now the newt. The newt gets the otter's supper:

![Otter and Newt are left. Newt has focus and is checked.](foreach-by-place)

@Snippet(path: "tessera/Snippets/TesseraCore/ForEachViews", slice: "byPlace")

An identifier has to be two things:

- **The same on every update.** A `UUID()` made while the view is built is new each time, so every element is a new view each time. Focus can't stay on it, and Tab seems to do nothing. Store the identifier with the data.
- **Different for every element.** Two elements with one identifier are one view to the keyboard: both are drawn, and Tab skips past the second.

## Topics

### Creating views from data

- ``init(_:content:)``
- ``init(_:id:content:)``
