---
kind: view
status: implemented
wire: card
swift: Card
page: Layout
group: layout
milestone: 1
cells: drawn
described: true
props:
- collapsed
- collapsible
- expansion
- head
- icon
- inset
- kind
- meta
- preview
- selected
- status
- variant
---

# Card

A panel with a heading line, which carries the icon, meta and controls, and beneath it a body that may be made to fold.

TSP reference: `elements/layout.md#card`.

## States

The catalogue's states, drawn at 80 and at 40 columns, at their natural height. Icons draw their Unicode glyphs from the [icon catalog](../tokens.md#icon-catalog), with one space before the text. Buttons are drawn as [Button](button.md) draws them: `▐Label▌` with a key after the label when it has a shortcut, a quiet button as its bare label.

A card is a rounded [Border](../primitives/border.md) (`╭╮╰╯`) whose top edge carries the head: the disclosure, the icon, the head text and meta on the left, the end controls and the status chip on the right, each run one cell clear of the corners and of the line. The body sits one column in from the border on each side. Everything is drawn from a border with a title on each end of its top edge, an `HStack` for the head, and a `VStack` for the body; nothing needs a new primitive.

A card takes the height its content needs. Where its parent or a greatest height gives it fewer rows, the body is laid out in the rows inside the ring: a [ScrollView](scroll.md) in it scrolls there and shows its mark, and anything else is cut at the lower edge. In a [VStack](col.md#layout) short of rows a card gives up rows of its body, down to none.

`bare` is a style: `.cardStyle(.bare)` takes the ring off a card, or off every card in a view, those inside other cards too. The default, `.automatic`, has the ring.

The tone colours the ring and the status colours the chip; the [Colour](#colour) section gives the roles. With colour off the wireframes below are what remains, and they read without it: the chip keeps its mark and word (`◷ Pending`, `⠋ Running`, `✔ Done`, `✘ Failed`, `■ Canceled`), and a selected card trades the rounded ring for a heavy one (`┏━┓`), so selection never rests on colour alone. A tone with no status draws no chip, so with colour off its card is a plain ring.

### default

A head with an icon, meta and end buttons; styled heads; the common props; a head given as a view; the selected, inset and bare looks; and no head. The cards are `md` apart, on the [spacing scale](../tokens.md#spacing-scale).

```wireframe 80x30 id=default-80
╭─ ▤ Services  18 · 3 slow ───────────────────────────── ▐↻ Refresh  r▌  More ─╮
│ queue, mailer, cache and 15 more                                             │
╰──────────────────────────────────────────────────────────────────────────────╯

╭─ Notes  draft  updated 5 min ago ────────────────────────────────────────────╮
│ Body text sits beneath the head text.                                        │
╰──────────────────────────────────────────────────────────────────────────────╯

╭─ ⎇ git log ──────────────────────────────────────────────────────────────────╮
│ role lens.git.log implies a branch icon                                      │
╰──────────────────────────────────────────────────────────────────────────────╯

╭─ Head as a node ─────────────────────────────────────────────────────────────╮
│ the head child is a node, not text                                           │
╰──────────────────────────────────────────────────────────────────────────────╯

┏━ selected ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
┃ the edge turns accented                                                      ┃
┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛

╭─ inset ──────────────────────────────────────────────────────────────────────╮
│the body is flush with the edges                                              │
╰──────────────────────────────────────────────────────────────────────────────╯

▾ the bare variant                                                        ✔ Done
  no frame: a title, then the body inset

╭──────────────────────────────────────────────────────────────────────────────╮
│ No head: nothing above the body.                                             │
╰──────────────────────────────────────────────────────────────────────────────╯
```

```text
Callouts (80x30, 0-based):
1. r0 c3-c25         Head -- icon `▤` (server), `Services` bold, then meta `18 · 3 slow` in `secondary`, two cells after the head
2. r0 c57-c77        End -- the end row on the right of the top edge: `Refresh` (default, key `r`) and the quiet `More`, `sm` apart
3. r4 c3-c33         Styled head -- spans as given: `Notes` strong, `draft` and the meta `secondary`
4. r8 c3-c11         Role -- `lens.git.log` gives the branch icon `⎇`; tooltip, label, link and mark draw nothing
5. r12 c3-c16        Head as a node -- a view in the head slot draws where the text would
6. r16-r18           Selected -- heavy ring, accent in colour; the halo is the ring's colour, not more cells
7. r20-r22           Inset -- no padding: the body starts at c1
8. r24-r25           Bare -- no ring: the head is an ordinary line, disclosure first, status flush right; the body is indented two columns
9. r27-r29           No head -- an empty head slot leaves a plain top edge
```

```wireframe 40x32 id=default-40
╭─ ▤ Services ── ▐↻ Refresh  r▌  More ─╮
│ queue, mailer, cache and 15 more     │
╰──────────────────────────────────────╯

╭─ Notes  draft  updated 5 min ago ────╮
│ Body text sits beneath the head      │
│ text.                                │
╰──────────────────────────────────────╯

╭─ ⎇ git log ──────────────────────────╮
│ role lens.git.log implies a branch   │
│ icon                                 │
╰──────────────────────────────────────╯

╭─ Head as a node ─────────────────────╮
│ the head child is a node, not text   │
╰──────────────────────────────────────╯

┏━ selected ━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
┃ the edge turns accented              ┃
┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛

╭─ inset ──────────────────────────────╮
│the body is flush with the edges      │
╰──────────────────────────────────────╯

▾ the bare variant                ✔ Done
  no frame: a title, then the body inset

╭──────────────────────────────────────╮
│ No head: nothing above the body.     │
╰──────────────────────────────────────╯
```

```text
Callouts (40x32, 0-based):
1. r0                Head -- the meta goes first when the end controls need the room; then the head text truncates with `…`
2. r5-r6, r10-r11    Bodies wrap inside the ring
3. r26               Bare -- the body fills 38 columns past its indent
```

### status

One card per status, `sm` apart, on the [spacing scale](../tokens.md#spacing-scale). The chip carries the status's mark and word against the head's right end, in the status's role (see [Colour](#colour)).

```wireframe 80x19 id=status-80
╭─ Pending ──────────────────────────────────────────────────────── ◷ Pending ─╮
│ queued                                                                       │
╰──────────────────────────────────────────────────────────────────────────────╯

╭─ Running ──────────────────────────────────────────────────────── ⠋ Running ─╮
│ building now                                                                 │
╰──────────────────────────────────────────────────────────────────────────────╯

╭─ Done ────────────────────────────────────────────────────────────── ✔ Done ─╮
│ finished                                                                     │
╰──────────────────────────────────────────────────────────────────────────────╯

╭─ Failed ────────────────────────────────────────────────────────── ✘ Failed ─╮
│ exit 2                                                                       │
╰──────────────────────────────────────────────────────────────────────────────╯

╭─ Canceled ────────────────────────────────────────────────────── ■ Canceled ─╮
│ stopped by the user                                                          │
╰──────────────────────────────────────────────────────────────────────────────╯
```

```text
Callouts (80x19, 0-based):
1. r0 c68-c76        Pending -- `◷` and the word in `pending`
2. r4 c68-c76        Running -- the first frame `⠋` of the braille spinner set, in `accent`; a still drawing shows one frame, and the chip animates through the frames of its set ([spinners](../tokens.md#spinners))
3. r8 c71-c76        Done -- `✔` and the word in `success`
4. r12 c69-c76       Failed -- `✘` and the word in `error`
5. r16 c67-c76       Canceled -- `■` and the word in `secondary`
```

```wireframe 40x19 id=status-40
╭─ Pending ──────────────── ◷ Pending ─╮
│ queued                               │
╰──────────────────────────────────────╯

╭─ Running ──────────────── ⠋ Running ─╮
│ building now                         │
╰──────────────────────────────────────╯

╭─ Done ────────────────────── ✔ Done ─╮
│ finished                             │
╰──────────────────────────────────────╯

╭─ Failed ────────────────── ✘ Failed ─╮
│ exit 2                               │
╰──────────────────────────────────────╯

╭─ Canceled ────────────── ■ Canceled ─╮
│ stopped by the user                  │
╰──────────────────────────────────────╯
```

```text
Callouts (40x19, 0-based):
1. r0-r19            The same at 40 columns: each head and chip still fit
```

### tones

One card per tone, in a wrapping row `sm` apart ([spacing scale](../tokens.md#spacing-scale)), each with basis `0.48` and `grow 1`, so two share a line at both widths.

```wireframe 80x19 id=tones-80
╭─ untoned ─────────────── ⠋ Running ─╮  ╭─ neutral ───────────────────────────╮
│ Body                                │  │ Body                                │
╰─────────────────────────────────────╯  ╰─────────────────────────────────────╯

╭─ accent ────────────────────────────╮  ╭─ info ──────────────────────────────╮
│ Body                                │  │ Body                                │
╰─────────────────────────────────────╯  ╰─────────────────────────────────────╯

╭─ success ────────────────── ✔ Done ─╮  ╭─ warning ───────────────────────────╮
│ Body                                │  │ Body                                │
╰─────────────────────────────────────╯  ╰─────────────────────────────────────╯

╭─ error ────────────────── ✘ Failed ─╮  ╭─ pending ─────────────── ◷ Pending ─╮
│ Body                                │  │ Body                                │
╰─────────────────────────────────────╯  ╰─────────────────────────────────────╯

╭─ muted ──────────────── ■ Canceled ─╮  ╭─ user ──────────────────────────────╮
│ Body                                │  │ Body                                │
╰─────────────────────────────────────╯  ╰─────────────────────────────────────╯
```

```text
Callouts (80x19, 0-based):
1. r0-r2 c0-c38      Untoned -- the default `border` ring, with the running chip
2. r0-r18            Tones -- each ring takes the tone's role and each chip its status's, through the tables in [Colour](#colour); with colour off the chips still tell the cards apart
```

At 40 columns each card is 19 columns wide, and the head and the chip compete for 15 cells.

```wireframe 40x19 id=tones-40
╭─ untoned ─── ⠋ ─╮  ╭─ neutral ───────╮
│ Body            │  │ Body            │
╰─────────────────╯  ╰─────────────────╯

╭─ accent ────────╮  ╭─ info ──────────╮
│ Body            │  │ Body            │
╰─────────────────╯  ╰─────────────────╯

╭─ success ─── ✔ ─╮  ╭─ warning ───────╮
│ Body            │  │ Body            │
╰─────────────────╯  ╰─────────────────╯

╭─ error ───── ✘ ─╮  ╭─ pending ─── ◷ ─╮
│ Body            │  │ Body            │
╰─────────────────╯  ╰─────────────────╯

╭─ muted ───── ■ ─╮  ╭─ user ──────────╮
│ Body            │  │ Body            │
╰─────────────────╯  ╰─────────────────╯
```

```text
Callouts (40x19, 0-based):
1. r0 c3-c14         Narrow chip -- at 19 columns each chip shrinks to its glyph (`⠋`, `✔`, `✘`, `◷`, `■`), and every head still fits whole
```

### fold

Open, collapsed, collapsed with a two-line preview, and collapsed with the automatic preview, `md` apart, on the [spacing scale](../tokens.md#spacing-scale). The disclosure leads the head: `▾` open, `▸` collapsed (`-` and `+` in ASCII), in `secondary`. Tern draws the chevron after the chip at the right end. This kind leads the head with it, as [Section](section.md) does, so the control stays beside the title it folds when the chip shrinks. This is a departure from Tern on purpose. Tern also fades a collapsed card's last preview line; a stack cannot fade, so the preview ends on the `▸ 3 more lines` row instead.

```wireframe 80x22 id=fold-80
╭─ ▾ Open ──────────────────────────────────────────────────────────── ✔ Done ─╮
│ check 1: ok                                                                  │
│ check 2: ok                                                                  │
│ check 3: ok                                                                  │
│ check 4: ok                                                                  │
│ check 5: ok                                                                  │
╰──────────────────────────────────────────────────────────────────────────────╯

╭─ ▸ Collapsed ─────────────────────────────────────────────────────── ✔ Done ─╮
╰──────────────────────────────────────────────────────────────────────────────╯

╭─ ▸ Collapsed, showing 2 lines ──────────────────────────────────── ✘ Failed ─╮
│ check 1: ok                                                                  │
│ check 2: ok                                                                  │
│ ▸ 3 more lines                                                               │
╰──────────────────────────────────────────────────────────────────────────────╯

╭─ ▸ Folded up, preview auto ──────────────────────────────────────────────────╮
│ line one                                                                     │
│ line two                                                                     │
│ line three                                                                   │
╰──────────────────────────────────────────────────────────────────────────────╯
```

```text
Callouts (80x22, 0-based):
1. r0-r6             Open -- `▾` and the title, five checks; the role `lens.build` implies the `terminal` icon, which has no Unicode glyph, so the head draws no icon
2. r8-r9             Collapsed -- the head and the bottom edge, with no body between
3. r11-r15           Two-line preview -- the first two body rows, then `▸ 3 more lines` in `secondary`
4. r17-r21           Automatic preview -- shows up to ten rows, as Tern's `auto` does; three fit, so nothing is hidden and there is no more-lines row
```

```wireframe 40x22 id=fold-40
╭─ ▾ Open ──────────────────── ✔ Done ─╮
│ check 1: ok                          │
│ check 2: ok                          │
│ check 3: ok                          │
│ check 4: ok                          │
│ check 5: ok                          │
╰──────────────────────────────────────╯

╭─ ▸ Collapsed ─────────────── ✔ Done ─╮
╰──────────────────────────────────────╯

╭─ ▸ Collapsed, showing 2 lines ─── ✘ ─╮
│ check 1: ok                          │
│ check 2: ok                          │
│ ▸ 3 more lines                       │
╰──────────────────────────────────────╯

╭─ ▸ Folded up, preview auto ──────────╮
│ line one                             │
│ line two                             │
│ line three                           │
╰──────────────────────────────────────╯
```

```text
Callouts (40x22, 0-based):
1. r11 c3-c30        Head -- the chip shrinks to its glyph `✘` at c36, and the head stays whole
2. r0-r21            Otherwise as at 80 columns
```

### preview

omp's welcome card and user message, a collapsible card with a status, and a card in the error tone, with no gap: Tern spaces blocks itself, and these cards stack as the transcript stacks them.

```wireframe 80x14 id=preview-80
╭──────────────────────────────────────────────────────────────────────────────╮
│ ░omp░   omp                                                                  │
│         v19.0.1                                                              │
│ ☀  Start your prompt with `!` to run it as bash                              │
╰──────────────────────────────────────────────────────────────────────────────╯
╭──────────────────────────────────────────────────────────────────────────────╮
│ Read greet.py, then edit it.                                                 │
╰──────────────────────────────────────────────────────────────────────────────╯
╭─ ▾ Build  3 steps ────────────────────────────────────────────────── ✔ Done ─╮
│ Every step passed.                                                           │
╰──────────────────────────────────────────────────────────────────────────────╯
╭─ Failed run ────────────────────────────────────────────────────── ✘ Failed ─╮
│ exit 1                                                                       │
╰──────────────────────────────────────────────────────────────────────────────╯
```

```text
Callouts (80x14, 0-based):
1. r0-r4             Welcome -- no head; the logo is a picture another program ships, so it shows as the labelled box of [Image](image.md), beside `omp` (bold) and `v19.0.1` (dim, mono); then the lightbulb `☀`, with the `row(gap: .sm)` gap before a text that wraps
2. r5-r7             User message -- no head; the `user` tone tints the ring
3. r8-r10            Collapsible -- `Build` strong, meta `3 steps` in `secondary`, done: `✔` in `success`
4. r11-r13           Failed run -- error tone and status: `✘` and the word in `error`
```

```wireframe 40x15 id=preview-40
╭──────────────────────────────────────╮
│ ░omp░   omp                          │
│         v19.0.1                      │
│ ☀  Start your prompt with `!` to run │
│    it as bash                        │
╰──────────────────────────────────────╯
╭──────────────────────────────────────╮
│ Read greet.py, then edit it.         │
╰──────────────────────────────────────╯
╭─ ▾ Build  3 steps ────────── ✔ Done ─╮
│ Every step passed.                   │
╰──────────────────────────────────────╯
╭─ Failed run ────────────── ✘ Failed ─╮
│ exit 1                               │
╰──────────────────────────────────────╯
```

```text
Callouts (40x15, 0-based):
1. r3-r4             The hint wraps under itself, past the icon
```

### preview-selected

The same cards with the user message selected.

```wireframe 80x14 id=preview-selected-80
╭──────────────────────────────────────────────────────────────────────────────╮
│ ░omp░   omp                                                                  │
│         v19.0.1                                                              │
│ ☀  Start your prompt with `!` to run it as bash                              │
╰──────────────────────────────────────────────────────────────────────────────╯
┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
┃ Read greet.py, then edit it.                                                 ┃
┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
╭─ ▾ Build  3 steps ────────────────────────────────────────────────── ✔ Done ─╮
│ Every step passed.                                                           │
╰──────────────────────────────────────────────────────────────────────────────╯
╭─ Failed run ────────────────────────────────────────────────────── ✘ Failed ─╮
│ exit 1                                                                       │
╰──────────────────────────────────────────────────────────────────────────────╯
```

```text
Callouts (80x14, 0-based):
1. r5-r7             Selected user message -- the heavy ring in `accent`; with colour off, the heavy ring alone marks it
```

```wireframe 40x15 id=preview-selected-40
╭──────────────────────────────────────╮
│ ░omp░   omp                          │
│         v19.0.1                      │
│ ☀  Start your prompt with `!` to run │
│    it as bash                        │
╰──────────────────────────────────────╯
┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
┃ Read greet.py, then edit it.         ┃
┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
╭─ ▾ Build  3 steps ────────── ✔ Done ─╮
│ Every step passed.                   │
╰──────────────────────────────────────╯
╭─ Failed run ────────────── ✘ Failed ─╮
│ exit 1                               │
╰──────────────────────────────────────╯
```

```text
Callouts (40x15, 0-based):
1. r6-r8             Selected user message at 40 columns
```

### Left out

`preview-chips` is a gap in the catalogue: the catalogue has no state for the props `kind` and `expansion`, and Tern's card has neither, so this page has no wireframe for it.

## Colour

The card's tone sets its ring, its status sets its chip, and a selected card's ring is a heavy ring in `accent`. [Focus within](../primitives/box.md#focus-within) tints the ring, in `accent`, and the title, in the bold `focus` role, of a card whose ring is `border`. A toned or selected card keeps its ring and title as they are while a control in it has focus, and the control shows its own focus. An accent-toned card also looks like a focused plain card, so do not use that tone where cards take focus.

The head's title is `primary` and bold; its meta and the disclosure are `secondary`; the `end` slot is not bold, so a button there draws as it does anywhere else.

| Tone                                             | Ring role                                                    |
| ------------------------------------------------ | ------------------------------------------------------------ |
| untoned                                          | `border`                                                     |
| `neutral`                                        | `primary`                                                    |
| `accent`                                         | `accent`                                                     |
| `info`, `success`, `warning`, `error`, `pending` | the tone's own role                                          |
| `muted`                                          | `secondary`                                                  |
| `user`                                           | `user`, which draws as `primary` unless the app overrides it |
| selected                                         | `accent`, as a heavy ring                                    |

| Status      | Chip mark                                                                           | Role        |
| ----------- | ----------------------------------------------------------------------------------- | ----------- |
| `pending`   | `◷` (clock)                                                                         | `pending`   |
| `running`   | `⠋`, the first frame of the braille spinner set ([spinners](../tokens.md#spinners)) | `accent`    |
| `done`      | `✔` (check)                                                                         | `success`   |
| `failed`    | `✘` (x)                                                                             | `error`     |
| `cancelled` | `■` (stop)                                                                          | `secondary` |

## Open questions

- **Selected or focused.** A card does not take focus, so only selection draws a ring: heavy, in `accent`. [Border](../primitives/border.md) draws a focused bordered view as a heavy ring in `accent`, so once a card can take focus, a selected card and a focused card look alike, and a card that is both has no drawing. A third option is a mark in the card's head for selected.
