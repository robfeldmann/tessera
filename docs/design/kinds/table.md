---
kind: view
status: implemented
wire: table
swift: Table
page: Data
group: data
milestone: 2
cells: drawn
described: true
props:
- bar
- cols
- empty
- hint
- multi
- picked
- rows
- selectable
- selected
- sort
- variant
---

# Table

Rows of cells under column heads. A row can be selected, several rows can be picked, a column can be sorted, and a row's buttons and menu act on that row. The table never orders, filters or selects rows itself: the program gives the rows in order, and the selection, the picks and the sort, and hears what the reader asks for.

The view is public: its DocC page shows it and says how to use it, and this page keeps the rules. Programs write [`Table`](#a-table-of-a-program) with their own rows; a host's rows, already described, are `TableControl`, whose modifiers are the props named below. Both draw and answer alike but for what that section says.

TSP reference: `elements/data.md#table`.

## Anatomy

From the top: the header row, a `─` rule in `border`, one row per item, and, while rows are picked, a second rule and the selection bar. Rows are one line high and cells never wrap. Columns sit two cells apart: the column gap is 2 cells, and it is not configurable.

- **Cursor.** The row the keys act on. On a `selectable` table it is the `selected` row, which the program owns; on a `multi` table that is not `selectable` it is a cursor the table keeps itself, starting on the first enabled row, and moving it sends nothing. A table that is both uses the `selected` row as the cursor, as the reference combines them. A `selectable` table with `onSelect` that has no row selected as focus arrives, no `selected` or one that is not among the rows, sends `select` for its first enabled row, as the first ↓ does, however focus comes but by a press; a table with no enabled row sends nothing. A press sends only what it presses: a row's `select`, a head's `sort`, a button's action.
- **Empty.** With no rows, the empty text in `secondary` stands centred under the rule.
- **Gutter.** A table that is `selectable` or has a `selected` row keeps two cells on the left: the `selection.bar` `▌` and a blank on the cursor row, blank elsewhere. A `multi` table keeps three: the bar, then the `selection.member` mark `●` on each picked row, then a blank. A picked row that is not the cursor carries `●` and no bar.
- **Header.** Each head in `secondary`, aligned like its column. The sorted column's head is bold in `accent` with `↑` (ascending) or `↓` (descending): after the label in a start- or centre-aligned column, before it in an end-aligned one. A sortable head always keeps the two cells its arrow needs, so sorting never shifts a column or its label.
- **Rows.** Each cell aligned at the start, the centre or the end of its column. The cursor row and every picked row draw the selection fill behind their cells, starting after the bar: `selection.fill` while the table is focused, `selection.inactive` otherwise. A disabled row draws every cell in `disabled` and sends nothing.
- **Scroll mark.** While the rows are more than the frame holds, the last column beside the rows in view is a [ScrollIndicator](../primitives/scroll-indicator.md), as a capped list draws one: an `accent` `█` thumb on a `│` track in `border`, as long as the share of rows in view and placed at the offset. The columns are laid out two cells narrower, so the last column's text never touches the mark; the cell between them is the row's own last cell, and the selection fill runs through it up to the mark, so the fill, the rules and the selection bar end where they do in a table that fits. A table one cell wide draws no mark. A table whose rows fit draws no mark and keeps its full width.
- **Selection bar.** Under the rule: the count, bold; when there is a hint, a `·` and the hint in `secondary`; the bar's buttons two cells apart; and, against the right edge, `Clear` followed by an `esc` keycap. When the bar is wider than the table it breaks after the hint, and again before `Clear` if the buttons fill their row.

`check` and `bar` are styles, set with `tableStyle(_:)` on a table or on anything that holds one. They draw alike in cells: picked rows carry `●` and the fill, and the sorted column is marked by its head alone.

### Sizing

Columns are sized by one rule, and one answer holds for every row. A column's natural width is the widest of its head and its cells. A text cell is its text; a badge is its label and two caps; a button is its label, icon, key and caps; a meter or sparkline is 8 cells, and a meter past a threshold adds a blank and its level mark.

1. **Hide.** A table too narrow for its natural widths, gaps and gutter drops whole columns, one at a time, starting from the lowest `priority` (`0` when unset) and, among equals, from the right. It stops once what is left fits, or at a single column. For this fit a `grow` column counts as its natural width or 24 cells, whichever is less, so a long one is cut instead of forcing its neighbours out.
2. **Grow.** Spare width is split among the `grow` columns by the ratio of their `grow` values, each share rounded down, and the last of them also gets what the rounding leaves. A meter or sparkline in a `grow` column fills it. Without a `grow` column every column keeps its natural width and the rest of the row is blank; the rules still span the full width.
3. **Shrink.** Where the columns that are kept still overflow, the excess comes out of the `grow` columns, each losing in proportion to what it has above 24 cells and none going below that. That covers the excess whenever two or more columns are left; a lone column narrows to the table's width. A cell that is too wide loses text where its column's `truncation` says (`end`, `start` or `middle`), and `…` marks the gap.

A host's column carries `priority`, `grow`, `alignment`, `truncation`, `monospaced` and `sortable`; `TableColumn` has all but the centre alignment and `monospaced`. It has no width, minimum, maximum, percentage or line limit. The kind follows the reference: a column takes the width its cells need, and leaves when the table is too narrow for it.

### Scrolling

The table keeps a row offset, the first row in view, and draws the rows from it under the header and its rule, which stay in place. It takes the height it is offered, from its header, one row and the selection bar up to all its rows: in a frame or a stack that offers less than all its rows, it shows what fits. A table whose rows fit its frame draws every row, as it would with no offset.

- **Wheel.** The wheel scrolls the rows three a notch, as the list does, and leaves the cursor where it is: the cursor can scroll out of view, and nothing marks where it went. The rows stop at the first and the last row, and a turn past them still stops at the table. A table whose rows fit takes no wheel, which goes on to the view behind it.
- **Keys.** A key that moves the cursor or acts on its row scrolls the rows the least distance that shows the cursor, so the cursor is never out of sight after a key, and the first key after the wheel brings the rows back to it.
- **Pages.** PgDn and PgUp move the cursor one view of rows and scroll the rows as many, so the cursor keeps its line on screen, as [ScrollView](scroll.md)'s page keys do in a collection with a selection; at the first or the last row, a page key scrolls the rows back to a cursor out of view and stops at the table, and goes on to the views around the table (a scroll view scrolls, the program hears it) only when the cursor already shows. A table lists PgUp and PgDn whenever a page would move the cursor, so the legend names them also where every row already fits.
- **Clicks.** A click lands on the row drawn under it, buttons and disabled rows included, and leaves the rows where they are.
- **Resizes.** When the frame shrinks or a selection bar appears, the rows scroll the least distance that shows the cursor, unless the wheel moved them last and left the cursor out of view: a resize never hides the cursor, and never brings back one the reader scrolled away.
- **The program's selection.** When the program moves `selected`, the rows scroll at the next layout to show the new cursor.
- **Below its minimum height.** The table's minimum is its header, its rule and one row, with the selection bar under them when it shows; offered less, it measures that much and its frame clips it. A frame that holds only the header, or the header and its rule, shows no rows and no mark; the keys still move the cursor, out of sight, and the rows show it again once the frame has room for a row.

A program that loads its rows a page at a time still pages them with a [Pagination](pager.md).

### Cells

| Cell               | Draws                                                                                                                                                                                                                                                              |
| ------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| text               | the text or its spans; first a `dot` (`●` in its tone) and an `icon`, each followed by a blank                                                                                                                                                                     |
| text with a `tone` | the icon and the text in the tone's role; the `tone` of a [tree](tree.md) row and of a [kv](kv.md) fact colours the icon alone, or the text when there is no icon                                                                                                  |
| `badge`            | a solid [`Badge`](badge.md) chip in its tone                                                                                                                                                                                                                       |
| `button`           | a small [`Button`](button.md) with its variant, icon and key                                                                                                                                                                                                       |
| `spark`            | one bar of `▁`…`█` per value, the [chart glyphs](../tokens.md#chart-glyphs) of a [`Chart`](chart.md) sparkline, scaled between `min` and `max` (the values' own range when unset), in its tone or `accent`                                                         |
| `meter`            | a small [`Gauge`](meter.md) bar: fill, hatched parts, level mark and unknown track as the gauge page draws them; a program writes `.gauge(_:in:thresholds:tone:)`, a level and thresholds in a range of its own, which is sent as fractions of it and has no parts |

A cell's `help` is its tooltip, as are a row's `help` and its disabled `reason`; cells draw none of them.

### Left out

The reference sizes columns from pixels and gives the table no width props; the page states its rule in cells and adds nothing. Also left out of the cell drawing:

- **Column tint.** In the `bar` style the reference tints the sorted column faintly and draws its head as a pill; the cells draw the sorted head as in the `check` style and leave the column untinted.
- **Row menu.** The reference's row menu, whose items send `action`; the table adds `Copy row` at its end and handles it itself. The cells draw no menu: a right-click does nothing, and `Copy row` is not offered.
- **Tooltips.** Cell, row and disabled-reason help.
- **Wrapping.** Cells never wrap and rows are one line high.

## States

The catalogue's states, drawn at 80 and at 40 columns at their natural height. Icons draw their Unicode glyphs from the [icon catalog](../tokens.md#icon-catalog). Buttons, badges and keycaps draw as their own pages draw them. A table that takes focus is drawn focused, except the two previews, which draw the unfocused selection.

### pods

Three pods with a middle-truncating name, a sortable CPU column sorted ascending, and a growing memory column of meters whose thresholds are `0.7` and `0.9`. The program sorts the rows; the table draws them as given and marks the sorted header.

```wireframe 80x5 id=pods-80
Pod                                          ↑ CPU  Memory
────────────────────────────────────────────────────────────────────────────────
api-6c8e7b5d4-p3nrv                           120m  ━━━━━━━━━━━━────────────────
worker-4b7c6e8a3-h5wqz                        860m  ━━━━━━━━━━━━━━━━━━━━────── ⚠
scheduler-5a8b3c7e6-kk4tm                      35m  ━━━━━━━━━━━━━━━━━━━━━━━━── ✘
```

```text
── chars ──
Pod                                          ↑ CPU  Memory
────────────────────────────────────────────────────────────────────────────────
api-6c8e7b5d4-p3nrv                           120m  ━━━━━━━━━━━━────────────────
worker-4b7c6e8a3-h5wqz                        860m  ━━━━━━━━━━━━━━━━━━━━────── ⚠
scheduler-5a8b3c7e6-kk4tm                      35m  ━━━━━━━━━━━━━━━━━━━━━━━━── ✘
── style ──
aaa..........................................c.bbb..aaaaaa
dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd
eeeeeeeeeeeeeeeeeee...........................eeee..ccccccccccccdddddddddddddddd
eeeeeeeeeeeeeeeeeeeeee........................eeee..ffffffffffffffffffffdddddd.f
eeeeeeeeeeeeeeeeeeeeeeeee......................eee..ggggggggggggggggggggggggdd.g
── legend ──
a  fg=secondary -- header labels, muted text, the empty text, the hint
b  fg=accent bold -- the sorted column's header label
c  fg=accent -- sort arrow, selection bar, checked box, untoned spark and icon
d  fg=border -- the rules and meter tracks
e  fg=primary -- cell text
f  fg=warning
g  fg=error
```

```text
Callouts (80x5, 0-based):
1. r0 c0-c2         Header -- the column heads in `secondary`, each aligned like its column
2. r0 c45-c49       Sorted header -- `CPU` bold in `accent` with `↑` for ascending; every sortable head keeps two cells for the arrow, so sorting never moves a column
3. r1 c0-c79        Header rule -- `─` in `border` across the full width; no rule between rows
4. r2 c46-c49       End alignment -- the CPU figures line up on their right edge
5. r2 c52-c79       Meter in a grow column -- the small bar fills the column: `━` fill on a `─` track, `round(value × cells)` filled
6. r3 c79           Level mark -- `0.76` is past `warn`, so the fill is `warning` and `⚠` follows the bar after one blank cell
7. r4 c79           Level mark -- `0.93` is past `bad`: `error` fill and `✘`
```

```wireframe 40x5 id=pods-40
Pod                         Memory
────────────────────────────────────────
api-6c8e7b5d4-p3nrv         ━━━━━───────
worker-4b7c6e8a3-h5wqz      ━━━━━━━━── ⚠
scheduler-5a8b3c7e6-kk4tm   ━━━━━━━━━─ ✘
```

```text
Callouts (40x5, 0-based):
1. r0               Narrow -- `CPU` (priority 1) is the lowest priority and hides first; `Pod` (3) and `Memory` (2) stay
2. r2-r4 c0-c24     Name -- the growing name column keeps its full text; at 40 columns it still fits, so the middle truncation never shows
```

### text

Every kind of cell: text with a dot, with an icon and a tone, and with a strong span; badges in a centred column; buttons in an end-aligned column; sparklines; and stacked, toned and unknown meters. The second row is disabled.

```wireframe 80x5 id=text-80
Service                             State             Action  Latency   Usage
────────────────────────────────────────────────────────────────────────────────
● api                               ▐live▌    ▐↻ Restart  r▌  ▄▅▃▅▄     ━━━━▒▒──
▣ worker                          ▐degraded▌         Promote  █▃▆▁▃     ━━━━━━──
scheduler                           ▐down▌          ▐Delete▌  flat      ╌╌╌╌╌╌╌╌
```

```text
── chars ──
Service                             State             Action  Latency   Usage
────────────────────────────────────────────────────────────────────────────────
● api                               ▐live▌    ▐↻ Restart  r▌  ▄▅▃▅▄     ━━━━▒▒──
▣ worker                          ▐degraded▌         Promote  █▃▆▁▃     ━━━━━━──
scheduler                           ▐down▌          ▐Delete▌  flat      ╌╌╌╌╌╌╌╌
── style ──
aaaaaaa.............................aaaaa.............aaaaaa..aaaaaaa...aaaaa
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
c.ddd...............................ceeeec....fggggggggggggf..ccccc.....cccciibb
j.jjjjjj..........................jjjjjjjjjj.........jjjjjjj..jjjjj.....jjjjjjjj
kkkkkkkkk...........................illlli..........mnnnnnnm..dddd......bbbbbbbb
── legend ──
a  fg=secondary -- header labels, muted text, the empty text, the hint
b  fg=border -- the rules and meter tracks
c  fg=success
d  fg=primary -- cell text
e  fg=contrast bg=success bold
f  fg=accent -- sort arrow, selection bar, checked box, untoned spark and icon
g  fg=contrast bg=accent bold
i  fg=error
j  fg=disabled -- a disabled row
k  fg=primary bold -- strong text, the selection count
l  fg=contrast bg=error bold
m  fg=faint(destructive)
n  fg=destructive bg=faint(destructive)
```

```text
Callouts (80x5, 0-based):
1. r2 c0-c4         Text with a dot -- the dot in its tone, one blank cell, the text
2. r3 c0-c7         Text with an icon and a tone -- `cpu` (`▣`) and the text both in `warning`, here dimmed with their row
3. r4 c0-c8         Styled text -- a `strong` span draws bold
4. r2 c36-c41       Badge -- a solid chip in its tone, centred in `State`
5. r2 c46-c59       Button -- a primary button with its icon and key; a click sends the action with the row and does not select it
6. r3 c53-c59       Quiet disabled button -- the label alone in `disabled`
7. r4 c52-c59       Danger button -- the label in `destructive` on its faint chip
8. r2 c62-c66       Sparkline -- one bar of `▁`…`█` per value against the given `0`…`10`; the column keeps eight cells
9. r4 c62-c65       Text in a spark column -- a cell is whatever the row gives
10. r2 c72-c79       Stacked meter -- `used` solid in its token `toolDiffAdded`, which draws as `success` (the `ins` span), then `cache` hatched `▒` in `error`, on the track
11. r3 c72-c79       Toned meter -- the tone overrides the level, so `0.8` draws no level mark
12. r4 c72-c79       Unknown meter -- no value: the dashed track in `border`
13. r3               Disabled row -- every cell in `disabled`, badges without their fill, a button as a disabled button; it sends nothing
```

```wireframe 40x5 id=text-40
Service         State             Action
────────────────────────────────────────
● api           ▐live▌    ▐↻ Restart  r▌
▣ worker      ▐degraded▌         Promote
scheduler       ▐down▌          ▐Delete▌
```

```text
Callouts (40x5, 0-based):
1. r0               Narrow -- `Latency` (1) and then `Usage` (2) hide; `Service` (9), `Action` (8) and `State` (6) stay
2. r2 c26-c39       Buttons keep their full chip; the growing `Service` column takes what is left
```

### pick

A selectable table with `billing` selected. A selectable or selected table keeps a two-cell gutter on the left for the selection bar. `worker` is disabled with the reason `Restarting`; the reason is the row's tooltip, so cells do not draw it.

```wireframe 80x6 id=pick-80
  Service                     State      Version     p95  Latency
────────────────────────────────────────────────────────────────────────────────
  ● booking-api               ▐live▌     1.4.2    182 ms  ▅▇▇█▇
▌ ● billing                   ▐waiting▌  2.0.0     96 ms  ▁▁▅▁█     ▐Promote  p▌
  ● ☐ legacy                  ▐waiting▌  0.9.8    340 ms  ▅▅▅▅▅        ▐Promote▌
  ● worker                    ▐down▌     1.4.2         -  ▁▁▁▁▁
```

```text
── chars ──
  Service                     State      Version     p95  Latency
────────────────────────────────────────────────────────────────────────────────
  ● booking-api               ▐live▌     1.4.2    182 ms  ▅▇▇█▇
▌ ● billing                   ▐waiting▌  2.0.0     96 ms  ▁▁▅▁█     ▐Promote  p▌
  ● ☐ legacy                  ▐waiting▌  0.9.8    340 ms  ▅▅▅▅▅        ▐Promote▌
  ● worker                    ▐down▌     1.4.2         -  ▁▁▁▁▁
── style ──
..aaaaaaa.....................aaaaa......aaaaaaa.....aaa..aaaaaaa
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
..c.ddddddddddd...............ceeeec.....ddddd....ddd.dd..fffff
fghgiiiiiiiggggggggggggggggggghjjjjjjjhggiiiiigggggiiiiigghhhhhgggggkllllllllllk
..a.f.dddddd..................mjjjjjjjm..ddddd....ddd.dd..aaaaa........nooooooon
..p.pppppp....................pppppp.....ppppp.........p..ppppp
── legend ──
a  fg=secondary -- header labels, muted text
b  fg=border -- the rules
c  fg=success
d  fg=primary -- cell text
e  fg=contrast bg=success bold
f  fg=accent -- `selection.bar` while focused, untoned sparkline and icon
g  bg=selection.fill -- the cursor row: the fill starts after the bar; each cell keeps its own role
h  fg=pending bg=selection.fill
i  fg=primary bg=selection.fill
j  fg=contrast bg=pending bold
k  fg=accent bg=selection.fill
l  fg=contrast bg=accent bold
m  fg=pending
n  fg=faint(accent)
o  fg=accent bg=faint(accent)
p  fg=disabled -- a disabled row
```

```text
Callouts (80x6, 0-based):
1. r0 c0-c1         Gutter -- the header row keeps the gutter blank
2. r3 c0            Cursor -- `selection.bar` (`▌`) beside the selected row, the table focused
3. r3 c1-c79        Selection fill -- `selection.fill` from the cell after the bar; each cell keeps its own role
4. r4 c2-c11        Dot and icon -- a `muted` dot, then `box` (`☐`) in `accent`
5. r0 c53-c55       End-aligned head -- the head lines up with the figures under it
6. r0 c68-c79       Unlabelled column -- the action column has no head
7. r5               Disabled row -- `worker` in `disabled`; it cannot be selected
```

```wireframe 40x6 id=pick-40
  Service              p95
────────────────────────────────────────
  ● booking-api     182 ms
▌ ● billing          96 ms  ▐Promote  p▌
  ● ☐ legacy        340 ms     ▐Promote▌
  ● worker               -
```

```text
Callouts (40x6, 0-based):
1. r0               Narrow -- `Latency` (1), `Version` (2) and `State` (6) hide; the name, `p95` (7) and the action (8) stay
2. r3               The selected row keeps its bar and fill at every width
```

```wireframe 40x6 id=pick-ascii-40
  Service              p95
----------------------------------------
  * booking-api     182 ms
> * billing          96 ms  [Promote  p]
  * legacy          340 ms     [Promote]
  * worker               -
```

```text
Callouts (40x6, 0-based):
1. r3 c0            ASCII cursor -- `>`; without colour the fill is reverse video, the bar cell excepted
2. r4 c2-c9         ASCII dot -- `*`; `box` has no ASCII form, so the icon and its blank drop
3. r3 c28-c39       ASCII button -- brackets in place of the caps; the button keeps its key
```

### empty

A table with one column and no rows. The empty text stands under the header rule.

```wireframe 80x3 id=empty-80
Service
────────────────────────────────────────────────────────────────────────────────
                         No services match that search
```

```text
Callouts (80x3, 0-based):
1. r0               Header -- the head draws even with no rows, so the reader still knows what the table holds
2. r2 c25-c53       Empty text -- `secondary`, centred in the table's width
```

```wireframe 40x3 id=empty-40
Service
────────────────────────────────────────
     No services match that search
```

```text
Callouts (40x3, 0-based):
1. r2 c5-c33        Empty text -- centred; a text wider than the table truncates at its end
```

### bulk

Several rows to pick, in the default `check` style: two rows picked, the cursor on the first, the table sorted by name descending, and the selection bar under the last row. The status cells are text with a dot.

```wireframe 80x8 id=bulk-80
   Service ↓                                               Status        Updated
────────────────────────────────────────────────────────────────────────────────
▌● billing                                                 ● live         4m 12s
 ● web                                                     ● degraded        18m
   api                                                     ● live          1h 2m
   worker                                                  ● down             3d
────────────────────────────────────────────────────────────────────────────────
2 selected ·  space  picks,  ⌘A  all  ▐↻ Restart▌  ▐Delete▌  Hold    Clear  esc
```

```text
── chars ──
   Service ↓                                               Status        Updated
────────────────────────────────────────────────────────────────────────────────
▌● billing                                                 ● live         4m 12s
 ● web                                                     ● degraded        18m
   api                                                     ● live          1h 2m
   worker                                                  ● down             3d
────────────────────────────────────────────────────────────────────────────────
2 selected ·  space  picks,  ⌘A  all  ▐↻ Restart▌  ▐Delete▌  Hold    Clear  esc
── style ──
...aaaaaaa.b...............................................cccccc........ccccccc
dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd
befgggggggfffffffffffffffffffffffffffffffffffffffffffffffffhfggggfffffffffgggggg
.efgggfffffffffffffffffffffffffffffffffffffffffffffffffffffifggggggggffffffffggg
...jjj.....................................................k.jjjj..........jj.jj
...llllll..................................................l.llll.............ll
dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd
m.mmmmmmmm.c.nnnnnnn.cccccc.nnnn.ccc..opppppppppo..qrrrrrrq..llll....jjjjj.nnnnn
── legend ──
a  fg=accent bold -- the sorted column's header label
b  fg=accent -- `selection.bar` while focused, the sort arrow
c  fg=secondary -- header labels, the hint
d  fg=border -- the rules
e  fg=accent bg=selection.fill -- `selection.member` on a picked row
f  bg=selection.fill -- the cursor and picked rows: the fill starts after the bar; each cell keeps its own role
g  fg=primary bg=selection.fill
h  fg=success bg=selection.fill
i  fg=warning bg=selection.fill
j  fg=primary -- cell text
k  fg=success
l  fg=disabled -- a disabled row
m  fg=primary bold -- the selection count
n  fg=primary bg=surface -- a keycap
o  fg=faint(accent)
p  fg=accent bg=faint(accent)
q  fg=faint(destructive)
r  fg=destructive bg=faint(destructive)
```

```text
Callouts (80x8, 0-based):
1. r0 c0-c2         Gutter -- three cells in a `multi` table: the bar, the member mark and a blank
2. r0 c3-c11        Sorted header -- `↓` after the label for descending
3. r2 c0-c1         Cursor and pick -- `selection.bar` (`▌`), then `selection.member` (`●`) on the fill
4. r3 c1            Picked row -- `●` and the fill, no bar
5. r4 c59-c64       Status cell -- text with a `success` dot, not a badge
6. r5               Disabled row -- every cell in `disabled`; it cannot be picked
7. r6 c0-c79        Bar rule -- `─` in `border` between the rows and the selection bar
8. r7 c0-c9         Count -- the number picked, bold
9. r7 c11-c35       Hint -- the program's text after a `·`, in `secondary`; its `key` spans are keycaps
10. r7 c38-c64      Bar buttons -- a click sends the button's action with the picks; `Hold` is quiet and disabled
11. r7 c69-c78      Clear -- a click unpicks every row; its `esc` keycap is a hint for the program's key
```

```wireframe 40x9 id=bulk-40
   Service ↓       Status        Updated
────────────────────────────────────────
▌● billing         ● live         4m 12s
 ● web             ● degraded        18m
   api             ● live          1h 2m
   worker          ● down             3d
────────────────────────────────────────
2 selected ·  space  picks,  ⌘A  all
▐↻ Restart▌  ▐Delete▌  Hold  Clear  esc
```

```text
Callouts (40x9, 0-based):
1. r6-r7            Narrow -- the selection bar breaks after the hint: the count and hint on one row, the buttons and `Clear` on the next
2. r7 c28-c31       `⌘A` -- the catalogue's sample hint; most terminals cannot deliver ⌘, and the hint is the program's text
```

```wireframe 40x9 id=bulk-ascii-40
   Service v       Status        Updated
----------------------------------------
>* billing         * live         4m 12s
 * web             * degraded        18m
   api             * live          1h 2m
   worker          * down             3d
----------------------------------------
2 selected | space picks, cmd-a all
[Restart]  [Delete]  Hold     Clear  esc
```

```text
Callouts (40x9, 0-based):
1. r2 c0-c1         ASCII cursor and pick -- `>` and `*`; without colour the fill is reverse video, the bar cell excepted
2. r2 c19-c24       ASCII dot -- `*` before the status text
3. r7 c13-c33       ASCII keys -- keycaps draw as their spelled names, a chord joined by a hyphen
4. r8 c0-c18        ASCII buttons -- brackets; `repeat` has no ASCII form, so its icon drops
```

### bulk-step-1

After ↓ twice from the `bulk` state: the cursor passes the picked `web` and lands on `api`, which is not picked. The cursor row carries the bar and the fill without the member mark; the picked rows keep the mark and the fill.

```wireframe 80x8 id=bulk-step-1-80
   Service ↓                                               Status        Updated
────────────────────────────────────────────────────────────────────────────────
 ● billing                                                 ● live         4m 12s
 ● web                                                     ● degraded        18m
▌  api                                                     ● live          1h 2m
   worker                                                  ● down             3d
────────────────────────────────────────────────────────────────────────────────
2 selected ·  space  picks,  ⌘A  all  ▐↻ Restart▌  ▐Delete▌  Hold    Clear  esc
```

```text
── chars ──
   Service ↓                                               Status        Updated
────────────────────────────────────────────────────────────────────────────────
 ● billing                                                 ● live         4m 12s
 ● web                                                     ● degraded        18m
▌  api                                                     ● live          1h 2m
   worker                                                  ● down             3d
────────────────────────────────────────────────────────────────────────────────
2 selected ·  space  picks,  ⌘A  all  ▐↻ Restart▌  ▐Delete▌  Hold    Clear  esc
── style ──
...aaaaaaa.b...............................................cccccc........ccccccc
dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd
.efgggggggfffffffffffffffffffffffffffffffffffffffffffffffffhfggggfffffffffgggggg
.efgggfffffffffffffffffffffffffffffffffffffffffffffffffffffifggggggggffffffffggg
bffgggfffffffffffffffffffffffffffffffffffffffffffffffffffffhfggggffffffffffggggg
...jjjjjj..................................................j.jjjj.............jj
dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd
k.kkkkkkkk.c.lllllll.cccccc.llll.ccc..mnnnnnnnnnm..oppppppo..jjjj....qqqqq.lllll
── legend ──
a  fg=accent bold -- the sorted column's header label
b  fg=accent -- `selection.bar` while focused, the sort arrow
c  fg=secondary -- header labels, the hint
d  fg=border -- the rules
e  fg=accent bg=selection.fill -- `selection.member` on a picked row
f  bg=selection.fill -- the cursor and picked rows: the fill starts after the bar; each cell keeps its own role
g  fg=primary bg=selection.fill
h  fg=success bg=selection.fill
i  fg=warning bg=selection.fill
j  fg=disabled -- a disabled row, a disabled button
k  fg=primary bold -- the selection count
l  fg=primary bg=surface -- a keycap
m  fg=faint(accent)
n  fg=accent bg=faint(accent)
o  fg=faint(destructive)
p  fg=destructive bg=faint(destructive)
q  fg=primary -- cell text
```

```text
Callouts (80x8, 0-based):
1. r2-r3 c1         Picked rows -- `selection.member` (`●`) and the fill, no bar
2. r4 c0            Cursor on an unpicked row -- `selection.bar` (`▌`), a blank where the mark would be, and the fill
3. r4 c59           Status dot -- the same `●` as the pick mark, told apart by its column and its tone
```

```wireframe 40x9 id=bulk-step-1-40
   Service ↓       Status        Updated
────────────────────────────────────────
 ● billing         ● live         4m 12s
 ● web             ● degraded        18m
▌  api             ● live          1h 2m
   worker          ● down             3d
────────────────────────────────────────
2 selected ·  space  picks,  ⌘A  all
▐↻ Restart▌  ▐Delete▌  Hold  Clear  esc
```

```text
Callouts (40x9, 0-based):
1. r4               Narrow -- the cursor keeps its bar and fill, and the picks their marks, at every width
```

### bar

Several rows to pick in the `bar` style: the picked row carries the member mark and the fill, the cursor on it, the table sorted by `Updated` descending, and a protected first row that is disabled. The status cells are text with a dot or an icon.

```wireframe 80x9 id=bar-80
   Branch                                                 Status       ↓ Updated
────────────────────────────────────────────────────────────────────────────────
   main                                                   ⚿ protected         2d
   feature/photo-resize-for-large-galleries               ● ahead 3          12m
   fix/price-rounding                                     ● merged            1h
▌● chore/bump-deps                                        ● behind 1          3h
────────────────────────────────────────────────────────────────────────────────
1 selected ·  ⏎  opens the chosen row
▐⑂ Merge▌  ▐Delete  ⌦▌  Rebase                                       Clear  esc
```

```text
── chars ──
   Branch                                                 Status       ↓ Updated
────────────────────────────────────────────────────────────────────────────────
   main                                                   ⚿ protected         2d
   feature/photo-resize-for-large-galleries               ● ahead 3          12m
   fix/price-rounding                                     ● merged            1h
▌● chore/bump-deps                                        ● behind 1          3h
────────────────────────────────────────────────────────────────────────────────
1 selected ·  ⏎  opens the chosen row
▐⑂ Merge▌  ▐Delete  ⌦▌  Rebase                                       Clear  esc
── style ──
...aaaaaa.................................................aaaaaa.......b.ccccccc
dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd
...eeee...................................................e.eeeeeeeee.........ee
...ffffffffffffffffffffffffffffffffffffffff...............g.fffff.f..........fff
...ffffffffffffffffff.....................................h.ffffff............ff
bijkkkkkkkkkkkkkkkjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjljkkkkkkkkjjjjjjjjjjkk
dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd
m.mmmmmmmm.a.nnn.aaaaa.aaa.aaaaaa.aaa
opppppppo..qrrrrrrrrrq..eeeeee.......................................fffff.nnnnn
── legend ──
a  fg=secondary -- header labels, the hint
b  fg=accent -- `selection.bar` while focused, the sort arrow
c  fg=accent bold -- the sorted column's header label
d  fg=border -- the rules
e  fg=disabled -- a disabled row, a disabled button
f  fg=primary -- cell text
g  fg=info
h  fg=success
i  fg=accent bg=selection.fill -- `selection.member` on a picked row
j  bg=selection.fill -- the cursor and picked rows: the fill starts after the bar; each cell keeps its own role
k  fg=primary bg=selection.fill
l  fg=warning bg=selection.fill
m  fg=primary bold -- the selection count
n  fg=primary bg=surface -- a keycap
o  fg=faint(accent)
p  fg=accent bg=faint(accent)
q  fg=faint(destructive)
r  fg=destructive bg=faint(destructive)
```

```text
Callouts (80x9, 0-based):
1. r0 c71-c79       Sorted end-aligned header -- `↓` before the label, so the label keeps its place sorted or not
2. r2               Disabled row -- `main`, with `lock` (`⚿`) and its text in `disabled`
3. r3 c58-c66       Text with a dot -- `info`
4. r4 c58-c65       Text with a dot -- `success`, not a badge
5. r5 c0-c1         Cursor on a picked row -- `selection.bar` (`▌`) and `selection.member` (`●`) on the fill
6. r7 c13-c15       Hint key -- the program's `Enter` drawn as a `⏎` keycap; the table also binds Enter, to `activate`
7. r8 c11-c21       Danger button with a key -- `delete` draws as `⌦`; the button binds it
8. r8 c69-c78       Clear -- at the right end of the buttons' row
```

```wireframe 40x10 id=bar-40
   Branch                      ↓ Updated
────────────────────────────────────────
   main                               2d
   …esize-for-large-galleries        12m
   fix/price-rounding                 1h
▌● chore/bump-deps                    3h
────────────────────────────────────────
1 selected ·  ⏎  opens the chosen row
▐⑂ Merge▌  ▐Delete  ⌦▌  Rebase
                             Clear  esc
```

```text
Callouts (40x10, 0-based):
1. r0               Narrow -- `Status` (5) hides; `Branch` (9) and `Updated` (7) stay
2. r3 c3-c28        Start truncation -- the branch keeps its end, `…` marks the cut
3. r8-r9            The buttons fill one row, so `Clear` takes the next, at the right edge
```

### preview-selectable

The preview of a selectable table, unfocused: a dot in every name, badges, a sparkline, a default button, and a disabled row with only two cells.

```wireframe 80x5 id=preview-selectable-80
  Service                              State         p95  Latency
────────────────────────────────────────────────────────────────────────────────
  ● booking-api                        ▐live▌     182 ms  ▃▆▁█▃
▌ ● billing                            ▐waiting▌   96 ms  ▁▂▄█      ▐Promote  p▌
  ● worker                             ▐down▌
```

```text
Callouts (80x5, 0-based):
1. r3               Selected row, unfocused -- `selection.bar` in `secondary` and the `selection.inactive` fill
2. r3 c68-c79       Default button -- `accent` on its faint chip, with its key, which the button binds while its row is selected
3. r4               Missing cells -- a row without a cell for a column leaves it blank
```

```wireframe 40x5 id=preview-selectable-40
  Service              p95
────────────────────────────────────────
  ● booking-api     182 ms
▌ ● billing          96 ms  ▐Promote  p▌
  ● worker
```

```text
Callouts (40x5, 0-based):
1. r0               Narrow -- `Latency` (1) and `State` (6) hide
```

### preview-multi

The preview of a table to pick from, unfocused, in the `check` style, with columns that carry no priority: every column counts as priority `0`.

```wireframe 80x7 id=preview-multi-80
   Service ↓                                               Status        Updated
────────────────────────────────────────────────────────────────────────────────
▌● web                                                     ● degraded        18m
 ● billing                                                 ● live             4m
   api                                                     ● live             1h
────────────────────────────────────────────────────────────────────────────────
2 selected ·  space  picks  ▐↻ Restart▌  ▐Delete▌                    Clear  esc
```

```text
Callouts (80x7, 0-based):
1. r2 c0            Cursor, unfocused -- `selection.bar` in `secondary`; the picked rows take the `selection.inactive` fill
2. r3 c1            Picked row -- `selection.member` (`●`) in `accent`, no bar
3. r6               Selection bar -- count, hint, two buttons, and `Clear` on one row
```

```wireframe 40x8 id=preview-multi-40
   Service ↓       Status        Updated
────────────────────────────────────────
▌● web             ● degraded        18m
 ● billing         ● live             4m
   api             ● live             1h
────────────────────────────────────────
2 selected ·  space  picks
▐↻ Restart▌  ▐Delete▌        Clear  esc
```

```text
Callouts (40x8, 0-based):
1. r0               Narrow -- nothing hides: the three columns fit at 40
2. r6-r7            The bar breaks after the hint
```

### preview-hotkeys

omp's hotkeys table: keys as keycaps in a fixed column, the action in a growing one.

```wireframe 80x4 id=preview-hotkeys-80
Key        Action
────────────────────────────────────────────────────────────────────────────────
 ⌥←   ⌥→   Move by word
 ⏎         Send message
```

```text
Callouts (80x4, 0-based):
1. r2 c0-c8         Key spans -- `alt+left` and `alt+right` as keycaps (`⌥←`, `⌥→`) with a dimmed space between
2. r3 c0-c2         `enter` as `⏎`
```

```wireframe 40x4 id=preview-hotkeys-40
Key        Action
────────────────────────────────────────
 ⌥←   ⌥→   Move by word
 ⏎         Send message
```

```text
Callouts (40x4, 0-based):
1. r2-r3            Narrow -- identical: the key column keeps its natural width, the action column takes the rest
```

### scrolled

The `pick` state in a frame four lines high: two of its four rows show under the header, and the scroll mark stands in the last column beside them.

```wireframe 80x4 id=scrolled-80
  Service                   State      Version     p95  Latency
────────────────────────────────────────────────────────────────────────────────
  ● booking-api             ▐live▌     1.4.2    182 ms  ▅▇▇█▇                  █
▌ ● billing                 ▐waiting▌  2.0.0     96 ms  ▁▁▅▁█     ▐Promote  p▌ │
```

```text
Callouts (80x4, 0-based):
1. r2-r3 c79        Scroll mark -- a 1-row `█` thumb in `accent` at the top of a 2-row `│` track in `border`: two of four rows in view, from the first
2. r0-r1            Header -- the columns are laid out at 78 cells, so `State` starts two cells sooner than in `pick-80`; the rule keeps the full width
3. r3 c78           Selected row -- the row's own last cell, blank, which the fill runs through up to the mark
```

```wireframe 40x4 id=scrolled-40
  Service            p95
────────────────────────────────────────
  ● booking-api   182 ms               █
▌ ● billing        96 ms  ▐Promote  p▌ │
```

```text
Callouts (40x4, 0-based):
1. r2-r3 c39        Scroll mark -- the same thumb and track at 40 columns
```

### scrolled-away

The `scrolled` state after one turn of the wheel down: the rows scroll to the last two, clamped, and `billing` stays selected out of view. Nothing marks the selection; the next key that moves it brings the rows back to it.

```wireframe 80x4 id=scrolled-away-80
  Service                   State      Version     p95  Latency
────────────────────────────────────────────────────────────────────────────────
  ● ☐ legacy                ▐waiting▌  0.9.8    340 ms  ▅▅▅▅▅        ▐Promote▌ │
  ● worker                  ▐down▌     1.4.2         -  ▁▁▁▁▁                  █
```

```text
Callouts (80x4, 0-based):
1. r2-r3            Rows -- `legacy` and `worker`, the last two; the selected `billing` is above them, out of view
2. r3 c79           Scroll mark -- the thumb at the end of the track
```

```wireframe 40x4 id=scrolled-away-40
  Service            p95
────────────────────────────────────────
  ● ☐ legacy      340 ms     ▐Promote▌ │
  ● worker             -               █
```

```text
Callouts (40x4, 0-based):
1. r2-r3 c39        Scroll mark -- the same at 40 columns
```

## Key table

The table takes focus when it is `selectable` or `multi`; the keys below reach it while it is focused. One view has focus whenever any view on screen takes it, so a table that is the first view to take focus, or that `prefersDefaultFocus()` marks, has focus from launch ([focus and key routing](../../spec/phase-4/slice-04-focus-and-key-routing.md)). It translates them into the reference's events and never writes `selected` or `picked` itself: a move sends `select`, and the bar follows once the program sets `selected`. Disabled rows are skipped. A key that moves the cursor or acts on its row scrolls the rows to show the cursor (see [Scrolling](#scrolling)). The table declares a key only for an event the program reads, as a disabled button declares no key: on a `selectable` table the keys that move need an `onSelect` handler, Enter needs `onActivate`, Space needs `onChange`, and a button's key needs `onAction`; a key with no handler goes on to the program and the key legend does not list it. The table draws two kinds of key: a key on a button cell or a bar button is bound by that button, and a key in the `hint` is the program's, which the hint only names. The key legend lists ↑ and ↓ as `move` and PgUp and PgDn as `page`; Home, End, `j`, `k`, `g` and `G` are not listed, since `move` stands for them. The letters move as the arrows do: while the table has focus and its moves are declared, a program's key of the same letter does not run and a button's key of the same letter loses to the move. While another view has focus the letter goes on to the program.

| Key                                 | Precondition                                                                                                                                        | Effect                                                                                                                                                                                                                                         | Consumed |
| ----------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| ↓, ↑, `j`, `k`                      | `selectable`, `onSelect` set, an enabled row after or before the cursor                                                                             | sends `select` for the next or the previous enabled row                                                                                                                                                                                        | yes      |
| ↓, ↑, `j`, `k`                      | `multi` and not `selectable`, an enabled row after or before                                                                                        | moves the kind's own cursor to the next or the previous enabled row, no event                                                                                                                                                                  | yes      |
| ↓, ↑, `j`, `k`, Home, End, `g`, `G` | `onSelect` set or not `selectable`, no enabled row further that way, or the cursor already on the row asked for, and in view                        | none; the key goes on to the views around the table: a scroll view scrolls, the program hears it                                                                                                                                               | no       |
| ↓, ↑, `j`, `k`, Home, End, `g`, `G` | `onSelect` set or not `selectable`, no enabled row further that way, or the cursor already on the row asked for, and out of view                    | the rows scroll the least distance that shows the cursor                                                                                                                                                                                       | yes      |
| Home, End, `g`, `G`                 | `onSelect` set or not `selectable`, an enabled row                                                                                                  | as ↓ and ↑, to the first or the last enabled row                                                                                                                                                                                               | yes      |
| PgDn, PgUp                          | `onSelect` set or not `selectable`, the table laid out, an enabled row further that way, and for PgUp a cursor                                      | as ↓ and ↑, to the enabled row one view further, where a view is the rows of the table that show on screen (its frame cut by what clips it), at least one, clamped to the last or first; the rows scroll as many, so the cursor keeps its line | yes      |
| PgDn, PgUp                          | `onSelect` set or not `selectable`, the cursor on the last or the first enabled row and out of view                                                 | the rows scroll the least distance that shows the cursor                                                                                                                                                                                       | yes      |
| PgDn, PgUp                          | `onSelect` set or not `selectable`, the cursor on the last or the first enabled row and in view                                                     | none; the key goes on to the views around the table: a scroll view scrolls, the program hears it and can turn a [Pagination](pager.md)'s page when it loads a page at a time                                                                   | no       |
| Enter                               | the cursor on an enabled row, `onActivate` set                                                                                                      | sends `activate` for the cursor row                                                                                                                                                                                                            | yes      |
| Space                               | `multi`, `onChange` set, the cursor on an enabled row                                                                                               | sends `change` with the picks, the cursor row added or removed                                                                                                                                                                                 | yes      |
| Space                               | not `multi`, or no `onChange`                                                                                                                       | none                                                                                                                                                                                                                                           | no       |
| a button cell's key                 | the cell's row is the cursor row, its column is drawn at the table's width and shows on screen at least in part, the button enabled, `onAction` set | the button's `act` is sent as `action`, naming the row in `item`                                                                                                                                                                               | yes      |
| a bar button's key                  | rows picked, the button enabled, `onAction` set                                                                                                     | the button's `act` is sent as `action`, naming the picks in `value`                                                                                                                                                                            | yes      |
| Esc                                 | always                                                                                                                                              | none; the `esc` keycap beside `Clear` is a hint, and the program clears `picked` on Esc                                                                                                                                                        | no       |
| Tab, Shift-Tab                      | always                                                                                                                                              | none; focus moves to the next or the previous stop                                                                                                                                                                                             | no       |
| other keys                          | always                                                                                                                                              | none; they go on to the program, such as the keys a `hint` names                                                                                                                                                                               | no       |

### A table of a program

`Table(data, selection:) { TableColumn(…) }` is the same kind over the program's own values. The binding says what the rows do: the id of one row is `selectable`, a set of ids `multi`, and none leaves rows to read, or with `onActivate(_:)` a cursor of the table's own. Every id is told to the program at once, and the cells are read from the data row by row, only those in view when they are drawn. The widths come from all the rows and are kept until the data changes.

- **Heads.** A table given `sortOrder(_:)` whose columns `sortable(by:)` can sort takes the keys on its heads. Up from the first row goes to the sorted head, or the first that sorts; Up held stops there. Left and Right move along the heads that sort and show, and go on to the views around the table at either end, as Up does. Enter and Space sort, Down goes back to the rows, and focus that leaves the table takes the keys back to them. The head with the keys draws as the cursor row does, the bar in the gap before it and the fill behind it, and the row keeps its unfocused look meanwhile. The arrow is the program's and turns once it sorts. Where the wanted head has no room, the keys are on the nearest that has, and it is the one drawn.
- **Esc.** Empties the set of picks, as Clear does, with the ids that have no row; with none it goes on to the program.
- **Rows only read.** Where they overflow, ↑, ↓, PgUp, PgDn, Home and End scroll them. Where they fit, the keys start on the heads, and a table without heads that sort takes no focus.
- **A row that leaves.** When the selected row leaves the data, the enabled row in its place is chosen, or the last one before it, and told once.
- **Picks of rows that left.** They stay in the program's set, and a pick never drops them: a filter that hides a row does not unpick it. The bar shows while the set holds anything, with the count of all of it, since its buttons act on all of it. A program takes out the ids of the rows it deletes.
- **A constant binding.** The selection, the picks or the sort is drawn and takes no key or press; the rows still scroll, and the buttons of the current row and the bar keep their keys. The bar draws no Clear.
- **Acting once.** A press that presses a button, activates a row or clears the picks acts once: the repeats of the key and the rest of a multiple click do nothing more, whatever row is under them by then. The rest of a click that opened the bar presses none of its buttons. A held Enter can still act twice: see [Held keys and double clicks](../guide.md#held-keys-and-double-clicks).
- **Whose key it is.** The arrows, Home, End, PgUp, PgDn, Enter, Space and Esc are the table's. A button's letter wins over `h`, `j`, `k`, `l`, `g` and `G`, and a button of the current row over one of the bar, which then draws no key.
- **Buttons.** A cell's and the bar's are the program's own [`Button`](button.md), each with its action. `rowDisabled(_:)` takes no reason, since the table draws none.

## Mouse table

| Event        | Region        | Precondition                       | Effect                                                                                                                                                                                            | Consumed |
| ------------ | ------------- | ---------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| click        | Row           | `selectable`, not `multi`, enabled | focuses the table and sends `select` for the row when it is not the `selected` row; under [`.firstPress`](../guide.md#activating-a-row), its release on the same row then sends `activate` for it | yes      |
| click        | Row           | `multi`, enabled                   | focuses the table and sends `change` with the row picked or unpicked; on a table also `selectable`, then `select`                                                                                 | yes      |
| shift-click  | Row           | `multi`, enabled                   | sends `change`, picking all the enabled rows from the last one clicked through this one                                                                                                           | yes      |
| double-click | Row           | `selectable` or `multi`, enabled   | sends `activate` for the row, unless the table is `selectable`, not `multi`, under `.firstPress`; the second click of the pair does not toggle the pick; a third click or later does nothing      | yes      |
| right-click  | Row           | enabled                            | opens the row's menu; an item sends `action` with the item and the row, and `Copy row` copies the row's text                                                                                      | yes      |
| click        | Disabled row  | always                             | none                                                                                                                                                                                              | no       |
| wheel-down   | Rows          | the rows overflow the frame        | scrolls the rows three down, clamped to the last; the cursor stays                                                                                                                                | yes      |
| wheel-up     | Rows          | the rows overflow the frame        | scrolls the rows three up, clamped to the first; the cursor stays                                                                                                                                 | yes      |
| wheel-down   | Rows          | the rows fit the frame             | none; the wheel goes on to the view behind                                                                                                                                                        | no       |
| wheel-up     | Rows          | the rows fit the frame             | none; the wheel goes on to the view behind                                                                                                                                                        | no       |
| click        | Sortable head | always                             | sends `action` `sort` with the column and a direction, ascending unless the column is already sorted that way, in which case descending; the head's arrow turns when the program states that sort | yes      |
| click        | Button cell   | the button enabled                 | the button's `act` is sent as `action`, naming the row in `item`; the row is not selected                                                                                                         | yes      |
| click        | Button cell   | the button disabled                | none; the row is neither chosen nor activated                                                                                                                                                     | yes      |
| click        | Bar buttons   | the button enabled                 | the button's `act` is sent as `action`, naming the picks in `value`                                                                                                                               | yes      |
| click        | Clear         | rows picked                        | sends `change` with `{}`                                                                                                                                                                          | yes      |
| move         | Row           | `selectable` or `multi`, enabled   | the `hover` fill behind the row; where fills do not draw, the row's first text underlines; sends nothing                                                                                          | no       |

A press chooses a row and sorts by a head; activating a row follows [Activating a row](../guide.md#activating-a-row). A button cell, a bar button and Clear act on the release, when it lands on the button that was pressed: the same row and column, or the same place in the bar, with the same act. A press on one let go anywhere else does nothing, and its row is neither chosen nor activated ([Letting go on a button](../guide.md#letting-go-on-a-button)).

The `right-click` row is specified and not yet built (see Left out): the cells draw no row menu. The cursor row and a picked row keep their fill under the pointer. A key or a paste takes the hover away until the pointer next moves, presses, drags or turns its wheel ([Hover](../../spec/phase-4/slice-05-mouse-and-hit-testing.md#hover)). A row stays lit while the pointer is over its own button, which draws no hover look of its own. The rows of a table that is neither `selectable` nor `multi` take no press, so they show no hover and the table asks for none of the pointer's movements. [`hoverEffectDisabled(_:)`](../tokens.md#fill-roles) on the table or a view around it turns the look off, and with it the request for the pointer's movements.

## Colour

| Part                                  | Role                                                                                             |
| ------------------------------------- | ------------------------------------------------------------------------------------------------ |
| cursor row, focused                   | `selection.bar` in `accent`, then `selection.fill`                                               |
| cursor row, not focused               | `selection.bar` in `secondary`, then `selection.inactive`                                        |
| disabled row                          | `disabled` for every cell, badges without their fill; a button as a disabled button              |
| disabled button                       | brackets and label in `disabled`, no fill; a quiet one is its label in `disabled`, no brackets   |
| empty text, hint, `·`                 | `secondary`                                                                                      |
| header labels                         | `secondary`                                                                                      |
| keycaps                               | `primary` on `surface`                                                                           |
| picked row                            | `selection.member` in `accent`, then `selection.fill`, or `selection.inactive` while not focused |
| rules, meter tracks                   | `border`                                                                                         |
| selection count                       | `primary`, bold                                                                                  |
| sorted head and its arrow             | `accent`, the head bold                                                                          |
| text, dots, icons, sparklines, meters | the cell's tone; untoned text `primary`, untoned glyphs `accent`                                 |

A table's button chips follow the button's rule for a fill: where the chip has none, as without colour or in the light `slots` tier, `[` and `]` stand in the label's ink where the half blocks would.

## Degradation

- ASCII: the rules are `-`, the bar `>`, the member mark `*`, the sort arrows `^` and `v`, the truncation mark `~`, the divider `·` as `|`, meters `=` on `-`, sparklines the steps `_,-:+*#@` of a [`Chart`](chart.md), button caps brackets, keycaps their spelled names, and icons their ASCII forms from the [icon catalog](../tokens.md#icon-catalog); an icon with none drops with its blank.
- Hover: where fills do not draw, the row's first text is underlined instead of filled.
- `NO_COLOR`: the selection fill is reverse video, the bar cell excepted, so the cursor and picked rows still stand out; the bar, the member mark and the sort arrow carry cursor, picks and sort without hue. Tones lose their hue; badges keep their words and meters their level marks.

## Open questions

- **Boxes for the `check` style.** The reference's `check` style draws a column of checkboxes and a tri-state header box that picks all or none; this page draws `selection.member` in both styles. The boxes of a [Toggle](../widgets/toggle.md) are for answers in a form. Beside a status dot the pick mark `●` differs from the dot only by its column once colour is gone, as in the `bulk` state's rows. The alternative draws `[✓]`, `[ ]` and `[-]` in the gutter and adds the header box click (owner to weigh).
- **Keys beyond the reference.** The reference leaves a table's keys to the program; in a terminal the table must be reachable by keyboard, so it binds the moves, Enter and Space and sends the reference's events for them.
