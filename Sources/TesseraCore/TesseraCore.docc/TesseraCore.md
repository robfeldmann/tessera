# ``TesseraCore``

@Metadata {
    @PageImage(purpose: icon, source: "core-icon", alt: "Nautilus icon.")
    @PageImage(purpose: card, source: "core-card", alt: "Mosaic of a nautilus with a chambered shell.")
    @PageColor(orange)
}

The view protocol, text, and the types every other view is made with.

## Overview

A ``View`` describes a part of the screen. ``ForEach`` makes a view for each element of a collection, and modifiers on ``View`` color, name, and focus what they are written on. `TesseraLayout` adds the containers that arrange views, and `TesseraWidgets` `Text` and the views that scroll, split, and navigate.

A program keeps its own state and hands a view a ``Binding`` where the view has to change it. The groups from Drawing cells on are for code that draws cells or hosts views itself; an app doesn't need them.

## Topics

### Views

- ``View``
- ``ViewBuilder``
- ``ForEach``
- ``EmptyView``
- ``AnyView``
- ``EquatableView``

### Text

- ``TextSpan``
- ``TruncationMode``

### State, environment, and time

- ``Binding``
- ``TickRequirement``
- ``EnvironmentReader``
- ``EnvironmentValues``
- ``EnvironmentKey``
- ``ColorScheme``
- ``EdgeInsets``
- ``VerticalEdge``

### Keys

- ``KeyLegendPriority``

### The pointer

- ``View/hoverEffectDisabled(_:)``

### The library's own words

- ``Wording``
- ``View/wording(_:)``

### Drawing cells

- ``LeafView``
- ``ProposedSize``
- ``RenderRegion``
- ``EventDisposition``
- ``ResponderContext``
- ``TerminalRequirements``

### Hosting views

- ``ViewGraph``
- ``NodeIdentity``
- ``NodeDiagnostics``
- ``GraphDiagnostics``
- ``GraphStatistics``
- ``GraphInvalidationReason``
- ``GraphInvalidationReasons``

### What the view builder makes

- ``ConditionalView``
- ``TupleView``
