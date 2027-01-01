---
type: spec
description: Phase 0 frozen module and ownership contract
---

# Phase 0 frozen module and ownership contract

The Phase 4 target graph is acyclic and intentionally narrow: `TesseraCore` directly depends only on `TesseraTerminalCore`, `TesseraTerminalBuffer`, and `TesseraTerminalInput`; `TesseraLayout` depends only on `TesseraCore`; and `TesseraWidgets` depends only on `TesseraCore` and `TesseraLayout`. `Tessera` is the public re-export surface for those three view targets and `TesseraTerminal`.

`Frame` belongs to `TesseraTerminalBuffer`, alongside `Buffer` and `Style`. This is the narrow terminal substrate seam: `TesseraCore` may render synchronously into the borrowed, noncopyable `Frame` and use geometry, buffer/style, and input-event values without importing `TesseraTerminal`, `TesseraTerminalIO`, platform shims, or UI frameworks. Only `TerminalSession` owns mode lifecycle, capabilities, presentation, and the construction of a frame during its draw transaction. The `TesseraTerminal` and `Tessera` facade source files contain re-exports only; implementation code imports its narrow dependency directly.

`TesseraWidgets` is the kind library: one public view per kind of the [kind table](../../design/kinds.md), each in its own file, with its cell body and its description beside it, and the shared pieces the kinds build on. There is no temporary widget target.

`TesseraLocales` fills the date words and the decimal and grouping marks of `Wording` from Foundation for a `Locale`, and turns Foundation's `Date` into a `CalendarDay` and back, shipped as an optional product. It depends on `TesseraCore`, and on `TesseraWidgets` for the day. The `Tessera` facade does not re-export it and no target but its tests imports it.

`TesseraTern` is the one target that speaks TSP, shipped as an optional product of this package. It depends on swift-tern-sdk's `TernCore` and `TernWire`, which it pins with `exact:` to a tag; on `TesseraCore` and `TesseraRuntime`, which it drives; on the terminal leaves `TesseraTerminalBuffer`, `TesseraTerminalCore`, `TesseraTerminalANSI`, and `TesseraTerminalRendering`, which it renders a cells node with, and `TesseraTerminalInput`, which parses a raw key a surface sends; on `TesseraLayout` for `Axis`; and on `TesseraWidgets` for the `Spacing` table that names a gap from its cells, so the kinds' own table is read and not restated. The `Tessera` facade does not re-export it and no target but its own tests imports it, and no target but `TesseraTern` and its tests depends on swift-tern-sdk, and none but `TesseraTern` holds a TSP type, prop name, or id rule ([the kind layer](the-kind-layer.md#the-description)). The product being optional does not spare the dependency: every package that depends on Tessera resolves swift-tern-sdk at that exact version, even one that never imports `TesseraTern`. It stays in this package until 1.0; until then every package that depends on Tessera also resolves swift-tern-sdk, because SwiftPM fetches a package's dependencies whichever product is used. It moves to a package of its own at 1.0, or sooner if the SDK does not build on a platform the gate covers.
