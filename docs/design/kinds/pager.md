---
kind: view
status: wireframed
wire: pager
swift: Pager
page: Lists
group: lists
milestone: 2
cells: fallback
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

# Pager

Where the user is in a long run of rows, and the way to the next page.

TSP reference: `elements/lists.md#pager`.

## Anatomy

- `more`: two rows. A hairline in `border` across the full width, then, centred, a chip on `surface` between [caps](../tokens.md#caps) that asks for the next page, `˅` at its end, and after it `·` and what is left in `secondary`. Past the last page the chip gives way to a `secondary` line, `All 312 commits shown`. Loading, the chip reads `Loading…` and the `braille` [spinner](../tokens.md#spinners) takes the `˅`'s cell.
- `pages`: `‹`, the page numbers, `›`, each number with one blank cell on each side. The current page is `solid(accent)`, its padding drawn as caps. Seven pages or fewer show every page; more show the first and the last, the current page and its neighbours, or the first five or last five at an end, with `…` for each gap, so the strip keeps at most seven numbers.
- `range` (the default): one row. The range and the total, `13–24 of 312 rows`, counts in `primary` bold and words in `secondary`, at the left; `‹` and `›` at the right edge, one cell apart. With pages and no total, it reads `Page 3 of 26`.

Counts are grouped by thousands. An arrow at a bound is `disabled`. While `loading`, the spinner follows the range or the `›`. A pager does not take focus and declares no keys; a click on an arrow or a page sends `change` with the new page as its value, and a click on the more chip sends `action` with `more`.

## States

The catalogue's states at 80 and 40 columns. Every pager fits at 40 columns: the arrows stay at the right edge and the more chip stays centred.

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
BBBBBddddBBBddddd............................................................a.a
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
BBBBBddddBBBddddd....................a.a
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
```

### pages

Page strips at the ends and the middle, a short run, a single page, a huge count, and a loading one.

```wireframe 80x8 id=pages-80
‹ ▐1▌ 2  3  4  5  …  26  ›
‹  1  2 ▐3▌ 4  5  …  26  ›
‹  1  …  12 ▐13▌ 14  …  26  ›
‹  1  …  22  23  24  25 ▐26▌ ›
‹  1 ▐2▌ 3  ›
‹ ▐1▌ ›
‹  1  …  262 ▐263▌ 264  …  525  ›
‹  1  …  12 ▐13▌ 14  …  26  › ⠋
```

```text
Callouts (80x8, 0-based):
1. r0  Strip -- `‹`, the page numbers in `secondary`, `›`; the current page `solid(accent)` between caps
2. r2  Middle -- the first and last page, the current one and its neighbours, `…` for the gaps
3. r4-r5  Short -- seven pages or fewer show every page
4. r6  Huge -- 1,048,576 rows at 2,000 a page: 525 pages
5. r7  Loading -- the spinner after `›`
```

```text
── chars ──
‹ ▐1▌ 2  3  4  5  …  26  ›
‹  1  2 ▐3▌ 4  5  …  26  ›
‹  1  …  12 ▐13▌ 14  …  26  ›
‹  1  …  22  23  24  25 ▐26▌ ›
‹  1 ▐2▌ 3  ›
‹ ▐1▌ ›
‹  1  …  262 ▐263▌ 264  …  525  ›
‹  1  …  12 ▐13▌ 14  …  26  › ⠋
── style ──
x.pPp.d..d..d..d..d..dd..a
a..d..d.pPp.d..d..d..dd..a
a..d..d..dd.pPPp.dd..d..dd..a
a..d..d..dd..dd..dd..dd.pPPp.x
a..d.pPp.d..a
x.pPp.x
a..d..d..ddd.pPPPp.ddd..d..ddd..a
a..d..d..dd.pPPp.dd..d..dd..a.s
── legend ──
.  default
d  fg=secondary -- words, gaps, a page number, a closing line
a  fg=primary -- an arrow that can move
x  fg=disabled -- an arrow at a bound
P  fg=contrast bg=accent bold -- the current page, solid(accent)
p  fg=accent -- its caps
s  fg=accent -- the spinner
```

```wireframe 40x8 id=pages-40
‹ ▐1▌ 2  3  4  5  …  26  ›
‹  1  2 ▐3▌ 4  5  …  26  ›
‹  1  …  12 ▐13▌ 14  …  26  ›
‹  1  …  22  23  24  25 ▐26▌ ›
‹  1 ▐2▌ 3  ›
‹ ▐1▌ ›
‹  1  …  262 ▐263▌ 264  …  525  ›
‹  1  …  12 ▐13▌ 14  …  26  › ⠋
```

```text
Callouts (40x8, 0-based):
1. r0  Strip -- `‹`, the page numbers in `secondary`, `›`; the current page `solid(accent)` between caps
2. r2  Middle -- the first and last page, the current one and its neighbours, `…` for the gaps
3. r4-r5  Short -- seven pages or fewer show every page
4. r6  Huge -- 1,048,576 rows at 2,000 a page: 525 pages
5. r7  Loading -- the spinner after `›`
```

```text
── chars ──
‹ ▐1▌ 2  3  4  5  …  26  ›
‹  1  2 ▐3▌ 4  5  …  26  ›
‹  1  …  12 ▐13▌ 14  …  26  ›
‹  1  …  22  23  24  25 ▐26▌ ›
‹  1 ▐2▌ 3  ›
‹ ▐1▌ ›
‹  1  …  262 ▐263▌ 264  …  525  ›
‹  1  …  12 ▐13▌ 14  …  26  › ⠋
── style ──
x.pPp.d..d..d..d..d..dd..a
a..d..d.pPp.d..d..d..dd..a
a..d..d..dd.pPPp.dd..d..dd..a
a..d..d..dd..dd..dd..dd.pPPp.x
a..d.pPp.d..a
x.pPp.x
a..d..d..ddd.pPPPp.ddd..d..ddd..a
a..d..d..dd.pPPp.dd..d..dd..a.s
── legend ──
.  default
d  fg=secondary -- words, gaps, a page number, a closing line
a  fg=primary -- an arrow that can move
x  fg=disabled -- an arrow at a bound
P  fg=contrast bg=accent bold -- the current page, solid(accent)
p  fg=accent -- its caps
s  fg=accent -- the spinner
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
......................mMMMMMMMMMMMMMMMMMMMMMMmddddddddddd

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
..mMMMMMMMMMMMMMMMMMMMMMMmddddddddddd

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
......................mMMMMMMMMMMMMMMMMMMMMMMmddddddddddd
── legend ──
.  default
d  fg=secondary -- words, gaps, a page number, a closing line
L  fg=border -- the more row's hairline
M  fg=primary bg=surface -- the more chip
m  fg=surface -- its caps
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
..mMMMMMMMMMMMMMMMMMMMMMMmddddddddddd
── legend ──
.  default
d  fg=secondary -- words, gaps, a page number, a closing line
L  fg=border -- the more row's hairline
M  fg=primary bg=surface -- the more chip
m  fg=surface -- its caps
```

### more-load-step-1

After a click on the chip: the program sets `loading` and asks for page 2.

```wireframe 80x2 id=more-load-step-1-80
────────────────────────────────────────────────────────────────────────────────
                            ▐Loading… ⠋▌ · 212 left
```

```text
Callouts (80x2, 0-based):
1. r0-r1  Loading -- after a click: the chip says `Loading…`, the spinner in `accent` in place of `˅`
```

```text
── chars ──
────────────────────────────────────────────────────────────────────────────────
                            ▐Loading… ⠋▌ · 212 left
── style ──
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
............................mMMMMMMMMMsmddddddddddd
── legend ──
.  default
d  fg=secondary -- words, gaps, a page number, a closing line
s  fg=accent -- the spinner
L  fg=border -- the more row's hairline
M  fg=primary bg=surface -- the more chip
m  fg=surface -- its caps
```

```wireframe 40x2 id=more-load-step-1-40
────────────────────────────────────────
        ▐Loading… ⠋▌ · 212 left
```

```text
Callouts (40x2, 0-based):
1. r0-r1  Loading -- after a click: the chip says `Loading…`, the spinner in `accent` in place of `˅`
```

```text
── chars ──
────────────────────────────────────────
        ▐Loading… ⠋▌ · 212 left
── style ──
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
........mMMMMMMMMMsmddddddddddd
── legend ──
.  default
d  fg=secondary -- words, gaps, a page number, a closing line
s  fg=accent -- the spinner
L  fg=border -- the more row's hairline
M  fg=primary bg=surface -- the more chip
m  fg=surface -- its caps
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
......................mMMMMMMMMMMMMMMMMMMMMMMmddddddddddd
── legend ──
.  default
d  fg=secondary -- words, gaps, a page number, a closing line
L  fg=border -- the more row's hairline
M  fg=primary bg=surface -- the more chip
m  fg=surface -- its caps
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
..mMMMMMMMMMMMMMMMMMMMMMMmddddddddddd
── legend ──
.  default
d  fg=secondary -- words, gaps, a page number, a closing line
L  fg=border -- the more row's hairline
M  fg=primary bg=surface -- the more chip
m  fg=surface -- its caps
```

### preview

Its three looks, one row apart.

```wireframe 80x6 id=preview-80
13–24 of 312 rows                                                            ‹ ›

‹  1  2 ▐3▌ 4  5  …  26  ›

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

‹  1  2 ▐3▌ 4  5  …  26  ›

────────────────────────────────────────────────────────────────────────────────
                      ▐Show 50 more commits ˅▌ · 262 left
── style ──
BBBBBddddBBBddddd............................................................a.a

a..d..d.pPp.d..d..d..dd..a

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
```

```wireframe 40x6 id=preview-40
13–24 of 312 rows                    ‹ ›

‹  1  2 ▐3▌ 4  5  …  26  ›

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

‹  1  2 ▐3▌ 4  5  …  26  ›

────────────────────────────────────────
  ▐Show 50 more commits ˅▌ · 262 left
── style ──
BBBBBddddBBBddddd....................a.a

a..d..d.pPp.d..d..d..dd..a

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
```

## Key table

A pager is no focus stop and declares no keys; the program binds paging keys, such as PageDown in a table, which moves the table's own rows.

| Key     | Precondition | Effect                                    | Consumed |
| ------- | ------------ | ----------------------------------------- | -------- |
| any key | always       | none; the program binds the keys it wants | no       |

## Mouse table

| Event | Region            | Precondition          | Effect                              | Consumed |
| ----- | ----------------- | --------------------- | ----------------------------------- | -------- |
| click | `‹`               | not on the first page | sends `change` with the page before | yes      |
| click | `›`               | not on the last page  | sends `change` with the page after  | yes      |
| click | Arrow             | at a bound            | none                                | yes      |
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
| more chip              | `primary` on `surface`            |
| page, gap, words, left | `secondary`                       |
| spinner                | `accent`                          |

## Degradation

- `NO_COLOR`: the current page keeps its caps and turns reverse; arrows at a bound are dim.
- ASCII: arrows are `<` `>`, caps `[` `]`, the gap `...`, the dash in a range `-`, the spinner `line`, and the hairline `-`.

## Open questions

- **Current page.** `solid(accent)`, the look of a selected segment. The alternative is `faint(accent)`, quieter beside a table's selection.
- **Keys.** None declared, so a pager under a table never takes PageDown from it. The alternative declares `[` and `]`, which Tabs already declares.
- **The more chip.** It reads as a [Button](button.md) on `surface`. The alternative draws it as a link with no fill.
