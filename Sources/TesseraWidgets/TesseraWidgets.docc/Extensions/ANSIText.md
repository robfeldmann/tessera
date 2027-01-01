# ``TesseraWidgets/ANSIText``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "ansitext-card", alt: "Two test results, one with a green tick and one with a red cross, over a line in bold red that says 1 of 2 failed.")
}

Output of a program, with the colors and attributes its escape codes give it.

## Overview

![The output of a test run: five results with green ticks and a red cross, a link, and a line in bold red.](ansitext-output)

Use `ANSIText` to show what another program printed, such as a build or a test run. Give it the
text with its escape sequences:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ANSITextViews", slice: "output")

Colors, bold, italic, underline, and links apply. The 16 basic colors are the terminal's own, so
they match what the program looks like in a shell. Sequences that move to another line, clear
the screen, or set a title are dropped. A tab goes to the next multiple of eight cells.

Use ``Text`` for words your own program writes: it takes its colors from the theme.

The modifiers of `ANSIText` come before those that every view has, such as `frame(height:)`.

### Show a line that was written over

A carriage return, a backspace, and the sequences that erase part of a line change what came
before, so a progress line is one row that shows where it got to:

![One row: Unloading hay, done.](ansitext-rewrite)

@Snippet(path: "tessera/Snippets/TesseraWidgets/ANSITextViews", slice: "rewrite")

### Wrap the lines

A line wider than the view goes on in the next row, at whatever character the width reaches, as
in a terminal. ``columns(_:)`` wraps it sooner:

![A sentence wrapped after 24 cells, in the middle of words.](ansitext-columns)

@Snippet(path: "tessera/Snippets/TesseraWidgets/ANSITextViews", slice: "columns")

### Show the first lines only

``preview(lines:)`` shows the start of a long output, then a row that says how many lines follow
and shows them when pressed, with a click or with Enter or Space while the output has the focus:

![Three lines of the test run and a row that says 5 more lines.](ansitext-preview)

To open it from elsewhere, or to know that it is open, keep that state yourself and pass it to
``preview(lines:isExpanded:)``:

![The whole test run, with a row under it that says Show less.](ansitext-preview-open)

@Snippet(path: "tessera/Snippets/TesseraWidgets/ANSITextViews", slice: "preview")

With a constant binding, or one that refuses the change, the preview stays as the value says. Its row still takes the focus and the key legend still names it: the program decides whether it opens.

### Follow output as it arrives

``followsEnd(_:)`` keeps the last line in view while the text grows, in a view with less height
than it has lines. A reader who scrolls up stays there, and a mark counts the lines that came
since; End goes back to following:

![The last four lines of the test run, with a scroll indicator.](ansitext-follow)

@Snippet(path: "tessera/Snippets/TesseraWidgets/ANSITextViews", slice: "follow")

With ``followsEnd(_:)``, a preview shows the last lines, and its row counts the earlier ones
above them.

Output that has less height than it has lines scrolls with the arrow keys, Page Up and Page
Down, Home, End, and the wheel. Inside a ``ScrollView`` it is as tall as its lines and the scroll
view does the scrolling. It takes the focus only while a key has something to do. Text with no
characters draws nothing. The words on the rows come from `Wording`.

## Topics

### Creating output

- ``init(_:)``

### Fitting the room

- ``columns(_:)``
- ``preview(lines:)``
- ``preview(lines:isExpanded:)``
- ``followsEnd(_:)``
