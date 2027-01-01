---
kind: view
status: implemented
wire: chart
swift: Chart
page: Motion
group: data
milestone: 4
cells: drawn
described: true
props:
- caption
- cells
- cols
- frontier
- kind
- labels
- last
- marks
- max
- min
- points
- rows
- selected
- series
- size
- summary
- tips
- token
- total
- unit
- xLabel
- xLog
- xUnit
- yLabel
- yUnit
---

# Chart

Numbers as a picture: bars, a sparkline, a grid shaded by value, lines and areas that follow one quantity or several through time, or a total split into shares along one bar.

TSP reference: `elements/motion.md#chart`.

Use a chart for the shape of many numbers. One number against a limit is a [`Gauge`](meter.md), a few numbers side by side are [`Stats`](stats.md), and numbers the user looks up are a [`Table`](table.md), whose cells can hold a sparkline.

The view is public. The initializer picks the form: `Chart(bars:)`, `Chart(spark:)`, `Chart(line:)`, `Chart(lines:)`, `Chart(area:)`, `Chart(areas:)`, `Chart(donut:)` and `Chart(heatmap:)`; bars, sparklines, lines and areas also take plain numbers. It takes `controlSize`, `token`, `summary`, `unit`, `lastValue`, `labels`, `domain`, `marks`, `total`, `caption`, `rows`, `columns` and `cellHelp`, and a bar, a point or a segment takes `help`. A host is sent `lastValue` as `last`, `columns` as `cols`, `cellHelp` as `tips`, `controlSize` as `size`, and the `help` of a value and the label of a mark as `title`; this page names them as a host is sent them.

## Anatomy

The program owns the data and sends it whole; the chart draws it and keeps nothing but the pointer's place. Its glyphs are the [chart glyphs](../tokens.md#chart-glyphs).

- **`bars`:** a bar for each entry, at most three cells wide with a blank between neighbours, or two blanks where values take four cells, starting at the left. Its value stands on top of it and its label under it. Two, four or eight rows of bar at `sm`, `md` and `lg`.
- **`spark`:** one row, one cell per entry, no labels. It is the sparkline of a [`Table`](table.md) cell.
- **`line`:** braille dots join the points across a plot three, seven or eleven rows high and as wide as the chart allows. To its left is a scale and under it the labels; the newest point is marked `●`, with its value written next to it.
- **`area`:** the same plot filled from its lowest row up. The fill moves by eighths of a row, so an area shows smaller changes than a line in the same rows, whose dots move by quarters. The fill of a single area is [`soft`](../tokens.md#fills-and-labels), a half-strength shade of its hue, so a wide block of it does not outshout the text beside it. Several areas keep their full hues, because half-strength hues side by side are hard to tell apart.
- **Several series** share one scale. A row of names stands above the plot, each with its series' mark, and each line ends in that mark. The marks are `●`, `■`, `▲`, `◆`, `○`, `□`, `△`, `◇` in the order of the series, then round again; areas all take `■`, with their colour. No last value shows.
- **`donut`:** the shares are one bar cut into parts. The total and the caption stand above it, and a row for each part under it: mark, label, value and share. A ring of cells would need colour to tell its parts apart and nine rows for four of them, and could not show a part under 3%.
- **`heatmap`:** the default kind. A cell of the grid is one, two or three columns wide at `sm`, `md` and `lg`, in one of five levels.
- **Grid lines** are `┈` in `border`, at the lowest value, the middle and the highest; on three rows the middle one goes, and so does one that would fall on the lowest or highest row, with its number. Where the scale runs below zero the middle one is at zero instead, and it is drawn across the fill of an area, as a mark is.
- **Marks** are a `╌` line in their tone, behind a line and in the place of the grid. A fill keeps its shape under a mark: across a full cell of an area or a bar, the fill stays behind the mark's glyph, which takes the mark's tone where that reaches 3:1 on the fill and else the colour of a label on the fill. In sixteen colours and without colour there is no such pair to check, so the cell is the fill's look reversed, save over a textured fill [without colour](#without-colour). A cell the fill ends in shows the fill and no mark. Their title stands right of the plot, unless the last value, or the `–` for none, is on that row. Where marks share a row, the first one's title stands. A sparkline draws no marks, for it has no row to spare; they still count in its scale.
- **Summary:** a row under the chart, in `secondary`, cut at the width.

## From a value to a cell

Two people who follow this draw the same cells. `round` rounds a half up. A row is counted from the bottom of the plot, from 0.

- **Scale.** A `min` or `max` the program sends is used as it is. An end it leaves out is 0 at the bottom and, at the top, the largest value or mark. A line or area raises that top to a round number, the first of 1, 1.2, 1.5, 2, 2.5, 3, 4, 5, 6 and 8 times a power of ten that holds it; where one of its values is below zero, its bottom is the least of them, rounded away from zero to such a number.
- **Fraction.** `f = (v - min) / (max - min)`, after `v` is held within `min` and `max`. When `max` is not above `min`, `f` is 0.
- **Fill** (bars, sparkline, area), on `R` rows: `E = 1 + round(f * (8R - 1))` eighths. Row `r` draws `min(8, E - 8r)` eighths as `▁▂▃▄▅▆▇█`, and nothing when that is below 1. The lowest value still draws one eighth. In ASCII a plot taller than one row fills a cell with `#` when at least four eighths of it are covered, and always in its lowest row, and leaves it blank otherwise; a value on a bar stays in the row it has in Unicode.
- **Empty bar.** A bar whose value is missing, zero or negative, or at or below `min`, is one eighth in `border`, `_` in ASCII.
- **Height of a value** (line, grid lines, marks, last value), on `R` rows: `h = round(f * (4R - 1))` quarter rows, in row `h / 4` rounded down. An area's last value stands in the row its fill ends in instead.
- **Dots** (line). A cell holds two columns of four dots, so a plot of `P` columns and `R` rows has `2P` by `4R` dots, and a value is the dot at height `h`. Where the next dot column's height is more than one away, the later column fills the dots between.
- **ASCII line.** One height a column: `_` in the lower half of its row, where the remainder of `h / 4` is 0 or 1, and `-` in the upper half. Where the next column's row is more than one away, `|` fills the rows between in that next column.
- **Columns.** Point `i` of `n`, counted from 0, is in column `round(i * (P - 1) / (n - 1))` of a plot `P` wide; one point alone is in the last column. In braille the same rule runs over the `2P` dot columns, and the point's cell, where its label, its mark and the hairline stand, is the one that holds its dot column. Between two neighbours the value runs straight. Next to a point without a value nothing is drawn, so the line breaks; a value with none on either side would be a single dot, so it takes its series' mark.
- **More points than columns.** Column `x` stands for the points from `ceil(x * n / P)` up to, not including, `ceil((x + 1) * n / P)` and draws their largest value, so a spike never disappears. In braille the rule starts at more than `2P` points, over the dot columns. The `●` of a line, and the last value beside it, stand where the drawn line ends, so on the largest value of the last column; the number written is still the last value. Bars and sparklines do the same once a bar is one cell with no blank.
- **Shares.** Part `k` runs from column `round(D * s)` to `round(D * t)` of a bar `D` wide, `s` and `t` being the share of the parts before it and with it. The printed share is `round(100 * v / total)`, and `<1%` for a part that would print `0%` or less than one; each is rounded on its own, so they can add up to 101.
- **Levels.** A heatmap value of 0 or less is level 0, up to 0.25 level 1, up to 0.5 level 2, up to 0.75 level 3, and above that level 4: `·`, `░`, `▒`, `▓`, `█`. A missing cell is blank.
- **Numbers.** Up to three significant digits, or on a line or area as many as its scale needs (below), `k`, `M` and `B` for thousands, millions and billions, a true minus sign: `1.2k`, `12.3`, `−2`. `$`, `€`, `£` and `¥` lead, `%`, `×` and `°` attach, any other unit follows a blank. From a trillion up the number takes its power of ten instead of a letter: `1.5e12`. The scale of a line or area takes the fewest digits, from three up, at which its numbers that differ read differently and each is within a twentieth of the scale's span of its value; the last value and a reading are written in as many, and past three the last value's column has room for the widest number of the scale, not only the top one.

**Worked example.** The first chart of [`line`](#line) at 80 columns: `R` is 7, `P` is 69, 14 points, and the largest value, 190, gives a scale of 0 to 200.

| Point | Value | Dot column                   | `h`                     | Cell                                                               |
| ----- | ----- | ---------------------------- | ----------------------- | ------------------------------------------------------------------ |
| 1     | 170   | `round(1 * 137 / 13)` = 11   | `round(0.85 * 27)` = 23 | column 5, right half; row 5, its top dot                           |
| 7     | 150   | `round(7 * 137 / 13)` = 74   | `round(0.75 * 27)` = 20 | column 37, left half; row 5, its lowest dot                        |
| 13    | 182   | `round(13 * 137 / 13)` = 137 | `round(0.91 * 27)` = 25 | column 68, right half; row 6, second dot, covered by the end's `●` |

The scale takes columns 0 to 3 of the drawing, so point 7 is at c41, in r1. The bar `6` of the second chart of [`bars`](#bars), with `R` 4 and a scale of 0 to 10, has `E = 1 + round(0.6 * 31)` = 20 eighths: two full rows and `▄`.

## State model

| State           | Owner   | Type             | Reset or clamp rule                                                                      |
| --------------- | ------- | ---------------- | ---------------------------------------------------------------------------------------- |
| data and looks  | program | props            | values are held within the scale as drawn, never written                                 |
| pointer's place | view    | a point, or none | cleared when the pointer leaves, on a tap elsewhere, and when the data has no such point |

A chart asks for no frames of its own. New data draws at once, in place: nothing grows, draws on or eases.

## States

### heatmap

```wireframe 80x15 id=heatmap-80
    Sep Oct Nov
Mon ··░░▒▒▓▓██
    ░░··▒▒▓▓██░░
Wed ▒▒▒▒··░░██▒▒
    ██▓▓▒▒░░····
Fri ░░▒▒▓▓██▒▒░░
412 builds

░▓█
·▒
██▒

██ ▒▒ ░░
▒▒ ▓▓ ··
▓▓ ░░ ██
```

```text
── chars ──
    Sep Oct Nov
Mon ··░░▒▒▓▓██
    ░░··▒▒▓▓██░░
Wed ▒▒▒▒··░░██▒▒
    ██▓▓▒▒░░····
Fri ░░▒▒▓▓██▒▒░░
412 builds

░▓█
·▒
██▒

██ ▒▒ ░░
▒▒ ▓▓ ··
▓▓ ░░ ██
── style ──
....ddd.ddd.ddd
ddd.bbssssssss
....ssbbssssssss
ddd.ssssbbssssss
....ssssssssbbbb
ddd.ssssssssssss
ddd.dddddd

aaa
ba
aaa

ii.ii.ii
ii.ii.bb
ii.ii.ii
── legend ──
.  default
a  fg=accent -- a bar, line, area or segment in `accent`; the colour a chart starts with
s  fg=success -- the same in `success`
i  fg=info -- the same in `info`
b  fg=border -- grid lines, stubs, the empty level
d  fg=secondary -- scale numbers, labels, series names, the summary
```

```wireframe 40x15 id=heatmap-40
    Sep Oct Nov
Mon ··░░▒▒▓▓██
    ░░··▒▒▓▓██░░
Wed ▒▒▒▒··░░██▒▒
    ██▓▓▒▒░░····
Fri ░░▒▒▓▓██▒▒░░
412 builds

░▓█
·▒
██▒

██ ▒▒ ░░
▒▒ ▓▓ ··
▓▓ ░░ ██
```

```wireframe 120x15 id=heatmap-120
    Sep Oct Nov
Mon ··░░▒▒▓▓██
    ░░··▒▒▓▓██░░
Wed ▒▒▒▒··░░██▒▒
    ██▓▓▒▒░░····
Fri ░░▒▒▓▓██▒▒░░
412 builds

░▓█
·▒
██▒

██ ▒▒ ░░
▒▒ ▓▓ ··
▓▓ ░░ ██
```

### bars

```wireframe 80x22 id=bars-80
     7   5   9
 3  ▅▅▅ ▁▁▁ ███  4   1   2
▆▆▆ ███ ███ ███ ███ ▃▃▃ ▄▄▄
Mon Tue Wed Thu Fri Sat Sun

     8      12
 6 ╌▂▂▂╌╌╌╌╌╌╌╌╌╌╌╌ target
▄▄▄ ███     ███
███ ███  0  ███ −2
███ ███ ▁▁▁ ███ ▁▁▁
Mon Tue Wed Thu Fri
jobs per day

         8
        ███
        ███
     5  ███
    ███ ███
 2  ███ ███
▁▁▁ ███ ███
███ ███ ███
███ ███ ███
```

```text
── chars ──
     7   5   9
 3  ▅▅▅ ▁▁▁ ███  4   1   2
▆▆▆ ███ ███ ███ ███ ▃▃▃ ▄▄▄
Mon Tue Wed Thu Fri Sat Sun

     8      12
 6 ╌▂▂▂╌╌╌╌╌╌╌╌╌╌╌╌ target
▄▄▄ ███     ███
███ ███  0  ███ −2
███ ███ ▁▁▁ ███ ▁▁▁
Mon Tue Wed Thu Fri
jobs per day

         8
        ███
        ███
     5  ███
    ███ ███
 2  ███ ███
▁▁▁ ███ ███
███ ███ ███
███ ███ ███
── style ──

....aaa.aaa.aaa
aaa.aaa.aaa.aaa.aaa.aaa.aaa
ddd.ddd.ddd.ddd.ddd.ddd.ddd


...wssswwwwwxxxwwww.dddddd
aaa.sss.....eee
aaa.sss.....eee
aaa.sss.bbb.eee.bbb
ddd.ddd.ddd.ddd.ddd
dddd.ddd.ddd


........iii
........iii
........iii
....iii.iii
....iii.iii
iii.iii.iii
iii.iii.iii
iii.iii.iii
── legend ──
.  default
a  fg=accent -- a bar, line, area or segment in `accent`; the colour a chart starts with
w  fg=warning -- the same in `warning`, and a mark with that tone
x  fg=contrast bg=error -- a mark across a full cell of a bar
s  fg=success -- the same in `success`
i  fg=info -- the same in `info`
e  fg=error -- the same in `error`
b  fg=border -- grid lines, stubs, the empty level
d  fg=secondary -- scale numbers, labels, series names, the summary
```

```wireframe 40x22 id=bars-40
     7   5   9
 3  ▅▅▅ ▁▁▁ ███  4   1   2
▆▆▆ ███ ███ ███ ███ ▃▃▃ ▄▄▄
Mon Tue Wed Thu Fri Sat Sun

     8      12
 6 ╌▂▂▂╌╌╌╌╌╌╌╌╌╌╌╌ target
▄▄▄ ███     ███
███ ███  0  ███ −2
███ ███ ▁▁▁ ███ ▁▁▁
Mon Tue Wed Thu Fri
jobs per day

         8
        ███
        ███
     5  ███
    ███ ███
 2  ███ ███
▁▁▁ ███ ███
███ ███ ███
███ ███ ███
```

```wireframe 120x22 id=bars-120
     7   5   9
 3  ▅▅▅ ▁▁▁ ███  4   1   2
▆▆▆ ███ ███ ███ ███ ▃▃▃ ▄▄▄
Mon Tue Wed Thu Fri Sat Sun

     8      12
 6 ╌▂▂▂╌╌╌╌╌╌╌╌╌╌╌╌ target
▄▄▄ ███     ███
███ ███  0  ███ −2
███ ███ ▁▁▁ ███ ▁▁▁
Mon Tue Wed Thu Fri
jobs per day

         8
        ███
        ███
     5  ███
    ███ ███
 2  ███ ███
▁▁▁ ███ ███
███ ███ ███
███ ███ ███
```

Values stand on the bars when every one of them fits its bar and the blank after it, and none do otherwise. A value wider than its bar starts at the bar's left edge, and one that would pass the width ends at it. A value of four cells has two blanks between its bars, where those fit the width. Where two values would still touch, every second or third of them is written, counted back from the last over the bars that have one, so that a blank stands between any two. They cost a row, and a terminal without a pointer has no other way to read them; they also tell a zero from a missing value and show a value past the end of the scale, as `12` does here. A title does not fit over a bar and shows only as a [reading](#reading-a-value).

### bars-grow

```wireframe 80x4 id=bars-grow-80
     7   5   9
 3  ▅▅▅ ▁▁▁ ███  4   1   2
▆▆▆ ███ ███ ███ ███ ▃▃▃ ▄▄▄
Mon Tue Wed Thu Fri Sat Sun
```

```wireframe 40x4 id=bars-grow-40
     7   5   9
 3  ▅▅▅ ▁▁▁ ███  4   1   2
▆▆▆ ███ ███ ███ ███ ▃▃▃ ▄▄▄
Mon Tue Wed Thu Fri Sat Sun
```

### bars-grow-step-1

```wireframe 80x4 id=bars-grow-step-1-80
     7   5   9               6
 3  ▅▅▅ ▁▁▁ ███  4   1   2  ▃▃▃
▆▆▆ ███ ███ ███ ███ ▃▃▃ ▄▄▄ ███
Mon Tue Wed Thu Fri Sat Sun Mon 2
```

```wireframe 40x4 id=bars-grow-step-1-40
     7   5   9               6
 3  ▅▅▅ ▁▁▁ ███  4   1   2  ▃▃▃
▆▆▆ ███ ███ ███ ███ ▃▃▃ ▄▄▄ ███
Mon Tue Wed Thu Fri Sat Sun Mon 2
```

A bar added at the end leaves the others where they are until the widths no longer fit. Then every bar turns narrower at once.

### spark

```wireframe 80x4 id=spark-80
▄▂▃▅▅▇▆▇▅▄▆█▇▅▇
queue wait, past 15 min

▂▁█
```

```text
── chars ──
▄▂▃▅▅▇▆▇▅▄▆█▇▅▇
queue wait, past 15 min

▂▁█
── style ──
sssssssssssssss
ddddd.ddddd.dddd.dd.ddd

abe
── legend ──
.  default
a  fg=accent -- a bar, line, area or segment in `accent`; the colour a chart starts with
s  fg=success -- the same in `success`
e  fg=error -- the same in `error`
b  fg=border -- grid lines, stubs, the empty level
d  fg=secondary -- scale numbers, labels, series names, the summary
```

```wireframe 40x4 id=spark-40
▄▂▃▅▅▇▆▇▅▄▆█▇▅▇
queue wait, past 15 min

▂▁█
```

```wireframe 120x4 id=spark-120
▄▂▃▅▅▇▆▇▅▄▆█▇▅▇
queue wait, past 15 min

▂▁█
```

### line

```wireframe 80x27 id=line-80
200 ⢄⣀⣀⣀┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⠢⠤⠤⢄⣀⣀┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⣀⣀⣀⣀⣀⣀⣀┈┈┈┈⢀⣀⣀● 182 ms
        ⠉⠉⠉⠉⠉⠒⠒                ⠉⠉⠑⠒⠒⠤⠤⠤⠤⣀⣀⡠⠤⠤⠤⠤⠒⠒⠒⠒⠒⠊⠉⠉⠉⠉⠉       ⠉⠉⠉⠉⠁

100 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈


  0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
    Mon                 Wed                       Fri                 Sun
response time, last 7 days

80 ⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⡠⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤●┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈ now

 0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
   00h                    06h                     12h                    18h

100% ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈

     ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌⢀⣀⣀⣀⡠⠤⠤⠤⠔⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒● goal
                                              ⠐⠒⠊⠉⠉⠉⠁
                   ⡀
  50 ┈┈┈┈┈⣀⣀⡠⠤⠔⠒⠒⠉⠉┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
     ⠤⠒⠒⠉⠉



   0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
     Jan          Feb           Mar          Apr           May          Jun
```

```text
── chars ──
200 ⢄⣀⣀⣀┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⠢⠤⠤⢄⣀⣀┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⣀⣀⣀⣀⣀⣀⣀┈┈┈┈⢀⣀⣀● 182 ms
        ⠉⠉⠉⠉⠉⠒⠒                ⠉⠉⠑⠒⠒⠤⠤⠤⠤⣀⣀⡠⠤⠤⠤⠤⠒⠒⠒⠒⠒⠊⠉⠉⠉⠉⠉       ⠉⠉⠉⠉⠁

100 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈


  0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
    Mon                 Wed                       Fri                 Sun
response time, last 7 days

80 ⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⡠⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤●┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈ now

 0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
   00h                    06h                     12h                    18h

100% ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈

     ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌⢀⣀⣀⣀⡠⠤⠤⠤⠔⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒● goal
                                              ⠐⠒⠊⠉⠉⠉⠁
                   ⡀
  50 ┈┈┈┈┈⣀⣀⡠⠤⠔⠒⠒⠉⠉┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
     ⠤⠒⠒⠉⠉



   0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
     Jan          Feb           Mar          Apr           May          Jun
── style ──
ddd.aaaabbbbbbbbbbbbbbbbbaaaaaabbbbbbbbbbbbbbbbbbbbbbbbbbbaaaaaaabbbbaaaa.BBBBBB
........aaaaaaa................aaaaaaaaaaaaaaaaaaaaaaaaaaa.......aaaaa

ddd.bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb


..d.bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
....ddd.................ddd.......................ddd.................ddd
dddddddd.ddddd.dddd.d.dddd

dd.pppppppppppppppppppppppppppppppppppppppppppppppppbbbbbbbbbbbbbbbbbbbbbbbb.BBB

.d.bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
...ddd....................ddd.....................ddd....................ddd

dddd.bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb

.....sssssssssssssssssssssssssssssssssssssssssssssssaaaaaaaaaaaaaaaaaaaaaaa.dddd
..............................................aaaaaaa
...................a
..dd.bbbbbaaaaaaaaabbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
.....aaaaa



...d.bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
.....ddd..........ddd...........ddd..........ddd...........ddd..........ddd
── legend ──
.  default
a  fg=accent -- a bar, line, area or segment in `accent`; the colour a chart starts with
p  fg=pending -- the same in `pending`
s  fg=success -- the same in `success`
b  fg=border -- grid lines, stubs, the empty level
d  fg=secondary -- scale numbers, labels, series names, the summary
B  fg=primary bold -- the last value, the total, a reading
```

```wireframe 40x27 id=line-40
200 ⢄⡀┈┈┈┈┈┈┈⠢⢄⡀┈┈┈┈┈┈┈┈┈┈┈⣀⣀⡀┈⢀● 182 ms
     ⠈⠉⠉⠒      ⠈⠑⠢⠤⢄⠤⠤⠒⠒⠉⠉⠉  ⠈⠉⠁

100 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈


  0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
    Mon     Wed       Fri     Sun
response time, last 7 days

80 ⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⠤⠤⠤⠤⠤⠤⠤⠤●┈┈┈┈┈┈┈┈┈┈┈ now

 0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
   00h       06h       12h       18h

100% ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈

     ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌⣀⣀⠤⠔⠒⠒⠒⠒⠒● goal
                      ⠐⠊⠉
           ⡀
  50 ┈┈⢀⡠⠒⠉┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
     ⠔⠊⠁



   0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
     Jan  Feb   Mar  Apr   May  Jun
```

```wireframe 120x27 id=line-120
200 ⢄⣀⣀⣀⣀⣀┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⠐⠢⠤⠤⠤⢄⣀⣀⣀⡀┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⡀┈┈┈┈┈┈⢀⣀⣀⣀⣀● 182 ms
          ⠉⠉⠉⠉⠉⠉⠉⠉⠒⠒⠒                         ⠈⠉⠉⠉⠑⠒⠒⠒⠒⠤⠤⠤⠤⠤⠤⣀⣀⣀⡠⠤⠤⠤⠤⠤⠤⠤⠔⠒⠒⠒⠒⠒⠒⠒⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉          ⠈⠉⠉⠉⠉⠉⠉⠁

100 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈


  0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
    Mon                             Wed                                       Fri                             Sun
response time, last 7 days

80 ⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤●┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈ now

 0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
   00h                                 06h                                   12h                                 18h

100% ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈

     ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌⢀⣀⣀⣀⣀⣀⣀⠤⠤⠤⠤⠤⠤⠔⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒● goal
                                                                      ⠐⠒⠒⠊⠉⠉⠉⠉⠉⠁
                          ⢀⡀
  50 ┈┈┈┈┈┈┈┈⣀⣀⣀⡠⠤⠤⠤⠒⠒⠒⠊⠉⠉⠁┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
     ⠤⠔⠒⠒⠊⠉⠉⠉



   0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
     Jan                  Feb                   Mar                  Apr                   May                  Jun
```

### line-moving

```wireframe 80x8 id=line-moving-80
200 ⢄⣀⣀⣀┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⠢⠤⠤⢄⣀⣀┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⣀⣀⣀⣀⣀⣀⣀┈┈┈┈⢀⣀⣀● 182 ms
        ⠉⠉⠉⠉⠉⠒⠒                ⠉⠉⠑⠒⠒⠤⠤⠤⠤⣀⣀⡠⠤⠤⠤⠤⠒⠒⠒⠒⠒⠊⠉⠉⠉⠉⠉       ⠉⠉⠉⠉⠁

100 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈


  0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
    Mon                 Wed                       Fri                 Sun
```

```text
── chars ──
200 ⢄⣀⣀⣀┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⠢⠤⠤⢄⣀⣀┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⣀⣀⣀⣀⣀⣀⣀┈┈┈┈⢀⣀⣀● 182 ms
        ⠉⠉⠉⠉⠉⠒⠒                ⠉⠉⠑⠒⠒⠤⠤⠤⠤⣀⣀⡠⠤⠤⠤⠤⠒⠒⠒⠒⠒⠊⠉⠉⠉⠉⠉       ⠉⠉⠉⠉⠁

100 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈


  0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
    Mon                 Wed                       Fri                 Sun
── style ──
ddd.aaaabbbbbbbbbbbbbbbbbaaaaaabbbbbbbbbbbbbbbbbbbbbbbbbbbaaaaaaabbbbaaaa.BBBBBB
........aaaaaaa................aaaaaaaaaaaaaaaaaaaaaaaaaaa.......aaaaa

ddd.bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb


..d.bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
....ddd.................ddd.......................ddd.................ddd
── legend ──
.  default
a  fg=accent -- a bar, line, area or segment in `accent`; the colour a chart starts with
b  fg=border -- grid lines, stubs, the empty level
d  fg=secondary -- scale numbers, labels, series names, the summary
B  fg=primary bold -- the last value, the total, a reading
```

```wireframe 40x8 id=line-moving-40
200 ⢄⡀┈┈┈┈┈┈┈⠢⢄⡀┈┈┈┈┈┈┈┈┈┈┈⣀⣀⡀┈⢀● 182 ms
     ⠈⠉⠉⠒      ⠈⠑⠢⠤⢄⠤⠤⠒⠒⠉⠉⠉  ⠈⠉⠁

100 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈


  0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
    Mon     Wed       Fri     Sun
```

### line-moving-step-1

New values of the same length: only the line, the `●` and the last value move.

```wireframe 80x8 id=line-moving-step-1-80
200 ⣀⣀⡀┈┈┈┈┈┈┈┈┈┈┈┈┈┈⣀⣀⣀⠤⠤⠤⠤⠤⣀⣀⣀⣀┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⢀⣀⣀⣀⣀⡠⠤⠤⠤⣀⣀⣀⣀⣀⠤⠤⠤● 190 ms
      ⠈⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉            ⠉⠉⠑⠒⠒⠒⠒⠢⠤⠤⠤⠔⠒⠒⠒⠒⠊⠉⠉⠉⠉⠉⠁

100 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈


  0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
    Mon                 Wed                       Fri                 Sun
```

```text
── chars ──
200 ⣀⣀⡀┈┈┈┈┈┈┈┈┈┈┈┈┈┈⣀⣀⣀⠤⠤⠤⠤⠤⣀⣀⣀⣀┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⢀⣀⣀⣀⣀⡠⠤⠤⠤⣀⣀⣀⣀⣀⠤⠤⠤● 190 ms
      ⠈⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉            ⠉⠉⠑⠒⠒⠒⠒⠢⠤⠤⠤⠔⠒⠒⠒⠒⠊⠉⠉⠉⠉⠉⠁

100 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈


  0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
    Mon                 Wed                       Fri                 Sun
── style ──
ddd.aaabbbbbbbbbbbbbbaaaaaaaaaaaabbbbbbbbbbbbbbbbbbbbbbaaaaaaaaaaaaaaaaaa.BBBBBB
......aaaaaaaaaaaaaaa............aaaaaaaaaaaaaaaaaaaaaaa

ddd.bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb


..d.bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
....ddd.................ddd.......................ddd.................ddd
── legend ──
.  default
a  fg=accent -- a bar, line, area or segment in `accent`; the colour a chart starts with
b  fg=border -- grid lines, stubs, the empty level
d  fg=secondary -- scale numbers, labels, series names, the summary
B  fg=primary bold -- the last value, the total, a reading
```

```wireframe 40x8 id=line-moving-step-1-40
200 ⣀┈┈┈┈┈┈⣀⡠⠤⢄⣀┈┈┈┈┈┈┈┈┈⢀⣀⡠⠤⣀⣀⡠● 190 ms
     ⠉⠉⠉⠉⠉⠉     ⠉⠒⠒⠢⠤⠒⠒⠉⠉⠁

100 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈


  0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
    Mon     Wed       Fri     Sun
```

### series

```wireframe 80x19 id=series-80
       ● p50   ■ p95   ▲ p99
100 ms ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
             ⢀⣀⣀⣀⣀⣀⠤⠤⠤⠤⠤⠔⠒⠒⠒⠒⠒⠉⠉⠉⠉⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠤⠤⠤⣀⣀⣀
       ⠒⠉⠉⠉⠉⠉⠁                                     ⠉⠉⠉⠒⠒⠒⠒⠒⠤⠤⠤⠤⠤⠤⠤⣀⣀⡠⠤⠤⠤⠔⠒⠒⠒⠊⠉⠉▲

                                                                            ⣀⡠⠤■
    50 ┈⢀⣀⣀⣀⣀⣀⣀⣀⣀⣀⠤⠄┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⠐⠒⠒⠒⠤⠤⠤⣀⣀⣀⡀┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⣀⠤⠔⠒⠉┈┈┈┈
       ⠉⠁                                            ⠈⠉⠉⠉⠉⠑⠒⠒⠒⠒⠒⠒⠢⠤⠤⠒⠊⠉


       ⠤⠤⠤⠤⠤⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠢⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠔●
     0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
       Mon        Tue         Wed         Thu         Fri         Sat        Sun

        ■ read   ■ write
30 MB/s ┈┈┈┈┈┈┈┈┈┈┈▁▁▂▂▃▃▄▅▅▆▆▇▇██▇▇▇▇▆▆▆▆▅▅▅▅▄▄▄▃▃▃▃▂▂▂▂▂▁▁▁▁▁▁▁▁┈┈┈┈┈┈┈┈┈┈┈┈┈┈
        ▂▃▃▄▅▅▆▆▇▇██████████████████▁▁▁▁▁▁▂▂▂▂▂▂▃▃▃▃▃▃▄▄▃▃▃▃▂▂▂▂▁▁▁▁██████▇▇▇▇▇▇
      0 ▄▄▄▅▅▅▅▅▅▆▆▆▆▆▆▆▇▇▇▇▇▇██████████████████████████████████████████▇▇▇▇▆▆▆▆
        06h                    12h                    18h                    24h
```

```text
── chars ──
       ● p50   ■ p95   ▲ p99
100 ms ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
             ⢀⣀⣀⣀⣀⣀⠤⠤⠤⠤⠤⠔⠒⠒⠒⠒⠒⠉⠉⠉⠉⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠤⠤⠤⣀⣀⣀
       ⠒⠉⠉⠉⠉⠉⠁                                     ⠉⠉⠉⠒⠒⠒⠒⠒⠤⠤⠤⠤⠤⠤⠤⣀⣀⡠⠤⠤⠤⠔⠒⠒⠒⠊⠉⠉▲

                                                                            ⣀⡠⠤■
    50 ┈⢀⣀⣀⣀⣀⣀⣀⣀⣀⣀⠤⠄┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⠐⠒⠒⠒⠤⠤⠤⣀⣀⣀⡀┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⣀⠤⠔⠒⠉┈┈┈┈
       ⠉⠁                                            ⠈⠉⠉⠉⠉⠑⠒⠒⠒⠒⠒⠒⠢⠤⠤⠒⠊⠉


       ⠤⠤⠤⠤⠤⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠢⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠔●
     0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
       Mon        Tue         Wed         Thu         Fri         Sat        Sun

        ■ read   ■ write
30 MB/s ┈┈┈┈┈┈┈┈┈┈┈▁▁▂▂▃▃▄▅▅▆▆▇▇██▇▇▇▇▆▆▆▆▅▅▅▅▄▄▄▃▃▃▃▂▂▂▂▂▁▁▁▁▁▁▁▁┈┈┈┈┈┈┈┈┈┈┈┈┈┈
        ▂▃▃▄▅▅▆▆▇▇██████████████████▁▁▁▁▁▁▂▂▂▂▂▂▃▃▃▃▃▃▄▄▃▃▃▃▂▂▂▂▁▁▁▁██████▇▇▇▇▇▇
      0 ▄▄▄▅▅▅▅▅▅▆▆▆▆▆▆▆▇▇▇▇▇▇██████████████████████████████████████████▇▇▇▇▆▆▆▆
        06h                    12h                    18h                    24h
── style ──
.......a.ddd...p.ddd...w.ddd
ddd.dd.bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
.............wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww
.......wwwwwww.....................................wwwwwwwwwwwwwwwwwwwwwwwwwwwww

............................................................................pppp
....dd.bppppppppppppbbbbbbbbbbbbbbbbbbbbbbbpppppppppppbbbbbbbbbbbbbbbbbpppppbbbb
.......pp............................................pppppppppppppppppp


.......aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
.....d.bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
.......ddd........ddd.........ddd.........ddd.........ddd.........ddd........ddd

........i.dddd...s.ddddd
dd.dddd.bbbbbbbbbbbiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiibbbbbbbbbbbbbb
........iiiiiiiiiiiiiiiiiiiiiiiiiiii22222222222222222222222222222222iiiiiiiiiiii
......d.2222222222222222222222ssssssssssssssssssssssssssssssssssssssssss22222222
........ddd....................ddd....................ddd....................ddd
── legend ──
.  default
a  fg=accent -- a bar, line, area or segment in `accent`; the colour a chart starts with
p  fg=pending -- the same in `pending`
w  fg=warning -- the same in `warning`, and a mark with that tone
s  fg=success -- the same in `success`
i  fg=info -- the same in `info`
b  fg=border -- grid lines, stubs, the empty level
d  fg=secondary -- scale numbers, labels, series names, the summary
2  fg=success bg=info -- `success` in front of `info` in one cell
```

```wireframe 40x19 id=series-40
       ● p50   ■ p95   ▲ p99
100 ms ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
          ⣀⣀⡠⠤⠤⠒⠒⠊⠉⠑⠒⠒⠒⠒⠤⢄⣀
       ⠊⠉⠉                 ⠉⠒⠒⠢⠤⠤⢄⡠⠤⠔⠒⠊▲

                                      ⡠■
    50 ┈⣀⣀⣀⣀⠤┈┈┈┈┈┈┈┈┈┈⠐⠒⠤⢄⣀┈┈┈┈┈┈┈⢀⡠⠊┈┈
       ⠉                    ⠉⠉⠒⠒⠒⠢⠔⠁


       ⠤⠤⠔⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠢⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤●
     0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
       Mon       Wed       Fri       Sun

        ■ read   ■ write
30 MB/s ┈┈┈┈┈▁▂▄▅▇█▇▇▆▆▅▅▄▄▃▂▂▂▁▁▁┈┈┈┈┈┈
        ▂▄▅▆████████▁▁▁▂▂▂▃▃▃▄▃▃▂▁▁██▇▇▇
      0 ▄▄▅▅▆▆▆▇▇███████████████████▇▇▆▆
        06h      12h        18h      24h
```

```wireframe 120x19 id=series-120
       ● p50   ■ p95   ▲ p99
100 ms ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
                 ⣀⣀⣀⣀⣀⣀⣀⣀⣀⠤⠤⠤⠤⠤⠤⠤⠤⠔⠒⠒⠒⠒⠒⠒⠒⠒⠉⠉⠉⠉⠉⠉⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠢⠤⠤⠤⠤⣀⣀⣀⣀⣀
       ⠒⠉⠉⠉⠉⠉⠉⠉⠉⠉                                                          ⠉⠉⠉⠉⠑⠒⠒⠒⠒⠒⠒⠒⠢⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⢄⣀⣀⣀⣀⠤⠤⠤⠤⠤⠤⠒⠒⠒⠒⠒⠒⠉⠉⠉⠉▲

                                                                                                                  ⣀⣀⠤⠤⠔■
    50 ┈┈⢀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⠤⠤⠄┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⠐⠒⠒⠒⠒⠢⠤⠤⠤⠤⠤⣀⣀⣀⣀⣀┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⣀⣀⠤⠤⠒⠒⠉⠉┈┈┈┈┈┈
       ⠉⠉⠁                                                                     ⠉⠉⠉⠉⠉⠉⠉⠉⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠤⠤⠤⠤⠒⠒⠉⠉


       ⠤⠤⠤⠤⠤⠤⠤⠤⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠢⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠒●
     0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
       Mon               Tue               Wed                Thu                Fri                Sat              Sun

        ■ read   ■ write
30 MB/s ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈▁▁▁▂▂▂▃▃▄▄▄▅▅▅▆▆▇▇▇█████▇▇▇▇▇▇▆▆▆▆▆▆▅▅▅▅▅▅▄▄▄▄▄▄▃▃▃▃▃▃▂▂▂▂▂▂▂▂▁▁▁▁▁▁▁▁▁▁▁▁┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
        ▂▃▃▃▄▄▄▅▅▆▆▆▇▇▇████████████████████████████▁▁▁▁▁▁▁▁▁▁▂▂▂▂▂▂▂▂▂▂▃▃▃▃▃▃▃▃▃▄▄▄▄▃▃▃▃▃▃▂▂▂▂▂▂▁▁▁▁▁▁█████████▇▇▇▇▇▇▇▇▇
      0 ▄▄▄▄▄▅▅▅▅▅▅▅▅▅▆▆▆▆▆▆▆▆▆▆▇▇▇▇▇▇▇▇▇▇██████████████████████████████████████████████████████████████████▇▇▇▇▇▇▆▆▆▆▆▆
        06h                                 12h                                  18h                                 24h
```

Where two lines meet in one cell it keeps the dots of both, in the colour of the later series, so both lines stay whole. In an area the smallest value stands in front, so every series shows its top; a cell where one ends draws both, one as its glyph and one as its background.

### Crossing lines and a missing value

One line of 62, 80, 118, 104, 96, 128, 188, 112, 84, 70, 92, 130, 148 and 142 ms, then two. `read` is 40, 66, 98, 120, no value, 110, 96, 84, 70, 58, 64, 82, 96 and 104; `write` is 150, 132, 112, 92, 84, 78, 88, 104, 128, 140, 122, 100, 84 and 72.

```wireframe 80x18 id=line-dots-80
200 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⢀⠤⣀┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
                                ⡠⠔⠁  ⠑⢄                           ⢀⣀⣀⣀⡀
              ⢀⣀            ⢀⣀⠤⠊       ⠑⢄                   ⣀⠤⠒⠒⠉⠉⠁   ⠈⠉● 142 ms
100 ┈┈┈┈┈┈⢀⡠⠔⠊⠁┈⠉⠉⠉⠒⠒⠒⠒⠤⠤⠤⠒⠉⠁┈┈┈┈┈┈┈┈┈┈┈┈⠉⠒⠢⢄⣀┈┈┈┈┈┈┈┈┈⣀⣀⠤⠒⠉┈┈┈┈┈┈┈┈┈┈┈┈┈
    ⡠⠤⠤⠒⠒⠉⠁                                   ⠉⠉⠑⠒⠒⠢⠒⠊⠉

  0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
    Mon                 Wed                       Fri                 Sun

       ● read   ■ write
150 ms ⠉⠒⠒⠤⢄⣀┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⣀⣀⡠⠤⠤⢄⣀⡀┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
             ⠉⠑⠒⠤⢄⣀⡀ ⣀⠤⠔           ⣀           ⣀⡠⠤⠒⠉⠉       ⠈⠉⠑⠒⠤⢄⡀
                ⣀⠤⠒⠊⠉⠒⠢⠤⣀⣀⣀⣀        ⠉⠉⠒⢒⣢⣤⢤⣤⣒⡒⠉                   ⠈⠉⠒⠢⢤⣄⣠⡤⠤⠒⠒⠒⠒●
    75 ┈┈┈┈┈⢀⡠⠔⠊┈┈┈┈┈┈┈┈┈┈┈┈⠉⠉⠉⠉⠉⠒⠒⠒⠊⠉⠉⠁┈┈┈┈┈⠈⠉⠑⠒⠒⠤⠤⣀⣀⡀┈┈┈┈┈┈┈┈⣀⣀⠤⠔⠒⠊⠉⠁┈┈⠈⠉⠉⠒⠒⠢■
       ⢀⣀⠤⠒⠉⠁                                         ⠈⠉⠉⠊⠉⠉⠉⠉⠉
       ⠁
     0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
       Mon                  Wed                         Fri                  Sun
```

```text
── chars ──
200 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⢀⠤⣀┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
                                ⡠⠔⠁  ⠑⢄                           ⢀⣀⣀⣀⡀
              ⢀⣀            ⢀⣀⠤⠊       ⠑⢄                   ⣀⠤⠒⠒⠉⠉⠁   ⠈⠉● 142 ms
100 ┈┈┈┈┈┈⢀⡠⠔⠊⠁┈⠉⠉⠉⠒⠒⠒⠒⠤⠤⠤⠒⠉⠁┈┈┈┈┈┈┈┈┈┈┈┈⠉⠒⠢⢄⣀┈┈┈┈┈┈┈┈┈⣀⣀⠤⠒⠉┈┈┈┈┈┈┈┈┈┈┈┈┈
    ⡠⠤⠤⠒⠒⠉⠁                                   ⠉⠉⠑⠒⠒⠢⠒⠊⠉

  0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
    Mon                 Wed                       Fri                 Sun

       ● read   ■ write
150 ms ⠉⠒⠒⠤⢄⣀┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⣀⣀⡠⠤⠤⢄⣀⡀┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
             ⠉⠑⠒⠤⢄⣀⡀ ⣀⠤⠔           ⣀           ⣀⡠⠤⠒⠉⠉       ⠈⠉⠑⠒⠤⢄⡀
                ⣀⠤⠒⠊⠉⠒⠢⠤⣀⣀⣀⣀        ⠉⠉⠒⢒⣢⣤⢤⣤⣒⡒⠉                   ⠈⠉⠒⠢⢤⣄⣠⡤⠤⠒⠒⠒⠒●
    75 ┈┈┈┈┈⢀⡠⠔⠊┈┈┈┈┈┈┈┈┈┈┈┈⠉⠉⠉⠉⠉⠒⠒⠒⠊⠉⠉⠁┈┈┈┈┈⠈⠉⠑⠒⠒⠤⠤⣀⣀⡀┈┈┈┈┈┈┈┈⣀⣀⠤⠔⠒⠊⠉⠁┈┈⠈⠉⠉⠒⠒⠢■
       ⢀⣀⠤⠒⠉⠁                                         ⠈⠉⠉⠊⠉⠉⠉⠉⠉
       ⠁
     0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
       Mon                  Wed                         Fri                  Sun
── style ──
ddd.bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbaaabbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
................................aaa..aa...........................aaaaa
..............aa............aaaa.......aa...................aaaaaaa...aaa.BBBBBB
ddd.bbbbbbaaaaabaaaaaaaaaaaaabbbbbbbbbbbbaaaaabbbbbbbbbaaaaabbbbbbbbbbbbb
....aaaaaaa...................................aaaaaaaaa

..d.bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
....ddd.................ddd.......................ddd.................ddd

.......a.dddd...p.ddddd
ddd.dd.ppppppbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbppppppppbbbbbbbbbbbbbbbbbbb
.............ppppppp.aaa...........a...........pppppp.......ppppppp
................aaappppppppp........aaapppppppp...................ppppppppaaaaaa
....dd.bbbbbaaaabbbbbbbbbbbbppppppppppppbbbbbaaaaaaaaaabbbbbbbbaaaaaaaabbppppppp
.......aaaaaa.........................................aaaaaaaaa
.......a
.....d.bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
.......ddd..................ddd.........................ddd..................ddd
── legend ──
.  default
a  fg=accent -- a bar, line, area or segment in `accent`; the colour a chart starts with
p  fg=pending -- the same in `pending`
b  fg=border -- grid lines, stubs, the empty level
d  fg=secondary -- scale numbers, labels, series names, the summary
B  fg=primary bold -- the last value, the total, a reading
```

```wireframe 40x18 id=line-dots-40
200 ┈┈┈┈┈┈┈┈┈┈┈┈┈⣄┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
                ⡜⠈⢆           ⢀⣀
        ⢀     ⢀⠜  ⠈⢆       ⢀⠖⠉⠁ ● 142 ms
100 ┈┈⢀⠔⠁⠉⠑⠒⠤⠔⠁┈┈┈┈⠈⠢⡀┈┈┈⢀⡰⠁┈┈┈┈┈
    ⡠⠒⠁              ⠈⠑⠢⠊⠁

  0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
    Mon     Wed       Fri     Sun

       ● read   ■ write
150 ms ⠑⠢⣀┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⣀⠤⢄┈┈┈┈┈┈┈┈┈
          ⠑⠢⡀⢀⠔    ⢀     ⣀⠔⠉   ⠉⠢⣀
           ⢀⠞⠑⠤⣀⡀   ⠉⠒⣤⣔⡊         ⠑⢤⣠⠔⠒●
    75 ┈┈⢀⠔⠁┈┈┈┈⠈⠉⠑⠒⠊⠉┈┈⠈⠑⠢⢄⡀┈┈┈⣀⠤⠊⠁┈⠉⠒■
       ⢀⠔⠁                  ⠈⠑⠉⠉
       ⠁
     0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
       Mon      Wed         Fri      Sun
```

### Joined lines

`chartLineStyle(.joined)`, an environment modifier, draws the lines of every chart inside it as one solid stroke with a corner at every step. It is the clearer of the two for a value that holds and then jumps; the default, `.braille`, is the clearer one for a value that moves, since a slope looks like a slope. A described chart has no field for it and draws the default. Areas, bars, sparklines and ASCII draw the same in both styles. The same values:

```wireframe 80x18 id=joined-80
200 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈╭╮┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
                                ╭──╯╰──╮
              ╭╮             ╭──╯      ╰─╮                  ╭───────────● 142 ms
100 ┈┈┈┈┈┈╭───╯╰─────────────╯┈┈┈┈┈┈┈┈┈┈┈╰─────╮┈┈┈┈┈┈┈╭────╯┈┈┈┈┈┈┈┈┈┈┈┈
    ──────╯                                    ╰───────╯

  0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
    Mon                 Wed                       Fri                 Sun

       ● read   ■ write
150 ms ─────╮┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈╭─╮┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
            ╰─────╮   ╭──                       ╭───────╯ ╰──────╮
                 ╭╰────────╮       ─────╭───────╯                ╰──────╮──────●
    75 ┈┈┈┈┈┈╭───╯┈┈┈┈┈┈┈┈┈╰────────────╯┈┈┈┈╰─────────╮┈┈┈┈┈╭────────╯┈╰──────■
       ──────╯                                         ╰─────╯

     0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
       Mon                  Wed                         Fri                  Sun
```

```text
── chars ──
200 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈╭╮┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
                                ╭──╯╰──╮
              ╭╮             ╭──╯      ╰─╮                  ╭───────────● 142 ms
100 ┈┈┈┈┈┈╭───╯╰─────────────╯┈┈┈┈┈┈┈┈┈┈┈╰─────╮┈┈┈┈┈┈┈╭────╯┈┈┈┈┈┈┈┈┈┈┈┈
    ──────╯                                    ╰───────╯

  0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
    Mon                 Wed                       Fri                 Sun

       ● read   ■ write
150 ms ─────╮┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈╭─╮┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
            ╰─────╮   ╭──                       ╭───────╯ ╰──────╮
                 ╭╰────────╮       ─────╭───────╯                ╰──────╮──────●
    75 ┈┈┈┈┈┈╭───╯┈┈┈┈┈┈┈┈┈╰────────────╯┈┈┈┈╰─────────╮┈┈┈┈┈╭────────╯┈╰──────■
       ──────╯                                         ╰─────╯

     0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
       Mon                  Wed                         Fri                  Sun
── style ──
ddd.bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbaabbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
................................aaaaaaaa
..............aa.............aaaa......aaa..................aaaaaaaaaaaaa.BBBBBB
ddd.bbbbbbaaaaaaaaaaaaaaaaaaaabbbbbbbbbbbaaaaaaabbbbbbbaaaaaabbbbbbbbbbbb
....aaaaaaa....................................aaaaaaaaa

..d.bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
....ddd.................ddd.......................ddd.................ddd

.......a.dddd...p.ddddd
ddd.dd.ppppppbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbpppbbbbbbbbbbbbbbbbbbbbb
............ppppppp...aaa.......................ppppppppp.pppppppp
.................apppppppppp.......aaaaappppppppp................ppppppppaaaaaaa
....dd.bbbbbbaaaaabbbbbbbbbppppppppppppppbbbbaaaaaaaaaaabbbbbaaaaaaaaaabpppppppp
.......aaaaaaa.........................................aaaaaaa

.....d.bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
.......ddd..................ddd.........................ddd..................ddd
── legend ──
.  default
a  fg=accent -- a bar, line, area or segment in `accent`; the colour a chart starts with
p  fg=pending -- the same in `pending`
b  fg=border -- grid lines, stubs, the empty level
d  fg=secondary -- scale numbers, labels, series names, the summary
B  fg=primary bold -- the last value, the total, a reading
```

- **Rows.** Lines, grid lines, marks and the last value stand in row `round(f * (R - 1))`. One height a row makes 118 and 148 stand level here, where braille tells them apart.
- **Corners.** A line is `─` in its columns, as [Columns](#from-a-value-to-a-cell) counts them for a plot of `P`. Where the row changes, the later column holds the turn: `╯` below and `╭` above on the way up, `╮` above and `╰` below on the way down, and `│` in the rows between.
- **Lines that meet.** The later series covers the cell, so it cuts the earlier line, and a corner beside a crossing can look like a turn from one line into the other. A value with none on either side takes its series' mark, as in braille.

### area

```wireframe 80x9 id=area-80
30 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
                                          ▁▁▁▁▂▂▂▂▂▃▃▃▃▃▄▄▄▄▄▄▅▅▅▅▅▆▆▆▆▆ 24.8 GB
   ▂▂▂▃▃▃▃▃▃▄▄▄▄▄▅▅▅▅▅▆▆▆▆▇▇▇▇▇▇▇▇▇▇▇╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌ quota
15 █████████████████████████████████████████████████████████████████████
   █████████████████████████████████████████████████████████████████████
   █████████████████████████████████████████████████████████████████████
 0 █████████████████████████████████████████████████████████████████████
   Mon                   Wed                   Fri                   Sun
disk used
```

```text
── chars ──
30 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
                                          ▁▁▁▁▂▂▂▂▂▃▃▃▃▃▄▄▄▄▄▄▅▅▅▅▅▆▆▆▆▆ 24.8 GB
   ▂▂▂▃▃▃▃▃▃▄▄▄▄▄▅▅▅▅▅▆▆▆▆▇▇▇▇▇▇▇▇▇▇▇╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌ quota
15 █████████████████████████████████████████████████████████████████████
   █████████████████████████████████████████████████████████████████████
   █████████████████████████████████████████████████████████████████████
 0 █████████████████████████████████████████████████████████████████████
   Mon                   Wed                   Fri                   Sun
disk used
── style ──
dd.bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
..........................................AAAAAAAAAAAAAAAAAAAAAAAAAAAAAA.BBBBBBB
...AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww.ddddd
dd.AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
...AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
...AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
.d.AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
...ddd...................ddd...................ddd...................ddd
dddd.dddd
── legend ──
.  default
b  fg=border -- grid lines, stubs, the empty level
d  fg=secondary -- scale numbers, labels, series names, the summary
B  fg=primary bold -- the last value, the total, a reading
A  fg=soft(accent) -- the fill of a single area in `accent`
w  fg=contrast bg=soft(accent) -- a mark across the fill; `warning` would not read on it
```

```wireframe 40x9 id=area-40
30 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
                   ▁▁▂▂▃▃▄▄▅▅▆▆▆ 24.8 GB
   ▂▂▃▃▃▄▅▅▆▇▇▇▇▇╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌ quota
15 █████████████████████████████
   █████████████████████████████
   █████████████████████████████
 0 █████████████████████████████
   Mon     Wed       Fri     Sun
disk used
```

```wireframe 120x9 id=area-120
30 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
                                                                 ▁▁▁▁▁▁▁▂▂▂▂▂▂▂▃▃▃▃▃▃▃▃▄▄▄▄▄▄▄▄▅▅▅▅▅▅▅▅▅▆▆▆▆▆▆▆▆ 24.8 GB
   ▂▂▂▂▂▃▃▃▃▃▃▃▃▃▃▄▄▄▄▄▄▄▄▅▅▅▅▅▅▆▆▆▆▆▆▆▇▇▇▇▇▇▇▇▇▇▇▇▇▇▇▇▇▇╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌ quota
15 █████████████████████████████████████████████████████████████████████████████████████████████████████████████
   █████████████████████████████████████████████████████████████████████████████████████████████████████████████
   █████████████████████████████████████████████████████████████████████████████████████████████████████████████
 0 █████████████████████████████████████████████████████████████████████████████████████████████████████████████
   Mon                                Wed                                 Fri                                Sun
disk used
```

### donut

```wireframe 80x17 id=donut-80
1.2k req  requests
████████████████████████████████████████
■ api                      552 req   46%
■ web                      288 req   24%
■ worker                   216 req   18%
■ cron                     144 req   12%

64 GB  used
████████████████████████
■ apps       40 GB   63%
■ cache      24 GB   38%
■ empty       0 GB    0%

882  tokens
████████████████████████████████████████████████████████
████████████████████████████████████████████████████████
■ tokens                                       882  100%
```

```text
── chars ──
1.2k req  requests
████████████████████████████████████████
■ api                      552 req   46%
■ web                      288 req   24%
■ worker                   216 req   18%
■ cron                     144 req   12%

64 GB  used
████████████████████████
■ apps       40 GB   63%
■ cache      24 GB   38%
■ empty       0 GB    0%

882  tokens
████████████████████████████████████████████████████████
████████████████████████████████████████████████████████
■ tokens                                       882  100%
── style ──
BBBBBBBB..dddddddd
aaaaaaaaaaaaaaaaaaiiiiiiiiiipppppppwwwww
a....................................ddd
i....................................ddd
p....................................ddd
w....................................ddd

BBBBB..dddd
aaaaaaaaaaaaaaappppppppp
a....................ddd
p....................ddd
i.....................dd

BBB..dddddd
ssssssssssssssssssssssssssssssssssssssssssssssssssssssss
ssssssssssssssssssssssssssssssssssssssssssssssssssssssss
s...................................................dddd
── legend ──
.  default
a  fg=accent -- a bar, line, area or segment in `accent`; the colour a chart starts with
p  fg=pending -- the same in `pending`
w  fg=warning -- the same in `warning`, and a mark with that tone
s  fg=success -- the same in `success`
i  fg=info -- the same in `info`
d  fg=secondary -- scale numbers, labels, series names, the summary
B  fg=primary bold -- the last value, the total, a reading
```

```wireframe 40x17 id=donut-40
1.2k req  requests
████████████████████████████████████████
■ api                      552 req   46%
■ web                      288 req   24%
■ worker                   216 req   18%
■ cron                     144 req   12%

64 GB  used
████████████████████████
■ apps       40 GB   63%
■ cache      24 GB   38%
■ empty       0 GB    0%

882  tokens
████████████████████████████████████████
████████████████████████████████████████
■ tokens                       882  100%
```

```wireframe 120x17 id=donut-120
1.2k req  requests
████████████████████████████████████████
■ api                      552 req   46%
■ web                      288 req   24%
■ worker                   216 req   18%
■ cron                     144 req   12%

64 GB  used
████████████████████████
■ apps       40 GB   63%
■ cache      24 GB   38%
■ empty       0 GB    0%

882  tokens
████████████████████████████████████████████████████████
████████████████████████████████████████████████████████
■ tokens                                       882  100%
```

A part that is zero, negative or missing keeps its row and takes no cells of the bar.

### Beside a live log

A pane 38 columns wide, fed one value a second and holding the last 27. The lines read in each second, oldest first, are 229, 224, 218, 224, 240, 262, 256, 246, 240, 246, 252, 246, 234, 231, 228, 240, 252, 268, 284, 278, 268, 259, 262, 271, 274, 262 and 257; then 262, and then 284 and 305.

```wireframe 80x16 id=side-pane-80
14:02:17  GET /v1/runs 200              │ 300 ┈┈┈┈┈▁┈┈┈┈┈┈┈┈┈┈┈▂▅▄▂┈▁▃▃▁┈
14:02:18  cache hit user:812            │     ▃▂▁▂▅██▆▅▆▇▆▄▃▃▅▇██████████ 257 /s
14:02:19  GET /v1/runs/88 200           │     ███████████████████████████
14:02:20  queue depth 14                │ 150 ███████████████████████████
14:02:21  POST /v1/events 202           │     ███████████████████████████
14:02:22  retry worker-3                │     ███████████████████████████
14:02:23  GET /healthz 200              │   0 ███████████████████████████
14:02:24  slow query 412 ms             │     −26 s      −13 s        now
14:02:25  GET /v1/runs 200              │ lines read
14:02:26  cache miss org:17             │
14:02:27  POST /v1/events 202           │
14:02:28  lease renewed                 │
14:02:29  GET /v1/logs 200              │
14:02:30  flush 2.1 MB                  │
14:02:31  GET /v1/runs 200              │
                                        │
```

```text
── chars ──
14:02:17  GET /v1/runs 200              │ 300 ┈┈┈┈┈▁┈┈┈┈┈┈┈┈┈┈┈▂▅▄▂┈▁▃▃▁┈
14:02:18  cache hit user:812            │     ▃▂▁▂▅██▆▅▆▇▆▄▃▃▅▇██████████ 257 /s
14:02:19  GET /v1/runs/88 200           │     ███████████████████████████
14:02:20  queue depth 14                │ 150 ███████████████████████████
14:02:21  POST /v1/events 202           │     ███████████████████████████
14:02:22  retry worker-3                │     ███████████████████████████
14:02:23  GET /healthz 200              │   0 ███████████████████████████
14:02:24  slow query 412 ms             │     −26 s      −13 s        now
14:02:25  GET /v1/runs 200              │ lines read
14:02:26  cache miss org:17             │
14:02:27  POST /v1/events 202           │
14:02:28  lease renewed                 │
14:02:29  GET /v1/logs 200              │
14:02:30  flush 2.1 MB                  │
14:02:31  GET /v1/runs 200              │
                                        │
── style ──
dddddddd................................b.ddd.bbbbbAbbbbbbbbbbbAAAAbAAAAb
dddddddd................................b.....AAAAAAAAAAAAAAAAAAAAAAAAAAA.BBBBBB
dddddddd................................b.....AAAAAAAAAAAAAAAAAAAAAAAAAAA
dddddddd................................b.ddd.AAAAAAAAAAAAAAAAAAAAAAAAAAA
dddddddd................................b.....AAAAAAAAAAAAAAAAAAAAAAAAAAA
dddddddd................................b.....AAAAAAAAAAAAAAAAAAAAAAAAAAA
dddddddd................................b...d.AAAAAAAAAAAAAAAAAAAAAAAAAAA
dddddddd................................b.....ddd.d......ddd.d........ddd
dddddddd................................b.ddddd.dddd
dddddddd................................b
dddddddd................................b
dddddddd................................b
dddddddd................................b
dddddddd................................b
dddddddd................................b
........................................b
── legend ──
.  default
b  fg=border -- grid lines, stubs, the empty level
d  fg=secondary -- scale numbers, labels, series names, the summary
B  fg=primary bold -- the last value, the total, a reading
A  fg=soft(accent) -- the fill of a single area in `accent`
```

The same pane at one second, the next, and two seconds later:

```wireframe 120x9 id=side-pane-120
300 ┈┈┈┈┈▁┈┈┈┈┈┈┈┈┈┈┈▂▅▄▂┈▁▃▃▁┈          300 ┈┈┈┈▁┈┈┈┈┈┈┈┈┈┈┈▂▅▄▂┈▁▃▃▁┈▁ 262 /s   400 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
    ▃▂▁▂▅██▆▅▆▇▆▄▃▃▅▇██████████ 257 /s       ▂▁▂▅██▆▅▆▇▆▄▃▃▅▇███████████                                        ▃ 305 /s
    ███████████████████████████              ███████████████████████████               ▂▅▄▃▂▃▄▃▁▁ ▂▄▆█▇▆▅▅▆▇▅▄▅██
150 ███████████████████████████          150 ███████████████████████████          200 ███████████████████████████
    ███████████████████████████              ███████████████████████████              ███████████████████████████
    ███████████████████████████              ███████████████████████████              ███████████████████████████
  0 ███████████████████████████            0 ███████████████████████████            0 ███████████████████████████
    −26 s      −13 s        now              −26 s      −13 s        now              −26 s      −13 s        now
lines read                               lines read                               lines read
```

```text
── chars ──
300 ┈┈┈┈┈▁┈┈┈┈┈┈┈┈┈┈┈▂▅▄▂┈▁▃▃▁┈          300 ┈┈┈┈▁┈┈┈┈┈┈┈┈┈┈┈▂▅▄▂┈▁▃▃▁┈▁ 262 /s   400 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
    ▃▂▁▂▅██▆▅▆▇▆▄▃▃▅▇██████████ 257 /s       ▂▁▂▅██▆▅▆▇▆▄▃▃▅▇███████████                                        ▃ 305 /s
    ███████████████████████████              ███████████████████████████               ▂▅▄▃▂▃▄▃▁▁ ▂▄▆█▇▆▅▅▆▇▅▄▅██
150 ███████████████████████████          150 ███████████████████████████          200 ███████████████████████████
    ███████████████████████████              ███████████████████████████              ███████████████████████████
    ███████████████████████████              ███████████████████████████              ███████████████████████████
  0 ███████████████████████████            0 ███████████████████████████            0 ███████████████████████████
    −26 s      −13 s        now              −26 s      −13 s        now              −26 s      −13 s        now
lines read                               lines read                               lines read
── style ──
ddd.bbbbbAbbbbbbbbbbbAAAAbAAAAb..........ddd.bbbbAbbbbbbbbbbbAAAAbAAAAbA.BBBBBB...ddd.bbbbbbbbbbbbbbbbbbbbbbbbbbb
....AAAAAAAAAAAAAAAAAAAAAAAAAAA.BBBBBB.......AAAAAAAAAAAAAAAAAAAAAAAAAAA........................................A.BBBBBB
....AAAAAAAAAAAAAAAAAAAAAAAAAAA..............AAAAAAAAAAAAAAAAAAAAAAAAAAA...............AAAAAAAAAA.AAAAAAAAAAAAAAA
ddd.AAAAAAAAAAAAAAAAAAAAAAAAAAA..........ddd.AAAAAAAAAAAAAAAAAAAAAAAAAAA..........ddd.AAAAAAAAAAAAAAAAAAAAAAAAAAA
....AAAAAAAAAAAAAAAAAAAAAAAAAAA..............AAAAAAAAAAAAAAAAAAAAAAAAAAA..............AAAAAAAAAAAAAAAAAAAAAAAAAAA
....AAAAAAAAAAAAAAAAAAAAAAAAAAA..............AAAAAAAAAAAAAAAAAAAAAAAAAAA..............AAAAAAAAAAAAAAAAAAAAAAAAAAA
..d.AAAAAAAAAAAAAAAAAAAAAAAAAAA............d.AAAAAAAAAAAAAAAAAAAAAAAAAAA............d.AAAAAAAAAAAAAAAAAAAAAAAAAAA
....ddd.d......ddd.d........ddd..............ddd.d......ddd.d........ddd..............ddd.d......ddd.d........ddd
ddddd.dddd...............................ddddd.dddd...............................ddddd.dddd
── legend ──
.  default
b  fg=border -- grid lines, stubs, the empty level
d  fg=secondary -- scale numbers, labels, series names, the summary
B  fg=primary bold -- the last value, the total, a reading
A  fg=soft(accent) -- the fill of a single area in `accent`
```

- **What moves:** the fill, one step left a second, and the last value with its row. The labels, the scale and the summary stand still, since the labels name an age and not a time.
- **The column of the last value** is as wide as the longest of the values drawn and the top of the scale, so the plot keeps its width when 99 becomes 100.
- **The scale jumps** when the largest value passes its end, as from 300 to 400 in the last drawing, and falls back when that value has left. A program that wants a still picture sends `max`.
- **As many points as columns** is the steadiest. The plot here is 27 columns and holds 27 points, a column to a second, so its shape moves left whole. With fewer points some columns stand between two, with more some points share a column, and which ones do changes as they move, so a peak can change its shape by a column from one second to the next.

### Reading a value

While the pointer is over a plot, a hairline stands in the column of the nearest point, each series has its mark on it, and the reading takes the place of the labels under the plot, where it covers no data. The hairline is drawn across the fill of an area as a [mark](#anatomy) is, in `secondary` where that reads, and across a cell an area only partly covers where that cell has a second fill behind. Nothing else moves. A point's `title` replaces its reading.

```wireframe 80x13 id=reading-series-80
       ● p50   ■ p95   ▲ p99
100 ms ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈│┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
             ⢀⣀⣀⣀⣀⣀⠤⠤⠤⠤⠤⠔⠒⠒⠒⠒⠒⠉⠉⠉⠉⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠤⠤⠤⣀⣀⣀    │
       ⠒⠉⠉⠉⠉⠉⠁                                     ⠉⠉⠉⠒▲⠒⠒⠒⠤⠤⠤⠤⠤⠤⠤⣀⣀⡠⠤⠤⠤⠔⠒⠒⠒⠊⠉⠉▲
                                                       │
                                                       │                    ⣀⡠⠤■
    50 ┈⢀⣀⣀⣀⣀⣀⣀⣀⣀⣀⠤⠄┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⠐⠒⠒⠒⠤⠤⠤⣀⣀⣀⡀┈│┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⣀⠤⠔⠒⠉┈┈┈┈
       ⠉⠁                                            ⠈⠉■⠉⠉⠑⠒⠒⠒⠒⠒⠒⠢⠤⠤⠒⠊⠉
                                                       │
                                                       │
       ⠤⠤⠤⠤⠤⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠢⠤⠤●⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠔●
     0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈│┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
                                    Fri · p50 12 ms · p95 44 ms · p99 79 ms
```

```text
── chars ──
       ● p50   ■ p95   ▲ p99
100 ms ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈│┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
             ⢀⣀⣀⣀⣀⣀⠤⠤⠤⠤⠤⠔⠒⠒⠒⠒⠒⠉⠉⠉⠉⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠤⠤⠤⣀⣀⣀    │
       ⠒⠉⠉⠉⠉⠉⠁                                     ⠉⠉⠉⠒▲⠒⠒⠒⠤⠤⠤⠤⠤⠤⠤⣀⣀⡠⠤⠤⠤⠔⠒⠒⠒⠊⠉⠉▲
                                                       │
                                                       │                    ⣀⡠⠤■
    50 ┈⢀⣀⣀⣀⣀⣀⣀⣀⣀⣀⠤⠄┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⠐⠒⠒⠒⠤⠤⠤⣀⣀⣀⡀┈│┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⣀⠤⠔⠒⠉┈┈┈┈
       ⠉⠁                                            ⠈⠉■⠉⠉⠑⠒⠒⠒⠒⠒⠒⠢⠤⠤⠒⠊⠉
                                                       │
                                                       │
       ⠤⠤⠤⠤⠤⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠢⠤⠤●⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠔●
     0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈│┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
                                    Fri · p50 12 ms · p95 44 ms · p99 79 ms
── style ──
.......a.ddd...p.ddd...w.ddd
ddd.dd.bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbdbbbbbbbbbbbbbbbbbbbbbbbb
.............wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww....d
.......wwwwwww.....................................wwwwwwwwwwwwwwwwwwwwwwwwwwwww
.......................................................d
.......................................................d....................pppp
....dd.bppppppppppppbbbbbbbbbbbbbbbbbbbbbbbpppppppppppbdbbbbbbbbbbbbbbbpppppbbbb
.......pp............................................pppppppppppppppppp
.......................................................d
.......................................................d
.......aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
.....d.bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbdbbbbbbbbbbbbbbbbbbbbbbbb
....................................BBB.B.BBB.BB.BB.B.BBB.BB.BB.B.BBB.BB.BB
── legend ──
.  default
a  fg=accent -- a bar, line, area or segment in `accent`; the colour a chart starts with
p  fg=pending -- the same in `pending`
w  fg=warning -- the same in `warning`, and a mark with that tone
b  fg=border -- grid lines, stubs, the empty level
d  fg=secondary -- scale numbers, labels, series names, the summary
B  fg=primary bold -- the last value, the total, a reading
```

Bars, a line and a donut at 40 columns. On a donut the row of the part under the pointer turns bold and the others recede; a part's `title` replaces its label, value and share.

```wireframe 40x4 id=reading-bars-40
     7   5   9
 3  ▅▅▅ ▁▁▁ ███  4   1   2
▆▆▆ ███ ███ ███ ███ ▃▃▃ ▄▄▄
  Tue · 7
```

```wireframe 40x8 id=reading-line-40
200 ⢄⡀┈┈┈┈┈┈┈⠢⢄⡀┈┈┈│┈┈┈┈┈┈┈⣀⣀⡀┈⢀● 182 ms
     ⠈⠉⠉⠒      ⠈⠑⠢⠤●⠤⠤⠒⠒⠉⠉⠉  ⠈⠉⠁
                   │
100 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈│┈┈┈┈┈┈┈┈┈┈┈┈┈
                   │
                   │
  0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈│┈┈┈┈┈┈┈┈┈┈┈┈┈
                150 ms
```

```wireframe 40x6 id=reading-donut-40
1.2k req  requests
████████████████████████████████████████
■ api                      552 req   46%
■ web                      288 req   24%
■ worker                   216 req   18%
■ cron                     144 req   12%
```

```text
── chars ──
1.2k req  requests
████████████████████████████████████████
■ api                      552 req   46%
■ web                      288 req   24%
■ worker                   216 req   18%
■ cron                     144 req   12%
── style ──
BBBBBBBB..dddddddd
aaaaaaaaaaaaaaaaaaiiiiiiiiiipppppppwwwww
a.dddddddddddddddddddddddddddddddddddddd
i.BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBDDD
p.dddddddddddddddddddddddddddddddddddddd
w.dddddddddddddddddddddddddddddddddddddd
── legend ──
.  default
a  fg=accent -- a bar, line, area or segment in `accent`; the colour a chart starts with
p  fg=pending -- the same in `pending`
w  fg=warning -- the same in `warning`, and a mark with that tone
i  fg=info -- the same in `info`
d  fg=secondary -- scale numbers, labels, series names, the summary
B  fg=primary bold -- the last value, the total, a reading
D  fg=secondary bold -- the share of the part being read
```

A heatmap and a sparkline write the reading on the summary's row, a heatmap from `tips`. Without a summary they have no such row and show no reading, so the pointer never changes a chart's height.

### One value

```wireframe 40x7 id=one-value-40
  3 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈● 3 ms


1.5 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈


  0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
```

```wireframe 40x6 id=one-bar-40
 3
███
███
███
███
Mon
```

### No values

The grid stands with no numbers, and `–` where the last value would be. With `min` and `max` sent the scale shows, and the room of the last value is held at the width of the highest number with its unit, here `100%`, so the first value moves nothing. The words for "nothing yet" belong to the view around it.

```wireframe 40x7 id=no-values-40
┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈


┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈


┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈ –
```

```text
── chars ──
┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈


┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈


┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈ –
── style ──
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb


bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb


bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb.B
── legend ──
.  default
b  fg=border -- grid lines, stubs, the empty level
B  fg=primary bold -- the last value, the total, a reading
```

```wireframe 40x7 id=no-values-domain-40
100 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈


 50 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈


  0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈ –
```

```wireframe 40x5 id=no-bars-40



┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
jobs per day
```

```wireframe 40x2 id=no-shares-40
0  requests
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
```

### All equal

```wireframe 40x7 id=all-equal-40
  5 ⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉● 5


2.5 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈


  0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
```

```wireframe 40x7 id=all-zero-40






0 ⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀● 0
```

```wireframe 40x4 id=equal-bars-40
 5   5   5
███ ███ ███
███ ███ ███
Mon Tue Wed
```

### Negative and missing values

A scale that runs below zero has its middle grid line at zero. An area fills from its lowest row, not from zero. Bars have no way down: a negative one is a stub that prints its value, and a missing one is a stub with none. The area and the line below both hold 4, −3, 2, −6 and 8.

```wireframe 40x7 id=negative-area-40
 8 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈▁█ 8
                                  ▂██
   █▅▁                           ▃███
 0 ┈┈┈▆▃┈┈┈┈┈┈┈┈┈▂▄▆┈▅▁┈┈┈┈┈┈┈┈┈▅┈┈┈┈
   █████▇▄   ▁▃▆███████▅▁      ▆█████
   ████████▅▇████████████▅▁   ▇██████
−6 ████████████████████████▅▁████████
```

```text
── chars ──
 8 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈▁█ 8
                                  ▂██
   █▅▁                           ▃███
 0 ┈┈┈▆▃┈┈┈┈┈┈┈┈┈▂▄▆┈▅▁┈┈┈┈┈┈┈┈┈▅┈┈┈┈
   █████▇▄   ▁▃▆███████▅▁      ▆█████
   ████████▅▇████████████▅▁   ▇██████
−6 ████████████████████████▅▁████████
── style ──
.d.bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbAA.B
..................................AAA
...AAA...........................AAAA
.d.888AAbbbbbbbbbAAA8AAbbbbbbbbbA8888
...AAAAAAA...AAAAAAAAAAAA......AAAAAA
...AAAAAAAAAAAAAAAAAAAAAAAA...AAAAAAA
dd.AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
── legend ──
.  default
b  fg=border -- grid lines, stubs, the empty level
d  fg=secondary -- scale numbers, labels, series names, the summary
B  fg=primary bold -- the last value, the total, a reading
A  fg=soft(accent) -- the fill of a single area in `accent`
8  fg=contrast bg=soft(accent) -- the zero line over the fill
```

```wireframe 40x7 id=negative-line-40
 8 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⢀● 8
                                  ⢠⠊
   ⠑⠢⡀                           ⡠⠃
 0 ┈┈⠈⠑⢄┈┈┈┈┈┈┈┈┈⡠⠔⠊⠑⠢⡀┈┈┈┈┈┈┈┈┈⡔⠁┈┈┈
        ⠉⠢⡀  ⢀⠤⠒⠉     ⠈⠢⡀     ⢀⠎
          ⠈⠑⠊⠁          ⠈⠢⡀  ⢠⠊
−6 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⠈⠢⡰⠁┈┈┈┈┈┈┈
```

```wireframe 40x6 id=missing-bars-40
                 8
 4              ███
▁▁▁             ███
███ −3       0  ███
███ ▁▁▁ ▁▁▁ ▁▁▁ ███
Mon Tue Wed Thu Fri
```

### Very many points

A line of 600 values and 200 bars, at 40 columns. Value `i` of the line, from 0, is `round(60 + 30 * sin(i / 18) + 12 * sin(i / 4))` ms; value `i` of the bars is `round(60 + 30 * sin(i / 18))`.

```wireframe 40x7 id=many-points-40
120 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
     ⡏⡆   ⡖⠤⡀   ⡏⡆   ⡦⠤⡀   ⡗⡄   ● 78 ms
    ⠑⠁⡧⡀ ⢀⠇ ⡇  ⡗⠁⡧⡀ ⢠⠃ ⡇ ⢀⠗⠁⠧⡀ ⢸
 60 ┈┈┈⡇┈⡎┈┈⢇┈⢰⠁┈┈⡇⢠⠊┈┈⣇┈⢸┈┈┈⡇⢠⠊┈
       ⠑⠜    ⠗⠊   ⠣⠜    ⡷⠁   ⠧⡸

  0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
```

```wireframe 40x4 id=many-bars-40
 ▂▅▇███▇▆▄▁            ▁▄▆▇███▇▅▃
███████████▇▄▁      ▁▃▆███████████▅▃
██████████████▇▅▄▄▅▆█████████████████▆▄▃
████████████████████████████████████████
```

### Too little room

A line at 30, 20 and 12 columns, then a donut and a heatmap at 20.

```wireframe 30x8 id=line-30
⢄┈┈┈┈┈┈⠢⣀┈┈┈┈┈┈┈┈┈⣀⣀⡀┈● 182 ms
 ⠉⠉⠒     ⠉⠒⠤⡠⠤⠔⠒⠉⠉  ⠈⠉

┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈


┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
Mon   Wed     Fri   Sun
```

```wireframe 20x8 id=line-20
⢄┈┈┈┈┈⠢⣀┈┈┈┈┈┈┈⢀⣀⡀┈●
 ⠉⠉⠂    ⠑⠢⢄⠤⠔⠒⠉⠁ ⠈⠉

┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈


┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
Mon  Wed    Fri  Sun
```

```wireframe 12x8 id=line-12
⢄┈┈⠐⢄┈┈┈┈⢀⡀●
 ⠉⠂  ⠑⡤⠔⠊⠁⠈

┈┈┈┈┈┈┈┈┈┈┈┈


┈┈┈┈┈┈┈┈┈┈┈┈
  Wed    Sun
```

```wireframe 20x17 id=donut-20
1.2k req  requests
████████████████████
■ api  552 req   46%
■ web  288 req   24%
■ wor… 216 req   18%
■ cron 144 req   12%

64 GB  used
████████████████████
■ apps   40 GB   63%
■ cache  24 GB   38%
■ empty   0 GB    0%

882  tokens
████████████████████
████████████████████
■ tokens   882  100%
```

```wireframe 20x4 id=heatmap-20
        Oct     Nov
Mon ░▒▓█░▒█·▒▓█░▒▓█░
    █·▒▓█░▒▓█░▒█·▒▓█
Wed ▒▓█░▒█·▒▓█░▒▓█░▒
```

## ASCII

Styles are the ones above. A sparkline draws the eight steps `_,-:+*#@`; a taller chart fills whole cells with `#`, and several areas and the parts of a donut take `#`, `:`, `+` and `-` in turn. So `=` is only ever a mark line and `.` only the grid or an empty cell of a heatmap. A line is `_` and `-` with `|` between rows, whichever [line style](#joined-lines) is set, and the marks of the series `*`, `o`, `x`, `+`, `#`, `@`, `%` and `&`. Several lines draw their mark on their points, at least four columns apart, not only at the end, in colour as without it.

```wireframe 40x22 id=ascii-bars-40
     7   5   9
 3  ###     ###  4   1   2
### ### ### ### ### ### ###
Mon Tue Wed Thu Fri Sat Sun

     8      12
 6 ================ target
### ###     ###
### ###  0  ### -2
### ### ___ ### ___
Mon Tue Wed Thu Fri
jobs per day

         8
        ###
        ###
     5  ###
    ### ###
 2  ### ###
    ### ###
### ### ###
### ### ###
```

```wireframe 40x4 id=ascii-spark-40
:,-++#*#+:*@#+#
queue wait, past 15 min

,_@
```

```wireframe 40x27 id=ascii-line-40
200 __.......-__...........___._* 182 ms
      ---       --____-----   -

100 .............................


  0 .............................
    Mon     Wed       Fri     Sun
response time, last 7 days

80 _____________________*........... now

 0 .................................
   00h       06h       12h       18h

100% ..............................

     ====================___------* goal
                      ---
           _
  50 ..._--........................
     _--



   0 ..............................
     Jan  Feb   Mar  Apr   May  Jun
```

```wireframe 40x19 id=ascii-series-40
       * p50   o p95   x p99
100 ms .................................
          __x__---x----x___
       x--                 -x-____x__--x

                                      _o
    50 .____o..........o-___........_-..
       o                    o----_o-


       *_---*-----*----*---_*_____*____*
     0 .................................
       Mon       Wed       Fri       Sun

        # read   : write
30 MB/s .......############.............
         ####################:##########
      0 ::::::::::::::::::::::::::::::::
        06h      12h        18h      24h
```

```wireframe 40x9 id=ascii-area-40
30 .............................
                         ####### 24.8 GB
   ============================= quota
15 #############################
   #############################
   #############################
 0 #############################
   Mon     Wed       Fri     Sun
disk used
```

```wireframe 40x15 id=ascii-heatmap-40
    Sep Oct Nov
Mon ..--++**##
    --..++**##--
Wed ++++..--##++
    ##**++--....
Fri --++**##++--
412 builds

-*#
.+
##+

## ++ --
++ ** ..
** -- ##
```

```wireframe 40x17 id=ascii-donut-40
1.2k req  requests
##################::::::::::+++++++-----
# api                      552 req   46%
: web                      288 req   24%
+ worker                   216 req   18%
- cron                     144 req   12%

64 GB  used
###############:::::::::
# apps       40 GB   63%
: cache      24 GB   38%
+ empty       0 GB    0%

882  tokens
########################################
########################################
# tokens                       882  100%
```

## Without colour

Several lines draw their mark on their points, at least four columns apart, as in [ASCII](#ascii). Several areas and the parts of a donut take a fill each, `█`, `░`, `▓` and `▒`, in whole cells and not `soft`: a cell is filled by a series that covers half of it or more, and always in the lowest row, so these move by rows and not by eighths. A bar's tone is lost; its value and label stay.

```wireframe 40x22 id=no-colour-bars-40
     7   5   9
 3  ▅▅▅ ▁▁▁ ███  4   1   2
▆▆▆ ███ ███ ███ ███ ▃▃▃ ▄▄▄
Mon Tue Wed Thu Fri Sat Sun

     8      12
 6 ╌▂▂▂╌╌╌╌╌╌╌╌╌╌╌╌ target
▄▄▄ ███     ███
███ ███  0  ███ −2
███ ███ ▁▁▁ ███ ▁▁▁
Mon Tue Wed Thu Fri
jobs per day

         8
        ███
        ███
     5  ███
    ███ ███
 2  ███ ███
▁▁▁ ███ ███
███ ███ ███
███ ███ ███
```

```text
── chars ──
     7   5   9
 3  ▅▅▅ ▁▁▁ ███  4   1   2
▆▆▆ ███ ███ ███ ███ ▃▃▃ ▄▄▄
Mon Tue Wed Thu Fri Sat Sun

     8      12
 6 ╌▂▂▂╌╌╌╌╌╌╌╌╌╌╌╌ target
▄▄▄ ███     ███
███ ███  0  ███ −2
███ ███ ▁▁▁ ███ ▁▁▁
Mon Tue Wed Thu Fri
jobs per day

         8
        ███
        ███
     5  ███
    ███ ███
 2  ███ ███
▁▁▁ ███ ███
███ ███ ███
███ ███ ███
── style ──



ddd.ddd.ddd.ddd.ddd.ddd.ddd


............xxx.....dddddd


........ddd.....ddd
ddd.ddd.ddd.ddd.ddd
dddd.ddd.ddd










── legend ──
.  default
d  dim -- grid lines, stubs, scale numbers, labels, series names, the summary, the fill of a single area
x  reverse -- a mark across a full cell of a bar
```

```wireframe 40x4 id=no-colour-spark-40
▄▂▃▅▅▇▆▇▅▄▆█▇▅▇
queue wait, past 15 min

▂▁█
```

```wireframe 40x27 id=no-colour-line-40
200 ⢄⡀┈┈┈┈┈┈┈⠢⢄⡀┈┈┈┈┈┈┈┈┈┈┈⣀⣀⡀┈⢀● 182 ms
     ⠈⠉⠉⠒      ⠈⠑⠢⠤⢄⠤⠤⠒⠒⠉⠉⠉  ⠈⠉⠁

100 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈


  0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
    Mon     Wed       Fri     Sun
response time, last 7 days

80 ⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⣀⠤⠤⠤⠤⠤⠤⠤⠤●┈┈┈┈┈┈┈┈┈┈┈ now

 0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
   00h       06h       12h       18h

100% ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈

     ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌⣀⣀⠤⠔⠒⠒⠒⠒⠒● goal
                      ⠐⠊⠉
           ⡀
  50 ┈┈⢀⡠⠒⠉┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
     ⠔⠊⠁



   0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
     Jan  Feb   Mar  Apr   May  Jun
```

```wireframe 40x19 id=no-colour-series-40
       ● p50   ■ p95   ▲ p99
100 ms ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
          ⣀⣀▲⠤⠤⠒⠒⠊▲⠑⠒⠒⠒▲⠤⢄⣀
       ▲⠉⠉                 ⠉▲⠒⠢⠤⠤⢄▲⠤⠔⠒⠊▲

                                      ⡠■
    50 ┈⣀⣀⣀⣀■┈┈┈┈┈┈┈┈┈┈■⠒⠤⢄⣀┈┈┈┈┈┈┈⢀⡠⠊┈┈
       ■                    ■⠉⠒⠒⠒⠢■⠁


       ●⠤⠔⠒⠒●⠒⠒⠒⠒⠒●⠒⠒⠒⠒●⠒⠒⠒⠢●⠤⠤⠤⠤⠤●⠤⠤⠤⠤●
     0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
       Mon       Wed       Fri       Sun

        █ read   ░ write
30 MB/s ┈┈┈┈┈┈┈████████████┈┈┈┈┈┈┈┈┈┈┈┈┈
         ████████████████████░██████████
      0 ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
        06h      12h        18h      24h
```

```text
── chars ──
       ● p50   ■ p95   ▲ p99
100 ms ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
          ⣀⣀▲⠤⠤⠒⠒⠊▲⠑⠒⠒⠒▲⠤⢄⣀
       ▲⠉⠉                 ⠉▲⠒⠢⠤⠤⢄▲⠤⠔⠒⠊▲

                                      ⡠■
    50 ┈⣀⣀⣀⣀■┈┈┈┈┈┈┈┈┈┈■⠒⠤⢄⣀┈┈┈┈┈┈┈⢀⡠⠊┈┈
       ■                    ■⠉⠒⠒⠒⠢■⠁


       ●⠤⠔⠒⠒●⠒⠒⠒⠒⠒●⠒⠒⠒⠒●⠒⠒⠒⠢●⠤⠤⠤⠤⠤●⠤⠤⠤⠤●
     0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
       Mon       Wed       Fri       Sun

        █ read   ░ write
30 MB/s ┈┈┈┈┈┈┈████████████┈┈┈┈┈┈┈┈┈┈┈┈┈
         ████████████████████░██████████
      0 ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
        06h      12h        18h      24h
── style ──
.........ddd.....ddd.....ddd
ddd.dd.ddddddddddddddddddddddddddddddddd




....dd.d.....dddddddddd.....ddddddd...dd




.....d.ddddddddddddddddddddddddddddddddd
.......ddd.......ddd.......ddd.......ddd

..........dddd.....ddddd
dd.dddd.ddddddd............ddddddddddddd

......d
........ddd......ddd........ddd......ddd
── legend ──
.  default
d  dim -- grid lines, stubs, scale numbers, labels, series names, the summary, the fill of a single area
```

```wireframe 40x9 id=no-colour-area-40
30 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
                   ▁▁▂▂▃▃▄▄▅▅▆▆▆ 24.8 GB
   ▂▂▃▃▃▄▅▅▆▇▇▇▇▇╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌ quota
15 █████████████████████████████
   █████████████████████████████
   █████████████████████████████
 0 █████████████████████████████
   Mon     Wed       Fri     Sun
disk used
```

```text
── chars ──
30 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
                   ▁▁▂▂▃▃▄▄▅▅▆▆▆ 24.8 GB
   ▂▂▃▃▃▄▅▅▆▇▇▇▇▇╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌ quota
15 █████████████████████████████
   █████████████████████████████
   █████████████████████████████
 0 █████████████████████████████
   Mon     Wed       Fri     Sun
disk used
── style ──
dd.ddddddddddddddddddddddddddddd
...................ddddddddddddd.BBBBBBB
...ddddddddddddddxxxxxxxxxxxxxxx.ddddd
dd.ddddddddddddddddddddddddddddd
...ddddddddddddddddddddddddddddd
...ddddddddddddddddddddddddddddd
.d.ddddddddddddddddddddddddddddd
...ddd.....ddd.......ddd.....ddd
dddd.dddd
── legend ──
.  default
d  dim -- grid lines, stubs, scale numbers, labels, series names, the summary, the fill of a single area
x  dim reverse -- a mark across the fill of a single area
B  bold -- the last value, the total, a reading
```

The fill of a single area is dim, and a terminal that dims the glyph alone shows the reversed cells of a mark at full strength, so the mark's row is a brighter band.

A mark, the zero line or the hairline reverses the cells of a solid fill, `█`. Over `░`, `▓` and `▒` reversing would draw every area as the same block, so there it takes every second cell, the hairline every second row, and leaves the fill's glyph in the others, neither reversed. The alternative draws the plain rule over a textured fill, `╌╌╌╌`, which reads as one line and cuts the area in two (owner to weigh).

```wireframe 40x9 id=no-colour-areas-40
   █ api   ░ web
10 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈░░░
                         ░░░░░░░░░
         ░░░░░░░░   ░░░░░░░░░░░░░░
 5 ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░██
   ╌░╌░╌░╌░╌░╌░╌░╌░╌░╌╌╌╌╌╌╌╌╌╌╌╌╌ quota
   ███████████████████████████████
 0 ███████████████████████████████
jobs
```

```text
── chars ──
   █ api   ░ web
10 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈░░░
                         ░░░░░░░░░
         ░░░░░░░░   ░░░░░░░░░░░░░░
 5 ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░██
   ╌░╌░╌░╌░╌░╌░╌░╌░╌░╌╌╌╌╌╌╌╌╌╌╌╌╌ quota
   ███████████████████████████████
 0 ███████████████████████████████
jobs
── style ──
.....ddd.....ddd
dd.dddddddddddddddddddddddddddd
..................................
..................................
.d................................
...d.d.d.d.d.d.d.d.d.rrrrrrrrrrrrr.ddddd
..................................
.d................................
dddd
── legend ──
.  default
d  dim -- grid lines, scale numbers, series names, the summary, a mark's cells on a textured fill
r  reverse -- a mark across a solid fill
```

```wireframe 40x15 id=no-colour-heatmap-40
    Sep Oct Nov
Mon ··░░▒▒▓▓██
    ░░··▒▒▓▓██░░
Wed ▒▒▒▒··░░██▒▒
    ██▓▓▒▒░░····
Fri ░░▒▒▓▓██▒▒░░
412 builds

░▓█
·▒
██▒

██ ▒▒ ░░
▒▒ ▓▓ ··
▓▓ ░░ ██
```

```wireframe 40x17 id=no-colour-donut-40
1.2k req  requests
██████████████████░░░░░░░░░░▓▓▓▓▓▓▓▒▒▒▒▒
█ api                      552 req   46%
░ web                      288 req   24%
▓ worker                   216 req   18%
▒ cron                     144 req   12%

64 GB  used
███████████████░░░░░░░░░
█ apps       40 GB   63%
░ cache      24 GB   38%
▓ empty       0 GB    0%

882  tokens
████████████████████████████████████████
████████████████████████████████████████
█ tokens                       882  100%
```

```text
── chars ──
1.2k req  requests
██████████████████░░░░░░░░░░▓▓▓▓▓▓▓▒▒▒▒▒
█ api                      552 req   46%
░ web                      288 req   24%
▓ worker                   216 req   18%
▒ cron                     144 req   12%

64 GB  used
███████████████░░░░░░░░░
█ apps       40 GB   63%
░ cache      24 GB   38%
▓ empty       0 GB    0%

882  tokens
████████████████████████████████████████
████████████████████████████████████████
█ tokens                       882  100%
── style ──
BBBBBBBB..dddddddd

.....................................ddd
.....................................ddd
.....................................ddd
.....................................ddd

BBBBB..dddd

.....................ddd
.....................ddd
......................dd

BBB..dddddd


....................................dddd
── legend ──
.  default
d  dim -- grid lines, stubs, scale numbers, labels, series names, the summary, the fill of a single area
B  bold -- the last value, the total, a reading
```

## Key table

A chart takes no focus and no keys, as in the reference: nothing on it can be acted on, and a stop in every chart would cost a page of them a Tab each.

| Key     | Precondition | Effect                                      | Consumed |
| ------- | ------------ | ------------------------------------------- | -------- |
| any key | always       | goes on to the view or the layer with focus | no       |

## Mouse table

| Event | Region                 | Precondition            | Effect                                    | Consumed |
| ----- | ---------------------- | ----------------------- | ----------------------------------------- | -------- |
| move  | Plot, its labels       | a point in the chart    | shows the reading of the nearest point    | no       |
| move  | Bar, cell of a heatmap | it has a label or a tip | shows its reading                         | no       |
| move  | Donut's bar or a row   | always                  | marks that part's row                     | no       |
| leave | Chart                  | a reading shows         | puts the labels back                      | no       |
| click | Chart                  | always                  | goes to the view behind, as a row's press | no       |
| wheel | Chart                  | always                  | goes to the page                          | no       |

The nearest point is the one whose column is nearest the pointer's; of two as near, the right one, and in a column that stands for several, the largest. The reading stays on its column when new data comes, so its value changes under it.

### Touch

A tap shows the reading of the point under it, and it stays until a tap elsewhere. The press still goes to the view behind.

## What it reports

Nothing: a chart sends no event. It is one element to assistive technology, an image with a name and a value. The name is the summary, else the donut's caption, else the kind: `Bar chart`, `Trend`, `Activity`, `Line chart`, `Area chart`, `Shares`. The value is a sentence of numbers and never a list of all of them:

- **Line, area, sparkline:** `14 values, last 182 ms, lowest 150 ms, highest 190 ms`. Several series read their names and last values: `p50 13 ms, p95 61 ms, p99 82 ms`.
- **Bars:** up to twelve read whole, `Mon 3, Tue 7, Wed 5`; more read as a line does.
- **Donut:** `1.2k req: api 46%, web 24%, worker 18%, cron 12%`.
- **Heatmap:** its rows, its columns and how many cells are above level 0: `5 by 6, 23 active`.
- **No values:** `No values`.

A change is not announced, or a live chart would never stop talking.

## Described form

- **Kind.** Any `kind` it does not know draws a heatmap, and any `size` it does not know draws `md`.
- **Data.** `series` is read as bars, points, several series (as soon as one entry has `values`; the others are skipped) or parts, by `kind`. `cells`, `rows`, `cols` and `tips` are the heatmap's.
- **Colours.** `token` colours the first series or part, or the whole of the other kinds. The ones after it without a `token` take `pending`, `info`, `success`, `warning` and `error` in turn, then `accent` and round again. The reference takes `warning` third; here the hues that mean trouble come last, so a healthy third series does not look like an alert. A `token` the program sends is drawn as sent, as the `warning` of `p99` and `cron`, the `info` of `web` and the `pending` of `worker` are on this page. A bar's `tone` wins over `token`.
- **Labels.** `labels` win over the points' own. More than 8 are thinned.
- **`points`, `frontier` and `xLog`** are ignored, and so are the `selected`, `xLabel`, `yLabel`, `xUnit` and `yUnit` that go with them: the reference's description of a chart does not mention them, so any drawing of them would be a guess.
- **`last`** as text or spans replaces the last value; `false` takes it away and the scale's top number carries the unit.
- **Sizes in pixels** have no meaning here: `size` picks rows and column widths as this page states.

## Sizing

| Form           | Width                                            | Height                                                         | Least useful                   |
| -------------- | ------------------------------------------------ | -------------------------------------------------------------- | ------------------------------ |
| `bars`         | its bars: 3, 2 or 1 wide, 1 or 2 blanks, or bare | 2, 4 or 8; a row more for values, labels and a summary each    | a cell a bar, else shared      |
| `spark`        | a cell a value                                   | 1, and a summary's row                                         | 8 cells                        |
| `line`, `area` | fills                                            | 3, 7 or 11; a row more for names, labels and a summary each    | 12 by 3                        |
| `donut`        | fills, at most 24, 40 or 56                      | a row for the total, 1 row of bar (2 at `lg`), a row a part    | 20                             |
| `heatmap`      | its row labels and its columns                   | a row a row, and one more for column labels and a summary each | its newest columns at one cell |

What gives way as a plot narrows, in this order: the scale when the plot would be under 24 columns, the titles of marks under 16, then the last value under 16. Labels are thinned to every second, third and so on, counted back from the last, until two blanks stand between any two and no more than eight are left. The first starts at the plot's left edge, the last ends at its right, and the others are centred under their point. Bar labels start at their bar and need one blank.

- **Names of several series** wrap to a second row before they are cut.
- **A donut's label** is cut with `…` before its value or share.
- **A heatmap** first makes its cells narrower, then drops its oldest columns, so the newest stay at the right.
- **Too few rows** cut a chart from the bottom: the summary, then the labels, then the plot's lowest rows. A program with less room picks a smaller `size`.

## Colour

| Part                                | Role                                                                                     | `NO_COLOR`                             |
| ----------------------------------- | ---------------------------------------------------------------------------------------- | -------------------------------------- |
| fill, stroke, marks of a series     | `token`, else `accent`, then the order in [Described form](#described-form)              | plain                                  |
| fill of a single area               | `soft` of that hue                                                                       | dim                                    |
| a cell of two fills                 | the front one on the back one as background                                              | one fill, whole cells                  |
| stub, grid, level 0, empty donut    | `border`                                                                                 | dim                                    |
| mark line                           | its tone, else `secondary`                                                               | plain                                  |
| mark, zero line, hairline on a fill | the line's role where it reaches 3:1 on the fill, else the label colour, the fill behind | reversed; over `░▓▒` every second cell |
| scale, labels, names, summary       | `secondary`                                                                              | dim                                    |
| values on bars, donut rows          | `primary`                                                                                | plain                                  |
| last value, total, reading          | `primary` bold                                                                           | bold                                   |

## Degradation

- **ASCII and no colour:** drawn above.
- **Fonts:** a line has no fallback of its own. The default [spinner](../tokens.md#spinners) is braille too, so a terminal that shows Tessera's Unicode shows this.
- **Sixteen colours:** the six hues are the terminal's own. On either background `soft` is the normal slot of the hue in place of the bright one; where the hue already takes the normal slot, an area draws at full strength. A mark, the zero line or the hairline across a fill is the fill reversed, so it shows in the background's colour and not in its own.
- **No pointer motion:** no reading; the last value, the scale and the values on bars carry the chart.
- **No motion:** nothing here moves by itself.
