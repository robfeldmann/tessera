---
kind: view
status: wireframed
wire: table
swift: Table
page: Data
group: data
milestone: 2
cells: fallback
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

TSP reference: `elements/data.md#table`.

## Anatomy

From the top: the header row, a `─` rule in `border`, one row per item, and, while rows are picked, a second rule and the selection bar. Rows are one line high and cells never wrap. Columns sit two cells apart: the column gap is 2 cells, and it is not configurable.

- **Gutter.** A table that is `selectable`, has a `selected` row, or picks rows in the `bar` variant keeps two cells on the left: `▌` and a blank on the selected or picked row, blank elsewhere. In the `check` variant the gutter holds the box instead: `☑`, `☐`, or on the header row `⊟` for some.
- **Header.** Each head in `secondary`, aligned like its column. The sorted column's head is bold in `accent` and followed by `↑` (ascending) or `↓` (descending). A sortable head always keeps the two cells its arrow needs, so sorting never shifts a column.
- **Rows.** Each cell aligned at the start, the centre or the end of its column. A selected or picked row draws a `faint(accent)` fill behind its cells. A disabled row draws every cell in `disabled` and sends nothing.
- **Selection bar.** Under the rule: the count, bold; a `·` and the hint in `secondary`; the bar's buttons two cells apart; and `Clear` with an `esc` keycap at the right end. When the bar is wider than the table it breaks after the hint, and again before `Clear` if the buttons fill their row.
- **Empty.** With no rows, the empty text in `secondary` stands centred under the rule.

## Sizing

Columns are sized by one rule, and one answer holds for every row. A column's natural width is the widest of its head and its cells. A text cell is its text; a badge is its label and two caps; a button is its label, icon, key and caps; a meter or sparkline is 8 cells, and a meter past a threshold adds a blank and its level mark.

1. **Hide.** While the natural widths, the gaps and the gutter are wider than the table, the column with the lowest `priority` hides whole (a column without one is `0`; of equal priorities the rightmost hides first), until the rest fit or one column is left. In this test a `grow` column counts as at most 24 cells.
2. **Grow.** Width left over goes to the `grow` columns in proportion to their `grow` values. A meter or sparkline in a `grow` column fills it. Without a `grow` column every column keeps its natural width and the rest of the row is blank; the rules still span the full width.
3. **Shrink.** When the columns that stay are still too wide, the `grow` columns give up width first, each down to 24 cells, then every column shrinks in proportion. A cell cut short truncates per its column's `truncation`: at the end, the start or the middle, marked with `…`.

`TableColumn` carries `priority`, `grow`, `alignment`, `truncation`, `monospaced` and `sortable`. It has no width, minimum, maximum, percentage or line limit.

## Cells

| Cell               | Draws                                                                                                                    |
| ------------------ | ------------------------------------------------------------------------------------------------------------------------ |
| text               | the text or its spans; first a `dot` (`●` in its tone) and an `icon`, each followed by a blank                           |
| text with a `tone` | the icon and the text in the tone's role                                                                                 |
| `badge`            | a solid [`Badge`](badge.md) chip in its tone                                                                             |
| `button`           | a small [`Button`](button.md) with its variant, icon and key                                                             |
| `spark`            | one bar of `▁`…`█` per value, scaled between `min` and `max` (the values' own range when unset), in its tone or `accent` |
| `meter`            | a small [`Meter`](meter.md) bar: fill, hatched parts, level mark and unknown track as the meter page draws them          |

A cell's `help` is its tooltip, as are a row's `help` and its disabled `reason`; cells draw none of them.

## Key table

The table takes focus when it is `selectable` or `multi`. Focus shows in the selection: while the table is focused the selection bar is `accent` and the fill `faint(accent)` (`selection.fill`); otherwise the bar is `secondary` and the fill `fill16` (`selection.inactive`). In a `multi` table the cursor row's text draws bold in `focus` while the table is focused; the cursor row is view state the table keeps, not a prop. The wireframes below draw a focused table.

| Input                 | Single (`selectable`)             | Several (`multi`)                       |
| --------------------- | --------------------------------- | --------------------------------------- |
| `↑` `↓`               | select the row above or below     | move the cursor                         |
| `⏎`                   | activate the selected row         | activate the cursor row                 |
| `space`               | --                                | pick or unpick the cursor row           |
| `⌘A`                  | --                                | pick every enabled row                  |
| `esc`                 | --                                | clear the picks                         |
| click a row           | select it                         | pick or unpick it                       |
| shift-click a row     | --                                | pick the range from the last picked row |
| double-click a row    | activate it                       | activate it                             |
| click the header box  | --                                | pick all, or none when all are picked   |
| click a sortable head | sort by it                        | sort by it                              |
| click a button cell   | the button's action, for that row | the same                                |
| right-click a row     | open its menu                     | the same                                |

Disabled rows are skipped by the arrows and take no clicks. Sorting by the column already sorted flips its direction; another column starts ascending. Hovering a row draws the `hover` fill behind it; where fills do not draw, the row's first text is underlined instead.

## Events

| Event      | When                       | Value                                                       |
| ---------- | -------------------------- | ----------------------------------------------------------- |
| `action`   | a bar button is pressed    | the button's `act` and the picks                            |
| `action`   | a button cell is pressed   | the button's `act` and the row                              |
| `action`   | a menu item is chosen      | the item and the row                                        |
| `action`   | a sortable head is clicked | `sort` with the column and the new direction                |
| `activate` | a row is activated         | the row                                                     |
| `change`   | the picks change           | the picks, in the order they were picked; `{}` from `Clear` |
| `select`   | a row is selected          | the row                                                     |

Every row menu ends with `Copy row`, which the table handles itself.

## States

The catalogue's states, drawn at 80 and at 40 columns at their natural height. Icons draw their Unicode glyphs from the [icon catalog](../tokens.md#icon-catalog). Buttons, badges and keycaps draw as their own pages draw them.

### pods

Three pods with a middle-truncating name, a sortable CPU column sorted ascending, and a growing memory column of meters whose thresholds are `0.7` and `0.9`. The program sorts the rows; the table draws them as given and marks the sorted header.

```wireframe 80x5 id=pods-80
Pod                                          CPU ↑  Memory
────────────────────────────────────────────────────────────────────────────────
api-7d9f8c6b5-x2kqp                           120m  ━━━━━━━━━━━━────────────────
worker-5c8d7f9b4-m7lzt                        860m  ━━━━━━━━━━━━━━━━━━━━────── ⚠
scheduler-6b9c4d8f7-qq8rn                      35m  ━━━━━━━━━━━━━━━━━━━━━━━━── ✘
```

```text
── chars ──
Pod                                          CPU ↑  Memory
────────────────────────────────────────────────────────────────────────────────
api-7d9f8c6b5-x2kqp                           120m  ━━━━━━━━━━━━────────────────
worker-5c8d7f9b4-m7lzt                        860m  ━━━━━━━━━━━━━━━━━━━━────── ⚠
scheduler-6b9c4d8f7-qq8rn                      35m  ━━━━━━━━━━━━━━━━━━━━━━━━── ✘
── style ──
aaa..........................................bbb.c..aaaaaa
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
api-7d9f8c6b5-x2kqp         ━━━━━───────
worker-5c8d7f9b4-m7lzt      ━━━━━━━━── ⚠
scheduler-6b9c4d8f7-qq8rn   ━━━━━━━━━─ ✘
```

```text
Callouts (40x5, 0-based):
1. r0               Narrow -- `CPU` (priority 1) is the lowest priority and hides first; `Pod` (3) and `Memory` (2) stay
2. r2-r4 c0-c24     Name -- the growing name column keeps its full text; at 40 columns it still fits, so the middle truncation never shows
```

### text

Every kind of cell: text with a dot, with an icon and a tone, and with a strong span; badges in a centred column; buttons in an end-aligned column; sparklines; and stacked, toned and unknown meters. The second row is disabled.

```wireframe 80x5 id=text-80 waits=button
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
13. r3               Disabled row -- every cell in `disabled`, badges without their fill; it sends nothing
```

```wireframe 40x5 id=text-40 waits=button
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

```wireframe 80x6 id=pick-80 waits=button
  Service                     State      Version     p95  Latency
────────────────────────────────────────────────────────────────────────────────
  ● api-gateway               ▐live▌     1.4.2    182 ms  ▅▇▇█▇
▌ ● billing                   ▐waiting▌  2.0.0     96 ms  ▁▁▅▁█     ▐Promote  p▌
  ● ☐ legacy                  ▐waiting▌  0.9.8    340 ms  ▅▅▅▅▅        ▐Promote▌
  ● worker                    ▐down▌     1.4.2         -  ▁▁▁▁▁
```

```text
── chars ──
  Service                     State      Version     p95  Latency
────────────────────────────────────────────────────────────────────────────────
  ● api-gateway               ▐live▌     1.4.2    182 ms  ▅▇▇█▇
▌ ● billing                   ▐waiting▌  2.0.0     96 ms  ▁▁▅▁█     ▐Promote  p▌
  ● ☐ legacy                  ▐waiting▌  0.9.8    340 ms  ▅▅▅▅▅        ▐Promote▌
  ● worker                    ▐down▌     1.4.2         -  ▁▁▁▁▁
── style ──
..aaaaaaa.....................aaaaa......aaaaaaa.....aaa..aaaaaaa
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
..c.ddddddddddd...............ceeeec.....ddddd....ddd.dd..fffff
f.ghiiiiiiihhhhhhhhhhhhhhhhhhhgjjjjjjjghhiiiiihhhhhiiiiihhggggghhhhhkllllllllllk
..a.f.dddddd..................mjjjjjjjm..ddddd....ddd.dd..aaaaa........nkkkkkkkn
..o.oooooo....................oooooo.....ooooo.........o..ooooo
── legend ──
a  fg=secondary -- header labels, muted text, the empty text, the hint
b  fg=border -- the rules and meter tracks
c  fg=success
d  fg=primary -- cell text
e  fg=contrast bg=success bold
f  fg=accent -- sort arrow, selection bar, checked box, untoned spark and icon
g  fg=pending bg=faint(accent)
h  bg=faint(accent) -- the selected or picked row's fill
i  fg=primary bg=faint(accent)
j  fg=contrast bg=pending bold
k  fg=accent bg=faint(accent)
l  fg=contrast bg=accent bold
m  fg=pending
n  fg=faint(accent)
o  fg=disabled -- a disabled row
```

```text
Callouts (80x6, 0-based):
1. r0 c0-c1         Gutter -- the header row keeps the gutter blank
2. r3 c0            Selection bar -- `▌` in `accent` beside the selected row
3. r3 c2-c79        Selection fill -- `faint(accent)` behind the row; each cell keeps its own colours
4. r4 c2-c11        Dot and icon -- a `muted` dot, then `box` (`☐`) in `accent`
5. r0 c53-c55       End-aligned head -- the head lines up with the figures under it
6. r0 c68-c79       Unlabelled column -- the action column has no head
7. r5               Disabled row -- `worker` in `disabled`; it cannot be selected
```

```wireframe 40x6 id=pick-40 waits=button
  Service              p95
────────────────────────────────────────
  ● api-gateway     182 ms
▌ ● billing          96 ms  ▐Promote  p▌
  ● ☐ legacy        340 ms     ▐Promote▌
  ● worker               -
```

```text
Callouts (40x6, 0-based):
1. r0               Narrow -- `Latency` (1), `Version` (2) and `State` (6) hide; the name, `p95` (7) and the action (8) stay
2. r3               The selected row keeps its bar and fill at every width
```

### empty

A table with one column and no rows. The empty text stands under the header rule.

```wireframe 80x3 id=empty-80
Service
────────────────────────────────────────────────────────────────────────────────
                         No services match this filter
```

```text
Callouts (80x3, 0-based):
1. r0               Header -- the head draws even with no rows, so the reader still knows what the table holds
2. r2 c25-c53       Empty text -- `secondary`, centred in the table's width
```

```wireframe 40x3 id=empty-40
Service
────────────────────────────────────────
     No services match this filter
```

```text
Callouts (40x3, 0-based):
1. r2 c5-c33        Empty text -- centred; a text wider than the table truncates at its end
```

### bulk

Several rows to pick, in the default `check` variant: a leading box column, two rows picked, the table sorted by name descending, and the selection bar under the last row.

```wireframe 80x8 id=bulk-80 waits=button
⊟ Service ↓                                                Status        Updated
────────────────────────────────────────────────────────────────────────────────
☑ billing                                                  ▐live▌         4m 12s
☑ web                                                      ▐degraded▌        18m
☐ api                                                      ▐live▌          1h 2m
☐ worker                                                   ▐down▌             3d
────────────────────────────────────────────────────────────────────────────────
2 selected ·  space  picks,  ⌘A  all  ▐↻ Restart▌  ▐Delete▌  Hold    Clear  esc
```

```text
── chars ──
⊟ Service ↓                                                Status        Updated
────────────────────────────────────────────────────────────────────────────────
☑ billing                                                  ▐live▌         4m 12s
☑ web                                                      ▐degraded▌        18m
☐ api                                                      ▐live▌          1h 2m
☐ worker                                                   ▐down▌             3d
────────────────────────────────────────────────────────────────────────────────
2 selected ·  space  picks,  ⌘A  all  ▐↻ Restart▌  ▐Delete▌  Hold    Clear  esc
── style ──
a.bbbbbbb.a................................................cccccc........ccccccc
dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd
efgggggggffffffffffffffffffffffffffffffffffffffffffffffffffhiiiihfffffffffgggggg
efgggffffffffffffffffffffffffffffffffffffffffffffffffffffffjkkkkkkkkjffffffffggg
c.lll......................................................miiiim..........ll.ll
n.nnnnnn...................................................nnnnnn.............nn
dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd
o.oooooooo.c.ppppppp.cccccc.pppp.ccc..qeeeeeeeeeq..rssssssr..nnnn....lllll.pppp
── legend ──
a  fg=accent -- sort arrow, selection bar, checked box, untoned spark and icon
b  fg=accent bold -- the sorted column's header label
c  fg=secondary -- header labels, muted text, the empty text, the hint
d  fg=border -- the rules and meter tracks
e  fg=accent bg=faint(accent)
f  bg=faint(accent) -- the selected or picked row's fill
g  fg=primary bg=faint(accent)
h  fg=success bg=faint(accent)
i  fg=contrast bg=success bold
j  fg=warning bg=faint(accent)
k  fg=contrast bg=warning bold
l  fg=primary -- cell text
m  fg=success
n  fg=disabled -- a disabled row
o  fg=primary bold -- strong text, the selection count
p  fg=primary bg=surface -- a keycap
q  fg=faint(accent)
r  fg=faint(destructive)
s  fg=destructive bg=faint(destructive)
```

```text
Callouts (80x8, 0-based):
1. r0 c0            Header box -- `⊟` in `accent` while some enabled rows are picked, `☑` when all are, `☐` when none; a click picks all or none
2. r0 c2-c10        Sorted header -- `↓` for descending
3. r2-r3            Picked rows -- `☑` in `accent` and the `faint(accent)` fill
4. r4 c0            Unpicked box -- `☐` in `secondary`
5. r5               Disabled row -- `☐` and every cell in `disabled`; it cannot be picked
6. r6 c0-c79        Bar rule -- `─` in `border` between the rows and the selection bar
7. r7 c0-c9         Count -- the number picked, bold
8. r7 c11-c35       Hint -- after a `·`, in `secondary`; its `key` spans are keycaps
9. r7 c38-c64       Bar buttons -- a click sends the button's action with the picks; `Hold` is quiet and disabled
10. r7 c69-c78       Clear -- at the right end with its `esc` keycap; it clears the picks
```

```wireframe 40x9 id=bulk-40 waits=button
⊟ Service ↓        Status        Updated
────────────────────────────────────────
☑ billing          ▐live▌         4m 12s
☑ web              ▐degraded▌        18m
☐ api              ▐live▌          1h 2m
☐ worker           ▐down▌             3d
────────────────────────────────────────
2 selected ·  space  picks,  ⌘A  all
▐↻ Restart▌  ▐Delete▌  Hold  Clear  esc
```

```text
Callouts (40x9, 0-based):
1. r6-r7            Narrow -- the selection bar breaks after the hint: the count and hint on one row, the buttons and `Clear` on the next
```

### bar

Several rows to pick in the `bar` variant: no box column, the picked row marked with the selection bar and fill, the table sorted by `Updated` descending, and a protected first row that is disabled.

```wireframe 80x9 id=bar-80 waits=button
  Branch                                                  Status       Updated ↓
────────────────────────────────────────────────────────────────────────────────
  main                                                    ⚿ protected         2d
  feature/cache-warmup-for-large-monorepos                ● ahead 3          12m
  fix/login-redirect                                      ▐merged▌            1h
▌ chore/bump-deps                                         ● behind 1          3h
────────────────────────────────────────────────────────────────────────────────
1 selected · Enter opens the chosen row
▐⑂ Merge▌  ▐Delete  ⌦▌  Rebase                                       Clear  esc
```

```text
── chars ──
  Branch                                                  Status       Updated ↓
────────────────────────────────────────────────────────────────────────────────
  main                                                    ⚿ protected         2d
  feature/cache-warmup-for-large-monorepos                ● ahead 3          12m
  fix/login-redirect                                      ▐merged▌            1h
▌ chore/bump-deps                                         ● behind 1          3h
────────────────────────────────────────────────────────────────────────────────
1 selected · Enter opens the chosen row
▐⑂ Merge▌  ▐Delete  ⌦▌  Rebase                                       Clear  esc
── style ──
..aaaaaa..................................................aaaaaa.......bbbbbbb.c
dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd
..eeee....................................................e.eeeeeeeee.........ee
..ffffffffffffffffffffffffffffffffffffffff................g.fffff.f..........fff
..ffffffffffffffffff......................................hiiiiiih............ff
c.jjjjjjjjjjjjjjjkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkklkjjjjjjjjkkkkkkkkkkjj
dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd
m.mmmmmmmm.a.aaaaa.aaaaa.aaa.aaaaaa.aaa
nooooooon..pqqqqqqqqqp..eeeeee.......................................fffff.rrrr
── legend ──
a  fg=secondary -- header labels, muted text, the empty text, the hint
b  fg=accent bold -- the sorted column's header label
c  fg=accent -- sort arrow, selection bar, checked box, untoned spark and icon
d  fg=border -- the rules and meter tracks
e  fg=disabled -- a disabled row
f  fg=primary -- cell text
g  fg=info
h  fg=success
i  fg=contrast bg=success bold
j  fg=primary bg=faint(accent)
k  bg=faint(accent) -- the selected or picked row's fill
l  fg=warning bg=faint(accent)
m  fg=primary bold -- strong text, the selection count
n  fg=faint(accent)
o  fg=accent bg=faint(accent)
p  fg=faint(destructive)
q  fg=destructive bg=faint(destructive)
r  fg=primary bg=surface -- a keycap
```

```text
Callouts (80x9, 0-based):
1. r2               Disabled row -- `main`, with `lock` (`⚿`) and its text in `disabled`
2. r3 c58-c66       Text with a dot -- `info`
3. r5 c0            Picked row -- `▌` in `accent` and the `faint(accent)` fill, the same mark as a selected row
4. r0 c71-c79       Sorted header -- in `accent` with `↓`
5. r7               Count and hint -- the bar is too wide for one row at 80 columns, so it breaks after the hint
6. r8 c11-c21       Danger button with a key -- `delete` draws as `⌦`
7. r8 c69-c78       Clear -- at the right end of the buttons' row
```

```wireframe 40x10 id=bar-40 waits=button
  Branch                       Updated ↓
────────────────────────────────────────
  main                                2d
  …warmup-for-large-monorepos        12m
  fix/login-redirect                  1h
▌ chore/bump-deps                     3h
────────────────────────────────────────
1 selected · Enter opens the chosen row
▐⑂ Merge▌  ▐Delete  ⌦▌  Rebase
                             Clear  esc
```

```text
Callouts (40x10, 0-based):
1. r0               Narrow -- `Status` (5) hides; `Branch` (9) and `Updated` (7) stay
2. r3 c2-c28        Start truncation -- the branch keeps its end, `…` marks the cut
3. r8-r9            The buttons fill one row, so `Clear` takes the next, at the right edge
```

### preview-selectable

The preview of a selectable table: a dot in every name, badges, a sparkline, a default button, and a disabled row with only two cells.

```wireframe 80x5 id=preview-selectable-80 waits=button
  Service                              State         p95  Latency
────────────────────────────────────────────────────────────────────────────────
  ● api-gateway                        ▐live▌     182 ms  ▃▆▁█▃
▌ ● billing                            ▐waiting▌   96 ms  ▁▂▄█      ▐Promote  p▌
  ● worker                             ▐down▌
```

```text
Callouts (80x5, 0-based):
1. r3               Selected row -- bar and fill
2. r3 c68-c79       Default button -- `accent` on its faint chip, with its key
3. r4               Missing cells -- a row without a cell for a column leaves it blank
```

```wireframe 40x5 id=preview-selectable-40 waits=button
  Service              p95
────────────────────────────────────────
  ● api-gateway     182 ms
▌ ● billing          96 ms  ▐Promote  p▌
  ● worker
```

```text
Callouts (40x5, 0-based):
1. r0               Narrow -- `Latency` (1) and `State` (6) hide
```

### preview-multi

The preview of a table to pick from, in the `check` variant, with columns that carry no priority: every column counts as priority `0`.

```wireframe 80x7 id=preview-multi-80 waits=button
⊟ Service ↓                                                Status        Updated
────────────────────────────────────────────────────────────────────────────────
☑ web                                                      ● degraded        18m
☑ billing                                                  ● live             4m
☐ api                                                      ● live             1h
────────────────────────────────────────────────────────────────────────────────
2 selected ·  space  picks  ▐↻ Restart▌  ▐Delete▌                    Clear  esc
```

```text
Callouts (80x7, 0-based):
1. r0 c0            Header box -- some picked
2. r6               Selection bar -- count, hint, two buttons, and `Clear` on one row
```

```wireframe 40x8 id=preview-multi-40 waits=button
⊟ Service ↓        Status        Updated
────────────────────────────────────────
☑ web              ● degraded        18m
☑ billing          ● live             4m
☐ api              ● live             1h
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

### Left out

The reference sizes columns from pixels and gives the table no width props; the page states its rule in cells and adds nothing. Also left out of the cell drawing:

- **Column tint.** In the `bar` variant the reference tints the sorted column faintly and draws its head as a pill; the cells draw the sorted head as in the `check` variant and leave the column untinted.
- **Tooltips.** Cell, row and disabled-reason help.
- **Wrapping.** Cells never wrap and rows are one line high.

## Colour

| Part                                  | Role                                                             |
| ------------------------------------- | ---------------------------------------------------------------- |
| box, checked or some                  | `accent`                                                         |
| box, unchecked                        | `secondary`                                                      |
| disabled row                          | `disabled` for every cell, badges and buttons without their fill |
| empty text, hint, `·`                 | `secondary`                                                      |
| header labels                         | `secondary`                                                      |
| keycaps                               | `primary` on `surface`                                           |
| rules, meter tracks                   | `border`                                                         |
| selected or picked row, focused       | `▌` in `accent`, fill `faint(accent)`                            |
| selected or picked row, not focused   | `▌` in `secondary`, fill `fill16`                                |
| selection count                       | `primary`, bold                                                  |
| sorted head and its arrow             | `accent`, the head bold                                          |
| text, dots, icons, sparklines, meters | the cell's tone; untoned text `primary`, untoned glyphs `accent` |

## Degradation

- `NO_COLOR`: the selection fill is reverse video, the bar cell excepted, so the selected row still stands out; the `▌` bar, the boxes and the sort arrow carry selection, picks and sort without hue. Tones lose their hue; badges keep their words and meters their level marks.
- ASCII: the rules are `-`, the bar `>`, the boxes `[x]`, `[ ]` and `[-]`, the sort arrows `^` and `v`, the truncation mark `~`, meters `=` on `-`, and icons their ASCII forms from the [icon catalog](../tokens.md#icon-catalog).
- Hover: where fills do not draw, the row's first text is underlined instead of filled.

## Open questions

- **Boxes or member marks.** The [tokens](../tokens.md#glyph-tokens) still list `selection.member` (`●`) as Table's multi-selection mark; the reference's `check` variant draws boxes, and this page follows the reference. The token row goes once the owner confirms (owner to weigh).
- **Sparkline glyphs.** No page draws a sparkline yet; this page uses the eight block heights `▁`…`█`, one cell per value. The [Chart](chart.md) page owns the glyphs and their ASCII form when it is drawn.
- **The some-picked box.** `⊟` marks a header box with some rows picked; no other page draws a mixed checkbox yet (owner to weigh).
