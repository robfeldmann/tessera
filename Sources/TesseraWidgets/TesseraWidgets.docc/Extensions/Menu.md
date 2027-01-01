# ``TesseraWidgets/Menu``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "menu-card", alt: "A button reading Owl with an open menu of Feed, Weigh, and, under a line, Set free.")
}

A list of actions behind a button.

## Overview

![A button reading Owl and its key o, with an open menu below it: Feed with the key f, Weigh with the key w, a line, and Set free in red.](menu-open)

Use a menu for the actions on one thing when there is no room, or no need, to show them all.
Each row is a ``MenuItem`` with a label and what choosing it does:

@Snippet(path: "tessera/Snippets/TesseraWidgets/MenuViews", slice: "actions")

A click on the button, or its key, opens the menu. The arrows move through the rows, Enter
or Space chooses one, and Escape closes the menu. A press outside closes it too. A key held down chooses one row. A held Enter can still act twice: see <doc:HeldKeysAndClicks>.

### Give a row a key

![The button with its menu closed, above the words The owl is fed.](menu-fed)

The key of a row works while the menu is closed as well. Here `f` was pressed without
opening anything. The key also works while the button is scrolled out of sight or left out
of a narrow ``Buttons`` group, but not while the menu or the row is disabled.

A view with focus gets a key first, so an `f` still goes into a text field that is being
typed in. A row's key goes before a `keyBinding` for the same key. A ``KeyLegend`` lists the
key of a closed menu's row only when you give the row a word for it with
``MenuItem/keyLegend(_:priority:)``, and only while the row is enabled:

@Snippet(path: "tessera/Snippets/TesseraWidgets/MenuViews", slice: "legend")

### Show what is chosen

![An open menu: Quiet hours with a check mark, the heading Light over Dusk and Moonlight, Moonlight marked, and a dimmed Open the doors with the reason The bats are asleep.](menu-rows)

`checked(_:)` marks a row that is on, and `radio()` makes rows of which one is: those
between two separators or headers are one group. The menu changes neither: the action of the
row changes your state, and the rows are made from it.

@Snippet(path: "tessera/Snippets/TesseraWidgets/MenuViews", slice: "rows")

`header(_:)` puts a title over some rows, and `separator` a line between them. A disabled
row can say why.

### Open a menu from a row

![An open menu with the cursor on Move to, and beside it a second menu of Barn and Meadow.](menu-submenu)

A row with a submenu opens it beside itself. Right goes in, and Left or Escape comes back.

@Snippet(path: "tessera/Snippets/TesseraWidgets/MenuViews", slice: "submenu")

`menuStyle(.dense)` leaves out the lines between groups, and puts a detail on the line of
its label.

### Open it from your program

`open(_:)` takes a binding to whether the menu is open. The menu writes to it when a person
opens or closes it, and follows it when your program does. ``onToggle(_:)`` only tells your
program. A menu that is disabled or has no rows stays closed.

To choose one of several values, use a ``Picker``. For the menus of a whole app, use a
``MenuBar``. To put a menu beside a main action, see ``Buttons``.

## Topics

### Creating a menu

- ``init(_:icon:items:)``
- ``MenuItem``

### Opening

- ``keyboardShortcut(_:_:)``
- ``keyboardShortcut(_:)``
- ``open(_:)-(Binding<Bool>)``
- ``open(_:)-(Bool)``
- ``onToggle(_:)``
- ``disabled(_:)``
- ``disabled(reason:)``

### Changing its look

- ``role(_:)``
- ``caret(_:)``
- ``align(_:)``
- ``MenuAlign``
- ``TesseraCore/View/menuStyle(_:)``
- ``MenuStyle``
