---
type: spec
description: Motion views and the tick requirement
---

# Motion views and the tick requirement

Phase 4 has one motion path. A motion view derives its frame from a clock environment value, an instant that the app or the Phase 5 runtime supplies, and stores no timer and no state: the indeterminate [`ProgressView`](../../design/widgets/progress-view.md) spinner draws frame `(now / interval) mod frames.count`. Each motion view declares a tick requirement with its frame interval, and the graph aggregates it over live nodes like `TerminalRequirements`, so whoever drives the graph knows whether, and how often, to redraw. Tests set the clock and sample frames; nothing sleeps. The Swift spellings of the clock value and the tick requirement are new public API and pass a design review before they land. Tessera has no reduced-motion setting in 1.0 ([spinners](../../design/tokens.md#spinners)).

On a described surface a motion kind asks for no ticks: the surface animates it, and the kind reads from the environment which sort of surface it is on ([cells nodes](the-kind-layer.md#cells-nodes)).
