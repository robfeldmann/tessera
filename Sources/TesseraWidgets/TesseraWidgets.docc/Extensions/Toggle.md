# ``TesseraWidgets/Toggle``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "toggle-card", alt: "Two switches: Night lamp on, Heat lamp off.")
}

A setting that is on or off, with its label beside it.

## Overview

![Two settings with their switches at the end of the row: Night lamp off, Heat lamp on.](toggle-lamps)

A toggle shows a value your app holds and asks for the other one. Give it a binding, and it
writes the new value there:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ToggleViews", slice: "lamps")

The first lamp has the focus, shown in its label. Space or Enter flips the focused toggle, and Tab
moves on to the next. A click on the label or the switch flips it too.

![The same switches after Space, both on.](toggle-on)

### Answer a change yourself

![A switch labelled Flash photos, off, with the hint The owl minds, above the words Nothing has changed.](toggle-answer)

A toggle given a plain `Bool` turns only when your app answers `onChange(_:)` with a new value.
`hint(_:)` puts a line under the label:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ToggleViews", slice: "answer")

Enter flips a toggle and submits nothing, so a form needs its own key or button for that. After
Enter the switch is on:

![The switch on, and below it the words The owl has been warned.](toggle-answered)

### Tick boxes

![Two ticked and empty boxes before their labels: Carrots ticked, Crickets empty.](toggle-boxes)

`toggleStyle(.checkbox)` draws a box before the label, for choices that do not exclude each
other. Set it on a toggle or on any view around several:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ToggleViews", slice: "boxes")

A toggle over a constant binding shows its value and takes no focus, key, or click.

### Other looks

![A small switch before the word Radio, and below it two named sides, Open chosen over Shut.](toggle-styles)

`compactSwitch` puts a small switch before the label. `segmented` names both sides, for a
setting that is not simply on or off; `labels(off:on:)` names them, and the Left and Right keys
choose one:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ToggleViews", slice: "styles")

### Stand for several values

![A box with a dash, Lock every gate, above the boxes of the Aviary, ticked, and the Goat pen, empty.](toggle-mixed)

A toggle over `sources` is on when all of them are on and off when none is. When they differ it
is mixed and shows a dash. Choosing a mixed toggle turns every value on:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ToggleViews", slice: "mixed")

![Every box ticked after choosing the first one.](toggle-all)

A parent that must leave some of its children alone takes a `Bool`, `mixed(_:)`, and
`onChange(_:)` instead.

### Disable a toggle

![A dimmed, empty switch labelled Fill the moat, with The hippo is in it in italic under the label.](toggle-disabled)

A disabled toggle takes no focus, key, or click. `disabled(reason:)` shows why in place of the
hint:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ToggleViews", slice: "disabled")

### Draw your own

![Two circles before their labels: a filled one for Gatehouse and an empty one for Boat shed.](toggle-own)

A ``ToggleStyle`` of your own draws the label, the state, and the hint from a
``ToggleStyleConfiguration``. The toggle still handles focus, keys, and clicks:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ToggleViews", slice: "own")

Show `isMixed`, `isFocused`, `isEnabled`, and `hint` in a style you write. Declare the style
`Equatable`, or everything under it is drawn again at every update.

## Topics

### Creating a toggle

- ``init(_:isOn:)-(_,Bool)``
- ``init(_:isOn:)-(_,Binding<Bool>)``
- ``init(_:sources:isOn:)``

### Its words and its state

- ``hint(_:)``
- ``labels(off:on:)``
- ``mixed(_:)``
- ``disabled(_:)``
- ``disabled(reason:)``
- ``onChange(_:)``

### Changing its look

- ``TesseraCore/View/toggleStyle(_:)``
- ``ToggleStyle``
- ``ToggleStyleConfiguration``
- ``BuiltInToggleStyle``
