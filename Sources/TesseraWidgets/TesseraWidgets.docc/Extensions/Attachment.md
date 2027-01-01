# ``TesseraWidgets/Attachment``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "attachment-card", alt: "Three files: a photo on its way, a video being read, and a recording that was too large.")
}

A file that goes with something else, with its upload and what can be done with it.

## Overview

![A row with a PDF badge, the name feeding-plan.pdf, and its size.](attachment-file)

Use an `Attachment` for a file that is handed in, sent, or received. Give it the file's name and, when you know it, how many bytes it holds. The extension tells the type it shows:

@Snippet(path: "tessera/Snippets/TesseraWidgets/AttachmentViews", slice: "file")

It takes a row where everything fits and wraps where it does not. ``detail(_:)`` puts words of your own in place of the size.

### Show how an upload stands

![Three files: one 30 percent sent, one being read, and one that was too large, with a Retry button.](attachment-upload)

``state(_:)`` takes one ``AttachmentState``: on its way with or without a known share, being read, arrived, or failed and why. ``onRetry(_:)`` adds a Retry button to a failed file:

@Snippet(path: "tessera/Snippets/TesseraWidgets/AttachmentViews", slice: "upload")

### Give it actions

![A file that arrived, with an Open button and a cross that removes it.](attachment-actions)

The buttons of ``actions(_:)`` are ``Button``s as anywhere else, and ``onRemove(_:)`` adds the ×:

@Snippet(path: "tessera/Snippets/TesseraWidgets/AttachmentViews", slice: "actions")

An attachment with a button is one Tab stop. ← and → move over its buttons, Enter and Space press one, Delete and Backspace remove a removable file, and a button's own key presses it. Each acts once a press, however long the key is held.

### Keep files waiting to be sent in pills

![Two file names in capsules, each with a cross.](attachment-pills)

``TesseraCore/View/attachmentStyle(_:)`` sets how the attachments in a view draw. ``AttachmentStyle/pill`` is the smallest:

@Snippet(path: "tessera/Snippets/TesseraWidgets/AttachmentViews", slice: "pills")

### Show them as tiles

![Two pages with a folded corner and the file type on them, the second still on its way.](attachment-tiles)

``AttachmentStyle/tile`` is 16 cells wide, with a page that shows the file's type above its name:

@Snippet(path: "tessera/Snippets/TesseraWidgets/AttachmentViews", slice: "tiles")

## Topics

### Creating an attachment

- ``init(_:size:)``

### Saying how it stands

- ``state(_:)``
- ``AttachmentState``
- ``detail(_:)``

### Acting on it

- ``onRemove(_:)``
- ``onRetry(_:)``
- ``actions(_:)``

### Changing its look

- ``TesseraCore/View/attachmentStyle(_:)``
- ``AttachmentStyle``
