---
type: spec
description: Phase 0 frozen module and ownership contract
---

# Phase 0 frozen module and ownership contract

The Phase 4 target graph is acyclic and intentionally narrow: `TesseraCore` directly depends only on `TesseraTerminalCore`, `TesseraTerminalBuffer`, and `TesseraTerminalInput`; `TesseraLayout` depends only on `TesseraCore`; and `TesseraWidgets` depends only on `TesseraCore` and `TesseraLayout`. `Tessera` is the public re-export surface for those three view targets and `TesseraTerminal`.

`Frame` belongs to `TesseraTerminalBuffer`, alongside `Buffer` and `Style`. This is the narrow terminal substrate seam: `TesseraCore` may render synchronously into the borrowed, noncopyable `Frame` and use geometry, buffer/style, and input-event values without importing `TesseraTerminal`, `TesseraTerminalIO`, platform shims, or UI frameworks. Only `TerminalSession` owns mode lifecycle, capabilities, presentation, and the construction of a frame during its draw transaction. The `TesseraTerminal` and `Tessera` facade source files contain re-exports only; implementation code imports its narrow dependency directly.

`TesseraWidgets` is the kind library: one public view per kind of the TSP reference index, each in its own file, with its cell body and its description beside it, and the shared pieces the kinds build on. There is no temporary widget target.

`TesseraTern` is the one target that speaks TSP, shipped as an optional product of this package. It depends on `TesseraCore`, `TesseraRuntime`, and swift-tern-sdk's `TernCore` and `TernWire`, which it pins with `exact:` to a tag. The `Tessera` facade does not re-export it and no target imports it, and no target but `TesseraTern` depends on swift-tern-sdk or holds a TSP type, prop name, or id rule ([the kind layer](the-kind-layer.md#the-description)). The product being optional does not spare the dependency: every package that depends on Tessera resolves swift-tern-sdk at that exact version, even one that never imports `TesseraTern`.
