---
type: spec
description: Definition of done for Phase 4
---

# Definition of done for Phase 4

1. All seven slices' definitions of done hold, and so does the acceptance of the [kind layer plan](../../plans/kind-layer.md).
2. The Phase 4 intro app, assembled from the demo pages, is the integration proof: it composes the 1.0 surface with stacks, flex, borders, focus, mouse, and controlled kinds, driven by a plain model object — and by an `@Observable` variant — proving architecture-agnosticism. The same app source runs on both surfaces: in a plain terminal and, through `TesseraTern`, on a described surface.
3. Every kind of the TSP reference index, `doc` and `shell`, is drawn in cells or draws its recorded stand-in, and the [fallback](the-kind-layer.md#the-fallback) count is zero, or each kind still drawn as a fallback has its page record why it was cut.
4. `graph.dump()` and `statistics` are good enough that every "why did it render/focus/ lay out like that" question in this phase's development was answered with them, not with print statements. (If they weren't, fix the tools.)
5. The source import-boundary test passes, and the package graph boundary checker is wired into `just quality lint`.
6. The view layer never imports `TesseraTerminalIO`; everything reaches the terminal through `Frame`/`TerminalSession` and declared `TerminalRequirements`.
7. View-layer targets do not import SwiftUI, AppKit, UIKit, or platform IO shims, and no view target imports swift-tern-sdk.
8. Each implemented catalog doc has moved its durable content into DocC and is marked `implemented`, and the performance budgets above hold.

**End of Phase 4:** the library does what it says on the tin. You can build real TUI apps.
