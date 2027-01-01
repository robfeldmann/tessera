# ``TesseraWidgets/Avatar``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "avatar-card", alt: "Five initialed tiles, each with a mark for how that keeper is doing.")
}

A little tile that stands for someone or something.

## Overview

![Three tiles of initials and one with a person icon.](avatar-names)

Use an `Avatar` to say who: a person, a bot, a team or a project. Give it a name and it shows the initials:

@Snippet(path: "tessera/Snippets/TesseraWidgets/AvatarViews", slice: "names")

A name of several words gives the first character of its first and last words, and a name of one word its first two. Punctuation is skipped, so `(bot) ci` is `BC`, and so are ASCII symbols, so `<bot> ci` is `BC` too and `~rob` is `RO`. A symbol second in a name of one word stays, so `C++` is `C+`. A name in any script keeps its own characters, and an emoji counts as one. An avatar with no name, or a name of nothing but spaces, punctuation and symbols, shows the `user` icon.

### Stand for a bot, a team or a project

![Three tiles: fe, mb, and a branch icon.](avatar-squares)

``square(_:)`` keeps the initials as written and not bold, where a person's are in capitals and bold. `icon` puts a symbol in place of the initials. Under the ASCII charset most symbols have no form that fits a tile, and the tile reads the name's initials instead, or with no name the first letters of the symbol's own name, such as `[CH]` for `.check`:

@Snippet(path: "tessera/Snippets/TesseraWidgets/AvatarViews", slice: "squares")

### Choose a size

![The same initials in four sizes, the last three rows high.](avatar-sizes)

``controlSize(_:)`` draws the initials on their fill with ``ControlSize/xs``, adds rounded ends with ``ControlSize/sm``, a blank on each side of the initials with ``ControlSize/md``, the standard size, and three rows with ``ControlSize/lg``. Under the ASCII charset every size is `[AL]`:

@Snippet(path: "tessera/Snippets/TesseraWidgets/AvatarViews", slice: "sizes")

### Say how they are doing

![Five tiles, followed by a check, a warning sign, a cross, a clock and a dotted circle.](avatar-status)

``status(_:)`` adds a mark after the tile in a ``Tone``. Each tone has a shape of its own, so a status reads without color and under the ASCII charset:

@Snippet(path: "tessera/Snippets/TesseraWidgets/AvatarViews", slice: "status")

The tile keeps its width. Where there is less room than the tile and its mark, both are cut at the edge.

## Topics

### Creating an avatar

- ``init(_:icon:)``

### Changing its look

- ``square(_:)``
- ``controlSize(_:)``
- ``ControlSize``
- ``status(_:)``
