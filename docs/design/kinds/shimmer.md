---
kind: view
status: wireframed
wire: shimmer
swift: Shimmer
page: Motion
group: motion
milestone: 4
cells: fallback
described: true
props:
- mode
- palette
- spans
- text
---

# Shimmer

A line of text with a band of light passing over it, for work that has a name and no size.

TSP reference: `elements/motion.md#shimmer`.

Use it where the words themselves are the sign of life: "Thinking...", "Compacting history". Use a [`Spinner`](spinner.md) where a mark beside the words reads better, and one of the two, never both on one row.

## Anatomy

- **Text.** `spans`, or `text` when there are no spans. It is content: it wraps as [text](text.md) does and is never hidden by the band.
- **Band.** Eight cells that move over the text from left to right: two in `mid`, four in `high`, two in `mid`. Every other cell is `low`.
- **Colours.** `low` is `secondary`, `mid` is `primary` and `high` is `primary`. `palette` sets any of the three to a token's colour; a missing or unknown token, or one that names no colour, keeps the default. `high` is always bold, whatever its colour, so the band shows without colour.
- **Spans.** While the band runs, a span's colour does not show and its other tokens do: a `strong` span is bold throughout.
- **`mode`.** `classic` starts again at the left; `kitt` goes back the way it came. An unknown mode is `classic`.

## Frames

A frame lasts 80 ms and a pass takes 25 of them, 2 s, however long the text is. For a text `W` cells wide, `k = floor(now / 80) mod 25` and the band's first cell is `floor(k * (W + 8) / 25) - 8`: it starts just before the text and ends just past it. For `kitt`, `k` runs over 50 frames, and from 26 on `50 - k` takes its place.

Every frame of `Thinking...`, 11 cells wide. The number is the band's first cell; `.` is `low`, `+` is `mid`, `#` is `high`.

```text
  ms    band   Thinking...
  ----  -----  -----------
  0       -8   ...........
  80      -8   ...........
  160     -7   +..........
  240     -6   ++.........
  320     -5   #++........
  400     -5   #++........
  480     -4   ##++.......
  560     -3   ###++......
  640     -2   ####++.....
  720     -2   ####++.....
  800     -1   +####++....
  880      0   ++####++...
  960      1   .++####++..
  1040     1   .++####++..
  1120     2   ..++####++.
  1200     3   ...++####++
  1280     4   ....++####+
  1360     4   ....++####+
  1440     5   .....++####
  1520     6   ......++###
  1600     7   .......++##
  1680     7   .......++##
  1760     8   ........++#
  1840     9   .........++
  1920    10   ..........+
```

At 2000 ms the first frame comes round again. `kitt` draws the same frames up to 1920 ms, then these:

```text
  ms    band   Thinking...
  ----  -----  -----------
  1920    10   ..........+
  2000    11   ...........
  2080    10   ..........+
  2160     9   .........++
  2240     8   ........++#
  2320     7   .......++##
  2400     7   .......++##
  2480     6   ......++###
  2560     5   .....++####
  2640     4   ....++####+
  2720     4   ....++####+
  2800     3   ...++####++
  2880     2   ..++####++.
  2960     1   .++####++..
  3040     1   .++####++..
  3120     0   ++####++...
  3200    -1   +####++....
  3280    -2   ####++.....
  3360    -2   ####++.....
  3440    -3   ###++......
  3520    -4   ##++.......
  3600    -5   #++........
  3680    -5   #++........
  3760    -6   ++.........
  3840    -7   +..........
  3920    -8   ...........
  4000    -8   ...........
```

- **At time zero** the band stands before the text, so every letter is `low`. Snapshots and still pictures show that frame: plain text in `secondary`.
- **In step.** The place of the band depends on the clock and the width alone. Texts of one width shimmer as one; texts of different widths start and end their pass together.
- **What changes.** The letters stay; only styles are sent. A band that moves by `d` cells changes at most `4 * d` cells: 4 in the text above, 16 in a text of 80 columns, on each of its rows.
- **Ticks.** While a cell of the text is in view it asks for a frame every 80 ms. Out of view, empty, still, or on a described surface it asks for none.

## States

### default

Both modes, a palette, a label of spans, and a palette of one colour.

At time zero, in 80 and in 40 columns:

```wireframe 80x4 id=default-80
Thinking...
Building the preview...
Compacting history
Applying patch...
```

```text
── chars ──
Thinking...
Building the preview...
Compacting history
Applying patch...
── style ──
aaaaaaaaaaa
aaaaaaaa.aaa.aaaaaaaaaa
bbbbbbbbbb.aaaaaaa
aaaaaaaa.aaaaaaaa
── legend ──
.  default
a  fg=secondary -- low: the text outside the band
b  fg=secondary bold -- low of a strong span
```

```wireframe 40x4 id=default-40
Thinking...
Building the preview...
Compacting history
Applying patch...
```

```text
── chars ──
Thinking...
Building the preview...
Compacting history
Applying patch...
── style ──
aaaaaaaaaaa
aaaaaaaa.aaa.aaaaaaaaaa
bbbbbbbbbb.aaaaaaa
aaaaaaaa.aaaaaaaa
── legend ──
.  default
a  fg=secondary -- low: the text outside the band
b  fg=secondary bold -- low of a strong span
```

At 960 ms:

```wireframe 80x4 id=default-later-80
Thinking...
Building the preview...
Compacting history
Applying patch...
```

```text
Callouts (80x4, 0-based):
1. r0 c0-c10   Text -- every letter is drawn at all times; only its colour and weight change
2. r0 c1-c2, c7-c8  Mid -- `primary`
3. r0 c3-c6    High -- `primary`, bold
4. r1 c0-c22   Kitt -- the same band, which turns round at the end; its colours are the palette `muted`, `info`, `accent`
5. r2 c0-c9    A strong span -- bold in the band and out of it
```

```text
── chars ──
Thinking...
Building the preview...
Compacting history
Applying patch...
── style ──
abbccccbbaa
aaaaaadd.eee.daaaaaaaaa
ffffcccccc.baaaaaa
aaaabbgg.gbbaaaaa
── legend ──
.  default
a  fg=secondary -- low: the text outside the band
b  fg=primary -- mid: two cells at each end of the band
c  fg=primary bold -- high: the four cells in its middle; mid of a strong span
d  fg=info -- mid of the palette, info
e  fg=accent bold -- high of the palette, accent
f  fg=secondary bold -- low of a strong span
g  fg=success bold -- high of the palette, toolDiffAdded
```

At 2960 ms the classic bands stand where they stood at 960 ms, and the `kitt` band is on its way back:

```wireframe 80x4 id=default-back-80
Thinking...
Building the preview...
Compacting history
Applying patch...
```

```text
── chars ──
Thinking...
Building the preview...
Compacting history
Applying patch...
── style ──
abbccccbbaa
aaaaaaaa.dee.eddaaaaaaa
ffffcccccc.baaaaaa
aaaabbgg.gbbaaaaa
── legend ──
.  default
a  fg=secondary -- low: the text outside the band
b  fg=primary -- mid: two cells at each end of the band
c  fg=primary bold -- high: the four cells in its middle; mid of a strong span
d  fg=info -- mid of the palette, info
e  fg=accent bold -- high of the palette, accent
f  fg=secondary bold -- low of a strong span
g  fg=success bold -- high of the palette, toolDiffAdded
```

In ASCII the letters are the same, and so are the styles:

```wireframe 40x4 id=default-ascii-40
Thinking...
Building the preview...
Compacting history
Applying patch...
```

```text
── chars ──
Thinking...
Building the preview...
Compacting history
Applying patch...
── style ──
abbccccbbaa
aaaaaadd.eee.daaaaaaaaa
ffffcccccc.baaaaaa
aaaabbgg.gbbaaaaa
── legend ──
.  default
a  fg=secondary -- low: the text outside the band
b  fg=primary -- mid: two cells at each end of the band
c  fg=primary bold -- high: the four cells in its middle; mid of a strong span
d  fg=info -- mid of the palette, info
e  fg=accent bold -- high of the palette, accent
f  fg=secondary bold -- low of a strong span
g  fg=success bold -- high of the palette, toolDiffAdded
```

### Wrapped

`Rewriting the deploy script for staging...` in 14 columns at 960 ms. The band is a column over all the rows, and `W` is the widest row, so a reader sees one light and not three.

```wireframe 14x3 id=wrapped-14
Rewriting the
deploy script
for staging...
```

```text
── chars ──
Rewriting the
deploy script
for staging...
── style ──
aabbccccb.aaa
aabbcc.cbbaaa
aab.ccccbbaaaa
── legend ──
.  default
a  fg=secondary -- low: the text outside the band
b  fg=primary -- mid: two cells at each end of the band
c  fg=primary bold -- high: the four cells in its middle; mid of a strong span
```

### Without colour

`low` is dim, `mid` is plain and `high` is bold. At 960 ms:

```wireframe 40x4 id=mono-40
Thinking...
Building the preview...
Compacting history
Applying patch...
```

```text
── chars ──
Thinking...
Building the preview...
Compacting history
Applying patch...
── style ──
a..bbbb..aa
aaaaaa...bbb..aaaaaaaaa
bbbbbbbbbb..aaaaaa
aaaa..bb.b..aaaaa
── legend ──
.  default
a  dim -- low
b  bold -- high, and a strong span
```

A terminal that draws neither dim nor bold shows still text, which says the same.

### Still

With motion off there is no band: the text in its own colour, `primary`, with each span's tokens.

```wireframe 40x4 id=still-40
Thinking...
Building the preview...
Compacting history
Applying patch...
```

```text
── chars ──
Thinking...
Building the preview...
Compacting history
Applying patch...
── style ──
aaaaaaaaaaa
aaaaaaaa.aaa.aaaaaaaaaa
bbbbbbbbbb.ccccccc
aaaaaaaa.aaaaaaaa
── legend ──
.  default
a  fg=primary -- plain text
b  fg=primary bold -- the strong span
c  fg=secondary -- the muted span
```

## Key table

| Key     | Precondition | Effect                         | Consumed |
| ------- | ------------ | ------------------------------ | -------- |
| any key | always       | none: a shimmer takes no focus | no       |

## Mouse table

| Event | Region  | Precondition | Effect                              | Consumed |
| ----- | ------- | ------------ | ----------------------------------- | -------- |
| any   | Shimmer | always       | none: it goes to the view behind it | no       |

## State model

| State                              | Owner       | Type                 | Reset or clamp rule                                                   |
| ---------------------------------- | ----------- | -------------------- | --------------------------------------------------------------------- |
| `text`, `spans`, `mode`, `palette` | program     | props                | a new text keeps the band's phase; its width sets the new place       |
| now                                | environment | milliseconds         | the shared clock; zero when the program starts                        |
| motion off                         | environment | `Bool`               | `false` unless the program sets it; then no band                      |
| band                               | derived     | a column             | worked out at each draw from the clock and the laid-out width         |
| tick requirement                   | derived     | an interval, or none | 80 ms while in view; none when empty, still or on a described surface |

## Described form

`spans` or `text`, `mode` and `palette`, once. The terminal moves the light itself: no frame is sent and the program asks for no ticks.

## Accessibility

Its name is the plain text. The band is never announced; a new text is, when the person is idle.

## Sizing

| Proposal                   | Result | Rule                                          |
| -------------------------- | ------ | --------------------------------------------- |
| nil x nil, `Thinking...`   | 11x1   | the text's width                              |
| 80 x nil, `Thinking...`    | 11x1   | it never stretches, so the band stays on text |
| 14 x nil, the wrapped text | 14x3   | it wraps between words                        |
| 14 x 2, the wrapped text   | 14x2   | the rows that fit, and the last ends in `…`   |
| no text                    | 0x0    | nothing is drawn                              |

No frame changes the size.

## Colour

| Part   | Role                              | `NO_COLOR` |
| ------ | --------------------------------- | ---------- |
| `low`  | `secondary`, or the palette's     | dim        |
| `mid`  | `primary`, or the palette's       | plain      |
| `high` | `primary`, or the palette's; bold | bold       |

## Degradation

- **ASCII.** No glyph of its own, so nothing changes; a cut row ends in `~`.
- **16 colours.** The three steps are roles, so they map as any text does.
- **Terminal under load.** A late frame shows the band where the clock says it is; missed frames are skipped.

## Open questions

- **How soft the light is.** Proposed: three steps, as drawn above. They are roles, so they look alike on every theme and need no mixed colours. The alternatives:

  A smooth blend. Each cell mixes `secondary` and `primary` by its distance from the middle of the band. The digits are tenths of `primary` in `Building the preview...` at 960 ms, and `.` is none. It is closer to the reference, needs 24-bit colour, and falls back to the three steps without it.

  ```text
  Building the preview...
  ......03799730.........
  ```

  A narrow glint: four cells, one `mid`, two `high`, one `mid`. It is quieter, and in a long text easy to miss. At 960 ms:

```wireframe 40x1 id=glint-40
Building the preview...
```

```text
── chars ──
Building the preview...
── style ──
aaaaaaaa.bbc.aaaaaaaaaa
── legend ──
.  default
a  fg=secondary -- low: the text outside the band
b  fg=primary bold -- high: the four cells in its middle; mid of a strong span
c  fg=primary -- mid: two cells at each end of the band
```
