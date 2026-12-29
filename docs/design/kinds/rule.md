---
kind: view
status: implemented
wire: rule
swift: Rule
page: Layout
group: layout
milestone: 1
cells: drawn
described: true
props:
- icon
- label
- time
- variant
---

# Rule

Marks a place in a long stream, such as a transcript, where something happened: a saved point, someone joining, older history being compacted. It draws as a line across the page, as a quiet row of text, or as a tag pinned there.

TSP reference: `elements/layout.md#rule`.

## States

The catalogue's one state, drawn at 80 and at 40 columns at its natural height. Icons draw the glyphs of the [icon catalog](../tokens.md#icon-catalog): the save point `↺` (history), the joins `◯` (user), the warning `⚠` (warn) and the restore `↩` (undo). In ASCII the hairline is `-` and the tee `+-`, and the icons draw their ASCII marks.

`.kind(_:)` says what the row is, a `line` (the default), a `note` or a `pin`: an argument of the rule and not a style, since a note and a pin mean something else than a line. A `line` rule is a [Divider](../primitives/divider.md): a hairline the full width, with the label, icon and time centred in it, one cell clear of the line on each side, the label in the secondary role and the time dim. An end control sits after the hairline at the right. A `note` is a muted row whose time sits flush right; with an end control it is framed in a rounded [Border](../primitives/border.md). A `pin` is a tee and a pill: a `├─` tee in the border role, then the label on a raised surface. All of it draws from `Divider`, `HStack`, text, a border and a background; nothing needs a new primitive. Tone colours the line, the frame or the pill; with colour off the icon carries it, and a pin with colour off is marked by its tee.

Tern colours only a line's or a note's icon; this kind colours the whole hairline, frame or pill and its icon, because a hairline is most of the row's cells and a tone on its one-cell icon alone is too small to read in a terminal. This is a departure from Tern on purpose.

### default

Bare, labelled, styled, with an icon and a time, toned, with an end button, and as a note and a pin, `sm` apart ([spacing scale](../tokens.md#spacing-scale)) under a line of text.

```wireframe 80x23 id=default-80
today

────────────────────────────────────────────────────────────────────────────────

────────────────────────────────── Yesterday ───────────────────────────────────

───────────────────────────── Yesterday  12 files ──────────────────────────────

──────────────────────────── ↺ Save point 3 · 14:02 ────────────────────────────

──────────────────────── ⚠ History trimmed · 96k → 22k ─────────────────────────

────────────────────────── Checkpoint 4 · 14:10 ─────────────────────────── Open

◯ Kai joined the meeting                                                   14:01

╭──────────────────────────────────────────────────────────────────────────────╮
│ ↺ Save point 3                                                14:02  Restore │
╰──────────────────────────────────────────────────────────────────────────────╯

├─ ↺ Save point 3 · 14:02

├─ ◯ Joined · 14:05  ↩ Restore
```

```text
Callouts (80x23, 0-based):
1. r2                Bare -- a hairline, the full width
2. r4                Labelled -- `Yesterday` centred
3. r6                Styled -- `Yesterday` strong, `12 files` muted
4. r8                Icon and time -- `↺ Save point 3 · 14:02`, the time dim
5. r10               Warning tone -- line and icon in the warning colour; `⚠` carries it with colour off
6. r12 c76-c79       End -- `Open`, quiet, after the line
7. r14               Note -- muted row, the time flush right
8. r16-r18           Note with an end -- framed rounded row; `Restore` after the time
9. r20               Pin -- tee and pill; with colour off the tee marks it
10. r22               Pin with an end and the success tone -- the quiet `Restore` with its icon after the pill
```

```wireframe 40x23 id=default-40
today

────────────────────────────────────────

────────────── Yesterday ───────────────

───────── Yesterday  12 files ──────────

──────── ↺ Save point 3 · 14:02 ────────

──── ⚠ History trimmed · 96k → 22k ─────

────── Checkpoint 4 · 14:10 ─────── Open

◯ Kai joined the meeting           14:01

╭──────────────────────────────────────╮
│ ↺ Save point 3        14:02  Restore │
╰──────────────────────────────────────╯

├─ ↺ Save point 3 · 14:02

├─ ◯ Joined · 14:05  ↩ Restore
```

```text
Callouts (40x23, 0-based):
1. r0-r22            The same at 40 columns: the labels still fit with hairline on each side; a label wider than the line truncates with `…` and keeps one cell of line each side
```

## Open questions

- **The rail between pins.** Consecutive pins join into one rail, `│` at the tee's column in the gap row between them (`|` in ASCII), as the reference draws a transcript. A `Rule` cannot see whether another pin follows it, and the gap row belongs to its parent's spacing, so the parent would draw the rail. Not drawn yet: the drawings above leave the gap row blank. (owner to weigh)
