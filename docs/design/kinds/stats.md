---
kind: view
status: implemented
wire: stats
swift: Stats
page: Data
group: data
milestone: 1
cells: drawn
described: true
props:
- items
---

# Stats

A line of headline figures for a page. Each tile stacks what the figure is, the figure and, optionally, a remark on it. Nothing frames the strip: it belongs straight on the page, below its title line, and never in a card ([page structure](../guide.md#page-structure)). Four tiles at most; more values belong in a [`KeyValueView`](kv.md) or a [`Table`](table.md).

TSP reference: `elements/data.md#stats`.

## Anatomy

A tile is three rows: the label in `secondary`, the value in `primary` bold, and the sub line in `secondary`. A tile without a sub line keeps its third row blank, so every tile in a row is the same height and the values line up. The reference's large value type has no counterpart in cells; bold stands in for it.

A tile's width is that of its longest line, but at least 14 cells, the reference's `min-width: 14ch`. Its longest line is capped at the row's width and cut with `…` (`~` in ASCII), as the reference cuts labels and sub lines with an ellipsis. Between two tiles sit two blank cells, a `│` hairline in `border`, and two blank cells: five cells, standing in for the reference's 28 px right padding, hairline, and 16 px left padding. Tiles keep their order; a strip that fits one row keeps every tile at its own width, and no strip stretches its tiles to fill the row.

When the tiles do not fit one row, the strip wraps whole tiles onto new rows, each after one blank row (the reference's 12 px row gap), and lays the rows out as columns that every row shares, so the hairlines line up from row to row. It takes the most columns whose shared widths fit the row: each column takes the width of the largest tile that falls in it, every row holds that many tiles, and a short last row takes the first columns. When two columns do not fit, every tile is alone on its row, all given the width of the largest. The first tile of every row starts flush at column 0 with no hairline before it, so a row begins level with what stands over the strip.

Four tiles whose first and third differ in width wrap at 40 columns into two rows of two, and the narrower third tile takes the first column's width, so both hairlines sit at column 18:

```wireframe 40x7 id=shared-columns-40
Requests          │  Error rate
1.2k/s            │  0.42%
+4% on last hour  │  SLO 0.50%

Median wait       │  Updates today
182 ms            │  3
budget 250 ms     │  1 reverted
```

A tile's `tone` sets the colour role of its figure and leaves the label and sub line alone. The reference's `title` is a tooltip, which cells cannot show, so a tile has none.

The strip is public: its DocC page shows it and says how to use it, and this page keeps the rules.

## States

The catalogue has two states, `default` and `preview`.

### Default

Two strips, one under the other with no gap, as the catalogue stacks them: four overview tiles, then two alert tiles. At 80 columns each strip is one row. At 40 the first strip wraps into two columns, because its first three tiles alone need 14 + 5 + 17 + 5 + 14 = 55 cells; the tiles of each column are already as wide as each other, 14 and 17 cells, so the shared columns draw them at their own widths.

#### 80 columns

```wireframe 80x6 id=default-80
Services        │  Failure rate       │  Response time   │  Deploys this week
24              │  0.42%              │  182 ms          │  7
2 lagging       │  last quarter hour  │                  │  1 reverted
Open alerts     │  Queue
3               │  0
1 paging        │
```

```text
Callouts (80x6, 0-based):
1. r0-r2 c0-c13  Services tile -- label, value, sub
2. r0-r2 c19-c35  Failure rate tile -- value in `warning`
3. r0-r2 c41-c54  Response time tile -- no sub line, so its third row is blank
4. r0-r2 c60-c76  Deploys this week tile -- a muted label span, an error sub span
5. r3-r5 c0-c13  Open alerts tile -- value in `error`
6. r3-r5 c19-c32  Queue tile -- value in `success`, no sub line
7. each `│` -- the hairline, `border`, two cells from either tile; a row's first tile has none
```

```text
── chars ──
Services        │  Failure rate       │  Response time   │  Deploys this week
24              │  0.42%              │  182 ms          │  7
2 lagging       │  last quarter hour  │                  │  1 reverted
Open alerts     │  Queue
3               │  0
1 paging        │
── style ──
AAAAAAAA........B..AAAAAAAAAAAA.......B..AAAAAAAAAAAAA...B..AAAAAAAAAAAAAAAAA
CC..............B..DDDDD..............B..CCCCCC..........B..C
AAAAAAAAA.......B..AAAAAAAAAAAAAAAAA..B..................B..EEEEEEEEEE
AAAAAAAAAAA.....B..AAAAA
F...............B..G
AAAAAAAA........B
── legend ──
.  default
A  fg=secondary -- labels and sub lines
B  fg=border -- the hairline before every tile but a row's first
C  fg=primary bold -- values
D  fg=warning bold -- a value with the warning tone
E  fg=error -- a sub line spanned with the error token
F  fg=error bold -- a value with the error tone
G  fg=success bold -- a value with the success tone
```

#### 40 columns

```wireframe 40x10 id=default-40
Services        │  Failure rate
24              │  0.42%
2 lagging       │  last quarter hour

Response time   │  Deploys this week
182 ms          │  7
                │  1 reverted
Open alerts     │  Queue
3               │  0
1 paging        │
```

```text
Callouts (40x10, 0-based):
1. r0-r2 c0-c13  Services tile -- label, value, sub
2. r0-r2 c19-c35  Failure rate tile -- value in `warning`
3. r4-r6 c0-c13  Response time tile -- no sub line, so its third row is blank
4. r4-r6 c19-c35  Deploys this week tile -- a muted label span, an error sub span
5. r7-r9 c0-c13  Open alerts tile -- value in `error`
6. r7-r9 c19-c32  Queue tile -- value in `success`, no sub line
7. each `│` -- the hairline, `border`, two cells from either tile; a row's first tile has none
8. r3 -- the blank row between two rows of one strip; the strip wraps whole tiles, never squeezes them
```

```text
── chars ──
Services        │  Failure rate
24              │  0.42%
2 lagging       │  last quarter hour

Response time   │  Deploys this week
182 ms          │  7
                │  1 reverted
Open alerts     │  Queue
3               │  0
1 paging        │
── style ──
AAAAAAAA........B..AAAAAAAAAAAA
CC..............B..DDDDD
AAAAAAAAA.......B..AAAAAAAAAAAAAAAAA

AAAAAAAAAAAAA...B..AAAAAAAAAAAAAAAAA
CCCCCC..........B..C
................B..EEEEEEEEEE
AAAAAAAAAAA.....B..AAAAA
F...............B..G
AAAAAAAA........B
── legend ──
.  default
A  fg=secondary -- labels and sub lines
B  fg=border -- the hairline before every tile but a row's first
C  fg=primary bold -- values
D  fg=warning bold -- a value with the warning tone
E  fg=error -- a sub line spanned with the error token
F  fg=error bold -- a value with the error tone
G  fg=success bold -- a value with the success tone
```

### Preview

The reference's example: four tiles, one with the warning tone. At 80 columns the strip takes 71 cells; at 40 it wraps into two rows of two, every tile at the 14-cell minimum, so the two columns are 14 cells wide.

#### 80 columns

```wireframe 80x3 id=preview-80
Services        │  Error rate      │  Median wait     │  Updates today
24              │  0.42%           │  182 ms          │  7
2 degraded      │  past 15 min     │                  │  1 turned back
```

```text
Callouts (80x3, 0-based):
1. r0-r2 c0-c13  Services tile
2. r0-r2 c19-c32  Error rate tile -- value in `warning`
3. r0-r2 c38-c51  Median wait tile -- no sub line
4. r0-r2 c57-c70  Updates today tile
```

```text
── chars ──
Services        │  Error rate      │  Median wait     │  Updates today
24              │  0.42%           │  182 ms          │  7
2 degraded      │  past 15 min     │                  │  1 turned back
── style ──
AAAAAAAA........B..AAAAAAAAAA......B..AAAAAAAAAAA.....B..AAAAAAAAAAAAA
CC..............B..DDDDD...........B..CCCCCC..........B..C
AAAAAAAAAA......B..AAAAAAAAAAA.....B..................B..AAAAAAAAAAAAA
── legend ──
.  default
A  fg=secondary -- labels and sub lines
B  fg=border -- the hairline before every tile but a row's first
C  fg=primary bold -- values
D  fg=warning bold -- a value with the warning tone
```

#### 40 columns

```wireframe 40x7 id=preview-40
Services        │  Error rate
24              │  0.42%
2 degraded      │  past 15 min

Median wait     │  Updates today
182 ms          │  7
                │  1 turned back
```

```text
Callouts (40x7, 0-based):
1. r0-r2 c0-c13  Services tile
2. r0-r2 c19-c32  Error rate tile -- value in `warning`
3. r4-r6 c0-c13  Median wait tile -- no sub line
4. r4-r6 c19-c32  Updates today tile
5. r3 -- the blank row between the strip's two rows
```

```text
── chars ──
Services        │  Error rate
24              │  0.42%
2 degraded      │  past 15 min

Median wait     │  Updates today
182 ms          │  7
                │  1 turned back
── style ──
AAAAAAAA........B..AAAAAAAAAA
CC..............B..DDDDD
AAAAAAAAAA......B..AAAAAAAAAAA

AAAAAAAAAAA.....B..AAAAAAAAAAAAA
CCCCCC..........B..C
................B..AAAAAAAAAAAAA
── legend ──
.  default
A  fg=secondary -- labels and sub lines
B  fg=border -- the hairline before every tile but a row's first
C  fg=primary bold -- values
D  fg=warning bold -- a value with the warning tone
```

## Degradation

- `NO_COLOR`: a toned value loses its hue, stays bold, and takes its tone's mark and a blank cell before it (`⚠ 0.42%`, `✘ 3`), so a warning value stands apart from the rest without its hue; a tone with no mark, such as `neutral`, adds nothing. The sub line is where the strip says why the number needs attention (`1 paging`), as the [guide](../guide.md#colour-only-for-meaning) asks of every state. The hairline is dim.
- ASCII: the hairline becomes `|`, the truncation mark `~`, and a toned value's mark without colour its ASCII form (`[!] 0.42%`); nothing else changes.

## Drawing

Every state draws from text and a tile flow layout: a tile is a `VStack` of three text rows, and the strip is that layout over the tiles and the hairline columns between them. Wrapping whole tiles onto new rows is a flow layout, which the stack primitives do not provide, so the strip measures its tiles and lays out its rows itself, as the reference's wrapping flex row does. No existing layout can place the hairlines, because a hairline belongs to the gap before a tile and is left out where that tile starts a row, which only a layout that has broken the rows can know. The strip's layout breaks the rows into columns that every row shares, which keeps a strip that fits one row at its tiles' own widths, and places each hairline in the gap before a tile. It counts columns down from as many as fit the first row, since no more can fit, so the cost grows with the number of tiles and not with its square.
