# ``TesseraWidgets/List``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "list-card", alt: "Four animals with their homes, one under another, Owl selected.")
}

Rows a person moves through and selects one of.

## Overview

![Otter, Owl, Badger, and Bat, each with its home, in four rows. Owl is selected, with a bar before it.](list-rows)

A list shows rows and which of them is selected. Give it a binding, and it writes the value of
the row a person selects there:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ListViews", slice: "rows")

The value of a row is what `ForEach` knows it by. An `id(_:)` on the row wins over that. Give
every row its own value: rows that share one are selected together, and the arrow keys go past
them all at once.

The list takes the focus once: the arrow keys select the row before or after, Home and End the
first and the last, and a click the row under the pointer. A list with nothing to select,
activate, or scroll to takes no focus. One that selects keeps it while it has no rows, so
reloading them takes a person nowhere else.

Whenever the selected row leaves the list, the list writes the value of the row after it, or
of the one before when it was the last. That goes for a row your app deletes, and also for one
that a filter hides or that moves to another list.

Any view can be a row. An ``Item`` is the usual one: only an item shows the bar and the color
of the selection. A row is one line high, and what is taller is cut.

### Answer a row yourself

![The four animals with Owl selected, above the words Owl has eaten.](list-answer)

A list given a plain value selects another row only when your app answers `onSelect(_:)` with a
new one. `onActivate(_:)` runs on Enter or a double click:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ListViews", slice: "answer")

A press acts once: a key held down or a double click activates one row, even when that row leaves the list and another takes its place. A held Enter can still act twice: see <doc:HeldKeysAndClicks>.

`rowActivates(on: .firstPress)` lets a single click activate a row, which suits a tap on a
phone.

### Fit a long list

![Doors 9 to 12 with Door 12 selected and a scroll indicator at its end beside them, above the words Door 12 is shut.](list-scroll)

A list with more rows than its room scrolls by itself, and the page keys move by a screenful.
`max(lines:)` keeps it shorter than its room:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ListViews", slice: "scroll")

The wheel scrolls the rows and leaves the selection where it is. In a ``ScrollView`` or a pane
of a ``SplitView``, the list shows every row and scrolls with what is around it.

A list with thousands of rows builds only those in sight, as long as its `ForEach` makes one
view for each element. An `if` with an `else` is one view when each branch is. With an `if`
without an `else`, in the `ForEach` or in the `body` of a row view of your own, or with several
views for an element, the list builds every row to count them, and so it does when the row is
an `AnyView`.

A modifier on the `ForEach` goes on each of its rows: `disabled()` has the keys and clicks pass
all of them over, and a tone colors them all. A row is one line high, so a border isn't drawn
and padding or a frame counts only at the sides. The same holds for the rows in a view of your
own, a `VStack` or an `AnyView`. An `HStack`, a `ZStack` or a `Box` is a single row.

A `keyBinding` on a `ForEach` is gone while the `ForEach` is empty. Put a key that adds the
first row on the list.

A ``TimelineView`` is a single row too, whatever it holds, so put it inside the `ForEach` and
not around it. A row whose timeline shows nothing for a while stays as a blank row.

### Put headings between the rows

![Owl and Otter under the words Awake now, and Badger under Asleep. Owl is selected.](list-headings)

Give a row you write out its value with `id(_:)`. A row without one is shown, and the keys and
clicks pass it over. A `ForEach` around another one, as for sections, names none of the rows
in it, so its headings are passed over too:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ListViews", slice: "headings")

A list whose selection is `nil` selects its first row when it takes the focus. A list made
without a selection has rows to read and none to select.

### Say that nothing is there

![The dimmed words Nobody has escaped.](list-empty)

`empty(_:)` is what a list without rows shows:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ListViews", slice: "empty")

### Disable a list

`disabled(_:)` on a list stops its focus, its keys, and its clicks, and `disabled(_:)` on an
``Item`` dims that row and passes it over. A row is also passed over when a view around it,
such as a stack, is disabled or inert. The list doesn't look into the `body` of a view of your
own, so put `disabled(_:)` on that view instead of inside it. A list over a constant binding shows its selection
and only scrolls.

## Topics

### Creating a list

- ``init(selection:content:)-(Binding<Value>,_)``
- ``init(selection:content:)-(Binding<Value?>,_)``
- ``init(selection:content:)-(Value?,_)``
- ``init(content:)``
- ``Item``

### Answering a row

- ``onSelect(_:)``
- ``onActivate(_:)``
- ``TesseraCore/View/rowActivates(on:)``
- ``RowActivation``

### Its height and its words

- ``max(lines:)``
- ``empty(_:)``
