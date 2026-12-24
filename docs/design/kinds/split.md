---
kind: view
status: wireframed
wire: split
swift: Split
page: Layout
group: panes
milestone: 4
cells: fallback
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

[The kind](#the-kind) is what a page asks for and what a person sees. [The panes](#the-panes) is the machine under it, `SplitView`: how it shares out cells, joins its lines and routes keys. Sharing out cells, collapsing a pane and drawing a light divider are built; everything that moves a divider, and the kind's rings and looks, is designed here and not built.

## The kind

Each child is a pane. Between two panes stands one divider, one cell wide, and moving it gives cells of one pane to the other. For a fixed arrangement use a [Row](row.md) or a [Col](col.md); for one view at a time, [Tabs](tabs.md).

| Prop      | Values                                          | Default                   | Meaning                                                                                           |
| --------- | ----------------------------------------------- | ------------------------- | ------------------------------------------------------------------------------------------------- |
| `variant` | `hairline`, `gutter`, `tiles`                   | `hairline`                | [The look](#three-looks). An unknown value is `hairline`                                          |
| `dir`     | `row`, `col`                                    | `row`                     | Panes side by side, or stacked                                                                    |
| `sizes`   | a number for each pane                          | equal                     | The shares, scaled to add up to one. A missing, zero or negative one shares what the others leave |
| `min`     | cells, or a fraction; one, or one for each pane | none                      | The least a pane is given, whatever `sizes` or the person says                                    |
| `h`       | rows, or a fraction of the parent               | `row`: content; `col`: 12 | The height. A split that grows takes the height it is given                                       |
| `active`  | a divider, counted from 0                       | none                      | The divider the program is moving: drawn as held                                                  |

### Catalogue states

#### default

Five splits: two panes at 36 and 64 percent; two cards stacked with the divider held; three `tiles`; a pane that is never under a fifth; and one child, which has no divider.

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
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ 60% ┃ 40% ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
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
5. r11 c34-c44  Tip -- the shares of the two panes beside the handle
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
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ 60% ┃ 40% ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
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

```wireframe 40x28 id=default-40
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
━━━━━━━━━━━━━━ 60% ┃ 40% ━━━━━━━━━━━━━━━
╭──────────────────────────────────────╮
│ the second card                      │
│                                      │
╰──────────────────────────────────────╯

╭────────────────╮ ╭────────────────╮ ╭─
│ pane one       │ │ pane two       │ │
╰────────────────╯ ╰────────────────╯ ╰─

╭───────────────────┬──────────────────╮
│ no minimum        │ a fifth of the s │
╰───────────────────┴──────────────────╯

╭──────────────────────────────────────╮
│ the split keeps 30 cells             │
╰──────────────────────────────────────╯
```

```text
Callouts (40x28, 0-based):
1. r0-r3 c0-c39  Ring -- `hairline`: one ring round every pane, in `border`
2. r0-r3 c19  Divider -- one column that joins the ring, `┬` and `┴`
3. r5-r15 c0-c39  Split -- `gutter` stacked, eleven rows: a card of six rows, the gap, a card of four
4. r11 c0-c39  Gap -- held, as `active` says: `━` in `focus`, bold
5. r11 c14-c24  Tip -- the shares of the two panes beside the handle
6. r17-r19 c0-c39  Split -- `tiles`: cards one column apart, the gap blank at rest; the third does not fit and is cut at the edge
7. r21-r23 c20  Divider -- the second pane is never under a fifth of the split
8. r25-r27 c0-c39  Pane -- one child: a ring and no handle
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
│ server.lua            ┃ print("hello")                                       │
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
│ server.lua            ┃ print("hello")                                       │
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

`hairline` is one ring with a line through it, for panes that belong together. `gutter` makes each pane a card, with a grip that always shows where to take hold. `tiles` is the same without the grip, for a dashboard whose gaps are the page's own.

```wireframe 80x18 id=looks-80
At rest                                  Held, or the divider has focus
╭──────────────┬──────────────────────╮  ╭───────── 39% ┳ 61% ─────────────────╮
│ server.lua   │ print("hello")       │  │ server.lua   ┃ print("hello")       │
│ client.lua   │                      │  │ client.lua   ┃                      │
│ router.lua   │                      │  │ router.lua   ┃                      │
╰──────────────┴──────────────────────╯  ╰──────────────┻──────────────────────╯

╭─────────────╮ ╭─────────────────────╮  ╭──────── 39% ╮┃╭ 61% ────────────────╮
│ server.lua  │ │ print("hello")      │  │ server.lua  │┃│ print("hello")      │
│ client.lua  │⠿│                     │  │ client.lua  │┃│                     │
│ router.lua  │ │                     │  │ router.lua  │┃│                     │
╰─────────────╯ ╰─────────────────────╯  ╰─────────────╯┃╰─────────────────────╯

╭─────────────╮ ╭─────────────────────╮  ╭──────── 39% ╮┃╭ 61% ────────────────╮
│ server.lua  │ │ print("hello")      │  │ server.lua  │┃│ print("hello")      │
│ client.lua  │ │                     │  │ client.lua  │┃│                     │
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
│ client.lua   │                      │  │ client.lua   ┃                      │
│ router.lua   │                      │  │ router.lua   ┃                      │
╰──────────────┴──────────────────────╯  ╰──────────────┻──────────────────────╯

╭─────────────╮ ╭─────────────────────╮  ╭──────── 39% ╮┃╭ 61% ────────────────╮
│ server.lua  │ │ print("hello")      │  │ server.lua  │┃│ print("hello")      │
│ client.lua  │⠿│                     │  │ client.lua  │┃│                     │
│ router.lua  │ │                     │  │ router.lua  │┃│                     │
╰─────────────╯ ╰─────────────────────╯  ╰─────────────╯┃╰─────────────────────╯

╭─────────────╮ ╭─────────────────────╮  ╭──────── 39% ╮┃╭ 61% ────────────────╮
│ server.lua  │ │ print("hello")      │  │ server.lua  │┃│ print("hello")      │
│ client.lua  │ │                     │  │ client.lua  │┃│                     │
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

A terminal has no hover, so what the reference shows under the pointer is not drawn: `hairline` and `tiles` show nothing at rest that says they can be moved, and Tab finds the divider.

While a divider is held or has focus, a tip gives the shares of the two panes beside it, in percent. Side by side the tip stands on the top edge, where no pane has content. Stacked, there is no such edge, so it stands on the divider itself. Under 11 columns for the two panes together there is no tip.

### Focus on a pane or a divider

```wireframe 80x12 id=focus-80
The list has focus                       The divider has focus
╭──────────────┬──────────────────────╮  ╭───────── 39% ┳ 61% ─────────────────╮
│  api-gateway │ 12:04 GET /orders    │  │  api-gateway ┃ 12:04 GET /orders    │
│▌ worker      │ 12:04 GET /stock     │  │▌ worker      ┃ 12:04 GET /stock     │
│  billing     │ 12:05 POST /pay      │  │  billing     ┃ 12:05 POST /pay      │
│  search      │                      │  │  search      ┃                      │
╰──────────────┴──────────────────────╯  ╰──────────────┻──────────────────────╯

The right pane has focus                 A divider that cannot move
╭──────────────┬──────────────────────╮  ╭──────────────┬──────────────────────╮
│ worker       │ ▌orders        ▐     │  │ worker       │ 12:04 GET /orders    │
╰──────────────┴──────────────────────╯  ╰──────────────┴──────────────────────╯
```

```text
Callouts (80x12, 0-based):
1. r1-r6 c0-c15  Pane -- the list has focus: its part of the ring and the divider beside it are in `focus`, light
2. r1-r6 c56  Divider -- the divider has focus: heavy and bold, with the tip; no pane shows focus, and the chosen row is quiet
3. r9-r11 c15-c38  Pane -- an [Input](input.md) with focus in the right pane
4. r9-r11 c56  Divider -- in `disabled`: neither pane can give or take a cell
```

```text
── chars ──
The list has focus                       The divider has focus
╭──────────────┬──────────────────────╮  ╭───────── 39% ┳ 61% ─────────────────╮
│  api-gateway │ 12:04 GET /orders    │  │  api-gateway ┃ 12:04 GET /orders    │
│▌ worker      │ 12:04 GET /stock     │  │▌ worker      ┃ 12:04 GET /stock     │
│  billing     │ 12:05 POST /pay      │  │  billing     ┃ 12:05 POST /pay      │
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
F  fg=focus -- the edges of the pane that holds focus
G  fg=focus bold -- the divider with focus or in hand, and its tip
s  bg=selection.fill -- the chosen row
i  bg=selection.inactive -- the chosen row while focus is elsewhere
D  fg=disabled -- a divider that cannot move
```

The pane that holds focus shows it on its own edges: its part of the ring and the dividers beside it, light, in `focus`. The divider is a stop of Tab between its two panes. It is drawn heavy and bold when it has focus, so the two can be told apart without colour. A divider whose panes are both at their limits is not a stop.

### Nested splits

A pane may hold a split, for a column of two beside a column of one. A `hairline` split inside another draws no ring of its own: its divider joins the lines around it. A focused divider has heavy joints at both ends.

```wireframe 80x12 id=nested-80
╭───────────────────┬──────────────────────────────────────────────────────────╮
│ Services          │ Log                                                      │
│ api-gateway       │ 12:04 GET /orders                                        │
│ worker            │                                                          │
│                   │                                                          │
│                   │                                                          │
│                   │                                                          │
│                   ┣━━━━━━━━━━━━━━━━━━━━━━━ 60% ┃ 40% ━━━━━━━━━━━━━━━━━━━━━━━━┫
│                   │ Lines a second                                           │
│                   │ 142                                                      │
│                   │                                                          │
╰───────────────────┴──────────────────────────────────────────────────────────╯
```

```text
Callouts (80x12, 0-based):
1. r0-r11 c20  Divider -- the outer split's, at rest
2. r7 c20-c79  Divider -- the inner split's, with focus: heavy joints at both ends
3. r7 c44-c54  Tip -- a stacked split has no edge free of content, so the tip stands on the divider
```

```text
── chars ──
╭───────────────────┬──────────────────────────────────────────────────────────╮
│ Services          │ Log                                                      │
│ api-gateway       │ 12:04 GET /orders                                        │
│ worker            │                                                          │
│                   │                                                          │
│                   │                                                          │
│                   │                                                          │
│                   ┣━━━━━━━━━━━━━━━━━━━━━━━ 60% ┃ 40% ━━━━━━━━━━━━━━━━━━━━━━━━┫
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

The panes give up cells down to their minimums, in proportion to their shares. Below that the last pane is cut at the ring, with no mark: nothing collapses and nothing stacks by itself.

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
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
R..................R...................R
R..................R...................R
R..................R...................R
R..................R...................R
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
```

A page that is read at 40 columns shows one pane at a time instead: a list that opens a screen, as [the live log](#a-live-log) does.

A pane taller than the split scrolls, as a [Scroll](scroll.md) does, with its mark on the edge at its right: the ring for the last pane, and for the others the blank column before the divider, as a thumb with no track (owner to weigh). The alternative puts the thumb on the divider, where it could be taken for a grip.

### Collapse

Only the program collapses a pane, from a key of its own or a check of the width. The pane and the divider beside it go, the others take the room, and the pane comes back with the share it had. A described page does it by leaving the child out.

### The split in ASCII and without colour

The grip is `:`. A heavy line has no ASCII form, so a held divider is bold.

```wireframe 80x5 id=ascii-80
+--------- 39% + 61% -----------------+  +-------------+ +---------------------+
| server.lua   | print("hello")       |  | server.lua  | | print("hello")      |
| client.lua   |                      |  | client.lua  |:|                     |
| router.lua   |                      |  | router.lua  | |                     |
+--------------+----------------------+  +-------------+ +---------------------+
```

```wireframe 80x5 id=mono-80
╭───────── 39% ┳ 61% ─────────────────╮  ╭─────────────╮ ╭─────────────────────╮
│ server.lua   ┃ print("hello")       │  │ server.lua  │ │ print("hello")      │
│ client.lua   ┃                      │  │ client.lua  │⠿│                     │
│ router.lua   ┃                      │  │ router.lua  │ │                     │
╰──────────────┻──────────────────────╯  ╰─────────────╯ ╰─────────────────────╯
```

```text
── chars ──
╭───────── 39% ┳ 61% ─────────────────╮  ╭─────────────╮ ╭─────────────────────╮
│ server.lua   ┃ print("hello")       │  │ server.lua  │ │ print("hello")      │
│ client.lua   ┃                      │  │ client.lua  │⠿│                     │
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

The [key table](#key-table) and the [mouse table](#mouse-table) below hold for the kind: an arrow along the split moves the focused divider one cell, with Shift five; `=` puts its two panes back; a drag moves the divider under the pointer; a double-click does what `=` does. A divider moves only the two panes beside it and stops at a minimum.

`=` and a double-click share the room the pair has now in the proportion of their `sizes`, so a third pane keeps its cells (owner to weigh). The reference puts every pane back to `sizes`; the alternative does that, and moves panes the person did not touch.

On a touch terminal a drag on the divider arrives as a mouse drag. Its grab zone is three columns wide, one on each side of the line.

### What a described split sends

`change` when a held divider is let go somewhere new, and after a double-click that moved something. The value has one share for each pane, as drawn, with four decimals, and adds up to one:

```text
{ ev = "change", id = "main.browser", value = { 0.3, 0.7 } }
```

The terminal moves the panes at once and keeps the person's shares until the program sends `sizes` that differ from the last ones it sent. To keep a layout, the program stores the value and sends it as `sizes` next time.

On a described page the divider is not a stop of Tab, and the program has the keys: it sends new `sizes` for each press and names the divider in `active`, which draws it as held. On a page that takes no events the dividers are drawn at rest and do not move. In Swift the divider is a stop of its own, and each press writes the binding.

### What the kind remembers

The [state model](#state-model) of the panes holds, with these for a described split.

| State           | Owner                  | Type                     | Reset or clamp rule                                                                                              |
| --------------- | ---------------------- | ------------------------ | ---------------------------------------------------------------------------------------------------------------- |
| Shares          | the node, by its `key` | a fraction for each pane | Start as `sizes`. Changed `sizes` win. A pane added or removed goes back to `sizes`                              |
| Cells of a pane | derived                | Int                      | The share of the room without the dividers, rounded, never under `min`; the last pane takes what rounding leaves |
| Held divider    | the node               | an index, or none        | Set by a press, cleared by the release. `active` draws the same look and does not hold it                        |

A resize keeps the shares, not the cells, so a wider window widens every pane.

### Kind colour

| Part                                | Role           |
| ----------------------------------- | -------------- |
| Ring, divider at rest               | `border`       |
| Edges of the pane that holds focus  | `focus`, light |
| Divider held or with focus, the tip | `focus`, bold  |
| Grip                                | `secondary`    |
| Divider that cannot move            | `disabled`     |

### What a screen reader hears

Each divider is a separator named "Resize panes". Its value is the share of the pane before it, in percent, with 0 and 100 as its ends, and it says whether it lies upright or flat. The grip and the tip are decoration: the value already says what they show.

### A live log

A page that watches five services: what each is doing, how much it writes, and the log of the one that is chosen. It is the composition that `split`, `scroll` and the kinds that move are judged by together.

The list and the chart share the left pane of a `hairline` split, at least 26 columns; the log has the right one, at least 40. The head and the strip stand above the split, the [Key legend](../widgets/key-legend.md) below it.

From a log pane of 72 columns up each line also shows its trace, as here at 120:

```wireframe 120x24 id=log-120
Logs  production                                                                                          ⠹ Live  4m 12s
Lines 12,480   Errors 3   Rate  142 /min ▂▃▃▅▄▆▅▇▆█▇█

╭───────────────────────────────────┬──────────────────────────────────────────────────────────────────────────────────╮
│▌ ⠹ api-gateway            86 /min │ 12:04:52 info  GET /healthz 200 1ms                                 trace 8f21e7 │
│  ⠹ worker                 31 /min │ 12:04:53 info  GET /v1/orders 200 12ms                              trace 8f21ea │
│  ✘ billing                22 /min │ 12:04:54 info  GET /v1/orders 200 14ms                              trace 8f21c0 │
│  ⠹ search                  3 /min │ 12:04:55 info  GET /v1/stock/118 200 3ms                            trace 8f21c4 │
│  ○ cron                      idle │ 12:04:56 info  POST /v1/orders 201 41ms                             trace 8f21d1 │
│                                   │ 12:04:57 warn  retry 1 of 3: inventory timed out after 2s           trace 8f21d1 │
│                                   │ 12:04:58 info  GET /v1/orders/9931 200 9ms                          trace 8f21e0 │
│                                   │ 12:04:59 error inventory: connection refused 10.0.4.12:8443         trace 8f21d1 │
│                                   │ 12:05:00 info  GET /healthz 200 1ms                                 trace 8f21e7 │
│                                   │ 12:05:01 info  GET /v1/orders 200 12ms                              trace 8f21ea │
│                                   │ 12:05:02 info  GET /v1/orders 200 14ms                              trace 8f21c0 │
│                                   │ 12:05:03 info  GET /v1/stock/118 200 3ms                            trace 8f21c4 │
│                                   │ 12:05:04 info  POST /v1/orders 201 41ms                             trace 8f21d1 │
│ Lines a minute                    │ 12:05:05 warn  retry 1 of 3: inventory timed out after 2s           trace 8f21d1 │
│                   ▁  ▁▃▁ ▃▅▅▃▆█▇█ │ 12:05:06 info  GET /v1/orders/9931 200 9ms                          trace 8f21e0 │
│        ▁▃▂▅▃▂▄▆▅▄▇█▇▆████████████ │ 12:05:07 error inventory: connection refused 10.0.4.12:8443         trace 8f21d1 │
│ ▂▄▃▆█▇▆██████████████████████████ │ 12:05:08 info  GET /healthz 200 1ms                                 trace 8f21e7 │
│ █████████████████████████████████ │ 12:05:09 info  GET /v1/orders 200 12ms                              trace 8f21ea █
╰───────────────────────────────────┴──────────────────────────────────────────────────────────────────────────────────╯
↑↓ choose · J K scroll · tab divider · q quit
```

```text
Callouts (120x24, 0-based):
1. r0 c0-c119  Head -- the page's title; at the right a [Spinner](spinner.md) and an [Elapsed](elapsed.md), how long the stream has been open
2. r1 c0-c119  Strip -- counts and a [Rate](rate.md); at 80 columns and up a [Chart](chart.md) of the last minutes as a sparkline
3. r4-r8 c1-c35  Services -- a [List](list.md): a mark, the name, the rate; its part of the ring is in `focus`
4. r17-r21 c1-c35  Chart -- a [Chart](chart.md) with `bars`: the lines of all services, minute by minute
5. r3-r22 c36  Divider -- a stop of its own: Tab goes from the list to it
6. r4-r21 c38-c117  Log -- a [Scroll](scroll.md) with `stick`; the newest line is the last row
7. r21 c119  Mark -- on the ring, on the last row: the end is in sight
8. r23  Key legend -- the keys that do something now
```

```text
── chars ──
Logs  production                                                                                          ⠹ Live  4m 12s
Lines 12,480   Errors 3   Rate  142 /min ▂▃▃▅▄▆▅▇▆█▇█

╭───────────────────────────────────┬──────────────────────────────────────────────────────────────────────────────────╮
│▌ ⠹ api-gateway            86 /min │ 12:04:52 info  GET /healthz 200 1ms                                 trace 8f21e7 │
│  ⠹ worker                 31 /min │ 12:04:53 info  GET /v1/orders 200 12ms                              trace 8f21ea │
│  ✘ billing                22 /min │ 12:04:54 info  GET /v1/orders 200 14ms                              trace 8f21c0 │
│  ⠹ search                  3 /min │ 12:04:55 info  GET /v1/stock/118 200 3ms                            trace 8f21c4 │
│  ○ cron                      idle │ 12:04:56 info  POST /v1/orders 201 41ms                             trace 8f21d1 │
│                                   │ 12:04:57 warn  retry 1 of 3: inventory timed out after 2s           trace 8f21d1 │
│                                   │ 12:04:58 info  GET /v1/orders/9931 200 9ms                          trace 8f21e0 │
│                                   │ 12:04:59 error inventory: connection refused 10.0.4.12:8443         trace 8f21d1 │
│                                   │ 12:05:00 info  GET /healthz 200 1ms                                 trace 8f21e7 │
│                                   │ 12:05:01 info  GET /v1/orders 200 12ms                              trace 8f21ea │
│                                   │ 12:05:02 info  GET /v1/orders 200 14ms                              trace 8f21c0 │
│                                   │ 12:05:03 info  GET /v1/stock/118 200 3ms                            trace 8f21c4 │
│                                   │ 12:05:04 info  POST /v1/orders 201 41ms                             trace 8f21d1 │
│ Lines a minute                    │ 12:05:05 warn  retry 1 of 3: inventory timed out after 2s           trace 8f21d1 │
│                   ▁  ▁▃▁ ▃▅▅▃▆█▇█ │ 12:05:06 info  GET /v1/orders/9931 200 9ms                          trace 8f21e0 │
│        ▁▃▂▅▃▂▄▆▅▄▇█▇▆████████████ │ 12:05:07 error inventory: connection refused 10.0.4.12:8443         trace 8f21d1 │
│ ▂▄▃▆█▇▆██████████████████████████ │ 12:05:08 info  GET /healthz 200 1ms                                 trace 8f21e7 │
│ █████████████████████████████████ │ 12:05:09 info  GET /v1/orders 200 12ms                              trace 8f21ea █
╰───────────────────────────────────┴──────────────────────────────────────────────────────────────────────────────────╯
↑↓ choose · J K scroll · tab divider · q quit
── style ──
BBBBSSSSSSSSSSSS..........................................................................................A.....SSSSSSSS
SSSSSS.........SSSSSSSe...SSSSS....SSSSS.AAAAAAAAAAAA

FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
FAsusssssssssssssssssssssssstttttttsF.SSSSSSSS.SSSSSS.....................................................SSSSSSSSSSSS.R
F..A........................SSSSSSS.F.SSSSSSSS.SSSSSS.....................................................SSSSSSSSSSSS.R
F..e........................SSSSSSS.F.SSSSSSSS.SSSSSS.....................................................SSSSSSSSSSSS.R
F..A.........................SSSSSS.F.SSSSSSSS.SSSSSS.....................................................SSSSSSSSSSSS.R
F..S...........................SSSS.F.SSSSSSSS.SSSSSS.....................................................SSSSSSSSSSSS.R
F...................................F.SSSSSSSS.wwwwww.....................................................SSSSSSSSSSSS.R
F...................................F.SSSSSSSS.SSSSSS.....................................................SSSSSSSSSSSS.R
F...................................F.SSSSSSSS.eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee.........SSSSSSSSSSSS.R
F...................................F.SSSSSSSS.SSSSSS.....................................................SSSSSSSSSSSS.R
F...................................F.SSSSSSSS.SSSSSS.....................................................SSSSSSSSSSSS.R
F...................................F.SSSSSSSS.SSSSSS.....................................................SSSSSSSSSSSS.R
F...................................F.SSSSSSSS.SSSSSS.....................................................SSSSSSSSSSSS.R
F...................................F.SSSSSSSS.SSSSSS.....................................................SSSSSSSSSSSS.R
F.SSSSSSSSSSSSSS....................F.SSSSSSSS.wwwwww.....................................................SSSSSSSSSSSS.R
F...................A..AAA.AAAAAAAA.F.SSSSSSSS.SSSSSS.....................................................SSSSSSSSSSSS.R
F........AAAAAAAAAAAAAAAAAAAAAAAAAA.F.SSSSSSSS.eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee.........SSSSSSSSSSSS.R
F.AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA.F.SSSSSSSS.SSSSSS.....................................................SSSSSSSSSSSS.R
F.AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA.F.SSSSSSSS.SSSSSS.....................................................SSSSSSSSSSSS.A
FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
HHSSSSSSSRRRHHHSSSSSSSRRRHHHSSSSSSSSRRRHSSSSS
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, spinners, marks and the caps of the pill
S  fg=secondary -- times, captions, chips and content fading at an edge
H  fg=secondary bold -- keys and column captions
B  bold -- the title
F  fg=focus -- the edges of the pane that holds focus
s  bg=selection.fill -- the chosen row
t  fg=secondary bg=selection.fill -- the quiet end of the chosen row
u  fg=accent bg=selection.fill -- the mark of the chosen row
e  fg=error -- errors
w  fg=warning -- warnings
```

At 80:

```wireframe 80x22 id=log-80
Logs  production                                                  ⠹ Live  4m 12s
Lines 12,480   Errors 3   Rate  142 /min ▂▃▃▅▄▆▅▇▆█▇█

╭──────────────────────────┬───────────────────────────────────────────────────╮
│▌ ⠹ api-gateway   86 /min │ 12:04:54 info  GET /v1/orders 200 14ms            │
│  ⠹ worker        31 /min │ 12:04:55 info  GET /v1/stock/118 200 3ms          │
│  ✘ billing       22 /min │ 12:04:56 info  POST /v1/orders 201 41ms           │
│  ⠹ search         3 /min │ 12:04:57 warn  retry 1 of 3: inventory timed out… │
│  ○ cron             idle │ 12:04:58 info  GET /v1/orders/9931 200 9ms        │
│                          │ 12:04:59 error inventory: connection refused 10.… │
│                          │ 12:05:00 info  GET /healthz 200 1ms               │
│                          │ 12:05:01 info  GET /v1/orders 200 12ms            │
│                          │ 12:05:02 info  GET /v1/orders 200 14ms            │
│                          │ 12:05:03 info  GET /v1/stock/118 200 3ms          │
│                          │ 12:05:04 info  POST /v1/orders 201 41ms           │
│ Lines a minute           │ 12:05:05 warn  retry 1 of 3: inventory timed out… │
│              ▁ ▁▃ ▅▅▃█▇█ │ 12:05:06 info  GET /v1/orders/9931 200 9ms        │
│      ▃▂▅▃▄▆▄▇█▆█████████ │ 12:05:07 error inventory: connection refused 10.… │
│ ▄▃█▇▆███████████████████ │ 12:05:08 info  GET /healthz 200 1ms               │
│ ████████████████████████ │ 12:05:09 info  GET /v1/orders 200 12ms            █
╰──────────────────────────┴───────────────────────────────────────────────────╯
↑↓ choose · J K scroll · tab divider · q quit
```

```text
Callouts (80x22, 0-based):
1. r0 c0-c79  Head -- the page's title; at the right a [Spinner](spinner.md) and an [Elapsed](elapsed.md), how long the stream has been open
2. r1 c0-c79  Strip -- counts and a [Rate](rate.md); at 80 columns and up a [Chart](chart.md) of the last minutes as a sparkline
3. r4-r8 c1-c26  Services -- a [List](list.md): a mark, the name, the rate; its part of the ring is in `focus`
4. r15-r19 c1-c26  Chart -- a [Chart](chart.md) with `bars`: the lines of all services, minute by minute
5. r3-r20 c27  Divider -- a stop of its own: Tab goes from the list to it
6. r4-r19 c29-c77  Log -- a [Scroll](scroll.md) with `stick`; the newest line is the last row
7. r19 c79  Mark -- on the ring, on the last row: the end is in sight
8. r21  Key legend -- the keys that do something now
```

```text
── chars ──
Logs  production                                                  ⠹ Live  4m 12s
Lines 12,480   Errors 3   Rate  142 /min ▂▃▃▅▄▆▅▇▆█▇█

╭──────────────────────────┬───────────────────────────────────────────────────╮
│▌ ⠹ api-gateway   86 /min │ 12:04:54 info  GET /v1/orders 200 14ms            │
│  ⠹ worker        31 /min │ 12:04:55 info  GET /v1/stock/118 200 3ms          │
│  ✘ billing       22 /min │ 12:04:56 info  POST /v1/orders 201 41ms           │
│  ⠹ search         3 /min │ 12:04:57 warn  retry 1 of 3: inventory timed out… │
│  ○ cron             idle │ 12:04:58 info  GET /v1/orders/9931 200 9ms        │
│                          │ 12:04:59 error inventory: connection refused 10.… │
│                          │ 12:05:00 info  GET /healthz 200 1ms               │
│                          │ 12:05:01 info  GET /v1/orders 200 12ms            │
│                          │ 12:05:02 info  GET /v1/orders 200 14ms            │
│                          │ 12:05:03 info  GET /v1/stock/118 200 3ms          │
│                          │ 12:05:04 info  POST /v1/orders 201 41ms           │
│ Lines a minute           │ 12:05:05 warn  retry 1 of 3: inventory timed out… │
│              ▁ ▁▃ ▅▅▃█▇█ │ 12:05:06 info  GET /v1/orders/9931 200 9ms        │
│      ▃▂▅▃▄▆▄▇█▆█████████ │ 12:05:07 error inventory: connection refused 10.… │
│ ▄▃█▇▆███████████████████ │ 12:05:08 info  GET /healthz 200 1ms               │
│ ████████████████████████ │ 12:05:09 info  GET /v1/orders 200 12ms            █
╰──────────────────────────┴───────────────────────────────────────────────────╯
↑↓ choose · J K scroll · tab divider · q quit
── style ──
BBBBSSSSSSSSSSSS..................................................A.....SSSSSSSS
SSSSSS.........SSSSSSSe...SSSSS....SSSSS.AAAAAAAAAAAA

FFFFFFFFFFFFFFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
FAsussssssssssssssstttttttsF.SSSSSSSS.SSSSSS...................................R
F..A...............SSSSSSS.F.SSSSSSSS.SSSSSS...................................R
F..e...............SSSSSSS.F.SSSSSSSS.SSSSSS...................................R
F..A................SSSSSS.F.SSSSSSSS.wwwwww...................................R
F..S..................SSSS.F.SSSSSSSS.SSSSSS...................................R
F..........................F.SSSSSSSS.eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee.R
F..........................F.SSSSSSSS.SSSSSS...................................R
F..........................F.SSSSSSSS.SSSSSS...................................R
F..........................F.SSSSSSSS.SSSSSS...................................R
F..........................F.SSSSSSSS.SSSSSS...................................R
F..........................F.SSSSSSSS.SSSSSS...................................R
F.SSSSSSSSSSSSSS...........F.SSSSSSSS.wwwwww...................................R
F..............A.AA.AAAAAA.F.SSSSSSSS.SSSSSS...................................R
F......AAAAAAAAAAAAAAAAAAA.F.SSSSSSSS.eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee.R
F.AAAAAAAAAAAAAAAAAAAAAAAA.F.SSSSSSSS.SSSSSS...................................R
F.AAAAAAAAAAAAAAAAAAAAAAAA.F.SSSSSSSS.SSSSSS...................................A
FFFFFFFFFFFFFFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
HHSSSSSSSRRRHHHSSSSSSSRRRHHHSSSSSSSSRRRHSSSSS
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, spinners, marks and the caps of the pill
S  fg=secondary -- times, captions, chips and content fading at an edge
H  fg=secondary bold -- keys and column captions
B  bold -- the title
F  fg=focus -- the edges of the pane that holds focus
s  bg=selection.fill -- the chosen row
t  fg=secondary bg=selection.fill -- the quiet end of the chosen row
u  fg=accent bg=selection.fill -- the mark of the chosen row
e  fg=error -- errors
w  fg=warning -- warnings
```

Under 69 columns the two minimums do not fit, and the program shows two screens in place of the split. At 40 the list is the first:

```wireframe 40x20 id=log-list-40
Logs  production          ⠹ Live  4m 12s
Lines 12,480   Errors 3   Rate  142 /min
╭──────────────────────────────────────╮
│▌ ⠹ api-gateway               86 /min │
│  ⠹ worker                    31 /min │
│  ✘ billing                   22 /min │
│  ⠹ search                     3 /min │
│  ○ cron                         idle │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│ Lines a minute                       │
│                   ▁  ▁▃▁ ▃▅▅▃▆█▇█    │
│        ▁▃▂▅▃▂▄▆▅▄▇█▇▆████████████    │
│ ▂▄▃▆█▇▆██████████████████████████    │
│ █████████████████████████████████    │
╰──────────────────────────────────────╯
↑↓ choose · ⏎ open
```

```text
Callouts (40x20, 0-based):
1. r0 c26-c39  State -- at the right of the title
2. r3-r7 c1-c38  Services -- a [List](list.md): a mark, the name, the rate; its part of the ring is in `focus`
3. r13-r17 c1-c38  Chart -- a [Chart](chart.md) with `bars`: the lines of all services, minute by minute
4. r19  Key legend -- Enter opens the chosen service's log
```

```text
── chars ──
Logs  production          ⠹ Live  4m 12s
Lines 12,480   Errors 3   Rate  142 /min
╭──────────────────────────────────────╮
│▌ ⠹ api-gateway               86 /min │
│  ⠹ worker                    31 /min │
│  ✘ billing                   22 /min │
│  ⠹ search                     3 /min │
│  ○ cron                         idle │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│ Lines a minute                       │
│                   ▁  ▁▃▁ ▃▅▅▃▆█▇█    │
│        ▁▃▂▅▃▂▄▆▅▄▇█▇▆████████████    │
│ ▂▄▃▆█▇▆██████████████████████████    │
│ █████████████████████████████████    │
╰──────────────────────────────────────╯
↑↓ choose · ⏎ open
── style ──
BBBBSSSSSSSSSSSS..........A.....SSSSSSSS
SSSSSS.........SSSSSSSe...SSSSS....SSSSS
FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF
FAsussssssssssssssssssssssssssstttttttsF
F..A...........................SSSSSSS.F
F..e...........................SSSSSSS.F
F..A............................SSSSSS.F
F..S..............................SSSS.F
F......................................F
F......................................F
F......................................F
F......................................F
F......................................F
F.SSSSSSSSSSSSSS.......................F
F...................A..AAA.AAAAAAAA....F
F........AAAAAAAAAAAAAAAAAAAAAAAAAA....F
F.AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA....F
F.AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA....F
FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF
HHSSSSSSSRRRHSSSSS
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, spinners, marks and the caps of the pill
S  fg=secondary -- times, captions, chips and content fading at an edge
H  fg=secondary bold -- keys and column captions
B  bold -- the title
F  fg=focus -- the edges of the pane that holds focus
s  bg=selection.fill -- the chosen row
t  fg=secondary bg=selection.fill -- the quiet end of the chosen row
u  fg=accent bg=selection.fill -- the mark of the chosen row
e  fg=error -- errors
```

Enter opens the log of the chosen service, with a title that leads back:

```wireframe 40x20 id=log-40
‹ Services  api-gateway           ⠹ Live
Lines 12,480   Errors 3   Rate  142 /min
╭──────────────────────────────────────╮
│ 12:04:55 · GET /v1/stock/118 200 3ms │
│ 12:04:56 · POST /v1/orders 201 41ms  │
│ 12:04:57 ! retry 1 of 3: inventory … │
│ 12:04:58 · GET /v1/orders/9931 200 … │
│ 12:04:59 x inventory: connection re… │
│ 12:05:00 · GET /healthz 200 1ms      │
│ 12:05:01 · GET /v1/orders 200 12ms   │
│ 12:05:02 · GET /v1/orders 200 14ms   │
│ 12:05:03 · GET /v1/stock/118 200 3ms │
│ 12:05:04 · POST /v1/orders 201 41ms  │
│ 12:05:05 ! retry 1 of 3: inventory … │
│ 12:05:06 · GET /v1/orders/9931 200 … │
│ 12:05:07 x inventory: connection re… │
│ 12:05:08 · GET /healthz 200 1ms      │
│ 12:05:09 · GET /v1/orders 200 12ms   █
╰──────────────────────────────────────╯
J K scroll · esc back
```

```text
Callouts (40x20, 0-based):
1. r0 c0-c9  Back -- to the list, as Escape
2. r0 c12-c22  Title -- the service whose log this is
3. r3-r17 c1-c38  Log -- the level is one character here: `·`, `!` or `x`
4. r17 c39  Mark -- on the ring
```

```text
── chars ──
‹ Services  api-gateway           ⠹ Live
Lines 12,480   Errors 3   Rate  142 /min
╭──────────────────────────────────────╮
│ 12:04:55 · GET /v1/stock/118 200 3ms │
│ 12:04:56 · POST /v1/orders 201 41ms  │
│ 12:04:57 ! retry 1 of 3: inventory … │
│ 12:04:58 · GET /v1/orders/9931 200 … │
│ 12:04:59 x inventory: connection re… │
│ 12:05:00 · GET /healthz 200 1ms      │
│ 12:05:01 · GET /v1/orders 200 12ms   │
│ 12:05:02 · GET /v1/orders 200 14ms   │
│ 12:05:03 · GET /v1/stock/118 200 3ms │
│ 12:05:04 · POST /v1/orders 201 41ms  │
│ 12:05:05 ! retry 1 of 3: inventory … │
│ 12:05:06 · GET /v1/orders/9931 200 … │
│ 12:05:07 x inventory: connection re… │
│ 12:05:08 · GET /healthz 200 1ms      │
│ 12:05:09 · GET /v1/orders 200 12ms   █
╰──────────────────────────────────────╯
J K scroll · esc back
── style ──
AA........BBBBBBBBBBBBB...........A
SSSSSS.........SSSSSSSe...SSSSS....SSSSS
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
R.SSSSSSSS.SS..........................R
R.SSSSSSSS.SS..........................R
R.SSSSSSSS.ww..........................R
R.SSSSSSSS.SS..........................R
R.SSSSSSSS.eeeeeeeeeeeeeeeeeeeeeeeeeee.R
R.SSSSSSSS.SS..........................R
R.SSSSSSSS.SS..........................R
R.SSSSSSSS.SS..........................R
R.SSSSSSSS.SS..........................R
R.SSSSSSSS.SS..........................R
R.SSSSSSSS.ww..........................R
R.SSSSSSSS.SS..........................R
R.SSSSSSSS.eeeeeeeeeeeeeeeeeeeeeeeeeee.R
R.SSSSSSSS.SS..........................R
R.SSSSSSSS.SS..........................A
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
HHHSSSSSSSRRRHHHSSSSS
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, spinners, marks and the caps of the pill
S  fg=secondary -- times, captions, chips and content fading at an edge
H  fg=secondary bold -- keys and column captions
B  bold -- the title
e  fg=error -- errors
w  fg=warning -- warnings
```

#### Its keys

| Key              | Where                | Effect                                                                  |
| ---------------- | -------------------- | ----------------------------------------------------------------------- |
| Up, Down         | the list             | Chooses a service; the log follows the choice at once and shows its end |
| Enter, Escape    | on two screens       | Opens the log; goes back to the list                                    |
| J, K             | anywhere             | Moves the log down or up by one row; Shift for a page                   |
| F                | the log is let go    | Follows the end again, as a press on the pill                           |
| Tab              | anywhere             | List, divider, and the button that tries again when there is one        |
| Left, Right, `=` | the divider          | Moves it; puts it back                                                  |
| R                | the stream is closed | Tries again                                                             |
| Q                | anywhere             | Quits                                                                   |

The log takes no focus: a scroll never does. J and K reach it from the list, so a person reads the log without leaving the row they chose. The legend lists only the keys that do something now.

#### While it follows

Two more lines have come in. Compare with the page at 80 columns above: every row of the log moved up by two, in the frame that brought the lines, and nothing else moved but the count.

```wireframe 80x22 id=log-grown-80
Logs  production                                                  ⠹ Live  4m 12s
Lines 12,482   Errors 3   Rate  142 /min ▂▃▃▅▄▆▅▇▆█▇█

╭──────────────────────────┬───────────────────────────────────────────────────╮
│▌ ⠹ api-gateway   86 /min │ 12:04:56 info  POST /v1/orders 201 41ms           │
│  ⠹ worker        31 /min │ 12:04:57 warn  retry 1 of 3: inventory timed out… │
│  ✘ billing       22 /min │ 12:04:58 info  GET /v1/orders/9931 200 9ms        │
│  ⠹ search         3 /min │ 12:04:59 error inventory: connection refused 10.… │
│  ○ cron             idle │ 12:05:00 info  GET /healthz 200 1ms               │
│                          │ 12:05:01 info  GET /v1/orders 200 12ms            │
│                          │ 12:05:02 info  GET /v1/orders 200 14ms            │
│                          │ 12:05:03 info  GET /v1/stock/118 200 3ms          │
│                          │ 12:05:04 info  POST /v1/orders 201 41ms           │
│                          │ 12:05:05 warn  retry 1 of 3: inventory timed out… │
│                          │ 12:05:06 info  GET /v1/orders/9931 200 9ms        │
│ Lines a minute           │ 12:05:07 error inventory: connection refused 10.… │
│              ▁ ▁▃ ▅▅▃█▇█ │ 12:05:08 info  GET /healthz 200 1ms               │
│      ▃▂▅▃▄▆▄▇█▆█████████ │ 12:05:09 info  GET /v1/orders 200 12ms            │
│ ▄▃█▇▆███████████████████ │ 12:05:10 info  GET /v1/orders 200 14ms            │
│ ████████████████████████ │ 12:05:11 info  GET /v1/stock/118 200 3ms          █
╰──────────────────────────┴───────────────────────────────────────────────────╯
↑↓ choose · J K scroll · tab divider · q quit
```

```text
Callouts (80x22, 0-based):
1. r19 c29-c77  New line -- two lines came in; each row moved up by two
2. r1 c6-c11  Count -- `Lines` went up by two in the same frame
```

#### While it is let go

K has moved the log up. The end is one press away, on the pill or on F:

```wireframe 80x22 id=log-back-80
Logs  production                                                  ⠹ Live  4m 12s
Lines 12,480   Errors 3   Rate  142 /min ▂▃▃▅▄▆▅▇▆█▇█

╭──────────────────────────┬───────────────────────────────────────────────────╮
│▌ ⠹ api-gateway   86 /min │ 12:04:48 info  POST /v1/orders 201 41ms           │
│  ⠹ worker        31 /min │ 12:04:49 warn  retry 1 of 3: inventory timed out… │
│  ✘ billing       22 /min │ 12:04:50 info  GET /v1/orders/9931 200 9ms        │
│  ⠹ search         3 /min │ 12:04:51 error inventory: connection refused 10.… │
│  ○ cron             idle │ 12:04:52 info  GET /healthz 200 1ms               │
│                          │ 12:04:53 info  GET /v1/orders 200 12ms            │
│                          │ 12:04:54 info  GET /v1/orders 200 14ms            │
│                          │ 12:04:55 info  GET /v1/stock/118 200 3ms          │
│                          │ 12:04:56 info  POST /v1/orders 201 41ms           │
│                          │ 12:04:57 warn  retry 1 of 3: inventory timed out… │
│                          │ 12:04:58 info  GET /v1/orders/9931 200 9ms        │
│ Lines a minute           │ 12:04:59 error inventory: connection refused 10.… │
│              ▁ ▁▃ ▅▅▃█▇█ │ 12:05:00 info  GET /healthz 200 1ms               │
│      ▃▂▅▃▄▆▄▇█▆█████████ │ 12:05:01 info  GET /v1/orders 200 12ms            │
│ ▄▃█▇▆███████████████████ │ 12:05:02 info  GET /v1/orders 200 14ms            █
│ ████████████████████████ │ 12:05:03 info  GET /v1/stock/118 200 3ms      ▐˅▌ │
╰──────────────────────────┴───────────────────────────────────────────────────╯
↑↓ choose · J K scroll · f follow · tab divider · q quit
```

```text
Callouts (80x22, 0-based):
1. r19 c75-c77  Pill -- the end is below; nothing has come in since
2. r18 c79  Mark -- one row above the bottom of the ring
3. r21  Key legend -- `f follow` is listed while the log is let go
```

```text
── chars ──
Logs  production                                                  ⠹ Live  4m 12s
Lines 12,480   Errors 3   Rate  142 /min ▂▃▃▅▄▆▅▇▆█▇█

╭──────────────────────────┬───────────────────────────────────────────────────╮
│▌ ⠹ api-gateway   86 /min │ 12:04:48 info  POST /v1/orders 201 41ms           │
│  ⠹ worker        31 /min │ 12:04:49 warn  retry 1 of 3: inventory timed out… │
│  ✘ billing       22 /min │ 12:04:50 info  GET /v1/orders/9931 200 9ms        │
│  ⠹ search         3 /min │ 12:04:51 error inventory: connection refused 10.… │
│  ○ cron             idle │ 12:04:52 info  GET /healthz 200 1ms               │
│                          │ 12:04:53 info  GET /v1/orders 200 12ms            │
│                          │ 12:04:54 info  GET /v1/orders 200 14ms            │
│                          │ 12:04:55 info  GET /v1/stock/118 200 3ms          │
│                          │ 12:04:56 info  POST /v1/orders 201 41ms           │
│                          │ 12:04:57 warn  retry 1 of 3: inventory timed out… │
│                          │ 12:04:58 info  GET /v1/orders/9931 200 9ms        │
│ Lines a minute           │ 12:04:59 error inventory: connection refused 10.… │
│              ▁ ▁▃ ▅▅▃█▇█ │ 12:05:00 info  GET /healthz 200 1ms               │
│      ▃▂▅▃▄▆▄▇█▆█████████ │ 12:05:01 info  GET /v1/orders 200 12ms            │
│ ▄▃█▇▆███████████████████ │ 12:05:02 info  GET /v1/orders 200 14ms            █
│ ████████████████████████ │ 12:05:03 info  GET /v1/stock/118 200 3ms      ▐˅▌ │
╰──────────────────────────┴───────────────────────────────────────────────────╯
↑↓ choose · J K scroll · f follow · tab divider · q quit
── style ──
BBBBSSSSSSSSSSSS..................................................A.....SSSSSSSS
SSSSSS.........SSSSSSSe...SSSSS....SSSSS.AAAAAAAAAAAA

FFFFFFFFFFFFFFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
FAsussssssssssssssstttttttsF.SSSSSSSS.SSSSSS...................................R
F..A...............SSSSSSS.F.SSSSSSSS.wwwwww...................................R
F..e...............SSSSSSS.F.SSSSSSSS.SSSSSS...................................R
F..A................SSSSSS.F.SSSSSSSS.eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee.R
F..S..................SSSS.F.SSSSSSSS.SSSSSS...................................R
F..........................F.SSSSSSSS.SSSSSS...................................R
F..........................F.SSSSSSSS.SSSSSS...................................R
F..........................F.SSSSSSSS.SSSSSS...................................R
F..........................F.SSSSSSSS.SSSSSS...................................R
F..........................F.SSSSSSSS.wwwwww...................................R
F..........................F.SSSSSSSS.SSSSSS...................................R
F.SSSSSSSSSSSSSS...........F.SSSSSSSS.eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee.R
F..............A.AA.AAAAAA.F.SSSSSSSS.SSSSSS...................................R
F......AAAAAAAAAAAAAAAAAAA.F.SSSSSSSS.SSSSSS...................................R
F.AAAAAAAAAAAAAAAAAAAAAAAA.F.SSSSSSSS.SSSSSS...................................A
F.AAAAAAAAAAAAAAAAAAAAAAAA.F.SSSSSSSS.SSSSSS...............................APA.R
FFFFFFFFFFFFFFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
HHSSSSSSSRRRHHHSSSSSSSRRRHSSSSSSSRRRHHHSSSSSSSSRRRHSSSSS
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, spinners, marks and the caps of the pill
S  fg=secondary -- times, captions, chips and content fading at an edge
H  fg=secondary bold -- keys and column captions
B  bold -- the title
F  fg=focus -- the edges of the pane that holds focus
P  fg=contrast bg=accent bold -- the label of a raised button or pill
s  bg=selection.fill -- the chosen row
t  fg=secondary bg=selection.fill -- the quiet end of the chosen row
u  fg=accent bg=selection.fill -- the mark of the chosen row
e  fg=error -- errors
w  fg=warning -- warnings
```

A while later 38 lines have come in. The rows in sight are the rows that were in sight; the thumb is smaller and higher, and the pill counts:

```wireframe 80x22 id=log-back-grown-80
Logs  production                                                  ⠹ Live  4m 12s
Lines 12,518   Errors 3   Rate  142 /min ▂▃▃▅▄▆▅▇▆█▇█

╭──────────────────────────┬───────────────────────────────────────────────────╮
│▌ ⠹ api-gateway   86 /min │ 12:04:48 info  POST /v1/orders 201 41ms           │
│  ⠹ worker        31 /min │ 12:04:49 warn  retry 1 of 3: inventory timed out… │
│  ✘ billing       22 /min │ 12:04:50 info  GET /v1/orders/9931 200 9ms        │
│  ⠹ search         3 /min │ 12:04:51 error inventory: connection refused 10.… │
│  ○ cron             idle │ 12:04:52 info  GET /healthz 200 1ms               │
│                          │ 12:04:53 info  GET /v1/orders 200 12ms            │
│                          │ 12:04:54 info  GET /v1/orders 200 14ms            │
│                          │ 12:04:55 info  GET /v1/stock/118 200 3ms          │
│                          │ 12:04:56 info  POST /v1/orders 201 41ms           │
│                          │ 12:04:57 warn  retry 1 of 3: inventory timed out… │
│                          │ 12:04:58 info  GET /v1/orders/9931 200 9ms        │
│ Lines a minute           │ 12:04:59 error inventory: connection refused 10.… │
│              ▁ ▁▃ ▅▅▃█▇█ │ 12:05:00 info  GET /healthz 200 1ms               │
│      ▃▂▅▃▄▆▄▇█▆█████████ │ 12:05:01 info  GET /v1/orders 200 12ms            │
│ ▄▃█▇▆███████████████████ │ 12:05:02 info  GET /v1/orders 200 14ms            █
│ ████████████████████████ │ 12:05:03 info  GET /v1/stock/118 ▐˅ 38 new lines▌ │
╰──────────────────────────┴───────────────────────────────────────────────────╯
↑↓ choose · J K scroll · f follow · tab divider · q quit
```

```text
Callouts (80x22, 0-based):
1. r19  Pill -- 38 lines came in; the rows in sight are the same as before
```

```text
── chars ──
Logs  production                                                  ⠹ Live  4m 12s
Lines 12,518   Errors 3   Rate  142 /min ▂▃▃▅▄▆▅▇▆█▇█

╭──────────────────────────┬───────────────────────────────────────────────────╮
│▌ ⠹ api-gateway   86 /min │ 12:04:48 info  POST /v1/orders 201 41ms           │
│  ⠹ worker        31 /min │ 12:04:49 warn  retry 1 of 3: inventory timed out… │
│  ✘ billing       22 /min │ 12:04:50 info  GET /v1/orders/9931 200 9ms        │
│  ⠹ search         3 /min │ 12:04:51 error inventory: connection refused 10.… │
│  ○ cron             idle │ 12:04:52 info  GET /healthz 200 1ms               │
│                          │ 12:04:53 info  GET /v1/orders 200 12ms            │
│                          │ 12:04:54 info  GET /v1/orders 200 14ms            │
│                          │ 12:04:55 info  GET /v1/stock/118 200 3ms          │
│                          │ 12:04:56 info  POST /v1/orders 201 41ms           │
│                          │ 12:04:57 warn  retry 1 of 3: inventory timed out… │
│                          │ 12:04:58 info  GET /v1/orders/9931 200 9ms        │
│ Lines a minute           │ 12:04:59 error inventory: connection refused 10.… │
│              ▁ ▁▃ ▅▅▃█▇█ │ 12:05:00 info  GET /healthz 200 1ms               │
│      ▃▂▅▃▄▆▄▇█▆█████████ │ 12:05:01 info  GET /v1/orders 200 12ms            │
│ ▄▃█▇▆███████████████████ │ 12:05:02 info  GET /v1/orders 200 14ms            █
│ ████████████████████████ │ 12:05:03 info  GET /v1/stock/118 ▐˅ 38 new lines▌ │
╰──────────────────────────┴───────────────────────────────────────────────────╯
↑↓ choose · J K scroll · f follow · tab divider · q quit
── style ──
BBBBSSSSSSSSSSSS..................................................A.....SSSSSSSS
SSSSSS.........SSSSSSSe...SSSSS....SSSSS.AAAAAAAAAAAA

FFFFFFFFFFFFFFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
FAsussssssssssssssstttttttsF.SSSSSSSS.SSSSSS...................................R
F..A...............SSSSSSS.F.SSSSSSSS.wwwwww...................................R
F..e...............SSSSSSS.F.SSSSSSSS.SSSSSS...................................R
F..A................SSSSSS.F.SSSSSSSS.eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee.R
F..S..................SSSS.F.SSSSSSSS.SSSSSS...................................R
F..........................F.SSSSSSSS.SSSSSS...................................R
F..........................F.SSSSSSSS.SSSSSS...................................R
F..........................F.SSSSSSSS.SSSSSS...................................R
F..........................F.SSSSSSSS.SSSSSS...................................R
F..........................F.SSSSSSSS.wwwwww...................................R
F..........................F.SSSSSSSS.SSSSSS...................................R
F.SSSSSSSSSSSSSS...........F.SSSSSSSS.eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee.R
F..............A.AA.AAAAAA.F.SSSSSSSS.SSSSSS...................................R
F......AAAAAAAAAAAAAAAAAAA.F.SSSSSSSS.SSSSSS...................................R
F.AAAAAAAAAAAAAAAAAAAAAAAA.F.SSSSSSSS.SSSSSS...................................A
F.AAAAAAAAAAAAAAAAAAAAAAAA.F.SSSSSSSS.SSSSSS..................APPPPPPPPPPPPPPA.R
FFFFFFFFFFFFFFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
HHSSSSSSSRRRHHHSSSSSSSRRRHSSSSSSSRRRHHHSSSSSSSSRRRHSSSSS
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, spinners, marks and the caps of the pill
S  fg=secondary -- times, captions, chips and content fading at an edge
H  fg=secondary bold -- keys and column captions
B  bold -- the title
F  fg=focus -- the edges of the pane that holds focus
P  fg=contrast bg=accent bold -- the label of a raised button or pill
s  bg=selection.fill -- the chosen row
t  fg=secondary bg=selection.fill -- the quiet end of the chosen row
u  fg=accent bg=selection.fill -- the mark of the chosen row
e  fg=error -- errors
w  fg=warning -- warnings
```

```wireframe 120x24 id=log-back-grown-120
Logs  production                                                                                          ⠹ Live  4m 12s
Lines 12,518   Errors 3   Rate  142 /min ▂▃▃▅▄▆▅▇▆█▇█

╭───────────────────────────────────┬──────────────────────────────────────────────────────────────────────────────────╮
│▌ ⠹ api-gateway            86 /min │ 12:04:46 info  GET /v1/orders 200 14ms                              trace 8f21c0 │
│  ⠹ worker                 31 /min │ 12:04:47 info  GET /v1/stock/118 200 3ms                            trace 8f21c4 │
│  ✘ billing                22 /min │ 12:04:48 info  POST /v1/orders 201 41ms                             trace 8f21d1 │
│  ⠹ search                  3 /min │ 12:04:49 warn  retry 1 of 3: inventory timed out after 2s           trace 8f21d1 │
│  ○ cron                      idle │ 12:04:50 info  GET /v1/orders/9931 200 9ms                          trace 8f21e0 │
│                                   │ 12:04:51 error inventory: connection refused 10.0.4.12:8443         trace 8f21d1 │
│                                   │ 12:04:52 info  GET /healthz 200 1ms                                 trace 8f21e7 │
│                                   │ 12:04:53 info  GET /v1/orders 200 12ms                              trace 8f21ea │
│                                   │ 12:04:54 info  GET /v1/orders 200 14ms                              trace 8f21c0 │
│                                   │ 12:04:55 info  GET /v1/stock/118 200 3ms                            trace 8f21c4 │
│                                   │ 12:04:56 info  POST /v1/orders 201 41ms                             trace 8f21d1 │
│                                   │ 12:04:57 warn  retry 1 of 3: inventory timed out after 2s           trace 8f21d1 │
│                                   │ 12:04:58 info  GET /v1/orders/9931 200 9ms                          trace 8f21e0 │
│ Lines a minute                    │ 12:04:59 error inventory: connection refused 10.0.4.12:8443         trace 8f21d1 │
│                   ▁  ▁▃▁ ▃▅▅▃▆█▇█ │ 12:05:00 info  GET /healthz 200 1ms                                 trace 8f21e7 │
│        ▁▃▂▅▃▂▄▆▅▄▇█▇▆████████████ │ 12:05:01 info  GET /v1/orders 200 12ms                              trace 8f21ea │
│ ▂▄▃▆█▇▆██████████████████████████ │ 12:05:02 info  GET /v1/orders 200 14ms                              trace 8f21c0 █
│ █████████████████████████████████ │ 12:05:03 info  GET /v1/stock/118 200 3ms                        ▐˅ 38 new lines▌ │
╰───────────────────────────────────┴──────────────────────────────────────────────────────────────────────────────────╯
↑↓ choose · J K scroll · f follow · tab divider · q quit
```

```text
Callouts (120x24, 0-based):
1. r21  Pill -- 38 lines came in; the rows in sight are the same as before
```

```wireframe 40x20 id=log-back-grown-40
‹ Services  api-gateway           ⠹ Live
Lines 12,518   Errors 3   Rate  142 /min
╭──────────────────────────────────────╮
│ 12:04:49 ! retry 1 of 3: inventory … │
│ 12:04:50 · GET /v1/orders/9931 200 … │
│ 12:04:51 x inventory: connection re… │
│ 12:04:52 · GET /healthz 200 1ms      │
│ 12:04:53 · GET /v1/orders 200 12ms   │
│ 12:04:54 · GET /v1/orders 200 14ms   │
│ 12:04:55 · GET /v1/stock/118 200 3ms │
│ 12:04:56 · POST /v1/orders 201 41ms  │
│ 12:04:57 ! retry 1 of 3: inventory … │
│ 12:04:58 · GET /v1/orders/9931 200 … │
│ 12:04:59 x inventory: connection re… │
│ 12:05:00 · GET /healthz 200 1ms      │
│ 12:05:01 · GET /v1/orders 200 12ms   │
│ 12:05:02 · GET /v1/orders 200 14ms   █
│ 12:05:03 · GET /v1/s▐˅ 38 new lines▌ │
╰──────────────────────────────────────╯
J K scroll · f follow · esc back
```

```text
Callouts (40x20, 0-based):
1. r17  Pill -- 38 lines came in; the rows in sight are the same as before
```

#### With focus on the divider

```wireframe 80x22 id=log-divider-80
Logs  production                                                  ⠹ Live  4m 12s
Lines 12,480   Errors 3   Rate  142 /min ▂▃▃▅▄▆▅▇▆█▇█

╭───────────────────── 34% ┳ 66% ──────────────────────────────────────────────╮
│▌ ⠹ api-gateway   86 /min ┃ 12:04:54 info  GET /v1/orders 200 14ms            │
│  ⠹ worker        31 /min ┃ 12:04:55 info  GET /v1/stock/118 200 3ms          │
│  ✘ billing       22 /min ┃ 12:04:56 info  POST /v1/orders 201 41ms           │
│  ⠹ search         3 /min ┃ 12:04:57 warn  retry 1 of 3: inventory timed out… │
│  ○ cron             idle ┃ 12:04:58 info  GET /v1/orders/9931 200 9ms        │
│                          ┃ 12:04:59 error inventory: connection refused 10.… │
│                          ┃ 12:05:00 info  GET /healthz 200 1ms               │
│                          ┃ 12:05:01 info  GET /v1/orders 200 12ms            │
│                          ┃ 12:05:02 info  GET /v1/orders 200 14ms            │
│                          ┃ 12:05:03 info  GET /v1/stock/118 200 3ms          │
│                          ┃ 12:05:04 info  POST /v1/orders 201 41ms           │
│ Lines a minute           ┃ 12:05:05 warn  retry 1 of 3: inventory timed out… │
│              ▁ ▁▃ ▅▅▃█▇█ ┃ 12:05:06 info  GET /v1/orders/9931 200 9ms        │
│      ▃▂▅▃▄▆▄▇█▆█████████ ┃ 12:05:07 error inventory: connection refused 10.… │
│ ▄▃█▇▆███████████████████ ┃ 12:05:08 info  GET /healthz 200 1ms               │
│ ████████████████████████ ┃ 12:05:09 info  GET /v1/orders 200 12ms            █
╰──────────────────────────┻───────────────────────────────────────────────────╯
←→ move · = reset · J K scroll · tab list · q quit
```

```text
Callouts (80x22, 0-based):
1. r3-r20 c27  Divider -- it has focus: heavy, bold, with the shares of the two panes on the top edge
2. r4 c1-c26  Row -- the chosen service, quiet while focus is elsewhere
3. r21  Key legend -- the divider's keys
```

```text
── chars ──
Logs  production                                                  ⠹ Live  4m 12s
Lines 12,480   Errors 3   Rate  142 /min ▂▃▃▅▄▆▅▇▆█▇█

╭───────────────────── 34% ┳ 66% ──────────────────────────────────────────────╮
│▌ ⠹ api-gateway   86 /min ┃ 12:04:54 info  GET /v1/orders 200 14ms            │
│  ⠹ worker        31 /min ┃ 12:04:55 info  GET /v1/stock/118 200 3ms          │
│  ✘ billing       22 /min ┃ 12:04:56 info  POST /v1/orders 201 41ms           │
│  ⠹ search         3 /min ┃ 12:04:57 warn  retry 1 of 3: inventory timed out… │
│  ○ cron             idle ┃ 12:04:58 info  GET /v1/orders/9931 200 9ms        │
│                          ┃ 12:04:59 error inventory: connection refused 10.… │
│                          ┃ 12:05:00 info  GET /healthz 200 1ms               │
│                          ┃ 12:05:01 info  GET /v1/orders 200 12ms            │
│                          ┃ 12:05:02 info  GET /v1/orders 200 14ms            │
│                          ┃ 12:05:03 info  GET /v1/stock/118 200 3ms          │
│                          ┃ 12:05:04 info  POST /v1/orders 201 41ms           │
│ Lines a minute           ┃ 12:05:05 warn  retry 1 of 3: inventory timed out… │
│              ▁ ▁▃ ▅▅▃█▇█ ┃ 12:05:06 info  GET /v1/orders/9931 200 9ms        │
│      ▃▂▅▃▄▆▄▇█▆█████████ ┃ 12:05:07 error inventory: connection refused 10.… │
│ ▄▃█▇▆███████████████████ ┃ 12:05:08 info  GET /healthz 200 1ms               │
│ ████████████████████████ ┃ 12:05:09 info  GET /v1/orders 200 12ms            █
╰──────────────────────────┻───────────────────────────────────────────────────╯
←→ move · = reset · J K scroll · tab list · q quit
── style ──
BBBBSSSSSSSSSSSS..................................................A.....SSSSSSSS
SSSSSS.........SSSSSSSe...SSSSS....SSSSS.AAAAAAAAAAAA

RRRRRRRRRRRRRRRRRRRRRRGGGGGGGGGGGRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
RSikiiiiiiiiiiiiiiijjjjjjjiG.SSSSSSSS.SSSSSS...................................R
R..A...............SSSSSSS.G.SSSSSSSS.SSSSSS...................................R
R..e...............SSSSSSS.G.SSSSSSSS.SSSSSS...................................R
R..A................SSSSSS.G.SSSSSSSS.wwwwww...................................R
R..S..................SSSS.G.SSSSSSSS.SSSSSS...................................R
R..........................G.SSSSSSSS.eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee.R
R..........................G.SSSSSSSS.SSSSSS...................................R
R..........................G.SSSSSSSS.SSSSSS...................................R
R..........................G.SSSSSSSS.SSSSSS...................................R
R..........................G.SSSSSSSS.SSSSSS...................................R
R..........................G.SSSSSSSS.SSSSSS...................................R
R.SSSSSSSSSSSSSS...........G.SSSSSSSS.wwwwww...................................R
R..............A.AA.AAAAAA.G.SSSSSSSS.SSSSSS...................................R
R......AAAAAAAAAAAAAAAAAAA.G.SSSSSSSS.eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee.R
R.AAAAAAAAAAAAAAAAAAAAAAAA.G.SSSSSSSS.SSSSSS...................................R
R.AAAAAAAAAAAAAAAAAAAAAAAA.G.SSSSSSSS.SSSSSS...................................A
RRRRRRRRRRRRRRRRRRRRRRRRRRRGRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
HHSSSSSRRRHSSSSSSRRRHHHSSSSSSSRRRHHHSSSSSRRRHSSSSS
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, spinners, marks and the caps of the pill
S  fg=secondary -- times, captions, chips and content fading at an edge
H  fg=secondary bold -- keys and column captions
B  bold -- the title
G  fg=focus bold -- the divider with focus or in hand, and its tip
i  bg=selection.inactive -- the chosen row while focus is elsewhere
j  fg=secondary bg=selection.inactive -- its quiet end
k  fg=accent bg=selection.inactive -- its mark
e  fg=error -- errors
w  fg=warning -- warnings
```

#### Loading

The panes stand where they will stand, so nothing jumps when the first lines come. The head names the wait and counts it.

```wireframe 80x22 id=log-loading-80
Logs  production                                            ⠹ Connecting    2.4s
Lines ░░░░░░   Errors ░   Rate ░░░░░░░░░

╭──────────────────────────┬───────────────────────────────────────────────────╮
│  ░░░░░░░░░░░         ░░░ │ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░       │
│  ░░░░░░              ░░░ │ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ │
│  ░░░░░░░             ░░░ │ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░            │
│  ░░░░░░              ░░░ │ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░   │
│                          │ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ │
│                          │ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░        │
│                          │ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ │
│                          │ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░              │
│                          │                                                   │
│                          │                                                   │
│                          │                                                   │
│ Lines a minute           │                                                   │
│ ░░░░░░░░░░░░░░░░░░░░░░░░ │                                                   │
│ ░░░░░░░░░░░░░░░░░░░░░░░░ │                                                   │
│ ░░░░░░░░░░░░░░░░░░░░░░░░ │                                                   │
│ ░░░░░░░░░░░░░░░░░░░░░░░░ │                                                   │
╰──────────────────────────┴───────────────────────────────────────────────────╯
q quit
```

```text
Callouts (80x22, 0-based):
1. r0  Head -- a spinner that names the work, and how long it has taken
2. r1  Strip -- the labels stand; each value is a [Skeleton](skeleton.md)
3. r4-r11 c29-c77  Log -- skeleton rows in the shape of log lines
4. r21  Key legend -- nothing can be chosen yet
```

```text
── chars ──
Logs  production                                            ⠹ Connecting    2.4s
Lines ░░░░░░   Errors ░   Rate ░░░░░░░░░

╭──────────────────────────┬───────────────────────────────────────────────────╮
│  ░░░░░░░░░░░         ░░░ │ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░       │
│  ░░░░░░              ░░░ │ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ │
│  ░░░░░░░             ░░░ │ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░            │
│  ░░░░░░              ░░░ │ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░   │
│                          │ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ │
│                          │ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░        │
│                          │ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ │
│                          │ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░              │
│                          │                                                   │
│                          │                                                   │
│                          │                                                   │
│ Lines a minute           │                                                   │
│ ░░░░░░░░░░░░░░░░░░░░░░░░ │                                                   │
│ ░░░░░░░░░░░░░░░░░░░░░░░░ │                                                   │
│ ░░░░░░░░░░░░░░░░░░░░░░░░ │                                                   │
│ ░░░░░░░░░░░░░░░░░░░░░░░░ │                                                   │
╰──────────────────────────┴───────────────────────────────────────────────────╯
q quit
── style ──
BBBBSSSSSSSSSSSS............................................A...........SSSSSSSS
SSSSSSRRRRRR...SSSSSSSR...SSSSSRRRRRRRRR

FFFFFFFFFFFFFFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
F..RRRRRRRRRRR.........RRR.F.RRRRRRRR.RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR.......R
F..RRRRRR..............RRR.F.RRRRRRRR.RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR.R
F..RRRRRRR.............RRR.F.RRRRRRRR.RRRRRRRRRRRRRRRRRRRRRRRRRRRRR............R
F..RRRRRR..............RRR.F.RRRRRRRR.RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR...R
F..........................F.RRRRRRRR.RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR.R
F..........................F.RRRRRRRR.RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR........R
F..........................F.RRRRRRRR.RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR.R
F..........................F.RRRRRRRR.RRRRRRRRRRRRRRRRRRRRRRRRRRR..............R
F..........................F...................................................R
F..........................F...................................................R
F..........................F...................................................R
F.SSSSSSSSSSSSSS...........F...................................................R
F.RRRRRRRRRRRRRRRRRRRRRRRR.F...................................................R
F.RRRRRRRRRRRRRRRRRRRRRRRR.F...................................................R
F.RRRRRRRRRRRRRRRRRRRRRRRR.F...................................................R
F.RRRRRRRRRRRRRRRRRRRRRRRR.F...................................................R
FFFFFFFFFFFFFFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
HSSSSS
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, spinners, marks and the caps of the pill
S  fg=secondary -- times, captions, chips and content fading at an edge
H  fg=secondary bold -- keys and column captions
B  bold -- the title
F  fg=focus -- the edges of the pane that holds focus
```

```wireframe 120x24 id=log-loading-120
Logs  production                                                                                    ⠹ Connecting    2.4s
Lines ░░░░░░   Errors ░   Rate ░░░░░░░░░

╭───────────────────────────────────┬──────────────────────────────────────────────────────────────────────────────────╮
│  ░░░░░░░░░░░                  ░░░ │ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                      │
│  ░░░░░░                       ░░░ │ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                               │
│  ░░░░░░░                      ░░░ │ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                           │
│  ░░░░░░                       ░░░ │ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                  │
│                                   │ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                           │
│                                   │ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                       │
│                                   │ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                │
│                                   │ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░                                             │
│                                   │                                                                                  │
│                                   │                                                                                  │
│                                   │                                                                                  │
│                                   │                                                                                  │
│                                   │                                                                                  │
│ Lines a minute                    │                                                                                  │
│ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ │                                                                                  │
│ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ │                                                                                  │
│ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ │                                                                                  │
│ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ │                                                                                  │
╰───────────────────────────────────┴──────────────────────────────────────────────────────────────────────────────────╯
q quit
```

```text
Callouts (120x24, 0-based):
1. r0  Head -- a spinner that names the work, and how long it has taken
2. r1  Strip -- the labels stand; each value is a [Skeleton](skeleton.md)
3. r4-r11 c38-c117  Log -- skeleton rows in the shape of log lines
4. r23  Key legend -- nothing can be chosen yet
```

```wireframe 40x20 id=log-loading-40
‹ Services  api-gateway     ⠹ Connecting
Lines ░░░░░░   Errors ░   Rate ░░░░░░░░░
╭──────────────────────────────────────╮
│ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░ │
│ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░ │
│ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░ │
│ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░ │
│ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░ │
│ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░ │
│ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░ │
│ ░░░░░░░░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░ │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
╰──────────────────────────────────────╯
q quit
```

```text
Callouts (40x20, 0-based):
1. r0  Head -- a spinner that names the work, and how long it has taken
2. r1  Strip -- the labels stand; each value is a [Skeleton](skeleton.md)
3. r3-r10 c2-c37  Log -- skeleton rows in the shape of log lines
4. r19  Key legend -- nothing can be chosen yet
```

#### Empty

The stream is open and the chosen service has written nothing. The other panes go on as before.

```wireframe 80x22 id=log-empty-80
Logs  production                                                  ⠹ Live  4m 12s
Lines 12,480   Errors 3   Rate  142 /min ▂▃▃▅▄▆▅▇▆█▇█

╭──────────────────────────┬───────────────────────────────────────────────────╮
│  ⠹ api-gateway   86 /min │                                                   │
│  ⠹ worker        31 /min │                                                   │
│  ✘ billing       22 /min │                                                   │
│  ⠹ search         3 /min │                                                   │
│▌ ○ cron             idle │                                                   │
│                          │                         ⚐                         │
│                          │                                                   │
│                          │                   No lines yet                    │
│                          │           cron runs at 13:00 and writes           │
│                          │               its first line then.                │
│                          │                                                   │
│ Lines a minute           │                                                   │
│              ▁ ▁▃ ▅▅▃█▇█ │                                                   │
│      ▃▂▅▃▄▆▄▇█▆█████████ │                                                   │
│ ▄▃█▇▆███████████████████ │                                                   │
│ ████████████████████████ │                                                   │
╰──────────────────────────┴───────────────────────────────────────────────────╯
↑↓ choose · tab divider · q quit
```

```text
Callouts (80x22, 0-based):
1. r9 c29-c77  Empty -- an [Empty](empty.md) from this row: what is missing and when it comes; no button, since nothing here fixes it
```

```text
── chars ──
Logs  production                                                  ⠹ Live  4m 12s
Lines 12,480   Errors 3   Rate  142 /min ▂▃▃▅▄▆▅▇▆█▇█

╭──────────────────────────┬───────────────────────────────────────────────────╮
│  ⠹ api-gateway   86 /min │                                                   │
│  ⠹ worker        31 /min │                                                   │
│  ✘ billing       22 /min │                                                   │
│  ⠹ search         3 /min │                                                   │
│▌ ○ cron             idle │                                                   │
│                          │                         ⚐                         │
│                          │                                                   │
│                          │                   No lines yet                    │
│                          │           cron runs at 13:00 and writes           │
│                          │               its first line then.                │
│                          │                                                   │
│ Lines a minute           │                                                   │
│              ▁ ▁▃ ▅▅▃█▇█ │                                                   │
│      ▃▂▅▃▄▆▄▇█▆█████████ │                                                   │
│ ▄▃█▇▆███████████████████ │                                                   │
│ ████████████████████████ │                                                   │
╰──────────────────────────┴───────────────────────────────────────────────────╯
↑↓ choose · tab divider · q quit
── style ──
BBBBSSSSSSSSSSSS..................................................A.....SSSSSSSS
SSSSSS.........SSSSSSSe...SSSSS....SSSSS.AAAAAAAAAAAA

FFFFFFFFFFFFFFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
F..A...............SSSSSSS.F...................................................R
F..A...............SSSSSSS.F...................................................R
F..e...............SSSSSSS.F...................................................R
F..A................SSSSSS.F...................................................R
FAstssssssssssssssssssttttsF...................................................R
F..........................F.........................S.........................R
F..........................F...................................................R
F..........................F...................BBBBBBBBBBBB....................R
F..........................F...........SSSSSSSSSSSSSSSSSSSSSSSSSSSSS...........R
F..........................F...............SSSSSSSSSSSSSSSSSSSS................R
F..........................F...................................................R
F.SSSSSSSSSSSSSS...........F...................................................R
F..............A.AA.AAAAAA.F...................................................R
F......AAAAAAAAAAAAAAAAAAA.F...................................................R
F.AAAAAAAAAAAAAAAAAAAAAAAA.F...................................................R
F.AAAAAAAAAAAAAAAAAAAAAAAA.F...................................................R
FFFFFFFFFFFFFFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
HHSSSSSSSRRRHHHSSSSSSSSRRRHSSSSS
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, spinners, marks and the caps of the pill
S  fg=secondary -- times, captions, chips and content fading at an edge
H  fg=secondary bold -- keys and column captions
B  bold -- the title
F  fg=focus -- the edges of the pane that holds focus
s  bg=selection.fill -- the chosen row
t  fg=secondary bg=selection.fill -- the quiet end of the chosen row
e  fg=error -- errors
```

```wireframe 120x24 id=log-empty-120
Logs  production                                                                                          ⠹ Live  4m 12s
Lines 12,480   Errors 3   Rate  142 /min ▂▃▃▅▄▆▅▇▆█▇█

╭───────────────────────────────────┬──────────────────────────────────────────────────────────────────────────────────╮
│  ⠹ api-gateway            86 /min │                                                                                  │
│  ⠹ worker                 31 /min │                                                                                  │
│  ✘ billing                22 /min │                                                                                  │
│  ⠹ search                  3 /min │                                                                                  │
│▌ ○ cron                      idle │                                                                                  │
│                                   │                                                                                  │
│                                   │                                        ⚐                                         │
│                                   │                                                                                  │
│                                   │                                   No lines yet                                   │
│                                   │                          cron runs at 13:00 and writes                           │
│                                   │                               its first line then.                               │
│                                   │                                                                                  │
│                                   │                                                                                  │
│ Lines a minute                    │                                                                                  │
│                   ▁  ▁▃▁ ▃▅▅▃▆█▇█ │                                                                                  │
│        ▁▃▂▅▃▂▄▆▅▄▇█▇▆████████████ │                                                                                  │
│ ▂▄▃▆█▇▆██████████████████████████ │                                                                                  │
│ █████████████████████████████████ │                                                                                  │
╰───────────────────────────────────┴──────────────────────────────────────────────────────────────────────────────────╯
↑↓ choose · tab divider · q quit
```

```text
Callouts (120x24, 0-based):
1. r10 c38-c117  Empty -- an [Empty](empty.md) from this row: what is missing and when it comes; no button, since nothing here fixes it
```

```wireframe 40x20 id=log-empty-40
‹ Services  cron                  ⠹ Live
Lines 12,480   Errors 3   Rate  142 /min
╭──────────────────────────────────────╮
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                  ⚐                   │
│                                      │
│             No lines yet             │
│    cron runs at 13:00 and writes     │
│         its first line then.         │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
╰──────────────────────────────────────╯
esc back
```

```text
Callouts (40x20, 0-based):
1. r8 c2-c37  Empty -- an [Empty](empty.md) from this row: what is missing and when it comes; no button, since nothing here fixes it
```

#### Error

The stream could not be opened, so there is no line to show. The button has focus, and R does the same from anywhere.

```wireframe 80x22 id=log-error-80
Logs  production                                               ✘ Offline   12.3s
Lines 0   Errors 0   Rate    – /min

╭──────────────────────────┬───────────────────────────────────────────────────╮
│▌ ○ api-gateway         — │                                                   │
│  ○ worker              — │                                                   │
│  ○ billing             — │                                                   │
│  ○ search              — │                                                   │
│  ○ cron                — │                         ✘                         │
│                          │                                                   │
│                          │              Could not open the log               │
│                          │               connect ECONNREFUSED                │
│                          │                 logs.internal:443                 │
│                          │                                                   │
│                          │                    ▐Retry  r▌                     │
│ Lines a minute           │                                                   │
│                          │                                                   │
│                          │                                                   │
│ No data                  │                                                   │
│                          │                                                   │
╰──────────────────────────┴───────────────────────────────────────────────────╯
r retry · q quit
```

```text
Callouts (80x22, 0-based):
1. r0  Head -- `✘ Offline`, and for how long
2. r8 c29-c77  Error -- an [Empty](empty.md) in the `error` tone from this row: what failed, the tool's own message, and what to do
3. r4 c1-c26  Row -- the services stay; their rates are unknown, `—`
4. r3-r20 c27-c79  Pane -- in `focus`: the button in it holds focus
```

```text
── chars ──
Logs  production                                               ✘ Offline   12.3s
Lines 0   Errors 0   Rate    – /min

╭──────────────────────────┬───────────────────────────────────────────────────╮
│▌ ○ api-gateway         — │                                                   │
│  ○ worker              — │                                                   │
│  ○ billing             — │                                                   │
│  ○ search              — │                                                   │
│  ○ cron                — │                         ✘                         │
│                          │                                                   │
│                          │              Could not open the log               │
│                          │               connect ECONNREFUSED                │
│                          │                 logs.internal:443                 │
│                          │                                                   │
│                          │                    ▐Retry  r▌                     │
│ Lines a minute           │                                                   │
│                          │                                                   │
│                          │                                                   │
│ No data                  │                                                   │
│                          │                                                   │
╰──────────────────────────┴───────────────────────────────────────────────────╯
r retry · q quit
── style ──
BBBBSSSSSSSSSSSS...............................................e........SSSSSSSS
SSSSSS....SSSSSSS....SSSSS....SSSSS

RRRRRRRRRRRRRRRRRRRRRRRRRRRFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF
RSijiiiiiiiiiiiiiiiiiiiiijiF...................................................F
R..S.....................S.F...................................................F
R..S.....................S.F...................................................F
R..S.....................S.F...................................................F
R..S.....................S.F.........................e.........................F
R..........................F...................................................F
R..........................F..............BBBBBBBBBBBBBBBBBBBBBB...............F
R..........................F...............SSSSSSSSSSSSSSSSSSSS................F
R..........................F.................SSSSSSSSSSSSSSSSS.................F
R..........................F...................................................F
R..........................F....................APPPPPPQQA.....................F
R.SSSSSSSSSSSSSS...........F...................................................F
R..........................F...................................................F
R..........................F...................................................F
R.SSSSSSS..................F...................................................F
R..........................F...................................................F
RRRRRRRRRRRRRRRRRRRRRRRRRRRFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF
HSSSSSSRRRHSSSSS
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, spinners, marks and the caps of the pill
S  fg=secondary -- times, captions, chips and content fading at an edge
H  fg=secondary bold -- keys and column captions
B  bold -- the title
F  fg=focus -- the edges of the pane that holds focus
P  fg=contrast bg=accent bold -- the label of a raised button or pill
Q  fg=contrast bg=accent -- its key
i  bg=selection.inactive -- the chosen row while focus is elsewhere
j  fg=secondary bg=selection.inactive -- its quiet end
e  fg=error -- errors
```

```wireframe 120x24 id=log-error-120
Logs  production                                                                                       ✘ Offline   12.3s
Lines 0   Errors 0   Rate    – /min

╭───────────────────────────────────┬──────────────────────────────────────────────────────────────────────────────────╮
│▌ ○ api-gateway                  — │                                                                                  │
│  ○ worker                       — │                                                                                  │
│  ○ billing                      — │                                                                                  │
│  ○ search                       — │                                                                                  │
│  ○ cron                         — │                                                                                  │
│                                   │                                        ✘                                         │
│                                   │                                                                                  │
│                                   │                              Could not open the log                              │
│                                   │                               connect ECONNREFUSED                               │
│                                   │                                logs.internal:443                                 │
│                                   │                                                                                  │
│                                   │                                    ▐Retry  r▌                                    │
│                                   │                                                                                  │
│ Lines a minute                    │                                                                                  │
│                                   │                                                                                  │
│                                   │                                                                                  │
│ No data                           │                                                                                  │
│                                   │                                                                                  │
╰───────────────────────────────────┴──────────────────────────────────────────────────────────────────────────────────╯
r retry · q quit
```

```text
Callouts (120x24, 0-based):
1. r0  Head -- `✘ Offline`, and for how long
2. r9 c38-c117  Error -- an [Empty](empty.md) in the `error` tone from this row: what failed, the tool's own message, and what to do
3. r4 c1-c35  Row -- the services stay; their rates are unknown, `—`
4. r3-r22 c36-c119  Pane -- in `focus`: the button in it holds focus
```

```wireframe 40x20 id=log-error-40
‹ Services  api-gateway        ✘ Offline
Lines 0   Errors 0   Rate    – /min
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
r retry · q quit
```

```text
Callouts (40x20, 0-based):
1. r0  Head -- `✘ Offline`, and for how long
2. r7 c2-c37  Error -- an [Empty](empty.md) in the `error` tone from this row: what failed, the tool's own message, and what to do
```

When the stream closes after lines have come, the lines stay: they are what the person came to read. The failure is the last line of the log.

```wireframe 80x22 id=log-lost-80
Logs  production                                               ✘ Offline   12.3s
Lines 12,480   Errors 3   Rate    – /min

╭──────────────────────────┬───────────────────────────────────────────────────╮
│▌ ○ api-gateway         — │ 12:04:55 info  GET /v1/stock/118 200 3ms          │
│  ○ worker              — │ 12:04:56 info  POST /v1/orders 201 41ms           │
│  ○ billing             — │ 12:04:57 warn  retry 1 of 3: inventory timed out… │
│  ○ search              — │ 12:04:58 info  GET /v1/orders/9931 200 9ms        │
│  ○ cron                — │ 12:04:59 error inventory: connection refused 10.… │
│                          │ 12:05:00 info  GET /healthz 200 1ms               │
│                          │ 12:05:01 info  GET /v1/orders 200 12ms            │
│                          │ 12:05:02 info  GET /v1/orders 200 14ms            │
│                          │ 12:05:03 info  GET /v1/stock/118 200 3ms          │
│                          │ 12:05:04 info  POST /v1/orders 201 41ms           │
│                          │ 12:05:05 warn  retry 1 of 3: inventory timed out… │
│ Lines a minute           │ 12:05:06 info  GET /v1/orders/9931 200 9ms        │
│              ▁ ▁▃ ▅▅▃█▇█ │ 12:05:07 error inventory: connection refused 10.… │
│      ▃▂▅▃▄▆▄▇█▆█████████ │ 12:05:08 info  GET /healthz 200 1ms               │
│ ▄▃█▇▆███████████████████ │ 12:05:09 info  GET /v1/orders 200 12ms            │
│ ████████████████████████ │ ✘ The stream closed.  ▐Retry  r▌                  █
╰──────────────────────────┴───────────────────────────────────────────────────╯
↑↓ choose · J K scroll · r retry · q quit
```

```text
Callouts (80x22, 0-based):
1. r19 c29-c77  Last row -- a line of the log itself: what happened, and the button that fixes it
2. r4-r8 c1-c26  Services -- each with `○` and no rate
```

```text
── chars ──
Logs  production                                               ✘ Offline   12.3s
Lines 12,480   Errors 3   Rate    – /min

╭──────────────────────────┬───────────────────────────────────────────────────╮
│▌ ○ api-gateway         — │ 12:04:55 info  GET /v1/stock/118 200 3ms          │
│  ○ worker              — │ 12:04:56 info  POST /v1/orders 201 41ms           │
│  ○ billing             — │ 12:04:57 warn  retry 1 of 3: inventory timed out… │
│  ○ search              — │ 12:04:58 info  GET /v1/orders/9931 200 9ms        │
│  ○ cron                — │ 12:04:59 error inventory: connection refused 10.… │
│                          │ 12:05:00 info  GET /healthz 200 1ms               │
│                          │ 12:05:01 info  GET /v1/orders 200 12ms            │
│                          │ 12:05:02 info  GET /v1/orders 200 14ms            │
│                          │ 12:05:03 info  GET /v1/stock/118 200 3ms          │
│                          │ 12:05:04 info  POST /v1/orders 201 41ms           │
│                          │ 12:05:05 warn  retry 1 of 3: inventory timed out… │
│ Lines a minute           │ 12:05:06 info  GET /v1/orders/9931 200 9ms        │
│              ▁ ▁▃ ▅▅▃█▇█ │ 12:05:07 error inventory: connection refused 10.… │
│      ▃▂▅▃▄▆▄▇█▆█████████ │ 12:05:08 info  GET /healthz 200 1ms               │
│ ▄▃█▇▆███████████████████ │ 12:05:09 info  GET /v1/orders 200 12ms            │
│ ████████████████████████ │ ✘ The stream closed.  ▐Retry  r▌                  █
╰──────────────────────────┴───────────────────────────────────────────────────╯
↑↓ choose · J K scroll · r retry · q quit
── style ──
BBBBSSSSSSSSSSSS...............................................e........SSSSSSSS
SSSSSS.........SSSSSSSe...SSSSS....SSSSS

FFFFFFFFFFFFFFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
FAstssssssssssssssssssssstsF.SSSSSSSS.SSSSSS...................................R
F..S.....................S.F.SSSSSSSS.SSSSSS...................................R
F..S.....................S.F.SSSSSSSS.wwwwww...................................R
F..S.....................S.F.SSSSSSSS.SSSSSS...................................R
F..S.....................S.F.SSSSSSSS.eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee.R
F..........................F.SSSSSSSS.SSSSSS...................................R
F..........................F.SSSSSSSS.SSSSSS...................................R
F..........................F.SSSSSSSS.SSSSSS...................................R
F..........................F.SSSSSSSS.SSSSSS...................................R
F..........................F.SSSSSSSS.SSSSSS...................................R
F..........................F.SSSSSSSS.wwwwww...................................R
F.SSSSSSSSSSSSSS...........F.SSSSSSSS.SSSSSS...................................R
F..............A.AA.AAAAAA.F.SSSSSSSS.eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee.R
F......AAAAAAAAAAAAAAAAAAA.F.SSSSSSSS.SSSSSS...................................R
F.AAAAAAAAAAAAAAAAAAAAAAAA.F.SSSSSSSS.SSSSSS...................................R
F.AAAAAAAAAAAAAAAAAAAAAAAA.F.ee....................APPPPPPQQA..................A
FFFFFFFFFFFFFFFFFFFFFFFFFFFFRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
HHSSSSSSSRRRHHHSSSSSSSRRRHSSSSSSRRRHSSSSS
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, spinners, marks and the caps of the pill
S  fg=secondary -- times, captions, chips and content fading at an edge
H  fg=secondary bold -- keys and column captions
B  bold -- the title
F  fg=focus -- the edges of the pane that holds focus
P  fg=contrast bg=accent bold -- the label of a raised button or pill
Q  fg=contrast bg=accent -- its key
s  bg=selection.fill -- the chosen row
t  fg=secondary bg=selection.fill -- the quiet end of the chosen row
e  fg=error -- errors
w  fg=warning -- warnings
```

#### The page in ASCII and without colour

```wireframe 80x22 id=log-ascii-80
Logs  production                                                  | Live  4m 12s
Lines 12,518   Errors 3   Rate  142 /min :--+=*+%*#%#

+--------------------------+---------------------------------------------------+
|> |    api-gatew~ 86 /min | 12:04:48 info  POST /v1/orders 201 41ms           |
|  |    worker     31 /min | 12:04:49 warn  retry 1 of 3: inventory timed out~ |
|  [!!] billing    22 /min | 12:04:50 info  GET /v1/orders/9931 200 9ms        |
|  |    search      3 /min | 12:04:51 error inventory: connection refused 10.~ |
|  o    cron          idle | 12:04:52 info  GET /healthz 200 1ms               |
|                          | 12:04:53 info  GET /v1/orders 200 12ms            |
|                          | 12:04:54 info  GET /v1/orders 200 14ms            |
|                          | 12:04:55 info  GET /v1/stock/118 200 3ms          |
|                          | 12:04:56 info  POST /v1/orders 201 41ms           |
|                          | 12:04:57 warn  retry 1 of 3: inventory timed out~ |
|                          | 12:04:58 info  GET /v1/orders/9931 200 9ms        |
| Lines a minute           | 12:04:59 error inventory: connection refused 10.~ |
|              . .- ++-#%# | 12:05:00 info  GET /healthz 200 1ms               |
|      -:+-=*=%#*######### | 12:05:01 info  GET /v1/orders 200 12ms            |
| =-#%*################### | 12:05:02 info  GET /v1/orders 200 14ms            #
| ######################## | 12:05:03 info  GET /v1/stock/118 [v 38 new lines] |
+--------------------------+---------------------------------------------------+
^v choose - J K scroll - f follow - tab divider - q quit
```

```text
Callouts (80x22, 0-based):
1. r4-r8 c1-c26  Services -- the mark column is four wide, for `[!!]`
```

```wireframe 80x22 id=log-mono-80
Logs  production                                                  ⠹ Live  4m 12s
Lines 12,480   Errors 3   Rate  142 /min ▂▃▃▅▄▆▅▇▆█▇█

╭──────────────────────────┬───────────────────────────────────────────────────╮
│▌ ⠹ api-gateway   86 /min │ 12:04:54 info  GET /v1/orders 200 14ms            │
│  ⠹ worker        31 /min │ 12:04:55 info  GET /v1/stock/118 200 3ms          │
│  ✘ billing       22 /min │ 12:04:56 info  POST /v1/orders 201 41ms           │
│  ⠹ search         3 /min │ 12:04:57 warn  retry 1 of 3: inventory timed out… │
│  ○ cron             idle │ 12:04:58 info  GET /v1/orders/9931 200 9ms        │
│                          │ 12:04:59 error inventory: connection refused 10.… │
│                          │ 12:05:00 info  GET /healthz 200 1ms               │
│                          │ 12:05:01 info  GET /v1/orders 200 12ms            │
│                          │ 12:05:02 info  GET /v1/orders 200 14ms            │
│                          │ 12:05:03 info  GET /v1/stock/118 200 3ms          │
│                          │ 12:05:04 info  POST /v1/orders 201 41ms           │
│ Lines a minute           │ 12:05:05 warn  retry 1 of 3: inventory timed out… │
│              ▁ ▁▃ ▅▅▃█▇█ │ 12:05:06 info  GET /v1/orders/9931 200 9ms        │
│      ▃▂▅▃▄▆▄▇█▆█████████ │ 12:05:07 error inventory: connection refused 10.… │
│ ▄▃█▇▆███████████████████ │ 12:05:08 info  GET /healthz 200 1ms               │
│ ████████████████████████ │ 12:05:09 info  GET /v1/orders 200 12ms            █
╰──────────────────────────┴───────────────────────────────────────────────────╯
↑↓ choose · J K scroll · tab divider · q quit
```

```text
Callouts (80x22, 0-based):
1. r4 c1-c26  Row -- reversed: the list has focus
```

```text
── chars ──
Logs  production                                                  ⠹ Live  4m 12s
Lines 12,480   Errors 3   Rate  142 /min ▂▃▃▅▄▆▅▇▆█▇█

╭──────────────────────────┬───────────────────────────────────────────────────╮
│▌ ⠹ api-gateway   86 /min │ 12:04:54 info  GET /v1/orders 200 14ms            │
│  ⠹ worker        31 /min │ 12:04:55 info  GET /v1/stock/118 200 3ms          │
│  ✘ billing       22 /min │ 12:04:56 info  POST /v1/orders 201 41ms           │
│  ⠹ search         3 /min │ 12:04:57 warn  retry 1 of 3: inventory timed out… │
│  ○ cron             idle │ 12:04:58 info  GET /v1/orders/9931 200 9ms        │
│                          │ 12:04:59 error inventory: connection refused 10.… │
│                          │ 12:05:00 info  GET /healthz 200 1ms               │
│                          │ 12:05:01 info  GET /v1/orders 200 12ms            │
│                          │ 12:05:02 info  GET /v1/orders 200 14ms            │
│                          │ 12:05:03 info  GET /v1/stock/118 200 3ms          │
│                          │ 12:05:04 info  POST /v1/orders 201 41ms           │
│ Lines a minute           │ 12:05:05 warn  retry 1 of 3: inventory timed out… │
│              ▁ ▁▃ ▅▅▃█▇█ │ 12:05:06 info  GET /v1/orders/9931 200 9ms        │
│      ▃▂▅▃▄▆▄▇█▆█████████ │ 12:05:07 error inventory: connection refused 10.… │
│ ▄▃█▇▆███████████████████ │ 12:05:08 info  GET /healthz 200 1ms               │
│ ████████████████████████ │ 12:05:09 info  GET /v1/orders 200 12ms            █
╰──────────────────────────┴───────────────────────────────────────────────────╯
↑↓ choose · J K scroll · tab divider · q quit
── style ──
bbbbdddddddddddd..................................................b.....dddddddd
dddddd.........ddddddd....ddddd....ddddd.bbbbbbbbbbbb

............................dddddddddddddddddddddddddddddddddddddddddddddddddddd
.brrrrrrrrrrrrrrrrrrrrrrrrr..dddddddd.dddddd...................................d
...b...............ddddddd...dddddddd.dddddd...................................d
...................ddddddd...dddddddd.dddddd...................................d
...b................dddddd...dddddddd..........................................d
...d..................dddd...dddddddd.dddddd...................................d
.............................dddddddd..........................................d
.............................dddddddd.dddddd...................................d
.............................dddddddd.dddddd...................................d
.............................dddddddd.dddddd...................................d
.............................dddddddd.dddddd...................................d
.............................dddddddd.dddddd...................................d
..dddddddddddddd.............dddddddd..........................................d
...............b.bb.bbbbbb...dddddddd.dddddd...................................d
.......bbbbbbbbbbbbbbbbbbb...dddddddd..........................................d
..bbbbbbbbbbbbbbbbbbbbbbbb...dddddddd.dddddd...................................d
..bbbbbbbbbbbbbbbbbbbbbbbb...dddddddd.dddddd...................................b
............................dddddddddddddddddddddddddddddddddddddddddddddddddddd
bbddddddddddbbbddddddddddbbbdddddddddddbddddd
── legend ──
.  default
d  dim -- `secondary`, `border`: times, captions, rings and tracks
b  bold -- the title, keys, thumbs and marks
r  reverse -- the chosen row in the focused list
```

## The panes

`SplitView` lays out an ordered, adjacent sequence of application-owned panes on one axis, with a one-cell interactive divider between each visible pair. It is deliberately not navigation: a pane is neither a route nor a destination, collapsing it never selects or replaces a route, and applications decide what every pane contains. The application owns each pane's stable identity, minimum/requested-ideal/maximum sizing, and collapsed visibility through one ordered binding; the child view supplies the existing `.layoutPriority(_:)` value. The widget retains only an in-progress drag and a focus-return candidate in `NodeState`.

## Prior art

- Ratatui: `https://github.com/ratatui/ratatui/blob/main/ratatui-core/src/layout/constraint.rs` and `https://github.com/ratatui/ratatui/blob/main/ratatui-core/src/layout/flex.rs` define named, integer layout constraints and deterministic allocation. Copy their explicit constraint vocabulary and bounded integer negotiation; reject a solver, ratios that silently change a user's requested pane size, and any widget-owned persistent state.
- Ratatui: `https://github.com/ratatui/ratatui/blob/main/ratatui-core/src/layout/layout.rs` is the reference for allocating adjacent rectangles from a direction and constraints. Copy adjacent-rectangle composition; reject rendering borders as the split itself.
- Apple: [NSSplitViewController](https://developer.apple.com/documentation/appkit/nssplitviewcontroller) manages an ordered array of adjacent children and their dividers, supports both side-by-side and top-to-bottom arrangements, and distinguishes collapse from loading. Copy adjacent-child and collapse vocabulary; reject controller ownership, lazy loading, animation, and navigation/sidebar policy.
- omp2's settings screen, per the [translation key](../translation-key.md): its body is a `row` holding a section sidebar and the settings list, split by a vertical `hr` ([settings.rs](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/chat/src/overlays/settings.rs#L1783-L1787)). The sidebar's `w` is its longest group label, capped at 22 cells, plus four, and the list takes the rest with a 20-cell floor ([L1730-L1738](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/chat/src/overlays/settings.rs#L1730-L1738)). Copy the content-measured leading pane and the trailing pane that absorbs the slack: `w` and the floor become the panes' `SplitViewPaneSizing`, which SplitView lowers to Flex (keys B2, G5), and the `hr` is the divider's `light` line (key K7). omp2's rule is static; focus, resizing, and collapse are Tessera's.

## Anatomy

### Natural two-pane vertical divider

`axis: .horizontal`; two visible panes have requested widths 24 and 55. The 80-column fixture has one divider cell at `c24`; the trailing pane owns the remaining 55 cells.

```wireframe 80x8
 Mailboxes              │ Subject: Sprint plan
 Inbox (3)              │ From: Ada
 Sent                   │
 Drafts                 │ The proposal keeps its own state.
                        │
                        │
                        │
                        │
```

```text
Callouts (80x8, 0-based):
1. r0-r7 c0-c23  Leading pane -- application content, clipped to its assigned rect
2. r0-r7 c24     Divider handle -- one-cell SplitView hit region rendering Divider `light`
3. r0-r7 c25-c79 Trailing pane -- application content, clipped to its assigned rect
```

The handle is not a `Divider` interaction added after the fact. It draws the vertical [Divider](../primitives/divider.md) glyph in a one-cell rect, while SplitView alone registers mouse and key handlers for that rect.

### Natural three-pane vertical divider

The visible sequence is stable by pane ID, not positional index: `files` is 16 cells, `editor` is 46, and `inspector` is 16. The two handles consume `c16` and `c63`.

```wireframe 80x10
 Files          │ Letter.md                                    │ Info
 Inbox          │ To: Ada                                      │ 3 changes
 Sent           │                                              │
 Drafts         │ Body…                                        │
                │                                              │
                │                                              │
                │                                              │
                │                                              │
                │                                              │
                │                                              │
```

```text
Callouts (80x10, 0-based):
1. r0-r9 c0-c15   Leading pane -- application content for stable ID `files`
2. r0-r9 c16      Divider handle -- resizes `files` and `editor` only
3. r0-r9 c17-c62  Middle pane -- application content for stable ID `editor`
4. r0-r9 c63      Divider handle -- resizes `editor` and `inspector` only
5. r0-r9 c64-c79  Trailing pane -- application content for stable ID `inspector`
```

### Drag result

Dragging the first handle eight cells toward the middle changes the bound requested ideals from `[files: 16, editor: 46, inspector: 16]` to `[files: 24, editor: 38, inspector: 16]`. It preserves the adjacent pair's 62-cell total, leaves each pane's minimum and maximum untouched, leaves the third pane untouched, and never manufactures a new pane identity.

```wireframe 80x8
 Files                  │ Letter.md                            │ Info
 Inbox                  │ To: Ada                              │ 3 changes
 Sent                   │                                      │
 Drafts                 │ Body…                                │
                        │                                      │
                        │                                      │
                        │                                      │
                        │                                      │
```

```text
Callouts (80x8, 0-based):
1. r0-r7 c0-c23   Leading pane -- `files` after its bound requested ideal became 24
2. r0-r7 c24      Divider handle -- drag target for the `files` / `editor` pair
3. r0-r7 c25-c62  Middle pane -- `editor` after its bound requested ideal became 38
4. r0-r7 c63      Divider handle -- unchanged `editor` / `inspector` boundary
5. r0-r7 c64-c79  Trailing pane -- unchanged `inspector` rect
```

### Collapsed pane

The application has set `files.isCollapsed` to `true`. Its stable ID and sizing remain in the binding, but it has a zero main-axis rect and no hit region. The visible sequence becomes `editor`, `inspector`; only their one divider is rendered. There is no implicit route selection, content substitution, or automatic uncollapse at this width.

```wireframe 80x8
 Letter.md                                                     │ Info
 To: Ada                                                       │ 3 changes
                                                               │
 Body…                                                         │
                                                               │
                                                               │
                                                               │
                                                               │
```

```text
Callouts (80x8, 0-based):
1. r0-r7 c0-c62   Leading visible pane -- stable ID `editor`; it occupies the former visible space
2. r0-r7 c63      Divider handle -- resizes the adjacent visible `editor` / `inspector` pair
3. r0-r7 c64-c79  Trailing visible pane -- stable ID `inspector`
```

### Over-constrained parent allocation

This is a 24x6 parent allocation of three panes whose negotiated floors total 30 cells including two handles. The SplitView never gives a pane a negative rect: it uses the shared [Flex](../primitives/flex.md) compression order, then clips trailing placement at the parent's clip rect. `inspector` begins at `c22` and only its first two cells are visible.

```wireframe 24x6
 Files  │ Edit       │In
 Inbox  │ To: Ada    │
 Sent   │            │
 Drafts │ Body…      │
        │            │
        │            │
```

```text
Callouts (24x6, 0-based):
1. r0-r5 c0-c7   Leading pane -- negotiated to its 8-cell floor
2. r0-r5 c8      Divider handle -- still one cell at the first visible boundary
3. r0-r5 c9-c20  Middle pane -- negotiated to its 12-cell floor
4. r0-r5 c21     Divider handle -- still one cell at the second visible boundary
5. r0-r5 c22-c23 Trailing pane -- clipped leading portion of the 8-cell `inspector` rect
```

### Mobile density

At the canonical `mobile` viewport, all three application-selected panes remain visible: 8 + 1 + 24 + 1 + 6 = 40 cells. Text in each pane wraps or marks its own cut; SplitView does not collapse or replace a pane merely because the terminal is narrow.

Wireframed at its natural height: 40 columns by 10 rows (cross-axis ideal 10; see the sizing table), not padded to a 40x16 frame (owner decision, 2026-10-10).

```wireframe 40x10
Files   │Letter.md               │Info
Inbox   │To: Ada                 │3 chg
Sent    │                        │
Drafts  │Body…                   │
        │                        │
        │                        │
        │                        │
        │                        │
        │                        │
        │                        │
```

```text
Callouts (40x10, 0-based):
1. r0-r9 c0-c7   Leading pane -- 8-cell `files` allocation
2. r0-r9 c8      Divider handle -- one-cell boundary
3. r0-r9 c9-c32  Middle pane -- 24-cell `editor` allocation
4. r0-r9 c33     Divider handle -- one-cell boundary
5. r0-r9 c34-c39 Trailing pane -- 6-cell `inspector` allocation
```

### Declared minimum

For this two-pane fixture, the declared floor is **17x4**: two children each report an 8-cell main-axis floor, and their one divider reports one. This is a measurement floor, not a mandate that the parent provide enough cells; an undersized parent clips the placed result as shown above.

```wireframe 17x4
 Files  │Body
 Inbox  │
 Sent   │
        │
```

```text
Callouts (17x4, 0-based):
1. r0-r3 c0-c7   Leading pane -- first 8-cell child floor
2. r0-r3 c8      Divider handle -- one-cell boundary at the floor
3. r0-r3 c9-c16  Trailing pane -- second 8-cell child floor
```

### Horizontal divider

`axis: .vertical` stacks panes top-to-bottom. The interactive Divider row is one cell high across the complete assigned width; horizontal pointer motion resizes neither pane.

```wireframe 24x8
 Project
 files/
 src/
────────────────────────
 Preview
 Build passed
 Ready

```

```text
Callouts (24x8, 0-based):
1. r0-r2  Leading pane -- application content above the boundary
2. r3     Divider handle -- one-cell horizontal SplitView hit region rendering Divider `light`
3. r4-r7  Trailing pane -- application content below the boundary
```

### Nested layout with junctions

`files` is the leading pane of the outer SplitView. The middle column is a nested vertical SplitView holding `editor` over `terminal`; `inspector` is the trailing pane. The inner handle meets both outer handles, so each boundary joins instead of crossing or stopping: `├` where it meets the leading handle and `┤` where it meets the trailing one. SplitView sets `divider.blending` on its divider cells, so each junction is the arm-union of the crossing light rules.

```wireframe 80x14
 Files       │ main.swift                                   │ Inspector
 ▾ Sources   │ import Tessera                               │ Size   1.2 KB
   App.swift │                                              │ Lines  48
   main.swift│ @main                                        │ Saved  2 min ago
 ▸ Tests     │ struct Demo: App {                           │
             │     var body: some Scene { … }               │
             │ }                                            │
             │                                              │
             ├──────────────────────────────────────────────┤
             │ Terminal                                     │
             │ $ swift build                                │
             │ Compiling Demo main.swift                    │
             │ Build complete!                              │
             │                                              │
```

```text
Callouts (80x14, 0-based):
1. r0-r13 c0-c12   Leading pane -- stable ID `files`, clipped to its assigned rect
2. r0-r13 c13      Divider handle -- outer handle, Divider `light`; `├` at r8 joins the inner handle
3. r0-r7 c14-c59   Upper pane -- stable ID `editor`, leading pane of the inner SplitView
4. r8 c14-c59      Divider handle -- inner handle between `editor` and `terminal`, Divider `light`
5. r9-r13 c14-c59  Lower pane -- stable ID `terminal`, trailing pane of the inner SplitView
6. r0-r13 c60      Divider handle -- outer handle; `┤` at r8 joins the inner handle
7. r0-r13 c61-c79  Trailing pane -- stable ID `inspector`
```

```text
── chars ──
 Files       │ main.swift                                   │ Inspector
 ▾ Sources   │ import Tessera                               │ Size   1.2 KB
   App.swift │                                              │ Lines  48
   main.swift│ @main                                        │ Saved  2 min ago
 ▸ Tests     │ struct Demo: App {                           │
             │     var body: some Scene { … }               │
             │ }                                            │
             │                                              │
             ├──────────────────────────────────────────────┤
             │ Terminal                                     │
             │ $ swift build                                │
             │ Compiling Demo main.swift                    │
             │ Build complete!                              │
             │                                              │
── style ──
.HHHHH.......D.HHHHHHHHHH...................................D.HHHHHHHHH
.PPPPPPPPP...D.PPPPPPPPPPPPPP...............................D.PPPPPPPPPPPPP
.PPPPPPPPPPP.D..............................................D.PPPPPPPPP
.SSSSSSSSSSSSD.AAAAA........................................D.PPPPPPPPPPPPPPPP
.PPPPPPP.....D.PPPPPPPPPPPPPPPPPP...........................D
.............D.PPPPPPPPPPPPPPPPPPPPPPPPPPPPPP...............D
.............D.P............................................D
.............D..............................................D
.............DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
.............D.HHHHHHHH.....................................D
.............D.PPPPPPPPPPPPP................................D
.............D.MMMMMMMMMMMMMMMMMMMMMMMMM....................D
.............D.KKKKKKKKKKKKKKK..............................D
.............D..............................................D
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

The handle between `editor` and `terminal` has keyboard focus. It draws the `heavy` line `━` in the focus role, foreground-only bold, with no background. This replaces the accent colour the catalog used before (owner decision, omp2 review, 2026-10). Its junctions on the focused side use the heavy set's junction glyphs, `┣` and `┫` (owner decision, 2026-10-10), so the joint is heavy rather than mixed-weight (focus border rule 4; [Focus](../tokens.md#focus)).

```wireframe 80x14
 Files       │ main.swift                                   │ Inspector
 ▾ Sources   │ import Tessera                               │ Size   1.2 KB
   App.swift │                                              │ Lines  48
   main.swift│ @main                                        │ Saved  2 min ago
 ▸ Tests     │ struct Demo: App {                           │
             │     var body: some Scene { … }               │
             │ }                                            │
             │                                              │
             ┣━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┫
             │ Terminal                                     │
             │ $ swift build                                │
             │ Compiling Demo main.swift                    │
             │ Build complete!                              │
             │                                              │
```

```text
Callouts (80x14, 0-based):
1. r0-r13 c0-c12   Leading pane -- stable ID `files`, clipped to its assigned rect
2. r0-r13 c13      Divider handle -- outer handle, Divider `light`; `┣` at r8 is the heavy
                   junction on the focused side
3. r0-r7 c14-c59   Upper pane -- stable ID `editor`, leading pane of the inner SplitView
4. r8 c14-c59      Divider handle -- focused inner handle, Divider `heavy` line in the
                   focus role
5. r9-r13 c14-c59  Lower pane -- stable ID `terminal`, trailing pane of the inner SplitView
6. r0-r13 c60      Divider handle -- outer handle, Divider `light`; `┫` at r8 is the heavy
                   junction on the focused side
7. r0-r13 c61-c79  Trailing pane -- stable ID `inspector`
```

```text
── chars ──
 Files       │ main.swift                                   │ Inspector
 ▾ Sources   │ import Tessera                               │ Size   1.2 KB
   App.swift │                                              │ Lines  48
   main.swift│ @main                                        │ Saved  2 min ago
 ▸ Tests     │ struct Demo: App {                           │
             │     var body: some Scene { … }               │
             │ }                                            │
             │                                              │
             ┣━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┫
             │ Terminal                                     │
             │ $ swift build                                │
             │ Compiling Demo main.swift                    │
             │ Build complete!                              │
             │                                              │
── style ──
.HHHHH.......D.HHHHHHHHHH...................................D.HHHHHHHHH
.PPPPPPPPP...D.PPPPPPPPPPPPPP...............................D.PPPPPPPPPPPPP
.PPPPPPPPPPP.D..............................................D.PPPPPPPPP
.SSSSSSSSSSSSD.AAAAA........................................D.PPPPPPPPPPPPPPPP
.PPPPPPP.....D.PPPPPPPPPPPPPPPPPP...........................D
.............D.PPPPPPPPPPPPPPPPPPPPPPPPPPPPPP...............D
.............D.P............................................D
.............D..............................................D
.............FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF
.............D.HHHHHHHH.....................................D
.............D.PPPPPPPPPPPPP................................D
.............D.MMMMMMMMMMMMMMMMMMMMMMMMM....................D
.............D.KKKKKKKKKKKKKKK..............................D
.............D..............................................D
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

The handle between `files` and the nested column has focus. It draws the `heavy` line `┃` in the focus role, foreground-only bold, with no background. This replaces the accent colour the catalog used before (owner decision, omp2 review, 2026-10). The inner `light` handle meets it at `┣`, the heavy-set junction (owner decision, 2026-10-10).

```wireframe 80x14
 Files       ┃ main.swift                                   │ Inspector
 ▾ Sources   ┃ import Tessera                               │ Size   1.2 KB
   App.swift ┃                                              │ Lines  48
   main.swift┃ @main                                        │ Saved  2 min ago
 ▸ Tests     ┃ struct Demo: App {                           │
             ┃     var body: some Scene { … }               │
             ┃ }                                            │
             ┃                                              │
             ┣──────────────────────────────────────────────┤
             ┃ Terminal                                     │
             ┃ $ swift build                                │
             ┃ Compiling Demo main.swift                    │
             ┃ Build complete!                              │
             ┃                                              │
```

```text
Callouts (80x14, 0-based):
1. r0-r13 c0-c12   Leading pane -- stable ID `files`, clipped to its assigned rect
2. r0-r13 c13      Divider handle -- outer handle, focused: Divider `heavy` line; `┣` at r8
                   is the heavy-set junction
3. r0-r7 c14-c59   Upper pane -- stable ID `editor`, leading pane of the inner SplitView
4. r8 c14-c59      Divider handle -- inner handle, Divider `light`; `┤` at r8 c60 joins the
                   outer handle
5. r9-r13 c14-c59  Lower pane -- stable ID `terminal`, trailing pane of the inner SplitView
6. r0-r13 c60      Divider handle -- outer handle, Divider `light`
7. r0-r13 c61-c79  Trailing pane -- stable ID `inspector`
```

```text
── chars ──
 Files       ┃ main.swift                                   │ Inspector
 ▾ Sources   ┃ import Tessera                               │ Size   1.2 KB
   App.swift ┃                                              │ Lines  48
   main.swift┃ @main                                        │ Saved  2 min ago
 ▸ Tests     ┃ struct Demo: App {                           │
             ┃     var body: some Scene { … }               │
             ┃ }                                            │
             ┃                                              │
             ┣──────────────────────────────────────────────┤
             ┃ Terminal                                     │
             ┃ $ swift build                                │
             ┃ Compiling Demo main.swift                    │
             ┃ Build complete!                              │
             ┃                                              │
── style ──
.HHHHH.......F.HHHHHHHHHH...................................D.HHHHHHHHH
.PPPPPPPPP...F.PPPPPPPPPPPPPP...............................D.PPPPPPPPPPPPP
.PPPPPPPPPPP.F..............................................D.PPPPPPPPP
.SSSSSSSSSSSSF.AAAAA........................................D.PPPPPPPPPPPPPPPP
.PPPPPPP.....F.PPPPPPPPPPPPPPPPPP...........................D
.............F.PPPPPPPPPPPPPPPPPPPPPPPPPPPPPP...............D
.............F.P............................................D
.............F..............................................D
.............FDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
.............F.HHHHHHHH.....................................D
.............F.PPPPPPPPPPPPP................................D
.............F.MMMMMMMMMMMMMMMMMMMMMMMMM....................D
.............F.KKKKKKKKKKKKKKK..............................D
.............F..............................................D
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

At 40 columns `files` uses the content minimum: it keeps the 13 cells its rows need. `editor` takes the remaining 26 cells. Its code rows are `Text(...).lineLimit(1)`, so each row that does not fit marks its own cut with `…`. The app has collapsed `inspector`, which has no rect and no handle.

```wireframe 40x8
 Files       │ main.swift
 ▾ Sources   │ import Tessera
   App.swift │
   main.swift│ @main
 ▸ Tests     │ struct Demo: App {
             │     var body: some Sce…
             │ }
             │
```

```text
Callouts (40x8, 0-based):
1. r0-r7 c0-c12   Leading pane -- stable ID `files`; `.content` minimum, floor 13 cells
2. r0-r7 c13      Divider handle -- one-cell boundary between `files` and `editor`, Divider `light`
3. r0-r7 c14-c39  Trailing pane -- stable ID `editor`, 26-cell remainder; its rows are
                  `Text(...).lineLimit(1)`, so row 5 ends in the Text's own `…`;
                  SplitView adds no ellipsis
```

```text
── chars ──
 Files       │ main.swift
 ▾ Sources   │ import Tessera
   App.swift │
   main.swift│ @main
 ▸ Tests     │ struct Demo: App {
             │     var body: some Sce…
             │ }
             │
── style ──
.HHHHH.......D.HHHHHHHHHH
.PPPPPPPPP...D.PPPPPPPPPPPPPP
.PPPPPPPPPPP.D
.SSSSSSSSSSSSD.AAAAA
.PPPPPPP.....D.PPPPPPPPPPPPPPPPPP
.............D.PPPPPPPPPPPPPPPPPPPPPPP
.............D.P
.............D
── legend ──
.  default
D  fg=border
H  fg=secondary bold
P  fg=primary
A  fg=accent
S  fg=primary bg=selection.fill
```

## States

The fixtures cover natural two-pane and three-pane arrangements, a completed drag, application-driven collapse, a 24x6 over-constrained allocation, the 40-column `mobile` state at natural height (40x10), the declared 17x4 `min` viewport, both axes, nested junctions, focused handles in both axes, and a 40x8 content-minimum pane. Idle is any stable fixture without an active pointer drag; loading, empty, and error remain pane-content states and are rendered by the application-provided child, not by SplitView. A disabled handle draws in the `disabled` role and has no resize interaction when its adjacent visible panes cannot change their controlled sizes.

## State model

| State                     | Owner        | Type                                                                                                     | Reset or clamp rule                                                                                                                                                                                                                         |
| ------------------------- | ------------ | -------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| pane configuration        | Binding      | ordered `[SplitViewPane]` containing stable `ID`, `SplitViewPaneSizing`, and `isCollapsed`               | App is authoritative. Every sizing value is valid by construction. Drag and keys change only `sizing.ideal`; `defaultIdeal` changes only through the binding. A collapsed pane retains its sizing and receives a zero main-axis rect.       |
| axis                      | Binding      | `Axis`                                                                                                   | App is authoritative. On change, transpose main/cross-axis negotiation, cancel `pointer drag`, and clear a `focused divider handle` that is no longer live.                                                                                 |
| visible pane sequence     | derived      | ordered `[Pane.ID]`                                                                                      | Recompute from `pane configuration` on every update; omit collapsed panes without changing their identity or order in the binding.                                                                                                          |
| pane priority             | layout value | integer from the child view's `.layoutPriority(_:)`; default 0                                           | Read on every layout. The shared Flex resolver grows the highest-priority pane first, capped at its maximum, and compresses lower priorities first; SplitViewPane does not store a second priority.                                         |
| negotiated pane rects     | derived      | `[Pane.ID: Rect]`                                                                                        | Recompute from `pane configuration`, pane priority, `axis`, and parent bounds through the shared Flex resolver; clamp all extents to nonnegative integers and parent clipping.                                                              |
| focused divider handle    | derived      | `FocusID?`                                                                                               | Recompute from the FocusManager after layout; clear if its adjacent visible pair disappears or becomes nonresizable.                                                                                                                        |
| pointer drag              | NodeState    | optional `(leadingID: Pane.ID, trailingID: Pane.ID, origin: Int, leadingStart: Int, trailingStart: Int)` | Set only during a drag on a live `divider handle`; retain through ordinary reconciliation while the same stable adjacent pane pair remains live; clear only on release, axis change, pair disappearance, focus loss, or node identity loss. |
| focus return candidate    | NodeState    | `[Pane.ID: FocusID]`                                                                                     | When a focused descendant is hidden by `pane configuration`, remember it only if it belongs to that pane; discard it when that focus ID is no longer live.                                                                                  |
| keyboard resizing enabled | Binding      | `Bool`                                                                                                   | App is authoritative. When false, omit divider focusability and clear `focused divider handle` on reconciliation.                                                                                                                           |
| collapse focus target     | derived      | `FocusID?`                                                                                               | When a focused descendant is hidden, choose the first focusable descendant in the next visible pane, then the previous visible pane, otherwise nil; recompute whenever visibility or focusability changes.                                  |
| split view styles         | Environment  | role `Style` values                                                                                      | Resolve `primary`, `border`, `focus`, and `disabled` each render; never retain style in widget state.                                                                                                                                       |

A pane's ID is stable across a sizing or visibility mutation. Reordering the binding is an explicit application operation; SplitView must not interpret a changed index as the old pane. `SplitViewPaneSizing` validates its bounds at construction, and a `.content` minimum is measured at layout. A visible pane's actual allocation is derived, so over-constraint can shrink or clip it without mutating the binding.

## Interaction

### Focus, collapse, and restoration

A live divider receives an explicit focus ID derived from its ordered pair of stable pane IDs, for example `split.files.editor`; it is focusable only while `keyboard resizing enabled` is true and the pair has an adjustable cell. Clicking a handle follows Slice 5's click-to-focus rule before this widget's mouse action.

Divider identities are the narrow stable-runtime-identity exception: SplitView derives each live divider's manager-only `FocusID` from its stable adjacent pane pair and axis. They are not public `id:` or `focused:` initializer arguments, and callers do not receive automatic IDs. Ordinary controls still require explicit caller composition with `.focusable(id).focused(binding, equals: id)`.

When the application collapses a pane containing the graph's focused descendant, SplitView records that descendant as the pane's `focus return candidate`, then requests the nearest focusable descendant in the next visible pane; if none exists, it requests the previous visible pane; if neither exists, it clears focus. This is restoration from an invalidated target, not navigation. On a later application expansion, SplitView restores the candidate only when the FocusManager focus is still `nil` and the candidate is live; it never steals a user's newer focus. If the candidate was removed while hidden, it is discarded and focus remains unchanged. Restoration is designed and not built. As built, the graph gives focus to the view that has it by default when the focused view is removed, hidden, disabled, or made inert, and keeps it on a view scrolled out of sight, so focus is `nil` only while no view on screen takes focus; the test for a newer focus has to be restated against that before restoration is built.

### Key table

| Key         | Precondition                                             | Effect                                                                                                                                                                                               | Consumed |
| ----------- | -------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| Left        | `focused divider handle` is set and `axis` is horizontal | Decrements the leading adjacent pane's `sizing.ideal` by one and increments the trailing adjacent pane's `sizing.ideal` by one through `pane configuration`; clamps at the negotiated pair bounds.   | yes      |
| Right       | `focused divider handle` is set and `axis` is horizontal | Increments the leading adjacent pane's `sizing.ideal` by one and decrements the trailing adjacent pane's `sizing.ideal` by one through `pane configuration`; clamps at the negotiated pair bounds.   | yes      |
| Up          | `focused divider handle` is set and `axis` is vertical   | Decrements the leading adjacent pane's `sizing.ideal` by one and increments the trailing adjacent pane's `sizing.ideal` by one through `pane configuration`; clamps at the negotiated pair bounds.   | yes      |
| Down        | `focused divider handle` is set and `axis` is vertical   | Increments the leading adjacent pane's `sizing.ideal` by one and decrements the trailing adjacent pane's `sizing.ideal` by one through `pane configuration`; clamps at the negotiated pair bounds.   | yes      |
| Shift-Left  | `focused divider handle` is set and `axis` is horizontal | Decrements the leading adjacent pane's `sizing.ideal` by five and increments the trailing adjacent pane's `sizing.ideal` by five through `pane configuration`; clamps at the negotiated pair bounds. | yes      |
| Shift-Right | `focused divider handle` is set and `axis` is horizontal | Increments the leading adjacent pane's `sizing.ideal` by five and decrements the trailing adjacent pane's `sizing.ideal` by five through `pane configuration`; clamps at the negotiated pair bounds. | yes      |
| Shift-Up    | `focused divider handle` is set and `axis` is vertical   | Decrements the leading adjacent pane's `sizing.ideal` by five and increments the trailing adjacent pane's `sizing.ideal` by five through `pane configuration`; clamps at the negotiated pair bounds. | yes      |
| Shift-Down  | `focused divider handle` is set and `axis` is vertical   | Increments the leading adjacent pane's `sizing.ideal` by five and decrements the trailing adjacent pane's `sizing.ideal` by five through `pane configuration`; clamps at the negotiated pair bounds. | yes      |
| `=`         | `focused divider handle` is set                          | Sets the leading and trailing adjacent panes' `sizing.ideal` to their `sizing.defaultIdeal` through `pane configuration`; other panes are unchanged.                                                 | yes      |
| Tab         | `focused divider handle` is set                          | Leaves focus routing to the application's installed handler; does not mutate `pane configuration`.                                                                                                   | no       |
| Esc         | `focused divider handle` is set                          | Leaves the event available to ancestors and the application; does not mutate `pane configuration`.                                                                                                   | no       |

With the flexible, slack-absorbing pane at the higher priority, each successful arrow-key resize moves the resolved divider boundary on its first key press rather than consuming slack by refilling a fixed side pane.

### Mouse table

| Event        | Region         | Precondition                                                                                                | Effect                                                                                                                                                                                                                                                          | Consumed |
| ------------ | -------------- | ----------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| click        | Divider handle | `pointer drag` is empty and the handle's pair exists in `visible pane sequence`                             | Focuses the corresponding `focused divider handle`; leaves `pane configuration` unchanged.                                                                                                                                                                      | yes      |
| drag         | Divider handle | the handle's pair exists in `visible pane sequence` and both panes have capacity within their sizing bounds | On the first event, records `pointer drag`; on each event, converts pointer displacement on `axis` to an integer delta, then updates only the pair's `sizing.ideal` values through `pane configuration`, preserving the pair total whenever both bounds permit. | yes      |
| drag         | Divider handle | `pointer drag` is set and its pair is absent from `visible pane sequence`                                   | Clears `pointer drag` and leaves `pane configuration` unchanged.                                                                                                                                                                                                | yes      |
| double-click | Divider handle | the handle's pair exists in `visible pane sequence`                                                         | Focuses the handle as a click does, then sets the pair's `sizing.ideal` values to their `sizing.defaultIdeal` through `pane configuration`, as `=` does.                                                                                                        | yes      |

Dragging accepts displacement only along the main axis: vertical movement on a vertical handle, and horizontal movement on a horizontal handle. The grab zone is the one-cell handle plus one cell on each side in the direction the handle moves (left and right for a vertical divider, up and down for a horizontal one). Those extra cells take hit-test precedence over pane content but draw nothing, so the rendered divider stays one cell. Double-click on a handle, or `=` while it is focused, resets the pair to `sizing.defaultIdeal`. No hover, wheel, or click-to-collapse behavior is specified: visibility stays entirely under app control, and nothing collapses automatically when panes are clipped.

## Sizing

The public controlled sizing value is independent of `FlexConstraint`:

```swift
public struct SplitViewPaneSizing: Equatable, Sendable {
  public enum Minimum: Equatable, Sendable, ExpressibleByIntegerLiteral {
    case cells(Int)
    case content  // the child's measured main-axis minimum

    public init(integerLiteral value: Int) { self = .cells(value) }
  }

  public init(minimum: Minimum = .cells(0), ideal: Int, defaultIdeal: Int? = nil, maximum: Int? = nil)
}
```

All values are whole cells. For `.cells(n)`, construction requires `0 <= n <= ideal <= maximum` when maximum is present; `.content` is checked against `maximum` only, and `defaultIdeal` is checked like `ideal`. `nil` maximum is unbounded. The pane's child may render an intrinsic ideal larger than its assigned segment; explicit pane sizing wins. Text children lay out again at the assigned width (they wrap or mark their last visible row); non-text geometry clips, rather than silently changing application state.

`.content` is a floor measured on every layout from the child's main-axis minimum and capped at `maximum`. It is never stored: the resolver raises the initial allocation to the floor when the floor is larger, and the binding's `ideal` is unchanged. `ideal` is the requested size; `defaultIdeal` is the reset target. It defaults to `ideal` and changes only through the binding, never through drag or keys. Drag and keys change `ideal` alone, and `=` or a double-click moves the pair back to `defaultIdeal`.

SplitView reserves one cell per adjacent visible pair, then lowers each visible pane to the exact [Flex resolver item fields](../primitives/flex.md#constraint-resolution):

| Pane input             | Flex resolver field                                                                                |
| ---------------------- | -------------------------------------------------------------------------------------------------- |
| `sizing.minimum`       | `floor`: `.cells(n)` gives `n`; `.content` gives the child's measured minimum, capped at `maximum` |
| `sizing.ideal`         | `initial allocation`; raised to the floor when the floor is larger                                 |
| `sizing.maximum`       | `growth cap`; nil remains unbounded                                                                |
| `sizing.defaultIdeal`  | none; reset target only, never a resolver item                                                     |
| range adapter          | `growth weight = 1`; `compression phase = minimum`                                                 |
| child `layoutPriority` | separate priority metadata; never copied into the resolver item                                    |
| `isCollapsed == true`  | no resolver item, zero rect, no handle; retain every controlled bound value                        |

The resolver begins at requested ideals. Positive remainder grows higher-priority panes first up to their maxima, with earliest-source integer remainder. Negative remainder compresses lower-priority panes first toward their minima, with later-source remainder yielding first. A container that needs immediate divider response gives its flexible, slack-absorbing pane the higher priority, so fixed side panes remain at their requested ideals instead of being refilled from slack. If visible minima plus handles still exceed the proposal, SplitView reports that floor and the parent clips trailing placement. It never writes reconciled sizes back to the binding.

A pane that does not fit is clipped at the trailing edge of the parent's clip rect. SplitView adds no ellipsis itself: a Text inside a pane wraps to the assigned width or marks its own last visible row, per [Text](../primitives/text.md#truncation). Nothing collapses automatically. An app that prefers collapsing sets `isCollapsed` itself, for example from a width check.

The table is fixture-specific so every result is exact:

| Proposal                                        | Result | Rule                                                                                                                               |
| ----------------------------------------------- | ------ | ---------------------------------------------------------------------------------------------------------------------------------- |
| nil x nil                                       | 80x10  | Natural three-pane requested ideals sum 16 + 1 + 46 + 1 + 16; cross-axis ideal is 10.                                              |
| 80x10                                           | 80x10  | Tight proposal exactly matches the natural three-pane requested ideals.                                                            |
| 12x3                                            | 17x4   | Two pane minima plus one handle report the 17x4 floor; a parent assigning 12x3 clips placement.                                    |
| 120x20                                          | 80x10  | All fixture panes have reached their maxima, so SplitView reports 80x10 and leaves parent slack unused.                            |
| 40x nil                                         | 40x10  | Mobile's controlled 8 + 1 + 24 + 1 + 6 requested allocation fills the main axis; cross-axis ideal is 10 at natural height.         |
| 24x6 parent allocation after a 30x6 measurement | 30x6   | Three pane minima and handles measure 8 + 1 + 12 + 1 + 8; graph clipping produces the 24x6 over-constrained rendering.             |
| 40x8                                            | 40x8   | `files` is `.content` and keeps the 13 cells its rows need; collapsed `inspector` has no item, so `editor` takes the remaining 26. |

## Environment

- `primary` -- inherited by ordinary pane content.
- `border` -- applied to an unfocused divider handle.
- `focus` -- applied as a bold foreground-only overlay to a focused divider (owner decision, 2026-10-19: the terminal's default foreground, no hue). The focus role has no background and no rounded corner glyphs (owner decision, 2026-10-10). A focused handle draws the `heavy` line of Divider's glyph table, and its junctions are the heavy set's `┣ ┫ ┳ ┻ ╋` (owner decision, 2026-10-10). The heavy junction column is in [border sets](../tokens.md#border-sets).
- `disabled` -- applied to a nonresizable divider handle.
- `divider.style` -- [Divider](../primitives/divider.md) glyph selection. SplitView draws `light` by default, switches a focused handle to `heavy`, and receives identical geometry for every glyph style.
- `divider.blending` -- `.blended` on SplitView's divider cells, so crossing light handles join as `├`, `┤`, `┬`, `┴`, or `┼`; ASCII junctions are `+`.
- The [Focus](../tokens.md#focus) rules (rule 4 for split dividers and rule 6 for ASCII) -- provide the foreground-only focus presentation for the one-cell handle without inventing a component-specific focus color, and without the background or rounded corner glyphs of the focus border (owner decision, 2026-10-10).
- `truncation.mark` and the degradation ladder in [tokens.md](../tokens.md) -- consumed by pane content and the split's ASCII fallback; SplitView never cuts a grapheme itself.

System and custom styling use the shared complete-`Style` environment merge fixed by [system and custom style plumbing](../../spec/phase-4/slice-03-styling-and-decoration.md#system-and-custom-style-plumbing). The focused divider is the exception: it overlays only the focus foreground and boldness, leaving its background transparent. This replaces the accent color the divider used before (owner decision, omp2 review, 2026-10). SplitView does not introduce a parallel `SplitViewStyle` protocol or expose pane business state to styling.

## Primitive dependencies

- [Divider](../primitives/divider.md) (`ready`) -- supplies the `light` and `heavy` rule glyphs, the blended junction rule, and sizing; SplitView owns handle focus, hit testing, and drag. The heavy junction column is in [border sets](../tokens.md#border-sets).
- [Text](../primitives/text.md) (`ready`) -- pane labels and content in the fixtures; actual child content is application supplied.
- `FocusManager` and `.focusable` (Slice 4) -- divider keyboard focus and safe focus reassignment during collapse.
- `.onMouse` and hit testing (Slice 5) -- pointer drag and click-to-focus on a handle.
- [Flex](../primitives/flex.md) (`ready`) -- the canonical integer constraint resolver; SplitView adapts pane ranges to it, measures `.content` floors from its child, and never owns a competing allocator.

SplitView depends on neither Form nor Outline. Source browsing, directory mapping, and route-oriented sidebars are post-1.0 application composition concerns, not responsibilities of this low-level adjacency widget.

## What is built

`SplitView` with its ordered panes, a minimum, a requested ideal and a maximum in whole cells, collapsed panes, and a light divider that joins the lines it meets. The code spells the ideal `requestedIdeal`.

Designed and not built: `defaultIdeal` and the `.content` minimum; the divider as a stop of Tab, its keys, its drag, its reset and its heavy look; and giving focus back when a collapsed pane returns. A terminal without a mouse still draws every divider, and the keys move it.

## Requirements

- `split view preserves stable pane identity and sizing across requested ideal changes` (state model: pane configuration; drag wireframe)
- `split view renders one one-cell handle between each adjacent visible pane` (natural two-pane and three-pane anatomy)
- `split view omits collapsed panes and their handles without replacing application content` (collapsed wireframe; state model: visible pane sequence)
- `split view grows higher priority panes before lower priority panes reach surplus` (sizing: pane adapter table)
- `a higher-priority flexible pane absorbs surplus before fixed side panes are refilled` (sizing: resolver rules)
- `split view never writes effective negotiated sizes back to pane configuration` (state model: pane configuration; sizing: resolver rules)
- `split view uses flex floors before clipping trailing panes under over-constraint` (sizing: 24x6 parent allocation; over-constrained wireframe)
- `split view reports its declared minimum before a smaller parent clips placement` (sizing: 12x3; declared minimum wireframe)
- `split view reports its fixture maximum without allocating invented blank growth` (sizing: 120x20)
- `split view retains all application-selected panes at the mobile viewport` (mobile wireframe)
- `split view changes defaultIdeal only through the pane binding` (state model: pane configuration; sizing: defaultIdeal row)
- `content minimum floor is measured from the child on every layout and capped at maximum` (sizing: minimum enum; Flex table)
- `split view keeps a content-minimum pane at the cells its rows need at 40 columns` (narrow-40 wireframe; sizing: minimum enum)
- `split view clips a pane that does not fit at the trailing edge with no ellipsis` (sizing: clipping paragraph; declared minimum wireframe)
- `split view never collapses a pane automatically under over-constraint` (degradation: below the declared minimum; collapsed wireframe)
- `nested split handles join at blended junctions` (nested layout anatomy)

### Focus

- `split view restores a hidden focused descendant only when focus remains clear` (state model: focus return candidate)
- `split view moves focus to the nearest visible pane when collapsing the focused pane` (state model: collapse focus target)
- `focused divider arrow keys move the boundary on first press with flexible slack` (key table; sizing: resolver rules)
- `horizontal divider handle arrow keys resize only its adjacent controlled pane pair` (key table: Left and Right)
- `vertical divider handle arrow keys resize only its adjacent controlled pane pair` (key table: Up and Down)
- `split view leaves tab and escape available to application routing` (key table: Tab and Esc)
- `focused divider styling overlays only a bold focus foreground with no background` (environment: `focus`)
- `split view moves a focused divider five cells with shift arrow keys` (key table: Shift-Left, Shift-Right, Shift-Up, Shift-Down)
- `split view resets a focused divider pair to defaultIdeal with equals` (key table: `=`)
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
- `split view resets a divider pair to defaultIdeal on double-click` (mouse table: double-click row)
- `divider grab zone hit-tests one cell to each side without drawing extra cells` (interaction: grab zone; nested anatomy)
- `clicking a divider handle focuses it and leaves pane configuration unchanged` (mouse table: click)
- `divider drag follows the main axis only and ignores cross-axis movement` (mouse table: drag)
- `pointer drag cancels on axis change, focus loss, node identity loss and pane removal` (state model: pointer drag)
- `split view has no hover, wheel or click-to-collapse behaviour` (Decisions; mouse table)
- `split view handles stay interactive under ASCII and show a one-cell handle without mouse capability` (Degradation; mouse table)

## Degradation

- **`NO_COLOR`:** preserve Divider glyphs, one-cell geometry, hit regions, and keyboard behavior. The focused divider's foreground-only focus treatment degrades through the token ladder's bold treatment instead of a color distinction.
- **16-color:** retain the same semantic `primary`, `secondary`, `focus`, and `disabled` styles using the environment's indexed approximation; a focused divider still overlays only its bold focus foreground, with no background fill. Allocation and clipping do not change.
- **ASCII-only:** replace `│` and `─` with the Divider `ascii` glyphs `|` and `-`, and junctions with `+`. A focused divider cannot take the heavier line, so it stays `|` or `-` and is drawn in bold instead. Replace pane-content truncation `…` with `~` according to [tokens.md](../tokens.md#degradation-ladder). Handles remain exactly one cell and fully interactive.
- **Below the declared minimum:** report the floor during measurement, accept the parent's smaller clip rect during placement, and paint only visible leading cells. Never collapse a pane, mutate its sizing, or substitute navigation content automatically.

## Decisions and exact deferrals

- **Public pane construction:** The controlled input is one binding to an ordered `[SplitViewPane]`. Each element contains its stable ID, valid `SplitViewPaneSizing`, and collapsed flag. Separate parallel bindings are rejected because they can diverge in membership or order.
- **Sizing adapter:** `SplitViewPaneSizing` owns the minimum (fixed cells or `.content`), requested ideal, reset target, and optional maximum. The child view's existing `.layoutPriority(_:)` value controls growth and compression tiers. SplitView lowers both into the shared [Flex contract](../primitives/flex.md), keeps the public pane model independent of `FlexConstraint`, and has no static fallback allocator.
- **Styling:** SplitView consumes the shared semantic complete-`Style` values. A focused divider draws the `heavy` line and overlays only the bold focus foreground, leaving its background transparent; it does not define a separate style protocol. Custom application styling uses the same environment merge fixed by [system and custom style plumbing](../../spec/phase-4/slice-03-styling-and-decoration.md#system-and-custom-style-plumbing).
- **Programmatic expansion focus:** A saved descendant is restored only while focus is nil. Expansion never steals a newer focus selection.
- **Pane removal during drag:** Removing either stable pane cancels the drag. SplitView never retargets by positional index.
- **Nested junctions:** nested splits join where their handles meet, using blended light junctions; a focused heavy handle's junctions use the heavy set's `┣ ┫ ┳ ┻ ╋` (owner decision, 2026-10-10). Blended light junctions: owner decision, omp2 review, 2026-10.
- **Content minimum:** each pane chooses a fixed cell minimum or `.content`, the child's measured minimum. Owner decision, omp2 review, 2026-10.
- **Keyboard step and reset:** Shift-arrow keys move a focused divider five cells; `=` and double-click reset the pair to `sizing.defaultIdeal`. Owner decision, omp2 review, 2026-10.
- **Grab zone:** a handle hit-tests one cell to each side; drawn cells are unchanged. Owner decision, omp2 review, 2026-10.
- **Clipping:** a parent too small for every minimum clips trailing panes with no ellipsis; nothing collapses automatically, and an app may collapse explicitly. Owner decision, omp2 review, 2026-10.
- **ASCII focus:** junctions are `+`, and a focused divider is bold. Owner decision, omp2 review, 2026-10.
- **Divider focus identity (key E1):** dividers take manager-only focus IDs derived from their stable adjacent pane pair and axis (see [Focus, collapse, and restoration](#focus-collapse-and-restoration)); every other focus stop keeps key E1's explicit, caller-composed ID. Collapse restoration covers a hidden pane only: a removed focused node still clears focus, as key E1 requires.

This design was reviewed against the [Phase 4 theses](../../spec/phase-4.md): pane data is controlled, drag state is ephemeral and identity-bound, input is routed explicitly, and all geometry is deterministic integer-cell output.

## Open questions

**Where the shares of a held divider stand.** Proposal: A, on the top edge, where they cover nothing. B puts them on the divider, as the reference does, over a row of both panes. C leaves them out: the panes themselves show what the person is doing.

```wireframe 80x7 id=tip-options-80
A on the top edge          B on the divider           C no tip
╭───── 45% ┳ 55% ───────╮  ╭──────────┳────────────╮  ╭──────────┳────────────╮
│ a.lua    ┃ print(1)   │  │ a.lua    ┃ print(1)   │  │ a.lua    ┃ print(1)   │
│ b.lua    ┃ log("x")   │  │ b.lu 45% ┃ 55% "x")   │  │ b.lua    ┃ log("x")   │
│ c.lua    ┃ exit(0)    │  │ c.lua    ┃ exit(0)    │  │ c.lua    ┃ exit(0)    │
│          ┃            │  │          ┃            │  │          ┃            │
╰──────────┻────────────╯  ╰──────────┻────────────╯  ╰──────────┻────────────╯
```

```text
── chars ──
A on the top edge          B on the divider           C no tip
╭───── 45% ┳ 55% ───────╮  ╭──────────┳────────────╮  ╭──────────┳────────────╮
│ a.lua    ┃ print(1)   │  │ a.lua    ┃ print(1)   │  │ a.lua    ┃ print(1)   │
│ b.lua    ┃ log("x")   │  │ b.lu 45% ┃ 55% "x")   │  │ b.lua    ┃ log("x")   │
│ c.lua    ┃ exit(0)    │  │ c.lua    ┃ exit(0)    │  │ c.lua    ┃ exit(0)    │
│          ┃            │  │          ┃            │  │          ┃            │
╰──────────┻────────────╯  ╰──────────┻────────────╯  ╰──────────┻────────────╯
── style ──
SSSSSSSSSSSSSSSSS..........SSSSSSSSSSSSSSSS...........SSSSSSSS
RRRRRRGGGGGGGGGGGRRRRRRRR..RRRRRRRRRRRGRRRRRRRRRRRRR..RRRRRRRRRRRGRRRRRRRRRRRRR
R..........G............R..R..........G............R..R..........G............R
R..........G............R..R.....GGGGGGGGGGG.......R..R..........G............R
R..........G............R..R..........G............R..R..........G............R
R..........G............R..R..........G............R..R..........G............R
RRRRRRRRRRRGRRRRRRRRRRRRR..RRRRRRRRRRRGRRRRRRRRRRRRR..RRRRRRRRRRRGRRRRRRRRRRRRR
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
S  fg=secondary -- times, captions, chips and content fading at an edge
G  fg=focus bold -- the divider with focus or in hand, and its tip
```

**What a split does when its minimums do not fit.** The page above cuts the last pane, and the program shows one pane at a time on a narrow screen. A stacked form would let a page that says nothing about narrow screens still be read:

```wireframe 40x9 id=narrow-stacked-40
╭──────────────────────────────────────╮
│ server.lua                           │
│ client.lua                           │
│                                      │
├──────────────────────────────────────┤
│ 12:04 GET /v1/orders 200 14ms        │
│ 12:04 GET /v1/stock 200 3ms          │
│ 12:05 POST /v1/pay 201 88ms          │
╰──────────────────────────────────────╯
```

So would dropping the minimums and keeping the shares, with narrow panes that cut their own lines:

```wireframe 40x6 id=narrow-shares-40
╭─────────────┬────────────────────────╮
│ server.lua  │ 12:04 GET /v1/orders…  │
│ client.lua  │ 12:04 GET /v1/stock …  │
│             │ 12:05 POST /v1/pay 2…  │
│             │                        │
╰─────────────┴────────────────────────╯
```

Proposal: keep the cut. A split that changes direction by itself moves the divider's keys from Left and Right to Up and Down, and needs a height it was not given.

**Whether the log of the live page is a stop of its own.** Proposal: no, as drawn above, with J and K from anywhere. The alternative makes the pane a stop, with a heavy ring, and gives it the plain arrows while it has focus. The keys are then the ones every scroll has, and reading the log takes Tab twice, past the divider.

```wireframe 80x22 id=log-focus-option-80
Logs  production                                                  ⠹ Live  4m 12s
Lines 12,480   Errors 3   Rate  142 /min ▂▃▃▅▄▆▅▇▆█▇█

╭──────────────────────────┳━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
│▌ ⠹ api-gateway   86 /min ┃ 12:04:54 info  GET /v1/orders 200 14ms            ┃
│  ⠹ worker        31 /min ┃ 12:04:55 info  GET /v1/stock/118 200 3ms          ┃
│  ✘ billing       22 /min ┃ 12:04:56 info  POST /v1/orders 201 41ms           ┃
│  ⠹ search         3 /min ┃ 12:04:57 warn  retry 1 of 3: inventory timed out… ┃
│  ○ cron             idle ┃ 12:04:58 info  GET /v1/orders/9931 200 9ms        ┃
│                          ┃ 12:04:59 error inventory: connection refused 10.… ┃
│                          ┃ 12:05:00 info  GET /healthz 200 1ms               ┃
│                          ┃ 12:05:01 info  GET /v1/orders 200 12ms            ┃
│                          ┃ 12:05:02 info  GET /v1/orders 200 14ms            ┃
│                          ┃ 12:05:03 info  GET /v1/stock/118 200 3ms          ┃
│                          ┃ 12:05:04 info  POST /v1/orders 201 41ms           ┃
│ Lines a minute           ┃ 12:05:05 warn  retry 1 of 3: inventory timed out… ┃
│              ▁ ▁▃ ▅▅▃█▇█ ┃ 12:05:06 info  GET /v1/orders/9931 200 9ms        ┃
│      ▃▂▅▃▄▆▄▇█▆█████████ ┃ 12:05:07 error inventory: connection refused 10.… ┃
│ ▄▃█▇▆███████████████████ ┃ 12:05:08 info  GET /healthz 200 1ms               ┃
│ ████████████████████████ ┃ 12:05:09 info  GET /v1/orders 200 12ms            █
╰──────────────────────────┻━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
↑↓ scroll · tab list · q quit
```

```text
Callouts (80x22, 0-based):
1. r3-r20 c27-c79  Pane -- a stop of Tab: a heavy ring in `focus`, bold
2. r21  Key legend -- the plain arrows scroll while the log has focus
```

```text
── chars ──
Logs  production                                                  ⠹ Live  4m 12s
Lines 12,480   Errors 3   Rate  142 /min ▂▃▃▅▄▆▅▇▆█▇█

╭──────────────────────────┳━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
│▌ ⠹ api-gateway   86 /min ┃ 12:04:54 info  GET /v1/orders 200 14ms            ┃
│  ⠹ worker        31 /min ┃ 12:04:55 info  GET /v1/stock/118 200 3ms          ┃
│  ✘ billing       22 /min ┃ 12:04:56 info  POST /v1/orders 201 41ms           ┃
│  ⠹ search         3 /min ┃ 12:04:57 warn  retry 1 of 3: inventory timed out… ┃
│  ○ cron             idle ┃ 12:04:58 info  GET /v1/orders/9931 200 9ms        ┃
│                          ┃ 12:04:59 error inventory: connection refused 10.… ┃
│                          ┃ 12:05:00 info  GET /healthz 200 1ms               ┃
│                          ┃ 12:05:01 info  GET /v1/orders 200 12ms            ┃
│                          ┃ 12:05:02 info  GET /v1/orders 200 14ms            ┃
│                          ┃ 12:05:03 info  GET /v1/stock/118 200 3ms          ┃
│                          ┃ 12:05:04 info  POST /v1/orders 201 41ms           ┃
│ Lines a minute           ┃ 12:05:05 warn  retry 1 of 3: inventory timed out… ┃
│              ▁ ▁▃ ▅▅▃█▇█ ┃ 12:05:06 info  GET /v1/orders/9931 200 9ms        ┃
│      ▃▂▅▃▄▆▄▇█▆█████████ ┃ 12:05:07 error inventory: connection refused 10.… ┃
│ ▄▃█▇▆███████████████████ ┃ 12:05:08 info  GET /healthz 200 1ms               ┃
│ ████████████████████████ ┃ 12:05:09 info  GET /v1/orders 200 12ms            █
╰──────────────────────────┻━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
↑↓ scroll · tab list · q quit
── style ──
BBBBSSSSSSSSSSSS..................................................A.....SSSSSSSS
SSSSSS.........SSSSSSSe...SSSSS....SSSSS.AAAAAAAAAAAA

RRRRRRRRRRRRRRRRRRRRRRRRRRRGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGG
RSikiiiiiiiiiiiiiiijjjjjjjiG.SSSSSSSS.SSSSSS...................................G
R..A...............SSSSSSS.G.SSSSSSSS.SSSSSS...................................G
R..e...............SSSSSSS.G.SSSSSSSS.SSSSSS...................................G
R..A................SSSSSS.G.SSSSSSSS.wwwwww...................................G
R..S..................SSSS.G.SSSSSSSS.SSSSSS...................................G
R..........................G.SSSSSSSS.eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee.G
R..........................G.SSSSSSSS.SSSSSS...................................G
R..........................G.SSSSSSSS.SSSSSS...................................G
R..........................G.SSSSSSSS.SSSSSS...................................G
R..........................G.SSSSSSSS.SSSSSS...................................G
R..........................G.SSSSSSSS.SSSSSS...................................G
R.SSSSSSSSSSSSSS...........G.SSSSSSSS.wwwwww...................................G
R..............A.AA.AAAAAA.G.SSSSSSSS.SSSSSS...................................G
R......AAAAAAAAAAAAAAAAAAA.G.SSSSSSSS.eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee.G
R.AAAAAAAAAAAAAAAAAAAAAAAA.G.SSSSSSSS.SSSSSS...................................G
R.AAAAAAAAAAAAAAAAAAAAAAAA.G.SSSSSSSS.SSSSSS...................................A
RRRRRRRRRRRRRRRRRRRRRRRRRRRGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGG
HHSSSSSSSRRRHHHSSSSSRRRHSSSSS
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, spinners, marks and the caps of the pill
S  fg=secondary -- times, captions, chips and content fading at an edge
H  fg=secondary bold -- keys and column captions
B  bold -- the title
G  fg=focus bold -- the divider with focus or in hand, and its tip
i  bg=selection.inactive -- the chosen row while focus is elsewhere
j  fg=secondary bg=selection.inactive -- its quiet end
k  fg=accent bg=selection.inactive -- its mark
e  fg=error -- errors
w  fg=warning -- warnings
```

## Inspiration

- 2026-07-06 -- `SplitView` is the right second widget exemplar: it uniquely exercises divider drag, min-size negotiation, and collapse (Slice 5 hit testing), none of which Table touches. (triaged from [inbox.md](../inbox.md))
