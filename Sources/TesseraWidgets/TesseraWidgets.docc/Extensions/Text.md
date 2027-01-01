# ``TesseraWidgets/Text``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "text-card", alt: "A feeding report of four lines, with fed in green, hungry in yellow, and ate the list in bold red.")
}

Words on the screen, wrapped or cut to the room they get.

## Overview

![The octopus opened the lid again. Weigh it down with the big rock. The note takes three lines.](text-note)

Give `Text` a string. It wraps at spaces, and it is as wide as its longest line and as tall as its lines:

@Snippet(path: "tessera/Snippets/TesseraWidgets/TextViews", slice: "note")

A line break in the string starts a new line.

### Say what a word means

![Owl fed, with fed in green. Otter hungry since noon, with hungry in yellow. Goat ate the list, the last three words in bold red. Under them a gray line: written by the night keeper.](text-tokens)

Build the text from several `TextSpan`s, and give a span the tokens for what it means:

@Snippet(path: "tessera/Snippets/TesseraWidgets/TextViews", slice: "tokens")

The theme picks the colors, so the report looks right on a light and a dark terminal. Tokens add up: `strong` and `error` make bold red.

| Token | What it draws |
| --- | --- |
| `success`, `warning`, `error`, `info`, `pending`, `accent` | The color of that name |
| `muted`, `dim` | Quieter text, `dim` the quietest |
| `strong`, `title` | Bold |
| `emphasis` | Italic |
| `link` | Underlined in the accent color |
| `mark` | A highlight behind the words |
| `code`, `number` | The colors of inline code and of a number |
| `path` | The folders quiet, and the file name plain |
| `inserted`, `deleted` | Added text, and removed text struck through |
| `typo` | Underlined as a mistake |
| `key` | A keycap, as in ``KeyCaps`` |
| `hide` | Nothing |

Some terminals have no color. There `success` and `error` look the same, so let the words carry the meaning too.

To pick a color yourself, give the span a `Style` instead of tokens.

### Draw a sign on every terminal

![Two lines, a filled green circle for the closed aviary and an empty red circle for the open goat pen.](text-sign)

A few terminals draw only ASCII. Give a sign a second form for them:

@Snippet(path: "tessera/Snippets/TesseraWidgets/TextViews", slice: "sign")

@TabNavigator {
    @Tab("Unicode") {
        ![A filled circle before Aviary closed, and an empty circle before Goat pen open.](text-sign)
    }
    @Tab("ASCII") {
        ![A star before Aviary closed, and the letter o before Goat pen open.](text-sign-ascii)
    }
}

Make both forms the same width, so that the lines stay aligned.

### Keep long text short

![The first two lines of the penguins' march, the second ending in an ellipsis.](text-limit)

`lineLimit(_:)` keeps the first lines and ends the last one in `…`:

@Snippet(path: "tessera/Snippets/TesseraWidgets/TextViews", slice: "limit")

`lineLimit(nil)` shows every line again. `truncationMode(_:)` says where the last line is cut:

![The boot's description on three lines, cut at its end, at its start, and in its middle.](text-cuts)

@Snippet(path: "tessera/Snippets/TesseraWidgets/TextViews", slice: "cuts")

A path that is cut in the middle gives up its folders from the front and keeps the file name:

![An ellipsis, then night/2026/ in gray and owl-awake.png.](text-path)

@Snippet(path: "tessera/Snippets/TesseraWidgets/TextViews", slice: "path")

### Choose where lines break

![The same tag three times in 16 columns: broken before the tag, broken inside it at the edge, and cut on one line.](text-wrap)

By default a word moves whole to the next line. With `character` a line fills to the edge and breaks anywhere, and with `none` it doesn't break at all:

@Snippet(path: "tessera/Snippets/TesseraWidgets/TextViews", slice: "wrap")

Long lines are hard to read. Under `measure(.prose)` no line is longer than 80 columns, however wide the terminal is.

## Topics

### Creating text

- ``init(_:style:)``
- ``init(_:)-(TextSpan...)``
- ``init(_:)-([TextSpan])``
- ``init(_:)-(SpansConvertible)``

### Styling words

- ``TesseraCore/TextSpan/init(_:tokens:)``
- ``TesseraCore/TextSpan/init(_:ascii:tokens:)``
- ``SpanToken``
- ``Spans``
- ``SpansConvertible``

### Fitting text

- ``wrap(_:)``
- ``lineLimit(_:)``
- ``truncationMode(_:)``
- ``measure(_:)``
- ``TextWrap``
- ``TextMeasure``

### Offering a choice

- ``tag(_:)``

### Reading text back

- ``content``
- ``spans``
