---
kind: view
status: implemented
wire: split
swift: SplitView
page: Layout
group: panes
milestone: 4
cells: drawn
described: true
props:
- active
- dir
- h
- min
- sizes
- variant
---

# Split

Two or three panes that share the room, with a divider between them that the person moves: a list beside a log, an editor over its output.

TSP reference: `elements/layout.md#split`.

[The kind](#the-kind) is what a page asks for and what a person sees. [The panes](#the-panes) is the machine under it, `SplitView`: how it shares out cells, joins its lines and routes keys. The kind draws its rings and its looks around it.

## The kind

Every child gets a pane of its own, and a divider one cell wide separates each neighbouring pair; moving it takes cells from the pane on one side and hands them to the other. Where the sizes should not be adjustable, an [HStack](row.md) or a [VStack](col.md) is the thing; where only one child should show, a [TabBar](tab-bar.md) beside the shown one.

| Prop      | Values                                          | Default                   | Meaning                                                                                                       |
| --------- | ----------------------------------------------- | ------------------------- | ------------------------------------------------------------------------------------------------------------- |
| `variant` | `hairline`, `gutter`, `tiles`                   | `hairline`                | [The look](#three-looks). An unknown value is `hairline`                                                      |
| `dir`     | `row`, `col`                                    | `row`                     | Whether panes sit beside each other or one above another                                                      |
| `sizes`   | a number for each pane                          | equal                     | The shares, scaled to add up to one. Panes whose share is absent or not above zero split the remainder evenly |
| `min`     | cells, or a fraction; one, or one for each pane | none                      | The least a pane is given, whatever `sizes` or the person says                                                |
| `h`       | rows, or a fraction of the parent               | `row`: content; `col`: 12 | The height. A split that grows takes the height it is given                                                   |
| `active`  | a divider, counted from 0                       | none                      | The divider the program is moving: drawn as held                                                              |

### Catalogue states

#### default

Five splits: two panes at 36 and 64 percent that are never under 18 and 30 cells; two cards stacked with the divider held; three `tiles`; a pane that is never under a fifth; and one child, which has no divider.

```wireframe 80x28 id=default-80
╭────────────────────────────┬─────────────────────────────────────────────────╮
│ server.lua                 │ print("hello")                                  │
│ client.lua                 │                                                 │
╰────────────────────────────┴─────────────────────────────────────────────────╯

╭──────────────────────────────────────────────────────────────────────────────╮
│ build facts                                                                  │
│                                                                              │
│                                                                              │
│                                                                              │
╰──────────────────────────────────────────────────────────────────────────────╯
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ ↑ 60% ⠿ ↓ 40% ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╭──────────────────────────────────────────────────────────────────────────────╮
│ the second card                                                              │
│                                                                              │
╰──────────────────────────────────────────────────────────────────────────────╯

╭─────────────────────────────────────╮ ╭──────────────────╮ ╭─────────────────╮
│ pane one                            │ │ pane two         │ │ pane three      │
╰─────────────────────────────────────╯ ╰──────────────────╯ ╰─────────────────╯

╭───────────────────────────────────────┬──────────────────────────────────────╮
│ no minimum                            │ a fifth of the split                 │
╰───────────────────────────────────────┴──────────────────────────────────────╯

╭──────────────────────────────────────────────────────────────────────────────╮
│ the split keeps 30 cells                                                     │
╰──────────────────────────────────────────────────────────────────────────────╯
```

```text
Callouts (80x28, 0-based):
1. r0-r3 c0-c79  Ring -- `hairline`: one ring round every pane, in `border`
2. r0-r3 c29  Divider -- one column that joins the ring, `┬` and `┴`
3. r5-r15 c0-c79  Split -- `gutter` stacked, eleven rows: a card of six rows, the gap, a card of four
4. r11 c0-c79  Gap -- held, as `active` says: `━` in `focus`, bold
5. r11 c33-c47  Tip -- the shares of the two panes beside the handle, with the grip between them
6. r17-r19 c0-c79  Split -- `tiles`: cards one column apart, the gap blank at rest
7. r21-r23 c40  Divider -- the second pane is never under a fifth of the split
8. r25-r27 c0-c79  Pane -- one child: a ring and no handle
```

```text
── chars ──
╭────────────────────────────┬─────────────────────────────────────────────────╮
│ server.lua                 │ print("hello")                                  │
│ client.lua                 │                                                 │
╰────────────────────────────┴─────────────────────────────────────────────────╯

╭──────────────────────────────────────────────────────────────────────────────╮
│ build facts                                                                  │
│                                                                              │
│                                                                              │
│                                                                              │
╰──────────────────────────────────────────────────────────────────────────────╯
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ ↑ 60% ⠿ ↓ 40% ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╭──────────────────────────────────────────────────────────────────────────────╮
│ the second card                                                              │
│                                                                              │
╰──────────────────────────────────────────────────────────────────────────────╯

╭─────────────────────────────────────╮ ╭──────────────────╮ ╭─────────────────╮
│ pane one                            │ │ pane two         │ │ pane three      │
╰─────────────────────────────────────╯ ╰──────────────────╯ ╰─────────────────╯

╭───────────────────────────────────────┬──────────────────────────────────────╮
│ no minimum                            │ a fifth of the split                 │
╰───────────────────────────────────────┴──────────────────────────────────────╯

╭──────────────────────────────────────────────────────────────────────────────╮
│ the split keeps 30 cells                                                     │
╰──────────────────────────────────────────────────────────────────────────────╯
── style ──
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
R............................R.................................................R
R............................R.................................................R
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR

RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
R..............................................................................R
R..............................................................................R
R..............................................................................R
R..............................................................................R
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
GGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGG
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
R..............................................................................R
R..............................................................................R
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR

RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR.RRRRRRRRRRRRRRRRRRRR.RRRRRRRRRRRRRRRRRRR
R.....................................R.R..................R.R.................R
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR.RRRRRRRRRRRRRRRRRRRR.RRRRRRRRRRRRRRRRRRR

RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
R.......................................R......................................R
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR

RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
R..............................................................................R
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
G  fg=focus bold -- the divider with focus or in hand, and its tip
```

At 40 columns the first pane's minimum of 18 cells is more than its share, so its divider stands further right than in the [preview](#preview), which has the same shares and no minimum.

```wireframe 40x29 id=default-40
╭──────────────────┬───────────────────╮
│ server.lua       │ print("hello")    │
│ client.lua       │                   │
╰──────────────────┴───────────────────╯

╭──────────────────────────────────────╮
│ build facts                          │
│                                      │
│                                      │
│                                      │
╰──────────────────────────────────────╯
━━━━━━━━━━━━━ ↑ 60% ⠿ ↓ 40% ━━━━━━━━━━━━
╭──────────────────────────────────────╮
│ the second card                      │
│                                      │
╰──────────────────────────────────────╯

╭────────────────╮ ╭────────────────╮ ╭─
│ pane one       │ │ pane two       │ │
╰────────────────╯ ╰────────────────╯ ╰─

╭───────────────────┬──────────────────╮
│ no minimum        │ a fifth of the   │
│                   │ split            │
╰───────────────────┴──────────────────╯

╭──────────────────────────────────────╮
│ the split keeps 30 cells             │
╰──────────────────────────────────────╯
```

```text
Callouts (40x29, 0-based):
1. r0-r3 c0-c39  Ring -- `hairline`: one ring round every pane, in `border`
2. r0-r3 c19  Divider -- one column that joins the ring, `┬` and `┴`
3. r5-r15 c0-c39  Split -- `gutter` stacked, eleven rows: a card of six rows, the gap, a card of four
4. r11 c0-c39  Gap -- held, as `active` says: `━` in `focus`, bold
5. r11 c13-c27  Tip -- the shares of the two panes beside the handle, with the grip between them
6. r17-r19 c0-c39  Split -- `tiles`: cards one column apart, the gap blank at rest; the third does not fit and is cut at the edge
7. r21-r24 c20  Divider -- the second pane is never under a fifth of the split
8. r26-r28 c0-c39  Pane -- one child: a ring and no handle
```

#### drag

```wireframe 80x3 id=drag-80
╭────────────────────────────┬─────────────────────────────────────────────────╮
│ server.lua                 │ print("hello")                                  │
╰────────────────────────────┴─────────────────────────────────────────────────╯
```

```text
Callouts (80x3, 0-based):
1. r0-r2 c29  Divider -- at rest, `border`
```

```text
── chars ──
╭────────────────────────────┬─────────────────────────────────────────────────╮
│ server.lua                 │ print("hello")                                  │
╰────────────────────────────┴─────────────────────────────────────────────────╯
── style ──
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
R............................R.................................................R
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
```

#### drag-step-1

The divider has been dragged five columns to the left and is still held.

```wireframe 80x3 id=drag-step-1-80
╭────────────────── 30% ┳ 70% ─────────────────────────────────────────────────╮
│ server.lua            ⠿ print("hello")                                       │
╰───────────────────────┻──────────────────────────────────────────────────────╯
```

```text
Callouts (80x3, 0-based):
1. r0-r2 c24  Divider -- in hand: `heavy` in `focus`, bold, with the heavy joints `┳` and `┻`
2. r0 c19-c29  Tip -- `30%` and `70%` on the top edge, either side of the divider
```

```text
── chars ──
╭────────────────── 30% ┳ 70% ─────────────────────────────────────────────────╮
│ server.lua            ⠿ print("hello")                                       │
╰───────────────────────┻──────────────────────────────────────────────────────╯
── style ──
RRRRRRRRRRRRRRRRRRRGGGGGGGGGGGRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
R.......................G......................................................R
RRRRRRRRRRRRRRRRRRRRRRRRGRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
G  fg=focus bold -- the divider with focus or in hand, and its tip
```

#### preview

```wireframe 80x16 id=preview-80
╭────────────────────────────┬─────────────────────────────────────────────────╮
│ server.lua                 │ client.lua                                      │
╰────────────────────────────┴─────────────────────────────────────────────────╯

╭──────────────────────────────────────────────────────────────────────────────╮
│ build facts                                                                  │
│                                                                              │
╰──────────────────────────────────────────────────────────────────────────────╯
                                        ⠿
╭──────────────────────────────────────────────────────────────────────────────╮
│ the second card                                                              │
╰──────────────────────────────────────────────────────────────────────────────╯

╭─────────────────────────────────────╮ ╭──────────────────╮ ╭─────────────────╮
│ one                                 │ │ two              │ │ three           │
╰─────────────────────────────────────╯ ╰──────────────────╯ ╰─────────────────╯
```

```text
Callouts (80x16, 0-based):
1. r8 c40  Grip -- `⠿` in `secondary` in the middle of the gap: `gutter` always shows where to take hold
2. r13-r15 c0-c79  Split -- `tiles`; the gap shows a line only while it is held or has focus
```

```text
── chars ──
╭────────────────────────────┬─────────────────────────────────────────────────╮
│ server.lua                 │ client.lua                                      │
╰────────────────────────────┴─────────────────────────────────────────────────╯

╭──────────────────────────────────────────────────────────────────────────────╮
│ build facts                                                                  │
│                                                                              │
╰──────────────────────────────────────────────────────────────────────────────╯
                                        ⠿
╭──────────────────────────────────────────────────────────────────────────────╮
│ the second card                                                              │
╰──────────────────────────────────────────────────────────────────────────────╯

╭─────────────────────────────────────╮ ╭──────────────────╮ ╭─────────────────╮
│ one                                 │ │ two              │ │ three           │
╰─────────────────────────────────────╯ ╰──────────────────╯ ╰─────────────────╯
── style ──
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
R............................R.................................................R
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR

RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
R..............................................................................R
R..............................................................................R
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
........................................S
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
R..............................................................................R
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR

RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR.RRRRRRRRRRRRRRRRRRRR.RRRRRRRRRRRRRRRRRRR
R.....................................R.R..................R.R.................R
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR.RRRRRRRRRRRRRRRRRRRR.RRRRRRRRRRRRRRRRRRR
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
S  fg=secondary -- times, captions, chips and content fading at an edge
```

```wireframe 40x16 id=preview-40
╭─────────────┬────────────────────────╮
│ server.lua  │ client.lua             │
╰─────────────┴────────────────────────╯

╭──────────────────────────────────────╮
│ build facts                          │
│                                      │
╰──────────────────────────────────────╯
                    ⠿
╭──────────────────────────────────────╮
│ the second card                      │
╰──────────────────────────────────────╯

╭────────────────╮ ╭────────╮ ╭────────╮
│ one            │ │ two    │ │ three  │
╰────────────────╯ ╰────────╯ ╰────────╯
```

```text
Callouts (40x16, 0-based):
1. r8 c20  Grip -- `⠿` in `secondary` in the middle of the gap: `gutter` always shows where to take hold
2. r13-r15 c0-c39  Split -- `tiles`; the gap shows a line only while it is held or has focus
```

### Three looks

`hairline` is one ring with a line through it, for panes that belong together. `gutter` makes each pane a card, with a grip that always shows where to take hold. `tiles` is the same without a grip at rest, for a dashboard whose gaps are the page's own.

In every look a divider that is held or has focus keeps the grip in its middle: the heavy line says it is in hand, and the grip says which line the keys move. The shares of a stacked tip stand on both sides of the middle cell, so the grip stays where it is when they appear, between them; only a divider with hardly room for the tip, and shares of unlike length, moves it by a cell. A joint with another divider keeps its cell: the grip takes the nearest cell that is no joint, the one before it first, and none where there is no such cell. Between the two shares there is one cell, so a joint there stands without the grip.

The three are styles: `.splitViewStyle(.gutter)` gives one split that look, or every split in a view, those in panes too, and `.automatic`, the default, draws as `hairline` does. A change of style while the program runs keeps the focus and the state in every pane.

```wireframe 80x18 id=looks-80
At rest                                  Held, or the divider has focus
╭──────────────┬──────────────────────╮  ╭───────── 39% ┳ 61% ─────────────────╮
│ server.lua   │ print("hello")       │  │ server.lua   ┃ print("hello")       │
│ client.lua   │                      │  │ client.lua   ⠿                      │
│ router.lua   │                      │  │ router.lua   ┃                      │
╰──────────────┴──────────────────────╯  ╰──────────────┻──────────────────────╯

╭─────────────╮ ╭─────────────────────╮  ╭──────── 39% ╮┃╭ 61% ────────────────╮
│ server.lua  │ │ print("hello")      │  │ server.lua  │┃│ print("hello")      │
│ client.lua  │⠿│                     │  │ client.lua  │⠿│                     │
│ router.lua  │ │                     │  │ router.lua  │┃│                     │
╰─────────────╯ ╰─────────────────────╯  ╰─────────────╯┃╰─────────────────────╯

╭─────────────╮ ╭─────────────────────╮  ╭──────── 39% ╮┃╭ 61% ────────────────╮
│ server.lua  │ │ print("hello")      │  │ server.lua  │┃│ print("hello")      │
│ client.lua  │ │                     │  │ client.lua  │⠿│                     │
│ router.lua  │ │                     │  │ router.lua  │┃│                     │
╰─────────────╯ ╰─────────────────────╯  ╰─────────────╯┃╰─────────────────────╯
```

```text
Callouts (80x18, 0-based):
1. r1-r5  `hairline`
2. r7-r11  `gutter`
3. r13-r17  `tiles`
4. r1 c51-c61  Tip -- on the top edge, where no pane has content; between two cards each share stands on its own card
```

```text
── chars ──
At rest                                  Held, or the divider has focus
╭──────────────┬──────────────────────╮  ╭───────── 39% ┳ 61% ─────────────────╮
│ server.lua   │ print("hello")       │  │ server.lua   ┃ print("hello")       │
│ client.lua   │                      │  │ client.lua   ⠿                      │
│ router.lua   │                      │  │ router.lua   ┃                      │
╰──────────────┴──────────────────────╯  ╰──────────────┻──────────────────────╯

╭─────────────╮ ╭─────────────────────╮  ╭──────── 39% ╮┃╭ 61% ────────────────╮
│ server.lua  │ │ print("hello")      │  │ server.lua  │┃│ print("hello")      │
│ client.lua  │⠿│                     │  │ client.lua  │⠿│                     │
│ router.lua  │ │                     │  │ router.lua  │┃│                     │
╰─────────────╯ ╰─────────────────────╯  ╰─────────────╯┃╰─────────────────────╯

╭─────────────╮ ╭─────────────────────╮  ╭──────── 39% ╮┃╭ 61% ────────────────╮
│ server.lua  │ │ print("hello")      │  │ server.lua  │┃│ print("hello")      │
│ client.lua  │ │                     │  │ client.lua  │⠿│                     │
│ router.lua  │ │                     │  │ router.lua  │┃│                     │
╰─────────────╯ ╰─────────────────────╯  ╰─────────────╯┃╰─────────────────────╯
── style ──
SSSSSSS..................................SSSSSSSSSSSSSSSSSSSSSSSSSSSSSS
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR..RRRRRRRRRRGGGGGGGGGGGRRRRRRRRRRRRRRRRRR
R..............R......................R..R..............G......................R
R..............R......................R..R..............G......................R
R..............R......................R..R..............G......................R
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR..RRRRRRRRRRRRRRRGRRRRRRRRRRRRRRRRRRRRRRR

RRRRRRRRRRRRRRR.RRRRRRRRRRRRRRRRRRRRRRR..RRRRRRRRRGGGGGRGRGGGGGRRRRRRRRRRRRRRRRR
R.............R.R.....................R..R.............RGR.....................R
R.............RSR.....................R..R.............RGR.....................R
R.............R.R.....................R..R.............RGR.....................R
RRRRRRRRRRRRRRR.RRRRRRRRRRRRRRRRRRRRRRR..RRRRRRRRRRRRRRRGRRRRRRRRRRRRRRRRRRRRRRR

RRRRRRRRRRRRRRR.RRRRRRRRRRRRRRRRRRRRRRR..RRRRRRRRRGGGGGRGRGGGGGRRRRRRRRRRRRRRRRR
R.............R.R.....................R..R.............RGR.....................R
R.............R.R.....................R..R.............RGR.....................R
R.............R.R.....................R..R.............RGR.....................R
RRRRRRRRRRRRRRR.RRRRRRRRRRRRRRRRRRRRRRR..RRRRRRRRRRRRRRRGRRRRRRRRRRRRRRRRRRRRRRR
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
S  fg=secondary -- times, captions, chips and content fading at an edge
G  fg=focus bold -- the divider with focus or in hand, and its tip
```

Under the pointer a divider that can move is a light line in `accent` with the grip in its middle, in all three looks. The cells that take hold of it are the ones that light it: three columns between panes side by side, its own row between stacked panes. Nothing else changes: the grip alone tells it without colour, and the tip waits until something moves. A terminal that does not report the pointer's movements shows none of this; there `hairline` and `tiles` show nothing at rest that says they can be moved until a divider has focus.

```wireframe 80x6 id=hover-80
hairline                   gutter                     tiles
╭──────────────┬─────────╮ ╭─────────────╮│╭────────╮ ╭─────────────╮│╭────────╮
│ server.lua   │ x = 1   │ │ server.lua  │││ x = 1  │ │ server.lua  │││ x = 1  │
│ client.lua   ⠿         │ │ client.lua  │⠿│        │ │ client.lua  │⠿│        │
│ router.lua   │         │ │ router.lua  │││        │ │ router.lua  │││        │
╰──────────────┴─────────╯ ╰─────────────╯│╰────────╯ ╰─────────────╯│╰────────╯
```

```text
Callouts (80x6, 0-based):
1. r1-r5 c15, c42, c69  Divider -- under the pointer: a light line in `accent`, with the grip in its middle; no tip, since nothing has moved
```

```text
── chars ──
hairline                   gutter                     tiles
╭──────────────┬─────────╮ ╭─────────────╮│╭────────╮ ╭─────────────╮│╭────────╮
│ server.lua   │ x = 1   │ │ server.lua  │││ x = 1  │ │ server.lua  │││ x = 1  │
│ client.lua   ⠿         │ │ client.lua  │⠿│        │ │ client.lua  │⠿│        │
│ router.lua   │         │ │ router.lua  │││        │ │ router.lua  │││        │
╰──────────────┴─────────╯ ╰─────────────╯│╰────────╯ ╰─────────────╯│╰────────╯
── style ──
SSSSSSSS...................SSSSSS.....................SSSSS
RRRRRRRRRRRRRRRARRRRRRRRRR.RRRRRRRRRRRRRRRARRRRRRRRRR.RRRRRRRRRRRRRRRARRRRRRRRRR
R..............A.........R.R.............RAR........R.R.............RAR........R
R..............A.........R.R.............RAR........R.R.............RAR........R
R..............A.........R.R.............RAR........R.R.............RAR........R
RRRRRRRRRRRRRRRARRRRRRRRRR.RRRRRRRRRRRRRRRARRRRRRRRRR.RRRRRRRRRRRRRRRARRRRRRRRRR
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the divider under the pointer
S  fg=secondary -- times, captions, chips and content fading at an edge
```

While a divider is held or has focus, a tip gives the shares of the two panes beside it, in percent. Side by side the tip stands on the top edge, where no pane has content. Stacked, there is no edge free of content, so the tip stands on the divider, and `↑` and `↓` say which share is above and which below.

In a split in a lower pane, the line above that pane is the top edge, and the tip stands on it. It is left out where one of its two shares would cover a cell that line needs: its own tip, its grip, or a joint with another divider.

There is no tip when either pane beside the divider is narrower than 6 columns, or, stacked, when the split is narrower than 17: a share would not fit on its own pane.

### Focus on a pane or a divider

```wireframe 80x12 id=focus-80
The list has focus                       The divider has focus
╭──────────────┬──────────────────────╮  ╭───────── 39% ┳ 61% ─────────────────╮
│  booking-api │ 12:04 GET /orders    │  │  booking-api ┃ 12:04 GET /orders    │
│▌ worker      │ 12:04 GET /stock     │  │▌ worker      ┃ 12:04 GET /stock     │
│  billing     │ 12:05 POST /pay      │  │  billing     ⠿ 12:05 POST /pay      │
│  search      │                      │  │  search      ┃                      │
╰──────────────┴──────────────────────╯  ╰──────────────┻──────────────────────╯

The right pane has focus                 A divider that cannot move
╭──────────────┬──────────────────────╮  ╭──────────────┬──────────────────────╮
│ worker       │ ▌orders        ▐     │  │ worker       │ 12:04 GET /orders    │
╰──────────────┴──────────────────────╯  ╰──────────────┴──────────────────────╯
```

```text
Callouts (80x12, 0-based):
1. r1-r6 c0-c15  Pane -- the list has focus: its part of the ring and the divider beside it are in `accent`, light
2. r1-r6 c56  Divider -- the divider has focus: heavy and bold, with the tip; no pane shows focus, and the chosen row is quiet
3. r9-r11 c15-c38  Pane -- an [Input](input.md) with focus in the right pane
4. r9-r11 c56  Divider -- in `disabled`: neither pane can give or take a cell
```

```text
── chars ──
The list has focus                       The divider has focus
╭──────────────┬──────────────────────╮  ╭───────── 39% ┳ 61% ─────────────────╮
│  booking-api │ 12:04 GET /orders    │  │  booking-api ┃ 12:04 GET /orders    │
│▌ worker      │ 12:04 GET /stock     │  │▌ worker      ┃ 12:04 GET /stock     │
│  billing     │ 12:05 POST /pay      │  │  billing     ⠿ 12:05 POST /pay      │
│  search      │                      │  │  search      ┃                      │
╰──────────────┴──────────────────────╯  ╰──────────────┻──────────────────────╯

The right pane has focus                 A divider that cannot move
╭──────────────┬──────────────────────╮  ╭──────────────┬──────────────────────╮
│ worker       │ ▌orders        ▐     │  │ worker       │ 12:04 GET /orders    │
╰──────────────┴──────────────────────╯  ╰──────────────┴──────────────────────╯
── style ──
SSSSSSSSSSSSSSSSSS.......................SSSSSSSSSSSSSSSSSSSSS
FFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRR..RRRRRRRRRRGGGGGGGGGGGRRRRRRRRRRRRRRRRRR
F..............F......................R..R..............G......................R
FAsssssssssssssF......................R..RSiiiiiiiiiiiiiG......................R
F..............F......................R..R..............G......................R
F..............F......................R..R..............G......................R
FFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRR..RRRRRRRRRRRRRRRGRRRRRRRRRRRRRRRRRRRRRRR

SSSSSSSSSSSSSSSSSSSSSSSS.................SSSSSSSSSSSSSSSSSSSSSSSSSS
RRRRRRRRRRRRRRRFFFFFFFFFFFFFFFFFFFFFFFF..RRRRRRRRRRRRRRRDRRRRRRRRRRRRRRRRRRRRRRR
R..............F.G..............G.....F..R..............D......................R
RRRRRRRRRRRRRRRFFFFFFFFFFFFFFFFFFFFFFFF..RRRRRRRRRRRRRRRDRRRRRRRRRRRRRRRRRRRRRRR
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, spinners, marks and the caps of the pill
S  fg=secondary -- times, captions, chips and content fading at an edge
F  fg=accent -- the edges of the pane that holds focus
G  fg=focus bold -- the divider with focus or in hand, and its tip
s  bg=selection.fill -- the chosen row
i  bg=selection.inactive -- the chosen row while focus is elsewhere
D  fg=disabled -- a divider that cannot move
```

The pane that holds focus shows it on its own edges: its part of the ring and the dividers beside it, light, in `accent`. Tab stops at each divider between the views of the panes on either side of it. It is drawn heavy and bold, with the grip in its middle, when it has focus, so the two can be told apart without colour. A divider whose panes are both at their limits is not a stop.

### Nested splits

A pane may hold a split, for a column of two beside a column of one. A `hairline` split inside another draws no ring of its own: its divider joins the lines around it. A focused divider has heavy joints at both ends. No pane is tinted while a divider has focus.

A `gutter` or `tiles` pane whose whole content is a split draws no card of its own, whatever the inner split's look: the inner panes are the cards, or its ring is, and it stands in every cell of the pane. Cards inside a card would spend two rows and four columns on an edge that says nothing. A pane that holds a split and anything else beside it keeps its card. Padding around the split keeps none: it sets the split in from the edges of the pane. A pane whose stack holds a condition beside the split keeps its card, also while the condition shows nothing.

```wireframe 80x12 id=nested-80
╭───────────────────┬──────────────────────────────────────────────────────────╮
│ Services          │ Log                                                      │
│ booking-api       │ 12:04 GET /orders                                        │
│ worker            │                                                          │
│                   │                                                          │
│                   │                                                          │
│                   │                                                          │
│                   ┣━━━━━━━━━━━━━━━━━━━━━━ ↑ 67% ⠿ ↓ 33% ━━━━━━━━━━━━━━━━━━━━━┫
│                   │ Lines a second                                           │
│                   │ 142                                                      │
│                   │                                                          │
╰───────────────────┴──────────────────────────────────────────────────────────╯
```

```text
Callouts (80x12, 0-based):
1. r0-r11 c20  Divider -- the outer split's, at rest
2. r7 c20-c79  Divider -- the inner split's, with focus: heavy joints at both ends
3. r7 c43-c57  Tip -- a stacked split has no edge free of content, so the tip stands on the divider: `↑` for the pane above, `↓` for the one below, and the grip between them
```

```text
── chars ──
╭───────────────────┬──────────────────────────────────────────────────────────╮
│ Services          │ Log                                                      │
│ booking-api       │ 12:04 GET /orders                                        │
│ worker            │                                                          │
│                   │                                                          │
│                   │                                                          │
│                   │                                                          │
│                   ┣━━━━━━━━━━━━━━━━━━━━━━ ↑ 67% ⠿ ↓ 33% ━━━━━━━━━━━━━━━━━━━━━┫
│                   │ Lines a second                                           │
│                   │ 142                                                      │
│                   │                                                          │
╰───────────────────┴──────────────────────────────────────────────────────────╯
── style ──
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
R...................R..........................................................R
R...................R..........................................................R
R...................R..........................................................R
R...................R..........................................................R
R...................R..........................................................R
R...................R..........................................................R
R...................GGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGG
R...................R..........................................................R
R...................R..........................................................R
R...................R..........................................................R
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
G  fg=focus bold -- the divider with focus or in hand, and its tip
```

### Too little room

The panes give up cells down to their minimums, in proportion to their shares. Below that the last pane is cut at the ring, with no mark: nothing collapses and nothing stacks by itself. A split that stacked would move the divider's keys from Left and Right to Up and Down, and need a height it was not given; one that dropped its minimums would leave two panes that cut their own lines.

```wireframe 40x6 id=kind-narrow-40
╭──────────────────┬───────────────────╮
│ server.lua       │ 12:04 GET /v1/ord │
│ client.lua       │ 12:04 GET /v1/sto │
│                  │ 12:05 POST /v1/pa │
│                  │                   │
╰──────────────────┴───────────────────╯
```

```text
Callouts (40x6, 0-based):
1. r1-r4 c1-c18  Pane -- at its minimum of 18
2. r1-r4 c20-c38  Pane -- 19 of its 30 columns; the rest is cut at the ring, with no mark
3. r0-r5 c19  Divider -- in `disabled`: neither pane can give a cell
```

```text
── chars ──
╭──────────────────┬───────────────────╮
│ server.lua       │ 12:04 GET /v1/ord │
│ client.lua       │ 12:04 GET /v1/sto │
│                  │ 12:05 POST /v1/pa │
│                  │                   │
╰──────────────────┴───────────────────╯
── style ──
RRRRRRRRRRRRRRRRRRRDRRRRRRRRRRRRRRRRRRRR
R..................D...................R
R..................D...................R
R..................D...................R
R..................D...................R
RRRRRRRRRRRRRRRRRRRDRRRRRRRRRRRRRRRRRRRR
── legend ──
.  default
D  fg=disabled -- the divider that cannot move
R  fg=border -- rings, dividers and tracks
```

A page that is read at 40 columns shows one pane at a time instead: a list that opens a screen, as [the live log](#a-live-log) does.

A pane keeps a blank column between its edges and its content, except beside a list, whose selection runs from edge to edge. In Swift, `inset()` leaves those columns out of every pane, for a pane that holds a list among other views; `split` has no such prop, so a described split always has them. Beside a divider, such a pane with content taller than itself, or with one scroll view as its content, keeps its last column for the thumb. A scroll view among other views in such a pane draws its thumb over its own last cell.

A pane taller than the split scrolls, as a [ScrollView](scroll.md) does, with its mark on the edge at its right: the ring for the last pane, and for the others the blank column before the divider, as a thumb with no track. It is not on the divider, where it could be taken for a grip.

### Collapse

Only the program collapses a pane, from a key of its own or a check of the width. The pane and the divider beside it go, the others take the room, and the pane comes back with the share it had. A described page does it by leaving the child out.

In Swift, a hidden child keeps its place: `sizes`, the minimums and the shares the split hands back have an entry for each child, hidden or not, and a divider moved meanwhile leaves the hidden child's share as it was. The panes in sight share the room in the proportion of theirs. `active` counts the same way: it names the divider after the child in that place.

### The split in ASCII and without colour

The grip is `:`, and the arrows of a stacked tip are `^` and `v`. A heavy line has no ASCII form, so a held divider is bold.

```wireframe 80x5 id=ascii-80
+--------- 39% + 61% -----------------+  +-------------+ +---------------------+
| server.lua   | print("hello")       |  | server.lua  | | print("hello")      |
| client.lua   :                      |  | client.lua  |:|                     |
| router.lua   |                      |  | router.lua  | |                     |
+--------------+----------------------+  +-------------+ +---------------------+
```

```wireframe 80x5 id=mono-80
╭───────── 39% ┳ 61% ─────────────────╮  ╭─────────────╮ ╭─────────────────────╮
│ server.lua   ┃ print("hello")       │  │ server.lua  │ │ print("hello")      │
│ client.lua   ⠿                      │  │ client.lua  │⠿│                     │
│ router.lua   ┃                      │  │ router.lua  │ │                     │
╰──────────────┻──────────────────────╯  ╰─────────────╯ ╰─────────────────────╯
```

```text
── chars ──
╭───────── 39% ┳ 61% ─────────────────╮  ╭─────────────╮ ╭─────────────────────╮
│ server.lua   ┃ print("hello")       │  │ server.lua  │ │ print("hello")      │
│ client.lua   ⠿                      │  │ client.lua  │⠿│                     │
│ router.lua   ┃                      │  │ router.lua  │ │                     │
╰──────────────┻──────────────────────╯  ╰─────────────╯ ╰─────────────────────╯
── style ──
ddddddddddbbbbbbbbbbbdddddddddddddddddd..ddddddddddddddd.ddddddddddddddddddddddd
d..............b......................d..d.............d.d.....................d
d..............b......................d..d.............ddd.....................d
d..............b......................d..d.............d.d.....................d
dddddddddddddddbddddddddddddddddddddddd..ddddddddddddddd.ddddddddddddddddddddddd
── legend ──
.  default
d  dim -- `secondary`, `border`: times, captions, rings and tracks
b  bold -- the title, keys, thumbs and marks
```

### What moves a divider

The [key table](#key-table) and the [mouse table](#mouse-table) below hold for the kind: an arrow along the split, or `h` and `l` between columns and `k` and `j` between rows, moves the focused divider one cell; an arrow with Shift moves it five; `=` puts its two panes back; the pointer's movement lights the divider under it; a drag moves that divider; a double-click does what `=` does. Moving a divider resizes its two neighbours and no other pane, and it goes no further once one of them is at its minimum.

`=` and a double-click share the cells the pair has now as the layout would share them between two panes whose `ideal` is their `defaultIdeal`: each gets that, and they share evenly what is left or missing, within their minimums and maximums. The result goes to their `ideal` as a drag there would. If both defaults are 0 the pair shares evenly. In a split over shares, a described one among them, a pair with as many cells between them as its `sizes` give it takes those cells, rounded as the layout rounds them; any other pair shares its cells in the proportion of its `sizes`. Either way a divider that nothing moved stays where it is, unless moving another changed the cells of the panes beside it. Other panes keep their cells.

On a touch terminal a drag moves the divider where the terminal's app sends it as a mouse drag. Some keep a sideways drag for themselves, as Rex on iOS does to change panes; there a tap on the divider focuses it and the arrow keys move it. Between panes side by side its grab zone is three columns wide, one on each side of the line. Between stacked panes it is the line's own row: a row is about as tall as two columns are wide, and the lower pane's first row takes its presses. The library adds no tap on the divider followed by a tap at its destination: the second tap would be taken from whatever lies there.

### What a described split sends

`change` when a held divider is let go somewhere new, and after a double-click that moved something. The value has one share for each child, as drawn, with four decimals, and adds up to one:

```text
{ ev = "change", id = "files.preview", value = { 0.25, 0.75 } }
```

The panes move in the terminal without waiting for the program, and the reader's shares stand until it sends `sizes` other than its previous ones. A program that wants the layout back later saves `value` and hands it in as `sizes`.

On a described page the divider is not a stop of Tab, and the program has the keys: it sends new `sizes` for each press and names the divider in `active`, which draws it as held. On a page that takes no events the dividers are drawn at rest and do not move. In Swift, where the split has a binding of `sizes` or `onChange`, the divider is a stop of Tab of its own, and each press writes the binding and sends `onChange` the shares.

### What the kind remembers

The [state model](#state-model) of the panes holds, with these for a described split.

| State           | Owner                  | Type                      | Reset or clamp rule                                                                                              |
| --------------- | ---------------------- | ------------------------- | ---------------------------------------------------------------------------------------------------------------- |
| Shares          | the node, by its `key` | a fraction for each child | Start as `sizes`. Changed `sizes` win. A child added or removed goes back to `sizes`                             |
| Cells of a pane | derived                | Int                       | The share of the room without the dividers, rounded, never under `min`; the last pane takes what rounding leaves |
| Held divider    | the node               | an index, or none         | Set by a press, cleared by the release. `active` draws the same look and does not hold it                        |

A resize keeps the shares, not the cells, so a wider window widens every pane.

### Kind colour

| Part                                         | Role            |
| -------------------------------------------- | --------------- |
| Ring, divider at rest                        | `border`        |
| Edges of the pane that holds focus           | `accent`, light |
| Divider held or with focus, its tip and grip | `focus`, bold   |
| Divider under the pointer, its grip          | `accent`, light |
| Grip at rest                                 | `secondary`     |
| Divider that cannot move                     | `disabled`      |

### What a screen reader hears

A screen reader meets each divider as a separator called "Resize panes", upright or flat as it lies, whose value runs from 0 to 100: the percentage taken by the pane on its leading side. The grip and the tip are decoration, since the value already says what they show.

### A live log

A page that watches five services: what each is doing, how much it writes, and the log of the one that is chosen. It is the composition that `split`, `scroll` and the kinds that move are judged by together.

#### What the page shows

Every drawing tells one story, and a program that shows this page feeds it the same data. The stream opened at 12:00:57. Five services report to it:

| Service       | Writes                 | Mark        |
| ------------- | ---------------------- | ----------- |
| `booking-api` | 60 lines a minute      | `●` running |
| `worker`      | 64 lines a minute      | `●` running |
| `billing`     | nothing, it has failed | `✘` failed  |
| `search`      | 18 lines a minute      | `●` running |
| `cron`        | nothing until 13:00    | `○` idle    |

That is 142 lines a minute, the rate in the strip. `booking-api` writes a line each second, and every eighth of them is an error. The chart counts the lines of all services in each full ten seconds and shows the last 24 counts; the last six add up to the rate. From the first ten seconds on the counts are 12, 14, 13, 16, 18, 17, 15, 19, 21, 20, 18, 22, 23, 21, 20, 22, 24, 23, 21, 22, 24, 23, 25, 24, 24, 23, 24, 23 and 24.

| Open for | Newest line of `booking-api` | Lines | Errors | Drawn in                                |
| -------- | ---------------------------- | ----- | ------ | --------------------------------------- |
| 4m 12s   | 12:05:09                     | 506   | 32     | the page, the log let go, the empty log |
| 4m 14s   | 12:05:11                     | 511   | 32     | the page a moment later                 |
| 4m 50s   | 12:05:47                     | 595   | 37     | the log let go, 38 lines later          |

A service has one mark, one cell wide in every charset. `?` stands for one of which nothing is known, because the stream is closed. The marks do not move: the page has one spinner, in the head, for the stream itself. In ASCII they are `*`, `x`, `o` and `?`; the failed mark is not the `[!!]` of the [icons](../tokens.md), which takes three more cells from every name.

#### The page

The list and the chart share the left pane of a `hairline` split, at least 26 columns; the log has the right one, at least 40. The head and the strip stand above the split, the [Key legend](../widgets/key-legend.md) below it. The chart is an `area` in the quiet fill [Chart](chart.md) gives a single area, so that it does not outshout the log. It is the only chart: the strip has the rate as a number.

From a log pane of 72 columns up each line also shows its trace, as here at 120:

```wireframe 120x24 id=log-120
Logs  production                                                                                          ⠋ Live  4m 12s
Lines   506   Errors  32   Rate  142 /min

╭───────────────────────────────────┬──────────────────────────────────────────────────────────────────────────────────╮
│▌ ● booking-api            60 /min │ 12:04:52 info  GET /healthz 200 1ms                                 trace 8f21e7 │
│  ● worker                 64 /min │ 12:04:53 info  GET /v1/orders 200 12ms                              trace 8f21ea │
│  ✘ billing                 failed │ 12:04:54 info  GET /v1/orders 200 14ms                              trace 8f21c0 │
│  ● search                 18 /min │ 12:04:55 info  GET /v1/stock/118 200 3ms                            trace 8f21c4 │
│  ○ cron                      idle │ 12:04:56 info  POST /v1/orders 201 41ms                             trace 8f21d1 │
│                                   │ 12:04:57 warn  retry 1 of 3: inventory timed out after 2s           trace 8f21d1 │
│                                   │ 12:04:58 info  GET /v1/orders/9931 200 9ms                          trace 8f21e0 │
│                                   │ 12:04:59 error inventory: connection refused 10.0.4.12:8443         trace 8f21d1 │
│                                   │ 12:05:00 info  GET /healthz 200 1ms                                 trace 8f21e7 │
│                                   │ 12:05:01 info  GET /v1/orders 200 12ms                              trace 8f21ea │
│                                   │ 12:05:02 info  GET /v1/orders 200 14ms                              trace 8f21c0 │
│                                   │ 12:05:03 info  GET /v1/stock/118 200 3ms                            trace 8f21c4 │
│                                   │ 12:05:04 info  POST /v1/orders 201 41ms                             trace 8f21d1 │
│                                   │ 12:05:05 warn  retry 1 of 3: inventory timed out after 2s           trace 8f21d1 │
│ Lines every 10 seconds            │ 12:05:06 info  GET /v1/orders/9931 200 9ms                          trace 8f21e0 │
│ 25 ┈┈┈▂▁▁┈▂▄▃▂▅▆▅▄▃▅▇▆▄▅▇▇▆█▇▇ 24 │ 12:05:07 error inventory: connection refused 10.0.4.12:8443         trace 8f21d1 │
│    ▆▅████▇████████████████████    │ 12:05:08 info  GET /healthz 200 1ms                                 trace 8f21e7 │
│  0 ███████████████████████████    │ 12:05:09 info  GET /v1/orders 200 12ms                              trace 8f21ea █
╰───────────────────────────────────┴──────────────────────────────────────────────────────────────────────────────────╯
↑↓ move · ⇥ divider · ⇞ scroll · J/K page · q quit
```

```text
Callouts (120x24, 0-based):
1. r0 c0-c119  Head -- the page's title; at the right a [Spinner](spinner.md), the only one on the page, and an [Elapsed](elapsed.md), how long the stream has been open
2. r1 c0-c119  Strip -- two counts and a [Rate](rate.md), each in cells of its own, so a longer number moves nothing
3. r4-r8 c1-c35  Services -- a [List](list.md): a mark, the name, the rate; its part of the ring is in `accent`
4. r18-r21 c1-c35  Chart -- a caption and a small [Chart](chart.md) with `area`: the lines of all services in each ten seconds, the last 24 of them
5. r3-r22 c36  Divider -- a stop of its own: Tab goes from the list to it
6. r4-r21 c38-c117  Log -- a [ScrollView](scroll.md) with `stick`; the newest line is the last row
7. r21 c119  Mark -- on the ring, on the last row: the end is in sight
8. r23  Key legend -- the keys that do something now
```

```text
── chars ──
Logs  production                                                                                          ⠋ Live  4m 12s
Lines   506   Errors  32   Rate  142 /min

╭───────────────────────────────────┬──────────────────────────────────────────────────────────────────────────────────╮
│▌ ● booking-api            60 /min │ 12:04:52 info  GET /healthz 200 1ms                                 trace 8f21e7 │
│  ● worker                 64 /min │ 12:04:53 info  GET /v1/orders 200 12ms                              trace 8f21ea │
│  ✘ billing                 failed │ 12:04:54 info  GET /v1/orders 200 14ms                              trace 8f21c0 │
│  ● search                 18 /min │ 12:04:55 info  GET /v1/stock/118 200 3ms                            trace 8f21c4 │
│  ○ cron                      idle │ 12:04:56 info  POST /v1/orders 201 41ms                             trace 8f21d1 │
│                                   │ 12:04:57 warn  retry 1 of 3: inventory timed out after 2s           trace 8f21d1 │
│                                   │ 12:04:58 info  GET /v1/orders/9931 200 9ms                          trace 8f21e0 │
│                                   │ 12:04:59 error inventory: connection refused 10.0.4.12:8443         trace 8f21d1 │
│                                   │ 12:05:00 info  GET /healthz 200 1ms                                 trace 8f21e7 │
│                                   │ 12:05:01 info  GET /v1/orders 200 12ms                              trace 8f21ea │
│                                   │ 12:05:02 info  GET /v1/orders 200 14ms                              trace 8f21c0 │
│                                   │ 12:05:03 info  GET /v1/stock/118 200 3ms                            trace 8f21c4 │
│                                   │ 12:05:04 info  POST /v1/orders 201 41ms                             trace 8f21d1 │
│                                   │ 12:05:05 warn  retry 1 of 3: inventory timed out after 2s           trace 8f21d1 │
│ Lines every 10 seconds            │ 12:05:06 info  GET /v1/orders/9931 200 9ms                          trace 8f21e0 │
│ 25 ┈┈┈▂▁▁┈▂▄▃▂▅▆▅▄▃▅▇▆▄▅▇▇▆█▇▇ 24 │ 12:05:07 error inventory: connection refused 10.0.4.12:8443         trace 8f21d1 │
│    ▆▅████▇████████████████████    │ 12:05:08 info  GET /healthz 200 1ms                                 trace 8f21e7 │
│  0 ███████████████████████████    │ 12:05:09 info  GET /v1/orders 200 12ms                              trace 8f21ea █
╰───────────────────────────────────┴──────────────────────────────────────────────────────────────────────────────────╯
↑↓ move · ⇥ divider · ⇞ scroll · J/K page · q quit
── style ──
BBBBSSSSSSSSSSSS..........................................................................................A.......SS.SSS
SSSSSS.....SSSSSSSSSSeeeSSSSSSSS.....SSSS

FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
FAsmsssssssssssssssssssssssstttttttsF.SSSSSSSS.SSSSS......................................................SSSSSSSSSSSS.R
F..g........................SSSSSSS.F.SSSSSSSS.SSSSS......................................................SSSSSSSSSSSS.R
F..e.........................SSSSSS.F.SSSSSSSS.SSSSS......................................................SSSSSSSSSSSS.R
F..g........................SSSSSSS.F.SSSSSSSS.SSSSS......................................................SSSSSSSSSSSS.R
F..S...........................SSSS.F.SSSSSSSS.SSSSS......................................................SSSSSSSSSSSS.R
F...................................F.SSSSSSSS.wwwww......................................................SSSSSSSSSSSS.R
F...................................F.SSSSSSSS.SSSSS......................................................SSSSSSSSSSSS.R
F...................................F.SSSSSSSS.eeeee.eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee.........SSSSSSSSSSSS.R
F...................................F.SSSSSSSS.SSSSS......................................................SSSSSSSSSSSS.R
F...................................F.SSSSSSSS.SSSSS......................................................SSSSSSSSSSSS.R
F...................................F.SSSSSSSS.SSSSS......................................................SSSSSSSSSSSS.R
F...................................F.SSSSSSSS.SSSSS......................................................SSSSSSSSSSSS.R
F...................................F.SSSSSSSS.SSSSS......................................................SSSSSSSSSSSS.R
F...................................F.SSSSSSSS.wwwww......................................................SSSSSSSSSSSS.R
F.SSSSSSSSSSSSSSSSSSSSSS............F.SSSSSSSS.SSSSS......................................................SSSSSSSSSSSS.R
F.SS.RRRaaaRaaaaaaaaaaaaaaaaaaaa.BB.F.SSSSSSSS.eeeee.eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee.........SSSSSSSSSSSS.R
F....aaaaaaaaaaaaaaaaaaaaaaaaaaa....F.SSSSSSSS.SSSSS......................................................SSSSSSSSSSSS.R
F..S.aaaaaaaaaaaaaaaaaaaaaaaaaaa....F.SSSSSSSS.SSSSS......................................................SSSSSSSSSSSS.A
FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
HHSSSSSRRRHSSSSSSSSRRRHSSSSSSSRRRHHHSSSSSRRRHSSSSS
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, the spinner and the caps of a button or the pill
S  fg=secondary -- times, captions, rates and the marks of idle and unknown
H  fg=secondary bold -- keys and column captions
B  bold -- the title
F  fg=accent -- the edges of the pane that holds focus
s  bg=selection.fill -- the chosen row
t  fg=secondary bg=selection.fill -- the quiet end of the chosen row
e  fg=error -- errors and what has failed
w  fg=warning -- warnings
a  fg=soft(accent) -- the fill of the chart
g  fg=success -- the mark of a running service
m  fg=success bg=selection.fill -- the mark of the chosen row
```

At 80:

```wireframe 80x22 id=log-80
Logs  production                                                  ⠋ Live  4m 12s
Lines   506   Errors  32   Rate  142 /min

╭──────────────────────────┬───────────────────────────────────────────────────╮
│▌ ● booking-api   60 /min │ 12:04:54 info  GET /v1/orders 200 14ms            │
│  ● worker        64 /min │ 12:04:55 info  GET /v1/stock/118 200 3ms          │
│  ✘ billing        failed │ 12:04:56 info  POST /v1/orders 201 41ms           │
│  ● search        18 /min │ 12:04:57 warn  retry 1 of 3: inventory timed out… │
│  ○ cron             idle │ 12:04:58 info  GET /v1/orders/9931 200 9ms        │
│                          │ 12:04:59 error inventory: connection refused…     │
│                          │ 12:05:00 info  GET /healthz 200 1ms               │
│                          │ 12:05:01 info  GET /v1/orders 200 12ms            │
│                          │ 12:05:02 info  GET /v1/orders 200 14ms            │
│                          │ 12:05:03 info  GET /v1/stock/118 200 3ms          │
│                          │ 12:05:04 info  POST /v1/orders 201 41ms           │
│                          │ 12:05:05 warn  retry 1 of 3: inventory timed out… │
│ Lines every 10 seconds   │ 12:05:06 info  GET /v1/orders/9931 200 9ms        │
│ ┈┈▂▁┈▂▄▃▅▆▄▃▅▇▆▅▇▆█▇▇ 24 │ 12:05:07 error inventory: connection refused…     │
│ ▆███▇████████████████    │ 12:05:08 info  GET /healthz 200 1ms               │
│ █████████████████████    │ 12:05:09 info  GET /v1/orders 200 12ms            █
╰──────────────────────────┴───────────────────────────────────────────────────╯
↑↓ move · ⇥ divider · ⇞ scroll · J/K page · q quit
```

```text
Callouts (80x22, 0-based):
1. r0 c0-c79  Head -- the page's title; at the right a [Spinner](spinner.md), the only one on the page, and an [Elapsed](elapsed.md), how long the stream has been open
2. r1 c0-c79  Strip -- two counts and a [Rate](rate.md), each in cells of its own, so a longer number moves nothing
3. r4-r8 c1-c26  Services -- a [List](list.md): a mark, the name, the rate; its part of the ring is in `accent`
4. r16-r19 c1-c26  Chart -- a caption and a small [Chart](chart.md) with `area`: the lines of all services in each ten seconds, the last 24 of them
5. r3-r20 c27  Divider -- a stop of its own: Tab goes from the list to it
6. r4-r19 c29-c77  Log -- a [ScrollView](scroll.md) with `stick`; the newest line is the last row
7. r19 c79  Mark -- on the ring, on the last row: the end is in sight
8. r21  Key legend -- the keys that do something now
```

```text
── chars ──
Logs  production                                                  ⠋ Live  4m 12s
Lines   506   Errors  32   Rate  142 /min

╭──────────────────────────┬───────────────────────────────────────────────────╮
│▌ ● booking-api   60 /min │ 12:04:54 info  GET /v1/orders 200 14ms            │
│  ● worker        64 /min │ 12:04:55 info  GET /v1/stock/118 200 3ms          │
│  ✘ billing        failed │ 12:04:56 info  POST /v1/orders 201 41ms           │
│  ● search        18 /min │ 12:04:57 warn  retry 1 of 3: inventory timed out… │
│  ○ cron             idle │ 12:04:58 info  GET /v1/orders/9931 200 9ms        │
│                          │ 12:04:59 error inventory: connection refused…     │
│                          │ 12:05:00 info  GET /healthz 200 1ms               │
│                          │ 12:05:01 info  GET /v1/orders 200 12ms            │
│                          │ 12:05:02 info  GET /v1/orders 200 14ms            │
│                          │ 12:05:03 info  GET /v1/stock/118 200 3ms          │
│                          │ 12:05:04 info  POST /v1/orders 201 41ms           │
│                          │ 12:05:05 warn  retry 1 of 3: inventory timed out… │
│ Lines every 10 seconds   │ 12:05:06 info  GET /v1/orders/9931 200 9ms        │
│ ┈┈▂▁┈▂▄▃▅▆▄▃▅▇▆▅▇▆█▇▇ 24 │ 12:05:07 error inventory: connection refused…     │
│ ▆███▇████████████████    │ 12:05:08 info  GET /healthz 200 1ms               │
│ █████████████████████    │ 12:05:09 info  GET /v1/orders 200 12ms            █
╰──────────────────────────┴───────────────────────────────────────────────────╯
↑↓ move · ⇥ divider · ⇞ scroll · J/K page · q quit
── style ──
BBBBSSSSSSSSSSSS..................................................A.......SS.SSS
SSSSSS.....SSSSSSSSSSeeeSSSSSSSS.....SSSS

FFFFFFFFFFFFFFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
FAsmssssssssssssssstttttttsF.SSSSSSSS.SSSSS....................................R
F..g...............SSSSSSS.F.SSSSSSSS.SSSSS....................................R
F..e................SSSSSS.F.SSSSSSSS.SSSSS....................................R
F..g...............SSSSSSS.F.SSSSSSSS.wwwww....................................R
F..S..................SSSS.F.SSSSSSSS.SSSSS....................................R
F..........................F.SSSSSSSS.eeeee.eeeeeeeeeeeeeeeeeeeeeeeeeeeeee.....R
F..........................F.SSSSSSSS.SSSSS....................................R
F..........................F.SSSSSSSS.SSSSS....................................R
F..........................F.SSSSSSSS.SSSSS....................................R
F..........................F.SSSSSSSS.SSSSS....................................R
F..........................F.SSSSSSSS.SSSSS....................................R
F..........................F.SSSSSSSS.wwwww....................................R
F.SSSSSSSSSSSSSSSSSSSSSS...F.SSSSSSSS.SSSSS....................................R
F.RRaaRaaaaaaaaaaaaaaaa.BB.F.SSSSSSSS.eeeee.eeeeeeeeeeeeeeeeeeeeeeeeeeeeee.....R
F.aaaaaaaaaaaaaaaaaaaaa....F.SSSSSSSS.SSSSS....................................R
F.aaaaaaaaaaaaaaaaaaaaa....F.SSSSSSSS.SSSSS....................................A
FFFFFFFFFFFFFFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
HHSSSSSRRRHSSSSSSSSRRRHSSSSSSSRRRHHHSSSSSRRRHSSSSS
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, the spinner and the caps of a button or the pill
S  fg=secondary -- times, captions, rates and the marks of idle and unknown
H  fg=secondary bold -- keys and column captions
B  bold -- the title
F  fg=accent -- the edges of the pane that holds focus
s  bg=selection.fill -- the chosen row
t  fg=secondary bg=selection.fill -- the quiet end of the chosen row
e  fg=error -- errors and what has failed
w  fg=warning -- warnings
a  fg=soft(accent) -- the fill of the chart
g  fg=success -- the mark of a running service
m  fg=success bg=selection.fill -- the mark of the chosen row
```

Under 69 columns the two minimums do not fit, and the program shows two screens in place of the split. At 40 the list is the first:

```wireframe 40x20 id=log-list-40
Logs  production          ⠋ Live  4m 12s
Lines   506  Errors  32  Rate  142 /min
╭──────────────────────────────────────╮
│▌ ● booking-api               60 /min │
│  ● worker                    64 /min │
│  ✘ billing                    failed │
│  ● search                    18 /min │
│  ○ cron                         idle │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│ Lines every 10 seconds               │
│ 25 ┈┈┈┈▂▁┈▁▂▄▃▂▃▅▆▄▃▄▅▇▆▄▅▅▇▆██▇▇ 24 │
│    ▆▅▆███▇███████████████████████    │
│  0 ██████████████████████████████    │
╰──────────────────────────────────────╯
↑↓ move · ⏎ open · q quit
```

```text
Callouts (40x20, 0-based):
1. r0 c22-c39  State -- at the right of the title
2. r3-r7 c1-c38  Services -- a [List](list.md): a mark, the name, the rate; its part of the ring is in `accent`
3. r14-r17 c1-c38  Chart -- a caption and a small [Chart](chart.md) with `area`: the lines of all services in each ten seconds, the last 24 of them
4. r19  Key legend -- Enter opens the chosen service's log
```

```text
── chars ──
Logs  production          ⠋ Live  4m 12s
Lines   506  Errors  32  Rate  142 /min
╭──────────────────────────────────────╮
│▌ ● booking-api               60 /min │
│  ● worker                    64 /min │
│  ✘ billing                    failed │
│  ● search                    18 /min │
│  ○ cron                         idle │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│ Lines every 10 seconds               │
│ 25 ┈┈┈┈▂▁┈▁▂▄▃▂▃▅▆▄▃▄▅▇▆▄▅▅▇▆██▇▇ 24 │
│    ▆▅▆███▇███████████████████████    │
│  0 ██████████████████████████████    │
╰──────────────────────────────────────╯
↑↓ move · ⏎ open · q quit
── style ──
BBBBSSSSSSSSSSSS..........A.......SS.SSS
SSSSSS.....SSSSSSSSSeeeSSSSSSS.....SSSS
FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF
FAsmssssssssssssssssssssssssssstttttttsF
F..g...........................SSSSSSS.F
F..e............................SSSSSS.F
F..g...........................SSSSSSS.F
F..S..............................SSSS.F
F......................................F
F......................................F
F......................................F
F......................................F
F......................................F
F......................................F
F.SSSSSSSSSSSSSSSSSSSSSS...............F
F.SS.RRRRaaRaaaaaaaaaaaaaaaaaaaaaaa.BB.F
F....aaaaaaaaaaaaaaaaaaaaaaaaaaaaaa....F
F..S.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaa....F
FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF
HHSSSSSRRRHSSSSSRRRHSSSSS
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, the spinner and the caps of a button or the pill
S  fg=secondary -- times, captions, rates and the marks of idle and unknown
H  fg=secondary bold -- keys and column captions
B  bold -- the title
F  fg=accent -- the edges of the pane that holds focus
s  bg=selection.fill -- the chosen row
t  fg=secondary bg=selection.fill -- the quiet end of the chosen row
e  fg=error -- errors and what has failed
a  fg=soft(accent) -- the fill of the chart
g  fg=success -- the mark of a running service
m  fg=success bg=selection.fill -- the mark of the chosen row
```

Enter opens the log of the chosen service, with a title that leads back. Its times are minutes and seconds, which leaves three more columns for the message:

```wireframe 40x20 id=log-40
‹ Services  booking-api           ⠋ Live
Lines   506  Errors  32  Rate  142 /min
╭──────────────────────────────────────╮
│ 04:55 · GET /v1/stock/118 200 3ms    │
│ 04:56 · POST /v1/orders 201 41ms     │
│ 04:57 ! retry 1 of 3: inventory…     │
│ 04:58 · GET /v1/orders/9931 200 9ms  │
│ 04:59 x inventory: connection…       │
│ 05:00 · GET /healthz 200 1ms         │
│ 05:01 · GET /v1/orders 200 12ms      │
│ 05:02 · GET /v1/orders 200 14ms      │
│ 05:03 · GET /v1/stock/118 200 3ms    │
│ 05:04 · POST /v1/orders 201 41ms     │
│ 05:05 ! retry 1 of 3: inventory…     │
│ 05:06 · GET /v1/orders/9931 200 9ms  │
│ 05:07 x inventory: connection…       │
│ 05:08 · GET /healthz 200 1ms         │
│ 05:09 · GET /v1/orders 200 12ms      █
╰──────────────────────────────────────╯
⇞ scroll · esc back · J/K page · q quit
```

```text
Callouts (40x20, 0-based):
1. r0 c0-c9  Back -- to the list, as Escape
2. r0 c12-c22  Title -- the service whose log this is
3. r3-r17 c2-c6  Time -- minutes and seconds: the hour gives its cells to the message
4. r3-r17 c8  Level -- one character: `·`, `!` or `x`
5. r17 c39  Mark -- on the ring
```

```text
── chars ──
‹ Services  booking-api           ⠋ Live
Lines   506  Errors  32  Rate  142 /min
╭──────────────────────────────────────╮
│ 04:55 · GET /v1/stock/118 200 3ms    │
│ 04:56 · POST /v1/orders 201 41ms     │
│ 04:57 ! retry 1 of 3: inventory…     │
│ 04:58 · GET /v1/orders/9931 200 9ms  │
│ 04:59 x inventory: connection…       │
│ 05:00 · GET /healthz 200 1ms         │
│ 05:01 · GET /v1/orders 200 12ms      │
│ 05:02 · GET /v1/orders 200 14ms      │
│ 05:03 · GET /v1/stock/118 200 3ms    │
│ 05:04 · POST /v1/orders 201 41ms     │
│ 05:05 ! retry 1 of 3: inventory…     │
│ 05:06 · GET /v1/orders/9931 200 9ms  │
│ 05:07 x inventory: connection…       │
│ 05:08 · GET /healthz 200 1ms         │
│ 05:09 · GET /v1/orders 200 12ms      █
╰──────────────────────────────────────╯
⇞ scroll · esc back · J/K page · q quit
── style ──
A.........BBBBBBBBBBBBB...........A
SSSSSS.....SSSSSSSSSeeeSSSSSSS.....SSSS
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
R.SSSSS.S..............................R
R.SSSSS.S..............................R
R.SSSSS.w..............................R
R.SSSSS.S..............................R
R.SSSSS.e.eeeeeeeeeeeeeeeeeeeeee.......R
R.SSSSS.S..............................R
R.SSSSS.S..............................R
R.SSSSS.S..............................R
R.SSSSS.S..............................R
R.SSSSS.S..............................R
R.SSSSS.w..............................R
R.SSSSS.S..............................R
R.SSSSS.e.eeeeeeeeeeeeeeeeeeeeee.......R
R.SSSSS.S..............................R
R.SSSSS.S..............................A
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
HSSSSSSSRRRHHHSSSSSRRRHHHSSSSSRRRHSSSSS
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, the spinner and the caps of a button or the pill
S  fg=secondary -- times, captions, rates and the marks of idle and unknown
H  fg=secondary bold -- keys and column captions
B  bold -- the title
e  fg=error -- errors and what has failed
w  fg=warning -- warnings
```

#### Its keys

| Key              | Where                | Effect                                                                            |
| ---------------- | -------------------- | --------------------------------------------------------------------------------- |
| Up, Down         | the list             | Chooses a service; the log follows the choice at once and shows its end           |
| Enter, Escape    | on two screens       | Opens the log; goes back to the list                                              |
| Shift-J, Shift-K | anywhere             | Moves the log down or up by its height less one row. The legend writes them `J/K` |
| F                | the log is let go    | Follows the end again, as a press on the pill                                     |
| Tab              | anywhere             | The list, then the divider, then the list                                         |
| Left, Right, `=` | the divider          | Moves it; puts it back                                                            |
| R                | the stream is closed | Tries again, as a press on the button                                             |
| Q                | anywhere             | Quits                                                                             |

The log is not a stop of Tab: a scroll never is. Shift-J and Shift-K reach it from the list, so a person reads the log without leaving the row they chose, and plain `j` and `k` stay the list's own. They move a page, since nobody reads back through a log one row at a time; the wheel moves it by single rows.

A button takes no focus, so the list keeps it when the stream fails, and R works from anywhere. The legend lists only the keys that do something now.

#### While it follows

Two seconds later two more lines have come in. Compare with the page at 80 columns above: every row of the log moved up by two, in the frame that brought the lines, and nothing else changed but the count and the head.

```wireframe 80x22 id=log-grown-80
Logs  production                                                  ⠋ Live  4m 14s
Lines   511   Errors  32   Rate  142 /min

╭──────────────────────────┬───────────────────────────────────────────────────╮
│▌ ● booking-api   60 /min │ 12:04:56 info  POST /v1/orders 201 41ms           │
│  ● worker        64 /min │ 12:04:57 warn  retry 1 of 3: inventory timed out… │
│  ✘ billing        failed │ 12:04:58 info  GET /v1/orders/9931 200 9ms        │
│  ● search        18 /min │ 12:04:59 error inventory: connection refused…     │
│  ○ cron             idle │ 12:05:00 info  GET /healthz 200 1ms               │
│                          │ 12:05:01 info  GET /v1/orders 200 12ms            │
│                          │ 12:05:02 info  GET /v1/orders 200 14ms            │
│                          │ 12:05:03 info  GET /v1/stock/118 200 3ms          │
│                          │ 12:05:04 info  POST /v1/orders 201 41ms           │
│                          │ 12:05:05 warn  retry 1 of 3: inventory timed out… │
│                          │ 12:05:06 info  GET /v1/orders/9931 200 9ms        │
│                          │ 12:05:07 error inventory: connection refused…     │
│ Lines every 10 seconds   │ 12:05:08 info  GET /healthz 200 1ms               │
│ ┈┈▂▁┈▂▄▃▅▆▄▃▅▇▆▅▇▆█▇▇ 24 │ 12:05:09 info  GET /v1/orders 200 12ms            │
│ ▆███▇████████████████    │ 12:05:10 info  GET /v1/orders 200 14ms            │
│ █████████████████████    │ 12:05:11 info  GET /v1/stock/118 200 3ms          █
╰──────────────────────────┴───────────────────────────────────────────────────╯
↑↓ move · ⇥ divider · ⇞ scroll · J/K page · q quit
```

```text
Callouts (80x22, 0-based):
1. r19 c29-c77  New line -- two lines came in; each row moved up by two
2. r1 c6-c10  Count -- `Lines` went up in the same frame, by the lines of every service
```

#### While it is let go

Shift-K has moved the log up by a page. The end is one press away, on the pill or on F:

```wireframe 80x22 id=log-back-80
Logs  production                                                  ⠋ Live  4m 12s
Lines   506   Errors  32   Rate  142 /min

╭──────────────────────────┬───────────────────────────────────────────────────╮
│▌ ● booking-api   60 /min │ 12:04:39 info  GET /v1/stock/118 200 3ms          │
│  ● worker        64 /min │ 12:04:40 info  POST /v1/orders 201 41ms           │
│  ✘ billing        failed │ 12:04:41 warn  retry 1 of 3: inventory timed out… │
│  ● search        18 /min │ 12:04:42 info  GET /v1/orders/9931 200 9ms        │
│  ○ cron             idle │ 12:04:43 error inventory: connection refused…     │
│                          │ 12:04:44 info  GET /healthz 200 1ms               │
│                          │ 12:04:45 info  GET /v1/orders 200 12ms            │
│                          │ 12:04:46 info  GET /v1/orders 200 14ms            │
│                          │ 12:04:47 info  GET /v1/stock/118 200 3ms          │
│                          │ 12:04:48 info  POST /v1/orders 201 41ms           │
│                          │ 12:04:49 warn  retry 1 of 3: inventory timed out… │
│                          │ 12:04:50 info  GET /v1/orders/9931 200 9ms        │
│ Lines every 10 seconds   │ 12:04:51 error inventory: connection refused…     │
│ ┈┈▂▁┈▂▄▃▅▆▄▃▅▇▆▅▇▆█▇▇ 24 │ 12:04:52 info  GET /healthz 200 1ms               │
│ ▆███▇████████████████    │ 12:04:53 info  GET /v1/orders 200 12ms            █
│ █████████████████████    │ 12:04:54 info  GET /v1/orders 200 14ms        ▐˅▌ │
╰──────────────────────────┴───────────────────────────────────────────────────╯
↑↓ move · ⇥ divider · ⇟ scroll · J/K page · f follow · q quit
```

```text
Callouts (80x22, 0-based):
1. r19 c75-c77  Pill -- the end is below; nothing has come in since
2. r18 c79  Mark -- above the bottom of the ring
3. r21  Key legend -- `f follow` is listed while the log is let go
```

```text
── chars ──
Logs  production                                                  ⠋ Live  4m 12s
Lines   506   Errors  32   Rate  142 /min

╭──────────────────────────┬───────────────────────────────────────────────────╮
│▌ ● booking-api   60 /min │ 12:04:39 info  GET /v1/stock/118 200 3ms          │
│  ● worker        64 /min │ 12:04:40 info  POST /v1/orders 201 41ms           │
│  ✘ billing        failed │ 12:04:41 warn  retry 1 of 3: inventory timed out… │
│  ● search        18 /min │ 12:04:42 info  GET /v1/orders/9931 200 9ms        │
│  ○ cron             idle │ 12:04:43 error inventory: connection refused…     │
│                          │ 12:04:44 info  GET /healthz 200 1ms               │
│                          │ 12:04:45 info  GET /v1/orders 200 12ms            │
│                          │ 12:04:46 info  GET /v1/orders 200 14ms            │
│                          │ 12:04:47 info  GET /v1/stock/118 200 3ms          │
│                          │ 12:04:48 info  POST /v1/orders 201 41ms           │
│                          │ 12:04:49 warn  retry 1 of 3: inventory timed out… │
│                          │ 12:04:50 info  GET /v1/orders/9931 200 9ms        │
│ Lines every 10 seconds   │ 12:04:51 error inventory: connection refused…     │
│ ┈┈▂▁┈▂▄▃▅▆▄▃▅▇▆▅▇▆█▇▇ 24 │ 12:04:52 info  GET /healthz 200 1ms               │
│ ▆███▇████████████████    │ 12:04:53 info  GET /v1/orders 200 12ms            █
│ █████████████████████    │ 12:04:54 info  GET /v1/orders 200 14ms        ▐˅▌ │
╰──────────────────────────┴───────────────────────────────────────────────────╯
↑↓ move · ⇥ divider · ⇟ scroll · J/K page · f follow · q quit
── style ──
BBBBSSSSSSSSSSSS..................................................A.......SS.SSS
SSSSSS.....SSSSSSSSSSeeeSSSSSSSS.....SSSS

FFFFFFFFFFFFFFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
FAsmssssssssssssssstttttttsF.SSSSSSSS.SSSSS....................................R
F..g...............SSSSSSS.F.SSSSSSSS.SSSSS....................................R
F..e................SSSSSS.F.SSSSSSSS.wwwww....................................R
F..g...............SSSSSSS.F.SSSSSSSS.SSSSS....................................R
F..S..................SSSS.F.SSSSSSSS.eeeee.eeeeeeeeeeeeeeeeeeeeeeeeeeeeee.....R
F..........................F.SSSSSSSS.SSSSS....................................R
F..........................F.SSSSSSSS.SSSSS....................................R
F..........................F.SSSSSSSS.SSSSS....................................R
F..........................F.SSSSSSSS.SSSSS....................................R
F..........................F.SSSSSSSS.SSSSS....................................R
F..........................F.SSSSSSSS.wwwww....................................R
F..........................F.SSSSSSSS.SSSSS....................................R
F.SSSSSSSSSSSSSSSSSSSSSS...F.SSSSSSSS.eeeee.eeeeeeeeeeeeeeeeeeeeeeeeeeeeee.....R
F.RRaaRaaaaaaaaaaaaaaaa.BB.F.SSSSSSSS.SSSSS....................................R
F.aaaaaaaaaaaaaaaaaaaaa....F.SSSSSSSS.SSSSS....................................A
F.aaaaaaaaaaaaaaaaaaaaa....F.SSSSSSSS.SSSSS................................APA.R
FFFFFFFFFFFFFFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
HHSSSSSRRRHSSSSSSSSRRRHSSSSSSSRRRHHHSSSSSRRRHSSSSSSSRRRHSSSSS
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, the spinner and the caps of a button or the pill
S  fg=secondary -- times, captions, rates and the marks of idle and unknown
H  fg=secondary bold -- keys and column captions
B  bold -- the title
F  fg=accent -- the edges of the pane that holds focus
P  fg=contrast bg=accent bold -- the label of a raised button or pill
s  bg=selection.fill -- the chosen row
t  fg=secondary bg=selection.fill -- the quiet end of the chosen row
e  fg=error -- errors and what has failed
w  fg=warning -- warnings
a  fg=soft(accent) -- the fill of the chart
g  fg=success -- the mark of a running service
m  fg=success bg=selection.fill -- the mark of the chosen row
```

A while later 38 lines have come in. The rows in sight are the rows that were in sight; the thumb has moved up, because the end is further away, and the pill counts. The thumb is one row already, so it does not get smaller.

```wireframe 80x22 id=log-back-grown-80
Logs  production                                                  ⠋ Live  4m 50s
Lines   595   Errors  37   Rate  142 /min

╭──────────────────────────┬───────────────────────────────────────────────────╮
│▌ ● booking-api   60 /min │ 12:04:39 info  GET /v1/stock/118 200 3ms          │
│  ● worker        64 /min │ 12:04:40 info  POST /v1/orders 201 41ms           │
│  ✘ billing        failed │ 12:04:41 warn  retry 1 of 3: inventory timed out… │
│  ● search        18 /min │ 12:04:42 info  GET /v1/orders/9931 200 9ms        │
│  ○ cron             idle │ 12:04:43 error inventory: connection refused…     │
│                          │ 12:04:44 info  GET /healthz 200 1ms               │
│                          │ 12:04:45 info  GET /v1/orders 200 12ms            │
│                          │ 12:04:46 info  GET /v1/orders 200 14ms            │
│                          │ 12:04:47 info  GET /v1/stock/118 200 3ms          │
│                          │ 12:04:48 info  POST /v1/orders 201 41ms           │
│                          │ 12:04:49 warn  retry 1 of 3: inventory timed out… │
│                          │ 12:04:50 info  GET /v1/orders/9931 200 9ms        │
│ Lines every 10 seconds   │ 12:04:51 error inventory: connection refused…     █
│ ▁▂▄▃▂▅▆▄▅▇▆▄▅▇█▇▇▆▇▆▇ 24 │ 12:04:52 info  GET /healthz 200 1ms               │
│ █████████████████████    │ 12:04:53 info  GET /v1/orders 200 12ms            │
│ █████████████████████    │ 12:04:54 info  GET /v1/orders 200▐˅ 38 new lines▌ │
╰──────────────────────────┴───────────────────────────────────────────────────╯
↑↓ move · ⇥ divider · ⇟ scroll · J/K page · f follow · q quit
```

```text
Callouts (80x22, 0-based):
1. r19  Pill -- 38 lines came in; the rows in sight are the same as before
2. r16 c79  Mark -- higher than before, since the end is further away
```

```text
── chars ──
Logs  production                                                  ⠋ Live  4m 50s
Lines   595   Errors  37   Rate  142 /min

╭──────────────────────────┬───────────────────────────────────────────────────╮
│▌ ● booking-api   60 /min │ 12:04:39 info  GET /v1/stock/118 200 3ms          │
│  ● worker        64 /min │ 12:04:40 info  POST /v1/orders 201 41ms           │
│  ✘ billing        failed │ 12:04:41 warn  retry 1 of 3: inventory timed out… │
│  ● search        18 /min │ 12:04:42 info  GET /v1/orders/9931 200 9ms        │
│  ○ cron             idle │ 12:04:43 error inventory: connection refused…     │
│                          │ 12:04:44 info  GET /healthz 200 1ms               │
│                          │ 12:04:45 info  GET /v1/orders 200 12ms            │
│                          │ 12:04:46 info  GET /v1/orders 200 14ms            │
│                          │ 12:04:47 info  GET /v1/stock/118 200 3ms          │
│                          │ 12:04:48 info  POST /v1/orders 201 41ms           │
│                          │ 12:04:49 warn  retry 1 of 3: inventory timed out… │
│                          │ 12:04:50 info  GET /v1/orders/9931 200 9ms        │
│ Lines every 10 seconds   │ 12:04:51 error inventory: connection refused…     █
│ ▁▂▄▃▂▅▆▄▅▇▆▄▅▇█▇▇▆▇▆▇ 24 │ 12:04:52 info  GET /healthz 200 1ms               │
│ █████████████████████    │ 12:04:53 info  GET /v1/orders 200 12ms            │
│ █████████████████████    │ 12:04:54 info  GET /v1/orders 200▐˅ 38 new lines▌ │
╰──────────────────────────┴───────────────────────────────────────────────────╯
↑↓ move · ⇥ divider · ⇟ scroll · J/K page · f follow · q quit
── style ──
BBBBSSSSSSSSSSSS..................................................A.......SS.SSS
SSSSSS.....SSSSSSSSSSeeeSSSSSSSS.....SSSS

FFFFFFFFFFFFFFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
FAsmssssssssssssssstttttttsF.SSSSSSSS.SSSSS....................................R
F..g...............SSSSSSS.F.SSSSSSSS.SSSSS....................................R
F..e................SSSSSS.F.SSSSSSSS.wwwww....................................R
F..g...............SSSSSSS.F.SSSSSSSS.SSSSS....................................R
F..S..................SSSS.F.SSSSSSSS.eeeee.eeeeeeeeeeeeeeeeeeeeeeeeeeeeee.....R
F..........................F.SSSSSSSS.SSSSS....................................R
F..........................F.SSSSSSSS.SSSSS....................................R
F..........................F.SSSSSSSS.SSSSS....................................R
F..........................F.SSSSSSSS.SSSSS....................................R
F..........................F.SSSSSSSS.SSSSS....................................R
F..........................F.SSSSSSSS.wwwww....................................R
F..........................F.SSSSSSSS.SSSSS....................................R
F.SSSSSSSSSSSSSSSSSSSSSS...F.SSSSSSSS.eeeee.eeeeeeeeeeeeeeeeeeeeeeeeeeeeee.....A
F.aaaaaaaaaaaaaaaaaaaaa.BB.F.SSSSSSSS.SSSSS....................................R
F.aaaaaaaaaaaaaaaaaaaaa....F.SSSSSSSS.SSSSS....................................R
F.aaaaaaaaaaaaaaaaaaaaa....F.SSSSSSSS.SSSSS...................APPPPPPPPPPPPPPA.R
FFFFFFFFFFFFFFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
HHSSSSSRRRHSSSSSSSSRRRHSSSSSSSRRRHHHSSSSSRRRHSSSSSSSRRRHSSSSS
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, the spinner and the caps of a button or the pill
S  fg=secondary -- times, captions, rates and the marks of idle and unknown
H  fg=secondary bold -- keys and column captions
B  bold -- the title
F  fg=accent -- the edges of the pane that holds focus
P  fg=contrast bg=accent bold -- the label of a raised button or pill
s  bg=selection.fill -- the chosen row
t  fg=secondary bg=selection.fill -- the quiet end of the chosen row
e  fg=error -- errors and what has failed
w  fg=warning -- warnings
a  fg=soft(accent) -- the fill of the chart
g  fg=success -- the mark of a running service
m  fg=success bg=selection.fill -- the mark of the chosen row
```

```wireframe 120x24 id=log-back-grown-120
Logs  production                                                                                          ⠋ Live  4m 50s
Lines   595   Errors  37   Rate  142 /min

╭───────────────────────────────────┬──────────────────────────────────────────────────────────────────────────────────╮
│▌ ● booking-api            60 /min │ 12:04:35 error inventory: connection refused 10.0.4.12:8443         trace 8f21d1 │
│  ● worker                 64 /min │ 12:04:36 info  GET /healthz 200 1ms                                 trace 8f21e7 │
│  ✘ billing                 failed │ 12:04:37 info  GET /v1/orders 200 12ms                              trace 8f21ea │
│  ● search                 18 /min │ 12:04:38 info  GET /v1/orders 200 14ms                              trace 8f21c0 │
│  ○ cron                      idle │ 12:04:39 info  GET /v1/stock/118 200 3ms                            trace 8f21c4 │
│                                   │ 12:04:40 info  POST /v1/orders 201 41ms                             trace 8f21d1 │
│                                   │ 12:04:41 warn  retry 1 of 3: inventory timed out after 2s           trace 8f21d1 │
│                                   │ 12:04:42 info  GET /v1/orders/9931 200 9ms                          trace 8f21e0 │
│                                   │ 12:04:43 error inventory: connection refused 10.0.4.12:8443         trace 8f21d1 │
│                                   │ 12:04:44 info  GET /healthz 200 1ms                                 trace 8f21e7 │
│                                   │ 12:04:45 info  GET /v1/orders 200 12ms                              trace 8f21ea │
│                                   │ 12:04:46 info  GET /v1/orders 200 14ms                              trace 8f21c0 │
│                                   │ 12:04:47 info  GET /v1/stock/118 200 3ms                            trace 8f21c4 │
│                                   │ 12:04:48 info  POST /v1/orders 201 41ms                             trace 8f21d1 █
│ Lines every 10 seconds            │ 12:04:49 warn  retry 1 of 3: inventory timed out after 2s           trace 8f21d1 │
│ 25 ▁┈▂▄▄▃▂▅▆▄▃▅▇▇▆▄▅▇▆█▇▇▇▆▇▆▇ 24 │ 12:04:50 info  GET /v1/orders/9931 200 9ms                          trace 8f21e0 │
│    █▇█████████████████████████    │ 12:04:51 error inventory: connection refused 10.0.4.12:8443         trace 8f21d1 │
│  0 ███████████████████████████    │ 12:04:52 info  GET /healthz 200 1ms                             ▐˅ 38 new lines▌ │
╰───────────────────────────────────┴──────────────────────────────────────────────────────────────────────────────────╯
↑↓ move · ⇥ divider · ⇟ scroll · J/K page · f follow · q quit
```

```text
Callouts (120x24, 0-based):
1. r21  Pill -- 38 lines came in; the rows in sight are the same as before
2. r17 c119  Mark -- higher than before, since the end is further away
```

```wireframe 40x20 id=log-back-grown-40
‹ Services  booking-api           ⠋ Live
Lines   595  Errors  37  Rate  142 /min
╭──────────────────────────────────────╮
│ 04:41 ! retry 1 of 3: inventory…     │
│ 04:42 · GET /v1/orders/9931 200 9ms  │
│ 04:43 x inventory: connection…       │
│ 04:44 · GET /healthz 200 1ms         │
│ 04:45 · GET /v1/orders 200 12ms      │
│ 04:46 · GET /v1/orders 200 14ms      │
│ 04:47 · GET /v1/stock/118 200 3ms    │
│ 04:48 · POST /v1/orders 201 41ms     │
│ 04:49 ! retry 1 of 3: inventory…     │
│ 04:50 · GET /v1/orders/9931 200 9ms  │
│ 04:51 x inventory: connection…       │
│ 04:52 · GET /healthz 200 1ms         █
│ 04:53 · GET /v1/orders 200 12ms      │
│ 04:54 · GET /v1/orders 200 14ms      │
│ 04:55 · GET /v1/stoc▐˅ 38 new lines▌ │
╰──────────────────────────────────────╯
esc back · J/K page · f follow · q quit
```

```text
Callouts (40x20, 0-based):
1. r17  Pill -- 38 lines came in; the rows in sight are the same as before
2. r14 c39  Mark -- higher than before, since the end is further away
```

#### With focus on the divider

```wireframe 80x22 id=log-divider-80
Logs  production                                                  ⠋ Live  4m 12s
Lines   506   Errors  32   Rate  142 /min

╭───────────────────── 34% ┳ 66% ──────────────────────────────────────────────╮
│▌ ● booking-api   60 /min ┃ 12:04:54 info  GET /v1/orders 200 14ms            │
│  ● worker        64 /min ┃ 12:04:55 info  GET /v1/stock/118 200 3ms          │
│  ✘ billing        failed ┃ 12:04:56 info  POST /v1/orders 201 41ms           │
│  ● search        18 /min ┃ 12:04:57 warn  retry 1 of 3: inventory timed out… │
│  ○ cron             idle ┃ 12:04:58 info  GET /v1/orders/9931 200 9ms        │
│                          ┃ 12:04:59 error inventory: connection refused…     │
│                          ┃ 12:05:00 info  GET /healthz 200 1ms               │
│                          ┃ 12:05:01 info  GET /v1/orders 200 12ms            │
│                          ⠿ 12:05:02 info  GET /v1/orders 200 14ms            │
│                          ┃ 12:05:03 info  GET /v1/stock/118 200 3ms          │
│                          ┃ 12:05:04 info  POST /v1/orders 201 41ms           │
│                          ┃ 12:05:05 warn  retry 1 of 3: inventory timed out… │
│ Lines every 10 seconds   ┃ 12:05:06 info  GET /v1/orders/9931 200 9ms        │
│ ┈┈▂▁┈▂▄▃▅▆▄▃▅▇▆▅▇▆█▇▇ 24 ┃ 12:05:07 error inventory: connection refused…     │
│ ▆███▇████████████████    ┃ 12:05:08 info  GET /healthz 200 1ms               │
│ █████████████████████    ┃ 12:05:09 info  GET /v1/orders 200 12ms            █
╰──────────────────────────┻───────────────────────────────────────────────────╯
←→ move · = reset · ⇥ list · ⇞ scroll · J/K page · q quit
```

```text
Callouts (80x22, 0-based):
1. r3-r20 c27  Divider -- it has focus: heavy, bold, with the shares of the two panes on the top edge
2. r4 c1-c26  Row -- the chosen service, quiet while focus is elsewhere
3. r21  Key legend -- the divider's keys
```

```text
── chars ──
Logs  production                                                  ⠋ Live  4m 12s
Lines   506   Errors  32   Rate  142 /min

╭───────────────────── 34% ┳ 66% ──────────────────────────────────────────────╮
│▌ ● booking-api   60 /min ┃ 12:04:54 info  GET /v1/orders 200 14ms            │
│  ● worker        64 /min ┃ 12:04:55 info  GET /v1/stock/118 200 3ms          │
│  ✘ billing        failed ┃ 12:04:56 info  POST /v1/orders 201 41ms           │
│  ● search        18 /min ┃ 12:04:57 warn  retry 1 of 3: inventory timed out… │
│  ○ cron             idle ┃ 12:04:58 info  GET /v1/orders/9931 200 9ms        │
│                          ┃ 12:04:59 error inventory: connection refused…     │
│                          ┃ 12:05:00 info  GET /healthz 200 1ms               │
│                          ┃ 12:05:01 info  GET /v1/orders 200 12ms            │
│                          ⠿ 12:05:02 info  GET /v1/orders 200 14ms            │
│                          ┃ 12:05:03 info  GET /v1/stock/118 200 3ms          │
│                          ┃ 12:05:04 info  POST /v1/orders 201 41ms           │
│                          ┃ 12:05:05 warn  retry 1 of 3: inventory timed out… │
│ Lines every 10 seconds   ┃ 12:05:06 info  GET /v1/orders/9931 200 9ms        │
│ ┈┈▂▁┈▂▄▃▅▆▄▃▅▇▆▅▇▆█▇▇ 24 ┃ 12:05:07 error inventory: connection refused…     │
│ ▆███▇████████████████    ┃ 12:05:08 info  GET /healthz 200 1ms               │
│ █████████████████████    ┃ 12:05:09 info  GET /v1/orders 200 12ms            █
╰──────────────────────────┻───────────────────────────────────────────────────╯
←→ move · = reset · ⇥ list · ⇞ scroll · J/K page · q quit
── style ──
BBBBSSSSSSSSSSSS..................................................A.......SS.SSS
SSSSSS.....SSSSSSSSSSeeeSSSSSSSS.....SSSS

RRRRRRRRRRRRRRRRRRRRRRGGGGGGGGGGGRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
RSiniiiiiiiiiiiiiiijjjjjjjiG.SSSSSSSS.SSSSS....................................R
R..g...............SSSSSSS.G.SSSSSSSS.SSSSS....................................R
R..e................SSSSSS.G.SSSSSSSS.SSSSS....................................R
R..g...............SSSSSSS.G.SSSSSSSS.wwwww....................................R
R..S..................SSSS.G.SSSSSSSS.SSSSS....................................R
R..........................G.SSSSSSSS.eeeee.eeeeeeeeeeeeeeeeeeeeeeeeeeeeee.....R
R..........................G.SSSSSSSS.SSSSS....................................R
R..........................G.SSSSSSSS.SSSSS....................................R
R..........................G.SSSSSSSS.SSSSS....................................R
R..........................G.SSSSSSSS.SSSSS....................................R
R..........................G.SSSSSSSS.SSSSS....................................R
R..........................G.SSSSSSSS.wwwww....................................R
R.SSSSSSSSSSSSSSSSSSSSSS...G.SSSSSSSS.SSSSS....................................R
R.RRaaRaaaaaaaaaaaaaaaa.BB.G.SSSSSSSS.eeeee.eeeeeeeeeeeeeeeeeeeeeeeeeeeeee.....R
R.aaaaaaaaaaaaaaaaaaaaa....G.SSSSSSSS.SSSSS....................................R
R.aaaaaaaaaaaaaaaaaaaaa....G.SSSSSSSS.SSSSS....................................A
RRRRRRRRRRRRRRRRRRRRRRRRRRRGRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
HHSSSSSRRRHSSSSSSRRRHSSSSSRRRHSSSSSSSRRRHHHSSSSSRRRHSSSSS
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, the spinner and the caps of a button or the pill
S  fg=secondary -- times, captions, rates and the marks of idle and unknown
H  fg=secondary bold -- keys and column captions
B  bold -- the title
G  fg=focus bold -- the divider with focus or in hand, and its tip
i  bg=selection.inactive -- the chosen row while focus is elsewhere
j  fg=secondary bg=selection.inactive -- its quiet end
e  fg=error -- errors and what has failed
w  fg=warning -- warnings
a  fg=soft(accent) -- the fill of the chart
g  fg=success -- the mark of a running service
n  fg=success bg=selection.inactive -- its mark while focus is elsewhere
```

#### Loading

The panes stand where they will stand, so nothing jumps when the first lines come. The head names the wait and counts it.

Three [skeletons](skeleton.md) stand for what is on its way, each a shape as that page draws it: `rows` with five rows for the services, `block` with three for the chart, and `text` with a line for each row of the log. The captions are known, so they are there. Each skeleton has its own band, and all of them are drawn at 2.4 seconds, as the head says. There is no list yet to hold focus, so nothing is a stop of Tab and the divider is drawn as one that cannot move.

```wireframe 80x22 id=log-loading-80
Logs  production                                              ⠋ Connecting  2.4s
Lines     –   Errors   –   Rate    – /min

╭──────────────────────────┬───────────────────────────────────────────────────╮
│  ▄ ▄▄▄▄▄▄         ▄▄▄▄▄▄ │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄   │
│  ▄ ▄▄▄▄           ▄▄▄▄▄▄ │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄       │
│  ▄ ▄▄▄▄▄▄▄        ▄▄▄▄▄▄ │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ │
│  ▄ ▄▄▄▄▄          ▄▄▄▄▄▄ │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄     │
│  ▄ ▄▄▄            ▄▄▄▄▄▄ │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄         │
│                          │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄   │
│                          │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄       │
│                          │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ │
│                          │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄     │
│                          │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄         │
│                          │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄   │
│                          │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄       │
│ Lines every 10 seconds   │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ │
│ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄     │
│ ████████████████████████ │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄         │
│ ████████████████████████ │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                       │
╰──────────────────────────┴───────────────────────────────────────────────────╯
q quit
```

```text
Callouts (80x22, 0-based):
1. r0  Head -- a spinner that names the work, and how long it has taken
2. r1  Strip -- the labels stand; no count is known yet
3. r4-r8 c3-c26  Services -- a [Skeleton](skeleton.md) of the shape `rows`, five of them
4. r16-r19 c1-c26  Chart -- its caption, and a skeleton of the shape `block`
5. r3-r20 c27  Divider -- in `disabled`: there is no list yet to give focus back to
6. r4-r19 c29-c77  Log -- a skeleton of the shape `text`, a line for each row
7. r21  Key legend -- there is nothing to choose yet
```

```text
── chars ──
Logs  production                                              ⠋ Connecting  2.4s
Lines     –   Errors   –   Rate    – /min

╭──────────────────────────┬───────────────────────────────────────────────────╮
│  ▄ ▄▄▄▄▄▄         ▄▄▄▄▄▄ │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄   │
│  ▄ ▄▄▄▄           ▄▄▄▄▄▄ │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄       │
│  ▄ ▄▄▄▄▄▄▄        ▄▄▄▄▄▄ │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ │
│  ▄ ▄▄▄▄▄          ▄▄▄▄▄▄ │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄     │
│  ▄ ▄▄▄            ▄▄▄▄▄▄ │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄         │
│                          │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄   │
│                          │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄       │
│                          │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ │
│                          │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄     │
│                          │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄         │
│                          │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄   │
│                          │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄       │
│ Lines every 10 seconds   │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ │
│ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄     │
│ ████████████████████████ │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄         │
│ ████████████████████████ │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                       │
╰──────────────────────────┴───────────────────────────────────────────────────╯
q quit
── style ──
BBBBSSSSSSSSSSSS..............................................A.............SSSS
SSSSSS.....SSSSSSSSSS...SSSSSSSS....SSSSS

RRRRRRRRRRRRRRRRRRRRRRRRRRRDRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
R..R.RRRRNN.........NNNNNN.D.NNNRRRRRRRRNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNN...R
R..R.RRRR...........NNNNNN.D.NNNRRRRRRRRNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNN.......R
R..R.RRRRNNN........NNNNNN.D.NNNRRRRRRRRNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNN.R
R..R.RRRRN..........NNNNNN.D.NNNRRRRRRRRNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNN.....R
R..R.RRR............NNNNNN.D.NNNRRRRRRRRNNNNNNNNNNNNNNNNNNNNNNNNNNNNNN.........R
R..........................D.NNNRRRRRRRRNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNN...R
R..........................D.NNNRRRRRRRRNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNN.......R
R..........................D.NNNRRRRRRRRNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNN.R
R..........................D.NNNRRRRRRRRNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNN.....R
R..........................D.NNNRRRRRRRRNNNNNNNNNNNNNNNNNNNNNNNNNNNNNN.........R
R..........................D.NNNRRRRRRRRNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNN...R
R..........................D.NNNRRRRRRRRNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNN.......R
R.SSSSSSSSSSSSSSSSSSSSSS...D.NNNRRRRRRRRNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNN.R
R.RRRRRRNNNNNNNNNNNNNNNNNN.D.NNNRRRRRRRRNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNN.....R
R.RRRRRRNNNNNNNNNNNNNNNNNN.D.NNNRRRRRRRRNNNNNNNNNNNNNNNNNNNNNNNNNNNNNN.........R
R.RRRRRRNNNNNNNNNNNNNNNNNN.D.NNNRRRRRRRRNNNNNNNNNNNNNNNN.......................R
RRRRRRRRRRRRRRRRRRRRRRRRRRRDRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
HSSSSS
── legend ──
.  default
R  fg=border -- rings, dividers, tracks and the band of a skeleton
N  fg=off.fill -- the blocks of a skeleton
A  fg=accent -- the thumb, the spinner and the caps of a button or the pill
S  fg=secondary -- times, captions, rates and the marks of idle and unknown
H  fg=secondary bold -- keys and column captions
B  bold -- the title
D  fg=disabled -- a divider that cannot move
```

```wireframe 120x24 id=log-loading-120
Logs  production                                                                                      ⠋ Connecting  2.4s
Lines     –   Errors   –   Rate    – /min

╭───────────────────────────────────┬──────────────────────────────────────────────────────────────────────────────────╮
│  ▄ ▄▄▄▄▄▄▄▄▄▄              ▄▄▄▄▄▄ │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄     │
│  ▄ ▄▄▄▄▄▄▄                 ▄▄▄▄▄▄ │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄           │
│  ▄ ▄▄▄▄▄▄▄▄▄▄▄▄            ▄▄▄▄▄▄ │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ │
│  ▄ ▄▄▄▄▄▄▄▄▄               ▄▄▄▄▄▄ │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄        │
│  ▄ ▄▄▄▄▄▄                  ▄▄▄▄▄▄ │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄              │
│                                   │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄     │
│                                   │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄           │
│                                   │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ │
│                                   │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄        │
│                                   │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄              │
│                                   │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄     │
│                                   │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄           │
│                                   │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ │
│                                   │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄        │
│ Lines every 10 seconds            │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄              │
│ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄     │
│ █████████████████████████████████ │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄           │
│ █████████████████████████████████ │ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                     │
╰───────────────────────────────────┴──────────────────────────────────────────────────────────────────────────────────╯
q quit
```

```text
Callouts (120x24, 0-based):
1. r0  Head -- a spinner that names the work, and how long it has taken
2. r1  Strip -- the labels stand; no count is known yet
3. r4-r8 c3-c35  Services -- a [Skeleton](skeleton.md) of the shape `rows`, five of them
4. r18-r21 c1-c35  Chart -- its caption, and a skeleton of the shape `block`
5. r3-r22 c36  Divider -- in `disabled`: there is no list yet to give focus back to
6. r4-r21 c38-c117  Log -- a skeleton of the shape `text`, a line for each row
7. r23  Key legend -- there is nothing to choose yet
```

On two screens the list comes first. The other drawing is a page that was opened on a service:

```wireframe 40x20 id=log-loading-list-40
Logs  production      ⠋ Connecting  2.4s
Lines     –  Errors   –  Rate    – /min
╭──────────────────────────────────────╮
│  ▄ ▄▄▄▄▄▄▄▄▄▄▄▄               ▄▄▄▄▄▄ │
│  ▄ ▄▄▄▄▄▄▄▄▄                  ▄▄▄▄▄▄ │
│  ▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄             ▄▄▄▄▄▄ │
│  ▄ ▄▄▄▄▄▄▄▄▄▄                 ▄▄▄▄▄▄ │
│  ▄ ▄▄▄▄▄▄▄                    ▄▄▄▄▄▄ │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│ Lines every 10 seconds               │
│ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ │
│ ████████████████████████████████████ │
│ ████████████████████████████████████ │
╰──────────────────────────────────────╯
q quit
```

```text
Callouts (40x20, 0-based):
1. r3-r7 c3-c37  Services -- a skeleton of the shape `rows`
2. r14-r17 c1-c38  Chart -- its caption, and a skeleton of the shape `block`
```

```wireframe 40x20 id=log-loading-40
‹ Services  booking-api     ⠋ Connecting
Lines     –  Errors   –  Rate    – /min
╭──────────────────────────────────────╮
│ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄   │
│ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄      │
│ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ │
│ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄    │
│ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄       │
│ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄   │
│ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄      │
│ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ │
│ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄    │
│ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄       │
│ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄   │
│ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄      │
│ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄ │
│ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄    │
│ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                 │
╰──────────────────────────────────────╯
esc back · q quit
```

```text
Callouts (40x20, 0-based):
1. r0  Head -- a spinner that names the work, and how long it has taken
2. r1  Strip -- the labels stand; no count is known yet
3. r3-r17 c2-c37  Log -- a skeleton of the shape `text`, a line for each row
4. r19  Key legend -- there is nothing to choose yet
```

#### Empty

The stream is open and the chosen service has written nothing. The other panes go on as before.

```wireframe 80x22 id=log-empty-80
Logs  production                                                  ⠋ Live  4m 12s
Lines   506   Errors  32   Rate  142 /min

╭──────────────────────────┬───────────────────────────────────────────────────╮
│  ● booking-api   60 /min │                                                   │
│  ● worker        64 /min │                                                   │
│  ✘ billing        failed │                                                   │
│  ● search        18 /min │                                                   │
│▌ ○ cron             idle │                                                   │
│                          │                         ⌸                         │
│                          │                                                   │
│                          │                   No lines yet                    │
│                          │           cron runs at 13:00 and writes           │
│                          │               its first line then.                │
│                          │                                                   │
│                          │                                                   │
│ Lines every 10 seconds   │                                                   │
│ ┈┈▂▁┈▂▄▃▅▆▄▃▅▇▆▅▇▆█▇▇ 24 │                                                   │
│ ▆███▇████████████████    │                                                   │
│ █████████████████████    │                                                   │
╰──────────────────────────┴───────────────────────────────────────────────────╯
↑↓ move · ⇥ divider · q quit
```

```text
Callouts (80x22, 0-based):
1. r9-r13 c29-c77  Empty -- an [Empty](empty.md): what is missing and when it comes; no button, since nothing here fixes it
```

```text
── chars ──
Logs  production                                                  ⠋ Live  4m 12s
Lines   506   Errors  32   Rate  142 /min

╭──────────────────────────┬───────────────────────────────────────────────────╮
│  ● booking-api   60 /min │                                                   │
│  ● worker        64 /min │                                                   │
│  ✘ billing        failed │                                                   │
│  ● search        18 /min │                                                   │
│▌ ○ cron             idle │                                                   │
│                          │                         ⌸                         │
│                          │                                                   │
│                          │                   No lines yet                    │
│                          │           cron runs at 13:00 and writes           │
│                          │               its first line then.                │
│                          │                                                   │
│                          │                                                   │
│ Lines every 10 seconds   │                                                   │
│ ┈┈▂▁┈▂▄▃▅▆▄▃▅▇▆▅▇▆█▇▇ 24 │                                                   │
│ ▆███▇████████████████    │                                                   │
│ █████████████████████    │                                                   │
╰──────────────────────────┴───────────────────────────────────────────────────╯
↑↓ move · ⇥ divider · q quit
── style ──
BBBBSSSSSSSSSSSS..................................................A.......SS.SSS
SSSSSS.....SSSSSSSSSSeeeSSSSSSSS.....SSSS

FFFFFFFFFFFFFFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
F..g...............SSSSSSS.F...................................................R
F..g...............SSSSSSS.F...................................................R
F..e................SSSSSS.F...................................................R
F..g...............SSSSSSS.F...................................................R
FAstssssssssssssssssssttttsF...................................................R
F..........................F.........................S.........................R
F..........................F...................................................R
F..........................F...................BBBBBBBBBBBB....................R
F..........................F...........SSSSSSSSSSSSSSSSSSSSSSSSSSSSS...........R
F..........................F...............SSSSSSSSSSSSSSSSSSSS................R
F..........................F...................................................R
F..........................F...................................................R
F.SSSSSSSSSSSSSSSSSSSSSS...F...................................................R
F.RRaaRaaaaaaaaaaaaaaaa.BB.F...................................................R
F.aaaaaaaaaaaaaaaaaaaaa....F...................................................R
F.aaaaaaaaaaaaaaaaaaaaa....F...................................................R
FFFFFFFFFFFFFFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
HHSSSSSRRRHSSSSSSSSRRRHSSSSS
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, the spinner and the caps of a button or the pill
S  fg=secondary -- times, captions, rates and the marks of idle and unknown
H  fg=secondary bold -- keys and column captions
B  bold -- the title
F  fg=accent -- the edges of the pane that holds focus
s  bg=selection.fill -- the chosen row
t  fg=secondary bg=selection.fill -- the quiet end of the chosen row
e  fg=error -- errors and what has failed
a  fg=soft(accent) -- the fill of the chart
g  fg=success -- the mark of a running service
```

```wireframe 120x24 id=log-empty-120
Logs  production                                                                                          ⠋ Live  4m 12s
Lines   506   Errors  32   Rate  142 /min

╭───────────────────────────────────┬──────────────────────────────────────────────────────────────────────────────────╮
│  ● booking-api            60 /min │                                                                                  │
│  ● worker                 64 /min │                                                                                  │
│  ✘ billing                 failed │                                                                                  │
│  ● search                 18 /min │                                                                                  │
│▌ ○ cron                      idle │                                                                                  │
│                                   │                                                                                  │
│                                   │                                        ⌸                                         │
│                                   │                                                                                  │
│                                   │                                   No lines yet                                   │
│                                   │                          cron runs at 13:00 and writes                           │
│                                   │                              its first line then.                                │
│                                   │                                                                                  │
│                                   │                                                                                  │
│                                   │                                                                                  │
│ Lines every 10 seconds            │                                                                                  │
│ 25 ┈┈┈▂▁▁┈▂▄▃▂▅▆▅▄▃▅▇▆▄▅▇▇▆█▇▇ 24 │                                                                                  │
│    ▆▅████▇████████████████████    │                                                                                  │
│  0 ███████████████████████████    │                                                                                  │
╰───────────────────────────────────┴──────────────────────────────────────────────────────────────────────────────────╯
↑↓ move · ⇥ divider · q quit
```

```text
Callouts (120x24, 0-based):
1. r10-r14 c38-c117  Empty -- an [Empty](empty.md): what is missing and when it comes; no button, since nothing here fixes it
```

```wireframe 40x20 id=log-empty-40
‹ Services  cron                  ⠋ Live
Lines   506  Errors  32  Rate  142 /min
╭──────────────────────────────────────╮
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                  ⌸                   │
│                                      │
│             No lines yet             │
│    cron runs at 13:00 and writes     │
│        its first line then.          │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
╰──────────────────────────────────────╯
esc back · q quit
```

```text
Callouts (40x20, 0-based):
1. r8-r12 c2-c37  Empty -- an [Empty](empty.md): what is missing and when it comes; no button, since nothing here fixes it
```

#### Error

The stream could not be opened, so there is no line to show and nothing is known of the services. The list keeps focus and still chooses.

```wireframe 80x22 id=log-error-80
Logs  production                                                ✘ Offline  12.3s
Lines     –   Errors   –   Rate    – /min

╭──────────────────────────┬───────────────────────────────────────────────────╮
│▌ ? booking-api         – │                                                   │
│  ? worker              – │                                                   │
│  ? billing             – │                                                   │
│  ? search              – │                                                   │
│  ? cron                – │                         ✘                         │
│                          │                                                   │
│                          │              Could not open the log               │
│                          │               connect ECONNREFUSED                │
│                          │                logs.internal:443                  │
│                          │                                                   │
│                          │                    ▐Retry  r▌                     │
│                          │                                                   │
│ Lines every 10 seconds   │                                                   │
│ No data                  │                                                   │
│                          │                                                   │
│                          │                                                   │
╰──────────────────────────┴───────────────────────────────────────────────────╯
↑↓ move · ⇥ divider · q quit
```

```text
Callouts (80x22, 0-based):
1. r0  Head -- `✘ Offline`, and for how long
2. r8-r14 c29-c77  Error -- an [Empty](empty.md) in the `error` tone: what failed, the tool's own message, and a button that `r` presses from anywhere
3. r4-r8 c1-c26  Services -- the list keeps focus; each service has `?` and no rate, since nothing is known of it
```

```text
── chars ──
Logs  production                                                ✘ Offline  12.3s
Lines     –   Errors   –   Rate    – /min

╭──────────────────────────┬───────────────────────────────────────────────────╮
│▌ ? booking-api         – │                                                   │
│  ? worker              – │                                                   │
│  ? billing             – │                                                   │
│  ? search              – │                                                   │
│  ? cron                – │                         ✘                         │
│                          │                                                   │
│                          │              Could not open the log               │
│                          │               connect ECONNREFUSED                │
│                          │                logs.internal:443                  │
│                          │                                                   │
│                          │                    ▐Retry  r▌                     │
│                          │                                                   │
│ Lines every 10 seconds   │                                                   │
│ No data                  │                                                   │
│                          │                                                   │
│                          │                                                   │
╰──────────────────────────┴───────────────────────────────────────────────────╯
↑↓ move · ⇥ divider · q quit
── style ──
BBBBSSSSSSSSSSSS................................................e..........SSSSS
SSSSSS.....SSSSSSSSSS...SSSSSSSS....SSSSS

FFFFFFFFFFFFFFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
FAstssssssssssssssssssssstsF...................................................R
F..S.....................S.F...................................................R
F..S.....................S.F...................................................R
F..S.....................S.F...................................................R
F..S.....................S.F.........................e.........................R
F..........................F...................................................R
F..........................F..............BBBBBBBBBBBBBBBBBBBBBB...............R
F..........................F...............SSSSSSSSSSSSSSSSSSSS................R
F..........................F................SSSSSSSSSSSSSSSSS..................R
F..........................F...................................................R
F..........................F....................APPPPPQQQA.....................R
F..........................F...................................................R
F.SSSSSSSSSSSSSSSSSSSSSS...F...................................................R
F.SSSSSSS..................F...................................................R
F..........................F...................................................R
F..........................F...................................................R
FFFFFFFFFFFFFFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
HHSSSSSRRRHSSSSSSSSRRRHSSSSS
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, the spinner and the caps of a button or the pill
S  fg=secondary -- times, captions, rates and the marks of idle and unknown
H  fg=secondary bold -- keys and column captions
B  bold -- the title
F  fg=accent -- the edges of the pane that holds focus
P  fg=contrast bg=accent bold -- the label of a raised button or pill
Q  fg=contrast bg=accent -- its key
s  bg=selection.fill -- the chosen row
t  fg=secondary bg=selection.fill -- the quiet end of the chosen row
e  fg=error -- errors and what has failed
```

```wireframe 120x24 id=log-error-120
Logs  production                                                                                        ✘ Offline  12.3s
Lines     –   Errors   –   Rate    – /min

╭───────────────────────────────────┬──────────────────────────────────────────────────────────────────────────────────╮
│▌ ? booking-api                  – │                                                                                  │
│  ? worker                       – │                                                                                  │
│  ? billing                      – │                                                                                  │
│  ? search                       – │                                                                                  │
│  ? cron                         – │                                                                                  │
│                                   │                                        ✘                                         │
│                                   │                                                                                  │
│                                   │                              Could not open the log                              │
│                                   │                               connect ECONNREFUSED                               │
│                                   │                                logs.internal:443                                 │
│                                   │                                                                                  │
│                                   │                                    ▐Retry  r▌                                    │
│                                   │                                                                                  │
│                                   │                                                                                  │
│ Lines every 10 seconds            │                                                                                  │
│ No data                           │                                                                                  │
│                                   │                                                                                  │
│                                   │                                                                                  │
╰───────────────────────────────────┴──────────────────────────────────────────────────────────────────────────────────╯
↑↓ move · ⇥ divider · q quit
```

```text
Callouts (120x24, 0-based):
1. r0  Head -- `✘ Offline`, and for how long
2. r9-r15 c38-c117  Error -- an [Empty](empty.md) in the `error` tone: what failed, the tool's own message, and a button that `r` presses from anywhere
3. r4-r8 c1-c35  Services -- the list keeps focus; each service has `?` and no rate, since nothing is known of it
```

On two screens the message stands under the list, where the person is:

```wireframe 40x20 id=log-error-list-40
Logs  production        ✘ Offline  12.3s
Lines     –  Errors   –  Rate    – /min
╭──────────────────────────────────────╮
│▌ ? booking-api                     – │
│  ? worker                          – │
│  ? billing                         – │
│  ? search                          – │
│  ? cron                            – │
│                                      │
│        Could not open the log        │
│         connect ECONNREFUSED         │
│          logs.internal:443           │
│              ▐Retry  r▌              │
│                                      │
│ Lines every 10 seconds               │
│ No data                              │
│                                      │
│                                      │
╰──────────────────────────────────────╯
↑↓ move · ⏎ open · q quit
```

```text
Callouts (40x20, 0-based):
1. r3-r7 c1-c38  Services -- `?` and no rate
2. r9-r12  Error -- the same message under the list, without its icon; `r` presses the button
```

```wireframe 40x20 id=log-error-40
‹ Services  booking-api        ✘ Offline
Lines     –  Errors   –  Rate    – /min
╭──────────────────────────────────────╮
│                                      │
│                                      │
│                                      │
│                                      │
│                  ✘                   │
│                                      │
│        Could not open the log        │
│         connect ECONNREFUSED         │
│          logs.internal:443           │
│                                      │
│              ▐Retry  r▌              │
│                                      │
│                                      │
│                                      │
│                                      │
╰──────────────────────────────────────╯
esc back · q quit
```

```text
Callouts (40x20, 0-based):
1. r0  Head -- `✘ Offline`, and for how long
2. r7-r13 c2-c37  Error -- an [Empty](empty.md) in the `error` tone: what failed, the tool's own message, and a button that `r` presses from anywhere
```

When the stream closes after lines have come, the lines stay: they are what the person came to read. The failure is the last line of the log. The services are unknown from then on, and the counts and the chart keep what they had.

```wireframe 80x22 id=log-lost-80
Logs  production                                                ✘ Offline  12.3s
Lines   506   Errors  32   Rate    – /min

╭──────────────────────────┬───────────────────────────────────────────────────╮
│▌ ? booking-api         – │ 12:04:55 info  GET /v1/stock/118 200 3ms          │
│  ? worker              – │ 12:04:56 info  POST /v1/orders 201 41ms           │
│  ? billing             – │ 12:04:57 warn  retry 1 of 3: inventory timed out… │
│  ? search              – │ 12:04:58 info  GET /v1/orders/9931 200 9ms        │
│  ? cron                – │ 12:04:59 error inventory: connection refused…     │
│                          │ 12:05:00 info  GET /healthz 200 1ms               │
│                          │ 12:05:01 info  GET /v1/orders 200 12ms            │
│                          │ 12:05:02 info  GET /v1/orders 200 14ms            │
│                          │ 12:05:03 info  GET /v1/stock/118 200 3ms          │
│                          │ 12:05:04 info  POST /v1/orders 201 41ms           │
│                          │ 12:05:05 warn  retry 1 of 3: inventory timed out… │
│                          │ 12:05:06 info  GET /v1/orders/9931 200 9ms        │
│ Lines every 10 seconds   │ 12:05:07 error inventory: connection refused…     │
│ ┈┈▂▁┈▂▄▃▅▆▄▃▅▇▆▅▇▆█▇▇ 24 │ 12:05:08 info  GET /healthz 200 1ms               │
│ ▆███▇████████████████    │ 12:05:09 info  GET /v1/orders 200 12ms            │
│ █████████████████████    │ ✘ The stream closed.  ▐Retry  r▌                  █
╰──────────────────────────┴───────────────────────────────────────────────────╯
↑↓ move · ⇥ divider · ⇞ scroll · J/K page · q quit
```

```text
Callouts (80x22, 0-based):
1. r19 c29-c77  Last row -- a line of the log itself: what happened, and the button that fixes it
2. r4-r8 c1-c26  Services -- the list keeps focus; each has `?` and no rate
```

```text
── chars ──
Logs  production                                                ✘ Offline  12.3s
Lines   506   Errors  32   Rate    – /min

╭──────────────────────────┬───────────────────────────────────────────────────╮
│▌ ? booking-api         – │ 12:04:55 info  GET /v1/stock/118 200 3ms          │
│  ? worker              – │ 12:04:56 info  POST /v1/orders 201 41ms           │
│  ? billing             – │ 12:04:57 warn  retry 1 of 3: inventory timed out… │
│  ? search              – │ 12:04:58 info  GET /v1/orders/9931 200 9ms        │
│  ? cron                – │ 12:04:59 error inventory: connection refused…     │
│                          │ 12:05:00 info  GET /healthz 200 1ms               │
│                          │ 12:05:01 info  GET /v1/orders 200 12ms            │
│                          │ 12:05:02 info  GET /v1/orders 200 14ms            │
│                          │ 12:05:03 info  GET /v1/stock/118 200 3ms          │
│                          │ 12:05:04 info  POST /v1/orders 201 41ms           │
│                          │ 12:05:05 warn  retry 1 of 3: inventory timed out… │
│                          │ 12:05:06 info  GET /v1/orders/9931 200 9ms        │
│ Lines every 10 seconds   │ 12:05:07 error inventory: connection refused…     │
│ ┈┈▂▁┈▂▄▃▅▆▄▃▅▇▆▅▇▆█▇▇ 24 │ 12:05:08 info  GET /healthz 200 1ms               │
│ ▆███▇████████████████    │ 12:05:09 info  GET /v1/orders 200 12ms            │
│ █████████████████████    │ ✘ The stream closed.  ▐Retry  r▌                  █
╰──────────────────────────┴───────────────────────────────────────────────────╯
↑↓ move · ⇥ divider · ⇞ scroll · J/K page · q quit
── style ──
BBBBSSSSSSSSSSSS................................................e..........SSSSS
SSSSSS.....SSSSSSSSSSeeeSSSSSSSS....SSSSS

FFFFFFFFFFFFFFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
FAstssssssssssssssssssssstsF.SSSSSSSS.SSSSS....................................R
F..S.....................S.F.SSSSSSSS.SSSSS....................................R
F..S.....................S.F.SSSSSSSS.wwwww....................................R
F..S.....................S.F.SSSSSSSS.SSSSS....................................R
F..S.....................S.F.SSSSSSSS.eeeee.eeeeeeeeeeeeeeeeeeeeeeeeeeeeee.....R
F..........................F.SSSSSSSS.SSSSS....................................R
F..........................F.SSSSSSSS.SSSSS....................................R
F..........................F.SSSSSSSS.SSSSS....................................R
F..........................F.SSSSSSSS.SSSSS....................................R
F..........................F.SSSSSSSS.SSSSS....................................R
F..........................F.SSSSSSSS.wwwww....................................R
F..........................F.SSSSSSSS.SSSSS....................................R
F.SSSSSSSSSSSSSSSSSSSSSS...F.SSSSSSSS.eeeee.eeeeeeeeeeeeeeeeeeeeeeeeeeeeee.....R
F.RRaaRaaaaaaaaaaaaaaaa.BB.F.SSSSSSSS.SSSSS....................................R
F.aaaaaaaaaaaaaaaaaaaaa....F.SSSSSSSS.SSSSS....................................R
F.aaaaaaaaaaaaaaaaaaaaa....F.e.....................APPPPPQQQA..................A
FFFFFFFFFFFFFFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
HHSSSSSRRRHSSSSSSSSRRRHSSSSSSSRRRHHHSSSSSRRRHSSSSS
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, the spinner and the caps of a button or the pill
S  fg=secondary -- times, captions, rates and the marks of idle and unknown
H  fg=secondary bold -- keys and column captions
B  bold -- the title
F  fg=accent -- the edges of the pane that holds focus
P  fg=contrast bg=accent bold -- the label of a raised button or pill
Q  fg=contrast bg=accent -- its key
s  bg=selection.fill -- the chosen row
t  fg=secondary bg=selection.fill -- the quiet end of the chosen row
e  fg=error -- errors and what has failed
w  fg=warning -- warnings
a  fg=soft(accent) -- the fill of the chart
```

#### The page in ASCII and without colour

The log is let go, 38 lines later:

```wireframe 80x22 id=log-ascii-80
Logs  production                                                  | Live  4m 50s
Lines   595   Errors  37   Rate  142 /min

+--------------------------+---------------------------------------------------+
|> * booking-api   60 /min | 12:04:39 info  GET /v1/stock/118 200 3ms          |
|  * worker        64 /min | 12:04:40 info  POST /v1/orders 201 41ms           |
|  x billing        failed | 12:04:41 warn  retry 1 of 3: inventory timed out~ |
|  * search        18 /min | 12:04:42 info  GET /v1/orders/9931 200 9ms        |
|  o cron             idle | 12:04:43 error inventory: connection refused~     |
|                          | 12:04:44 info  GET /healthz 200 1ms               |
|                          | 12:04:45 info  GET /v1/orders 200 12ms            |
|                          | 12:04:46 info  GET /v1/orders 200 14ms            |
|                          | 12:04:47 info  GET /v1/stock/118 200 3ms          |
|                          | 12:04:48 info  POST /v1/orders 201 41ms           |
|                          | 12:04:49 warn  retry 1 of 3: inventory timed out~ |
|                          | 12:04:50 info  GET /v1/orders/9931 200 9ms        |
| Lines every 10 seconds   | 12:04:51 error inventory: connection refused~     #
| ..#..################ 24 | 12:04:52 info  GET /healthz 200 1ms               |
| #####################    | 12:04:53 info  GET /v1/orders 200 12ms            |
| #####################    | 12:04:54 info  GET /v1/orders 200[v 38 new lines] |
+--------------------------+---------------------------------------------------+
up/down move | tab divider | pgdn scroll | J/K page | f follow | q quit
```

```text
Callouts (80x22, 0-based):
1. r4-r8 c3  Marks -- `*` running, `x` failed, `o` idle
2. r0 c66  Spinner -- it turns here and nowhere else
```

```wireframe 80x22 id=log-mono-80
Logs  production                                                  ⠋ Live  4m 12s
Lines   506   Errors  32   Rate  142 /min

╭──────────────────────────┬───────────────────────────────────────────────────╮
│▌ ● booking-api   60 /min │ 12:04:54 info  GET /v1/orders 200 14ms            │
│  ● worker        64 /min │ 12:04:55 info  GET /v1/stock/118 200 3ms          │
│  ✘ billing        failed │ 12:04:56 info  POST /v1/orders 201 41ms           │
│  ● search        18 /min │ 12:04:57 warn  retry 1 of 3: inventory timed out… │
│  ○ cron             idle │ 12:04:58 info  GET /v1/orders/9931 200 9ms        │
│                          │ 12:04:59 error inventory: connection refused…     │
│                          │ 12:05:00 info  GET /healthz 200 1ms               │
│                          │ 12:05:01 info  GET /v1/orders 200 12ms            │
│                          │ 12:05:02 info  GET /v1/orders 200 14ms            │
│                          │ 12:05:03 info  GET /v1/stock/118 200 3ms          │
│                          │ 12:05:04 info  POST /v1/orders 201 41ms           │
│                          │ 12:05:05 warn  retry 1 of 3: inventory timed out… │
│ Lines every 10 seconds   │ 12:05:06 info  GET /v1/orders/9931 200 9ms        │
│ ┈┈▂▁┈▂▄▃▅▆▄▃▅▇▆▅▇▆█▇▇ 24 │ 12:05:07 error inventory: connection refused…     │
│ ▆███▇████████████████    │ 12:05:08 info  GET /healthz 200 1ms               │
│ █████████████████████    │ 12:05:09 info  GET /v1/orders 200 12ms            █
╰──────────────────────────┴───────────────────────────────────────────────────╯
↑↓ move · ⇥ divider · ⇞ scroll · J/K page · q quit
```

```text
Callouts (80x22, 0-based):
1. r4 c1-c26  Row -- reversed: the list has focus
2. r16-r19  Chart -- dim, but for the last value
```

```text
── chars ──
Logs  production                                                  ⠋ Live  4m 12s
Lines   506   Errors  32   Rate  142 /min

╭──────────────────────────┬───────────────────────────────────────────────────╮
│▌ ● booking-api   60 /min │ 12:04:54 info  GET /v1/orders 200 14ms            │
│  ● worker        64 /min │ 12:04:55 info  GET /v1/stock/118 200 3ms          │
│  ✘ billing        failed │ 12:04:56 info  POST /v1/orders 201 41ms           │
│  ● search        18 /min │ 12:04:57 warn  retry 1 of 3: inventory timed out… │
│  ○ cron             idle │ 12:04:58 info  GET /v1/orders/9931 200 9ms        │
│                          │ 12:04:59 error inventory: connection refused…     │
│                          │ 12:05:00 info  GET /healthz 200 1ms               │
│                          │ 12:05:01 info  GET /v1/orders 200 12ms            │
│                          │ 12:05:02 info  GET /v1/orders 200 14ms            │
│                          │ 12:05:03 info  GET /v1/stock/118 200 3ms          │
│                          │ 12:05:04 info  POST /v1/orders 201 41ms           │
│                          │ 12:05:05 warn  retry 1 of 3: inventory timed out… │
│ Lines every 10 seconds   │ 12:05:06 info  GET /v1/orders/9931 200 9ms        │
│ ┈┈▂▁┈▂▄▃▅▆▄▃▅▇▆▅▇▆█▇▇ 24 │ 12:05:07 error inventory: connection refused…     │
│ ▆███▇████████████████    │ 12:05:08 info  GET /healthz 200 1ms               │
│ █████████████████████    │ 12:05:09 info  GET /v1/orders 200 12ms            █
╰──────────────────────────┴───────────────────────────────────────────────────╯
↑↓ move · ⇥ divider · ⇞ scroll · J/K page · q quit
── style ──
bbbbdddddddddddd..................................................b.......dd.ddd
dddddd.....dddddddddd...dddddddd.....dddd

bbbbbbbbbbbbbbbbbbbbbbbbbbbbdddddddddddddddddddddddddddddddddddddddddddddddddddd
bbrrrrrrrrrrrrrrrrrQQQQQQQrb.dddddddd.ddddd....................................d
b..................ddddddd.b.dddddddd.ddddd....................................d
b...................dddddd.b.dddddddd.ddddd....................................d
b..................ddddddd.b.dddddddd..........................................d
b..d..................dddd.b.dddddddd.ddddd....................................d
b..........................b.dddddddd..........................................d
b..........................b.dddddddd.ddddd....................................d
b..........................b.dddddddd.ddddd....................................d
b..........................b.dddddddd.ddddd....................................d
b..........................b.dddddddd.ddddd....................................d
b..........................b.dddddddd.ddddd....................................d
b..........................b.dddddddd..........................................d
b.dddddddddddddddddddddd...b.dddddddd.ddddd....................................d
b.ddddddddddddddddddddd.bb.b.dddddddd..........................................d
b.ddddddddddddddddddddd....b.dddddddd.ddddd....................................d
b.ddddddddddddddddddddd....b.dddddddd.ddddd....................................b
bbbbbbbbbbbbbbbbbbbbbbbbbbbbdddddddddddddddddddddddddddddddddddddddddddddddddddd
XXddddddddXdddddddddddXddddddddddXXXddddddddXddddd
── legend ──
.  default
d  dim -- `secondary`, `border`: times, captions, rings and tracks
b  bold -- the title, thumbs and marks, and the edges of the pane that holds focus
r  reverse -- the chosen row in the focused list
Q  dim reverse -- the count of the chosen row
X  bold dim -- the keys of the key legend
```

## The panes

Every split draws as `split` does: a ring with one line between two panes, each pane's content one column in from the lines, and a pane that scrolls where it is cut. The ring takes one cell at each end of both axes, so the panes share what is left.

`SplitView` lays out an ordered, adjacent sequence of application-owned panes on one axis, with a one-cell interactive divider between each visible pair. It is deliberately not navigation: a pane is neither a route nor a destination, collapsing it never selects or replaces a route, and applications decide what every pane contains. The application owns each pane's stable identity, minimum/requested-ideal/maximum sizing, and collapsed visibility through one ordered binding; the child view supplies the existing `.layoutPriority(_:)` value. The widget retains only an in-progress drag and a focus-return candidate in `NodeState`.

## Prior art

- Ratatui: `https://github.com/ratatui/ratatui/blob/main/ratatui-core/src/layout/constraint.rs` and `https://github.com/ratatui/ratatui/blob/main/ratatui-core/src/layout/flex.rs` define named, integer layout constraints and deterministic allocation. Copy their explicit constraint vocabulary and bounded integer negotiation; reject a solver, ratios that silently change a user's requested pane size, and any widget-owned persistent state.
- Ratatui: `https://github.com/ratatui/ratatui/blob/main/ratatui-core/src/layout/layout.rs` is the reference for allocating adjacent rectangles from a direction and constraints. Copy adjacent-rectangle composition; reject rendering borders as the split itself.
- Apple: [NSSplitViewController](https://developer.apple.com/documentation/appkit/nssplitviewcontroller) manages an ordered array of adjacent children and their dividers, supports both side-by-side and top-to-bottom arrangements, and distinguishes collapse from loading. Copy adjacent-child and collapse vocabulary; reject controller ownership, lazy loading, animation, and navigation/sidebar policy.
- omp2's settings screen, per the [translation key](../translation-key.md): its body is a `row` holding a section sidebar and the settings list, split by a vertical `hr` ([settings.rs](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/chat/src/overlays/settings.rs#L1783-L1787)). The sidebar's `w` is its longest group label, capped at 22 cells, plus four, and the list takes the rest with a 20-cell floor ([L1730-L1738](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/chat/src/overlays/settings.rs#L1730-L1738)). Copy the content-measured leading pane and the trailing pane that absorbs the slack: `w` and the floor become the panes' `SplitViewPaneSizing`, which SplitView lowers to the shared resolver (keys B2, G5), and the `hr` is the divider's `light` line (key K7). omp2's rule is static; focus, resizing, and collapse are Tessera's.

## Anatomy

### Natural two-pane vertical divider

`axis: .horizontal`; two visible panes have requested widths 24 and 55. In 80 columns the ring takes two cells and one is the divider, at `c24`, so the panes have 23 and 54.

```wireframe 80x8 id=panes-two-80
╭───────────────────────┬──────────────────────────────────────────────────────╮
│  Mailboxes            │  Subject: Sprint plan                                │
│  Inbox (3)            │  From: Ada                                           │
│  Sent                 │                                                      │
│  Drafts               │  The proposal keeps its own state.                   │
│                       │                                                      │
│                       │                                                      │
╰───────────────────────┴──────────────────────────────────────────────────────╯
```

```text
Callouts (80x8, 0-based):
1. r0, r7, c0, c79  Ring -- the split's own lines
2. r1-r6 c1-c23     Leading pane -- application content, one column in from the lines, clipped to its pane
3. r0-r7 c24        Divider handle -- one-cell SplitView hit region, joined to the ring
4. r1-r6 c25-c78    Trailing pane -- application content, one column in from the lines, clipped to its pane
```

The handle is not a `Divider` interaction added after the fact. It draws the vertical [Divider](../primitives/divider.md) glyph in a one-cell rect, while SplitView alone registers mouse and key handlers for that rect.

### Natural three-pane vertical divider

The visible sequence is stable by pane ID, not positional index: `files` asks for 16 cells, `editor` for 46, and `inspector` for 16. The ring takes two cells, so `editor` and `inspector` have 45 and 15; the two handles are at `c17` and `c63`.

```wireframe 80x10 id=panes-three-80
╭────────────────┬─────────────────────────────────────────────┬───────────────╮
│  Files         │  Letter.md                                  │  Info         │
│  Inbox         │  To: Ada                                    │  3 changes    │
│  Sent          │                                             │               │
│  Drafts        │  Body…                                      │               │
│                │                                             │               │
│                │                                             │               │
│                │                                             │               │
│                │                                             │               │
╰────────────────┴─────────────────────────────────────────────┴───────────────╯
```

```text
Callouts (80x10, 0-based):
1. r1-r8 c1-c16   Leading pane -- application content for stable ID `files`
2. r0-r9 c17      Divider handle -- resizes `files` and `editor` only
3. r1-r8 c18-c62  Middle pane -- application content for stable ID `editor`
4. r0-r9 c63      Divider handle -- resizes `editor` and `inspector` only
5. r1-r8 c64-c78  Trailing pane -- application content for stable ID `inspector`
```

### Drag result

Dragging the first handle eight cells toward the middle changes the bound requested ideals from `[files: 16, editor: 46, inspector: 16]` to `[files: 24, editor: 37, inspector: 16]`. It preserves the 61 cells the adjacent pair had, leaves each pane's minimum and maximum untouched, leaves the third pane untouched, and never manufactures a new pane identity.

```wireframe 80x8 id=panes-dragged-80
╭────────────────────────┬─────────────────────────────────────┬───────────────╮
│  Files                 │  Letter.md                          │  Info         │
│  Inbox                 │  To: Ada                            │  3 changes    │
│  Sent                  │                                     │               │
│  Drafts                │  Body…                              │               │
│                        │                                     │               │
│                        │                                     │               │
╰────────────────────────┴─────────────────────────────────────┴───────────────╯
```

```text
Callouts (80x8, 0-based):
1. r1-r6 c1-c24   Leading pane -- `files` after its bound requested ideal became 24
2. r0-r7 c25      Divider handle -- drag target for the `files` / `editor` pair
3. r1-r6 c26-c62  Middle pane -- `editor` after its bound requested ideal became 37
4. r0-r7 c63      Divider handle -- unchanged `editor` / `inspector` boundary
5. r1-r6 c64-c78  Trailing pane -- unchanged `inspector` pane
```

### Collapsed pane

The application has set `files.isCollapsed` to `true`. Its stable ID and sizing remain in the binding, but it has a zero main-axis rect and no hit region. The visible sequence becomes `editor`, `inspector`; only their one divider is rendered. There is no implicit route selection, content substitution, or automatic uncollapse at this width.

```wireframe 80x8 id=panes-collapsed-80
╭─────────────────────────────────────────────────────────────┬────────────────╮
│  Letter.md                                                  │  Info          │
│  To: Ada                                                    │  3 changes     │
│                                                             │                │
│  Body…                                                      │                │
│                                                             │                │
│                                                             │                │
╰─────────────────────────────────────────────────────────────┴────────────────╯
```

```text
Callouts (80x8, 0-based):
1. r1-r6 c1-c61   Leading visible pane -- stable ID `editor`; it occupies the former visible space
2. r0-r7 c62      Divider handle -- resizes the adjacent visible `editor` / `inspector` pair
3. r1-r6 c63-c78  Trailing visible pane -- stable ID `inspector`
```

### Over-constrained parent allocation

This is a 24x6 parent allocation of three panes whose negotiated floors, two handles, and ring total 32 cells. The SplitView never gives a pane a negative rect: it uses the shared [resolver](../../spec/phase-4/slice-02-5-flex-and-splitview-negotiation.md#sharing-a-length-normative)'s order, then clips trailing placement at the parent's clip rect. `inspector` begins at `c23` and only its first cell is visible.

```wireframe 24x6 id=panes-tight-24
╭────────┬────────────┬─
│  Files │  Edit      │
│  Inbox │  To: Ada   │
│  Sent  │            │
│ Drafts │  Body…     │
╰────────┴────────────┴─
```

```text
Callouts (24x6, 0-based):
1. r1-r4 c1-c8    Leading pane -- negotiated to its 8-cell floor
2. r0-r5 c9       Divider handle -- still one cell at the first visible boundary
3. r1-r4 c10-c21  Middle pane -- negotiated to its 12-cell floor
4. r0-r5 c22      Divider handle -- still one cell at the second visible boundary
5. r1-r4 c23      Trailing pane -- clipped leading cell of the 8-cell `inspector` pane
```

### Mobile density

At the canonical `mobile` viewport, all three application-selected panes remain visible: with the ring and the two handles, `editor` and `inspector` have 23 and 5 of the 24 and 6 cells they ask for. Text in each pane wraps or marks its own cut; SplitView does not collapse or replace a pane merely because the terminal is narrow.

Wireframed at its natural height: 40 columns by 10 rows (cross-axis ideal 10; see the sizing table), not padded to a 40x16 frame (owner decision, 2026-10-10).

```wireframe 40x10 id=panes-mobile-40
╭────────┬───────────────────────┬─────╮
│ Files  │ Letter.md             │ In… │
│ Inbox  │ To: Ada               │ 3 … │
│ Sent   │                       │     │
│ Drafts │ Body…                 │     │
│        │                       │     │
│        │                       │     │
│        │                       │     │
│        │                       │     │
╰────────┴───────────────────────┴─────╯
```

```text
Callouts (40x10, 0-based):
1. r1-r8 c1-c8    Leading pane -- 8-cell `files` allocation
2. r0-r9 c9       Divider handle -- one-cell boundary
3. r1-r8 c10-c32  Middle pane -- 23-cell `editor` allocation
4. r0-r9 c33      Divider handle -- one-cell boundary
5. r1-r8 c34-c38  Trailing pane -- 5-cell `inspector` allocation
```

### Declared minimum

For this two-pane fixture, the declared minimum is **19x6**: two children each report an 8-cell main-axis floor, their one divider reports one, the ring two, and the fixture's content is 4 rows inside the ring. SplitView takes whatever rows it is offered, so only the 19 columns are its own floor. This is a measurement floor, not a mandate that the parent provide enough cells; an undersized parent clips the placed result as shown above.

```wireframe 19x6 id=panes-minimum-19
╭────────┬────────╮
│  Files │ Body   │
│  Inbox │        │
│  Sent  │        │
│        │        │
╰────────┴────────╯
```

```text
Callouts (19x6, 0-based):
1. r1-r4 c1-c8    Leading pane -- first 8-cell child floor
2. r0-r5 c9       Divider handle -- one-cell boundary at the floor
3. r1-r4 c10-c17  Trailing pane -- second 8-cell child floor
```

### Horizontal divider

`axis: .vertical` stacks panes top-to-bottom, asking here for 3 and 4 rows; the ring leaves them 2 and 3, and the leading pane scrolls. The interactive Divider row is one cell high across the complete width inside the ring; horizontal pointer motion resizes neither pane.

```wireframe 24x8 id=panes-stacked-24
╭──────────────────────╮
│  Project             █
│  files/              │
├──────────────────────┤
│  Preview             │
│  Build passed        │
│  Ready               │
╰──────────────────────╯
```

```text
Callouts (24x8, 0-based):
1. r1-r2  Leading pane -- application content above the boundary
2. r3     Divider handle -- one-cell horizontal SplitView hit region
3. r4-r6  Trailing pane -- application content below the boundary
```

### Nested layout with junctions

`files` is the leading pane of the outer SplitView. The middle column is a nested vertical SplitView holding `editor` over `terminal`; `inspector` is the trailing pane. The inner handle meets both outer handles, so each boundary joins instead of crossing or stopping: `├` where it meets the leading handle and `┤` where it meets the trailing one. A row wider than its pane, inside the ring and the margins, wraps. The outer handle draws the junction, in its own cell, with an arm towards each inner handle that ends beside that cell.

```wireframe 80x14 id=junctions-80
╭─────────────┬─────────────────────────────────────────────┬──────────────────╮
│  Files      │  main.swift                                 │  Inspector       │
│  ▾ Sources  │  import Tessera                             │  Size   1.2 KB   │
│ App.swift   │                                             │  Lines  48       │
│ main.swift  │  @main                                      │  Saved  2 min    │
│  ▸ Tests    │  struct Demo: App {                         │ ago              │
│             │      var body: some Scene { … }             │                  │
│             │  }                                          │                  │
│             ├─────────────────────────────────────────────┤                  │
│             │  Terminal                                   │                  │
│             │  $ swift build                              │                  │
│             │  Compiling Demo main.swift                  │                  │
│             │  Build complete!                            │                  │
╰─────────────┴─────────────────────────────────────────────┴──────────────────╯
```

```text
Callouts (80x14, 0-based):
1. r1-r12 c1-c13   Leading pane -- stable ID `files`; its rows wrap in the 11 cells inside its
                   margins
2. r0-r13 c14      Divider handle -- outer handle, Divider `light`; `├` at r8 joins the inner
                   handle
3. r1-r7 c15-c59   Upper pane -- stable ID `editor`, leading pane of the inner SplitView
4. r8 c15-c59      Divider handle -- inner handle between `editor` and `terminal`, Divider `light`
5. r9-r12 c15-c59  Lower pane -- stable ID `terminal`, trailing pane of the inner SplitView
6. r0-r13 c60      Divider handle -- outer handle; `┤` at r8 joins the inner handle
7. r1-r12 c61-c78  Trailing pane -- stable ID `inspector`
```

```text
── chars ──
╭─────────────┬─────────────────────────────────────────────┬──────────────────╮
│  Files      │  main.swift                                 │  Inspector       │
│  ▾ Sources  │  import Tessera                             │  Size   1.2 KB   │
│ App.swift   │                                             │  Lines  48       │
│ main.swift  │  @main                                      │  Saved  2 min    │
│  ▸ Tests    │  struct Demo: App {                         │ ago              │
│             │      var body: some Scene { … }             │                  │
│             │  }                                          │                  │
│             ├─────────────────────────────────────────────┤                  │
│             │  Terminal                                   │                  │
│             │  $ swift build                              │                  │
│             │  Compiling Demo main.swift                  │                  │
│             │  Build complete!                            │                  │
╰─────────────┴─────────────────────────────────────────────┴──────────────────╯
── style ──
DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
D..HHHHH......D..HHHHHHHHHH.................................D..HHHHHHHHH.......D
D..P.PPPPPPP..D..PPPPPP.PPPPPPP.............................D..PPPP...PPP.PP...D
D.PPPPPPPPP...D.............................................D..PPPPP..PP.......D
D.SSSSSSSSSS..D..AAAAA......................................D..PPPPP..P.PPP....D
D..P.PPPPP....D..PPPPPP.PPPPP.PPP.P.........................D.PPP..............D
D.............D......PPP.PPPPP.PPPP.PPPPP.P.P.P.............D..................D
D.............D..P..........................................D..................D
D.............DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD..................D
D.............D..HHHHHHHH...................................D..................D
D.............D..P.PPPPP.PPPPP..............................D..................D
D.............D..MMMMMMMMM.MMMM.MMMMMMMMMM..................D..................D
D.............D..KKKKK.KKKKKKKKK............................D..................D
DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
── legend ──
.  default
D  fg=border
H  fg=secondary bold
P  fg=primary
M  fg=secondary
A  fg=accent
S  fg=primary bg=selection.fill
K  fg=success
```

### Focused horizontal divider

The handle between `editor` and `terminal` has keyboard focus. It draws the `heavy` line `━` in the focus role, foreground-only bold, with no background, and on it a grip `⠿` between the shares of the two panes. This replaces the accent colour the catalog used before (owner decision, omp2 review, 2026-10). Its junctions on the focused side use the heavy set's junction glyphs, `┣` and `┫` (owner decision, 2026-10-10), so the joint is heavy rather than mixed-weight (focus border rule 4; [Focus](../tokens.md#focus)).

```wireframe 80x14 id=junctions-inner-focus-80
╭─────────────┬─────────────────────────────────────────────┬──────────────────╮
│  Files      │  main.swift                                 │  Inspector       │
│  ▾ Sources  │  import Tessera                             │  Size   1.2 KB   │
│ App.swift   │                                             │  Lines  48       │
│ main.swift  │  @main                                      │  Saved  2 min    │
│  ▸ Tests    │  struct Demo: App {                         │ ago              │
│             │      var body: some Scene { … }             │                  │
│             │  }                                          │                  │
│             ┣━━━━━━━━━━━━━━━ ↑ 64% ⠿ ↓ 36% ━━━━━━━━━━━━━━━┫                  │
│             │  Terminal                                   │                  │
│             │  $ swift build                              │                  │
│             │  Compiling Demo main.swift                  │                  │
│             │  Build complete!                            │                  │
╰─────────────┴─────────────────────────────────────────────┴──────────────────╯
```

```text
Callouts (80x14, 0-based):
1. r1-r12 c1-c13   Leading pane -- stable ID `files`
2. r0-r13 c14      Divider handle -- outer handle, Divider `light`; `┣` at r8 is the heavy
                   junction on the focused side
3. r1-r7 c15-c59   Upper pane -- stable ID `editor`, leading pane of the inner SplitView
4. r8 c15-c59      Divider handle -- focused inner handle, Divider `heavy` line in the
                   focus role, with its grip and the two panes' shares
5. r9-r12 c15-c59  Lower pane -- stable ID `terminal`, trailing pane of the inner SplitView
6. r0-r13 c60      Divider handle -- outer handle, Divider `light`; `┫` at r8 is the heavy
                   junction on the focused side
7. r1-r12 c61-c78  Trailing pane -- stable ID `inspector`
```

```text
── chars ──
╭─────────────┬─────────────────────────────────────────────┬──────────────────╮
│  Files      │  main.swift                                 │  Inspector       │
│  ▾ Sources  │  import Tessera                             │  Size   1.2 KB   │
│ App.swift   │                                             │  Lines  48       │
│ main.swift  │  @main                                      │  Saved  2 min    │
│  ▸ Tests    │  struct Demo: App {                         │ ago              │
│             │      var body: some Scene { … }             │                  │
│             │  }                                          │                  │
│             ┣━━━━━━━━━━━━━━━ ↑ 64% ⠿ ↓ 36% ━━━━━━━━━━━━━━━┫                  │
│             │  Terminal                                   │                  │
│             │  $ swift build                              │                  │
│             │  Compiling Demo main.swift                  │                  │
│             │  Build complete!                            │                  │
╰─────────────┴─────────────────────────────────────────────┴──────────────────╯
── style ──
DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
D..HHHHH......D..HHHHHHHHHH.................................D..HHHHHHHHH.......D
D..P.PPPPPPP..D..PPPPPP.PPPPPPP.............................D..PPPP...PPP.PP...D
D.PPPPPPPPP...D.............................................D..PPPPP..PP.......D
D.SSSSSSSSSS..D..AAAAA......................................D..PPPPP..P.PPP....D
D..P.PPPPP....D..PPPPPP.PPPPP.PPP.P.........................D.PPP..............D
D.............D......PPP.PPPPP.PPPP.PPPPP.P.P.P.............D..................D
D.............D..P..........................................D..................D
D.............FFFFFFFFFFFFFFFF.F.FFF.F.F.FFF.FFFFFFFFFFFFFFFF..................D
D.............D..HHHHHHHH...................................D..................D
D.............D..P.PPPPP.PPPPP..............................D..................D
D.............D..MMMMMMMMM.MMMM.MMMMMMMMMM..................D..................D
D.............D..KKKKK.KKKKKKKKK............................D..................D
DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
── legend ──
.  default
D  fg=border
F  fg=focus bold
H  fg=secondary bold
P  fg=primary
M  fg=secondary
A  fg=accent
S  fg=primary bg=selection.fill
K  fg=success
```

### Focused vertical divider

The handle between `files` and the nested column has focus. It draws the `heavy` line `┃` in the focus role, foreground-only bold, with no background. This replaces the accent colour the catalog used before (owner decision, omp2 review, 2026-10). The inner `light` handle meets it at `┣`, the heavy-set junction (owner decision, 2026-10-10), and it meets the ring at `┳` and `┻`. Beside it on the ring stand the shares of the two panes, and on it a grip `⠿`.

```wireframe 80x14 id=junctions-outer-focus-80
╭──────── 17% ┳ 59% ────────────────────────────────────────┬──────────────────╮
│  Files      ┃  main.swift                                 │  Inspector       │
│  ▾ Sources  ┃  import Tessera                             │  Size   1.2 KB   │
│ App.swift   ┃                                             │  Lines  48       │
│ main.swift  ┃  @main                                      │  Saved  2 min    │
│  ▸ Tests    ┃  struct Demo: App {                         │ ago              │
│             ┃      var body: some Scene { … }             │                  │
│             ⠿  }                                          │                  │
│             ┣─────────────────────────────────────────────┤                  │
│             ┃  Terminal                                   │                  │
│             ┃  $ swift build                              │                  │
│             ┃  Compiling Demo main.swift                  │                  │
│             ┃  Build complete!                            │                  │
╰─────────────┻─────────────────────────────────────────────┴──────────────────╯
```

```text
Callouts (80x14, 0-based):
1. r1-r12 c1-c13   Leading pane -- stable ID `files`
2. r0-r13 c14      Divider handle -- outer handle, focused: Divider `heavy` line; `┣` at r8
                   is the heavy-set junction
3. r1-r7 c15-c59   Upper pane -- stable ID `editor`, leading pane of the inner SplitView
4. r8 c15-c59      Divider handle -- inner handle, Divider `light`; `┤` at r8 c60 joins the
                   outer handle
5. r9-r12 c15-c59  Lower pane -- stable ID `terminal`, trailing pane of the inner SplitView
6. r0-r13 c60      Divider handle -- outer handle, Divider `light`
7. r1-r12 c61-c78  Trailing pane -- stable ID `inspector`
```

```text
── chars ──
╭──────── 17% ┳ 59% ────────────────────────────────────────┬──────────────────╮
│  Files      ┃  main.swift                                 │  Inspector       │
│  ▾ Sources  ┃  import Tessera                             │  Size   1.2 KB   │
│ App.swift   ┃                                             │  Lines  48       │
│ main.swift  ┃  @main                                      │  Saved  2 min    │
│  ▸ Tests    ┃  struct Demo: App {                         │ ago              │
│             ┃      var body: some Scene { … }             │                  │
│             ⠿  }                                          │                  │
│             ┣─────────────────────────────────────────────┤                  │
│             ┃  Terminal                                   │                  │
│             ┃  $ swift build                              │                  │
│             ┃  Compiling Demo main.swift                  │                  │
│             ┃  Build complete!                            │                  │
╰─────────────┻─────────────────────────────────────────────┴──────────────────╯
── style ──
DDDDDDDDD.FFF.F.FFF.DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
D..HHHHH......F..HHHHHHHHHH.................................D..HHHHHHHHH.......D
D..P.PPPPPPP..F..PPPPPP.PPPPPPP.............................D..PPPP...PPP.PP...D
D.PPPPPPPPP...F.............................................D..PPPPP..PP.......D
D.SSSSSSSSSS..F..AAAAA......................................D..PPPPP..P.PPP....D
D..P.PPPPP....F..PPPPPP.PPPPP.PPP.P.........................D.PPP..............D
D.............F......PPP.PPPPP.PPPP.PPPPP.P.P.P.............D..................D
D.............F..P..........................................D..................D
D.............FDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD..................D
D.............F..HHHHHHHH...................................D..................D
D.............F..P.PPPPP.PPPPP..............................D..................D
D.............F..MMMMMMMMM.MMMM.MMMMMMMMMM..................D..................D
D.............F..KKKKK.KKKKKKKKK............................D..................D
DDDDDDDDDDDDDDFDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
── legend ──
.  default
D  fg=border
F  fg=focus bold
H  fg=secondary bold
P  fg=primary
M  fg=secondary
A  fg=accent
S  fg=primary bg=selection.fill
K  fg=success
```

### Content minimum at 40 columns

At 40 columns `files` uses the content minimum: it keeps the 13 cells its rows need and its margins, 15 in all. `editor` takes the remaining 22 cells, and, with more rows than the pane has, scrolls. Its code rows are `Text(...).lineLimit(1)`, so each row that does not fit marks its own cut with `…`. The app has collapsed `inspector`, which has no rect and no handle.

```wireframe 40x8 id=panes-content-40
╭───────────────┬──────────────────────╮
│  Files        │  main.swift          █
│  ▾ Sources    │  import Tessera      █
│    App.swift  │                      █
│    main.swift │  @main               █
│  ▸ Tests      │  struct Demo: App {  █
│               │      var body: some… │
╰───────────────┴──────────────────────╯
```

```text
Callouts (40x8, 0-based):
1. r1-r6 c1-c15   Leading pane -- stable ID `files`; `.content` minimum, floor 13 cells and its
                  margins
2. r0-r7 c16      Divider handle -- one-cell boundary between `files` and `editor`, Divider `light`
3. r1-r6 c17-c38  Trailing pane -- stable ID `editor`, the remainder; its rows are
                  `Text(...).lineLimit(1)`, so row 6 ends in the Text's own `…`;
                  SplitView adds no ellipsis. The ring's right line carries its scroll thumb
```

```text
── chars ──
╭───────────────┬──────────────────────╮
│  Files        │  main.swift          █
│  ▾ Sources    │  import Tessera      █
│    App.swift  │                      █
│    main.swift │  @main               █
│  ▸ Tests      │  struct Demo: App {  █
│               │      var body: some… │
╰───────────────┴──────────────────────╯
── style ──
DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
D..HHHHH........D..HHHHHHHHHH..........A
D..P.PPPPPPP....D..PPPPPP.PPPPPPP......A
D....PPPPPPPPP..D......................A
D..SSSSSSSSSSSS.D..AAAAA...............A
D..P.PPPPP......D..PPPPPP.PPPPP.PPP.P..A
D...............D......PPP.PPPPP.PPPP..D
DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
── legend ──
.  default
D  fg=border
H  fg=secondary bold
P  fg=primary
A  fg=accent
S  fg=primary bg=selection.fill
```

## States

The fixtures cover natural two-pane and three-pane arrangements, a completed drag, application-driven collapse, a 24x6 over-constrained allocation, the 40-column `mobile` state at natural height (40x10), the declared 19x6 `min` viewport, both axes, nested junctions, focused handles in both axes, and a 40x8 content-minimum pane. Idle is any stable fixture without an active pointer drag; loading, empty, and error remain pane-content states and are rendered by the application-provided child, not by SplitView. A disabled handle draws in the `disabled` role and has no resize interaction when its adjacent visible panes cannot change their controlled sizes.

## State model

| State                     | Owner        | Type                                                                                       | Reset or clamp rule                                                                                                                                                                                                                                                                                                      |
| ------------------------- | ------------ | ------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| pane configuration        | Binding      | ordered `[SplitViewPane]` containing stable `ID`, `SplitViewPaneSizing`, and `isCollapsed` | App is authoritative. Every sizing value is valid by construction. Drag and keys change only `sizing.ideal`; `defaultIdeal` changes only through the binding. A collapsed pane retains its sizing and receives a zero main-axis rect.                                                                                    |
| axis                      | Binding      | `Axis`                                                                                     | App is authoritative. On change, transpose main/cross-axis negotiation, cancel `pointer drag`, and clear a `focused divider handle` that is no longer live.                                                                                                                                                              |
| visible pane sequence     | derived      | ordered `[Pane.ID]`                                                                        | Recompute from `pane configuration` on every update; omit collapsed panes without changing their identity or order in the binding.                                                                                                                                                                                       |
| pane priority             | layout value | integer from the child view's `.layoutPriority(_:)`; default 0                             | Read on every layout. The shared resolver grows the highest-priority pane first, capped at its maximum, and compresses lower priorities first; SplitViewPane does not store a second priority.                                                                                                                           |
| negotiated pane rects     | derived      | `[Pane.ID: Rect]`                                                                          | Recompute from `pane configuration`, pane priority, `axis`, and parent bounds through the shared resolver; clamp all extents to nonnegative integers and parent clipping.                                                                                                                                                |
| focused divider handle    | derived      | `FocusID?`                                                                                 | Recompute from the FocusManager after layout; clear if its adjacent visible pair disappears or becomes nonresizable.                                                                                                                                                                                                     |
| pointer drag              | NodeState    | optional `(leadingID: Pane.ID, trailingID: Pane.ID, offset: Int)`                          | Set only during a drag on a live `divider handle`; `offset` is the pointer's cell from the handle's at the press, along `axis`; retain through ordinary reconciliation while the same stable adjacent pane pair remains live; clear only on release, axis change, pair disappearance, focus loss, or node identity loss. |
| focus return candidate    | NodeState    | `[Pane.ID: FocusID]`                                                                       | When a focused descendant is hidden by `pane configuration`, remember it only if it belongs to that pane; discard it when that focus ID is no longer live.                                                                                                                                                               |
| keyboard resizing enabled | Binding      | `Bool`                                                                                     | App is authoritative. When false, omit divider focusability and clear `focused divider handle` on reconciliation.                                                                                                                                                                                                        |
| collapse focus target     | derived      | `FocusID?`                                                                                 | When a focused descendant is hidden, choose the first focusable descendant in the next visible pane, then the previous visible pane, otherwise nil; recompute whenever visibility or focusability changes.                                                                                                               |
| split view styles         | Environment  | role `Style` values                                                                        | Resolve `primary`, `border`, `focus`, and `disabled` each render; never retain style in widget state.                                                                                                                                                                                                                    |

A pane's ID is stable across a sizing or visibility mutation. Reordering the binding is an explicit application operation; SplitView must not interpret a changed index as the old pane. `SplitViewPaneSizing` clamps its values to its bounds at construction, and a `.content` minimum is measured at layout. A visible pane's actual allocation is derived, so over-constraint can shrink or clip it without mutating the binding.

## Interaction

### Focus, collapse, and restoration

A live divider receives an explicit focus ID derived from its ordered pair of stable pane IDs, for example `split.files.editor`; it is focusable only while `keyboard resizing enabled` is true and the pair has an adjustable cell. Clicking a handle follows Slice 5's click-to-focus rule before this widget's mouse action.

Divider identities are the narrow stable-runtime-identity exception: SplitView derives each live divider's manager-only `FocusID` from its stable adjacent pane pair and axis. They are not public `id:` or `focused:` initializer arguments, and callers do not receive automatic IDs. Ordinary controls still require explicit caller composition with `.focusable(id).focused(binding, equals: id)`.

When the application collapses a pane containing the graph's focused descendant, SplitView records that descendant as the pane's `focus return candidate`, then requests the nearest focusable descendant in the next visible pane; if none exists, it requests the previous visible pane; if neither exists, it clears focus. This is restoration from an invalidated target, not navigation. On a later application expansion, SplitView restores the candidate only when the FocusManager focus is still `nil` and the candidate is live; it never steals a user's newer focus. A pane that opens in the update that collapses the focused one gives its candidate focus when focus goes to that pane, so two panes swapped for one another each keep their view. If the candidate was removed while hidden, it is discarded and focus remains unchanged. The graph does this for the split, and keeps the candidate by the view's identity. A focused view that is removed, hidden, disabled or made inert any other way gives focus to the view that has it by default, so focus is `nil` while no view on screen takes it, and after a collapse that found no view beside the pane; in a layer that takes focus, the layer's owner has it then, and with it the layer's keys. That second state lasts until a key, a click or the program gives a view focus, and a layer that opens and closes meanwhile leaves it; until then an expansion can give the candidate back, one under a layer that takes the keys once the layer closes. The next and previous panes are those of the same split: a split nested in a pane does not pass focus to a pane of the split around it. Focus that leaves a collapsing pane goes to no divider, that of a split nested in a pane included; Tab, a click and the program still give one focus. A divider beside a collapsed pane is removed with it, so focus on that divider goes to the default view.

### Key table

| Key         | Precondition                                             | Effect                                                                                                                                                                                                                                                                                                                      | Consumed |
| ----------- | -------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| Left, `h`   | `focused divider handle` is set and `axis` is horizontal | Decrements the leading adjacent pane's `sizing.ideal` by one and increments the trailing adjacent pane's `sizing.ideal` by one through `pane configuration`; clamps at the negotiated pair bounds.                                                                                                                          | yes      |
| Right, `l`  | `focused divider handle` is set and `axis` is horizontal | Increments the leading adjacent pane's `sizing.ideal` by one and decrements the trailing adjacent pane's `sizing.ideal` by one through `pane configuration`; clamps at the negotiated pair bounds.                                                                                                                          | yes      |
| Up, `k`     | `focused divider handle` is set and `axis` is vertical   | Decrements the leading adjacent pane's `sizing.ideal` by one and increments the trailing adjacent pane's `sizing.ideal` by one through `pane configuration`; clamps at the negotiated pair bounds.                                                                                                                          | yes      |
| Down, `j`   | `focused divider handle` is set and `axis` is vertical   | Increments the leading adjacent pane's `sizing.ideal` by one and decrements the trailing adjacent pane's `sizing.ideal` by one through `pane configuration`; clamps at the negotiated pair bounds.                                                                                                                          | yes      |
| Shift-Left  | `focused divider handle` is set and `axis` is horizontal | Decrements the leading adjacent pane's `sizing.ideal` by five and increments the trailing adjacent pane's `sizing.ideal` by five through `pane configuration`; clamps at the negotiated pair bounds.                                                                                                                        | yes      |
| Shift-Right | `focused divider handle` is set and `axis` is horizontal | Increments the leading adjacent pane's `sizing.ideal` by five and decrements the trailing adjacent pane's `sizing.ideal` by five through `pane configuration`; clamps at the negotiated pair bounds.                                                                                                                        | yes      |
| Shift-Up    | `focused divider handle` is set and `axis` is vertical   | Decrements the leading adjacent pane's `sizing.ideal` by five and increments the trailing adjacent pane's `sizing.ideal` by five through `pane configuration`; clamps at the negotiated pair bounds.                                                                                                                        | yes      |
| Shift-Down  | `focused divider handle` is set and `axis` is vertical   | Increments the leading adjacent pane's `sizing.ideal` by five and decrements the trailing adjacent pane's `sizing.ideal` by five through `pane configuration`; clamps at the negotiated pair bounds.                                                                                                                        | yes      |
| `=`         | `focused divider handle` is set                          | Shares the cells the leading and trailing adjacent panes have now as the layout would if each asked for its `sizing.defaultIdeal`, within its minimum and maximum, evenly when both are 0, and writes the result to their `sizing.ideal` through `pane configuration`, as a drag there would; other panes keep their cells. | yes      |
| Tab         | `focused divider handle` is set                          | Leaves focus routing to the application's installed handler; does not mutate `pane configuration`.                                                                                                                                                                                                                          | no       |
| Esc         | `focused divider handle` is set                          | Leaves the event available to ancestors and the application; does not mutate `pane configuration`.                                                                                                                                                                                                                          | no       |

With the flexible, slack-absorbing pane at the higher priority, each successful arrow-key resize moves the resolved divider boundary on its first key press rather than consuming slack by refilling a fixed side pane.

A move or a reset writes the `sizing.ideal` of the two panes beside the handle. Where that alone would not leave every other pane the cells it has, as when panes are not drawn at their ideals, it writes every visible pane's current cells as its `sizing.ideal`: the other panes are drawn as before, and their stored ideals change.

### Mouse table

| Event        | Region         | Precondition                                                                                                | Effect                                                                                                                                                                                                                                                                                    | Consumed |
| ------------ | -------------- | ----------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| click        | Divider handle | `pointer drag` is empty and the handle's pair exists in `visible pane sequence`                             | Focuses the corresponding `focused divider handle`; leaves `pane configuration` unchanged.                                                                                                                                                                                                | yes      |
| drag         | Divider handle | the handle's pair exists in `visible pane sequence` and both panes have capacity within their sizing bounds | The press records `pointer drag`; each event moves the handle to stay `offset` cells from the pointer, measured from where the leading pane starts now, and writes `sizing.ideal` through `pane configuration` as a key move does, preserving the pair total whenever both bounds permit. | yes      |
| drag         | Divider handle | `pointer drag` is set and its pair is absent from `visible pane sequence`                                   | Clears `pointer drag` and leaves `pane configuration` unchanged.                                                                                                                                                                                                                          | yes      |
| double-click | Divider handle | the handle's pair exists in `visible pane sequence`                                                         | Focuses the handle as a click does, then does what `=` does: shares the pair's cells by their `sizing.defaultIdeal`, and other panes keep theirs.                                                                                                                                         | yes      |

Dragging accepts displacement only along the main axis: horizontal movement between panes side by side, and vertical movement between stacked ones. A held handle stays under the pointer when the layout changes beneath it, as on a resize or when a pane before it is hidden. Letting go writes nothing unless the pointer was dragged since the press, even when the layout has moved the handle meanwhile. Between panes side by side the grab zone is the one-cell handle plus one column on each side. Between stacked panes it is the handle's own row: a row is about as tall as two columns are wide, and the lower pane's first row takes its presses. The extra columns take hit-test precedence over pane content but draw nothing, so the rendered divider stays one cell; a handle's own cell is its own where the extra column of another handle of the same split reaches it. Where the handles of nested splits meet, the joint is a cell of the outer handle, and a click there takes hold of the outer one; beside an outer handle between panes side by side the last cell of the inner one lies in its grab zone, so a click there does too. Double-click on a handle, or `=` while it is focused, resets the pair: its cells are shared in the proportion of the two `sizing.defaultIdeal` values, and other panes keep theirs. A handle that can move is lit while the pointer is over its grab zone, as [the kind](#three-looks) draws it, in a terminal that reports the pointer's movements. No wheel or click-to-collapse behavior is specified: visibility stays entirely under app control, and nothing collapses automatically when panes are clipped.

## Sizing

The public controlled sizing value:

```swift
public struct SplitViewPaneSizing: Hashable, Sendable {
  public enum Minimum: ExpressibleByIntegerLiteral, Hashable, Sendable {
    case cells(Int)
    case content  // the content's natural size along the split's axis, capped at `maximum`

    public init(integerLiteral value: Int) { self = .cells(value) }
  }

  public let minimum: Minimum
  public var ideal: Int
  public var defaultIdeal: Int
  public let maximum: Int?

  public init(minimum: Minimum = .cells(0), ideal: Int, defaultIdeal: Int? = nil, maximum: Int? = nil)
}
```

All values are whole cells. Construction clamps them instead of refusing them: a negative `.cells(n)` is 0, a `maximum` below it is raised to it, and `ideal` and `defaultIdeal` are each held between the minimum's cells (0 for `.content`) and `maximum`, also when they are set later. A `nil` maximum is unbounded, and `defaultIdeal` is `ideal` when `nil`. The pane's child may render an intrinsic ideal larger than its assigned segment; explicit pane sizing wins. Text children lay out again at the assigned width (they wrap or mark their last visible row); non-text geometry clips, rather than silently changing application state.

`.content` is a floor measured on every layout from the child's natural size along the split's axis and capped at `maximum`: in a horizontal split the widest line the pane's views have, in a vertical split the sum of their heights at the pane's width. It is not the least the child can take, which for Text, lists and trees is zero. Content that is long along the axis floors at its whole length: prose at its longest line in a horizontal split, a scroll view at all its rows in a vertical one. Give such a pane a `maximum`. The floor is never stored: the resolver raises the initial allocation to the floor when the floor is larger, and the binding's `ideal` is unchanged. `ideal` is the requested size; `defaultIdeal` is the size a reset has the pane ask for. It defaults to `ideal` and changes only through the binding, never through drag or keys. Drag and keys change `ideal` alone. `=` and a double-click share the cells the pair has now as the layout would share them between two panes whose `ideal` is their `defaultIdeal`: each gets that, and they share evenly what is left or missing, within their minimums and maximums. The result goes to their `ideal` as a drag there would. If both defaults are 0 the pair shares evenly. In a split over shares, a described one among them, a pair with as many cells between them as its `sizes` give it takes those cells, rounded as the layout rounds them; any other pair shares its cells in the proportion of its `sizes`. Either way a divider that nothing moved stays where it is, unless moving another changed the cells of the panes beside it. Other panes keep their cells.

SplitView reserves one cell per adjacent visible pair, then lowers each visible pane to the exact [resolver item fields](../../spec/phase-4/slice-02-5-flex-and-splitview-negotiation.md#sharing-a-length-normative):

| Pane input             | Resolver field                                                                                 |
| ---------------------- | ---------------------------------------------------------------------------------------------- |
| `sizing.minimum`       | `floor`: `.cells(n)` gives `n`; `.content` gives the child's natural size, capped at `maximum` |
| `sizing.ideal`         | `ideal`; raised to the floor when the floor is larger                                          |
| `sizing.maximum`       | `growthCap`; nil remains unbounded                                                             |
| `sizing.defaultIdeal`  | none; read by a reset only, which resolves the pair with it                                    |
| child `layoutPriority` | the item's `priority`, read from the pane's child; `SplitViewPane` stores none                 |
| `isCollapsed == true`  | no resolver item, zero rect, no handle; retain every controlled bound value                    |

The resolver begins at requested ideals. Positive remainder grows higher-priority panes first up to their maxima, with earliest-source integer remainder. Negative remainder compresses lower-priority panes first toward their minima, with later-source remainder yielding first. A container that needs immediate divider response gives its flexible, slack-absorbing pane the higher priority, so fixed side panes remain at their requested ideals instead of being refilled from slack. If visible minima plus handles still exceed the proposal, SplitView reports that floor and the parent clips trailing placement. It never writes reconciled sizes back to the binding.

A pane that does not fit is clipped at the trailing edge of the parent's clip rect. SplitView adds no ellipsis itself: a Text inside a pane wraps to the assigned width or marks its own last visible row, per [Text](../primitives/text.md#truncation). Nothing collapses automatically. An app that prefers collapsing sets `isCollapsed` itself, for example from a width check.

The table is fixture-specific so every result is exact:

| Proposal                                        | Result | Rule                                                                                                                                                      |
| ----------------------------------------------- | ------ | --------------------------------------------------------------------------------------------------------------------------------------------------------- |
| nil x nil                                       | 80x10  | Natural three-pane requested ideals sum 16 + 1 + 46 + 1 + 16; cross-axis ideal is 10.                                                                     |
| 80x10                                           | 80x10  | Tight proposal exactly matches the natural three-pane requested ideals.                                                                                   |
| 12x3                                            | 17x3   | Two pane minima plus one handle report the 17-cell floor along the axis and take the 3 rows offered; a parent assigning 12x3 clips placement.             |
| 120x20                                          | 80x20  | All fixture panes have reached their maxima, so SplitView reports their 80 cells along the axis and takes the 20 rows offered, leaving 40 columns unused. |
| 40x nil                                         | 40x10  | Mobile's controlled 8 + 1 + 24 + 1 + 6 requested allocation fills the main axis; cross-axis ideal is 10 at natural height.                                |
| 24x6 parent allocation after a 30x6 measurement | 30x6   | Three pane minima and handles measure 8 + 1 + 12 + 1 + 8; graph clipping produces the 24x6 over-constrained rendering.                                    |
| 40x8                                            | 40x8   | `files` is `.content` and keeps the 13 cells its rows need; collapsed `inspector` has no item, so `editor` takes the remaining 26.                        |

## Environment

- `primary` -- inherited by ordinary pane content.
- `border` -- applied to a divider handle at rest.
- `accent` -- applied to a light divider handle under the pointer, when it moves.
- `focus` -- applied as a bold foreground-only overlay to a focused divider (owner decision, 2026-10-19: the terminal's default foreground, no hue). The focus role has no background and no rounded corner glyphs (owner decision, 2026-10-10). A focused handle draws the `heavy` line of Divider's glyph table, and its junctions are the heavy set's `┣ ┫ ┳ ┻ ╋` (owner decision, 2026-10-10). The heavy junction column is in [border sets](../tokens.md#border-sets).
- `disabled` -- applied to a nonresizable divider handle.
- `divider.style` -- [Divider](../primitives/divider.md) glyph selection. SplitView draws `light` by default, switches a focused handle to `heavy`, and receives identical geometry for every glyph style.
- The outer of two nested handles draws their junction in its own cell: `├`, `┤`, `┬`, `┴`, or `┼` where every handle is light, the heavy set where one of them has focus or is held, and `+` in ASCII. It joins the handles of splits in its panes, however deep, whose end cell lies beside it; the ring of a `hairline` split joins the handles that end at it in the same way. Nothing else joins: not a handle that ends short of the line, not the ring of a card, not a Divider, and not text that looks like a line. The junction draws in the strongest role of its lines ([border sets](../tokens.md#border-sets)). A view drawn over the end of an inner handle inside the pane does not remove the joint. `divider.blending`, which would join a [Divider](../primitives/divider.md) too, plays no part. The joint on a divider that cannot move takes the `disabled` role, like the rest of its line.
- The [Focus](../tokens.md#focus) rules (rule 4 for split dividers and rule 6 for ASCII) -- provide the foreground-only focus presentation for the one-cell handle without inventing a component-specific focus color, and without the background or rounded corner glyphs of the focus border (owner decision, 2026-10-10).
- `truncation.mark` and the degradation ladder in [tokens.md](../tokens.md) -- consumed by pane content and the split's ASCII fallback; SplitView never cuts a grapheme itself.

System and custom styling use the shared complete-`Style` environment merge fixed by [system and custom style plumbing](../../spec/phase-4/slice-03-styling-and-decoration.md#system-and-custom-style-plumbing). The focused divider is the exception: it overlays only the focus foreground and boldness, leaving its background transparent. This replaces the accent color the divider used before (owner decision, omp2 review, 2026-10). A `SplitViewStyle` is a value that names a look, and it is handed no pane business state.

## Primitive dependencies

- [Divider](../primitives/divider.md) (`ready`) -- supplies the `light` and `heavy` rule glyphs, the blended junction rule, and sizing; SplitView owns handle focus, hit testing, and drag. The heavy junction column is in [border sets](../tokens.md#border-sets).
- [Text](../primitives/text.md) (`ready`) -- pane labels and content in the fixtures; actual child content is application supplied.
- `FocusManager` and `.focusable` (Slice 4) -- divider keyboard focus and safe focus reassignment during collapse.
- `.onMouse` and hit testing (Slice 5) -- pointer drag and click-to-focus on a handle.
- [The resolver](../../spec/phase-4/slice-02-5-flex-and-splitview-negotiation.md#sharing-a-length-normative) -- the canonical integer allocator; SplitView adapts pane ranges to it, measures `.content` floors from its child, and never owns a competing allocator.

SplitView depends on neither Form nor Outline. Source browsing, directory mapping, and route-oriented sidebars are post-1.0 application composition concerns, not responsibilities of this low-level adjacency widget.

## What is built

`SplitView` with its ordered panes; for each, a minimum in cells or `.content`, an `ideal`, a `defaultIdeal` and a maximum; collapsed panes; a light divider in the `border` role, ASCII in the ASCII character set; and focus that leaves a pane as it collapses and comes back as it opens ([Focus, collapse, and restoration](#focus-collapse-and-restoration)). The divider is a stop of Tab, with its keys, its drag, its reset and its heavy look, so a terminal without a mouse still draws every divider and the keys move it. Where the divider of a split in a pane ends at it, it draws the junction ([Nested layout with junctions](#nested-layout-with-junctions)), light or heavy, and `+` in ASCII.

The divider under the pointer lights in `accent`.

The kind, which is `SplitView` too: every split draws by the environment's `SplitViewStyle`, with its three looks and their rings, the grip, the tip with the two shares and the light edge of the pane that holds focus, and describes itself as the kind.

Designed and not built: the junction of a divider with a [Divider](../primitives/divider.md); and the page of [a live log](#a-live-log).

## Requirements

- `split view preserves stable pane identity and sizing across requested ideal changes` (state model: pane configuration; drag wireframe)
- `split view renders one one-cell handle between each adjacent visible pane` (natural two-pane and three-pane anatomy)
- `split view omits collapsed panes and their handles without replacing application content` (collapsed wireframe; state model: visible pane sequence)
- `split view grows higher priority panes before lower priority panes reach surplus` (sizing: pane adapter table)
- `a higher-priority flexible pane absorbs surplus before fixed side panes are refilled` (sizing: resolver rules)
- `split view never writes effective negotiated sizes back to pane configuration` (state model: pane configuration; sizing: resolver rules)
- `split view uses pane floors before clipping trailing panes under over-constraint` (sizing: 24x6 parent allocation; over-constrained wireframe)
- `split view reports its declared minimum before a smaller parent clips placement` (sizing: 12x3; declared minimum wireframe)
- `split view reports its fixture maximum without allocating invented blank growth` (sizing: 120x20)
- `split view retains all application-selected panes at the mobile viewport` (mobile wireframe)
- `split view changes defaultIdeal only through the pane binding` (state model: pane configuration; sizing: defaultIdeal row)
- `content minimum floor is measured from the child on every layout and capped at maximum` (sizing: minimum enum; pane adapter table)
- `split view keeps a content-minimum pane at the cells its rows need at 40 columns` (narrow-40 wireframe; sizing: minimum enum)
- `split view clips a pane that does not fit at the trailing edge with no ellipsis` (sizing: clipping paragraph; declared minimum wireframe)
- `split view never collapses a pane automatically under over-constraint` (degradation: below the declared minimum; collapsed wireframe)
- `nested split handles join at blended junctions` (nested layout anatomy)
- `a card whose content is a split is no card, and the split's panes are` ([nested splits](#nested-splits))
- `a split in a card's place stands inside the cells it is shown in` ([nested splits](#nested-splits))

### Focus

- `split view restores a hidden focused descendant only when focus remains clear` (state model: focus return candidate)
- `split view moves focus to the nearest visible pane when collapsing the focused pane` (state model: collapse focus target)
- `focused divider arrow keys move the boundary on first press with flexible slack` (key table; sizing: resolver rules)
- `horizontal divider handle arrow keys resize only its adjacent controlled pane pair` (key table: Left and Right)
- `vertical divider handle arrow keys resize only its adjacent controlled pane pair` (key table: Up and Down)
- `split view leaves tab and escape available to application routing` (key table: Tab and Esc)
- `focused divider styling overlays only a bold focus foreground with no background` (environment: `focus`)
- `split view moves a focused divider five cells with shift arrow keys` (key table: Shift-Left, Shift-Right, Shift-Up, Shift-Down)
- `split view shares a focused divider pair's cells by defaultIdeal with equals` (key table: `=`)
- `resetting one divider leaves a third pane's cells unchanged after another divider was dragged` (key table: `=`; mouse table: double-click row)
- `a reset of panes with cells to spare leaves a divider nothing moved` (key table: `=`)
- `a divider put back leaves the reset of another where rounding put it` (key table: `=`; mouse table: double-click row)
- `a reset leaves a divider nothing moved where rounding put it` (key table: `=`; mouse table: double-click row)
- `focused divider draws the heavy line in the focus style` (nested-focused and divider-focused anatomy; environment: `focus`)
- `focused divider junctions render heavy junction glyphs` (nested-focused anatomy; owner decision, 2026-10-10)
- `ascii fallback draws plus at junctions and bolds a focused divider` (degradation: ASCII-only)
- `each live divider is focusable with a focus id derived from its adjacent pane pair and axis` (Interaction: focus; state model)
- `divider is focusable only while keyboard resizing is enabled and the pair has an adjustable cell` (Interaction: focus; state model)
- `focused divider handle clears when its pair disappears, becomes non-resizable or the axis changes` (state model)
- `removing the focused node still moves focus to the default view` (Interaction: collapse restoration)

### Pointer

- `dragging a divider updates adjacent bound sizes with integer clamping` (mouse table: drag; drag result wireframe)
- `active split drag survives reconciliation for a stable pane pair` (state model: pointer drag)
- `split view cancels a stale drag when its pane pair disappears` (mouse table: second drag row)
- `split view transposes divider hit geometry for vertical axis` (horizontal divider anatomy)
- `split view shares a divider pair's cells by defaultIdeal on double-click` (mouse table: double-click row)
- `a divider between side-by-side panes is grabbed one column to each side without drawing extra cells` (interaction: grab zone; nested anatomy)
- `a divider between stacked panes is grabbed by its own row alone` (interaction: grab zone)
- `clicking a divider handle focuses it and leaves pane configuration unchanged` (mouse table: click)
- `divider drag follows the main axis only and ignores cross-axis movement` (mouse table: drag)
- `pointer drag cancels on axis change, focus loss, node identity loss and pane removal` (state model: pointer drag)
- `a divider that can move is lit while the pointer is over its grab zone` (mouse table)
- `split view has no wheel or click-to-collapse behaviour` (Decisions; mouse table)
- `split view handles stay interactive under ASCII and show a one-cell handle without mouse capability` (Degradation; mouse table)

## Degradation

- **`NO_COLOR`:** preserve Divider glyphs, one-cell geometry, hit regions, and keyboard behavior. The focused divider's foreground-only focus treatment degrades through the token ladder's bold treatment instead of a color distinction.
- **16-color:** retain the same semantic `primary`, `secondary`, `focus`, and `disabled` styles using the environment's indexed approximation; a focused divider still overlays only its bold focus foreground, with no background fill. Allocation and clipping do not change.
- **ASCII-only:** replace `│` and `─` with the Divider `ascii` glyphs `|` and `-`, and junctions with `+`. A focused divider cannot take the heavier line, so it stays `|` or `-` and is drawn in bold instead. Replace pane-content truncation `…` with `~` according to [tokens.md](../tokens.md#degradation-ladder). Handles remain exactly one cell and fully interactive.
- **Below the declared minimum:** report the floor during measurement, accept the parent's smaller clip rect during placement, and paint only visible leading cells. Never collapse a pane, mutate its sizing, or substitute navigation content automatically.

## Decisions and exact deferrals

- **Public pane construction:** The controlled input is one binding to an ordered `[SplitViewPane]`. Each element contains its stable ID, valid `SplitViewPaneSizing`, and collapsed flag. Separate parallel bindings are rejected because they can diverge in membership or order.
- **Sizing adapter:** `SplitViewPaneSizing` owns the minimum (fixed cells or `.content`), requested ideal, reset target, and optional maximum. The child view's existing `.layoutPriority(_:)` value controls growth and compression tiers. SplitView lowers both into the shared [resolver](../../spec/phase-4/slice-02-5-flex-and-splitview-negotiation.md#sharing-a-length-normative) and has no static fallback allocator.
- **Styling:** SplitView consumes the shared semantic complete-`Style` values. A focused divider draws the `heavy` line and overlays only the bold focus foreground, leaving its background transparent; it does not define a separate style protocol. Custom application styling uses the same environment merge fixed by [system and custom style plumbing](../../spec/phase-4/slice-03-styling-and-decoration.md#system-and-custom-style-plumbing).
- **Programmatic expansion focus:** A saved descendant is restored only while focus is nil. Expansion never steals a newer focus selection.
- **Pane removal during drag:** Removing either stable pane cancels the drag. SplitView never retargets by positional index.
- **Nested junctions:** nested splits join where their handles meet, using blended light junctions; a focused heavy handle's junctions use the heavy set's `┣ ┫ ┳ ┻ ╋` (owner decision, 2026-10-10). Blended light junctions: owner decision, omp2 review, 2026-10.
- **Content minimum:** each pane chooses a fixed cell minimum or `.content`, the content's natural size capped at `maximum`. Owner decision, omp2 review, 2026-10.
- **Keyboard step and reset:** Shift-arrow keys move a focused divider five cells, and `=` and double-click reset the pair (owner decision, omp2 review, 2026-10). A reset resolves the pair's cells as the layout does, from their `sizing.defaultIdeal`, so no other pane moves, and neither does a divider that stands where the layout put it.
- **Grab zone:** drawn cells are unchanged. Side by side, a handle hit-tests one column to each side (owner decision, omp2 review, 2026-10). Stacked, it is grabbed by its own row alone (owner decision, 2026-12-24): a row is about as tall as two columns are wide, and the first and last rows beside it take presses.
- **Clipping:** a parent too small for every minimum clips trailing panes with no ellipsis; nothing collapses automatically, and an app may collapse explicitly. Owner decision, omp2 review, 2026-10.
- **ASCII focus:** junctions are `+`, and a focused divider is bold. Owner decision, omp2 review, 2026-10.
- **Divider focus identity (key E1):** dividers take manager-only focus IDs derived from their stable adjacent pane pair and axis (see [Focus, collapse, and restoration](#focus-collapse-and-restoration)); every other focus stop keeps key E1's explicit, caller-composed ID. Collapse restoration covers a hidden pane only: a removed focused node still clears focus, as key E1 requires.

This design was reviewed against the [Phase 4 theses](../../spec/phase-4.md): pane data is controlled, drag state is ephemeral and identity-bound, input is routed explicitly, and all geometry is deterministic integer-cell output.

## Inspiration

- 2026-07-06 -- `SplitView` is the right second widget exemplar: it uniquely exercises divider drag, min-size negotiation, and collapse (Slice 5 hit testing), none of which Table touches. (triaged from [inbox.md](../inbox.md))
