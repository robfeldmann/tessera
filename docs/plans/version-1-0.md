---
type: plan
stage: proposed
created: 2026-12-27
order: 52
description: From 1.0 on, names stay. Everything its list names is built or was taken off it, and every known fault is fixed or accepted.
---

# Tessera 1.0

From this version on, names stay, and someone who builds on Tessera can count on that. What the spec lists for 1.0 is there or was taken off the list on purpose, and each known fault is fixed or accepted by the owner.

## Steps

- [ ] Owner: decide what is still in 1.0, from the list below (15 minutes)
- [ ] What stays on the list is built, each piece tried as it lands
- [ ] A focused view can be told from others without color, and a check finds one that cannot
- [ ] Every known issue is fixed or accepted
- [ ] Three example apps are made only of public names: a counter, a file browser, and a chat
- [ ] Tutorials teach the first app, a form, and a live list
- [ ] The speed the spec promises is measured, and holds
- [ ] Each design page's lasting content is in the documentation of its view
- [ ] `TesseraTern` is a package of its own
- [ ] Owner: approve the names and the tag (30 minutes)

## Done when

- The API listing has not changed for a full beta, or each change came with a deprecation.
- [Known issues](../known-issues.md) holds only what the owner accepted.
- An app that depends on 1.0 without Tern downloads nothing of Tern's SDK.

## Not doing

- A stepper, a picker of several choices, and three-pane navigation: decided to come after 1.0.
- A promise for `TesseraRex`, the trace, and the socket of [live inspection](live-inspection.md), which stay experimental.

## Approach

It follows [the first beta](first-beta.md), and what people say about the beta may change it. The list for 1.0 is in [the spec](../spec/phase-4/prerequisites-and-scheduling.md#the-10-surface), and the rest of the work in [the runtime and polish](../spec/phase-5-runtime-and-polish.md).

## Step notes

### Owner: decide what is still in 1.0, from the list below (15 minutes)

None of these exists. Each is on the 1.0 list or has a finished design.

| Piece                                                                                        | What it is                                              | Suggested                                                                  |
| -------------------------------------------------------------------------------------------- | ------------------------------------------------------- | -------------------------------------------------------------------------- |
| [Grid](../design/primitives/grid.md)                                                         | Rows that share column widths                           | Build: tables of controls need it                                          |
| [Form](../design/widgets/form.md)                                                            | Labeled fields in aligned columns                       | After 1.0: `Field` covers it                                               |
| [Callout](../design/widgets/callout.md) and its [rail](../design/primitives/leading-rail.md) | A highlighted notice with a colored edge                | After 1.0: `Status` and `Card` come close                                  |
| [Label](../design/primitives/label.md)                                                       | An icon and a title as one                              | After 1.0                                                                  |
| [Selecting text](../design/primitives/text-selection.md) that is only read                   | Dragging over any text and copying it                   | Build: an app that takes the mouse takes the terminal's own selection away |
| A cursor shape for each focused view                                                         | A bar in a field, a block elsewhere                     | Build: the spec promises it                                                |
| [Table styles](../design/kinds/table.md): lines between cells, and striped rows              | Three looks the spec promises                           | After 1.0                                                                  |
| Path mode of the [tree](../design/kinds/tree.md)                                             | A chain of folders with one child each shows as one row | After 1.0: a program can join the names itself                             |
| `LabeledContent`                                                                             | A label and its value on one row                        | Off the list: `KeyValueView` and `Field` cover it                          |
| Copying text, made public                                                                    | A program's own view can put text on the clipboard      | Build: today only the library's views can                                  |
| The row that fits by [priority](../design/primitives/priority-row.md), made public           | Drops the least important items when narrow             | After 1.0                                                                  |

### A focused view can be told from others without color, and a check finds one that cannot

The check `focus-indicated` is designed and not built, because the recorded screen does not say how a view shows focus. A view needs a way to say it. Two cases to settle here: a selected card against a focused one, once cards take focus ([card](../design/kinds/card.md)), and a focused list with no row chosen, which shows no mark. A list with `onSelect` avoids the second by choosing its first enabled row.

### The speed the spec promises is measured, and holds

The [performance posture](../spec/phase-4/performance-posture.md) promises 200 nodes at 200x50 well within one frame at 60 Hz. [A first measurement](../research/measuring-performance.md) took 8.8 ms of the 16.7 on a slow Linux machine, and [the performance plan](performance-baseline.md) repeats it on each system. One known cost: when a scroll changes which buttons are in sight, the whole tree is placed twice, though it is measured once.

### `TesseraTern` is a package of its own

It uses `package` declarations of `TesseraCore` and `TesseraRuntime` today, `Step.run` among them, which another package cannot see. Decide which become public, or an unstable import, before the names are approved.

### Each design page's lasting content is in the documentation of its view

[The public views](public-views.md) does this for the 64 kinds. What is left here are the layouts and modifiers without a kind.
