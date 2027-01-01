# ``TesseraCore/EquatableView``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "equatable-card", alt: "The line Otter: 2 meals, over a Feed button.")
}

A view that is built again only when its value changes.

## Overview

![After one press of Feed, the view says the otter had 1 meal, and the log under it says 1 too.](equatable-meals)

On each update, Tessera builds the `body` of a view again, and the views under it. When a view is `Equatable` and equals the one from the last update, Tessera keeps what it built then and looks no further. Use it for a view that is costly to build and seldom changes. `equatable()` wraps such a view in an `EquatableView`:

@Snippet(path: "tessera/Snippets/TesseraCore/EquatableViews", slice: "meals")

@Snippet(path: "tessera/Snippets/TesseraCore/EquatableViews", slice: "wrapper")

Conforming to `Equatable` is what saves the work. Tessera compares any `Equatable` view, so `equatable()` adds nothing but a mention, at the place the view is used, that it may be kept.

A change in the environment around the view builds it again, equal or not.

### Compare everything the body shows

`==` is a promise that two equal values look and act the same. Leave a property out and its changes don't show. This view compares only the animal's name:

@Snippet(path: "tessera/Snippets/TesseraCore/EquatableViews", slice: "stale")

The keeper presses Feed. The log counts the meal, and the view still says none:

![After one press of Feed, the view says the otter had 0 meals, while the log under it says 1.](equatable-stale)

The closures are old too. The kept view calls the ones it was built with, so a closure that captured a value, such as the count at that moment, keeps using it. Closures can't be compared, so have them read what changes when they run, as `feed` does with the app's `meals`.

The same goes for a class. If a view holds a reference, the old view and the new one hold the same object, which equals itself however much it has changed. Pass the values the body shows.

## Topics

### Creating an equatable view

- ``init(_:)``
- ``View/equatable()``
