# ``TesseraWidgets/Section``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "section-card", alt: "A heading that says Awake at night, with two animals set in below it behind a vertical line.")
}

A heading with the views that belong to it set in below, behind a vertical line.

## Overview

![A heading that says Awake at night, with two animals set in below it behind a vertical line.](section-night)

Use a section to group a few rows of a page under a name, without the weight of a frame:

@Snippet(path: "tessera/Snippets/TesseraWidgets/CardViews", slice: "section")

The heading stays on one line and is cut when it is too long. A section adds no space around itself, so the stack it is in decides how far apart two sections are.

### Fold it away

@TabNavigator {
    @Tab("Open") {
        ![Two sections, Aviary and Aquarium, each with two animals.](section-open)
    }
    @Tab("Folded") {
        ![Aviary is a heading alone, its chevron pointing right. Aquarium still shows its animals.](section-folded)
    }
}

The section doesn't fold itself. Your app keeps whether it is open, changes that on a key it chooses, and passes it to `collapsed(_:)`. Only a section that is also `collapsible(_:)` folds:

@Snippet(path: "tessera/Snippets/TesseraWidgets/CardViews", slice: "fold")

Views in a folded section keep their state. The chevron is there in every section, also in one that can't fold.

### Build the heading from views

![A heading of the word Octopus and a red badge that says escaped.](section-header)

@Snippet(path: "tessera/Snippets/TesseraWidgets/CardViews", slice: "header")

## Topics

### Creating a section

- ``init(_:content:)-(_,()->Content)``
- ``init(content:header:)``

### Folding it

- ``collapsible(_:)``
- ``collapsed(_:)``

### Grouping choices

- ``init(_:content:)-94551``
