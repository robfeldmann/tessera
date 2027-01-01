# ``TesseraWidgets/Diff``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "diff-card", alt: "A line of Swift, then the line after it as it was and as it is, with the number that changed marked.")
}

The changes between two versions of a text, in one column or side by side.

## Overview

![A function in which one line changed: the old line on a red fill, the new one on a green fill with the added words marked. A row counts eleven unchanged lines before a second change.](diff-unified)

Use `Diff` to show a change that a person reads before keeping it. Give it a patch in unified
format, the output of `git diff` or `diff -u`, and say what file it changes with ``path(_:)``,
which picks the grammar from the name's ending:

@Snippet(path: "tessera/Snippets/TesseraWidgets/DiffViews", slice: "patch")

Each line carries its number and a sign. A line that changed is filled, and where an old and a
new line are alike enough, the words that differ stand on a stronger fill. Between two hunks a
row counts the lines that did not change, with the line the patch names after `@@`. File header
lines are not drawn, except where a second file, a rename, or a copy begins.

The colors of the code come from a ``SyntaxHighlighter`` that your program installs, as
<doc:HighlightingCode> shows. Without one, the signs and fills still say what changed. For a
diff of no file, ``language(_:)`` names the grammar.

The file is not named on screen. A ``Card`` titled with it does that:

![A card titled Rounds/Morning.swift around the diff, with a Copy button at its top.](diff-titled)

@Snippet(path: "tessera/Snippets/TesseraWidgets/DiffViews", slice: "card")

The modifiers of `Diff` come before those that every view has, such as `frame(height:)` and
``TesseraCore/View/diffStyle(_:)``.

### Show it side by side

A diff of 112 cells or more puts the old lines on the left and the new on the right. To choose,
set a ``DiffStyle`` on the diff or on any view around it:

![The same change in two columns, the old file on the left and the new on the right.](diff-split)

@Snippet(path: "tessera/Snippets/TesseraWidgets/DiffViews", slice: "split")

A patch whose lines were all added, or all removed, stays in one column.

### Give the hunks yourself

If your program has the changed lines and no patch, pass them as ``DiffHunk`` values. Each line
starts with `+`, `-`, or a space. `oldStart` and `newStart` are the numbers a `@@` line of the
unified format would give: the first line of the hunk in each version, or, for a version with
no lines in it, the line before the change, 0 at the start of the file:

![Three lines, numbered 4 and 5, where a serving of 3 became 5.](diff-hunks)

@Snippet(path: "tessera/Snippets/TesseraWidgets/DiffViews", slice: "hunks")

`Diff` does not compare two texts. It shows a comparison your program or a tool has made.

### Fit long lines and tall patches

A long line wraps, so that its end, which may be all that changed, stays in view. With
``longLines(_:)`` the lines scroll sideways instead, over a bar that says how far, or are cut
at the edge:

![One long changed line three times: wrapped, scrolled with a bar under it, and cut.](diff-long)

@Snippet(path: "tessera/Snippets/TesseraWidgets/DiffViews", slice: "long")

A diff is as tall as its patch. Put a tall one in a ``ScrollView``:

![The first seven rows of the diff, with a scroll indicator at the right.](diff-scroll)

@Snippet(path: "tessera/Snippets/TesseraWidgets/DiffViews", slice: "scroll")

### Copy the patch

``copyable(_:)`` puts a button over the diff that copies it in unified format: the text you gave,
or one written from your hunks. `c` presses it: the view that has the focus answers, and
otherwise the first one that can copy.

Hunks do not say which file they change. Name it with ``path(_:)``, as a path from the root of
the repository, and the copied text starts with the `---` and `+++` lines that `git apply`
needs, though the diff does not draw them. A file that the hunks create or delete as a whole has
`/dev/null` for the side where it does not exist. A text you gave is copied as it is, whatever
the path says.

A diff takes the focus while its lines can be scrolled sideways, and whenever it has a Copy
button. An empty patch says No changes, and has no Copy button. The words on the button and the rows come
from `Wording`.

## Topics

### Creating a diff

- ``init(_:)``
- ``init(hunks:)``
- ``DiffHunk``
- ``path(_:)``
- ``language(_:)``

### Choosing the layout

- ``TesseraCore/View/diffStyle(_:)``
- ``DiffStyle``

### Fitting the room and copying

- ``longLines(_:)``
- ``copyable(_:)``

### Highlighting

- <doc:HighlightingCode>
- ``SyntaxHighlighter``
