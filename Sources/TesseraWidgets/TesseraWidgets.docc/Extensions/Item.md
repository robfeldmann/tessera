# ``TesseraWidgets/Item``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "item-card", alt: "One row: a moon, Owl, Barn, and Awake at the right edge.")
}

A row of a list: a label, with an icon, a detail, a value, and keys.

## Overview

![Three rows: a check mark, Doors, and Shut at the right edge; a warning sign, Moat, The hippo is in it, and Low; a moon, Lamps, and Dim.](item-parts)

An item is one line of a ``List``. Its icon and label come first, its detail after them, and
its value stands at the right edge:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ListViews", slice: "parts")

A detail too long for the row is cut first, and then the label. `tone(_:)` colors the icon, or
the label of an item without one.

### Show its keys

![Three rows: Feed the owls, selected, with the key f; Lock the doors with ctrl and l; Wash the hippo, dimmed. Under them, The owls are fed.](item-keys)

`hint(_:_:)` draws keys at the right edge. It only draws them: `keyBinding` is what makes them
work. A disabled item is dimmed, and the list passes it over:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ListViews", slice: "keys")

### Answer a click

The list an item is in hears its clicks, and selects it by its value. Outside a list, a click on
an item runs its `onSelect(_:)`, and no key reaches it.

## Topics

### Creating an item

- ``init(_:)``

### What it shows

- ``icon(_:)``
- ``detail(_:)``
- ``value(_:)``
- ``hint(_:_:)``
- ``hint(_:)``

### Its state

- ``disabled(_:)``
- ``onSelect(_:)``
