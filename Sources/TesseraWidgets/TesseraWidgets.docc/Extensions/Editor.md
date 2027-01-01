# ``TesseraWidgets/Editor``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "editor-card", alt: "Two lines of text above a Send button.")
}

Text of many lines a person writes.

## Overview

![An editor holding two lines about the bats and the owl.](editor-log)

An editor edits the text of a binding. It wraps the lines and grows as they are written:

@Snippet(path: "tessera/Snippets/TesseraWidgets/FieldViews", slice: "editor")

Enter breaks the line. With `onSubmit(_:)`, Enter submits instead.

### Send what was written

![An editor holding one line, above the count 49, a Clear button and a Send button with its key.](editor-send)

`buttons(_:)` puts ``Button``s under the text. They can come and go with `if`, and each runs its
own action:

@Snippet(path: "tessera/Snippets/TesseraWidgets/FieldViews", slice: "send")

The key of a button presses it while the editor has the focus, before the editor sees the key.
While the button is disabled, its key is your app's. A key that types a character stays the
text's, so a button with such a key does not show it.

`lineLimit(_:)` keeps the editor to so many lines and scrolls the rest. `characterLimit(_:)`
counts down the characters that are left. It stops nobody typing: past the limit it counts how
many are too many.

### Number the lines

![An editor with a 1 before a line that wraps and a 2 before the next line.](editor-numbers)

`lineNumbers()` numbers each line once, however many rows it wraps to:

@Snippet(path: "tessera/Snippets/TesseraWidgets/FieldViews", slice: "numbers")

### Suggest an ending

![An editor holding The fox is, followed by in the henhouse in a dimmer color.](editor-suggestion)

`suggestedText(_:)` draws an ending after a caret at the end of the text, and the right arrow
types it. Your app decides what to suggest, and `nil` suggests nothing:

@Snippet(path: "tessera/Snippets/TesseraWidgets/FieldViews", slice: "suggestion")

## Topics

### Creating an editor

- ``init(text:)-(String?)``
- ``init(text:)-(Binding<String>)``

### Answering a person

- ``onChange(_:)``
- ``onSubmit(_:)``
- ``buttons(_:)``
- ``ButtonContent``
- ``suggestedText(_:)``

### Showing the text

- ``placeholder(_:)``
- ``lineLimit(_:)``
- ``lineNumbers(_:)``
- ``wrap(_:)``
- ``TesseraCore/View/characterLimit(_:)``

### Limiting what a person can do

- ``readOnly(_:)``
- ``disabled(_:)``
- ``disabled(reason:)``

### Changing its look

- ``TesseraCore/View/editorStyle(_:)``
- ``EditorStyle``
