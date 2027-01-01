# ``TesseraWidgets/Tree``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "tree-card", alt: "A tree with the branch Night house open over Owl and Bat, above closed branches.")
}

An outline of your own values whose branches fold.

## Overview

![A tree in which Night house is open over Owl and Bat, and Owl is selected. River bank and Sick bay are closed, and Gate lodge has no arrow.](tree-places)

Use a tree for values that nest, such as files in folders. For rows that do not nest, use a
``List``. For a JSON text, use a ``JSON`` view.

Give the tree your values and a key path to the values under each one. A value whose path gives
`nil` is a leaf. One that gives an empty collection is a branch with nothing in it, which has an
arrow and opens and closes. The closure makes a ``TreeItem`` for each row:

@Snippet(path: "tessera/Snippets/TesseraWidgets/TreeViews", slice: "places")

The values are `Identifiable`, or you name what tells them apart with `id:`, as in `ForEach`.
No two values of one tree may be alike in that, whatever branch they are in.

The arrows move the selection. Right opens a closed branch or steps into an open one, and Left
closes an open branch or steps out to the one above. Space folds a branch too, as does Enter,
and a click on its arrow, which also selects that branch.

### Choose what is selected

The selection is the identity of a value. With a binding, as above, the tree marks the row the
binding names, or none while it is `nil`, and writes to it what a person selects. A tree made
without a selection keeps it itself, and `onSelect(_:)` tells your app each time it moves; the
row selected at the start is not reported. Given a plain value, or a `.constant` binding, the
program alone moves it; over a `.constant` binding, branches still fold but no leaf is
activated.

When a change to your data means the tree no longer shows the selected row, because it was
removed or moved into a closed branch, the tree selects the row that was after it in its
branch, or else the one before it, or else the one now where it was. A branch with nothing
left in it is selected itself, and when the branch goes too, the tree chooses beside it in the
same way. When a person folds a branch over the selection, the branch is selected. When your
app folds it through `expanded(_:)`, the selection stays as it was and the mark shows on the
branch.

### Keep which branches are open

![A tree with Night house open, above the text 1 of 3 open.](tree-open)

The tree keeps its open branches itself. To keep them in your app, for one to save them, give
`expanded(_:)` a binding to the identities of the open ones:

@Snippet(path: "tessera/Snippets/TesseraWidgets/TreeViews", slice: "open")

Every branch in the set is open and every other one is closed. An identity your data does not
hold just now stays in the set, so a branch that a filter hides for a while comes back as it
was. A tree that keeps its own folds does the same.

### Open a branch at first

![A tree in which River bank is open and Night house is closed.](tree-start)

In a tree that keeps its own folds, `expanded(_:)` on an item opens its branch when it first
shows:

@Snippet(path: "tessera/Snippets/TesseraWidgets/TreeViews", slice: "start")

### Mark the rows

![A tree whose leaves have a moon icon, and whose branch Sick bay has a warning sign.](tree-parts)

An item takes an icon, and a tone for it. An item without an icon takes the tone on its title:

@Snippet(path: "tessera/Snippets/TesseraWidgets/TreeViews", slice: "parts")

The folder and file icons need a Nerd Font. Without one they are blank, and the row keeps their
room. Drawn in ASCII, they show as `[D]` and `[F]`.

### Act on a leaf

![A tree with Owl selected, above the text Visited Owl.](tree-activate)

`onActivate(_:)` does something with a leaf a person chooses with Enter or a double click.
Branches are never activated:

@Snippet(path: "tessera/Snippets/TesseraWidgets/TreeViews", slice: "activate")

A press acts once: a key held down or a double click activates one leaf, even when that leaf leaves the tree and another takes its place. A held Enter can still act twice: see <doc:HeldKeysAndClicks>.

### Say that there is nothing

![The text Nobody is in, where a tree would be.](tree-empty)

`empty(_:)` gives the text for a tree with no rows:

@Snippet(path: "tessera/Snippets/TesseraWidgets/TreeViews", slice: "empty")

### Give it room

A tree is as tall as its rows. In less room it shows the rows around the selection, beside a
scroll mark in its last column, and the wheel and the page keys move through the rest. A title
too long for its row is cut and ends in `…`. In a tree only a few columns wide, the indent,
arrow, and icon leave no room for a title.

In a terminal, a tree reads the values of a closed branch only when it opens, so a large tree
costs what it shows. That makes a tree fit for data that is costly to reach, such as the files
of a folder. Picturing or testing a tree with the harness reads every branch, closed ones too.

## Topics

### Creating a tree

- ``init(_:children:content:)``
- ``init(_:children:selection:content:)-(_,_,ID?,_)``
- ``init(_:children:selection:content:)-(_,_,Binding<ID>,_)``
- ``init(_:children:selection:content:)-(_,_,Binding<ID?>,_)``
- ``init(_:id:children:content:)``
- ``init(_:id:children:selection:content:)-(_,_,_,ID?,_)``
- ``init(_:id:children:selection:content:)-(_,_,_,Binding<ID>,_)``
- ``init(_:id:children:selection:content:)-(_,_,_,Binding<ID?>,_)``
- ``TreeItem``

### Folding

- ``expanded(_:)``

### Answering a person

- ``onSelect(_:)``
- ``onActivate(_:)``

### Showing nothing

- ``empty(_:)``
