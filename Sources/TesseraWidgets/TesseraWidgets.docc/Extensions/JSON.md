# ``TesseraWidgets/JSON``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "json-card", alt: "A vet's report about an owl as a tree, one field to a row.")
}

A JSON text as a tree a person can fold and unfold, such as a server's reply.

## Overview

![Five rows: animal owl, then visit, unfolded into weight 1.4, awake false, and diet, a list that is folded and cut at the edge.](json-report)

Give it the text. Keys stand in the order they are written and numbers as they are spelled.
The fields of the value at the top always show. `expanded(depth:)` says how many levels of
objects and lists under them start unfolded; without it, every one is folded:

@Snippet(path: "tessera/Snippets/TesseraWidgets/JSONViews", slice: "report")

A value that does not fit in its row has a chevron and shows its start. Up and down move a
cursor over the values, right unfolds one and then goes into it, left folds it or goes out,
and Enter and Space fold or unfold. After four times down and once right, the list is unfolded:

![The same report with the cursor on diet, unfolded into its four entries: mice, beetles, crickets and one moth.](json-unfolded)

The view keeps its folds, cursor and scroll itself and sends nothing to your app. JSON values
have no identity, so when the text changes, the cursor and the folds stay with the key or the
position in a list where they were.

It is as tall as its rows, and scrolls when it is offered less. Each level is indented by two
columns and nothing scrolls sideways, so a very deep value in a narrow view runs off its edge.

### Show a reply while it arrives

A text cut off in the middle is not JSON yet. Say with `partial(_:)` that more is coming, and
the text is shown as it stands until it parses:

@Snippet(path: "tessera/Snippets/TesseraWidgets/JSONViews", slice: "arriving")

![Four numbered lines of a reply about a chameleon, the last one cut off in the middle of a string.](json-arriving)

### Text that is not JSON

A complete text that does not parse is shown with its lines numbered, under the line, column
and reason of its first mistake. After a text shown with `partial(_:)`, the message comes
below it, so no line moves. Here a comma is missing:

![A message that a comma is missing on line 3, over the numbered lines of the text, with line 3 marked.](json-mistake)

`Wording.json` has the words of the message.

## Topics

### Creating a tree

- ``init(text:)``

### Setting how it shows

- ``expanded(depth:)``
- ``partial(_:)``
