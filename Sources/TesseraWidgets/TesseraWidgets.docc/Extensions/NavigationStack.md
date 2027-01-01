# ``TesseraWidgets/NavigationStack``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "navigation-card", alt: "A screen headed Aviary, with esc back in the last row.")
}

A stack of screens that shows one at a time, from a path your program holds.

## Overview

![The first screen: Rounds, with a button for the aviary and one for the aquarium, and the key of each.](navigation-root)

Use a navigation stack when a person goes into something and comes back out: from a list to one of its entries, from a house to a room. The path is an array in your program. While it is empty the stack shows its root, and otherwise it shows the screen that `destination` makes for the last element.

### Push a screen

Append an element to the path, and the stack shows its screen. After a press on a, the aviary is on screen:

![The aviary's screen: its name, the words All present, one asleep, and esc back in the last row.](navigation-pushed)

@Snippet(path: "tessera/Snippets/TesseraWidgets/NavigationViews", slice: "push")

The elements can be any `Hashable` type: names, numbers, or an enum with a case for each kind of screen. The views of one screen stand one under another, and the stack fills the room it is offered, so the `KeyLegend` below it keeps its row.

A ``Button`` takes no focus, so give it a `keyboardShortcut` for people who do not use a mouse.

### Go back

Esc removes the last element of the path, and the ``KeyLegend`` lists it as `back` while a screen is pushed. A view on the screen that uses Esc itself gets it first. To go back from your own button or key, remove elements from the path.

A screen that is covered keeps its state: what was typed, how far it was scrolled, and which view had focus. It draws nothing and gets no keys. A screen that leaves the path is removed, and its state with it.

### Go several screens at once

Replace the path to jump. One press of c pushes three screens, and only the last one is drawn:

![A screen headed Boot, 3 deep, with the words The cat. It was not lost, a button back to the barn, and esc back.](navigation-deep)

@Snippet(path: "tessera/Snippets/TesseraWidgets/NavigationViews", slice: "deep")

Esc from there goes to the hayloft, the second element, as if the person had walked in one screen at a time.

### Put the depth in the element

`destination` gets an element and nothing else. When a screen needs to know where it stands, to say so or to go back to a given screen, put that in the element, as `Door` does with `depth`. To go back to a screen, keep the path up to it. After a press on b, only the barn is left:

![The barn's screen, 1 deep. Its button back to the barn is dimmed and in brackets, as it is turned off.](navigation-barn)

Screens are matched by their place in the path and their element. An element that stands twice in the path has two screens, each with its own state.

### Draw your own title

The stack draws no title bar and no Back button, and it does not animate. A screen puts its title where it has room, as the bold first line does here. The stack never shows two screens side by side either; for that, choose between your own layouts with `ViewThatFits`.

## Topics

### Creating a navigation stack

- ``init(path:root:destination:)``
