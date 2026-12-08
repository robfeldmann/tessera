---
type: spec
description: Prerequisites and scheduling
---

# Prerequisites and scheduling

Phase 4 deliberately starts only after the substrate it renders into exists:

- **Slices 1–3** require Phase 2 Slice 4 (width-aware `Buffer`, real `Style`, damage-tracking renderer). Text measurement is grapheme-width measurement.
- **Phase 2.5** requires Phase 4 Slice 2 and lands Flex plus final SplitView negotiation before styling or input code can depend on the temporary static allocator.
- **Slice 4** requires Phase 2 Slice 5 (`Key`, `KeyCode`, `Modifiers`, semantic key events). Kitty keyboard (Phase 3 Slice 4) improves it but is not a prerequisite.
- **Slice 5** requires Phase 3 Slice 3 (SGR mouse events).
- **`Image`** requires Phase 3 Slice 7 (the Kitty graphics protocol substrate: transmission, placement, and pixel geometry).
- **Derived color roles** read Phase 3 Slice 6's [terminal color reports](../phase-3/slice-06-terminal-capability-detection.md#terminal-color-reports). Without them every role resolves in the `slots` tier of [docs/design/tokens.md](../../design/tokens.md#tiers), so the reports improve Phase 4 styling but do not gate it.

Slices 1 and 2 and Phase 2.5 are implemented. The rest of Phase 4 does not land slice by slice: it lands as the milestones of the [kind layer plan](../../plans/kind-layer.md), each of which ends in a demo page and brings the substrate that page's kinds need. The rule above is why each demo carries its own substrate: no kind is built on substrate that has not landed, and no substrate lands ahead of the kind that consumes it. The slice sections below stay the technical contracts.

Each kind lands with its states in the catalogue of states, its goldens over the golden matrix, and its page in the design catalog marked `implemented` ([testing posture](testing-posture.md)). The states render headlessly at the widths of the matrix and live in the elements app; a demo page composes kinds, runs live, and renders headlessly at the `desktop` (80x24) and `mobile` (40x16) sizes of [docs/design/tokens.md](../../design/tokens.md#viewports), and its renders are snapshot fixtures. The intro app composes the demo pages and adds navigation, not component behavior. A step may use the smallest temporary scaffold needed to demonstrate its foundation, but deletes that scaffold at the later cutover that replaces it: Phase 2.5 deleted the Slice 2 static SplitView allocator before style, keyboard, and pointer behavior attached to pane geometry.

## The 1.0 surface

The 1.0 surface is the kind table, [`docs/design/kinds.md`](../../design/kinds.md), rendered from the kind pages' frontmatter: one public view per kind of the TSP reference index ([the kind layer](the-kind-layer.md)), each drawn in cells or drawing its recorded stand-in. Each kind's page owns its contract and records what is in 1.0. Beside the kinds, 1.0 keeps the primitives the kinds are built from, the layouts with no kind of their own included:

- **Layout and decoration:** [`Text`](../../design/primitives/text.md), the [stacks](../../design/primitives/stacks.md) and `Spacer`, [`frame`](../../design/primitives/frame.md), [`padding`](../../design/primitives/padding.md), [`ZStack`](../../design/primitives/z-stack.md), [`Flex`](../../design/primitives/flex.md), [`Grid`](../../design/primitives/grid.md), [`Flow`](../../design/primitives/flow.md), [`ViewThatFits`](../../design/primitives/view-that-fits.md), [`Divider`](../../design/primitives/divider.md), [borders](../../design/primitives/border.md), [`Box`](../../design/primitives/box.md), [`background`](../../design/primitives/background.md), [`overlay`](../../design/primitives/overlay.md), the [style modifiers](../../design/primitives/style-modifiers.md), [`ScrollIndicator`](../../design/primitives/scroll-indicator.md), the [leading rail](../../design/primitives/leading-rail.md), and [readable width](../../design/primitives/readable-width.md).

[`Stepper`](../../design/widgets/stepper.md), [`MultiPicker`](../../design/widgets/multi-picker.md), and [`NavigationSplitView`](../../design/widgets/navigation-split-view.md) are post-1.0: they have no kind, and 1.0 apps compose multi-column layouts from nested `SplitView`s. Source browsing and mapping are post-1.0 too, as is each deferral a catalog doc records (for example secure text entry). Whether application-owned text selection is in 1.0 is still open; its [catalog contract](../../design/primitives/text-selection.md) holds the design either way.
