# ``TesseraWidgets/Field``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "field-card", alt: "A password input under the label Password, with a hint below it.")
}

A control with a label, and a hint or an error under it.

## Overview

![An Email field above a required Password field with the hint The owl knows it.](field-form)

A field names the control inside it. The control keeps its own binding and keys:

@Snippet(path: "tessera/Snippets/TesseraWidgets/FieldViews", slice: "form")

A press on the label moves the focus to the control. `required()` marks the label with a star.

### Say what is wrong

![A Weight field holding a lot, with Enter a number under it in the error color.](field-error)

An error takes the place of the hint and marks the control, and a warning does the same more
quietly:

@Snippet(path: "tessera/Snippets/TesseraWidgets/FieldViews", slice: "error")

Hand `error(_:)` the message your app may have: `nil` is no error, and the hint shows again.
`warning(_:)` and `hint(_:)` take `nil` too. For a control that is wrong with nothing to say about
it, `error(_:)` and `warning(_:)` take a `Bool`.

### Line up a form

![Three fields with their labels right-aligned in a column before their inputs.](field-grid)

`fieldStyle(.grid)` puts each label before its control, in a column as wide as `labelWidth(_:)`
says:

@Snippet(path: "tessera/Snippets/TesseraWidgets/FieldViews", slice: "grid")

## Topics

### Creating a field

- ``init(_:content:)``

### Its notes

- ``hint(_:)``
- ``error(_:)-7kt25``
- ``error(_:)-(Bool)``
- ``warning(_:)-4sqfq``
- ``warning(_:)-(Bool)``
- ``required(_:)``

### Changing its look

- ``labelWidth(_:)``
- ``TesseraCore/View/fieldStyle(_:)``
- ``FieldStyle``
