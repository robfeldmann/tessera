# ``TesseraWidgets/Rule``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "rule-card", alt: "Two notes about the octopus, with a line that says Tuesday between them.")
}

A line across the width with a label in its middle, or a row that marks a point in a list of entries.

## Overview

![Two notes about the octopus, with a line that says Tuesday between them.](rule-days)

Use a rule to say what starts here, such as a day in a log:

@Snippet(path: "tessera/Snippets/TesseraWidgets/CardViews", slice: "days")

A rule is always horizontal and as wide as the room it gets. It is one row high, or three for a note in a frame. For a line without words, or an upright one between the children of a row, use a `Divider`.

### Say what happened, and when

![Two rules: a green check, Gates locked, and 21:40; then a yellow warning sign, Owl missing, and 21:55.](rule-label)

An `icon` goes before the label and a `time` after it. You write the time as it should read. A `tone` colors the line and the icon:

@Snippet(path: "tessera/Snippets/TesseraWidgets/CardViews", slice: "label")

A narrow rule cuts the label first, down to eight columns, then leaves out the time:

![The first rule at half the width: the label ends in an ellipsis, and the time is gone.](rule-narrow)

### Put a view at the end

![A rule that says Evening round, with 2 of 3 after the line.](rule-end)

@Snippet(path: "tessera/Snippets/TesseraWidgets/CardViews", slice: "tally")

### Mark a point without a line

![Four rows: a line that says Night shift, a note that Kai joined, a framed note that a tank was cleaned by Kai, and a tag that says Lights out.](rule-kinds)

`kind(_:)` changes what the rule draws. A `note` is a quiet row with its time at the trailing edge, and gets a frame when there is a view at its end. A `pin` is a tag at the leading edge:

@Snippet(path: "tessera/Snippets/TesseraWidgets/CardViews", slice: "kinds")

## Topics

### Creating a rule

- ``init(_:icon:time:)``
- ``init(_:icon:time:end:)``

### Choosing what it draws

- ``kind(_:)``
- ``RuleKind``

### Related modifiers

- ``TesseraCore/View/tone(_:)``
