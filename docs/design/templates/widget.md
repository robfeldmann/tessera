---
kind: widget
status: sketch
swift: []
---

# WidgetName

One-paragraph overview: what it is, what it is for, and the one-sentence version of its state story (what the app owns vs what is ephemeral). Widgets are controlled; see [Slice 7](../../spec/phase-4/slice-07-catalog-integration.md).

## Prior art

Cite concrete sources with paths or links, and say what to copy and what to reject.

- Ratatui: `~/Developer/ratatui/ratatui/main/ratatui-widgets/src/<file>.rs` -- ...
- Bubbles / Textual / SwiftUI -- ...

## Anatomy

One wireframe at a natural component size, followed by callouts. Callout region names are the vocabulary for the mouse table. Schemas and conventions: [README](../../design.md#wireframe-conventions).

```wireframe 10x3
┌────────┐
│ TODO   │
└────────┘
```

```text
Callouts (10x3, 0-based):
1. r0-r2   Frame -- Border primitive, token `light`
```

## States

Required to reach `wireframed`: `mobile` (40 columns at the component's natural height; `mobileScreen`, 40x16, only for a screen-filling composition) and `min` (declare the floor). Recommended: empty, focused vs unfocused, overflow, degraded (ascii/no-color).

## State model

Schema: [README](../../design.md#state-model-table).

| State | Owner | Type | Reset or clamp rule |
| ----- | ----- | ---- | ------------------- |
| TODO  | TODO  | TODO | TODO                |

## Key table

Schema: [README](../../design.md#key-table).

| Key  | Precondition | Effect | Consumed |
| ---- | ------------ | ------ | -------- |
| TODO | TODO         | TODO   | TODO     |

## Mouse table

Schema: [README](../../design.md#mouse-table). Regions must be named in Anatomy callouts.

| Event | Region | Precondition | Effect | Consumed |
| ----- | ------ | ------------ | ------ | -------- |
| TODO  | TODO   | TODO         | TODO   | TODO     |

## Sizing

Schema: [README](../../design.md#sizing-table). Mandatory rows: nil x nil, tight, under-minimum, over-maximum.

| Proposal  | Result | Rule |
| --------- | ------ | ---- |
| nil x nil | TODO   | TODO |

## Environment

Tokens consumed, each defined in [tokens.md](../tokens.md).

## Primitive dependencies

Link every primitive this widget composes; note missing ones -- the `ready` gate requires them to exist.

## Requirements

Backticked sentence-style test names, each traced to a table row or wireframe state. Schema: [README](../../design.md#requirements-list).

The plain list holds the requirements no capability owns: sizing, anatomy, and degradation. Capability requirements go under the `Focus`, `Pointer`, `Scroll`, and `Clock` subsections below, in that order. Keep a subsection only if the widget needs that capability, and delete the others. A requirement that needs several capabilities goes under the one that lands last.

- `TODO` (trace)

### Focus

Keyboard handling and focused appearance.

- `TODO` (key table row)

### Pointer

Clicks, drags, hover, and wheel that does not scroll.

- `TODO` (mouse table row)

### Scroll

Interactive scrolling: offset, reveal, paging, and wheel scrolling.

- `TODO` (state model row)

### Clock

Time and animation.

- `TODO` (state model row)

## Degradation

What changes at `NO_COLOR`, 16-color, ascii-only, and below `min`. Reference the [degradation ladder](../tokens.md#degradation-ladder).

## Open questions

Decisions deliberately not made yet, each with what unblocks it.

## Inspiration

Triage destination for inbox entries about this component.
