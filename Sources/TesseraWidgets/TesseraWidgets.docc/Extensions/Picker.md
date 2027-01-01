# ``TesseraWidgets/Picker``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "picker-card", alt: "Three radio buttons under Doors: Shut, Ajar chosen, Open.")
}

A choice of one from a set of options, with its label beside it.

## Overview

![A row reading Lighting, then Dusk, with a mark that opens it.](picker-menu)

A picker shows one value of your app's and asks for another. Give it a binding, and it writes
the choice there:

@Snippet(path: "tessera/Snippets/TesseraWidgets/PickerViews", slice: "menu")

Enter, Space, the down arrow, or a click opens the menu. The arrows move in it, Enter chooses,
and Escape closes it. A key held down chooses once, so it does not open the menu again. A held Enter can still act twice: see <doc:HeldKeysAndClicks>.

![The same picker open, with a menu of Dusk, ticked, Moonlight, and Starlight under it.](picker-open)

Each ``Choice`` is a `Text` with a tag, the value it stands for. The tags have the type of the
selection. Of two options with the same tag, the picker offers the first.

### Answer a choice yourself

![Three radio buttons under Keeper, Ada chosen, above the words Nobody has been told.](picker-radio)

A picker given a plain value changes only when your app answers `onChange(_:)` with a new one.
`pickerStyle(.radioGroup)` keeps every option in sight:

@Snippet(path: "tessera/Snippets/TesseraWidgets/PickerViews", slice: "answer")

The group takes the focus once. An arrow key moves to the next option and chooses it, and goes
past the last to the first:

![Bram chosen, above the words Bram has the night rounds.](picker-answered)

Set `axis(.horizontal)` to put the radio buttons in a row.

### Put the choices side by side

![The label Doors beside three segments, Shut filled, then Ajar and Open.](picker-segments)

`pickerStyle(.segmented)` suits two to four short words:

@Snippet(path: "tessera/Snippets/TesseraWidgets/PickerViews", slice: "segments")

The left and right arrows choose and stop at the ends, where radio buttons go round. Segments
that do not fit beside their label stand under it, and a row too narrow for all of them shows
the menu.

### Search the options

![An open picker labelled Supper with m typed, listing Mealworms, Mice, and Plums, and 3 at the end of the search line.](picker-search)

`searchable(_:)` lets a person type to narrow the menu. While the closed picker has the focus, a
letter or a digit opens the menu and starts the search, so it does not reach the shortcuts of
the program; a ``KeyLegend`` says `open, or type to search`. `placeholder(_:)` is what the closed
picker shows while its `Binding` to an optional value holds `nil`:

@Snippet(path: "tessera/Snippets/TesseraWidgets/PickerViews", slice: "search")

### Describe the options

![An open menu with Owl and Nightjar under Birds, Owl hinting Awake late, and Bat, dimmed and Asleep, and Aye-aye under Others.](picker-options)

A ``Choice`` can have an icon and a hint, and can be disabled with a reason. A ``Section``
puts a heading over its options in the menu:

@Snippet(path: "tessera/Snippets/TesseraWidgets/PickerViews", slice: "options")

Options are built as the views of a stack are, with `if`, `switch`, `for`, and `ForEach`. A
picker whose value no option is tagged with shows none chosen, and the value stays as it is
until a person chooses.

### Fit it in a line

![The words Sorted by before a small filled picker showing Name, above Grouped by before a picker with no fill showing Habitat.](picker-small)

A picker without a label sits well after words of your own. `controlSize(.sm)` makes a menu's
trigger as wide as its choice, and `pickerStyle(.quietMenu)` draws one with no fill:

@Snippet(path: "tessera/Snippets/TesseraWidgets/PickerViews", slice: "small")

### Disable a picker

![A dimmed picker labelled Moat showing Full, with The hippo is in it in italic under it.](picker-disabled)

A disabled picker takes no focus, key, or click. `disabled(reason:)` says why:

@Snippet(path: "tessera/Snippets/TesseraWidgets/PickerViews", slice: "disabled")

A picker over a constant binding shows its choice and takes no input either.

## Topics

### Creating a picker

- ``init(_:selection:options:)-(_,Value?,_)``
- ``init(_:selection:options:)-(_,Binding<Value>,_)``
- ``init(_:selection:options:)-(_,Binding<Value?>,_)``
- ``Choice``
- ``ChoiceBuilder``

### Its words and its state

- ``placeholder(_:)``
- ``searchable(_:)``
- ``axis(_:)``
- ``controlSize(_:)``
- ``ControlSize``
- ``disabled(_:)``
- ``disabled(reason:)``
- ``onChange(_:)``

### Changing its look

- ``TesseraCore/View/pickerStyle(_:)``
- ``PickerStyle``
