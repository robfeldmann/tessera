# ``TesseraWidgets/Toasts``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "toasts-card", alt: "A short message low in a window, Fed the Otters, with an Undo button.")
}

The short messages of a window, low on the screen, that leave by themselves.

## Overview

![A window with a list of animals to feed and, low in the middle, a toast that says Fed the Otters, with an Undo button.](toasts-undo)

Use a toast to say that something was done, or went wrong, without taking the keyboard from what the person is doing. The app owns a `Toasts`, puts it on the screen once with `toasts(_:)`, and shows a toast from any action. A toast can carry one button, such as Undo, whose key works from anywhere on the page unless the page takes that key itself, and not while a dialog is open over the page:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ToastViews", slice: "undo")

### Say what kind of message it is

![Three toasts stacked low in a window: a success, a warning, and an error with a quieter line saying since 04:12.](toasts-tones)

The `tone` gives the toast its mark and its color, and `detail` adds more in a quieter color. A success stays 2.2 seconds, any other tone 5.2 seconds, and a toast with a button 10 seconds. Where the terminal draws toasts itself, it may let one go sooner; see ``Item/duration``. At most three toasts are on the screen, the newest nearest the bottom edge. The others wait for a place in the order they were shown, and ``current`` and ``waiting`` list them:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ToastViews", slice: "tones")

Toasts stay above a ``Status``, a ``Confirm``, or a footer added with `safeAreaInset(edge:alignment:spacing:content:)` at the bottom of the window. It makes no difference whether `toasts(_:)` comes before or after the footer.

### Replace a toast

![A toast that says Sending the log, with an information mark.](toasts-sending)

![The same window with a toast that says Log sent, with a success mark, in place of the first.](toasts-arrived)

A toast shown with the `id` of one that has not ended takes its place, with its whole time. A `duration` of `nil` keeps a toast until the person presses it or the app closes it with ``close(_:)``, which suits work that is still going on. Such a toast holds its place, so three of them leave every later one waiting:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ToastViews", slice: "replace")

### Show a toast from another task

A `Toasts` belongs to the code that draws the screen, and Swift refuses to pass it to another task. Pass its ``sender`` instead. Calls on it need no `await`; the toast appears when the screen is next brought up to date, which the sender asks for at once:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ToastViews", slice: "sender")

### Hear how a toast ended

`onDismiss` runs once, with a ``Reason``: the toast's button was pressed, its time was up, it was closed, or another took its place:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ToastViews", slice: "dismiss")

## Topics

### Putting them on the screen

- ``init()``
- ``TesseraCore/View/toasts(_:)``

### Showing and closing

- ``show(_:detail:tone:id:action:onDismiss:)``
- ``show(_:detail:tone:id:duration:action:onDismiss:)``
- ``close(_:)``
- ``closeAll()``
- ``ID``

### Reading them

- ``current``
- ``waiting``
- ``Item``
- ``Reason``

### From other tasks

- ``sender``
- ``Sender``
