---
kind: view
status: implemented
wire: meter
swift: Gauge
page: Motion
group: data
milestone: 1
cells: drawn
described: true
props:
- label
- marks
- parts
- size
- steps
- style
- thresholds
- total
- value
---

# Gauge

Shows how much of something is used, filled or done, by default along a bar, else round a ring or across a field of blocks, whichever `style` asks for whatever the number. It takes either one `value` or several `parts` of one total. Beside them it can carry a title, the current amount, the total, points marked as limits, and thresholds past which it turns `warn` or `bad`.

The three shapes are styles: `.gaugeStyle(.ring)` gives one gauge that shape, or every gauge in a view, and `.automatic`, the default, draws as `bar` does.

TSP reference: `elements/motion.md#meter`.

The view is public: `Gauge(value: 0.7)`, `Gauge("Memory", value: 5.2, in: 0...8)`, and `Gauge(parts: parts, in: 0...10)`, with `thresholds`, `marks`, `steps`, `currentValueLabel`, `total` and `controlSize`. The level, the parts, the thresholds and the marks are in the units of the range; a host is sent fractions of it, under the kind `meter`. The title and the current amount are sent as the one `label`, a blank apart. A level outside the range draws an empty or a full gauge, a level or a part that is not a number draws nothing filled, and a threshold that is not a finite number is never reached. A part that is negative or not a number takes nothing.

## Anatomy

One row, left to right: the shape, the level mark when thresholds set a level, the title, the current amount, and the total, each after one blank cell. A bar grows to fill what the rest of the row leaves and keeps at least 8 cells (the reference's 60 px basis); a ring is one cell; a grid of blocks is 19 cells wide. The three texts are `secondary`; the reference draws the total dimmer still, which Tessera's roles cannot.

The fill takes, in order of precedence: a part's token; the node's `tone`; the level's role (`warning` at `value ≥ warn`, `error` at `value ≥ bad`); `accent`. A level that the tone overrides draws no level mark. Filled cells are `round(value × cells)`; stacked parts round cumulatively, so the parts always sum to the rounded total, and a part that would pass the whole is cut. A part with the `track` token is a gap of empty track; a hatched part draws the hatch glyph in its token's role. A `track` part adds nothing to the sum that sets the level and a ring's fill, and it never gives a ring its colour.

A mark is a tick at `at`: the cell `floor(at × cells)` of a bar takes `│` in the mark's tone (`secondary` without one), over the track or the fill. A mark with an icon draws the icon there and blanks the cells either side, breaking the track as the reference does. A ring and a grid of blocks draw no marks. A bar of unknown level still draws its marks. A mark's `title` and the gauge's `title` are tooltips, which cells do not show; the description carries them.

Without a `value` or `parts`, the gauge's level is unknown: a dashed track, its marks and its texts.

Where the row is too narrow for the shape at its fewest cells beside the mark and the texts, nothing is cut without saying so. With a second row, the mark and the texts go under a bar or a grid, the texts wrapping and ending in an ellipsis; a ring keeps the first row, and the texts wrap beside it while four columns remain for them. With one row only, the texts end in an ellipsis first, then the shape shrinks. A bar, a row of steps and the columns of a grid take as many cells as fit, so the lit share stays right; a bar with fewer than 4 cells becomes the ring's one glyph. The level mark is the last to go: under 5 columns one row holds the shape and the mark alone.

### Glyphs

| Part                        | Unicode             | ASCII               | Role                              |
| --------------------------- | ------------------- | ------------------- | --------------------------------- |
| Bar fill, medium and large  | `█`                 | `#`                 | the fill's role                   |
| Bar track, medium and large | `░`                 | `.`                 | `border`                          |
| Bar fill, small             | `━`                 | `=`                 | the fill's role                   |
| Bar track, small            | `─`                 | `-`                 | `border`                          |
| Hatched part                | `▒`                 | `/`                 | the part's role                   |
| Unknown track               | `╌`                 | `-`                 | `border`                          |
| Tick                        | `│`                 | `\|`                | the mark's tone, else `secondary` |
| Ring, 0 to 4 quarters       | `○` `◔` `◑` `◕` `●` | `.` `:` `o` `O` `@` | the fill's role                   |
| Block, lit, unlit, hatched  | `■` `□` `▨`         | `#` `.` `/`         | the fill's role; unlit `border`   |
| Step, lit and unlit         | `▮` `▯`             | `#` `.`             | the fill's role; unlit `border`   |
| Level mark, warn and bad    | `⚠` `✘`             | `[!]` `[!!]`        | `warning`, `error`                |

The level mark is the gauge's answer to monochrome: under `NO_COLOR` the fill loses its hue, so the warn and bad levels would look like any other level without it. It draws in every tier, because a state is a word or a glyph first ([colour only for meaning](../guide.md#colour-only-for-meaning)). Its glyphs are the `warn` and `x` entries of the [icon catalog](../tokens.md#icon-catalog). A `tone` set by the app is not a level and draws no mark; under `NO_COLOR` it is lost, and the label says what it means.

### Sizes

| Style    | `sm`                    | `md`                  | `lg`                   |
| -------- | ----------------------- | --------------------- | ---------------------- |
| `bar`    | one row of `━` on `─`   | one row of `█` on `░` | two rows of `█` on `░` |
| `ring`   | one cell                | one cell              | one cell               |
| `blocks` | 2 rows of 10 (20 cells) | 5 rows of 10 (50)     | 10 rows of 10 (100)    |

`steps` (1 to 20) turns a block grid into one row of exactly that many slim cells. A grid lights its cells row by row from the top left.

## States

The catalogue has six states: `bar`, `level` and its next step `level-step-1`, `ring`, `blocks`, and `preview`. It has no `preview-wave` state, because `GaugeStyle` has no `wave` look; the page draws no wave.

### Bar

Seven gauges in a column: the quota gauge with thresholds and two marks, a bar of each size, a toned bar, a bar of parts, and an unknown level.

#### 80 columns

```wireframe 80x8 id=bar-80
█████████████████████████████████ ϟ ██████████████████████░░░░│░░░░░░ ⚠ 84% 512G
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━────────────────────────────────────── sm
███████████████████████████████████████░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ md
███████████████████████████████████████░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ lg
███████████████████████████████████████░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
██████████████████████████████████████████████░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ 60%
████████████████████████████████▒▒▒▒▒▒░░░░░░░░██████████████████████████████ 50%
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌ waiting
```

```text
Callouts (80x8, 0-based):
1. r0 c0-c68  Quota bar -- 0.84 over thresholds warn 0.8 and bad 0.95: the warn level, fill in `warning`; 58 of 69 cells
2. r0 c62  Quota tick -- the mark at 0.9 with the warning tone, drawn over the track
3. r0 c33-c35  Bolt mark -- the mark at 0.5 with an icon: the icon, the track broken one cell either side
4. r0 c70  Level mark -- the warn level's `⚠`, in `warning`, before the label
5. r0 c72-c79  Label and total -- `84%` and `512G`, `secondary`
6. r1 c0-c76  Small bar -- `━` fill on a `─` track
7. r2 c0-c76  Medium bar -- the default size, `█` on `░`
8. r3-r4 c0-c76  Large bar -- two rows; the label sits on the first
9. r5  Toned bar -- 0.6 over a warn threshold of 0.5, but the `success` tone wins, so no level mark
10. r6 c0-c31  Used part -- 0.42, `info`
11. r6 c32-c37  Cache part -- 0.08, hatched `▒` in `secondary` (the `muted` tone's role)
12. r6 c38-c45  Free part -- 0.1 with the `track` token: a gap of empty track
13. r6 c46-c75  Overflow part -- 0.5 cut to the 0.4 left, `accent`; the `help` tooltip is not drawn
14. r7 c0-c71  Unknown -- no value: a dashed track `╌` in `border`, then the label
```

```text
── chars ──
█████████████████████████████████ ϟ ██████████████████████░░░░│░░░░░░ ⚠ 84% 512G
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━────────────────────────────────────── sm
███████████████████████████████████████░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ md
███████████████████████████████████████░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ lg
███████████████████████████████████████░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
██████████████████████████████████████████████░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ 60%
████████████████████████████████▒▒▒▒▒▒░░░░░░░░██████████████████████████████ 50%
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌ waiting
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA.B.AAAAAAAAAAAAAAAAAAAAAACCCCACCCCCC.A.BBB.BBBB
DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC.BB
DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC.BB
DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC.BB
DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
EEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEECCCCCCCCCCCCCCCCCCCCCCCCCCCCCC.BBB
FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFBBBBBBCCCCCCCCDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD.BBB
CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC.BBBBBBB
── legend ──
.  default
A  fg=warning -- warn level: fill, level mark, the quota tick
B  fg=secondary -- label and total
C  fg=border -- track, empty cells, unknown track
D  fg=accent -- fill, no level or tone
E  fg=success -- the success tone
F  fg=info -- the `used` part
```

#### 40 columns

```wireframe 40x8 id=bar-40
█████████████ ϟ ████████░░│░░ ⚠ 84% 512G
━━━━━━━━━━━━━━━━━━━────────────────── sm
███████████████████░░░░░░░░░░░░░░░░░░ md
███████████████████░░░░░░░░░░░░░░░░░░ lg
███████████████████░░░░░░░░░░░░░░░░░░
██████████████████████░░░░░░░░░░░░░░ 60%
███████████████▒▒▒░░░░██████████████ 50%
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌ waiting
```

```text
Callouts (40x8, 0-based):
1. r0 c0-c28  Quota bar -- 0.84 over thresholds warn 0.8 and bad 0.95: the warn level, fill in `warning`; 24 of 29 cells
2. r0 c26  Quota tick -- the mark at 0.9 with the warning tone, drawn over the track
3. r0 c13-c15  Bolt mark -- the mark at 0.5 with an icon: the icon, the track broken one cell either side
4. r0 c30  Level mark -- the warn level's `⚠`, in `warning`, before the label
5. r0 c32-c39  Label and total -- `84%` and `512G`, `secondary`
6. r1 c0-c36  Small bar -- `━` fill on a `─` track
7. r2 c0-c36  Medium bar -- the default size, `█` on `░`
8. r3-r4 c0-c36  Large bar -- two rows; the label sits on the first
9. r5  Toned bar -- 0.6 over a warn threshold of 0.5, but the `success` tone wins, so no level mark
10. r6 c0-c14  Used part -- 0.42, `info`
11. r6 c15-c17  Cache part -- 0.08, hatched `▒` in `secondary` (the `muted` tone's role)
12. r6 c18-c21  Free part -- 0.1 with the `track` token: a gap of empty track
13. r6 c22-c35  Overflow part -- 0.5 cut to the 0.4 left, `accent`; the `help` tooltip is not drawn
14. r7 c0-c31  Unknown -- no value: a dashed track `╌` in `border`, then the label
```

```text
── chars ──
█████████████ ϟ ████████░░│░░ ⚠ 84% 512G
━━━━━━━━━━━━━━━━━━━────────────────── sm
███████████████████░░░░░░░░░░░░░░░░░░ md
███████████████████░░░░░░░░░░░░░░░░░░ lg
███████████████████░░░░░░░░░░░░░░░░░░
██████████████████████░░░░░░░░░░░░░░ 60%
███████████████▒▒▒░░░░██████████████ 50%
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌ waiting
── style ──
AAAAAAAAAAAAA.B.AAAAAAAACCACC.A.BBB.BBBB
DDDDDDDDDDDDDDDDDDDCCCCCCCCCCCCCCCCCC.BB
DDDDDDDDDDDDDDDDDDDCCCCCCCCCCCCCCCCCC.BB
DDDDDDDDDDDDDDDDDDDCCCCCCCCCCCCCCCCCC.BB
DDDDDDDDDDDDDDDDDDDCCCCCCCCCCCCCCCCCC
EEEEEEEEEEEEEEEEEEEEEECCCCCCCCCCCCCC.BBB
FFFFFFFFFFFFFFFBBBCCCCDDDDDDDDDDDDDD.BBB
CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC.BBBBBBB
── legend ──
.  default
A  fg=warning -- warn level: fill, level mark, the quota tick
B  fg=secondary -- label and total
C  fg=border -- track, empty cells, unknown track
D  fg=accent -- fill, no level or tone
E  fg=success -- the success tone
F  fg=info -- the `used` part
```

#### 40 columns, ASCII

The same state with the ASCII glyphs. Under `NO_COLOR` the grid is the same with every role but `border` and `secondary` dropped: the level mark `[!]` and the label still say the quota gauge is in its warn level.

```wireframe 40x8 id=bar-ascii-40
############ ! ########.|.. [!] 84% 512G
===================------------------ sm
###################.................. md
###################.................. lg
###################..................
######################.............. 60%
###############///....############## 50%
-------------------------------- waiting
```

```text
Callouts (40x8, 0-based):
1. every row as in the Unicode drawing, with the glyphs of the ASCII column
2. r0 c28-c30  Level mark -- `[!]`, three cells, so the bar is two cells shorter than in Unicode
```

```text
── chars ──
############ ! ########.|.. [!] 84% 512G
===================------------------ sm
###################.................. md
###################.................. lg
###################..................
######################.............. 60%
###############///....############## 50%
-------------------------------- waiting
── style ──
AAAAAAAAAAAA.B.AAAAAAAACACC.AAA.BBB.BBBB
DDDDDDDDDDDDDDDDDDDCCCCCCCCCCCCCCCCCC.BB
DDDDDDDDDDDDDDDDDDDCCCCCCCCCCCCCCCCCC.BB
DDDDDDDDDDDDDDDDDDDCCCCCCCCCCCCCCCCCC.BB
DDDDDDDDDDDDDDDDDDDCCCCCCCCCCCCCCCCCC
EEEEEEEEEEEEEEEEEEEEEECCCCCCCCCCCCCC.BBB
FFFFFFFFFFFFFFFBBBCCCCDDDDDDDDDDDDDD.BBB
CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC.BBBBBBB
── legend ──
.  default
A  fg=warning -- warn level: fill, level mark, the quota tick
B  fg=secondary -- label and total
C  fg=border -- track, empty cells, unknown track
D  fg=accent -- fill, no level or tone
E  fg=success -- the success tone
F  fg=info -- the `used` part
```

### Level

A quota gauge at 0.84 with thresholds warn 0.8 and bad 0.95 and a quota mark at 0.9. Its next step moves the value to 0.97, past the bad threshold: the fill turns from `warning` to `error`, the level mark from `⚠` to `✘`, and the fill passes the quota tick. Cells draw the new value at once; the reference's 0.4 s ease has no counterpart.

#### 80 columns

```wireframe 80x1 id=level-80
██████████████████████████████████████████████████████████░░░░│░░░░░░ ⚠ 84% 512G
```

```text
Callouts (80x1, 0-based):
1. r0 c0-c68  Bar -- 0.84 of 512G, 58 of 69 cells filled in `warning`
2. r0 c62  Quota tick -- the mark at 0.9, `│` in `warning`, over the track
3. r0 c70  Level mark -- `⚠`, the warn level
4. r0 c72-c79  Label and total -- `84%` and `512G`
```

```text
── chars ──
██████████████████████████████████████████████████████████░░░░│░░░░░░ ⚠ 84% 512G
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABBBBABBBBBB.A.CCC.CCCC
── legend ──
.  default
A  fg=warning -- warn level: fill, level mark, the quota tick
B  fg=border -- track, empty cells, unknown track
C  fg=secondary -- label and total
```

#### 40 columns

```wireframe 40x1 id=level-40
████████████████████████░░│░░ ⚠ 84% 512G
```

```text
Callouts (40x1, 0-based):
1. r0 c0-c28  Bar -- 0.84 of 512G, 24 of 29 cells filled in `warning`
2. r0 c26  Quota tick -- the mark at 0.9, `│` in `warning`, over the track
3. r0 c30  Level mark -- `⚠`, the warn level
4. r0 c32-c39  Label and total -- `84%` and `512G`
```

```text
── chars ──
████████████████████████░░│░░ ⚠ 84% 512G
── style ──
AAAAAAAAAAAAAAAAAAAAAAAABBABB.A.CCC.CCCC
── legend ──
.  default
A  fg=warning -- warn level: fill, level mark, the quota tick
B  fg=border -- track, empty cells, unknown track
C  fg=secondary -- label and total
```

### Level, next step

#### 80 columns

```wireframe 80x1 id=level-step-1-80
██████████████████████████████████████████████████████████████│████░░ ✘ 97% 512G
```

```text
Callouts (80x1, 0-based):
1. r0 c0-c68  Bar -- 0.97 of 512G, 67 of 69 cells filled in `error`
2. r0 c62  Quota tick -- the mark at 0.9, `│` in `warning`, over the fill
3. r0 c70  Level mark -- `✘`, the bad level
4. r0 c72-c79  Label and total -- `97%` and `512G`
```

```text
── chars ──
██████████████████████████████████████████████████████████████│████░░ ✘ 97% 512G
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABAAAACC.A.DDD.DDDD
── legend ──
.  default
A  fg=error -- bad level: fill and level mark
B  fg=warning -- warn level: fill, level mark, the quota tick
C  fg=border -- track, empty cells, unknown track
D  fg=secondary -- label and total
```

#### 40 columns

```wireframe 40x1 id=level-step-1-40
██████████████████████████│█░ ✘ 97% 512G
```

```text
Callouts (40x1, 0-based):
1. r0 c0-c28  Bar -- 0.97 of 512G, 28 of 29 cells filled in `error`
2. r0 c26  Quota tick -- the mark at 0.9, `│` in `warning`, over the fill
3. r0 c30  Level mark -- `✘`, the bad level
4. r0 c32-c39  Label and total -- `97%` and `512G`
```

```text
── chars ──
██████████████████████████│█░ ✘ 97% 512G
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAABAC.A.DDD.DDDD
── legend ──
.  default
A  fg=error -- bad level: fill and level mark
B  fg=warning -- warn level: fill, level mark, the quota tick
C  fg=border -- track, empty cells, unknown track
D  fg=secondary -- label and total
```

### Ring

Three rings: a small one at 0.5, a medium one of two parts, and a large one with thresholds. A ring is one cell at every size and at every width.

#### 80 columns

```wireframe 80x3 id=ring-80
◑
◑ 50%
◕ ⚠ 75%
```

```text
Callouts (80x3, 0-based):
1. r0 c0  Small ring -- 0.5: the half glyph `◑`, `accent`, no label
2. r1 c0  Ring of parts -- used 0.42 and cache 0.08 sum to 0.5: `◑` in the largest part's token, `info`
3. r1 c2-c4  Label -- `50%`
4. r2 c0  Large ring -- 0.75 over warn 0.7 and bad 0.9: `◕` in `warning`; its marks are not drawn
5. r2 c2  Level mark -- `⚠`, the warn level
6. r2 c4-c6  Label -- `75%`
```

```text
── chars ──
◑
◑ 50%
◕ ⚠ 75%
── style ──
A
B.CCC
D.D.CCC
── legend ──
.  default
A  fg=accent -- fill, no level or tone
B  fg=info -- the `used` part
C  fg=secondary -- label and total
D  fg=warning -- warn level: fill, level mark, the quota tick
```

#### 40 columns

```wireframe 40x3 id=ring-40
◑
◑ 50%
◕ ⚠ 75%
```

```text
Callouts (40x3, 0-based):
1. r0 c0  Small ring -- 0.5: the half glyph `◑`, `accent`, no label
2. r1 c0  Ring of parts -- used 0.42 and cache 0.08 sum to 0.5: `◑` in the largest part's token, `info`
3. r1 c2-c4  Label -- `50%`
4. r2 c0  Large ring -- 0.75 over warn 0.7 and bad 0.9: `◕` in `warning`; its marks are not drawn
5. r2 c2  Level mark -- `⚠`, the warn level
6. r2 c4-c6  Label -- `75%`
```

```text
── chars ──
◑
◑ 50%
◕ ⚠ 75%
── style ──
A
B.CCC
D.D.CCC
── legend ──
.  default
A  fg=accent -- fill, no level or tone
B  fg=info -- the `used` part
C  fg=secondary -- label and total
D  fg=warning -- warn level: fill, level mark, the quota tick
```

### Blocks

A grid in each size at 0.6, a five-step row, and a medium grid of two parts. A grid does not grow with the row, so the drawing is the same at both widths.

#### 80 columns

```wireframe 80x23 id=blocks-80
■ ■ ■ ■ ■ ■ ■ ■ ■ ■ 60%
■ ■ □ □ □ □ □ □ □ □
■ ■ ■ ■ ■ ■ ■ ■ ■ ■ 60%
■ ■ ■ ■ ■ ■ ■ ■ ■ ■
■ ■ ■ ■ ■ ■ ■ ■ ■ ■
□ □ □ □ □ □ □ □ □ □
□ □ □ □ □ □ □ □ □ □
■ ■ ■ ■ ■ ■ ■ ■ ■ ■ 60%
■ ■ ■ ■ ■ ■ ■ ■ ■ ■
■ ■ ■ ■ ■ ■ ■ ■ ■ ■
■ ■ ■ ■ ■ ■ ■ ■ ■ ■
■ ■ ■ ■ ■ ■ ■ ■ ■ ■
■ ■ ■ ■ ■ ■ ■ ■ ■ ■
□ □ □ □ □ □ □ □ □ □
□ □ □ □ □ □ □ □ □ □
□ □ □ □ □ □ □ □ □ □
□ □ □ □ □ □ □ □ □ □
▮▮▮▯▯ 5 steps
■ ■ ■ ■ ■ ■ ■ ■ ■ ■ 50%
■ ■ ■ ■ ■ ▨ ▨ ▨ ▨ ▨
▨ ▨ ▨ ▨ ▨ □ □ □ □ □
□ □ □ □ □ □ □ □ □ □
□ □ □ □ □ □ □ □ □ □
```

```text
Callouts (80x23, 0-based):
1. r0-r1 c0-c18  Small grid -- 2 rows of 10 cells, 12 of 20 lit `■` in `accent`, row by row from the top left; unlit `□` in `border`
2. r0 c20-c22  Label -- `60%`, on the grid's first row
3. r2-r6 c0-c18  Medium grid -- 5 rows, 30 of 50 lit
4. r7-r16 c0-c18  Large grid -- 10 rows, 60 of 100 lit
5. r17 c0-c4  Steps -- `steps: 5`: one row of five slim cells, 3 lit `▮`, 2 unlit `▯`
6. r17 c6-c12  Total -- `5 steps`, `secondary`; no label
7. r18-r22 c0-c18  Grid of parts -- 15 cells of 0.3 in `success`, then 10 hatched `▨` of 0.2 in `warning`
```

```text
── chars ──
■ ■ ■ ■ ■ ■ ■ ■ ■ ■ 60%
■ ■ □ □ □ □ □ □ □ □
■ ■ ■ ■ ■ ■ ■ ■ ■ ■ 60%
■ ■ ■ ■ ■ ■ ■ ■ ■ ■
■ ■ ■ ■ ■ ■ ■ ■ ■ ■
□ □ □ □ □ □ □ □ □ □
□ □ □ □ □ □ □ □ □ □
■ ■ ■ ■ ■ ■ ■ ■ ■ ■ 60%
■ ■ ■ ■ ■ ■ ■ ■ ■ ■
■ ■ ■ ■ ■ ■ ■ ■ ■ ■
■ ■ ■ ■ ■ ■ ■ ■ ■ ■
■ ■ ■ ■ ■ ■ ■ ■ ■ ■
■ ■ ■ ■ ■ ■ ■ ■ ■ ■
□ □ □ □ □ □ □ □ □ □
□ □ □ □ □ □ □ □ □ □
□ □ □ □ □ □ □ □ □ □
□ □ □ □ □ □ □ □ □ □
▮▮▮▯▯ 5 steps
■ ■ ■ ■ ■ ■ ■ ■ ■ ■ 50%
■ ■ ■ ■ ■ ▨ ▨ ▨ ▨ ▨
▨ ▨ ▨ ▨ ▨ □ □ □ □ □
□ □ □ □ □ □ □ □ □ □
□ □ □ □ □ □ □ □ □ □
── style ──
A.A.A.A.A.A.A.A.A.A.BBB
A.A.C.C.C.C.C.C.C.C
A.A.A.A.A.A.A.A.A.A.BBB
A.A.A.A.A.A.A.A.A.A
A.A.A.A.A.A.A.A.A.A
C.C.C.C.C.C.C.C.C.C
C.C.C.C.C.C.C.C.C.C
A.A.A.A.A.A.A.A.A.A.BBB
A.A.A.A.A.A.A.A.A.A
A.A.A.A.A.A.A.A.A.A
A.A.A.A.A.A.A.A.A.A
A.A.A.A.A.A.A.A.A.A
A.A.A.A.A.A.A.A.A.A
C.C.C.C.C.C.C.C.C.C
C.C.C.C.C.C.C.C.C.C
C.C.C.C.C.C.C.C.C.C
C.C.C.C.C.C.C.C.C.C
AAACC.BBBBBBB
D.D.D.D.D.D.D.D.D.D.BBB
D.D.D.D.D.E.E.E.E.E
E.E.E.E.E.C.C.C.C.C
C.C.C.C.C.C.C.C.C.C
C.C.C.C.C.C.C.C.C.C
── legend ──
.  default
A  fg=accent -- fill, no level or tone
B  fg=secondary -- label and total
C  fg=border -- track, empty cells, unknown track
D  fg=success -- the success tone
E  fg=warning -- warn level: fill, level mark, the quota tick
```

#### 40 columns

```wireframe 40x23 id=blocks-40
■ ■ ■ ■ ■ ■ ■ ■ ■ ■ 60%
■ ■ □ □ □ □ □ □ □ □
■ ■ ■ ■ ■ ■ ■ ■ ■ ■ 60%
■ ■ ■ ■ ■ ■ ■ ■ ■ ■
■ ■ ■ ■ ■ ■ ■ ■ ■ ■
□ □ □ □ □ □ □ □ □ □
□ □ □ □ □ □ □ □ □ □
■ ■ ■ ■ ■ ■ ■ ■ ■ ■ 60%
■ ■ ■ ■ ■ ■ ■ ■ ■ ■
■ ■ ■ ■ ■ ■ ■ ■ ■ ■
■ ■ ■ ■ ■ ■ ■ ■ ■ ■
■ ■ ■ ■ ■ ■ ■ ■ ■ ■
■ ■ ■ ■ ■ ■ ■ ■ ■ ■
□ □ □ □ □ □ □ □ □ □
□ □ □ □ □ □ □ □ □ □
□ □ □ □ □ □ □ □ □ □
□ □ □ □ □ □ □ □ □ □
▮▮▮▯▯ 5 steps
■ ■ ■ ■ ■ ■ ■ ■ ■ ■ 50%
■ ■ ■ ■ ■ ▨ ▨ ▨ ▨ ▨
▨ ▨ ▨ ▨ ▨ □ □ □ □ □
□ □ □ □ □ □ □ □ □ □
□ □ □ □ □ □ □ □ □ □
```

```text
Callouts (40x23, 0-based):
1. r0-r1 c0-c18  Small grid -- 2 rows of 10 cells, 12 of 20 lit `■` in `accent`, row by row from the top left; unlit `□` in `border`
2. r0 c20-c22  Label -- `60%`, on the grid's first row
3. r2-r6 c0-c18  Medium grid -- 5 rows, 30 of 50 lit
4. r7-r16 c0-c18  Large grid -- 10 rows, 60 of 100 lit
5. r17 c0-c4  Steps -- `steps: 5`: one row of five slim cells, 3 lit `▮`, 2 unlit `▯`
6. r17 c6-c12  Total -- `5 steps`, `secondary`; no label
7. r18-r22 c0-c18  Grid of parts -- 15 cells of 0.3 in `success`, then 10 hatched `▨` of 0.2 in `warning`
```

```text
── chars ──
■ ■ ■ ■ ■ ■ ■ ■ ■ ■ 60%
■ ■ □ □ □ □ □ □ □ □
■ ■ ■ ■ ■ ■ ■ ■ ■ ■ 60%
■ ■ ■ ■ ■ ■ ■ ■ ■ ■
■ ■ ■ ■ ■ ■ ■ ■ ■ ■
□ □ □ □ □ □ □ □ □ □
□ □ □ □ □ □ □ □ □ □
■ ■ ■ ■ ■ ■ ■ ■ ■ ■ 60%
■ ■ ■ ■ ■ ■ ■ ■ ■ ■
■ ■ ■ ■ ■ ■ ■ ■ ■ ■
■ ■ ■ ■ ■ ■ ■ ■ ■ ■
■ ■ ■ ■ ■ ■ ■ ■ ■ ■
■ ■ ■ ■ ■ ■ ■ ■ ■ ■
□ □ □ □ □ □ □ □ □ □
□ □ □ □ □ □ □ □ □ □
□ □ □ □ □ □ □ □ □ □
□ □ □ □ □ □ □ □ □ □
▮▮▮▯▯ 5 steps
■ ■ ■ ■ ■ ■ ■ ■ ■ ■ 50%
■ ■ ■ ■ ■ ▨ ▨ ▨ ▨ ▨
▨ ▨ ▨ ▨ ▨ □ □ □ □ □
□ □ □ □ □ □ □ □ □ □
□ □ □ □ □ □ □ □ □ □
── style ──
A.A.A.A.A.A.A.A.A.A.BBB
A.A.C.C.C.C.C.C.C.C
A.A.A.A.A.A.A.A.A.A.BBB
A.A.A.A.A.A.A.A.A.A
A.A.A.A.A.A.A.A.A.A
C.C.C.C.C.C.C.C.C.C
C.C.C.C.C.C.C.C.C.C
A.A.A.A.A.A.A.A.A.A.BBB
A.A.A.A.A.A.A.A.A.A
A.A.A.A.A.A.A.A.A.A
A.A.A.A.A.A.A.A.A.A
A.A.A.A.A.A.A.A.A.A
A.A.A.A.A.A.A.A.A.A
C.C.C.C.C.C.C.C.C.C
C.C.C.C.C.C.C.C.C.C
C.C.C.C.C.C.C.C.C.C
C.C.C.C.C.C.C.C.C.C
AAACC.BBBBBBB
D.D.D.D.D.D.D.D.D.D.BBB
D.D.D.D.D.E.E.E.E.E
E.E.E.E.E.C.C.C.C.C
C.C.C.C.C.C.C.C.C.C
C.C.C.C.C.C.C.C.C.C
── legend ──
.  default
A  fg=accent -- fill, no level or tone
B  fg=secondary -- label and total
C  fg=border -- track, empty cells, unknown track
D  fg=success -- the success tone
E  fg=warning -- warn level: fill, level mark, the quota tick
```

### Preview

A label and no level.

#### 80 columns

```wireframe 80x1 id=preview-80
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌ context
```

```text
Callouts (80x1, 0-based):
1. r0 c0-c71  Unknown -- no value: the dashed track
2. r0 c73-c79  Label -- `context`
```

```text
── chars ──
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌ context
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA.BBBBBBB
── legend ──
.  default
A  fg=border -- track, empty cells, unknown track
B  fg=secondary -- label and total
```

#### 40 columns

```wireframe 40x1 id=preview-40
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌ context
```

```text
Callouts (40x1, 0-based):
1. r0 c0-c31  Unknown -- no value: the dashed track
2. r0 c33-c39  Label -- `context`
```

```text
── chars ──
╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌ context
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA.BBBBBBB
── legend ──
.  default
A  fg=border -- track, empty cells, unknown track
B  fg=secondary -- label and total
```

## Drawing

A bar, its marks, the steps row, and the unknown track share an `HStack` with the label, the bar taking the flexible width; the large bar is a `VStack` of two such rows. A grid of blocks is a `VStack` of text rows. A ring is one text cell. Nothing here needs more than stacks and text; the computation of which cell takes which glyph is the gauge's own.

## Open questions

- **Ring sizes.** A ring is one quarter-step glyph, so `sm`, `md`, and `lg` look the same, its marks are not drawn, and a ring of parts takes one colour. The alternative is a larger ring of block or braille cells for `md` and `lg`, which is more than text can draw cleanly in two or three rows.
