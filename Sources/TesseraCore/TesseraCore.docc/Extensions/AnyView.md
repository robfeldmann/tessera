# ``TesseraCore/AnyView``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "anyview-card", alt: "Three enclosure signs of different kinds: a line of text, a badge, and a checked box.")
}

A view that hides the type of the view inside it.

## Overview

![A sign for each animal. The owl's is a line of text, the otter's a badge, the newt's a checked box labeled Fed.](anyview-signs)

Every view has a type of its own, and an array holds one type. Wrap each view in `AnyView` when views of several types have to be kept as one, such as a sign stored with each animal:

@Snippet(path: "tessera/Snippets/TesseraCore/AnyViews", slice: "signs")

`AnyView` draws nothing and takes no room of its own. A stack arranges what is inside it as if the wrapper weren't there.

### Try an if or a switch first

A `body` can return different views from an `if`, an `if let`, or a `switch`, with no `AnyView`. The two differ in what they keep. Each branch of an `if` is a view of its own, so changing branches starts the new one fresh. An `AnyView` is one view in one place: as long as the type inside it stays the same, Tessera takes it for the same view and keeps its focus and scroll position, even if the code that made it is different. When the type inside changes, the old view and everything it kept are gone.

@Snippet(path: "tessera/Snippets/TesseraCore/AnyViews", slice: "branches")

`Notes` shows the other list from the top. `KeptNotes` shows it scrolled as far as the first one was.

### Keep it out of long lists

A list builds only the rows on screen when it can tell from their type how many rows each element is. An `AnyView` hides that. A `List` whose `ForEach` returns `AnyView` builds every element to count them, so with a thousand animals it builds a thousand signs to show three. Return the concrete view from a `ForEach` in a list, and put any `if` or `switch` inside it.

## Topics

### Hiding a view's type

- ``init(_:)``
