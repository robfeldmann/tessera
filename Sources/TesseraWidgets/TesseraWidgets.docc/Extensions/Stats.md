# ``TesseraWidgets/Stats``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "stats-card", alt: "Visitors 412 and animals fed 38 side by side, and escapes 0 under them.")
}

Headline figures side by side, each with its name above and a remark below.

## Overview

![Three figures with lines between them: 412 visitors since 9:00, 38 animals fed of 41 with a warning sign, and 0 escapes with a check.](stats-figures)

Use `Stats` for the few numbers a page opens with, one ``StatsItem`` to a figure:

@Snippet(path: "tessera/Snippets/TesseraWidgets/PairViews", slice: "figures")

A `tone` colors the figure. In a terminal without color, the figure gets the tone's mark, as in the pictures here. Four figures are plenty; for more, use a ``KeyValueView``.

### Let them wrap

![The same figures in less room: two on the first row and the third under the first.](stats-wrapped)

Figures that don't fit one row go to the next, whole, and line up in columns. Each label, figure and remark stays on one row, cut short when it must be.

## Topics

### Creating the figures

- ``init(_:)``
- ``StatsItem``
