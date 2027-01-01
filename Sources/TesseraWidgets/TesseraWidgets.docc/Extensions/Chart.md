# ``TesseraWidgets/Chart``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "chart-card", alt: "A line climbing across a scale from 0 to 120, ending in the number 120, over the words Visitors this week.")
}

Numbers as a picture: how they compare, where they are heading, and what they are made of.

## Overview

![Five bars, one a weekday, with a dashed line marked plan across them that only Friday's reaches above, over the words Otter feeds this week.](chart-bars)

Use a `Chart` when the shape of many numbers says more than the numbers do. The initializer picks the form: bars, a sparkline, lines, areas, a donut bar, or a heatmap. A chart takes numbers as they are, as in `Chart(line: [14.0, 14.5, 15, 17, 18.5])`, or values that carry a label, a tone, or a text for the pointer. For one level against a limit, use a ``Gauge``; for numbers a person looks up, a ``Table``.

Data the chart cannot draw does no harm: without any it draws an empty chart, a value that is not a number leaves a gap or an empty place, and where the room is too narrow the chart drops its scale, its labels, and its oldest columns.

### Compare with bars

Each ``ChartBar`` can have a label under it and a tone of its own, and a ``ChartMark`` draws a line across the chart, such as a target:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ChartViews", slice: "bars")

A bar of zero or less is always a sliver, also where ``domain(_:)`` runs below zero. For data below zero, draw a line.

``ChartBar/help(_:)`` is written where the ``summary(_:)`` is while the pointer is on the bar.

### Show a trend in one row

![A row of small bars rising and falling, over the words visitors, by hour.](chart-spark)

A sparkline is one row high and one column a number, small enough to sit beside a word:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ChartViews", slice: "spark")

A ``Table`` cell can hold one too, with ``TableCell/spark(_:tone:min:max:)``.

### Follow a value through time

![A line of dots rising and falling across a scale in degrees, ending at 15.5 degrees, with hours under it.](chart-line)

`unit(_:)` goes after the numbers, and ``labels(_:)`` names the points:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ChartViews", slice: "line")

Where the points of a line or area outnumber the columns, each column shows the largest value of those in it, so a short dip, such as an outage, can vanish. To show dips, pass the lowest value of each step.

Whole numbers from an `[Int]` are converted on the way in: `Chart(line: visits.map(Double.init))`.

``lastValue(_:)-(Bool)`` turns off the number at the end of the line, and ``ChartValue/help(_:)`` explains one point.

### Compare several series

![Two climbing lines named Juniper and Bramble over five months.](chart-lines)

Give each ``ChartSeries`` a name. ``domain(_:)`` sets the ends of the scale, which otherwise starts at zero or the lowest value below it:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ChartViews", slice: "lines")

### Fill the space under a line

![A filled shape with a gap in it, growing to the words 12 h today.](chart-area)

An area shows smaller changes than a line in the same rows. A `nil` leaves a gap, and ``lastValue(_:)-(SpansConvertible)`` writes your own words at the end:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ChartViews", slice: "area")

![Two filled shapes falling together, finches in front of parrots, on a scale in kilograms.](chart-areas)

Several areas share one scale, the smallest in front. Without color, areas and donut segments have four textures, so a fifth looks like the first:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ChartViews", slice: "areas")

### Split a total into shares

![A bar in three textures with a legend: feeding, cleaning, and belly rubs, with their hours and shares.](chart-donut)

A donut is one bar cut into its ``ChartSegment``s, with the total above and a row for each below. ``total(_:)`` replaces the sum and ``caption(_:)`` follows it:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ChartViews", slice: "donut")

### Shade a grid

![A grid of shaded cells for dusk, night, and dawn across a week.](chart-heatmap)

A heatmap takes rows of numbers from 0 to 1. ``rows(_:)`` and ``columns(_:)`` name them, and ``cellHelp(_:)`` gives the pointer something to say:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ChartViews", slice: "heatmap")

### Change the look

![A stepped line with rounded corners, over the words Geese on the pond.](chart-style)

`controlSize(_:)` picks how tall bars, lines, and areas are, `token(_:)` picks a color, and ``TesseraCore/View/chartLineStyle(_:)`` draws lines as joined steps in place of dots:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ChartViews", slice: "style")

## Topics

### Creating a chart

- ``init(bars:)-([ChartBar])``
- ``init(bars:)-(Sequence<Double>)``
- ``init(spark:)-([ChartBar])``
- ``init(spark:)-(Sequence<Double>)``
- ``init(line:)-([ChartValue])``
- ``init(line:)-(Sequence<Double>)``
- ``init(line:)-(Sequence<Double?>)``
- ``init(lines:)``
- ``init(area:)-([ChartValue])``
- ``init(area:)-(Sequence<Double>)``
- ``init(area:)-(Sequence<Double?>)``
- ``init(areas:)``
- ``init(donut:)``
- ``init(heatmap:)``

### Describing the data

- ``ChartBar``
- ``ChartValue``
- ``ChartSeries``
- ``ChartSegment``

### Setting what every chart shows

- ``summary(_:)``
- ``unit(_:)``
- ``token(_:)``
- ``controlSize(_:)``

### Setting a scale

- ``domain(_:)``
- ``domain(min:max:)``
- ``marks(_:)``
- ``ChartMark``

### Setting lines and areas

- ``labels(_:)``
- ``lastValue(_:)-(Bool)``
- ``lastValue(_:)-(SpansConvertible)``
- ``ChartLineStyle``
- ``TesseraCore/View/chartLineStyle(_:)``

### Setting a donut

- ``total(_:)``
- ``caption(_:)``

### Setting a heatmap

- ``rows(_:)``
- ``columns(_:)``
- ``ChartColumn``
- ``cellHelp(_:)``
