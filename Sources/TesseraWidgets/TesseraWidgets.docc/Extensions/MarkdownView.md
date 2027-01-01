# ``TesseraWidgets/MarkdownView``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "markdown-card", alt: "A heading Otters, a line about dawn and dusk, and a list with one item checked off.")
}

Markdown drawn as text to read.

## Overview

![A warning, a table of two otters and the fish they get, and a list of chores, under the heading Feeding the otters.](markdown-guide)

Use a Markdown view to show text that has headings, lists, tables or code: a guide, an answer,
a release note. It takes the source as a string:

@Snippet(path: "tessera/Snippets/TesseraWidgets/DocumentViews", slice: "read")

It draws headings, emphasis, links, lists and tasks, quotes, callouts such as `> [!WARNING]`,
tables and blocks of code. A link is a link of the terminal, which opens it if it can.

A Markdown view is only for reading. To have the reader comment on the text, or edit it, use
``DocumentView``, which draws the same Markdown with a margin for comments and edits its source
in place.

It doesn't scroll by itself: put a long page in a ``ScrollView``. A table or a block of code
that is too wide for the room scrolls sideways, and takes the focus while it can. A view with
no text draws nothing.

### Keep lines short enough to read

![A paragraph wrapped at thirty columns, and a line of code below it that runs wider.](markdown-width)

Prose wraps at 72 cells, however wide the room is. ``TesseraCore/View/readableWidth(_:)``
changes that for every Markdown view and document inside the view you put it on. Code and
tables take the width they need:

@Snippet(path: "tessera/Snippets/TesseraWidgets/DocumentViews", slice: "width")

### Mark words in the text

![A sentence with a name in cyan and two words underlined.](markdown-marks)

``marks(_:)`` draws every occurrence of some words in your own style, such as a mention or a
search match, without changing the source. It matches in running prose, not in code:

@Snippet(path: "tessera/Snippets/TesseraWidgets/DocumentViews", slice: "marks")

### Change its words

The titles of callouts and the word before an image's description are in `Wording.markdown`,
for an app in another language.

## Topics

### Creating a Markdown view

- ``init(_:)``

### Marking words

- ``marks(_:)``

### Related modifiers

- ``TesseraCore/View/readableWidth(_:)``
