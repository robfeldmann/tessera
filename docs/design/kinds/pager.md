---
kind: view
status: implemented
wire: pager
swift: Pagination
page: Lists
group: lists
milestone: 2
cells: drawn
described: true
props:
- label
- loading
- page
- pages
- size
- total
- variant
---

# Pagination

Where the user is in a long run of rows, and the way to the next page.

TSP reference: `elements/lists.md#pager`.

## Anatomy

- `more`: two rows. A hairline in `border` across the full width, then, centred, a chip on `surface` between [caps](../tokens.md#caps) that asks for the next page, `˅` at its end, and after it `·` and what is left in `secondary`. Past the last page the chip gives way to a `secondary` line, `All 312 commits shown`, which takes the focus chip's fill and caps while the pager still has focus. Loading, the chip reads `Loading…` and the `braille` [spinner](../tokens.md#spinners) takes the `˅`'s cell.
- `pages`: the page numbers between `‹` and `›`, with a blank cell inside each arrow. All slots share one width, that of the last page's number plus a blank cell either side, and each number sits against the right of its slot, so the strip keeps its length from page to page and `›` stays put. The current page is `solid(accent)`, its slot's blank cells drawn as caps. Up to seven pages get a slot each. A longer run always fills seven slots, `…` marking what it skips: near the start, the first five pages and the last; near the end, the first and the last five; between them, the first, the current page with the one either side of it, and the last.
- `range` (the default): one row. The range and the total, `13–24 of 312 rows`, counts in `primary` bold and words in `secondary`, at the left; `‹` and `›` at the right edge, one cell apart. A pager given pages but no total says `Page 3 of 26` instead.

`pages` and `range` are styles, set with `paginationStyle(_:)` on a pager or on anything that holds one; `.automatic` draws `range`. `more` is an argument, `more(_:)`, since it asks for the next page and never for a page by number, and it holds against a pager's style.

A program gives the page as a number and hears the one asked for, or gives a binding, which the pager also writes; a constant binding takes no page, so only the chip of a `more` row acts beside it. A page outside the pages draws as the nearest of them. Counts are grouped by thousands. An arrow at a bound is `disabled`. While `loading`, the spinner follows the range; in a page strip it takes the current page's number, in `contrast` on the solid. Its frame is the one the clock gives, and the pager asks for the spinner's interval only while it has one to draw: with every page shown, or with no slot for the current page, there is none. With [motion off](../tokens.md#motion) it keeps the first frame. A pager that nothing hears takes no focus, key or press. A focused pager left with nothing to press keeps focus, shown on its text, and takes no key; once focus moves on it is no stop of the Tab order. A pager with something to press is one stop of the Tab order; one with a single page, or with everything shown, is none. With focus the current page of a strip becomes `solid(focus)` with its number underlined, so it differs without colour; the more chip becomes `solid(focus)`; and each arrow of a range that can move becomes `solid(focus)`. No cell moves. A press on an arrow or a page number emits `change`, whose value is the page asked for, and a press on the more chip emits `action` with `more`.

## States

The catalogue's states at 80 and 40 columns. Every pager fits at 40 columns: the arrows stay at the right edge and the more chip stays centred. The first pager on each screen draws with focus, as it has it when the screen opens.

### range

A table's foot at its first, middle and last page; a short list, a huge one, a count of pages alone, a loading one, and an empty one.

```wireframe 80x8 id=range-80
13–24 of 312 rows                                                            ‹ ›
1–12 of 312 rows                                                             ‹ ›
301–312 of 312 rows                                                          ‹ ›
1–3 of 3 deployments                                                         ‹ ›
449,951–450,000 of 1,048,576 rows                                            ‹ ›
Page 3 of 26                                                                 ‹ ›
37–48 of 312 rows ⠋                                                          ‹ ›
0 of 0 rows                                                                  ‹ ›
```

```text
Callouts (80x8, 0-based):
1. r0 c0-c16  Range -- counts `primary` bold, words `secondary`
2. r0 c77-c79  Arrows -- `‹` `›` at the right edge, one cell apart, `primary` while they can move
3. r1  First page -- `‹` in `disabled`
4. r2  Last page -- `›` in `disabled`
5. r3  One page -- both arrows `disabled`
6. r4  Huge -- counts grouped by thousands
7. r5  Pages -- no total: the page and the count of pages
8. r6  Loading -- the `braille` spinner in `accent` after the range
9. r7  Empty -- no rows: both arrows `disabled`
```

```text
── chars ──
13–24 of 312 rows                                                            ‹ ›
1–12 of 312 rows                                                             ‹ ›
301–312 of 312 rows                                                          ‹ ›
1–3 of 3 deployments                                                         ‹ ›
449,951–450,000 of 1,048,576 rows                                            ‹ ›
Page 3 of 26                                                                 ‹ ›
37–48 of 312 rows ⠋                                                          ‹ ›
0 of 0 rows                                                                  ‹ ›
── style ──
BBBBBddddBBBddddd............................................................F.F
BBBBddddBBBddddd.............................................................x.a
BBBBBBBddddBBBddddd..........................................................a.x
BBBddddBdddddddddddd.........................................................x.x
BBBBBBBBBBBBBBBddddBBBBBBBBBddddd............................................a.a
dddddBddddBB.................................................................a.a
BBBBBddddBBBddddd.s..........................................................a.a
BddddBddddd..................................................................x.x
── legend ──
.  default
B  fg=primary bold -- a count
d  fg=secondary -- words, gaps, a page number, a closing line
a  fg=primary -- an arrow that can move
x  fg=disabled -- an arrow at a bound
s  fg=accent -- the spinner
F  fg=contrast bg=focus bold -- the focused chip or arrow
```

```wireframe 40x8 id=range-40
13–24 of 312 rows                    ‹ ›
1–12 of 312 rows                     ‹ ›
301–312 of 312 rows                  ‹ ›
1–3 of 3 deployments                 ‹ ›
449,951–450,000 of 1,048,576 rows    ‹ ›
Page 3 of 26                         ‹ ›
37–48 of 312 rows ⠋                  ‹ ›
0 of 0 rows                          ‹ ›
```

```text
Callouts (40x8, 0-based):
1. r0 c0-c16  Range -- counts `primary` bold, words `secondary`
2. r0 c37-c39  Arrows -- `‹` `›` at the right edge, one cell apart, `primary` while they can move
3. r1  First page -- `‹` in `disabled`
4. r2  Last page -- `›` in `disabled`
5. r3  One page -- both arrows `disabled`
6. r4  Huge -- counts grouped by thousands
7. r5  Pages -- no total: the page and the count of pages
8. r6  Loading -- the `braille` spinner in `accent` after the range
9. r7  Empty -- no rows: both arrows `disabled`
```

```text
── chars ──
13–24 of 312 rows                    ‹ ›
1–12 of 312 rows                     ‹ ›
301–312 of 312 rows                  ‹ ›
1–3 of 3 deployments                 ‹ ›
449,951–450,000 of 1,048,576 rows    ‹ ›
Page 3 of 26                         ‹ ›
37–48 of 312 rows ⠋                  ‹ ›
0 of 0 rows                          ‹ ›
── style ──
BBBBBddddBBBddddd....................F.F
BBBBddddBBBddddd.....................x.a
BBBBBBBddddBBBddddd..................a.x
BBBddddBdddddddddddd.................x.x
BBBBBBBBBBBBBBBddddBBBBBBBBBddddd....a.a
dddddBddddBB.........................a.a
BBBBBddddBBBddddd.s..................a.a
BddddBddddd..........................x.x
── legend ──
.  default
B  fg=primary bold -- a count
d  fg=secondary -- words, gaps, a page number, a closing line
a  fg=primary -- an arrow that can move
x  fg=disabled -- an arrow at a bound
s  fg=accent -- the spinner
F  fg=contrast bg=focus bold -- the focused chip or arrow
```

#### 40 columns, ASCII

The dash, the arrows and the spinner take their ASCII forms; widths do not change.

```wireframe 40x8 id=range-ascii-40
13-24 of 312 rows                    < >
1-12 of 312 rows                     < >
301-312 of 312 rows                  < >
1-3 of 3 deployments                 < >
449,951-450,000 of 1,048,576 rows    < >
Page 3 of 26                         < >
37-48 of 312 rows |                  < >
0 of 0 rows                          < >
```

```text
Callouts (40x8, 0-based):
1. r0 c37-c39  Arrows -- `<` `>`
2. r0 c2-c2  Dash -- the range's dash is `-`
3. r6 c18-c18  Loading -- the `line` spinner
```

```text
── chars ──
13-24 of 312 rows                    < >
1-12 of 312 rows                     < >
301-312 of 312 rows                  < >
1-3 of 3 deployments                 < >
449,951-450,000 of 1,048,576 rows    < >
Page 3 of 26                         < >
37-48 of 312 rows |                  < >
0 of 0 rows                          < >
── style ──
BBBBBddddBBBddddd....................F.F
BBBBddddBBBddddd.....................x.a
BBBBBBBddddBBBddddd..................a.x
BBBddddBdddddddddddd.................x.x
BBBBBBBBBBBBBBBddddBBBBBBBBBddddd....a.a
dddddBddddBB.........................a.a
BBBBBddddBBBddddd.s..................a.a
BddddBddddd..........................x.x
── legend ──
.  default
B  fg=primary bold -- a count
d  fg=secondary -- words, gaps, a page number, a closing line
a  fg=primary -- an arrow that can move
x  fg=disabled -- an arrow at a bound
s  fg=accent -- the spinner
F  fg=contrast bg=focus bold -- the focused chip or arrow
```

### pages

Page strips at the ends and the middle, a short run, a single page, a huge count, and a loading one. A strip is as wide at 40 columns as at 80.

```wireframe 80x8 id=pages-80
‹ ▐ 1▌  2   3   4   5   …  26  ›
‹   1   2 ▐ 3▌  4   5   …  26  ›
‹   1   …  12 ▐13▌ 14   …  26  ›
‹   1   …  22  23  24  25 ▐26▌ ›
‹  1 ▐2▌ 3  ›
‹ ▐1▌ ›
‹    1    …  262 ▐263▌ 264    …  525  ›
‹   1   …  12 ▐ ⠋▌ 14   …  26  ›
```

```text
Callouts (80x8, 0-based):
1. r0 c0-c31  Strip -- `‹`, a blank cell, seven slots, a blank cell, `›`; each slot the last page number's width plus a blank cell either side, digits against the right, so `›` holds its column; the current page `solid(accent)`, caps in its slot's blank cells
2. r2  Middle -- pages 1 and 26 flank the current page and the one either side of it, `…` where pages are skipped
3. r4-r5  Short -- seven pages or fewer show every page, one slot each
4. r6 c0-c38  Huge -- 1,048,576 rows at 2,000 a page: 525 pages, so every slot is five cells
5. r7 c14-c17  Loading -- the `braille` spinner in `contrast` takes the current page's number
```

```text
── chars ──
‹ ▐ 1▌  2   3   4   5   …  26  ›
‹   1   2 ▐ 3▌  4   5   …  26  ›
‹   1   …  12 ▐13▌ 14   …  26  ›
‹   1   …  22  23  24  25 ▐26▌ ›
‹  1 ▐2▌ 3  ›
‹ ▐1▌ ›
‹    1    …  262 ▐263▌ 264    …  525  ›
‹   1   …  12 ▐ ⠋▌ 14   …  26  ›
── style ──
x.kFXk..d...d...d...d...d..dd..a
a...d...d.pPPp..d...d...d..dd..a
a...d...d..dd.pPPp.dd...d..dd..a
a...d...d..dd..dd..dd..dd.pPPp.x
a..d.pPp.d..a
x.pPp.x
a....d....d..ddd.pPPPp.ddd....d..ddd..a
a...d...d..dd.pPSp.dd...d..dd..a
── legend ──
.  default
d  fg=secondary -- words, gaps, a page number, a closing line
a  fg=primary -- an arrow that can move
x  fg=disabled -- an arrow at a bound
P  fg=contrast bg=accent bold -- the current page, solid(accent)
p  fg=accent -- its caps
S  fg=contrast bg=accent -- the spinner in the current slot
F  fg=contrast bg=focus bold -- the focused chip or arrow
X  fg=contrast bg=focus bold underline -- the number on the focused current page
k  fg=focus -- the caps of the focused chip
```

```wireframe 40x8 id=pages-40
‹ ▐ 1▌  2   3   4   5   …  26  ›
‹   1   2 ▐ 3▌  4   5   …  26  ›
‹   1   …  12 ▐13▌ 14   …  26  ›
‹   1   …  22  23  24  25 ▐26▌ ›
‹  1 ▐2▌ 3  ›
‹ ▐1▌ ›
‹    1    …  262 ▐263▌ 264    …  525  ›
‹   1   …  12 ▐ ⠋▌ 14   …  26  ›
```

```text
Callouts (40x8, 0-based):
1. r0 c0-c31  Strip -- `‹`, a blank cell, seven slots, a blank cell, `›`; each slot the last page number's width plus a blank cell either side, digits against the right, so `›` holds its column; the current page `solid(accent)`, caps in its slot's blank cells
2. r2  Middle -- pages 1 and 26 flank the current page and the one either side of it, `…` where pages are skipped
3. r4-r5  Short -- seven pages or fewer show every page, one slot each
4. r6 c0-c38  Huge -- 1,048,576 rows at 2,000 a page: 525 pages, so every slot is five cells
5. r7 c14-c17  Loading -- the `braille` spinner in `contrast` takes the current page's number
```

```text
── chars ──
‹ ▐ 1▌  2   3   4   5   …  26  ›
‹   1   2 ▐ 3▌  4   5   …  26  ›
‹   1   …  12 ▐13▌ 14   …  26  ›
‹   1   …  22  23  24  25 ▐26▌ ›
‹  1 ▐2▌ 3  ›
‹ ▐1▌ ›
‹    1    …  262 ▐263▌ 264    …  525  ›
‹   1   …  12 ▐ ⠋▌ 14   …  26  ›
── style ──
x.kFXk..d...d...d...d...d..dd..a
a...d...d.pPPp..d...d...d..dd..a
a...d...d..dd.pPPp.dd...d..dd..a
a...d...d..dd..dd..dd..dd.pPPp.x
a..d.pPp.d..a
x.pPp.x
a....d....d..ddd.pPPPp.ddd....d..ddd..a
a...d...d..dd.pPSp.dd...d..dd..a
── legend ──
.  default
d  fg=secondary -- words, gaps, a page number, a closing line
a  fg=primary -- an arrow that can move
x  fg=disabled -- an arrow at a bound
P  fg=contrast bg=accent bold -- the current page, solid(accent)
p  fg=accent -- its caps
S  fg=contrast bg=accent -- the spinner in the current slot
F  fg=contrast bg=focus bold -- the focused chip or arrow
X  fg=contrast bg=focus bold underline -- the number on the focused current page
k  fg=focus -- the caps of the focused chip
```

#### 40 columns, ASCII

Arrows, caps, the gap and the spinner take their ASCII forms; every slot keeps its width.

```wireframe 40x8 id=pages-ascii-40
< [ 1]  2   3   4   5   ~  26  >
<   1   2 [ 3]  4   5   ~  26  >
<   1   ~  12 [13] 14   ~  26  >
<   1   ~  22  23  24  25 [26] >
<  1 [2] 3  >
< [1] >
<    1    ~  262 [263] 264    ~  525  >
<   1   ~  12 [ |] 14   ~  26  >
```

```text
Callouts (40x8, 0-based):
1. r0 c0-c31  Strip -- arrows `<` `>`, caps `[` `]`; the slots keep their widths
2. r2 c6-c9  Gap -- `~` for a gap, one cell like `…`
3. r7 c14-c17  Loading -- the `line` spinner
```

```text
── chars ──
< [ 1]  2   3   4   5   ~  26  >
<   1   2 [ 3]  4   5   ~  26  >
<   1   ~  12 [13] 14   ~  26  >
<   1   ~  22  23  24  25 [26] >
<  1 [2] 3  >
< [1] >
<    1    ~  262 [263] 264    ~  525  >
<   1   ~  12 [ |] 14   ~  26  >
── style ──
x.jFXj..d...d...d...d...d..dd..a
a...d...d.pPPp..d...d...d..dd..a
a...d...d..dd.pPPp.dd...d..dd..a
a...d...d..dd..dd..dd..dd.pPPp.x
a..d.pPp.d..a
x.pPp.x
a....d....d..ddd.pPPPp.ddd....d..ddd..a
a...d...d..dd.pPSp.dd...d..dd..a
── legend ──
.  default
d  fg=secondary -- words, gaps, a page number, a closing line
a  fg=primary -- an arrow that can move
x  fg=disabled -- an arrow at a bound
P  fg=contrast bg=accent bold -- the current page, solid(accent)
p  fg=accent -- its caps
S  fg=contrast bg=accent -- the spinner in the current slot
F  fg=contrast bg=focus bold -- the focused chip or arrow
X  fg=contrast bg=focus bold underline -- the number on the focused current page
j  fg=focus bold -- the caps of the focused current page
```

### more

The more row at the first page, the last, and past it; counted by pages; with no count; and with a huge one.

```wireframe 80x17 id=more-80
────────────────────────────────────────────────────────────────────────────────
                      ▐Show 50 more commits ˅▌ · 262 left

────────────────────────────────────────────────────────────────────────────────
                       ▐Show 12 more commits ˅▌ · 12 left

────────────────────────────────────────────────────────────────────────────────
                             All 312 commits shown

────────────────────────────────────────────────────────────────────────────────
                          ▐Show more ˅▌ · 3 pages left

────────────────────────────────────────────────────────────────────────────────
                            ▐Show 100 more events ˅▌

────────────────────────────────────────────────────────────────────────────────
                      ▐Show 50 more rows ˅▌ · 598,576 left
```

```text
Callouts (80x17, 0-based):
1. r0-r1  More -- a hairline, then the `surface` chip centred, `˅` in it, the count left in `secondary`
2. r3-r4  Last page -- the chip asks for the 12 left
3. r6-r7  Done -- no chip; a `secondary` line
4. r9-r10  Pages -- counted in pages
5. r12-r13  No count -- no total, no count left
6. r15-r16  Huge -- grouped by thousands
```

```text
── chars ──
────────────────────────────────────────────────────────────────────────────────
                      ▐Show 50 more commits ˅▌ · 262 left

────────────────────────────────────────────────────────────────────────────────
                       ▐Show 12 more commits ˅▌ · 12 left

────────────────────────────────────────────────────────────────────────────────
                             All 312 commits shown

────────────────────────────────────────────────────────────────────────────────
                          ▐Show more ˅▌ · 3 pages left

────────────────────────────────────────────────────────────────────────────────
                            ▐Show 100 more events ˅▌

────────────────────────────────────────────────────────────────────────────────
                      ▐Show 50 more rows ˅▌ · 598,576 left
── style ──
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
......................kFFFFFFFFFFFFFFFFFFFFFFkddddddddddd

LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
.......................mMMMMMMMMMMMMMMMMMMMMMMmdddddddddd

LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
.............................ddddddddddddddddddddd

LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
..........................mMMMMMMMMMMMmddddddddddddddd

LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
............................mMMMMMMMMMMMMMMMMMMMMMMm

LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
......................mMMMMMMMMMMMMMMMMMMMmddddddddddddddd
── legend ──
.  default
d  fg=secondary -- words, gaps, a page number, a closing line
L  fg=border -- the more row's hairline
M  fg=primary bg=surface -- the more chip
m  fg=surface -- its caps
F  fg=contrast bg=focus bold -- the focused chip or arrow
k  fg=focus -- the caps of the focused chip
```

```wireframe 40x17 id=more-40
────────────────────────────────────────
  ▐Show 50 more commits ˅▌ · 262 left

────────────────────────────────────────
   ▐Show 12 more commits ˅▌ · 12 left

────────────────────────────────────────
         All 312 commits shown

────────────────────────────────────────
      ▐Show more ˅▌ · 3 pages left

────────────────────────────────────────
        ▐Show 100 more events ˅▌

────────────────────────────────────────
  ▐Show 50 more rows ˅▌ · 598,576 left
```

```text
Callouts (40x17, 0-based):
1. r0-r1  More -- a hairline, then the `surface` chip centred, `˅` in it, the count left in `secondary`
2. r3-r4  Last page -- the chip asks for the 12 left
3. r6-r7  Done -- no chip; a `secondary` line
4. r9-r10  Pages -- counted in pages
5. r12-r13  No count -- no total, no count left
6. r15-r16  Huge -- grouped by thousands
```

```text
── chars ──
────────────────────────────────────────
  ▐Show 50 more commits ˅▌ · 262 left

────────────────────────────────────────
   ▐Show 12 more commits ˅▌ · 12 left

────────────────────────────────────────
         All 312 commits shown

────────────────────────────────────────
      ▐Show more ˅▌ · 3 pages left

────────────────────────────────────────
        ▐Show 100 more events ˅▌

────────────────────────────────────────
  ▐Show 50 more rows ˅▌ · 598,576 left
── style ──
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
..kFFFFFFFFFFFFFFFFFFFFFFkddddddddddd

LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
...mMMMMMMMMMMMMMMMMMMMMMMmdddddddddd

LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
.........ddddddddddddddddddddd

LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
......mMMMMMMMMMMMmddddddddddddddd

LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
........mMMMMMMMMMMMMMMMMMMMMMMm

LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
..mMMMMMMMMMMMMMMMMMMMmddddddddddddddd
── legend ──
.  default
d  fg=secondary -- words, gaps, a page number, a closing line
L  fg=border -- the more row's hairline
M  fg=primary bg=surface -- the more chip
m  fg=surface -- its caps
F  fg=contrast bg=focus bold -- the focused chip or arrow
k  fg=focus -- the caps of the focused chip
```

#### 40 columns, ASCII

Caps, the chevron, the separator and the hairline take their ASCII forms.

```wireframe 40x5 id=more-ascii-40
----------------------------------------
  [Show 50 more commits v] | 262 left

----------------------------------------
         All 312 commits shown
```

```text
Callouts (40x5, 0-based):
1. r1 c2-c24  More chip -- caps `[` `]`, the chevron `v`
2. r1 c26-c26  Separator -- `|` for `·`
3. r0 c0-c39  Hairline -- `-`
```

```text
── chars ──
----------------------------------------
  [Show 50 more commits v] | 262 left

----------------------------------------
         All 312 commits shown
── style ──
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
..kFFFFFFFFFFFFFFFFFFFFFFkddddddddddd

LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
.........ddddddddddddddddddddd
── legend ──
.  default
d  fg=secondary -- words, gaps, a page number, a closing line
L  fg=border -- the more row's hairline
F  fg=contrast bg=focus bold -- the focused chip or arrow
k  fg=focus -- the caps of the focused chip
```

### more-load

The more row with 50 of 312 commits shown.

```wireframe 80x2 id=more-load-80
────────────────────────────────────────────────────────────────────────────────
                      ▐Show 50 more commits ˅▌ · 262 left
```

```text
Callouts (80x2, 0-based):
1. r0-r1  More -- 50 of 312 shown
```

```text
── chars ──
────────────────────────────────────────────────────────────────────────────────
                      ▐Show 50 more commits ˅▌ · 262 left
── style ──
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
......................kFFFFFFFFFFFFFFFFFFFFFFkddddddddddd
── legend ──
.  default
d  fg=secondary -- words, gaps, a page number, a closing line
L  fg=border -- the more row's hairline
F  fg=contrast bg=focus bold -- the focused chip or arrow
k  fg=focus -- the caps of the focused chip
```

```wireframe 40x2 id=more-load-40
────────────────────────────────────────
  ▐Show 50 more commits ˅▌ · 262 left
```

```text
Callouts (40x2, 0-based):
1. r0-r1  More -- 50 of 312 shown
```

```text
── chars ──
────────────────────────────────────────
  ▐Show 50 more commits ˅▌ · 262 left
── style ──
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
..kFFFFFFFFFFFFFFFFFFFFFFkddddddddddd
── legend ──
.  default
d  fg=secondary -- words, gaps, a page number, a closing line
L  fg=border -- the more row's hairline
F  fg=contrast bg=focus bold -- the focused chip or arrow
k  fg=focus -- the caps of the focused chip
```

### more-load-step-1

After a click on the chip: the program sets `loading` and asks for page 2.

```wireframe 80x2 id=more-load-step-1-80
────────────────────────────────────────────────────────────────────────────────
                            ▐Loading… ⠋▌ · 212 left
```

```text
Callouts (80x2, 0-based):
1. r0-r1  Loading -- after a click: the chip says `Loading…`, the spinner in `accent` on the chip's `surface` in place of `˅`
```

```text
── chars ──
────────────────────────────────────────────────────────────────────────────────
                            ▐Loading… ⠋▌ · 212 left
── style ──
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
............................kFFFFFFFFFFkddddddddddd
── legend ──
.  default
d  fg=secondary -- words, gaps, a page number, a closing line
L  fg=border -- the more row's hairline
F  fg=contrast bg=focus bold -- the focused chip or arrow
k  fg=focus -- the caps of the focused chip
```

```wireframe 40x2 id=more-load-step-1-40
────────────────────────────────────────
        ▐Loading… ⠋▌ · 212 left
```

```text
Callouts (40x2, 0-based):
1. r0-r1  Loading -- after a click: the chip says `Loading…`, the spinner in `accent` on the chip's `surface` in place of `˅`
```

```text
── chars ──
────────────────────────────────────────
        ▐Loading… ⠋▌ · 212 left
── style ──
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
........kFFFFFFFFFFkddddddddddd
── legend ──
.  default
d  fg=secondary -- words, gaps, a page number, a closing line
L  fg=border -- the more row's hairline
F  fg=contrast bg=focus bold -- the focused chip or arrow
k  fg=focus -- the caps of the focused chip
```

### more-load-step-2

Page 2 has come: 100 shown, 212 left.

```wireframe 80x2 id=more-load-step-2-80
────────────────────────────────────────────────────────────────────────────────
                      ▐Show 50 more commits ˅▌ · 212 left
```

```text
Callouts (80x2, 0-based):
1. r0-r1  More -- 100 of 312 shown
```

```text
── chars ──
────────────────────────────────────────────────────────────────────────────────
                      ▐Show 50 more commits ˅▌ · 212 left
── style ──
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
......................kFFFFFFFFFFFFFFFFFFFFFFkddddddddddd
── legend ──
.  default
d  fg=secondary -- words, gaps, a page number, a closing line
L  fg=border -- the more row's hairline
F  fg=contrast bg=focus bold -- the focused chip or arrow
k  fg=focus -- the caps of the focused chip
```

```wireframe 40x2 id=more-load-step-2-40
────────────────────────────────────────
  ▐Show 50 more commits ˅▌ · 212 left
```

```text
Callouts (40x2, 0-based):
1. r0-r1  More -- 100 of 312 shown
```

```text
── chars ──
────────────────────────────────────────
  ▐Show 50 more commits ˅▌ · 212 left
── style ──
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
..kFFFFFFFFFFFFFFFFFFFFFFkddddddddddd
── legend ──
.  default
d  fg=secondary -- words, gaps, a page number, a closing line
L  fg=border -- the more row's hairline
F  fg=contrast bg=focus bold -- the focused chip or arrow
k  fg=focus -- the caps of the focused chip
```

### preview

Its three looks, one row apart.

```wireframe 80x6 id=preview-80
13–24 of 312 rows                                                            ‹ ›

‹   1   2 ▐ 3▌  4   5   …  26  ›

────────────────────────────────────────────────────────────────────────────────
                      ▐Show 50 more commits ˅▌ · 262 left
```

```text
Callouts (80x6, 0-based):
1. r0  Range -- rows 13–24
2. r2  Pages -- page 3 of 26
3. r4-r5  More -- 50 of 312 commits shown
```

```text
── chars ──
13–24 of 312 rows                                                            ‹ ›

‹   1   2 ▐ 3▌  4   5   …  26  ›

────────────────────────────────────────────────────────────────────────────────
                      ▐Show 50 more commits ˅▌ · 262 left
── style ──
BBBBBddddBBBddddd............................................................F.F

a...d...d.pPPp..d...d...d..dd..a

LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
......................mMMMMMMMMMMMMMMMMMMMMMMmddddddddddd
── legend ──
.  default
B  fg=primary bold -- a count
d  fg=secondary -- words, gaps, a page number, a closing line
a  fg=primary -- an arrow that can move
P  fg=contrast bg=accent bold -- the current page, solid(accent)
p  fg=accent -- its caps
L  fg=border -- the more row's hairline
M  fg=primary bg=surface -- the more chip
m  fg=surface -- its caps
F  fg=contrast bg=focus bold -- the focused chip or arrow
```

```wireframe 40x6 id=preview-40
13–24 of 312 rows                    ‹ ›

‹   1   2 ▐ 3▌  4   5   …  26  ›

────────────────────────────────────────
  ▐Show 50 more commits ˅▌ · 262 left
```

```text
Callouts (40x6, 0-based):
1. r0  Range -- rows 13–24
2. r2  Pages -- page 3 of 26
3. r4-r5  More -- 50 of 312 commits shown
```

```text
── chars ──
13–24 of 312 rows                    ‹ ›

‹   1   2 ▐ 3▌  4   5   …  26  ›

────────────────────────────────────────
  ▐Show 50 more commits ˅▌ · 262 left
── style ──
BBBBBddddBBBddddd....................F.F

a...d...d.pPPp..d...d...d..dd..a

LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
..mMMMMMMMMMMMMMMMMMMMMMMmddddddddddd
── legend ──
.  default
B  fg=primary bold -- a count
d  fg=secondary -- words, gaps, a page number, a closing line
a  fg=primary -- an arrow that can move
P  fg=contrast bg=accent bold -- the current page, solid(accent)
p  fg=accent -- its caps
L  fg=border -- the more row's hairline
M  fg=primary bg=surface -- the more chip
m  fg=surface -- its caps
F  fg=contrast bg=focus bold -- the focused chip or arrow
```

## Key table

`h`, `l`, `g` and `G` are not listed in the key legend. A key with nowhere to go, such as Left on the first page, is left to the views around and not in the legend, and so is every key of a pager with nothing to press, whose `more` event is ignored too. The program still sets `page` itself.

| Key          | Precondition                     | Effect                              | Consumed |
| ------------ | -------------------------------- | ----------------------------------- | -------- |
| Left or `h`  | `range` or `pages`, a page back  | sends `change` with the page before | yes      |
| Right or `l` | `range` or `pages`, a page ahead | sends `change` with the page after  | yes      |
| Home or `g`  | `range` or `pages`, past page 1  | sends `change` with `1`             | yes      |
| End or `G`   | the last page is known and ahead | sends `change` with the last page   | yes      |
| Enter, Space | `more`, not loading              | sends `action` with `more`          | yes      |

## Mouse table

| Event | Region            | Precondition          | Effect                              | Consumed |
| ----- | ----------------- | --------------------- | ----------------------------------- | -------- |
| click | `‹`               | not on the first page | sends `change` with the page before | yes      |
| click | `›`               | not on the last page  | sends `change` with the page after  | yes      |
| click | Arrow             | at a bound            | none                                | no       |
| click | More chip         | not loading           | sends `action` with `more`          | yes      |
| click | Page              | not the current page  | sends `change` with that page       | yes      |
| move  | Arrow, page, chip | can be clicked        | the `hover` fill under the pointer  | no       |

## Colour

| Part                   | Role                              |
| ---------------------- | --------------------------------- |
| arrow                  | `primary`; at a bound, `disabled` |
| count                  | `primary`, bold                   |
| current page           | `solid(accent)`; caps in `accent` |
| hairline               | `border`                          |
| hovered part           | its role on `hover`               |
| more chip              | `primary` on `surface`            |
| focused page, chip     | `solid(focus)`                    |
| focused range arrow    | `solid(focus)`                    |
| page, gap, words, left | `secondary`                       |
| spinner                | `accent`                          |

## Degradation

- `NO_COLOR`: the current page keeps its caps and turns reverse, the spinner with it; arrows at a bound are dim. With focus the page number is underlined too, and the more chip and a range's arrows turn reverse.
- ASCII: arrows are `<` `>`, caps `[` `]`, the gap `~`, one cell as `…` is, so slots keep their widths, the dash in a range `-`, the `·` separator `|`, the chevron `v`, the spinner `line`, and the hairline `-`.

## Open questions

- **Current page.** `solid(accent)`, the look of a selected segment. The alternative is `faint(accent)`, quieter beside a table's selection.
- **Keys.** The keys work only while the pager has focus, so a table above it keeps its own. The alternative also declares `[` and `]`, which a TabBar already declares.
- **The more chip.** It reads as a [Button](button.md) on `surface`. The alternative draws it as a link with no fill.
