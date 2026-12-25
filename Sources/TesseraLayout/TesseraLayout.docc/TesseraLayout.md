# ``TesseraLayout``

@Metadata {
    @PageImage(purpose: icon, source: "layout-icon", alt: "Peacock icon.")
    @PageImage(purpose: card, source: "layout-card", alt: "Mosaic of a peacock with its tail fanned.")
}

Deterministic layout protocols and containers for composing Tessera views.

## Overview

Every size and position in Tessera is a whole number of cells. A container offers each child some room, the child answers with the size it takes, and the container places it. The views here are the containers you build an interface from, with the protocol behind them for the layouts they don't cover.

## Topics

### Rows, columns, and layers

- ``HStack``
- ``VStack``
- ``ZStack``
- ``Spacer``

### Boxes and rules

- ``Box``
- ``Divider``
- ``BorderStyle``
- ``BorderGlyphs``

### Layouts that adapt

- ``Flex``
- ``FlexConstraint``
- ``FlexAlignment``
- ``FlexWrap``
- ``ViewThatFits``

### Alignment

- ``Alignment``
- ``HorizontalAlignment``
- ``VerticalAlignment``
- ``Axis``

### Custom layouts

- ``Layout``
- ``Subviews``
- ``LayoutValueKey``
