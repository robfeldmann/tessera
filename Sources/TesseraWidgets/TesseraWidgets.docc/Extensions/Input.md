# ``TesseraWidgets/Input``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "input-card", alt: "A text input holding the name Bramble.")
}

One line of text a person types.

## Overview

![A text input holding Bramble.](input-name)

An input edits the text of a binding, and shows a placeholder while there is none:

@Snippet(path: "tessera/Snippets/TesseraWidgets/FieldViews", slice: "input")

The arrows, Home and End move the caret, Shift with them selects, and a press or a drag does the
same with the pointer. Enter goes on to your app, unless `onSubmit(_:)` takes it. An input
without a binding tells `onChange(_:)` what the text would become, and shows it once your app
passes it back.

### Search

![An input saying Search the animals, with a slash at its end, above a list of four animals.](input-search)

`keyCaps(_:)` draws a key at the end of an input nobody is typing in. It only tells of the key:
`keyBinding` is what moves the focus there. `clearable()` adds a mark that empties the text, and
Escape does the same:

@Snippet(path: "tessera/Snippets/TesseraWidgets/FieldViews", slice: "search")

Here the slash was pressed and `er` typed:

![The input holding er and a ringed cross, above a list with only Fern in it.](input-search-typed)

### Add buttons

![An input holding The owl winked, with a Sign button after it, above the words Signed: 0.](input-buttons)

`buttons(_:)` puts ``Button``s after the input, and each runs its own action:

@Snippet(path: "tessera/Snippets/TesseraWidgets/FieldViews", slice: "buttons")

The key of a button presses it while the input has the focus, before the input sees the key.
While the button is disabled, its key is your app's. Here Enter was pressed:

![The input empty and the Sign button dimmed, above the words Signed: 1.](input-signed)

A key that types a character stays the text's, so a button with such a key does not show it.

### Step a value

![An input reading Feed, 12, worms, with an up and a down arrow at its end.](input-stepper)

`stepper(onIncrement:onDecrement:)` adds two arrows, which the up and down arrow keys press
too. The input writes nothing itself, so your app says what the next value is:

@Snippet(path: "tessera/Snippets/TesseraWidgets/FieldViews", slice: "stepper")

### Hide a secret

![Eight dots, with the word Show after them.](input-secret)

`secret()` draws dots in place of the text. The word at the end shows it and hides it again:

@Snippet(path: "tessera/Snippets/TesseraWidgets/FieldViews", slice: "secret")

A secret is never copied, shown or not.

## Topics

### Creating an input

- ``init(text:)-(String?)``
- ``init(text:)-(Binding<String>)``

### Answering a person

- ``onChange(_:)``
- ``onSubmit(_:)``
- ``buttons(_:)``
- ``ButtonContent``
- ``stepper(onIncrement:onDecrement:)``
- ``clearable(_:)``
- ``suggestedText(_:)``

### Saying what it is for

- ``placeholder(_:)``
- ``icon(_:)``
- ``prefix(_:)``
- ``suffix(_:)``
- ``unit(_:)``
- ``keyCaps(_:_:)``
- ``keyCaps(_:)``
- ``TesseraCore/View/characterLimit(_:)``

### Limiting what a person can do

- ``secret(_:)``
- ``revealed(_:)``
- ``readOnly(_:)``
- ``disabled(_:)``
- ``disabled(reason:)``

### Changing its look

- ``TesseraCore/View/inputStyle(_:)``
- ``InputStyle``
