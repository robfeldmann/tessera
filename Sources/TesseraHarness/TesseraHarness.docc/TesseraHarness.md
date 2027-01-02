# ``TesseraHarness``

@Metadata {
    @PageImage(purpose: icon, source: "harness-icon", alt: "Horse in harness icon.")
    @PageImage(purpose: card, source: "harness-card", alt: "Mosaic of a trotting horse in an orange harness.")
    @PageColor(green)
}

Register, launch, drive, and check Tessera applications from test and development targets.

## Overview

The harness runs an application live in a terminal and headlessly in tests and scenarios, through one driver, so what a check renders is what a terminal shows. It is for test and development targets, not for the applications people ship.

An ``ApplicationRegistry`` names each application, with the factory that builds it and the viewports it is checked at. A development executable passes the registry to ``HarnessCLI/main(registry:)`` and gets a command line that launches an application, runs scenario files, prints an application's screen or node tree, and checks invariants. A test passes the same registry to a ``ScenarioRunner``, which runs the same scenario files and returns one ``ScenarioReport`` for each scenario.

## Topics

### Registering Applications

- ``ApplicationRegistry``
- ``Viewport``

### Running Commands

- ``HarnessCLI``

### Running Scenarios

- ``ScenarioRunner``
- ``ScenarioReport``
- ``ScenarioFailure``
