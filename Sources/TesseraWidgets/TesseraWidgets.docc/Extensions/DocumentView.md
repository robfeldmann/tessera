# ``TesseraWidgets/DocumentView``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "document-card", alt: "A line about feeding foxes with the word dusk underlined, and a comment under it.")
}

A page of text a person comments on, or edits in place.

## Overview

![A winter plan with the words first frost underlined, and a numbered comment in the margin beside them.](document-review)

A document draws Markdown, or plain text, and scrolls by itself. Choose the view by what the
reader does with the text:

- To show Markdown that is only read, use ``MarkdownView``.
- To have it reviewed, give a document ``init(_:format:)`` and ``onComment(_:)``.
- To have it edited, give a document a binding with ``init(text:format:)``.

For a short piece of text to fill in, such as a message, an ``Editor`` or an ``Input`` is the
better fit.

### Review a text

Pass the comments you keep, and hear what the reader does with them:

@Snippet(path: "tessera/Snippets/TesseraWidgets/DocumentViews", slice: "review")

The reader drags over some words and presses Comment, or selects them with Shift and the arrows
and presses Enter:

![The word dusk selected, and a Comment button in the margin beside it.](document-select)

A note opens in the margin. Enter saves it, and ``onComment(_:)`` gets the note and what it is
on. Escape closes the note and leaves what was written there:

![The margin with a comment, and under it an open note reading Why then? with a Save button.](document-note)

Without ``onComment(_:)``, the comments you pass are shown, and can't be written or opened.
Without ``onDeleteComment(_:)``, an open comment has no Delete. With it and without
``onComment(_:)``, a comment opens to be read and deleted.

### Find the words again

A new comment arrives as ``DocumentCommentTarget/quote(_:at:)``: the words as the source writes
them, and where they start, in UTF-16 units from the start of the text. Keep both. Passed back in
a ``DocumentComment``, they put the comment on the occurrence of the words nearest to that place.
The offset is not moved when the text is edited, so after text is added or removed above the
words it can be nearer to another occurrence. A comment whose words are no longer in the text
says so beside the place where they were.

A change to a comment arrives as ``DocumentCommentTarget/comment(_:)`` with the comment's id.

### Keep what is written and not saved

``commentDrafts(_:)`` keeps the notes the reader has written and not saved in your binding, so
that your app can warn before quitting, and open them again when the document comes back. A note
whose words or comment the document does not have, because the text or the comments have not
arrived or no longer hold them, stays in the binding and is shown once they are there.

### Edit a text

![A letter to Ada about otters and a hose, with a hint below it.](document-letter)

A document with a binding edits its source. A double click, or Enter at a word, starts editing
there; Escape or a press outside ends it. The text is written to the binding as the reader types:

@Snippet(path: "tessera/Snippets/TesseraWidgets/DocumentViews", slice: "edit")

![The same letter with a second sentence typed at its end, and a hint that Escape ends the writing.](document-editing)

``startsAtEnd(_:)`` puts a reader who arrives with the keyboard at the last word, which suits a
draft that they carry on. ``onEditingChanged(_:)`` hears the editing start and end. With a
constant binding the document is only read.

A Markdown document shows its source while it is edited and draws it again afterwards.
``DocumentFormat/plainText`` shows the text as it is written both ways.

A document to read with no text draws nothing. One that edits keeps a row to write in.

### Change its words

The buttons and the other words of a document are in `Wording.documentView`, for an app in
another language.

## Topics

### Creating a document

- ``init(_:format:)``
- ``init(text:format:)``
- ``DocumentFormat``

### Commenting

- ``comments(_:)``
- ``onComment(_:)``
- ``onDeleteComment(_:)``
- ``commentDrafts(_:)``
- ``DocumentComment``
- ``DocumentCommentTarget``
- ``DocumentCommentDraft``

### Editing

- ``onEditingChanged(_:)``
- ``startsAtEnd(_:)``

### Related modifiers

- ``TesseraCore/View/readableWidth(_:)``
