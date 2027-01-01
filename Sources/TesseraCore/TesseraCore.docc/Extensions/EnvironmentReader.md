# ``TesseraCore/EnvironmentReader``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "reader-card", alt: "A day house where the owl is asleep, over a night house where the bat is up.")
}

A view built from the settings of the place it is in.

## Overview

![Two boxes. In the day house the owl is asleep. In the night house the bat is up.](reader-houses)

A view takes what it shows from its properties. Some settings are better set once around many views than passed to each: they are in the environment, and `EnvironmentReader` hands it to a closure that builds the view. Make a key for a setting of your own:

@Snippet(path: "tessera/Snippets/TesseraCore/EnvironmentViews", slice: "key")

Then read it wherever it matters, and set it with `environment(_:_:)` around the views it is for. The same `Sign` is in both houses, and only the night house is after dark:

@Snippet(path: "tessera/Snippets/TesseraCore/EnvironmentViews", slice: "reader")

`EnvironmentReader` draws nothing and takes no room of its own: the stack around it arranges what the closure returns.

### Set a value outside the reader

The closure sees the values set around the reader, including a modifier written on the reader itself. A modifier written inside the closure changes the views under it, not the `environment` the closure was handed.

### Read Tessera's own settings

``EnvironmentValues`` also holds values that Tessera sets or reads: `colorScheme`, which says whether the terminal is light or dark, `defaultStyle`, `lineLimit`, `truncationMode`, and `wording`.

### Make your values Equatable

When a modifier sets a value again, Tessera compares it with the old one to learn whether the views below have to change. A value that isn't `Equatable` counts as changed on every update, so the views below are built again each time, even ``EquatableView``s.

## Topics

### Reading the environment

- ``init(_:)``

### Making and setting values

- ``EnvironmentValues``
- ``EnvironmentKey``
- ``View/environment(_:_:)``
