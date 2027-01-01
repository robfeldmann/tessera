# ``TesseraWidgets/OneTimeCodeField``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "code-card", alt: "Six cells in two groups of three, the first four filled.")
}

A short code, typed one character to a cell.

## Overview

![Six cells in two groups of three, holding 314, above the hint The code is on the owl's collar.](code-door)

Give the field a binding and the number of cells. `group(_:)` sets how many cells stand
together:

@Snippet(path: "tessera/Snippets/TesseraWidgets/FieldViews", slice: "code")

Each character typed fills a cell and moves to the next, and a pasted code fills them all.

### Check the code

![Four cells with a dot in each, above The owl shakes its head in the error color.](code-wrong)

Your app reads the binding and says what it thinks of the code with `state(_:)`. `mask(.dot)`
hides the characters:

@Snippet(path: "tessera/Snippets/TesseraWidgets/FieldViews", slice: "wrong")

## Topics

### Creating a field

- ``init(text:length:)-(String?,_)``
- ``init(text:length:)-(Binding<String>,_)``

### Its code

- ``onChange(_:)``
- ``group(_:)``
- ``mask(_:)``
- ``OneTimeCodeFieldMask``
- ``state(_:)``
- ``OneTimeCodeFieldState``
- ``hint(_:)``
- ``disabled(_:)``
- ``disabled(reason:)``

### Changing its look

- ``TesseraCore/View/oneTimeCodeFieldStyle(_:)``
- ``OneTimeCodeFieldStyle``
