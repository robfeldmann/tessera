# ``TesseraWidgets``

@Metadata {
    @PageImage(purpose: icon, source: "widgets-icon", alt: "Octopus icon.")
    @PageImage(purpose: card, source: "widgets-card", alt: "Mosaic of an octopus with eight curling arms.")
}

The kind library: one Tessera view for each kind it takes from the Tern Surface Protocol (TSP) reference, under `@_spi(Kinds)`, with the screen stack, the scroll and split views, the scroll indicator, and the key legend.

## Overview

A kind is an ordinary Tessera view with two outputs. Its `body` draws it in cells, from Tessera's own primitives, so it runs in any terminal. Its description, a neutral role and props, says what the view is rather than how it looks; `TesseraTern` reads the descriptions and sends them to a terminal that draws the kinds itself. The kinds are SPI, which `@_spi(Kinds) import TesseraWidgets` brings in. ``NavigationStack``, ``ScrollView``, ``SplitView``, ``KeyLegend`` and ``ScrollIndicator`` are public views.

A ``NavigationStack`` shows one screen at a time from a path the program holds: its root, then the screen for each element. The screens under the top one keep their state, and Esc goes back. A page with room for two views lays them out itself: it keeps the stack around the first, so a resize keeps that view's state, leaves the path empty, and draws the second beside it.

```swift
Row(alignment: .stretch, spacing: .sm) {
  NavigationStack(path: isWide ? .constant([]) : $path) {
    deployTable
  } destination: { _ in
    deployCard
  }
  .grow()
  if isWide {
    deployCard.frame(width: 40)
  }
}
```

A kind takes the names swift-tern-sdk gives its builder, and its props and slots from the reference.

A scroll view draws a ``ScrollIndicator`` along each axis its content overflows and keeps the whole frame for content that fits; `scrollIndicators(_:)` with ``ScrollIndicatorVisibility/hidden`` turns the indicators off, and `scrollIndicatorStyle(_:)` draws them with another ``ScrollIndicatorStyle``.

A program reads what a ``ScrollView`` holds, the size of its content and of its container and the offset it draws at, as a ``ScrollGeometry`` through `onScrollGeometryChange(for:of:action:)` on any view that holds the scroll view, so it can page by its own keys and show whether there is anything to scroll. The action runs only when the value the program makes from the geometry changes.

A ``TimelineView`` is how a program reads time: its content is evaluated at each beat of a schedule and handed the time, and the time the view appeared, as a ``TimelineContext``.

## Topics

### Time

- ``TimelineView``
- ``TimelineContext``
