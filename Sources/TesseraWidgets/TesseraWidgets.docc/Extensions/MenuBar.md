# ``TesseraWidgets/MenuBar``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "menubar-card", alt: "A bar reading Animals and View, with the menu of Animals open: Admit and Count, each with its key.")
}

A row of menus, for the actions of a whole app.

## Overview

![A bar reading Animals and View with a line under it, above the words Good evening, keeper.](menubar-evening)

Put a menu bar at the top of an app that has more actions than it can show. Each
``MenuBarMenu`` has a title and rows, and the rows are the ``MenuItem``s a ``Menu`` takes:

@Snippet(path: "tessera/Snippets/TesseraWidgets/MenuViews", slice: "bar")

### Open a menu

![The same bar with the menu of Animals open: Admit with the key Control-A, and Count with Control-K.](menubar-open)

A click on a title opens its menu, and so does F10 for the first. Up and Down move through
the rows, Left and Right go to the menu beside it, Enter chooses, and Escape closes. With a
menu open, the pointer opens the title it moves to. A key held down chooses one row. A held Enter can still act twice: see <doc:HeldKeysAndClicks>.

The bar takes no focus, and a row's key works while every menu is closed. While one is open,
only the keys of its own rows work.

`open(_:)` takes a binding to the id of the open menu, or `nil` when none is. The id of a
menu is its title unless you give it another. A menu without rows does not open.

### Change its look

![A frame with rounded corners holding an icon, Animals, and View.](menubar-pill)

`menuBarStyle(.pill)` draws a frame around the titles, with room for an icon before them.
The default is ``MenuBarStyle/strip``.

## Topics

### Creating a menu bar

- ``init(_:)``
- ``MenuBarMenu``

### Opening

- ``open(_:)``

### Changing its look

- ``icon(_:)``
- ``TesseraCore/View/menuBarStyle(_:)``
- ``MenuBarStyle``
