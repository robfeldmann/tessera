# ``TesseraWidgets/Button``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "button-card", alt: "Three buttons in a row: Feed, Skip, and Free goat, each with its key.")
}

Something a person presses to make something happen.

## Overview

![A row of three buttons: Feed, filled and marked with the key f, then Skip with the key s, then Free goat with the key g.](button-evening)

A button has a label, an action, and usually a key. Pressing the key does the same as clicking
the button, and the button shows the key, so nobody has to be told it:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ButtonViews", slice: "evening")

A button takes no focus: its key works wherever the focus is, and a click runs the action when
the pointer is let go on the button. It is one row high and as wide as its content, and it never
wraps or narrows. A row too narrow for its buttons cuts them off at its edge; put them in a
``Buttons`` to drop whole buttons instead.

### Do something when pressed

![The text says the owl is waiting, above a Feed button with the key f.](button-waiting)

The action changes your app's state, and the screen follows. Here `busy` stays on until the app
turns it off:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ButtonViews", slice: "feeding")

After f, the text has changed and the button spins where its key was. A busy button does nothing
when its key is pressed or it is clicked.

![The text says the owl is being served, and a spinner stands in the Feed button in place of its key.](button-busy)

### Give it a key

![Two buttons: Lock the gates with Control and l, and Save with Command and Enter.](button-chords)

`keyboardShortcut(_:_:)` takes a key, or modifiers and a key, and draws them as one keycap
after the label. Pass an array to the other form when you have the chord as a value. A key is
one character, or `enter`, `esc`, `tab`, `space`, `backspace`, `delete`, `up`, `down`, `left`,
`right`, `home`, `end`, `pageup`, `pagedown`, or `f1` and on, and a modifier is `ctrl`, `alt`,
`shift` or `cmd`. A name Tessera does not know is drawn in the keycap, and no key press matches
it.

@Snippet(path: "tessera/Snippets/TesseraWidgets/ButtonViews", slice: "chords")

A terminal reports the Command key only if it supports the Kitty keyboard protocol, so give an
important action a key that every terminal sends. A button with no key is reached with the
pointer alone.

### Say what it is for

![Three buttons in a row, Feed filled, Count plain, Free in red, and below them Notes without brackets and Lamps on filled.](button-looks)

Give a button a ``ButtonRole`` when what it does matters. `primary` is the main action and is
filled. `destructive` destroys something and is drawn in the error color. A button without a
role takes the ``ButtonStyle`` of the views around it: `automatic`, a soft fill, or `plain`,
the label alone, for a button that should stay out of the way. A role wins over the style.

@Snippet(path: "tessera/Snippets/TesseraWidgets/ButtonViews", slice: "looks")

`pressed(_:)` draws a button held down, for one that turns something on and off. The button
never turns itself: your action does.

### Disable a button

![A bracketed, dimmed button, Open the gate, above the words The lion is out in italic.](button-disabled)

A disabled button is dimmed, takes no click, and does not use its key. `disabled(reason:)` also
records why, but a terminal draws nothing of the reason, so put it beside the button where
someone needs to read it:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ButtonViews", slice: "disabled")

### Disable everything in a view

![Two dimmed buttons, Sell tickets and Open the shop, above the words Closed for the night.](button-closed)

`disabled(_:)` on any view disables every control in it. A control stays disabled there even if
it says otherwise. A view of your own reads `isEnabled` from the environment to draw itself to
match:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ButtonViews", slice: "closed")

### Use an icon

![Three buttons: a plus sign and Add, three dots alone, and Remove with a delete sign.](button-icons)

A button can have an ``Icon`` before its label, or an icon and no label:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ButtonViews", slice: "icons")

Where a terminal cannot show the icon, it is left out. An icon-only button then shows the text
of its `help(_:)`, so give it one.

## Topics

### Creating a button

- ``init(_:icon:role:action:)``
- ``init(icon:role:action:)``
- ``ButtonRole``

### Its key and its state

- ``keyboardShortcut(_:_:)``
- ``keyboardShortcut(_:)``
- ``busy(_:)``
- ``pressed(_:)``
- ``disabled(_:)``
- ``disabled(reason:)``
- ``help(_:)``

### Changing its look

- ``TesseraCore/View/buttonStyle(_:)``
- ``ButtonStyle``

### Related modifiers

- ``TesseraCore/View/disabled(_:)``
