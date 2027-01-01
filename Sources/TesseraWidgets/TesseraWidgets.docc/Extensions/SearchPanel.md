# ``TesseraWidgets/SearchPanel``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "searchpanel-card", alt: "A panel over the page with a search field and the rows Otter, Owl, Badger and Bat.")
}

A sheet over the page in which a person searches rows and chooses one.

## Overview

![A panel titled Residents with a search field, a count, and four rows, the first selected.](searchpanel-open)

Use a search panel for a command palette, a file finder, or any choice among more options
than a ``Picker`` shows well. It is open from when it is in the page, and takes the keys
until your app takes it out:

@Snippet(path: "tessera/Snippets/TesseraWidgets/SearchPanelViews", slice: "open")

Typing goes to the search field and leaves the rows whose label holds the letters, in their
order; the first of them is selected. The arrows and the page keys move the selection. Enter,
or a click on the selected row, chooses it. Escape, or a click outside, closes the panel and
does the action of `onClose(_:)`. The panel is drawn no more from then on: take it out of the
page there, and put it back to open it again. A key held down chooses one row, even when that row leaves and another takes its place. A held Enter can still act twice: see <doc:HeldKeysAndClicks>.

Each row is a ``SearchPanelItem``, with a value of your own `Hashable` type. Rows may show the
same label; their values tell them apart.

### Show more of the selected row

![A panel with names at the left and a note on the selected one at the right.](searchpanel-preview)

Give the panel a binding to know which row is selected, and a view of it to stand beside the
rows or under them:

@Snippet(path: "tessera/Snippets/TesseraWidgets/SearchPanelViews", slice: "preview")

While there are rows, one is selected. When nothing is, or when the selected row goes, the
panel selects the first one, or the one now in its place, and writes it to the binding. A
panel made without a selection keeps it itself, and one made with a plain value leaves it to
`onSelect(_:)`. Over a `.constant` binding the selection neither moves nor is chosen.

The preview stands beside the rows in a panel of the size `.lg` or `.screen`. The default
size and a narrow window put it under the rows, and a narrower window leaves it out. With
`preview(_:)` the preview always stands under them, or is hidden for a while.

### Do more than choose

![A panel with a bar of three buttons at its foot, Feed the main one.](searchpanel-actions)

The bar at the foot holds a ``SearchPanelAction`` for each thing to do. An action whose
closure takes a value acts on the selected row, and is dimmed when there is none; one whose
closure takes nothing always works:

@Snippet(path: "tessera/Snippets/TesseraWidgets/SearchPanelViews", slice: "actions")

The action with the shortcut `enter` takes the place of `onActivate(_:)`, and the one with
`esc` that of `onClose(_:)`. An action leaves the panel open unless your app takes it out.

### Ask before an action

![A panel whose first row asks Release Otter?, with the buttons Keep and Release.](searchpanel-question)

Give an action `confirm` to ask a question in the place of the selected row first:

@Snippet(path: "tessera/Snippets/TesseraWidgets/SearchPanelViews", slice: "question")

`y` says yes and does the action; Escape, or a click outside the panel, keeps the row. Enter
presses the button the cursor marks, which the arrows and Tab move. The question of a
destructive action starts on the button that keeps the row, so Enter alone never destroys. Any
other question starts on the button that does the action.

Where the terminal reports no key releases, an Enter that comes soon after another answers
nothing, so the Enter that asked the question, held, does not answer it. Press it again after a
short pause.

The question is about the row that was selected when it was asked. When that row goes or is
disabled, or the action is no longer the same, the question closes and nothing is done.

### Show facts in columns

![A panel with the columns Weight and Eats, the weights at the right of theirs.](searchpanel-columns)

The braces of `columns(_:)` hold the columns, and `facts(_:)` gives a row one text for each, in
their order:

@Snippet(path: "tessera/Snippets/TesseraWidgets/SearchPanelViews", slice: "columns")

A row with fewer facts than there are columns has empty cells, and facts past the last column
are not drawn. A narrow panel leaves out the column with the smallest `priority(_:)` first; one
without a priority goes last.

The braces take `if`, `else` and `for`. Put a column that is not always there last, or give the
rows other facts without it, since a fact belongs to the column in its place.

### Divide the rows into sections

![A panel with the headers Water and Air, each over two rows.](searchpanel-sections)

Rows next to each other that name the same section share its header:

@Snippet(path: "tessera/Snippets/TesseraWidgets/SearchPanelViews", slice: "sections")

Keep the rows of a section together: a section whose rows are apart shows its header again. A
search that leaves a section no rows leaves out its header.

### Show rows under rows

![A panel in which the row Barn is open over Loft and Stalls, and Pond is closed.](searchpanel-tree)

A row with `children(_:)` is a branch. Right opens it and Left closes it, as does a click on
its arrow; Enter chooses it like any other row.

@Snippet(path: "tessera/Snippets/TesseraWidgets/SearchPanelViews", slice: "tree")

Branches are closed at first, and the panel keeps which are open. Use `expanded(_:)` to hold
that yourself. While there is text in the search field every branch is open, and a match keeps
the branches it is in.

### Divide the rows by scope and tab

![A panel with a column of homes at its left and the tabs All and Awake over its rows.](searchpanel-scopes)

Scopes stand beside the rows and tabs over them. Each writes the value a person chooses to your
binding, and you give the panel the rows of it:

@Snippet(path: "tessera/Snippets/TesseraWidgets/SearchPanelViews", slice: "scopes")

Tab moves the keys from the rows to the scopes, then to the tabs. When the new rows take a while, set
`state(_:)` to `.loading` until they are there: the rows of the old scope could be chosen until
then. A panel with no room for the scopes at its side lists them in a menu in its head.

### Keep keys of your own while it is open

The keys of the page under the panel do nothing while it is open. A key written on the panel
itself with `keyBinding` still works there, and a ``KeyLegend`` lists it:

@Snippet(path: "tessera/Snippets/TesseraWidgets/SearchPanelViews", slice: "keys")

Use chords with Ctrl or keys such as F2: a letter goes to the search field. A key the panel has a
use for stays the panel's. All of them wait while it asks a question or shows a menu, but for
Ctrl-C. Write `keyBinding` before any modifier that lays out or adds a layer, such as `padding`,
`frame` or `toasts`: a key written after one, or on a stack that holds the panel, is one of the
page's.

### Find the rows yourself

![A panel with the letter b in its search field and the rows Badger and Bat.](searchpanel-matched)

When the rows come from a file system or a database, hold the text of the search field in
`query(_:)` and say in `matched(to:)` which text the rows answer, exactly as the field had it:

@Snippet(path: "tessera/Snippets/TesseraWidgets/SearchPanelViews", slice: "matched")

The panel shows such rows as they are. Until they are those of the text in the field, the
last ones stay in sight and none can be chosen, so that a quick Enter never opens a row of an
earlier search. While there is nothing to show yet, `state(_:)` says that the rows load, or
that they could not be loaded. The search field takes typing all the while.

### Keep a long list quick

The panel redraws as quickly over ten thousand rows as over ten when `items` stays the same
array. Make the array when what it shows changes, not in every `body`.

## Topics

### Creating a search panel

- ``init(items:)``
- ``init(items:selection:)-(_,Value?)``
- ``init(items:selection:)-(_,Binding<Value>)``
- ``init(items:selection:)-(_,Binding<Value?>)``
- ``SearchPanelItem``
- ``SearchPanelMark``
- ``SearchPanelChip``
- ``Chip``

### Adding a preview

- ``init(items:preview:)``
- ``init(items:selection:preview:)-(_,Value?,_)``
- ``init(items:selection:preview:)-(_,Binding<Value>,_)``
- ``init(items:selection:preview:)-(_,Binding<Value?>,_)``
- ``preview(_:)``
- ``SearchPanelPreview``

### Answering a person

- ``onSelect(_:)``
- ``onActivate(_:)``
- ``onClose(_:)``
- ``actions(_:)``
- ``SearchPanelAction``

### Searching

- ``placeholder(_:)``
- ``query(_:)``
- ``onEdit(_:)``
- ``matched(to:)``

### Dividing the rows

- ``scopes(selection:items:)``
- ``SearchPanelScope``
- ``tabs(selection:items:)``
- ``SearchPanelTab``

### Naming it

- ``title(_:)``
- ``subtitle(_:)``
- ``icon(_:)``
- ``noun(_:)``

### Showing its rows

- ``columns(_:)``
- ``SearchPanelColumn``
- ``ColumnBuilder``
- ``expanded(_:)``
- ``layout(_:)``
- ``SearchPanelLayout``
- ``current(_:)``
- ``empty(_:)``
- ``state(_:)``
- ``message(_:)``
- ``SearchPanelState``
- ``size(_:)``
- ``SearchPanelSize``
