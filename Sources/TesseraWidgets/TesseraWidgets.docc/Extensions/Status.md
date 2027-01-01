# ``TesseraWidgets/Status``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "status-card", alt: "A strip along the bottom of a window: a moon and the words Night house at one end, a count to feed and a clock at the other.")
}

A row of short facts along an edge of the window.

## Overview

![A window with a line of text and, at its bottom, a rule over a row: Night house at the left, 2 to feed and 04:20 at the right.](status-bar)

Use a `Status` for what a person glances at: where they are, what is waiting, the time. It is two rows tall, a rule and under it its segments in the order written, so a `Spacer` in a column puts it at the bottom. A ``StatusItem`` is one segment: text, an icon, or both. A `Spacer` in the strip splits the segments into a group at each end:

@Snippet(path: "tessera/Snippets/TesseraWidgets/StatusViews", slice: "bar")

A strip with nothing to show keeps its two rows, so the page above it doesn't move when segments come and go. It takes no focus.

### Color a segment by what it says

![Four segments: a green check before Fed, Owl is out in blue, a red bell before Otters, and a turning spinner before Cleaning.](status-tones)

``StatusItem/tone(_:)`` colors a segment's icon, or its text when it has no icon. A segment can hold views too, such as a ``ProgressView``:

@Snippet(path: "tessera/Snippets/TesseraWidgets/StatusViews", slice: "tones")

### Say what goes first in a narrow window

![The strip at 70 columns, with four segments: Night house, The otters took the herring, 3 awake, and 04:20.](status-wide)

![The same strip at 36 columns: Night house, and the warning cut short with an ellipsis. The other two are gone.](status-narrow)

When the row is too narrow, the strip removes whole segments, the lowest `layoutPriority` first. Between equals, the segments nearest the middle go first. `frame(minWidth: .characters(16))` lets a segment's text be cut down to 16 columns before the segment is dropped; a `.fraction` of the row works too. A plain number, `frame(minWidth: 16)`, means the same to the strip, and also keeps a shorter segment 16 columns wide. Write `layoutPriority` after the frame:

@Snippet(path: "tessera/Snippets/TesseraWidgets/StatusViews", slice: "narrow")

A view other than a `StatusItem` keeps its width and is never removed. A ``KeyLegend`` is the exception: it fits itself to the row.

### Put buttons in the strip

![A strip with a bolt and Lamps on at one end and a Switch button with its key, l, at the other.](status-buttons)

The strip takes the keys of the enabled buttons in it. A key still works, and the key legend names it, when the row is too narrow to draw its button:

@Snippet(path: "tessera/Snippets/TesseraWidgets/StatusViews", slice: "buttons")

## Topics

### Creating a status strip

- ``init(content:)``

### Filling it

- ``StatusItem``
