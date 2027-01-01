# ``TesseraWidgets/Buttons``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "buttons-card", alt: "Three buttons joined into one: Feed, Weigh, and Tuck in, with dividers between them.")
}

Several buttons that read as one control.

## Overview

![Three buttons joined into one, with dividers between Feed, Weigh, and Tuck in.](buttons-owl)

Use a group for actions on one thing, such as the choices for one animal. The buttons sit
together between one pair of ends, and each keeps its key, role, and state:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ButtonViews", slice: "group")

`label` names the group for tests and assistive tools. It is not drawn.

### Mark the main action

![One filled control holding Feed and Later.](buttons-primary)

When every button in the group is primary, the whole group is filled:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ButtonViews", slice: "main-action")

### Fit a narrow terminal

![Three joined buttons: Feed, Sweep, and Lock up.](buttons-wide)

A group drops whole buttons when it does not fit, and never cuts a label. It drops the lowest
`layoutPriority` first, and among equals the trailing one:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ButtonViews", slice: "drop")

At 22 columns, Sweep is gone. Its key still works, and a ``KeyLegend`` lists it.

![The same group narrower, with only Feed and Lock up.](buttons-narrow)

### Make a tool strip

![A strip of three icon buttons: a plus sign, dots, and a delete sign.](buttons-tools)

`buttonsStyle(.toolbar)` draws icon buttons without dividers in a soft well, for the tools of a
pane:

@Snippet(path: "tessera/Snippets/TesseraWidgets/ButtonViews", slice: "tools")

The default, `automatic`, draws `joined`, the look of the other
pictures.

## Topics

### Creating a group

- ``init(label:content:)``

### Changing its look

- ``TesseraCore/View/buttonsStyle(_:)``
- ``ButtonsStyle``
