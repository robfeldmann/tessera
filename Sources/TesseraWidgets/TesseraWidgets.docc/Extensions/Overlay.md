# ``TesseraWidgets/Overlay``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "overlay-gallery", alt: "A card with the title Quiet hours in its border and one line of text.")
}

A card that floats over the page, or a sheet docked to one of its sides.

## Overview

![A dimmed page under a card titled New resident, with a Name field and, below a line, Add and Cancel buttons.](overlay-card)

Use an `Overlay` for something a person deals with and then leaves: a short form, the details of one thing, a list to consult. Under the title comes the body, and a `foot` holds its buttons. It goes in a layer, so where you write it in the tree it takes no room. Present it with a binding, which is `false` again once the person closes it:

@Snippet(path: "tessera/Snippets/TesseraWidgets/OverlayViews", slice: "card")

While it is open the page under it is dimmed and takes no key or press. Focus moves into the overlay, to the view that `prefersDefaultFocus(_:)` marks or else the first that takes focus, and returns when it closes. Tab stays inside. Esc closes it, as do the `esc` in its title row and a press outside it. With a binding, ``onDismiss(_:)`` runs each time the overlay has closed, whether the person closed it or your program set the binding.

An overlay has no default button. A ``Button`` takes no focus, so give each one a key with `keyboardShortcut(_:_:)`; Enter goes to the field that has focus. A button on `esc` takes Esc over from the overlay: pressing it closes nothing unless its action does.

### Dock it to a side

![A sheet down the right side of a page, titled Rota, with three lines. The page beside it stays bright.](overlay-side)

`side:` docks the overlay to an edge: ``OverlaySide/leading`` or ``OverlaySide/trailing`` for a sheet as tall as the window, ``OverlaySide/bottom`` for a drawer. A drawer stands above a ``Status`` or a footer added with `safeAreaInset(edge:alignment:spacing:content:)`; a sheet covers it. A sheet that stands beside the page rather than over it is ``modal(_:)`` `false`: the page stays bright, Tab moves on to it, and Esc closes the sheet only while it has focus. A sheet with no view that takes focus can't have it, so Esc closes that one whenever the page leaves Esc alone.

@Snippet(path: "tessera/Snippets/TesseraWidgets/OverlayViews", slice: "side")

![A drawer with rounded corners standing one cell off the bottom edge, titled Supplies.](overlay-drawer)

``OverlayStyle/inset`` floats a docked overlay off its edge. It does nothing to one in the middle of the page:

@Snippet(path: "tessera/Snippets/TesseraWidgets/OverlayViews", slice: "drawer")

### Choose a size

![A card 40 columns wide around one line.](overlay-sm)

![The same card taking the whole window.](overlay-full)

A card is 60 columns wide and a side sheet 50, and a drawer is as tall as its content. `size:` takes an ``OverlaySize`` instead: `sm`, `md`, `lg`, a `fraction` of the window, or `full`:

@Snippet(path: "tessera/Snippets/TesseraWidgets/OverlayViews", slice: "size")

Nothing is larger than the window, and the body scrolls when the card can't be tall enough. In a window of 60 columns or fewer a side sheet takes the whole width. A title row too narrow loses `meta`, then cuts the title. A foot too narrow drops its buttons' key hints, then gives each button a row.

### Open it about one thing

![A card titled Otter with a note and a Feed button, over a dimmed list of residents.](overlay-item)

With `item:`, the overlay is open while the binding has a value, and its builders are given that value. The title can be built from the value too, be fixed text, or be left out. Closing it sets the binding to `nil`:

@Snippet(path: "tessera/Snippets/TesseraWidgets/OverlayViews", slice: "item")

## Topics

### Creating an overlay

- ``init(_:isPresented:icon:meta:side:size:content:)``
- ``init(_:isPresented:icon:meta:side:size:content:foot:)``
- ``init(_:isPresented:icon:meta:side:size:content:end:)``
- ``init(_:isPresented:icon:meta:side:size:content:end:foot:)``

### Creating an overlay about an item

- ``init(item:title:icon:meta:side:size:content:)``
- ``init(item:title:icon:meta:side:size:content:foot:)``
- ``init(item:title:icon:meta:side:size:content:end:)``
- ``init(item:title:icon:meta:side:size:content:end:foot:)``
- ``init(_:item:icon:meta:side:size:content:)``
- ``init(_:item:icon:meta:side:size:content:foot:)``
- ``init(_:item:icon:meta:side:size:content:end:)``
- ``init(_:item:icon:meta:side:size:content:end:foot:)``

### Placing and sizing it

- ``OverlaySide``
- ``OverlaySize``

### Closing it

- ``modal(_:)``
- ``onDismiss(_:)``

### Changing its look

- ``TesseraCore/View/overlayStyle(_:)``
- ``OverlayStyle``
