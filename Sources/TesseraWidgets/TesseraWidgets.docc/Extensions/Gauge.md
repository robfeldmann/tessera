# ``TesseraWidgets/Gauge``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "gauge-card", alt: "Three bars: towels under half full, bedding past a warning mark, and bibs nearly full with an error mark.")
}

How full something is, as a bar, a ring, or a grid of blocks.

## Overview

![A bar about two thirds full, followed by the words Pool water.](gauge-level)

Use a `Gauge` for a level in a range, such as the water in a pool or the space used on a disk. Give it the level, the range, and a title:

@Snippet(path: "tessera/Snippets/TesseraWidgets/GaugeViews", slice: "level")

The range is 0 to 1 when you leave it out. A bar fills the width it gets and keeps at least eight cells beside its texts. Where that leaves no room, the texts move under the bar, or wrap beside a ring, or end in an ellipsis when there is one row only, and a narrower bar or grid takes fewer cells so that the lit part still shows the level. A bar or grid with fewer than four cells is drawn as a ring, and under five columns one row holds only the ring and the warning or error sign, or the sign alone. A level outside the range draws an empty or a full gauge. With a `nil` level and no parts, the level is unknown and a bar draws a dashed track. For work that is in progress, use a ``ProgressView`` instead.

### Warn when it fills up

![Three bars: towels under half full, bedding past a warning mark, and bibs nearly full with an error mark.](gauge-thresholds)

``thresholds(_:)`` takes the levels, in the units of the range, at which the fill turns to the warning color and then to the error color. A sign after the bar says the same without color:

@Snippet(path: "tessera/Snippets/TesseraWidgets/GaugeViews", slice: "thresholds")

A tone of your own, set with `tone(_:)`, replaces both colors and signs.

### Stack the parts of a whole

![One bar with a solid stretch of hay and a hatched stretch after it, followed by Hay of 40 bales.](gauge-parts)

Give the gauge one ``GaugePart`` for each share, left to right. A part takes a color from its `token`, can be striped with `hatch`, and ``GaugePart/gap(_:)`` leaves empty track between two parts. ``total(_:)`` writes what the parts count against after the title:

@Snippet(path: "tessera/Snippets/TesseraWidgets/GaugeViews", slice: "parts")

The thresholds read the parts added up, unless you pass `value:`.

### Mark a point on the bar

![A bar two thirds full with a tick further along the track, followed by 26 kg.](gauge-marks)

A ``GaugeMark`` is a tick at a place in the range, such as a limit or a target. ``currentValueLabel(_:)`` writes the current amount after the bar. A title, a current value and a total are written in that order:

@Snippet(path: "tessera/Snippets/TesseraWidgets/GaugeViews", slice: "marks")

### Choose a size

![Three bars for finches, parrots, and geese: a slim one, a standard one, and one two rows tall.](gauge-sizes)

``controlSize(_:)`` draws a slim bar with ``ControlSize/sm`` and a bar two rows tall with ``ControlSize/lg``:

@Snippet(path: "tessera/Snippets/TesseraWidgets/GaugeViews", slice: "sizes")

### Count in blocks

![A grid of twenty small squares with twelve lit, and a row of six cells with four lit.](gauge-blocks)

`gaugeStyle(.blocks)` draws a grid ten squares wide, with two, five, or ten rows for the three sizes. ``steps(_:)`` draws one row of that many cells, from 1 to 20:

@Snippet(path: "tessera/Snippets/TesseraWidgets/GaugeViews", slice: "blocks")

### Fit it in one cell

![Three rings filled by different amounts, named sloth, otter, and owl.](gauge-ring)

`gaugeStyle(.ring)` draws each gauge as one character that fills clockwise. Set on a stack, it applies to every gauge inside:

@Snippet(path: "tessera/Snippets/TesseraWidgets/GaugeViews", slice: "ring")

## Topics

### Creating a gauge

- ``init(value:in:)``
- ``init(_:value:in:)``
- ``init(parts:value:in:)``
- ``init(_:parts:value:in:)``

### Setting what it shows

- ``currentValueLabel(_:)``
- ``total(_:)``
- ``thresholds(_:)``
- ``Thresholds``
- ``marks(_:)``
- ``GaugeMark``
- ``GaugePart``

### Changing its look

- ``TesseraCore/View/gaugeStyle(_:)``
- ``GaugeStyle``
- ``controlSize(_:)``
- ``steps(_:)``
