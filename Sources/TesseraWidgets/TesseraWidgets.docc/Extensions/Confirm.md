# ``TesseraWidgets/Confirm``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "confirm-gallery", alt: "A question along the bottom of a window, with a Release button and a highlighted Cancel button.")
}

A question along the bottom of the window that waits for yes or no.

## Overview

![A window with a strip along its bottom that asks Feed all the otters now?, with a highlighted Feed button and a Cancel button.](confirm-ask)

Use a `Confirm` before a change a person may not have meant. It names the change on its button and offers Cancel. It goes in a layer on the bottom edge, above every modal ``Overlay`` already open, so where you write it in the tree it takes no room. Present it with a binding, which is `false` again once it is answered. The answer runs whatever the binding does with that:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ConfirmViews", slice: "ask")

The confirm takes the keyboard while it shows and gives focus back afterwards. Left, Right, and Tab move the highlight, Enter presses the highlighted button, `y` confirms, and Esc or a press outside cancels.

### Ask before destroying something

![A red strip that asks Release Otter for good?, with Cancel highlighted rather than Release.](confirm-destructive)

The `destructive` role turns the strip to the error color and starts the highlight on Cancel, so Enter alone answers no. With `item:`, the confirm asks while the binding has a value, builds its question from it, and hands it to `perform`:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ConfirmViews", slice: "item")

In a narrow window the question takes rows of its own above the buttons, and then the buttons take a row each:

![The same question in a window of 28 columns, with the two buttons one above the other.](confirm-narrow)

### Choose the key and hear a no

![A strip that asks Lock up for the night?, whose Lock button shows the key l.](confirm-key)

``keyboardShortcut(_:_:)`` gives the confirming button another key, and ``onCancel(_:)`` runs when the answer is no. The question can also be fixed text about an item:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ConfirmViews", slice: "fixed")

A key held down answers once. See <doc:HeldKeysAndClicks> for how a confirm guards against the keypress or double click that opened it.

## Topics

### Asking

- ``init(_:isPresented:action:role:perform:)``

### Asking about an item

- ``init(item:action:role:question:perform:)``
- ``init(_:item:action:role:perform:)``

### Answering

- ``keyboardShortcut(_:_:)``
- ``keyboardShortcut(_:)``
- ``onCancel(_:)``
