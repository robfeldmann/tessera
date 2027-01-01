---
kind: view
status: implemented
wire: skeleton
swift: Skeleton
page: Motion
group: motion
milestone: 4
cells: drawn
described: true
props:
- lines
- rows
- shape
- tiles
- variant
---

# Skeleton

A grey stand-in outlining what is about to appear, which holds its room so that nothing jumps when the real thing arrives.

The view is public: its DocC page shows it and says how to use it, and this page keeps the rules.

TSP reference: `elements/motion.md#skeleton`.

A skeleton is the loading state of a view ([the four states](../guide.md#the-four-states)). It takes the view's place and its height. Where the work can be named, a [`Spinner`](spinner.md) or a [`Shimmer`](shimmer.md) says more; a list inside a [`SearchPanel`](picker.md) has a loading state of its own.

## Anatomy

A shape is made of blocks: bars of half a cell's height, so that rows stand apart like lines of text. Blocks hold no text.

| `shape`          | Stands for                       | Blocks                                                                                                                                        | Rows                                                                        |
| ---------------- | -------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------- |
| `text` (default) | a paragraph                      | a bar on each line: 96, 88, 100, 92 and 84 parts in a hundred of the width, then again from the first; the last line 56                       | `lines`, 1 to 24, 3 unless set                                              |
| `avatar`         | a person and a line about them   | a tile of 6 cells on both rows, 2 blanks, a bar of 16; under the bar one of 10                                                                | 2                                                                           |
| `rows`           | a list or a table                | a mark of 1 cell, a blank, a bar, and a value of 6 cells flush right; the bar is 48, 36, 56, 42 or 30 parts in a hundred of the width less 10 | `rows`, 1 to 50, 4 unless set                                               |
| `card`           | the tiles of [`Stats`](stats.md) | in each tile of 14 cells, a bar of 8, one of 5 and one of 11, with the hairlines and the wrapping of `Stats`                                  | 3 for each row of tiles, a blank row between; `tiles`, 1 to 8, 3 unless set |
| `block`          | a chart, an image, an editor     | the whole rectangle                                                                                                                           | 4, or what `min` and `max` give                                             |

- **Widths** are rounded down and are never under one cell. They follow from the line's place in the shape, so no frame or redraw changes them, and two skeletons of one shape and width look alike.
- **Counts** outside their range go to the nearest end of it.
- **An unknown `shape`** is `text`, and an unknown `variant` is `shimmer`.

| `variant`           | Drawn                                                                              | Moves                 |
| ------------------- | ---------------------------------------------------------------------------------- | --------------------- |
| `shimmer` (default) | the blocks, and over them a band of 8 cells, one step brighter                     | the band, every 80 ms |
| `pulse`             | every block one way for one second, and one step brighter for the next             | every second          |
| `wire`              | `╌` for every bar; the tile is one bar; a `block` is a dashed frame of `╌` and `╎` | never                 |

The glyphs, and what one step is, follow the terminal:

| Terminal                                                          | Blocks                                        | One step brighter                                            |
| ----------------------------------------------------------------- | --------------------------------------------- | ------------------------------------------------------------ |
| true colour, foreground and background known                      | `▄` and `█` in `off.fill`                     | the same glyphs in `border`                                  |
| 256 colours, foreground and background known                      | the same, at the nearest index                | the same, at the nearest index                               |
| 16 colours, or a foreground, background or tone that is not known | `░` in `border`                               | `▒▒▓▓▓▓▒▒` for the band, `▒` for `pulse`, in `border`        |
| `NO_COLOR`                                                        | `░`, dim                                      | `▒▒▓▓▓▓▒▒` for the band, `▒` for `pulse`, dim                |
| ASCII, with any colours                                           | `.`, coloured as `░` is in the two rows above | `::####::` for the band, `:` for `pulse`, coloured as `▒` is |

- **Half-height glyphs.** A bar, the mark of `rows` and its value are `▄`; a mark of one cell is about square. The tile of `avatar` and a `block` are `▄` on their first row and `█` below, so each is one solid shape whose top is level with the bars beside it. A `block` of one row is a bar.
- **Shades.** Every cell of a block, the tile and the `block` too, is the shade. At 16 colours `border` is the dim foreground and `off.fill` is at best a background, so the two steps could not be told apart there; the shades tell them by their glyphs.
- **The band is calm.** Its one step has no softer edge, and it stays well below `primary`, so it is never as bright as text.
- **A `tone`** `R` other than `neutral` and `muted` draws the blocks in `faint(R)` and the step in `soft(R)`, or the shades in `R`. `neutral` and `muted` draw as no tone does.
- **`wire`** has no fill: its dashes are `border`, or `R` with a tone, in every terminal. The hairlines of `card` are `border` whatever the tone.

`pulse` suits a page with many skeletons, and `wire` a view that waits for the person and not for data ("Choose a service").

The three are styles: `.skeletonStyle(.pulse)` gives one skeleton that look, or every skeleton in a view, and `.automatic`, the default, draws as `shimmer` does. A change of style while the program runs goes on from the same instant of the shared clock.

## Frames

`shimmer` is the band of [`Shimmer`](shimmer.md#frames) with `W` the width the skeleton is laid out at, not that of its longest bar: `k = floor(now / 80) mod 25`, and its first column is `floor(k * (W + 8) / 25) - 8`. Every block shows the part of the band that is over it, so one light crosses the whole shape, and skeletons of one width and left edge light up together, whatever their shapes. Hairlines are not lit. Six of the 25 frames of three lines in 24 columns, in order, in the shades, where the characters show the band. With `▄` all 8 cells of the band are `border`, on the same columns:

```text
    0 ms   ░░░░░░░░░░░░░░░░░░░░░░░
           ░░░░░░░░░░░░░░░░░░░░░
           ░░░░░░░░░░░░░

  320 ms   ▓▓▓▒▒░░░░░░░░░░░░░░░░░░
           ▓▓▓▒▒░░░░░░░░░░░░░░░░
           ▓▓▓▒▒░░░░░░░░

  640 ms   ░░▒▒▓▓▓▓▒▒░░░░░░░░░░░░░
           ░░▒▒▓▓▓▓▒▒░░░░░░░░░░░
           ░░▒▒▓▓▓▓▒▒░░░

  960 ms   ░░░░░░░▒▒▓▓▓▓▒▒░░░░░░░░
           ░░░░░░░▒▒▓▓▓▓▒▒░░░░░░
           ░░░░░░░▒▒▓▓▓▓

 1280 ms   ░░░░░░░░░░░░▒▒▓▓▓▓▒▒░░░
           ░░░░░░░░░░░░▒▒▓▓▓▓▒▒░
           ░░░░░░░░░░░░▒

 1600 ms   ░░░░░░░░░░░░░░░░░▒▒▓▓▓▓
           ░░░░░░░░░░░░░░░░░▒▒▓▓
           ░░░░░░░░░░░░░
```

`pulse` has two frames, and `floor(now / 1000) mod 2` picks one, here in the shades; with `▄` the first is all `off.fill` and the second all `border`:

```text
    0 ms   ░░░░░░░░░░░░░░░░░░░░░░░
           ░░░░░░░░░░░░░░░░░░░░░
           ░░░░░░░░░░░░░

 1000 ms   ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒
           ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒
           ▒▒▒▒▒▒▒▒▒▒▒▒▒
```

- **At time zero** both draw the blocks with no step, which is also the still form, so snapshots and still pictures show the plain blocks.
- **In step.** Skeletons of one width have their band in the same columns; skeletons of different widths start and end the pass together, as do shimmering texts. All `pulse` skeletons change in the same frame.
- **What changes.** With `shimmer`, at most 8 cells on each row in 80 columns, and 12 in the shades, as in [a shimmering text](shimmer.md#frames) of that width. With `pulse`, every cell of every block, once a second.
- **Ticks.** While a block is in view, `shimmer` asks for a frame every 80 ms and `pulse` every 1000 ms. `wire`, a still skeleton, one out of view, and one on a described surface ask for none.

## From loading to loaded

The program swaps the skeleton for the content in one frame. Nothing fades, and the band does not finish its pass. The page does not move because both take the same rows:

- a paragraph of `n` lines takes `lines: n`;
- a list of `n` rows takes `rows: n`;
- a [`Table`](table.md) of `n` rows takes `rows: n + 2`, since its head and the rule under it take two;
- `Stats` of `n` tiles take `tiles: n`, and wrap at the same width as long as no tile is wider than 14 cells;
- a chart or an image takes a `block` with its height.

A program that cannot know the count sets the usual one, and gives the view a `min` height that both keep when what stands below must not move at all. What is above never moves.

A page of tiles, a table of three rows and a paragraph, loading:

```wireframe 80x15 id=page-loading-80
Services  vale-api

▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄

▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                       ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                               ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                 ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                           ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                                   ▄▄▄▄▄▄

▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
```

```text
── chars ──
Services  vale-api

▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄

▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                       ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                               ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                 ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                           ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                                   ▄▄▄▄▄▄

▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
── style ──
aaaaaaaa..bbbbbbbb

cccccccc........d..cccccccc........d..cccccccc
ccccc...........d..ccccc...........d..ccccc
ccccccccccc.....d..ccccccccccc.....d..ccccccccccc

c.ccccccccccccccccccccccccccccccccc.......................................cccccc
c.ccccccccccccccccccccccccc...............................................cccccc
c.ccccccccccccccccccccccccccccccccccccccc.................................cccccc
c.ccccccccccccccccccccccccccccc...........................................cccccc
c.ccccccccccccccccccccc...................................................cccccc

cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
cccccccccccccccccccccccccccccccccccccccccccc
── legend ──
.  default
a  fg=primary bold -- the title and the values
b  fg=secondary -- labels, sub lines and heads
c  fg=off.fill -- the shapes
d  fg=border -- the hairline between tiles
```

The same page, loaded. Every part starts on the row it started on:

```wireframe 80x15 id=page-loaded-80
Services  vale-api

Services        │  Failure rate    │  Response time
24              │  0.42%           │  182 ms
2 lagging       │  last hour       │  budget 250 ms

Pod                                                                          CPU
────────────────────────────────────────────────────────────────────────────────
api-x2kqp                                                                   120m
worker-m7lzt                                                                860m
scheduler-qq8rn                                                              35m

Two services lag behind the release of this morning. Both wait for the same
queue, which drains at about 40 jobs a second and should be empty before noon,
an hour ahead of the next release.
```

```text
── chars ──
Services  vale-api

Services        │  Failure rate    │  Response time
24              │  0.42%           │  182 ms
2 lagging       │  last hour       │  budget 250 ms

Pod                                                                          CPU
────────────────────────────────────────────────────────────────────────────────
api-x2kqp                                                                   120m
worker-m7lzt                                                                860m
scheduler-qq8rn                                                              35m

Two services lag behind the release of this morning. Both wait for the same
queue, which drains at about 40 jobs a second and should be empty before noon,
an hour ahead of the next release.
── style ──
aaaaaaaa..bbbbbbbb

bbbbbbbb........c..bbbbbbb.bbbb....c..bbbbbbbb.bbbb
aa..............c..aaaaa...........c..aaa.aa
b.bbbbbbb.......c..bbbb.bbbb.......c..bbbbbb.bbb.bb

bbb..........................................................................bbb
cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
ddddddddd...................................................................dddd
dddddddddddd................................................................dddd
ddddddddddddddd..............................................................ddd

ddd.dddddddd.ddd.dddddd.ddd.ddddddd.dd.dddd.dddddddd.dddd.dddd.ddd.ddd.dddd
dddddd.ddddd.dddddd.dd.ddddd.dd.dddd.d.dddddd.ddd.dddddd.dd.ddddd
dddddd.ddddd
── legend ──
.  default
a  fg=primary bold -- the title and the values
b  fg=secondary -- labels, sub lines and heads
c  fg=border -- the shapes, the hairlines and the rule
d  fg=primary -- content
```

The same in 40 columns, loading and loaded:

```wireframe 40x19 id=page-loading-40
Services  vale-api

▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄

▄▄▄▄▄▄▄▄
▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄

▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄                  ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄                      ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄                    ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄                       ▄▄▄▄▄▄

▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
```

```text
── chars ──
Services  vale-api

▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄

▄▄▄▄▄▄▄▄
▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄

▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄                  ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄                      ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄                    ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄                       ▄▄▄▄▄▄

▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
── style ──
aaaaaaaa..bbbbbbbb

cccccccc........d..cccccccc
ccccc...........d..ccccc
ccccccccccc.....d..ccccccccccc

cccccccc
ccccc
ccccccccccc

c.cccccccccccccc..................cccccc
c.cccccccccc......................cccccc
c.cccccccccccccccc................cccccc
c.cccccccccccc....................cccccc
c.ccccccccc.......................cccccc

cccccccccccccccccccccccccccccccccccccc
ccccccccccccccccccccccccccccccccccc
cccccccccccccccccccccc
── legend ──
.  default
a  fg=primary bold -- the title and the values
b  fg=secondary -- labels, sub lines and heads
c  fg=off.fill -- the shapes
d  fg=border -- the hairline between tiles
```

```wireframe 40x19 id=page-loaded-40
Services  vale-api

Services        │  Failure rate
24              │  0.42%
2 lagging       │  last hour

Response time
182 ms
budget 250 ms

Pod                                  CPU
────────────────────────────────────────
api-x2kqp                           120m
worker-m7lzt                        860m
scheduler-qq8rn                      35m

Two services lag behind the release of
this morning. Both wait for the same
queue.
```

```text
── chars ──
Services  vale-api

Services        │  Failure rate
24              │  0.42%
2 lagging       │  last hour

Response time
182 ms
budget 250 ms

Pod                                  CPU
────────────────────────────────────────
api-x2kqp                           120m
worker-m7lzt                        860m
scheduler-qq8rn                      35m

Two services lag behind the release of
this morning. Both wait for the same
queue.
── style ──
aaaaaaaa..bbbbbbbb

bbbbbbbb........c..bbbbbbb.bbbb
aa..............c..aaaaa
b.bbbbbbb.......c..bbbb.bbbb

bbbbbbbb.bbbb
aaa.aa
bbbbbb.bbb.bb

bbb..................................bbb
cccccccccccccccccccccccccccccccccccccccc
ddddddddd...........................dddd
dddddddddddd........................dddd
ddddddddddddddd......................ddd

ddd.dddddddd.ddd.dddddd.ddd.ddddddd.dd
dddd.dddddddd.dddd.dddd.ddd.ddd.dddd
dddddd
── legend ──
.  default
a  fg=primary bold -- the title and the values
b  fg=secondary -- labels, sub lines and heads
c  fg=border -- the shapes, the hairlines and the rule
d  fg=primary -- content
```

A person and a list, loading and loaded:

```wireframe 40x7 id=list-loading-40
▄▄▄▄▄▄  ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
██████  ▄▄▄▄▄▄▄▄▄▄

▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄                  ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄                      ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄                    ▄▄▄▄▄▄
```

```text
── chars ──
▄▄▄▄▄▄  ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
██████  ▄▄▄▄▄▄▄▄▄▄

▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄                  ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄                      ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄                    ▄▄▄▄▄▄
── style ──
aaaaaa..aaaaaaaaaaaaaaaa
aaaaaa..aaaaaaaaaa

a.aaaaaaaaaaaaaa..................aaaaaa
a.aaaaaaaaaa......................aaaaaa
a.aaaaaaaaaaaaaaaa................aaaaaa
a.aaaaaaaaaaaa....................aaaaaa
── legend ──
.  default
a  fg=off.fill -- the shapes
```

```wireframe 40x7 id=list-loaded-40
▐ AD ▌  Ada Diaz
        on call

● api                                3 d
● worker                             3 d
⚠ scheduler                       12 min
● web                               41 s
```

```text
── chars ──
▐ AD ▌  Ada Diaz
        on call

● api                                3 d
● worker                             3 d
⚠ scheduler                       12 min
● web                               41 s
── style ──
abbbba..ccc.cccc
........dd.dddd

e.fff................................d.d
e.ffffff.............................d.d
g.fffffffff.......................dd.ddd
e.fff...............................dd.d
── legend ──
.  default
a  fg=faint(secondary) -- the caps of the avatar
b  fg=primary bg=faint(secondary) bold -- the initials on their fill
c  fg=primary bold -- the title and the values
d  fg=secondary -- labels, sub lines and heads
e  fg=success -- the mark of a service that runs
f  fg=primary -- content
g  fg=warning -- the mark of a service in trouble
```

## States

### variants

Every shape in every look, one under the other with no gap. At time zero:

```wireframe 80x51 id=variants-80
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄  ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
██████  ▄▄▄▄▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                       ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                               ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                 ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                           ▄▄▄▄▄▄
▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
████████████████████████████████████████████████████████████████████████████████
████████████████████████████████████████████████████████████████████████████████
████████████████████████████████████████████████████████████████████████████████
████████████████████████████████████████████████████████████████████████████████
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄  ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
██████  ▄▄▄▄▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                       ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                               ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                 ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                           ▄▄▄▄▄▄
▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
████████████████████████████████████████████████████████████████████████████████
████████████████████████████████████████████████████████████████████████████████
████████████████████████████████████████████████████████████████████████████████
████████████████████████████████████████████████████████████████████████████████
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
╌╌╌╌╌╌  ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
        ╌╌╌╌╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                       ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                               ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                 ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                           ╌╌╌╌╌╌
╌╌╌╌╌╌╌╌        │  ╌╌╌╌╌╌╌╌        │  ╌╌╌╌╌╌╌╌
╌╌╌╌╌           │  ╌╌╌╌╌           │  ╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌     │  ╌╌╌╌╌╌╌╌╌╌╌     │  ╌╌╌╌╌╌╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
╎                                                                              ╎
╎                                                                              ╎
╎                                                                              ╎
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
```

```text
Callouts (80x51, 0-based):
1. r0-r2 c0-c79    Text -- three lines of 96, 88 and, the last, 56 parts in a hundred of the width
2. r3-r4 c0-c23    Avatar -- a tile of 6 cells, a name of 16 and a line of 10 under it
3. r5-r8 c0-c79    Rows -- a mark, a bar, and a value of 6 cells at the right edge
4. r9-r11 c0-c51   Card -- three tiles of 14 cells, with the hairlines of `Stats`
5. r12-r16 c0-c79  Block -- the whole width, five rows here
6. r17-r33         the same shapes, `pulse`
7. r34-r50         the same shapes, `wire`: dashes, and nothing moves
```

```text
── chars ──
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄  ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
██████  ▄▄▄▄▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                       ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                               ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                 ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                           ▄▄▄▄▄▄
▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
████████████████████████████████████████████████████████████████████████████████
████████████████████████████████████████████████████████████████████████████████
████████████████████████████████████████████████████████████████████████████████
████████████████████████████████████████████████████████████████████████████████
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄  ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
██████  ▄▄▄▄▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                       ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                               ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                 ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                           ▄▄▄▄▄▄
▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
████████████████████████████████████████████████████████████████████████████████
████████████████████████████████████████████████████████████████████████████████
████████████████████████████████████████████████████████████████████████████████
████████████████████████████████████████████████████████████████████████████████
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
╌╌╌╌╌╌  ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
        ╌╌╌╌╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                       ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                               ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                 ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                           ╌╌╌╌╌╌
╌╌╌╌╌╌╌╌        │  ╌╌╌╌╌╌╌╌        │  ╌╌╌╌╌╌╌╌
╌╌╌╌╌           │  ╌╌╌╌╌           │  ╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌     │  ╌╌╌╌╌╌╌╌╌╌╌     │  ╌╌╌╌╌╌╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
╎                                                                              ╎
╎                                                                              ╎
╎                                                                              ╎
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
── style ──
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaa..aaaaaaaaaaaaaaaa
aaaaaa..aaaaaaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.......................................aaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaa...............................................aaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.................................aaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaaaaaa...........................................aaaaaa
aaaaaaaa........b..aaaaaaaa........b..aaaaaaaa
aaaaa...........b..aaaaa...........b..aaaaa
aaaaaaaaaaa.....b..aaaaaaaaaaa.....b..aaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaa..aaaaaaaaaaaaaaaa
aaaaaa..aaaaaaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.......................................aaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaa...............................................aaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.................................aaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaaaaaa...........................................aaaaaa
aaaaaaaa........b..aaaaaaaa........b..aaaaaaaa
aaaaa...........b..aaaaa...........b..aaaaa
aaaaaaaaaaa.....b..aaaaaaaaaaa.....b..aaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
cccccccccccccccccccccccccccccccccccccccccccc
cccccc..cccccccccccccccc
........cccccccccc
c.ccccccccccccccccccccccccccccccccc.......................................cccccc
c.ccccccccccccccccccccccccc...............................................cccccc
c.ccccccccccccccccccccccccccccccccccccccc.................................cccccc
c.ccccccccccccccccccccccccccccc...........................................cccccc
cccccccc........b..cccccccc........b..cccccccc
ccccc...........b..ccccc...........b..ccccc
ccccccccccc.....b..ccccccccccc.....b..ccccccccccc
cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
c..............................................................................c
c..............................................................................c
c..............................................................................c
cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
── legend ──
.  default
a  fg=off.fill -- the shapes
b  fg=border -- the hairline between tiles
c  fg=border -- the dashes of `wire`
```

The first 17 rows at 960 ms:

```wireframe 80x17 id=variants-later-80
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄  ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
██████  ▄▄▄▄▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                       ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                               ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                 ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                           ▄▄▄▄▄▄
▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
████████████████████████████████████████████████████████████████████████████████
████████████████████████████████████████████████████████████████████████████████
████████████████████████████████████████████████████████████████████████████████
████████████████████████████████████████████████████████████████████████████████
```

```text
── chars ──
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄  ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
██████  ▄▄▄▄▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                       ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                               ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                 ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                           ▄▄▄▄▄▄
▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
████████████████████████████████████████████████████████████████████████████████
████████████████████████████████████████████████████████████████████████████████
████████████████████████████████████████████████████████████████████████████████
████████████████████████████████████████████████████████████████████████████████
── style ──
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaabbbbbbbbaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaabbbbbbbbaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaabbbbbbbbaa
aaaaaa..aaaaaaaaaaaaaaaa
aaaaaa..aaaaaaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaab.......................................aaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaa...............................................aaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaabbbbbbb.................................aaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaaaaaa...........................................aaaaaa
aaaaaaaa........c..aaaaaaaa........c..bbbbaaaa
aaaaa...........c..aaaaa...........c..bbbba
aaaaaaaaaaa.....c..aaaaaaaaaaa.....c..bbbbaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaabbbbbbbbaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaabbbbbbbbaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaabbbbbbbbaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaabbbbbbbbaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaabbbbbbbbaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
── legend ──
.  default
a  fg=off.fill -- the shapes
b  fg=border -- the band
c  fg=border -- the hairline between tiles
```

In 40 columns the third tile goes under the first:

```wireframe 40x63 id=variants-40
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄  ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
██████  ▄▄▄▄▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄                  ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄                      ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄                    ▄▄▄▄▄▄
▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄

▄▄▄▄▄▄▄▄
▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
████████████████████████████████████████
████████████████████████████████████████
████████████████████████████████████████
████████████████████████████████████████
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄  ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
██████  ▄▄▄▄▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄                  ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄                      ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄                    ▄▄▄▄▄▄
▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄

▄▄▄▄▄▄▄▄
▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
████████████████████████████████████████
████████████████████████████████████████
████████████████████████████████████████
████████████████████████████████████████
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
╌╌╌╌╌╌  ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
        ╌╌╌╌╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌                  ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌                      ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌                    ╌╌╌╌╌╌
╌╌╌╌╌╌╌╌        │  ╌╌╌╌╌╌╌╌
╌╌╌╌╌           │  ╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌     │  ╌╌╌╌╌╌╌╌╌╌╌

╌╌╌╌╌╌╌╌
╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
╎                                      ╎
╎                                      ╎
╎                                      ╎
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
```

```text
── chars ──
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄  ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
██████  ▄▄▄▄▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄                  ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄                      ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄                    ▄▄▄▄▄▄
▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄

▄▄▄▄▄▄▄▄
▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
████████████████████████████████████████
████████████████████████████████████████
████████████████████████████████████████
████████████████████████████████████████
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄  ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
██████  ▄▄▄▄▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄                  ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄                      ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄                    ▄▄▄▄▄▄
▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄

▄▄▄▄▄▄▄▄
▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
████████████████████████████████████████
████████████████████████████████████████
████████████████████████████████████████
████████████████████████████████████████
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
╌╌╌╌╌╌  ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
        ╌╌╌╌╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌                  ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌                      ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌                    ╌╌╌╌╌╌
╌╌╌╌╌╌╌╌        │  ╌╌╌╌╌╌╌╌
╌╌╌╌╌           │  ╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌     │  ╌╌╌╌╌╌╌╌╌╌╌

╌╌╌╌╌╌╌╌
╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
╎                                      ╎
╎                                      ╎
╎                                      ╎
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌
── style ──
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaa
aaaaaa..aaaaaaaaaaaaaaaa
aaaaaa..aaaaaaaaaa
a.aaaaaaaaaaaaaa..................aaaaaa
a.aaaaaaaaaa......................aaaaaa
a.aaaaaaaaaaaaaaaa................aaaaaa
a.aaaaaaaaaaaa....................aaaaaa
aaaaaaaa........b..aaaaaaaa
aaaaa...........b..aaaaa
aaaaaaaaaaa.....b..aaaaaaaaaaa

aaaaaaaa
aaaaa
aaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaa
aaaaaa..aaaaaaaaaaaaaaaa
aaaaaa..aaaaaaaaaa
a.aaaaaaaaaaaaaa..................aaaaaa
a.aaaaaaaaaa......................aaaaaa
a.aaaaaaaaaaaaaaaa................aaaaaa
a.aaaaaaaaaaaa....................aaaaaa
aaaaaaaa........b..aaaaaaaa
aaaaa...........b..aaaaa
aaaaaaaaaaa.....b..aaaaaaaaaaa

aaaaaaaa
aaaaa
aaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
cccccccccccccccccccccccccccccccccccccc
ccccccccccccccccccccccccccccccccccc
cccccccccccccccccccccc
cccccc..cccccccccccccccc
........cccccccccc
c.cccccccccccccc..................cccccc
c.cccccccccc......................cccccc
c.cccccccccccccccc................cccccc
c.cccccccccccc....................cccccc
cccccccc........b..cccccccc
ccccc...........b..ccccc
ccccccccccc.....b..ccccccccccc

cccccccc
ccccc
ccccccccccc
cccccccccccccccccccccccccccccccccccccccc
c......................................c
c......................................c
c......................................c
cccccccccccccccccccccccccccccccccccccccc
── legend ──
.  default
a  fg=off.fill -- the shapes
b  fg=border -- the hairline between tiles
c  fg=border -- the dashes of `wire`
```

In ASCII the blocks are `.` with `:` and `#` in the band, dashes are `-`, and a dashed frame has `:` sides and `+` corners. At 960 ms, when `pulse` is still in its first second:

```wireframe 40x63 id=variants-ascii-40
...............::####::...............
...............::####::............
...............::####:
......  .......::####::.
......  .......::#
. .............:                  ......
. ..........                      ......
. .............::#                ......
. ............                    ......
........        |  ##::....
.....           |  ##::.
...........     |  ##::.......

........
.....
...........
...............::####::.................
...............::####::.................
...............::####::.................
...............::####::.................
...............::####::.................
......................................
...................................
......................
......  ................
......  ..........
. ..............                  ......
. ..........                      ......
. ................                ......
. ............                    ......
........        |  ........
.....           |  .....
...........     |  ...........

........
.....
...........
........................................
........................................
........................................
........................................
........................................
--------------------------------------
-----------------------------------
----------------------
------  ----------------
        ----------
- --------------                  ------
- ----------                      ------
- ----------------                ------
- ------------                    ------
--------        |  --------
-----           |  -----
-----------     |  -----------

--------
-----
-----------
+--------------------------------------+
:                                      :
:                                      :
:                                      :
+--------------------------------------+
```

```text
── chars ──
...............::####::...............
...............::####::............
...............::####:
......  .......::####::.
......  .......::#
. .............:                  ......
. ..........                      ......
. .............::#                ......
. ............                    ......
........        |  ##::....
.....           |  ##::.
...........     |  ##::.......

........
.....
...........
...............::####::.................
...............::####::.................
...............::####::.................
...............::####::.................
...............::####::.................
......................................
...................................
......................
......  ................
......  ..........
. ..............                  ......
. ..........                      ......
. ................                ......
. ............                    ......
........        |  ........
.....           |  .....
...........     |  ...........

........
.....
...........
........................................
........................................
........................................
........................................
........................................
--------------------------------------
-----------------------------------
----------------------
------  ----------------
        ----------
- --------------                  ------
- ----------                      ------
- ----------------                ------
- ------------                    ------
--------        |  --------
-----           |  -----
-----------     |  -----------

--------
-----
-----------
+--------------------------------------+
:                                      :
:                                      :
:                                      :
+--------------------------------------+
── style ──
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaa
aaaaaa..aaaaaaaaaaaaaaaa
aaaaaa..aaaaaaaaaa
a.aaaaaaaaaaaaaa..................aaaaaa
a.aaaaaaaaaa......................aaaaaa
a.aaaaaaaaaaaaaaaa................aaaaaa
a.aaaaaaaaaaaa....................aaaaaa
aaaaaaaa........a..aaaaaaaa
aaaaa...........a..aaaaa
aaaaaaaaaaa.....a..aaaaaaaaaaa

aaaaaaaa
aaaaa
aaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaa
aaaaaa..aaaaaaaaaaaaaaaa
aaaaaa..aaaaaaaaaa
a.aaaaaaaaaaaaaa..................aaaaaa
a.aaaaaaaaaa......................aaaaaa
a.aaaaaaaaaaaaaaaa................aaaaaa
a.aaaaaaaaaaaa....................aaaaaa
aaaaaaaa........a..aaaaaaaa
aaaaa...........a..aaaaa
aaaaaaaaaaa.....a..aaaaaaaaaaa

aaaaaaaa
aaaaa
aaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaa
aaaaaa..aaaaaaaaaaaaaaaa
........aaaaaaaaaa
a.aaaaaaaaaaaaaa..................aaaaaa
a.aaaaaaaaaa......................aaaaaa
a.aaaaaaaaaaaaaaaa................aaaaaa
a.aaaaaaaaaaaa....................aaaaaa
aaaaaaaa........a..aaaaaaaa
aaaaa...........a..aaaaa
aaaaaaaaaaa.....a..aaaaaaaaaaa

aaaaaaaa
aaaaa
aaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
a......................................a
a......................................a
a......................................a
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
── legend ──
.  default
a  fg=border -- the shapes, and the hairline between tiles
```

### options

A block with a tone and bounds, one line, six lines, eight tiles, six rows, and the default.

```wireframe 80x28 id=options-80
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
████████████████████████
████████████████████████
████████████████████████
████████████████████████
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄           │  ▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄

▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄           │  ▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                       ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                               ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                 ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                           ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                                   ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                       ╌╌╌╌╌╌
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
```

```text
── chars ──
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
████████████████████████
████████████████████████
████████████████████████
████████████████████████
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄           │  ▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄

▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄           │  ▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                       ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                               ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                 ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                           ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                                   ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                       ╌╌╌╌╌╌
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
── style ──
aaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaa
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
bbbbbbbb........c..bbbbbbbb........c..bbbbbbbb........c..bbbbbbbb
bbbbb...........c..bbbbb...........c..bbbbb...........c..bbbbb
bbbbbbbbbbb.....c..bbbbbbbbbbb.....c..bbbbbbbbbbb.....c..bbbbbbbbbbb

bbbbbbbb........c..bbbbbbbb........c..bbbbbbbb........c..bbbbbbbb
bbbbb...........c..bbbbb...........c..bbbbb...........c..bbbbb
bbbbbbbbbbb.....c..bbbbbbbbbbb.....c..bbbbbbbbbbb.....c..bbbbbbbbbbb
d.ddddddddddddddddddddddddddddddddd.......................................dddddd
d.ddddddddddddddddddddddddd...............................................dddddd
d.ddddddddddddddddddddddddddddddddddddddd.................................dddddd
d.ddddddddddddddddddddddddddddd...........................................dddddd
d.ddddddddddddddddddddd...................................................dddddd
d.ddddddddddddddddddddddddddddddddd.......................................dddddd
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
── legend ──
.  default
a  fg=faint(accent) -- the shapes, tone accent
b  fg=off.fill -- the shapes
c  fg=border -- the hairline between tiles
d  fg=info -- the dashes, tone info
```

```wireframe 40x36 id=options-40
▄▄▄▄▄▄▄▄▄▄▄▄
████████████
████████████
████████████
████████████
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄

▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄

▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄

▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌                  ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌                      ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌                    ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌                       ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌                  ╌╌╌╌╌╌
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
```

```text
── chars ──
▄▄▄▄▄▄▄▄▄▄▄▄
████████████
████████████
████████████
████████████
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄

▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄

▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄

▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌                  ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌                      ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌                    ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌                       ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌                  ╌╌╌╌╌╌
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
── style ──
aaaaaaaaaaaa
aaaaaaaaaaaa
aaaaaaaaaaaa
aaaaaaaaaaaa
aaaaaaaaaaaa
bbbbbbbbbbbbbbbbbbbbbb
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
bbbbbbbbbbbbbbbbbbbbbb
bbbbbbbb........c..bbbbbbbb
bbbbb...........c..bbbbb
bbbbbbbbbbb.....c..bbbbbbbbbbb

bbbbbbbb........c..bbbbbbbb
bbbbb...........c..bbbbb
bbbbbbbbbbb.....c..bbbbbbbbbbb

bbbbbbbb........c..bbbbbbbb
bbbbb...........c..bbbbb
bbbbbbbbbbb.....c..bbbbbbbbbbb

bbbbbbbb........c..bbbbbbbb
bbbbb...........c..bbbbb
bbbbbbbbbbb.....c..bbbbbbbbbbb
d.dddddddddddddd..................dddddd
d.dddddddddd......................dddddd
d.dddddddddddddddd................dddddd
d.dddddddddddd....................dddddd
d.ddddddddd.......................dddddd
d.dddddddddddddd..................dddddd
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
bbbbbbbbbbbbbbbbbbbbbb
── legend ──
.  default
a  fg=faint(accent) -- the shapes, tone accent
b  fg=off.fill -- the shapes
c  fg=border -- the hairline between tiles
d  fg=info -- the dashes, tone info
```

### preview

```wireframe 80x17 id=preview-80
▄▄▄▄▄▄  ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
██████  ▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                       ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                               ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                 ▄▄▄▄▄▄
╌╌╌╌╌╌╌╌        │  ╌╌╌╌╌╌╌╌        │  ╌╌╌╌╌╌╌╌
╌╌╌╌╌           │  ╌╌╌╌╌           │  ╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌     │  ╌╌╌╌╌╌╌╌╌╌╌     │  ╌╌╌╌╌╌╌╌╌╌╌
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
████████████████████████████████████████████████████████████████████████████████
████████████████████████████████████████████████████████████████████████████████
```

```text
── chars ──
▄▄▄▄▄▄  ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
██████  ▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                       ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                               ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                                 ▄▄▄▄▄▄
╌╌╌╌╌╌╌╌        │  ╌╌╌╌╌╌╌╌        │  ╌╌╌╌╌╌╌╌
╌╌╌╌╌           │  ╌╌╌╌╌           │  ╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌     │  ╌╌╌╌╌╌╌╌╌╌╌     │  ╌╌╌╌╌╌╌╌╌╌╌
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
████████████████████████████████████████████████████████████████████████████████
████████████████████████████████████████████████████████████████████████████████
── style ──
aaaaaa..aaaaaaaaaaaaaaaa
aaaaaa..aaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaa........b..aaaaaaaa........b..aaaaaaaa
aaaaa...........b..aaaaa...........b..aaaaa
aaaaaaaaaaa.....b..aaaaaaaaaaa.....b..aaaaaaaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.......................................aaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaa...............................................aaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.................................aaaaaa
cccccccc........b..cccccccc........b..cccccccc
ccccc...........b..ccccc...........b..ccccc
ccccccccccc.....b..ccccccccccc.....b..ccccccccccc
dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd
dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd
dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd
── legend ──
.  default
a  fg=off.fill -- the shapes
b  fg=border -- the hairline between tiles
c  fg=border -- the dashes of `wire`
d  fg=faint(accent) -- the shapes, tone accent
```

```wireframe 40x25 id=preview-40
▄▄▄▄▄▄  ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
██████  ▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄

▄▄▄▄▄▄▄▄
▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄                  ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄                      ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                ▄▄▄▄▄▄
╌╌╌╌╌╌╌╌        │  ╌╌╌╌╌╌╌╌
╌╌╌╌╌           │  ╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌     │  ╌╌╌╌╌╌╌╌╌╌╌

╌╌╌╌╌╌╌╌
╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
████████████████████████████████████████
████████████████████████████████████████
```

```text
── chars ──
▄▄▄▄▄▄  ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
██████  ▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄        │  ▄▄▄▄▄▄▄▄
▄▄▄▄▄           │  ▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄     │  ▄▄▄▄▄▄▄▄▄▄▄

▄▄▄▄▄▄▄▄
▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄                  ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄                      ▄▄▄▄▄▄
▄ ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄                ▄▄▄▄▄▄
╌╌╌╌╌╌╌╌        │  ╌╌╌╌╌╌╌╌
╌╌╌╌╌           │  ╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌     │  ╌╌╌╌╌╌╌╌╌╌╌

╌╌╌╌╌╌╌╌
╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
████████████████████████████████████████
████████████████████████████████████████
── style ──
aaaaaa..aaaaaaaaaaaaaaaa
aaaaaa..aaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaa
aaaaaaaa........b..aaaaaaaa
aaaaa...........b..aaaaa
aaaaaaaaaaa.....b..aaaaaaaaaaa

aaaaaaaa
aaaaa
aaaaaaaaaaa
a.aaaaaaaaaaaaaa..................aaaaaa
a.aaaaaaaaaa......................aaaaaa
a.aaaaaaaaaaaaaaaa................aaaaaa
cccccccc........b..cccccccc
ccccc...........b..ccccc
ccccccccccc.....b..ccccccccccc

cccccccc
ccccc
ccccccccccc
dddddddddddddddddddddddddddddddddddddddd
dddddddddddddddddddddddddddddddddddddddd
dddddddddddddddddddddddddddddddddddddddd
── legend ──
.  default
a  fg=off.fill -- the shapes
b  fg=border -- the hairline between tiles
c  fg=border -- the dashes of `wire`
d  fg=faint(accent) -- the shapes, tone accent
```

### Without colour

The blocks are shades, so the band shows by its glyphs; every block is dim. A `tone` is lost. With 16 colours the drawing is the same, in `border` or the tone. At 960 ms:

```wireframe 40x7 id=mono-40
░░░░░░░░░░░░░░░▒▒▓▓▓▓▒▒░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░▒▒▓▓▓▓▒▒░░░░░░░░░░░░
░░░░░░░░░░░░░░░▒▒▓▓▓▓▒

░ ░░░░░░░░░░░░░▒                  ░░░░░░
░ ░░░░░░░░░░                      ░░░░░░
░ ░░░░░░░░░░░░░▒▒▓                ░░░░░░
```

```text
── chars ──
░░░░░░░░░░░░░░░▒▒▓▓▓▓▒▒░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░▒▒▓▓▓▓▒▒░░░░░░░░░░░░
░░░░░░░░░░░░░░░▒▒▓▓▓▓▒

░ ░░░░░░░░░░░░░▒                  ░░░░░░
░ ░░░░░░░░░░                      ░░░░░░
░ ░░░░░░░░░░░░░▒▒▓                ░░░░░░
── style ──
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaa

a.aaaaaaaaaaaaaa..................aaaaaa
a.aaaaaaaaaa......................aaaaaa
a.aaaaaaaaaaaaaaaa................aaaaaa
── legend ──
.  default
a  dim -- every block
```

### Still

With motion off, `shimmer` and `pulse` draw the plain blocks, with no step: the drawing of time zero.

### Too narrow

In 14 columns a tile stands alone on its row, and a `rows` bar still has its value:

```wireframe 14x7 id=narrow-14
▄ ▄     ▄▄▄▄▄▄
▄ ▄     ▄▄▄▄▄▄
▄ ▄▄    ▄▄▄▄▄▄

▄▄▄▄▄▄▄▄
▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄
```

```text
── chars ──
▄ ▄     ▄▄▄▄▄▄
▄ ▄     ▄▄▄▄▄▄
▄ ▄▄    ▄▄▄▄▄▄

▄▄▄▄▄▄▄▄
▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄
── style ──
a.a.....aaaaaa
a.a.....aaaaaa
a.aa....aaaaaa

aaaaaaaa
aaaaa
aaaaaaaaaaa
── legend ──
.  default
a  fg=off.fill -- the shapes
```

- `rows` under 12 columns loses the value, and its bar takes its share of the width less 2.
- `avatar` under 14 columns loses the tile, and the two bars start at column 0.
- A bar or a tile wider than the place is cut at the edge.
- With too few rows the shape is cut from the bottom.

## Key table

| Key     | Precondition | Effect                          | Consumed |
| ------- | ------------ | ------------------------------- | -------- |
| any key | always       | none: a skeleton takes no focus | no       |

Focus never lands in content that is loading. When the content takes the skeleton's place, focus stays where it was.

## Mouse table

| Event | Region   | Precondition | Effect                              | Consumed |
| ----- | -------- | ------------ | ----------------------------------- | -------- |
| any   | Skeleton | always       | none: it goes to the view behind it | no       |

## State model

| State                                              | Owner       | Type                 | Reset or clamp rule                                                                   |
| -------------------------------------------------- | ----------- | -------------------- | ------------------------------------------------------------------------------------- |
| `shape`, `variant`, `lines`, `rows`, `tiles`, tone | program     | props                | counts clamp to their range; an unknown shape is `text`, an unknown variant `shimmer` |
| now                                                | environment | milliseconds         | the shared clock; zero at the first frame                                             |
| motion off                                         | environment | `Bool`               | `TESSERA_REDUCE_MOTION`, unless the program sets it; then the blocks are plain        |
| band, pulse                                        | derived     | a column, a step     | worked out at each draw; never stored                                                 |
| tick requirement                                   | derived     | an interval, or none | 80 ms, 1000 ms, or none for `wire`, out of view, still, and a described surface       |

## Described form

`shape`, `variant`, the count that belongs to the shape, the tone, and `min` and `max`, once. The terminal draws and moves the blocks, so no frame is sent and the program asks for no ticks. The content that replaces it is a new node in the same place.

## Accessibility

One element named "Loading", or the name the program sets ("Loading stats"), marked busy. The blocks are never read out. The content's own announcement, not the skeleton's going, says that it has arrived. The element is specified and not yet built.

## Sizing

| Proposal                                             | Result  | Rule                                                       |
| ---------------------------------------------------- | ------- | ---------------------------------------------------------- |
| 80 x nil, `text`                                     | 80x3    | it fills the width, whatever its longest bar               |
| 80 x nil, `rows`                                     | 80x4    | the values stand at the right edge                         |
| 80 x nil, `card`, 8 tiles                            | 80x7    | four tiles on a row                                        |
| 40 x nil, `card`, 3 tiles                            | 40x7    | two tiles on a row                                         |
| 80 x nil, `avatar`                                   | 80x2    | it fills the width as `text` does; its bars stay 16 and 10 |
| 80 x nil, `block`                                    | 80x4    | four rows unless bounded                                   |
| 80 x nil, `block`, at most 30% wide, at least 5 rows | 24x5    | `min` and `max` as every kind reads them                   |
| nil x nil, `text`, `avatar`, `rows`, `block`         | 24 wide | a skeleton with no width to fill                           |
| nil x nil, `card`, 3 tiles                           | 52x3    | every tile on one row, with 5 cells between two            |

No frame changes the size.

## Colour

| Part                  | Role                                  | 16 colours            | `NO_COLOR`                |
| --------------------- | ------------------------------------- | --------------------- | ------------------------- |
| blocks                | `off.fill`, or `faint(R)` with a tone | `border`, or the tone | dim; the shade is a glyph |
| band, and `pulse` lit | `border`, or `soft(R)` with a tone    | `border`, or the tone | dim; the shade is a glyph |
| dashes of `wire`      | `border`, or the tone's               | the same              | dim                       |
| hairlines             | `border`                              | the same              | dim                       |

## Degradation

- **ASCII.** Drawn above.
- **16 colours.** The blocks are shades, so the band is told by its glyphs and needs no second colour.
- **Terminal under load.** Missed frames are skipped. A program on a slow connection chooses `pulse` or `wire`.
