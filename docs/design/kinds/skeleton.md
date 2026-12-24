---
kind: view
status: wireframed
wire: skeleton
swift: Skeleton
page: Motion
group: motion
milestone: 4
cells: fallback
described: true
props:
- lines
- rows
- shape
- tiles
- variant
---

# Skeleton

The shape of content that is still on its way, so the page stands as it will stand when the content is there.

TSP reference: `elements/motion.md#skeleton`.

A skeleton is the loading state of a view ([the four states](../guide.md#the-four-states)). It takes the view's place and its height. For work that has a name, a [`Spinner`](spinner.md) or a [`Shimmer`](shimmer.md) says more; a list inside a [`Picker`](picker.md) has a loading state of its own.

## Anatomy

A shape is made of blocks filled with a shade in `border`, or in the role of `tone`. Blocks hold no text.

| `shape`          | Stands for                       | Blocks                                                                                                                                              | Rows                                                                        |
| ---------------- | -------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------- |
| `text` (default) | a paragraph                      | a bar on each line: 96, 88, 100, 92 and 84 parts in a hundred of the width, then again from the first; the last line 56                             | `lines`, 1 to 24, 3 unless set                                              |
| `avatar`         | a person and a line about them   | a tile of 6 cells, 2 blanks, a bar of 16; under the bar one of 10                                                                                   | 2                                                                           |
| `rows`           | a list or a table                | a mark of 1 cell, a blank, a bar, and a value of 6 cells at the right edge; the bar is 48, 36, 56, 42 or 30 parts in a hundred of the width less 10 | `rows`, 1 to 50, 4 unless set                                               |
| `card`           | the tiles of [`Stats`](stats.md) | in each tile of 14 cells, a bar of 8, one of 5 and one of 11, with the hairlines and the wrapping of `Stats`                                        | 3 for each row of tiles, a blank row between; `tiles`, 1 to 8, 3 unless set |
| `block`          | a chart, an image, an editor     | the whole rectangle                                                                                                                                 | 4, or what `min` and `max` give                                             |

- **Widths** are rounded down and are never under one cell. They follow from the line's place in the shape, so they are the same on every frame and every draw, and two skeletons of one shape and width look alike.
- **Counts** outside their range go to the nearest end of it.
- **An unknown `shape`** is `text`, and an unknown `variant` is `shimmer`.

| `variant`           | Drawn                                                         | Moves                 |
| ------------------- | ------------------------------------------------------------- | --------------------- |
| `shimmer` (default) | `░`, and in the band `▒▒▓▓▓▓▒▒`                               | the band, every 80 ms |
| `pulse`             | all `░` for one second, all `▒` for the next                  | every second          |
| `wire`              | `╌` for every bar; a `block` is a dashed frame of `╌` and `╎` | never                 |

`pulse` suits a page with many skeletons, and `wire` a view that waits for the person and not for data ("Choose a service").

## Frames

`shimmer` is the band of [`Shimmer`](shimmer.md#frames) with `W` the width the skeleton is laid out at, not that of its longest bar: `k = floor(now / 80) mod 25`, and its first column is `floor(k * (W + 8) / 25) - 8`. Every block shows the part of the band that is over it, so one light crosses the whole shape, and skeletons of one width and left edge light up together, whatever their shapes. Hairlines are not lit. Six of the 25 frames of three lines in 24 columns, in order:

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

`pulse` has two frames, and `floor(now / 1000) mod 2` picks one:

```text
    0 ms   ░░░░░░░░░░░░░░░░░░░░░░░
           ░░░░░░░░░░░░░░░░░░░░░
           ░░░░░░░░░░░░░

 1000 ms   ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒
           ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒
           ▒▒▒▒▒▒▒▒▒▒▒▒▒
```

- **At time zero** both are plain `░`, which is also the still form, so snapshots and still pictures show the plain blocks.
- **In step.** Skeletons of one width have their band in the same columns; skeletons of different widths start and end the pass together, as do shimmering texts. All `pulse` skeletons change in the same frame.
- **What changes.** With `shimmer`, on each row as many cells as [a shimmering text](shimmer.md#frames) of that width: at most 12 in 80 columns. With `pulse`, every cell of every block, once a second.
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
Services  acme-api

░░░░░░░░        │  ░░░░░░░░        │  ░░░░░░░░
░░░░░           │  ░░░░░           │  ░░░░░
░░░░░░░░░░░     │  ░░░░░░░░░░░     │  ░░░░░░░░░░░

░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                       ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░                                               ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                 ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                           ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░                                                   ░░░░░░

░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
```

```text
── chars ──
Services  acme-api

░░░░░░░░        │  ░░░░░░░░        │  ░░░░░░░░
░░░░░           │  ░░░░░           │  ░░░░░
░░░░░░░░░░░     │  ░░░░░░░░░░░     │  ░░░░░░░░░░░

░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                       ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░                                               ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                 ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                           ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░                                                   ░░░░░░

░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
── style ──
aaaaaaaa..bbbbbbbb

cccccccc........c..cccccccc........c..cccccccc
ccccc...........c..ccccc...........c..ccccc
ccccccccccc.....c..ccccccccccc.....c..ccccccccccc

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
c  fg=border -- the shapes, the hairlines and the rule
```

The same page, loaded. Every part starts on the row it started on:

```wireframe 80x15 id=page-loaded-80
Services  acme-api

Services        │  Failure rate    │  Response time
24              │  0.42%           │  182 ms
2 lagging       │  last hour       │  target 250 ms

Pod                                                                          CPU
────────────────────────────────────────────────────────────────────────────────
api-x2kqp                                                                   120m
worker-m7lzt                                                                860m
scheduler-qq8rn                                                              35m

Two services lag behind the release of this morning. Both wait for the same
queue, which drains at about 40 jobs a second and should be empty
before noon.
```

```text
── chars ──
Services  acme-api

Services        │  Failure rate    │  Response time
24              │  0.42%           │  182 ms
2 lagging       │  last hour       │  target 250 ms

Pod                                                                          CPU
────────────────────────────────────────────────────────────────────────────────
api-x2kqp                                                                   120m
worker-m7lzt                                                                860m
scheduler-qq8rn                                                              35m

Two services lag behind the release of this morning. Both wait for the same
queue, which drains at about 40 jobs a second and should be empty
before noon.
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
Services  acme-api

░░░░░░░░        │  ░░░░░░░░
░░░░░           │  ░░░░░
░░░░░░░░░░░     │  ░░░░░░░░░░░

░░░░░░░░
░░░░░
░░░░░░░░░░░

░ ░░░░░░░░░░░░░░                  ░░░░░░
░ ░░░░░░░░░░                      ░░░░░░
░ ░░░░░░░░░░░░░░░░                ░░░░░░
░ ░░░░░░░░░░░░                    ░░░░░░
░ ░░░░░░░░░                       ░░░░░░

░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░
```

```text
── chars ──
Services  acme-api

░░░░░░░░        │  ░░░░░░░░
░░░░░           │  ░░░░░
░░░░░░░░░░░     │  ░░░░░░░░░░░

░░░░░░░░
░░░░░
░░░░░░░░░░░

░ ░░░░░░░░░░░░░░                  ░░░░░░
░ ░░░░░░░░░░                      ░░░░░░
░ ░░░░░░░░░░░░░░░░                ░░░░░░
░ ░░░░░░░░░░░░                    ░░░░░░
░ ░░░░░░░░░                       ░░░░░░

░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░
── style ──
aaaaaaaa..bbbbbbbb

cccccccc........c..cccccccc
ccccc...........c..ccccc
ccccccccccc.....c..ccccccccccc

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
c  fg=border -- the shapes, the hairlines and the rule
```

```wireframe 40x19 id=page-loaded-40
Services  acme-api

Services        │  Failure rate
24              │  0.42%
2 lagging       │  last hour

Response time
182 ms
target 250 ms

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
Services  acme-api

Services        │  Failure rate
24              │  0.42%
2 lagging       │  last hour

Response time
182 ms
target 250 ms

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
░░░░░░  ░░░░░░░░░░░░░░░░
        ░░░░░░░░░░

░ ░░░░░░░░░░░░░░                  ░░░░░░
░ ░░░░░░░░░░                      ░░░░░░
░ ░░░░░░░░░░░░░░░░                ░░░░░░
░ ░░░░░░░░░░░░                    ░░░░░░
```

```text
── chars ──
░░░░░░  ░░░░░░░░░░░░░░░░
        ░░░░░░░░░░

░ ░░░░░░░░░░░░░░                  ░░░░░░
░ ░░░░░░░░░░                      ░░░░░░
░ ░░░░░░░░░░░░░░░░                ░░░░░░
░ ░░░░░░░░░░░░                    ░░░░░░
── style ──
aaaaaa..aaaaaaaaaaaaaaaa
........aaaaaaaaaa

a.aaaaaaaaaaaaaa..................aaaaaa
a.aaaaaaaaaa......................aaaaaa
a.aaaaaaaaaaaaaaaa................aaaaaa
a.aaaaaaaaaaaa....................aaaaaa
── legend ──
.  default
a  fg=border -- the shapes, the hairlines and the rule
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
a.bb.a..ccc.cccc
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
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░  ░░░░░░░░░░░░░░░░
        ░░░░░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                       ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░                                               ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                 ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                           ░░░░░░
░░░░░░░░        │  ░░░░░░░░        │  ░░░░░░░░
░░░░░           │  ░░░░░           │  ░░░░░
░░░░░░░░░░░     │  ░░░░░░░░░░░     │  ░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░  ░░░░░░░░░░░░░░░░
        ░░░░░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                       ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░                                               ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                 ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                           ░░░░░░
░░░░░░░░        │  ░░░░░░░░        │  ░░░░░░░░
░░░░░           │  ░░░░░           │  ░░░░░
░░░░░░░░░░░     │  ░░░░░░░░░░░     │  ░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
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
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░  ░░░░░░░░░░░░░░░░
        ░░░░░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                       ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░                                               ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                 ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                           ░░░░░░
░░░░░░░░        │  ░░░░░░░░        │  ░░░░░░░░
░░░░░           │  ░░░░░           │  ░░░░░
░░░░░░░░░░░     │  ░░░░░░░░░░░     │  ░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░  ░░░░░░░░░░░░░░░░
        ░░░░░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                       ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░                                               ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                 ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                           ░░░░░░
░░░░░░░░        │  ░░░░░░░░        │  ░░░░░░░░
░░░░░           │  ░░░░░           │  ░░░░░
░░░░░░░░░░░     │  ░░░░░░░░░░░     │  ░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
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
........aaaaaaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.......................................aaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaa...............................................aaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.................................aaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaaaaaa...........................................aaaaaa
aaaaaaaa........a..aaaaaaaa........a..aaaaaaaa
aaaaa...........a..aaaaa...........a..aaaaa
aaaaaaaaaaa.....a..aaaaaaaaaaa.....a..aaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaa..aaaaaaaaaaaaaaaa
........aaaaaaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.......................................aaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaa...............................................aaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.................................aaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaaaaaa...........................................aaaaaa
aaaaaaaa........a..aaaaaaaa........a..aaaaaaaa
aaaaa...........a..aaaaa...........a..aaaaa
aaaaaaaaaaa.....a..aaaaaaaaaaa.....a..aaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaa..aaaaaaaaaaaaaaaa
........aaaaaaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.......................................aaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaa...............................................aaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.................................aaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaaaaaa...........................................aaaaaa
aaaaaaaa........a..aaaaaaaa........a..aaaaaaaa
aaaaa...........a..aaaaa...........a..aaaaa
aaaaaaaaaaa.....a..aaaaaaaaaaa.....a..aaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
a..............................................................................a
a..............................................................................a
a..............................................................................a
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
── legend ──
.  default
a  fg=border -- the shapes, and the hairline between tiles
```

The first 17 rows at 960 ms:

```wireframe 80x17 id=variants-later-80
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒▒▓▓▓▓▒▒░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒▒▓▓▓▓▒▒░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒▒▓▓▓▓▒▒░░
░░░░░░  ░░░░░░░░░░░░░░░░
        ░░░░░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒                                       ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░                                               ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒▒▓▓▓▓▒                                 ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                           ░░░░░░
░░░░░░░░        │  ░░░░░░░░        │  ▓▓▒▒░░░░
░░░░░           │  ░░░░░           │  ▓▓▒▒░
░░░░░░░░░░░     │  ░░░░░░░░░░░     │  ▓▓▒▒░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒▒▓▓▓▓▒▒░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒▒▓▓▓▓▒▒░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒▒▓▓▓▓▒▒░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒▒▓▓▓▓▒▒░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒▒▓▓▓▓▒▒░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
```

```text
── chars ──
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒▒▓▓▓▓▒▒░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒▒▓▓▓▓▒▒░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒▒▓▓▓▓▒▒░░
░░░░░░  ░░░░░░░░░░░░░░░░
        ░░░░░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒                                       ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░                                               ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒▒▓▓▓▓▒                                 ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                           ░░░░░░
░░░░░░░░        │  ░░░░░░░░        │  ▓▓▒▒░░░░
░░░░░           │  ░░░░░           │  ▓▓▒▒░
░░░░░░░░░░░     │  ░░░░░░░░░░░     │  ▓▓▒▒░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒▒▓▓▓▓▒▒░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒▒▓▓▓▓▒▒░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒▒▓▓▓▓▒▒░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒▒▓▓▓▓▒▒░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░▒▒▓▓▓▓▒▒░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
── style ──
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaa..aaaaaaaaaaaaaaaa
........aaaaaaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.......................................aaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaa...............................................aaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.................................aaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaaaaaa...........................................aaaaaa
aaaaaaaa........a..aaaaaaaa........a..aaaaaaaa
aaaaa...........a..aaaaa...........a..aaaaa
aaaaaaaaaaa.....a..aaaaaaaaaaa.....a..aaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
── legend ──
.  default
a  fg=border -- the shapes, and the hairline between tiles
```

In 40 columns the third tile goes under the first:

```wireframe 40x63 id=variants-40
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░
░░░░░░  ░░░░░░░░░░░░░░░░
        ░░░░░░░░░░
░ ░░░░░░░░░░░░░░                  ░░░░░░
░ ░░░░░░░░░░                      ░░░░░░
░ ░░░░░░░░░░░░░░░░                ░░░░░░
░ ░░░░░░░░░░░░                    ░░░░░░
░░░░░░░░        │  ░░░░░░░░
░░░░░           │  ░░░░░
░░░░░░░░░░░     │  ░░░░░░░░░░░

░░░░░░░░
░░░░░
░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░
░░░░░░  ░░░░░░░░░░░░░░░░
        ░░░░░░░░░░
░ ░░░░░░░░░░░░░░                  ░░░░░░
░ ░░░░░░░░░░                      ░░░░░░
░ ░░░░░░░░░░░░░░░░                ░░░░░░
░ ░░░░░░░░░░░░                    ░░░░░░
░░░░░░░░        │  ░░░░░░░░
░░░░░           │  ░░░░░
░░░░░░░░░░░     │  ░░░░░░░░░░░

░░░░░░░░
░░░░░
░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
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
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░
░░░░░░  ░░░░░░░░░░░░░░░░
        ░░░░░░░░░░
░ ░░░░░░░░░░░░░░                  ░░░░░░
░ ░░░░░░░░░░                      ░░░░░░
░ ░░░░░░░░░░░░░░░░                ░░░░░░
░ ░░░░░░░░░░░░                    ░░░░░░
░░░░░░░░        │  ░░░░░░░░
░░░░░           │  ░░░░░
░░░░░░░░░░░     │  ░░░░░░░░░░░

░░░░░░░░
░░░░░
░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░
░░░░░░  ░░░░░░░░░░░░░░░░
        ░░░░░░░░░░
░ ░░░░░░░░░░░░░░                  ░░░░░░
░ ░░░░░░░░░░                      ░░░░░░
░ ░░░░░░░░░░░░░░░░                ░░░░░░
░ ░░░░░░░░░░░░                    ░░░░░░
░░░░░░░░        │  ░░░░░░░░
░░░░░           │  ░░░░░
░░░░░░░░░░░     │  ░░░░░░░░░░░

░░░░░░░░
░░░░░
░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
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

In ASCII the shades are `.`, `:` and `#`, dashes are `-`, and a dashed frame has `:` sides and `+` corners. At 960 ms, when `pulse` is still in its first second:

```wireframe 40x63 id=variants-ascii-40
...............::####::...............
...............::####::............
...............::####:
......  .......::####::.
        .......::#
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
        ..........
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
        .......::#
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
        ..........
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
░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░        │  ░░░░░░░░        │  ░░░░░░░░        │  ░░░░░░░░
░░░░░           │  ░░░░░           │  ░░░░░           │  ░░░░░
░░░░░░░░░░░     │  ░░░░░░░░░░░     │  ░░░░░░░░░░░     │  ░░░░░░░░░░░

░░░░░░░░        │  ░░░░░░░░        │  ░░░░░░░░        │  ░░░░░░░░
░░░░░           │  ░░░░░           │  ░░░░░           │  ░░░░░
░░░░░░░░░░░     │  ░░░░░░░░░░░     │  ░░░░░░░░░░░     │  ░░░░░░░░░░░
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                       ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                               ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                 ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                           ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                                   ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                       ╌╌╌╌╌╌
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
```

```text
── chars ──
░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░        │  ░░░░░░░░        │  ░░░░░░░░        │  ░░░░░░░░
░░░░░           │  ░░░░░           │  ░░░░░           │  ░░░░░
░░░░░░░░░░░     │  ░░░░░░░░░░░     │  ░░░░░░░░░░░     │  ░░░░░░░░░░░

░░░░░░░░        │  ░░░░░░░░        │  ░░░░░░░░        │  ░░░░░░░░
░░░░░           │  ░░░░░           │  ░░░░░           │  ░░░░░
░░░░░░░░░░░     │  ░░░░░░░░░░░     │  ░░░░░░░░░░░     │  ░░░░░░░░░░░
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                       ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                               ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                 ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                           ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                                   ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                                       ╌╌╌╌╌╌
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
── style ──
aaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaa
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
ccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
ccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
cccccccccccccccccccccccccccccccccccccccccccc
bbbbbbbb........b..bbbbbbbb........b..bbbbbbbb........b..bbbbbbbb
bbbbb...........b..bbbbb...........b..bbbbb...........b..bbbbb
bbbbbbbbbbb.....b..bbbbbbbbbbb.....b..bbbbbbbbbbb.....b..bbbbbbbbbbb

bbbbbbbb........b..bbbbbbbb........b..bbbbbbbb........b..bbbbbbbb
bbbbb...........b..bbbbb...........b..bbbbb...........b..bbbbb
bbbbbbbbbbb.....b..bbbbbbbbbbb.....b..bbbbbbbbbbb.....b..bbbbbbbbbbb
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
a  fg=accent -- the shapes, tone accent
b  fg=border -- the shapes, and the hairline between tiles
c  fg=secondary -- the shapes, tone muted
d  fg=info -- the shapes, tone info
```

```wireframe 40x36 id=options-40
░░░░░░░░░░░░
░░░░░░░░░░░░
░░░░░░░░░░░░
░░░░░░░░░░░░
░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░        │  ░░░░░░░░
░░░░░           │  ░░░░░
░░░░░░░░░░░     │  ░░░░░░░░░░░

░░░░░░░░        │  ░░░░░░░░
░░░░░           │  ░░░░░
░░░░░░░░░░░     │  ░░░░░░░░░░░

░░░░░░░░        │  ░░░░░░░░
░░░░░           │  ░░░░░
░░░░░░░░░░░     │  ░░░░░░░░░░░

░░░░░░░░        │  ░░░░░░░░
░░░░░           │  ░░░░░
░░░░░░░░░░░     │  ░░░░░░░░░░░
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌                  ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌                      ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌                    ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌                       ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌                  ╌╌╌╌╌╌
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░
```

```text
── chars ──
░░░░░░░░░░░░
░░░░░░░░░░░░
░░░░░░░░░░░░
░░░░░░░░░░░░
░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░        │  ░░░░░░░░
░░░░░           │  ░░░░░
░░░░░░░░░░░     │  ░░░░░░░░░░░

░░░░░░░░        │  ░░░░░░░░
░░░░░           │  ░░░░░
░░░░░░░░░░░     │  ░░░░░░░░░░░

░░░░░░░░        │  ░░░░░░░░
░░░░░           │  ░░░░░
░░░░░░░░░░░     │  ░░░░░░░░░░░

░░░░░░░░        │  ░░░░░░░░
░░░░░           │  ░░░░░
░░░░░░░░░░░     │  ░░░░░░░░░░░
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌                  ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌                      ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌                ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌                    ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌                       ╌╌╌╌╌╌
╌ ╌╌╌╌╌╌╌╌╌╌╌╌╌╌                  ╌╌╌╌╌╌
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░
── style ──
aaaaaaaaaaaa
aaaaaaaaaaaa
aaaaaaaaaaaa
aaaaaaaaaaaa
aaaaaaaaaaaa
bbbbbbbbbbbbbbbbbbbbbb
cccccccccccccccccccccccccccccccccccccc
ccccccccccccccccccccccccccccccccccc
cccccccccccccccccccccccccccccccccccccccc
cccccccccccccccccccccccccccccccccccc
ccccccccccccccccccccccccccccccccc
cccccccccccccccccccccc
bbbbbbbb........b..bbbbbbbb
bbbbb...........b..bbbbb
bbbbbbbbbbb.....b..bbbbbbbbbbb

bbbbbbbb........b..bbbbbbbb
bbbbb...........b..bbbbb
bbbbbbbbbbb.....b..bbbbbbbbbbb

bbbbbbbb........b..bbbbbbbb
bbbbb...........b..bbbbb
bbbbbbbbbbb.....b..bbbbbbbbbbb

bbbbbbbb........b..bbbbbbbb
bbbbb...........b..bbbbb
bbbbbbbbbbb.....b..bbbbbbbbbbb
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
a  fg=accent -- the shapes, tone accent
b  fg=border -- the shapes, and the hairline between tiles
c  fg=secondary -- the shapes, tone muted
d  fg=info -- the shapes, tone info
```

### preview

```wireframe 80x17 id=preview-80
░░░░░░  ░░░░░░░░░░░░░░░░
        ░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░        │  ░░░░░░░░        │  ░░░░░░░░
░░░░░           │  ░░░░░           │  ░░░░░
░░░░░░░░░░░     │  ░░░░░░░░░░░     │  ░░░░░░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                       ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░                                               ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                 ░░░░░░
╌╌╌╌╌╌╌╌        │  ╌╌╌╌╌╌╌╌        │  ╌╌╌╌╌╌╌╌
╌╌╌╌╌           │  ╌╌╌╌╌           │  ╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌     │  ╌╌╌╌╌╌╌╌╌╌╌     │  ╌╌╌╌╌╌╌╌╌╌╌
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
```

```text
── chars ──
░░░░░░  ░░░░░░░░░░░░░░░░
        ░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░        │  ░░░░░░░░        │  ░░░░░░░░
░░░░░           │  ░░░░░           │  ░░░░░
░░░░░░░░░░░     │  ░░░░░░░░░░░     │  ░░░░░░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                       ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░                                               ░░░░░░
░ ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░                                 ░░░░░░
╌╌╌╌╌╌╌╌        │  ╌╌╌╌╌╌╌╌        │  ╌╌╌╌╌╌╌╌
╌╌╌╌╌           │  ╌╌╌╌╌           │  ╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌     │  ╌╌╌╌╌╌╌╌╌╌╌     │  ╌╌╌╌╌╌╌╌╌╌╌
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
── style ──
aaaaaa..aaaaaaaaaaaaaaaa
........aaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaa........a..aaaaaaaa........a..aaaaaaaa
aaaaa...........a..aaaaa...........a..aaaaa
aaaaaaaaaaa.....a..aaaaaaaaaaa.....a..aaaaaaaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.......................................aaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaa...............................................aaaaaa
a.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.................................aaaaaa
aaaaaaaa........a..aaaaaaaa........a..aaaaaaaa
aaaaa...........a..aaaaa...........a..aaaaa
aaaaaaaaaaa.....a..aaaaaaaaaaa.....a..aaaaaaaaaaa
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
── legend ──
.  default
a  fg=border -- the shapes, and the hairline between tiles
b  fg=accent -- the shapes, tone accent
```

```wireframe 40x25 id=preview-40
░░░░░░  ░░░░░░░░░░░░░░░░
        ░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░        │  ░░░░░░░░
░░░░░           │  ░░░░░
░░░░░░░░░░░     │  ░░░░░░░░░░░

░░░░░░░░
░░░░░
░░░░░░░░░░░
░ ░░░░░░░░░░░░░░                  ░░░░░░
░ ░░░░░░░░░░                      ░░░░░░
░ ░░░░░░░░░░░░░░░░                ░░░░░░
╌╌╌╌╌╌╌╌        │  ╌╌╌╌╌╌╌╌
╌╌╌╌╌           │  ╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌     │  ╌╌╌╌╌╌╌╌╌╌╌

╌╌╌╌╌╌╌╌
╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
```

```text
── chars ──
░░░░░░  ░░░░░░░░░░░░░░░░
        ░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░        │  ░░░░░░░░
░░░░░           │  ░░░░░
░░░░░░░░░░░     │  ░░░░░░░░░░░

░░░░░░░░
░░░░░
░░░░░░░░░░░
░ ░░░░░░░░░░░░░░                  ░░░░░░
░ ░░░░░░░░░░                      ░░░░░░
░ ░░░░░░░░░░░░░░░░                ░░░░░░
╌╌╌╌╌╌╌╌        │  ╌╌╌╌╌╌╌╌
╌╌╌╌╌           │  ╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌     │  ╌╌╌╌╌╌╌╌╌╌╌

╌╌╌╌╌╌╌╌
╌╌╌╌╌
╌╌╌╌╌╌╌╌╌╌╌
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
── style ──
aaaaaa..aaaaaaaaaaaaaaaa
........aaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaa
aaaaaaaa........a..aaaaaaaa
aaaaa...........a..aaaaa
aaaaaaaaaaa.....a..aaaaaaaaaaa

aaaaaaaa
aaaaa
aaaaaaaaaaa
a.aaaaaaaaaaaaaa..................aaaaaa
a.aaaaaaaaaa......................aaaaaa
a.aaaaaaaaaaaaaaaa................aaaaaa
aaaaaaaa........a..aaaaaaaa
aaaaa...........a..aaaaa
aaaaaaaaaaa.....a..aaaaaaaaaaa

aaaaaaaa
aaaaa
aaaaaaaaaaa
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
── legend ──
.  default
a  fg=border -- the shapes, and the hairline between tiles
b  fg=accent -- the shapes, tone accent
```

### Without colour

The shades are glyphs, so the band shows as it does in colour; every block is dim. A `tone` is lost. At 960 ms:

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

With motion off, `shimmer` and `pulse` draw plain `░` blocks: the drawing of time zero.

### Too narrow

In 14 columns a tile stands alone on its row, and a `rows` bar still has its value:

```wireframe 14x7 id=narrow-14
░ ░     ░░░░░░
░ ░     ░░░░░░
░ ░░    ░░░░░░

░░░░░░░░
░░░░░
░░░░░░░░░░░
```

```text
── chars ──
░ ░     ░░░░░░
░ ░     ░░░░░░
░ ░░    ░░░░░░

░░░░░░░░
░░░░░
░░░░░░░░░░░
── style ──
a.a.....aaaaaa
a.a.....aaaaaa
a.aa....aaaaaa

aaaaaaaa
aaaaa
aaaaaaaaaaa
── legend ──
.  default
a  fg=border -- the shapes, and the hairline between tiles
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
| now                                                | environment | milliseconds         | the shared clock; zero when the program starts                                        |
| motion off                                         | environment | `Bool`               | `false` unless the program sets it; then the blocks are plain                         |
| band, breath                                       | derived     | a column, a shade    | worked out at each draw; never stored                                                 |
| tick requirement                                   | derived     | an interval, or none | 80 ms, 1000 ms, or none for `wire`, out of view, still, and a described surface       |

## Described form

`shape`, `variant`, the count that belongs to the shape, the tone, and `min` and `max`, once. The terminal draws and moves the blocks, so no frame is sent and the program asks for no ticks. The content that replaces it is a new node in the same place.

## Accessibility

One element named "Loading", or the name the program sets ("Loading stats"), marked busy. The blocks are never read out. The content's own announcement, not the skeleton's going, says that it has arrived.

## Sizing

| Proposal                                             | Result  | Rule                                                       |
| ---------------------------------------------------- | ------- | ---------------------------------------------------------- |
| 80 x nil, `text`                                     | 80x3    | it fills the width, whatever its longest bar               |
| 80 x nil, `rows`                                     | 80x4    | the values stand at the right edge                         |
| 80 x nil, `card`, 8 tiles                            | 80x7    | four tiles on a row                                        |
| 40 x nil, `card`, 3 tiles                            | 40x7    | two tiles on a row                                         |
| 80 x nil, `avatar`                                   | 80x2    | it fills the width as `text` does; its bars stay 16 and 10 |
| 80 x nil, `block`                                    | 80x4    | four rows unless bounded                                   |
| 80 x nil, `block`, at most 30% wide, at least 5 rows | 24x5    | the common `min` and `max`                                 |
| nil x nil, `text`, `avatar`, `rows`, `block`         | 24 wide | a skeleton with no width to fill                           |

No frame changes the size.

## Colour

| Part      | Role                    | `NO_COLOR`                |
| --------- | ----------------------- | ------------------------- |
| blocks    | `border`, or the tone's | dim; the shade is a glyph |
| hairlines | `border`                | dim                       |

## Degradation

- **ASCII.** Drawn above.
- **16 colours.** The band is told by its glyphs and needs no second colour.
- **Terminal under load.** Missed frames are skipped. A program on a slow connection chooses `pulse` or `wire`.

## Open questions

- **What the blocks are made of.** Proposed: A. The drawings above are all in B, and stay so until this is picked.

A, half-height bars with a calm band. A bar is `▄` in `off.fill`, and the whole band is `border`: one step, with no softer edge. The band is well below `primary`, and rows stand apart like lines of text. The shapes `text`, `rows`, `card`, `avatar` and `block` at 960 ms:

```wireframe 40x24 id=look-calm-40
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄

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

▄▄▄▄▄▄  ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
██████  ▄▄▄▄▄▄▄▄▄▄

▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
████████████████████████████████████████
████████████████████████████████████████
████████████████████████████████████████
```

```text
── chars ──
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄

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

▄▄▄▄▄▄  ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
██████  ▄▄▄▄▄▄▄▄▄▄

▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
████████████████████████████████████████
████████████████████████████████████████
████████████████████████████████████████
── style ──
aaaaaaaaaaaaaaabbbbbbbbaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaabbbbbbbbaaaaaaaaaaaa
aaaaaaaaaaaaaaabbbbbbb

a.aaaaaaaaaaaaab..................aaaaaa
a.aaaaaaaaaa......................aaaaaa
a.aaaaaaaaaaaaabbb................aaaaaa
a.aaaaaaaaaaaa....................aaaaaa

aaaaaaaa........h..bbbbaaaa
aaaaa...........h..bbbba
aaaaaaaaaaa.....h..bbbbaaaaaaa

aaaaaaaa
aaaaa
aaaaaaaaaaa

aaaaaa..aaaaaaabbbbbbbba
aaaaaa..aaaaaaabbb

aaaaaaaaaaaaaaabbbbbbbbaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaabbbbbbbbaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaabbbbbbbbaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaabbbbbbbbaaaaaaaaaaaaaaaaa
── legend ──
.  default
a  fg=off.fill -- the shapes
b  fg=border -- the band
h  fg=border -- the hairline between tiles
```

- **Bars, the marks of `rows` and the values** are `▄`. A mark is one cell, about square.
- **The tile of `avatar`, and a `block`,** are `▄` on their first row and `█` below, so that they are one solid shape whose top is level with the bars beside it. A `block` of one row is a bar.
- **`pulse`** is all `off.fill` for one second and all `border` for the next. **`wire`** and the hairlines do not change.
- **A `tone`** `R` other than `neutral` and `muted` draws in `faint(R)` with the band in `soft(R)`. Those two draw as no tone does.

| Terminal                                                          | Form                                                      |
| ----------------------------------------------------------------- | --------------------------------------------------------- |
| true colour, foreground and background known                      | `▄` and `█`, `off.fill` with the band in `border`         |
| 256 colours, foreground and background known                      | the same, each at its nearest index                       |
| 16 colours, or a foreground, background or tone that is not known | the shades of B: `░`, band `▒▒▓▓▓▓▒▒`, in `border` or `R` |
| `NO_COLOR`                                                        | the shades of B, dim                                      |
| ASCII, with any colours                                           | B's ASCII form: `.`, band `::####::`                      |

At 16 colours `border` is the dim foreground and `off.fill` is at best a background, so the two steps could not be told apart there.

B, shades everywhere: `░` with a band of `▒` and `▓` in one colour. The band shows the same way in every terminal, but bars on neighbouring rows touch and a paragraph looks like one slab:

```wireframe 40x4 id=look-shades-40
░░░░░░░░░░░░░░░▒▒▓▓▓▓▒▒░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░▒▒▓▓▓▓▒▒░░░░░░░░░░░░
░░░░░░░░░░░░░░░▒▒▓▓▓▓▒▒░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░▒▒▓▓▓▓▒
```

```text
── chars ──
░░░░░░░░░░░░░░░▒▒▓▓▓▓▒▒░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░▒▒▓▓▓▓▒▒░░░░░░░░░░░░
░░░░░░░░░░░░░░░▒▒▓▓▓▓▒▒░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░▒▒▓▓▓▓▒
── style ──
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaaaaaaaaa
── legend ──
.  default
a  fg=border -- the shapes, and the hairline between tiles
```

C, half-height bars with a bright band, `border` with steps in `secondary` and `primary`. Rows stand apart, but the band is as bright as real text, and it needs the shades wherever A does:

```wireframe 40x4 id=look-half-40
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
```

```text
── chars ──
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
── style ──
aaaaaaaaaaaaaaabbccccbbaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaabbccccbbaaaaaaaaaaaa
aaaaaaaaaaaaaaabbccccbbaaaaaaaaaaaaaaaaa
aaaaaaaaaaaaaaabbccccb
── legend ──
.  default
a  fg=border -- low
b  fg=secondary -- mid
c  fg=primary -- high
```
