# ``TesseraWidgets/Code``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "codeblock-card", alt: "Three numbered lines of Swift under the file name Night.swift, the second marked.")
}

Source code, with line numbers, marks on lines, folds, and a copy button.

## Overview

![The file name Rounds/Morning.swift over eight numbered lines of Swift in color.](codeblock-file)

Use `Code` to show source that a person reads. Give it the text, and say what file it is of with
``path(_:)``, which puts the name over the code and picks the grammar from its ending:

@Snippet(path: "tessera/Snippets/TesseraWidgets/CodeViews", slice: "file")

The colors come from a ``SyntaxHighlighter`` that your program installs, as
<doc:HighlightingCode> shows. Without one, code is plain. For code that is of no file,
``language(_:)`` names the grammar.

The modifiers of `Code` come before those that every view has, such as `frame(height:)` and ``TesseraCore/View/syntaxHighlighter(_:)``.

### Number the lines

``lineNumbers(_:)-(Bool)`` shows the numbers or hides them, ``lineNumbers(from:)`` counts from
another line, and ``lineNumbers(_:)-([Int])`` gives the number of each line, so an excerpt keeps
the numbers of its file. Where the numbers jump, a row separates the lines:

![Lines 12, 18, and 19 of a function, with a row of dots between 12 and 18.](codeblock-excerpt)

@Snippet(path: "tessera/Snippets/TesseraWidgets/CodeViews", slice: "excerpt")

Marks and folds name lines by these numbers, whether the numbers are shown or not.

### Mark lines

A ``CodeMark`` draws a bar and the number of its line in the color of a tone. Its `ranges` pick
out parts of the line, as UTF-8 byte offsets from the start of the line, not as columns: a tab
or an `é` is as many bytes as it takes in the file. A ``SyntaxToken`` counts the same way, but
from the start of the whole source.

![Line 4 with a yellow bar and part of it underlined, and line 7 with a green bar.](codeblock-marks)

@Snippet(path: "tessera/Snippets/TesseraWidgets/CodeViews", slice: "marks")

With ``overview(_:)``, a block that has more lines than rows shows where all its marks are
beside its scroll indicator:

![The first eight lines of a file of 35, with a red and a yellow mark on the scroll indicator for lines 13 and 31, both out of view.](codeblock-overview)

@Snippet(path: "tessera/Snippets/TesseraWidgets/CodeViews", slice: "overview")

### Fold lines away

A ``CodeFold`` takes the place of a range of lines with one row until a person opens it, with
a click or, once the arrow keys have put the cursor on it, Enter or Space:

![Lines 3 to 6 folded into one row that says feed each animal, 4 lines.](codeblock-folds)

![The same code with the fold open over its four lines.](codeblock-folds-open)

@Snippet(path: "tessera/Snippets/TesseraWidgets/CodeViews", slice: "folds")

A fold starts folded; ``CodeFold/expanded(_:)`` starts it open. ``onFold(_:)`` tells your
program when a person opens or closes one.

### Show the first lines only

``preview(lines:)`` shows the start of a long block, then a row that says how many lines follow
and shows them when pressed:

![Three lines of the function and a row that says 5 more lines.](codeblock-preview)

To open it from elsewhere, or to know that it is open, keep that state yourself and pass it to
``preview(lines:isExpanded:)``:

![The whole function, with a row under it that says Show less.](codeblock-preview-open)

@Snippet(path: "tessera/Snippets/TesseraWidgets/CodeViews", slice: "preview")

With a constant binding, or one that refuses the change, the preview stays as the value says. Its row still takes the focus and the key legend still names it: the program decides whether it opens.

### Fit long lines and tall files

A line too long for the width scrolls sideways, over a bar that says how far. With
``longLines(_:)`` it wraps instead, or is cut at the edge:

![One long line three times: scrolled with a bar, wrapped onto two rows, and cut.](codeblock-long)

@Snippet(path: "tessera/Snippets/TesseraWidgets/CodeViews", slice: "long")

Code that has less height than it has lines scrolls with the arrow keys, Page Up and Page Down,
Home, End, and the wheel. Inside a ``ScrollView`` it is as tall as its file and the scroll view
does the scrolling. It takes the focus only while a key has something to do.

``TesseraCore/View/codeTabWidth(_:)-(Int)`` sets how many cells a tab goes to; the default is
two.

![A function whose body is indented four cells.](codeblock-tabs)

@Snippet(path: "tessera/Snippets/TesseraWidgets/CodeViews", slice: "tabs")

### Scroll to a line

``scrollPosition(line:)`` keeps the number of the first line in view in your program. Set it to jump to a line, say the one an error names; a reader who scrolls sets it in turn:

![Seven numbered lines of Swift that start at line 13, partway down a longer file.](codeblock-position)

@Snippet(path: "tessera/Snippets/TesseraWidgets/CodeViews", slice: "position")

The numbers are those of the gutter. A line too near the end to come first stops where the lines do, and your value stays as you set it until the reader moves. A line in a closed fold brings the fold's row into view without opening it.

### Copy the source

``copyable(_:)`` puts a button over the code that copies the whole source, folded lines
included. `c` presses it: the block that has the focus answers, and otherwise the first one that can copy.

![The file name over a function, with a Copy button at the end of the first row.](codeblock-copy)

@Snippet(path: "tessera/Snippets/TesseraWidgets/CodeViews", slice: "copy")

An empty source with no path and no line numbers draws nothing. The words on the button and the rows come from
`Wording`.

## Topics

### Creating code

- ``init(_:)``
- ``path(_:)``
- ``language(_:)``

### Numbering, marking, and folding

- ``lineNumbers(_:)-(Bool)``
- ``lineNumbers(from:)``
- ``lineNumbers(_:)-([Int])``
- ``marks(_:)``
- ``CodeMark``
- ``folds(_:)``
- ``CodeFold``
- ``onFold(_:)``
- ``overview(_:)``

### Fitting the room

- ``longLines(_:)``
- ``LongLines``
- ``preview(lines:)``
- ``preview(lines:isExpanded:)``
- ``scrollPosition(line:)``
- ``copyable(_:)``

### Highlighting

- <doc:HighlightingCode>
- ``SyntaxHighlighter``
- ``SyntaxToken``
- ``SyntaxRole``
- ``TesseraCore/View/syntaxHighlighter(_:)``
- ``TesseraCore/View/codeTabWidth(_:)-(Int)``
- ``TesseraCore/View/codeTabWidth(_:)-((String?)->Int)``
