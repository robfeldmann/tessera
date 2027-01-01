# ``TesseraWidgets/Card``

@Metadata {
    @DocumentationExtension(mergeBehavior: override)
    @PageImage(purpose: card, source: "card-card", alt: "A card titled Tank 2 with a wrench, the word octopus, and the status Running.")
}

A frame around views, with a heading in its top edge that can say how their work stands.

## Overview

![A card titled Tank 2 with a wrench, the word octopus, and the status Running at the end of its top edge.](card-cleaning)

Use a card for one thing among several, such as a task, with its name and its status in the frame:

@Snippet(path: "tessera/Snippets/TesseraWidgets/CardViews", slice: "card")

A card fills the width it gets. A `Box` is the plainer view: a frame with a title, as wide as its content, and a choice of borders.

### Show how the work stands

![Six empty cards, whose top edges say Done, Running, Pending, Ask, Canceled, and Failed, each with its own mark.](card-statuses)

Each status has a mark, a word, and a color, so it reads without color too. A running one spins:

@Snippet(path: "tessera/Snippets/TesseraWidgets/CardViews", slice: "statuses")

The words are in the `card` group of `Wording`, for an app in another language. When the heading gets tight, the status shrinks to its mark, then the `meta` words go, and only then is the title cut:

![The first card at half the width: only the spinner is left of the status, and octopus is gone.](card-narrow)

### Show which one is selected

![Two cards side by side. Goat has a thin frame, and Hare a heavy one in the accent color.](card-selected)

@Snippet(path: "tessera/Snippets/TesseraWidgets/CardViews", slice: "selected")

### Fold it, and leave a preview

![A card titled Owl sightings that shows the first sighting, and says that 2 more lines are hidden.](card-preview)

A card that is `collapsible(_:)` and `collapsed(_:)` shows its heading alone. `preview(_:)` keeps the first lines in sight:

@Snippet(path: "tessera/Snippets/TesseraWidgets/CardViews", slice: "preview")

The card doesn't fold itself. Your app keeps whether it is open and passes it in.

### Put a view at the end of the heading

![A card titled Bees with the number 41,206 at the end of its top edge.](card-end)

@Snippet(path: "tessera/Snippets/TesseraWidgets/CardViews", slice: "bees")

### Leave out the frame

![The heading Hare as a plain row with Done at its end, and one line set in below it.](card-bare)

`cardStyle(.bare)` draws a card, or every card in a view, without a frame:

@Snippet(path: "tessera/Snippets/TesseraWidgets/CardViews", slice: "bare")

## Topics

### Creating a card

- ``init(_:icon:meta:content:)``
- ``init(_:icon:meta:content:end:)``
- ``init(icon:meta:content:header:)``
- ``init(icon:meta:content:header:end:)``

### Showing its state

- ``status(_:)``
- ``WorkStatus``
- ``selected(_:)``

### Folding it

- ``collapsible(_:)``
- ``collapsed(_:)``
- ``preview(_:)``
- ``CardPreview``

### Changing its look

- ``inset(_:)``
- ``TesseraCore/View/cardStyle(_:)``
- ``CardStyle``

### Related modifiers

- ``TesseraCore/View/tone(_:)``
