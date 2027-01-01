# ``TesseraRuntime``

@Metadata {
    @PageImage(purpose: icon, source: "runtime-icon", alt: "Hare icon.")
    @PageImage(purpose: card, source: "runtime-card", alt: "Mosaic of a running hare.")
    @PageColor(orange)
}

The protocol an app conforms to.

## Overview

``Application`` is the one declaration this module makes: a reference type that owns its model and describes its interface as a view. A host, such as the developer-tools harness, constructs an application, renders its `body`, and delivers input events to it.

Import `Tessera` to adopt it: `Tessera` re-exports this module, so one import declares a conforming type.

## Topics

### The application contract

- ``Application``
