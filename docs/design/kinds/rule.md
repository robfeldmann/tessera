---
kind: view
status: wireframed
wire: rule
swift: Rule
page: Layout
group: layout
milestone: 1
cells: fallback
described: true
props:
- icon
- label
- time
- variant
---

# Rule

A divider hairline, a note row or a pinned transcript marker (checkpoints, joins, compactions).

TSP reference: `elements/layout.md#rule`.

## States

The catalogue's one state, drawn at 80 and at 40 columns at its natural height. Icons are drawn as `◇` here, except `warn`, which the icon catalogue draws as `⚠`.

A `line` rule is a [Divider](../primitives/divider.md): a hairline the full width, with the label, icon and time centred in it, one cell clear of the line on each side, the label in the secondary role and the time dim. An end control sits after the hairline at the right. A `note` is a muted row with the time at the right edge; with an end control it is framed in a rounded [Border](../primitives/border.md). A `pin` is a pill on a rail: a `├─` tee in the border role, then the label on a raised surface. All of it draws from `Divider`, `HStack`, text, a border and a background; nothing needs a new primitive. Tone colours the line, the frame or the pill; with colour off the icon carries it.

### default

Bare, labelled, styled, with an icon and a time, toned, with an end button, and the note and pin variants, `sm` apart under a line of text.

```wireframe 80x23 id=default-80
today

────────────────────────────────────────────────────────────────────────────────

────────────────────────────────── Yesterday ───────────────────────────────────

───────────────────────────── Yesterday  12 files ──────────────────────────────

──────────────────────────── ◇ Save point 3 · 14:02 ────────────────────────────

──────────────────────── ⚠ History trimmed · 96k → 22k ─────────────────────────

────────────────────────── Checkpoint 4 · 14:10 ─────────────────────────── Open

◇ Ben joined the session                                                   14:01

╭──────────────────────────────────────────────────────────────────────────────╮
│ ◇ Save point 3                                                14:02  Restore │
╰──────────────────────────────────────────────────────────────────────────────╯

├─ ◇ Save point 3 · 14:02

├─ ◇ Joined · 14:05  ◇ Restore
```

```text
Callouts (80x23, 0-based):
1. r2                Bare -- a hairline, the full width
2. r4                Labelled -- `Yesterday` centred
3. r6                Styled -- `Yesterday` strong, `12 files` muted
4. r8                Icon and time -- `◇ Save point 3 · 14:02`, the time dim
5. r10               Warning tone -- line and icon in the warning colour; `⚠` carries it with colour off
6. r12 c76-c79       End -- `Open`, quiet, after the line
7. r14               Note -- muted row, the time at the right edge
8. r16-r18           Note with an end -- framed rounded row; `Restore` after the time
9. r20               Pin -- tee and pill; the pill's surface is the only mark of it with colour off beyond the tee
10. r22               Pin with an end and the success tone -- the quiet `Restore` with its icon after the pill
```

```wireframe 40x23 id=default-40
today

────────────────────────────────────────

────────────── Yesterday ───────────────

───────── Yesterday  12 files ──────────

──────── ◇ Save point 3 · 14:02 ────────

──── ⚠ History trimmed · 96k → 22k ─────

────── Checkpoint 4 · 14:10 ─────── Open

◇ Ben joined the session           14:01

╭──────────────────────────────────────╮
│ ◇ Save point 3        14:02  Restore │
╰──────────────────────────────────────╯

├─ ◇ Save point 3 · 14:02

├─ ◇ Joined · 14:05  ◇ Restore
```

```text
Callouts (40x23, 0-based):
1. r0-r22            The same at 40 columns: the labels still fit with hairline on each side; a label wider than the line truncates with `…` and keeps one cell of line each side
```
