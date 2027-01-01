---
kind: view
status: implemented
wire: scroll
swift: ScrollView
page: Layout
group: panes
milestone: 4
cells: drawn
described: true
props:
- bar
- gap
- noun
- pinned
- stick
- variant
---

# ScrollView

A window onto content that may be taller than the space it has, such as a page's side pane, a long set of changes, or a log that keeps its newest line in sight.

TSP reference: `elements/layout.md#scroll`.

`ScrollView` is the view. [The kind](#the-kind) is what a page asks of it and what a person sees. [The viewport](#the-viewport) is how it measures, clips, moves and routes keys.

## The kind

The children stack from the top, `gap` apart, and the box shows as many rows as it has. It fills the height its parent gives it, and is as tall as its children when its parent gives it none. Under `max` it is as tall as its children, up to `max` or what its parent gives it, whichever is less. When every child fits it draws no mark, no chip and no pill.

| Prop      | Values                                 | Default | Meaning                                                                         |
| --------- | -------------------------------------- | ------- | ------------------------------------------------------------------------------- |
| `variant` | `bar`, `fade`                          | `bar`   | `fade` adds quiet edges and a count of what is below. An unknown value is `bar` |
| `stick`   | `end`                                  | none    | Keeps the end in sight as content grows, until the person moves up              |
| `pinned`  | true, false                            | true    | With `stick`: whether it opens at its end. A changed value wins over the person |
| `bar`     | `auto`, `always`                       | `auto`  | The two draw alike: a mark whenever the content overflows                       |
| `gap`     | `none`, `xs`, `sm`, `md`, `lg`         | `none`  | Rows left empty between neighbours, as a [VStack](col.md) leaves: 0, 0, 1, 1, 2 |
| `noun`    | a word, or its singular and its plural | none    | The word after a count, as in `4 more lines`; unset, a count reads `4 more`     |

`bar` and `fade` are styles: `.scrollViewStyle(.fade)` fades one box's edges, or those of every scroll box in a view, and `.automatic`, the default, draws as `bar` does. In Swift `stick` and `pinned` are one setting, `.followsEnd()`: [what a described scroll sends](#what-a-described-scroll-sends) says how the two match.

`auto` and `always` draw the same, and neither takes a column while everything fits. A terminal's mark has a cell of its own, and one that hid while nothing moves would change the width of the text beside it.

### Catalogue states

#### default

A build log with `stick` and room to spare; changes with `fade`; a chat with `gap` `sm`; a `bar` that is `always` on; `stick` with `pinned` false; and the four other gaps, each in three rows.

```wireframe 80x49 id=default-80
build 1: start
build 1: compile
build 1: link
build 1: test
build 1: done
build 2: start

change one                                                                     █
change two                                                                     █
change three                                                                   █
change four                                                                    █
change five                                                                    █
change six                                                                     █
change seven                                                                   █
change eight                                                   1 more change ˅ │

Ada: the build is green

Grace: deploying now

Ada: thanks

Grace: done

line one                                                                       █
line two                                                                       █
line three                                                                     │
line four                                                                      │

opens at its start
line two
line three
line four

gap none
second
third

gap xs
second
third

gap md                                                                         █
                                                                               │
second                                                                         │

gap lg                                                                         █
                                                                               │
                                                                               │
```

```text
Callouts (80x49, 0-based):
1. r0-r5  Children -- `stick`, `max` 14 lines: six lines fit, so there is no mark and no pill
2. r7-r14 c79  Mark -- `fade`: nine lines in eight rows, `█` in `accent` on a `│` track in `border`
3. r14 c0-c78  Edge -- the last row in sight, in `secondary` because content goes on below it
4. r14 c62-c78  Chip -- `1 more change` and `chev`, in `secondary` over the row, a blank each side
5. r16-r22  Children -- `gap` `sm`: one blank row between messages
6. r24-r27 c79  Mark -- `bar` and `always`: six lines in four rows
7. r29-r32  Children -- `stick` with `pinned` false: four lines fit, so nothing offers the end
8. r34-r48  Gaps -- `none` and `xs` leave no blank row, `md` one, `lg` two; the last two overflow their three rows
```

```text
── chars ──
build 1: start
build 1: compile
build 1: link
build 1: test
build 1: done
build 2: start

change one                                                                     █
change two                                                                     █
change three                                                                   █
change four                                                                    █
change five                                                                    █
change six                                                                     █
change seven                                                                   █
change eight                                                   1 more change ˅ │

Ada: the build is green

Grace: deploying now

Ada: thanks

Grace: done

line one                                                                       █
line two                                                                       █
line three                                                                     │
line four                                                                      │

opens at its start
line two
line three
line four

gap none
second
third

gap xs
second
third

gap md                                                                         █
                                                                               │
second                                                                         │

gap lg                                                                         █
                                                                               │
                                                                               │
── style ──







...............................................................................A
...............................................................................A
...............................................................................A
...............................................................................A
...............................................................................A
...............................................................................A
...............................................................................A
SSSSSS.SSSSS..................................................SSSSSSSSSSSSSSSSSR









...............................................................................A
...............................................................................A
...............................................................................R
...............................................................................R














...............................................................................A
...............................................................................R
...............................................................................R

...............................................................................A
...............................................................................R
...............................................................................R
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, spinners, marks and the caps of the pill
S  fg=secondary -- times, captions, chips and content fading at an edge
```

```wireframe 40x49 id=default-40
build 1: start
build 1: compile
build 1: link
build 1: test
build 1: done
build 2: start

change one                             █
change two                             █
change three                           █
change four                            █
change five                            █
change six                             █
change seven                           █
change eight           1 more change ˅ │

Ada: the build is green

Grace: deploying now

Ada: thanks

Grace: done

line one                               █
line two                               █
line three                             │
line four                              │

opens at its start
line two
line three
line four

gap none
second
third

gap xs
second
third

gap md                                 █
                                       │
second                                 │

gap lg                                 █
                                       │
                                       │
```

```text
Callouts (40x49, 0-based):
1. r0-r5  Children -- `stick`, `max` 14 lines: six lines fit, so there is no mark and no pill
2. r7-r14 c39  Mark -- `fade`: nine lines in eight rows, `█` in `accent` on a `│` track in `border`
3. r14 c0-c38  Edge -- the last row in sight, in `secondary` because content goes on below it
4. r14 c22-c38  Chip -- `1 more change` and `chev`, in `secondary` over the row, a blank each side
5. r16-r22  Children -- `gap` `sm`: one blank row between messages
6. r24-r27 c39  Mark -- `bar` and `always`: six lines in four rows
7. r29-r32  Children -- `stick` with `pinned` false: four lines fit, so nothing offers the end
8. r34-r48  Gaps -- `none` and `xs` leave no blank row, `md` one, `lg` two; the last two overflow their three rows
```

#### stick

Five lines in four rows. The view opens at its end.

```wireframe 80x4 id=stick-80
build: compile                                                                 │
build: link                                                                    █
build: test                                                                    █
build: done                                                                    █
```

```text
Callouts (80x4, 0-based):
1. r0-r3 c0-c78  Children -- the last four of five lines
2. r0-r3 c79  Mark -- a three-row thumb that ends on the last row: the view is at its end
```

```text
── chars ──
build: compile                                                                 │
build: link                                                                    █
build: test                                                                    █
build: done                                                                    █
── style ──
...............................................................................R
...............................................................................A
...............................................................................A
...............................................................................A
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, spinners, marks and the caps of the pill
```

#### stick-step-1

One more line has come in, and the view has moved with it.

```wireframe 80x4 id=stick-step-1-80
build: link                                                                    │
build: test                                                                    │
build: done                                                                    █
deploy: start                                                                  █
```

```text
Callouts (80x4, 0-based):
1. r3 c0-c12  New line -- it came in below, and the view moved one row to keep its end in sight
2. r0-r3 c79  Mark -- six lines now, so the thumb is two rows; it still ends on the last row
```

```text
── chars ──
build: link                                                                    │
build: test                                                                    │
build: done                                                                    █
deploy: start                                                                  █
── style ──
...............................................................................R
...............................................................................R
...............................................................................A
...............................................................................A
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, spinners, marks and the caps of the pill
```

#### preview

```wireframe 80x15 id=preview-80
build 9                                                                        │
build 10                                                                       │
build 11                                                                       │
build 12                                                                       █

log 1                                                                          █
log 2                                                                          │
log 3                                                                          │
log 4                                                           ▐˅ 8 new lines▌│

change 1                                                                       █
change 2                                                                       █
change 3                                                                       │
change 4                                                                       │
change 5                                                      7 more changes ˅ │
```

```text
Callouts (80x15, 0-based):
1. r0-r3 c79  Mark -- `stick`: the end is in sight, the thumb on the last row
2. r8 c63-c78  Pill -- `stick` with `pinned` false: open at its start, with eight lines below that were never in sight
3. r14 c0-c78  Edge -- `fade`: the last row in sight is quiet
4. r14 c61-c78  Chip -- seven children wholly below the edge
```

```text
── chars ──
build 9                                                                        │
build 10                                                                       │
build 11                                                                       │
build 12                                                                       █

log 1                                                                          █
log 2                                                                          │
log 3                                                                          │
log 4                                                           ▐˅ 8 new lines▌│

change 1                                                                       █
change 2                                                                       █
change 3                                                                       │
change 4                                                                       │
change 5                                                      7 more changes ˅ │
── style ──
...............................................................................R
...............................................................................R
...............................................................................R
...............................................................................A

...............................................................................A
...............................................................................R
...............................................................................R
................................................................APPPPPPPPPPPPPAR

...............................................................................A
...............................................................................A
...............................................................................R
...............................................................................R
SSSSSS.S.....................................................SSSSSSSSSSSSSSSSSSR
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, spinners, marks and the caps of the pill
S  fg=secondary -- times, captions, chips and content fading at an edge
P  fg=contrast bg=accent bold -- the label of a raised button or pill
```

```wireframe 40x15 id=preview-40
build 9                                │
build 10                               │
build 11                               │
build 12                               █

log 1                                  █
log 2                                  │
log 3                                  │
log 4                   ▐˅ 8 new lines▌│

change 1                               █
change 2                               █
change 3                               │
change 4                               │
change 5              7 more changes ˅ │
```

```text
Callouts (40x15, 0-based):
1. r0-r3 c39  Mark -- `stick`: the end is in sight, the thumb on the last row
2. r8 c23-c38  Pill -- `stick` with `pinned` false: open at its start, with eight lines below that were never in sight
3. r14 c0-c38  Edge -- `fade`: the last row in sight is quiet
4. r14 c21-c38  Chip -- seven children wholly below the edge
```

### Following

A view with `stick` is in one of two states, and only the person or the program moves it between them.

- **Following:** the last row of the content is the last row of the view. A new child, or a last child that grows, moves the content up in the same frame that brings it. Nothing marks this state: the thumb on the last row says it.
- **Let go:** any move up lets go: a turn of the wheel, Up, Page Up, Home, or focus that goes to something above. From then on the rows in sight stay the same rows, whatever comes in below and whatever old lines the program drops above. A pill at the right of the last row says that the end is elsewhere.

A view that let go holds the child at its top edge, with the same number of its rows above the edge. Where too few rows are left below that child to fill the view, as when the terminal grows near the end, the last row is drawn at the bottom and the child further down. A view that grows and shrinks back shows the rows it showed before. Lines that come in below while the child is drawn further down move nothing: the view then holds the child it draws at its top edge instead, and shows that one when it shrinks.

```wireframe 80x15 id=stick-parts-80
╭─ Following ─────────────────────────╮  ╭─ Let go ────────────────────────────╮
│ 48 GET /v1/orders 200               │  │ 45 GET /v1/orders 200               │
│ 49 GET /v1/orders 200               │  │ 46 GET /v1/orders 200               █
│ 50 GET /v1/orders 200               │  │ 47 GET /v1/orders 200               █
│ 51 GET /v1/orders 200               █  │ 48 GET /v1/orders 200               │
│ 52 GET /v1/orders 200               █  │ 49 GET /v1/orders 200           ▐˅▌ │
╰─────────────────────────────────────╯  ╰─────────────────────────────────────╯

╭─ Let go, three more came ───────────╮  ╭─ Followed again ────────────────────╮
│ 45 GET /v1/orders 200               │  │ 51 GET /v1/orders 200               │
│ 46 GET /v1/orders 200               █  │ 52 GET /v1/orders 200               │
│ 47 GET /v1/orders 200               │  │ 53 GET /v1/orders 200               │
│ 48 GET /v1/orders 200               │  │ 54 GET /v1/orders 200               │
│ 49 GET /v1/orders 20▐˅ 3 new lines▌ │  │ 55 GET /v1/orders 200               █
╰─────────────────────────────────────╯  ╰─────────────────────────────────────╯
```

```text
Callouts (80x15, 0-based):
1. r1-r5 c0-c38  Following -- the last line is in sight and stays so as lines come in
2. r5 c75-c77  Pill -- let go by three turns of the wheel: the end is below, and nothing came in since
3. r13 c22-c36  Pill -- three lines came in; the five rows in sight are the same five as before
4. r9-r13 c41-c79  Followed again -- the pill was pressed, or the person moved to the end: the pill is gone
5. r1-r5 c38  Mark -- on the right border, `█` in `accent`, one row of the border's line
```

```text
── chars ──
╭─ Following ─────────────────────────╮  ╭─ Let go ────────────────────────────╮
│ 48 GET /v1/orders 200               │  │ 45 GET /v1/orders 200               │
│ 49 GET /v1/orders 200               │  │ 46 GET /v1/orders 200               █
│ 50 GET /v1/orders 200               │  │ 47 GET /v1/orders 200               █
│ 51 GET /v1/orders 200               █  │ 48 GET /v1/orders 200               │
│ 52 GET /v1/orders 200               █  │ 49 GET /v1/orders 200           ▐˅▌ │
╰─────────────────────────────────────╯  ╰─────────────────────────────────────╯

╭─ Let go, three more came ───────────╮  ╭─ Followed again ────────────────────╮
│ 45 GET /v1/orders 200               │  │ 51 GET /v1/orders 200               │
│ 46 GET /v1/orders 200               █  │ 52 GET /v1/orders 200               │
│ 47 GET /v1/orders 200               │  │ 53 GET /v1/orders 200               │
│ 48 GET /v1/orders 200               │  │ 54 GET /v1/orders 200               │
│ 49 GET /v1/orders 20▐˅ 3 new lines▌ │  │ 55 GET /v1/orders 200               █
╰─────────────────────────────────────╯  ╰─────────────────────────────────────╯
── style ──
RR.BBBBBBBBB.RRRRRRRRRRRRRRRRRRRRRRRRRR..RR.BBBBBB.RRRRRRRRRRRRRRRRRRRRRRRRRRRRR
R.....................................R..R.....................................R
R.....................................R..R.....................................A
R.....................................R..R.....................................A
R.....................................A..R.....................................R
R.....................................A..R.................................APA.R
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR..RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR

RR.BBBBBBBBBBBBBBBBBBBBBBB.RRRRRRRRRRRR..RR.BBBBBBBBBBBBBB.RRRRRRRRRRRRRRRRRRRRR
R.....................................R..R.....................................R
R.....................................A..R.....................................R
R.....................................R..R.....................................R
R.....................................R..R.....................................R
R.....................APPPPPPPPPPPPPA.R..R.....................................A
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR..RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, spinners, marks and the caps of the pill
B  bold -- the title
P  fg=contrast bg=accent bold -- the label of a raised button or pill
```

The pill has the caps and the fill of a solid button in `accent`. It is the arrow alone while everything below has been in sight before, and the arrow, a count and the `noun` once there are children below that never were. The count goes down as the person moves over them. Four things follow the end again: a press on the pill, End, reaching the last row by any move, and the program's `end`.

With `pinned` false the view opens at its start and lets go at once, so every child below the edge counts as new. A view whose content all fits follows whatever `pinned` says, so a log that opens empty with `pinned` false follows the lines that come in until the person or the program moves it. Taking `pinned` away leaves the view where it is drawn; it does not jump to the last offset asked for.

The pill lies over the last row, because a row of its own would move the text each time it came or went. At its widest, `▐˅ 999+ new lines▌`, it covers 18 cells. It gives way as the view narrows.

It stands at the right, where log lines are most often blank and where the mark is.

Where the mark is drawn on a ring around the view, one blank cell stands between the pill and the ring, over whatever the row reaches there; a press on that cell is not one on the pill. A mark that keeps a column of its own already stands between, so the pill is flush against it.

```wireframe 80x9 id=pill-room-80
count and noun                            count               arrow
GET /v1/orders 200 14ms              █    GET /v1/orders █    GET /v1/█
GET /v1/orders 200 14ms              │    GET /v1/orders │    GET /v1/│
GET /v1/orders 200 14m▐˅ 3 new lines▌│    GET /v▐˅ 3 new▌│    GET /▐˅▌│

one row                                   three columns
GET /v1/orders 200 14ms           ▐˅▌█    GE█
                                          GE│
                                          GE│
```

```text
Callouts (80x9, 0-based):
1. r3 c22-c36  Pill -- `˅ 3 new lines`: at least 20 columns, so the row keeps some of its own text
2. r3 c48-c56  Pill -- without the noun, from 12 columns
3. r3 c67-c69  Pill -- the arrow alone, from 6 columns
4. r6 c34-c36  Pill -- a viewport of one row draws the arrow alone, whatever its width
5. r6-r8 c42-c44  No pill -- under 6 columns; the mark still says there is more
```

```text
── chars ──
count and noun                            count               arrow
GET /v1/orders 200 14ms              █    GET /v1/orders █    GET /v1/█
GET /v1/orders 200 14ms              │    GET /v1/orders │    GET /v1/│
GET /v1/orders 200 14m▐˅ 3 new lines▌│    GET /v▐˅ 3 new▌│    GET /▐˅▌│

one row                                   three columns
GET /v1/orders 200 14ms           ▐˅▌█    GE█
                                          GE│
                                          GE│
── style ──
SSSSSSSSSSSSSS............................SSSSS...............SSSSS
.....................................A...................A............A
.....................................R...................R............R
......................APPPPPPPPPPPPPAR..........APPPPPPPAR.........APAR

SSSSSSS...................................SSSSSSSSSSSSS
..................................APAA......A
............................................R
............................................R
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, spinners, marks and the caps of the pill
S  fg=secondary -- times, captions, chips and content fading at an edge
P  fg=contrast bg=accent bold -- the label of a raised button or pill
```

### Fading edges

`fade` is for a preview: the person should see at a glance that there is more. The row at an edge beyond which content goes on is drawn in `secondary`, whatever colour the child gave it. A blank cell in it, between two words or after the text, has no style and no fill. At the lower edge a chip counts the children wholly below: `4 more ˅`. When the only thing below is the rest of the last child in sight, there is nothing to count and it reads `More ˅`. A press on the chip moves the view down by its height less one row, as Page Down does.

The chip lies over the right end of the last row, on content that is quiet already. It costs no row and names what the edge hides.

```wireframe 80x8 id=fade-80
╭─ At the start ────────╮  ╭─ In the middle ───────╮   ╭─ At the end ──────────╮
│ change one            █  │ change three          │   │ change five           │
│ change two            █  │ change four           █   │ change six            │
│ change three          █  │ change five           █   │ change seven          │
│ change four           │  │ change six            █   │ change eight          █
│ change five           │  │ change seven          │   │ change nine           █
│ change six  4 more ˅  │  │ change eigh 2 more ˅  │   │ change ten            █
╰───────────────────────╯  ╰───────────────────────╯   ╰───────────────────────╯
```

```text
Callouts (80x8, 0-based):
1. r6 c2-c22  Edge -- quiet, since content goes on below; the first row is not, since nothing is above it
2. r1 c29-c49  Edge -- quiet at the top too, once content is above it
3. r6 c40-c49  Chip -- counts down as the view moves; without a `noun` it is the count and `more`
4. r1-r6 c55-c79  At the end -- only the top edge is quiet, and the chip is gone
```

```text
── chars ──
╭─ At the start ────────╮  ╭─ In the middle ───────╮   ╭─ At the end ──────────╮
│ change one            █  │ change three          │   │ change five           │
│ change two            █  │ change four           █   │ change six            │
│ change three          █  │ change five           █   │ change seven          │
│ change four           │  │ change six            █   │ change eight          █
│ change five           │  │ change seven          │   │ change nine           █
│ change six  4 more ˅  │  │ change eigh 2 more ˅  │   │ change ten            █
╰───────────────────────╯  ╰───────────────────────╯   ╰───────────────────────╯
── style ──
RR.BBBBBBBBBBBB.RRRRRRRRR..RR.BBBBBBBBBBBBB.RRRRRRRR...RR.BBBBBBBBBB.RRRRRRRRRRR
R.......................A..R.SSSSSS.SSSSS..........R...R.SSSSSS.SSSS...........R
R.......................A..R.......................A...R.......................R
R.......................A..R.......................A...R.......................R
R.......................R..R.......................A...R.......................A
R.......................R..R.......................R...R.......................A
R.SSSSSS.SSS.SSSSSSSSSS.R..R.SSSSSS.SSSSSSSSSSSSSS.R...R.......................A
RRRRRRRRRRRRRRRRRRRRRRRRR..RRRRRRRRRRRRRRRRRRRRRRRRR...RRRRRRRRRRRRRRRRRRRRRRRRR
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, spinners, marks and the caps of the pill
S  fg=secondary -- times, captions, chips and content fading at an edge
B  bold -- the title
```

With `stick` the pill takes the chip's place, since both say what is below.

### A head that stays

The scroll has no prop for a row that stays. A head that must not move stands above the scroll, in the card or the column that holds both, and the scroll gets the rows that are left. [Table](table.md) does this itself. The mark then stands beside the rows that move and never beside the head, which is how a person can tell which is which.

```wireframe 40x8 id=head-40
╭─ Deploys ────────────────────────────╮
│ Service                       Result │
│ worker                            ok │
│ billing                       failed █
│ search                            ok │
│ cron                              ok │
│ booking-api                       ok │
╰──────────────────────────────────────╯
```

```text
Callouts (40x8, 0-based):
1. r1 c2-c37  Head -- a row of the card, above the scroll: it stays while the rows move
2. r2-r6 c2-c37  Scroll -- its rows alone move
3. r3 c39  Mark -- on the border beside the scroll's rows, never beside the head
```

```text
── chars ──
╭─ Deploys ────────────────────────────╮
│ Service                       Result │
│ worker                            ok │
│ billing                       failed █
│ search                            ok │
│ cron                              ok │
│ booking-api                       ok │
╰──────────────────────────────────────╯
── style ──
RR.BBBBBBB.RRRRRRRRRRRRRRRRRRRRRRRRRRRRR
R.HHHHHHH.......................HHHHHH.R
R...................................SS.R
R...............................eeeeee.A
R...................................SS.R
R...................................SS.R
R...................................SS.R
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, spinners, marks and the caps of the pill
S  fg=secondary -- times, captions, chips and content fading at an edge
H  fg=secondary bold -- keys and column captions
B  bold -- the title
e  fg=error -- errors
```

A head for each group inside the scroll that stays while its group passes, as in a contact list, is not part of the kind.

### The mark

The mark shows how much of the content is in sight and where. By default it takes the scroll's last column. On the border of a box or a card that the scroll fills to the right it takes no column: the border is its track. [ScrollIndicator](../primitives/scroll-indicator.md#parent-contract-and-absence-states) has the rule for which box carries it.

A program in Swift chooses one of eight styles for the mark; a page described over the wire always has `standard`.

```wireframe 80x13 id=presets-80
standard            thin                inner               outer
compile tui      █  compile tui      ┃  compile tui      ▌  compile tui      ▐
compile cli      █  compile cli      ┃  compile cli      ▌  compile cli      ▐
link binaries    █  link binaries    ┃  link binaries    ▌  link binaries    ▐
run tests        │  run tests        │  run tests        │  run tests        │
run lints        │  run lints        │  run lints        │  run lints        │

dashed              dotted              heavy               thumbOnly
compile tui      █  compile tui      █  compile tui      █  compile tui      █
compile cli      █  compile cli      █  compile cli      █  compile cli      █
link binaries    █  link binaries    █  link binaries    █  link binaries    █
run tests        ╎  run tests        ┊  run tests        ┃  run tests
run lints        ╎  run lints        ┊  run lints        ┃  run lints
```

```text
Callouts (80x13, 0-based):
1. r1-r5 c17  Mark -- `standard`, in the scroll's own last column: the thumb in `accent`, the track in `border`
2. r8-r12 c77  Mark -- `thumbOnly` keeps the column and draws no track in it
```

```text
── chars ──
standard            thin                inner               outer
compile tui      █  compile tui      ┃  compile tui      ▌  compile tui      ▐
compile cli      █  compile cli      ┃  compile cli      ▌  compile cli      ▐
link binaries    █  link binaries    ┃  link binaries    ▌  link binaries    ▐
run tests        │  run tests        │  run tests        │  run tests        │
run lints        │  run lints        │  run lints        │  run lints        │

dashed              dotted              heavy               thumbOnly
compile tui      █  compile tui      █  compile tui      █  compile tui      █
compile cli      █  compile cli      █  compile cli      █  compile cli      █
link binaries    █  link binaries    █  link binaries    █  link binaries    █
run tests        ╎  run tests        ┊  run tests        ┃  run tests
run lints        ╎  run lints        ┊  run lints        ┃  run lints
── style ──
SSSSSSSS............SSSS................SSSSS...............SSSSS
.................A...................A...................A...................A
.................A...................A...................A...................A
.................A...................A...................A...................A
.................R...................R...................R...................R
.................R...................R...................R...................R

SSSSSS..............SSSSSS..............SSSSS...............SSSSSSSSS
.................A...................A...................A...................A
.................A...................A...................A...................A
.................A...................A...................A...................A
.................R...................R...................R
.................R...................R...................R
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, spinners, marks and the caps of the pill
S  fg=secondary -- times, captions, chips and content fading at an edge
```

On a border the track is the border's own line, so the four styles that differ only in their track look like `standard` there.

```wireframe 80x15 id=presets-border-80
╭─ standard ──────╮ ╭─ thin ──────────╮ ╭─ inner ─────────╮ ╭─ outer ─────────╮
│ compile tui     █ │ compile tui     ┃ │ compile tui     ▌ │ compile tui     ▐
│ compile cli     █ │ compile cli     ┃ │ compile cli     ▌ │ compile cli     ▐
│ link binaries   █ │ link binaries   ┃ │ link binaries   ▌ │ link binaries   ▐
│ run tests       │ │ run tests       │ │ run tests       │ │ run tests       │
│ run lints       │ │ run lints       │ │ run lints       │ │ run lints       │
╰─────────────────╯ ╰─────────────────╯ ╰─────────────────╯ ╰─────────────────╯

╭─ dashed ────────╮ ╭─ dotted ────────╮ ╭─ heavy ─────────╮ ╭─ thumbOnly ─────╮
│ compile tui     █ │ compile tui     █ │ compile tui     █ │ compile tui     █
│ compile cli     █ │ compile cli     █ │ compile cli     █ │ compile cli     █
│ link binaries   █ │ link binaries   █ │ link binaries   █ │ link binaries   █
│ run tests       │ │ run tests       │ │ run tests       │ │ run tests       │
│ run lints       │ │ run lints       │ │ run lints       │ │ run lints       │
╰─────────────────╯ ╰─────────────────╯ ╰─────────────────╯ ╰─────────────────╯
```

```text
Callouts (80x15, 0-based):
1. r1-r3 c18  Mark -- the thumb in `accent` in place of the border's line, which is the track
2. r8-r14 c0-c78  dashed, dotted, heavy, thumbOnly -- the same `█` as `standard`: they differ only in their track
```

```text
── chars ──
╭─ standard ──────╮ ╭─ thin ──────────╮ ╭─ inner ─────────╮ ╭─ outer ─────────╮
│ compile tui     █ │ compile tui     ┃ │ compile tui     ▌ │ compile tui     ▐
│ compile cli     █ │ compile cli     ┃ │ compile cli     ▌ │ compile cli     ▐
│ link binaries   █ │ link binaries   ┃ │ link binaries   ▌ │ link binaries   ▐
│ run tests       │ │ run tests       │ │ run tests       │ │ run tests       │
│ run lints       │ │ run lints       │ │ run lints       │ │ run lints       │
╰─────────────────╯ ╰─────────────────╯ ╰─────────────────╯ ╰─────────────────╯

╭─ dashed ────────╮ ╭─ dotted ────────╮ ╭─ heavy ─────────╮ ╭─ thumbOnly ─────╮
│ compile tui     █ │ compile tui     █ │ compile tui     █ │ compile tui     █
│ compile cli     █ │ compile cli     █ │ compile cli     █ │ compile cli     █
│ link binaries   █ │ link binaries   █ │ link binaries   █ │ link binaries   █
│ run tests       │ │ run tests       │ │ run tests       │ │ run tests       │
│ run lints       │ │ run lints       │ │ run lints       │ │ run lints       │
╰─────────────────╯ ╰─────────────────╯ ╰─────────────────╯ ╰─────────────────╯
── style ──
RRSSSSSSSSSSRRRRRRR.RRSSSSSSRRRRRRRRRRR.RRSSSSSSSRRRRRRRRRR.RRSSSSSSSRRRRRRRRRR
R.................A.R.................A.R.................A.R.................A
R.................A.R.................A.R.................A.R.................A
R.................A.R.................A.R.................A.R.................A
R.................R.R.................R.R.................R.R.................R
R.................R.R.................R.R.................R.R.................R
RRRRRRRRRRRRRRRRRRR.RRRRRRRRRRRRRRRRRRR.RRRRRRRRRRRRRRRRRRR.RRRRRRRRRRRRRRRRRRR

RRSSSSSSSSRRRRRRRRR.RRSSSSSSSSRRRRRRRRR.RRSSSSSSSRRRRRRRRRR.RRSSSSSSSSSSSRRRRRR
R.................A.R.................A.R.................A.R.................A
R.................A.R.................A.R.................A.R.................A
R.................A.R.................A.R.................A.R.................A
R.................R.R.................R.R.................R.R.................R
R.................R.R.................R.R.................R.R.................R
RRRRRRRRRRRRRRRRRRR.RRRRRRRRRRRRRRRRRRR.RRRRRRRRRRRRRRRRRRR.RRRRRRRRRRRRRRRRRRR
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb, spinners, marks and the caps of the pill
S  fg=secondary -- times, captions, chips and content fading at an edge
```

### Focus within

A scroll is not a stop of Tab and never shows focus of its own. While a control inside it holds focus, the box or card around it shows focus-within, a light ring in `focus`, and the mark keeps its colours. A scroll with no box around it shows nothing: the control's own treatment is enough. Focus that moves to a control out of sight brings the control into sight by the fewest rows, and lets go of the end if that is up.

```wireframe 40x8 id=within-40
╭─ Deploy ─────────────────────────────╮
│ Replicas  3                          │
│ Owner    ▌platform              ▐    █
│ Notify    #deploys                   █
│ Timeout   30 s                       █
│ Log level info                       █
│ Notes                                █
╰──────────────────────────────────────╯
```

```text
Callouts (40x8, 0-based):
1. r0-r7 c0-c39  Ring -- the card around the scroll, light, in `focus`: a control inside holds focus
2. r2 c11-c34  Control -- an [Input](input.md) with focus
3. r2-r6 c39  Mark -- in `accent`, whatever holds focus
```

```text
── chars ──
╭─ Deploy ─────────────────────────────╮
│ Replicas  3                          │
│ Owner    ▌platform              ▐    █
│ Notify    #deploys                   █
│ Timeout   30 s                       █
│ Log level info                       █
│ Notes                                █
╰──────────────────────────────────────╯
── style ──
FF.ffffff.FFFFFFFFFFFFFFFFFFFFFFFFFFFFFF
F......................................F
F..........EppppppppssssssssssssssE....A
F......................................A
F......................................A
F......................................A
F......................................A
FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF
── legend ──
.  default
A  fg=accent -- the thumb, spinners, marks and the caps of the pill
E  fg=focus bg=surface bold -- the focused edge
F  fg=focus -- the ring of the box that holds focus
f  fg=focus bold -- its title
p  fg=primary bg=surface -- the value
s  bg=surface -- the well
```

### The kind in ASCII and without colour

The arrow is `v`, the pill's caps are `[` and `]`, and the mark is `#` on the border's `|`.

```wireframe 80x7 id=ascii-80
+- Release notes ---------------------+  +- Log -------------------------------+
| change two                          #  | 45 GET /v1/orders 200               |
| change three                        #  | 46 GET /v1/orders 200               #
| change four                         |  | 47 GET /v1/orders 200               |
| change five                         |  | 48 GET /v1/orders 200               |
| change six        3 more changes v  |  | 49 GET /v1/orders 20[v 3 new lines] |
+-------------------------------------+  +-------------------------------------+
```

Without colour the pill is reversed and the quiet edge is dim. Where a terminal has no dim either, the chip and the mark still say that there is more.

```wireframe 80x7 id=mono-80
╭─ Release notes ─────────────────────╮  ╭─ Log ───────────────────────────────╮
│ change two                          █  │ 45 GET /v1/orders 200               │
│ change three                        █  │ 46 GET /v1/orders 200               █
│ change four                         │  │ 47 GET /v1/orders 200               │
│ change five                         │  │ 48 GET /v1/orders 200               │
│ change six        3 more changes ˅  │  │ 49 GET /v1/orders 20▐˅ 3 new lines▌ │
╰─────────────────────────────────────╯  ╰─────────────────────────────────────╯
```

```text
── chars ──
╭─ Release notes ─────────────────────╮  ╭─ Log ───────────────────────────────╮
│ change two                          █  │ 45 GET /v1/orders 200               │
│ change three                        █  │ 46 GET /v1/orders 200               █
│ change four                         │  │ 47 GET /v1/orders 200               │
│ change five                         │  │ 48 GET /v1/orders 200               │
│ change six        3 more changes ˅  │  │ 49 GET /v1/orders 20▐˅ 3 new lines▌ │
╰─────────────────────────────────────╯  ╰─────────────────────────────────────╯
── style ──
dd.bbbbbbbbbbbbb.dddddddddddddddddddddd..dd.bbb.dddddddddddddddddddddddddddddddd
d.dddddd.ddd..........................b..d.....................................d
d.....................................b..d.....................................b
d.....................................d..d.....................................d
d.....................................d..d.....................................d
d.dddddd.ddd.......dddddddddddddddddd.d..d......................zzzzzzzzzzzzz..d
ddddddddddddddddddddddddddddddddddddddd..ddddddddddddddddddddddddddddddddddddddd
── legend ──
.  default
d  dim -- `secondary`, `border`: times, captions, rings and tracks
b  bold -- the title, keys, thumbs and marks
z  bold reverse -- the pill or raised button
```

### What moves the kind

The [key table](#key-table) and the [mouse table](#mouse-table) of the viewport hold. The kind adds these.

| Event                          | Region       | Precondition                      | Effect                                                   | Consumed |
| ------------------------------ | ------------ | --------------------------------- | -------------------------------------------------------- | -------- |
| End, or a move to the last row | Viewport     | `stick`, let go                   | Follows the end again; the pill goes                     | yes      |
| Up, Page Up, Home, wheel-up    | Viewport     | `stick`, following, content above | Moves, and lets go                                       | yes      |
| press                          | Pill         | the pill shows                    | Moves to the end and follows it. Focus stays where it is | yes      |
| press                          | Chip         | the chip shows                    | Moves down by the view's height less one row             | yes      |
| move                           | Pill or chip | it shows, and has words           | Underlines its count and words; sends nothing            | no       |
| wheel                          | Pill or chip | always                            | As over the row under it                                 | as there |

Under the pointer the count and the words of the pill or the chip are underlined, as a [button](button.md)'s label is. The arrow alone has no words, so it looks the same, as a button with only an icon does.

```wireframe 80x6 id=pointer-80
╭─ The pill ─────────────────────────╮   ╭─ The chip ─────────────────────────╮
│ GET /v1/orders 200 14ms            █   │ change one                         █
│ GET /v1/stock/118 200 3ms          │   │ change two                         │
│ POST /v1/orders 201 41ms           │   │ change three                       │
│ GET /healthz 200 1m▐˅ 3 new lines▌ │   │ change four              4 more ˅  │
╰────────────────────────────────────╯   ╰────────────────────────────────────╯
```

```text
Callouts (80x6, 0-based):
1. r4 c21-c35  Pill -- the pointer is on it: `3 new lines` is underlined, the arrow is not
2. r4 c67-c75  Chip -- the same
```

```text
── chars ──
╭─ The pill ─────────────────────────╮   ╭─ The chip ─────────────────────────╮
│ GET /v1/orders 200 14ms            █   │ change one                         █
│ GET /v1/stock/118 200 3ms          │   │ change two                         │
│ POST /v1/orders 201 41ms           │   │ change three                       │
│ GET /healthz 200 1m▐˅ 3 new lines▌ │   │ change four              4 more ˅  │
╰────────────────────────────────────╯   ╰────────────────────────────────────╯
── style ──
RR.BBBBBBBB.RRRRRRRRRRRRRRRRRRRRRRRRRR...RR.BBBBBBBB.RRRRRRRRRRRRRRRRRRRRRRRRRR
R....................................A...R....................................A
R....................................R...R....................................R
R....................................R...R....................................R
R....................APPpppppppppppA.R...R.SSSSSS.SSSS.............SccccccSSS.R
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR...RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
── legend ──
.  default
R  fg=border -- rings, dividers and tracks
A  fg=accent -- the thumb and the caps of the pill
S  fg=secondary -- the row at a fading edge and the chip
B  bold -- the title
P  fg=contrast bg=accent bold -- the label of a raised button or pill
p  fg=contrast bg=accent bold underline -- the words of the pill under the pointer
c  fg=secondary underline -- the words of the chip under the pointer
```

The pill and the chip are not stops of Tab: End and Page Down do the same, and a stop that comes and goes as lines arrive would move the Tab order under the person.

On a touch terminal a drag arrives as wheel events, one row each. The pill and the chip are one row high and at least three columns wide.

### What a described scroll sends

No event comes out of it. The terminal itself looks after where it stands, whether it follows the end, and what the counts say, so it scrolls even on a page with events turned off. To move it from the program, address the `scroll` operation to its id, or to the id of anything it contains, with one of `page-up`, `page-down`, `line-up`, `line-down`, `start` and `end`. `end` follows the end again. The operation is designed and not built. A new value of `pinned` does the same, or lets go. In Swift, `.followsEnd()` sends `stick`, and `.followsEnd(_:)` sends `pinned` with it, from a binding that the view writes as it lets go and follows again. Swift has a binding for the offset too; [the viewport](#the-viewport) says which writes of the offset move a view with `stick`.

### What the kind remembers

| State         | Owner                       | Type                | Reset or clamp rule                                                                                                                                                                                                                                                                                    |
| ------------- | --------------------------- | ------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Following     | the node; Swift may bind it | Bool                | Starts as `pinned`. Off on a move up, on at the last row. A changed `pinned` wins. Always on when all fits                                                                                                                                                                                             |
| Held child    | the node                    | a child and its row | Set when let go: the first child in sight and how many of its rows are above the edge. If it is removed, the next child takes its place at the edge. Kept while too few rows are below it to draw it there, until new rows below would move what is in sight: then the child drawn at the edge is held |
| Furthest seen | the node                    | a child             | The last child that was in sight. Moves down only; moves to the last child when following                                                                                                                                                                                                              |
| New below     | derived                     | Int                 | The children after the furthest one seen                                                                                                                                                                                                                                                               |
| More below    | derived                     | Int                 | The children whose first row is below the edge                                                                                                                                                                                                                                                         |

The children need stable identities for this: a log that drops its oldest lines changes every index. A program that gives none gets positions, and dropping lines then moves the view. A child is known by its element in the list and its place among the views that element gives, so a line that turns into another view, as a job does when it ends, is still the same line.

### Kind sizing

The scroll takes the width it is offered. Its height is what its parent gives it, or under a `max` the smallest of its content, its `max` and what its parent gives it; a scroll of columns alone is as tall as its content and its mark, up to what it is given. A parent that shares out a height gives it a share like any other child. In a `VStack` short of rows it gives up rows and scrolls, also inside a box or a card, and shares the shortage with the other views that can give rows, such as a text of several lines: [VStack](col.md#layout) says how, and how a short scroll keeps its rows beside a long one. Without any bound it is as tall as its content and never scrolls.

| Width of the view  | What the pill says | What the chip says |
| ------------------ | ------------------ | ------------------ |
| 20 columns or more | `˅ 3 new lines`    | `3 more lines ˅`   |
| 12 to 19           | `˅ 3 new`          | `3 more ˅`         |
| 6 to 11            | `˅`                | `˅`                |
| under 6            | no pill            | no chip            |

A count and a noun that would leave fewer than five columns of the row give up the noun. A view of one row draws the arrow alone. A count over 999 reads `999+`.

Beside a ring the blank cell beside the pill comes out of these widths, so the pill needs one column more for each: the arrow alone from 7, the count from 13, the noun from 21. The chip ends in a blank of its own and keeps the widths above.

### Kind colour

| Part                                 | Role                                             |
| ------------------------------------ | ------------------------------------------------ |
| Children                             | their own                                        |
| Row at a fading edge, the chip       | `secondary`; the chip's count and words the same |
| Pill or chip under the pointer       | the same, its count and words underlined         |
| Pill                                 | `solid(accent)`                                  |
| Thumb, track                         | `accent`, `border`                               |
| Ring of the box around, focus within | `focus`, light                                   |

### What a screen reader hears

A scroll with `stick` is a log: children that arrive are announced politely, one after another, and only while it is following. The pill is a button named for what it does, "3 new lines, go to newest"; with the arrow alone, "Go to newest". The chip is a button, "4 more changes, page down". The mark is decoration and is not read. The scroll itself reports how far down it is, in percent.

## The viewport

`ScrollView` exposes a translated, clipped window onto its content in `.vertical`, `.horizontal`, or both axes. The app owns content and any supplied `TerminalPosition` offset binding. It is deliberately a cell viewport, not a physics simulation: every accepted keyboard input changes an integer offset immediately, and it offers neither zoom nor smooth animation.

Several views in a `ScrollView` stand one under the other, flush leading with no space between them, on whichever axes it scrolls, and together they are the child the rest of this section speaks of. A `Divider` or a `Spacer` among them follows that column. A program that wants them another way gives the view one that arranges them, such as an `HStack`. A `Spacer` with a minimum length takes those rows in a scroll view, as it does in a stack.

A vertical viewport hands its child a finite width, so content wraps to fit and scrolls by rows; the [cross-axis proposal](#cross-axis-proposal) and [rows and variable-height content](#rows-and-variable-height-content) are the contract List, Picker menus, and Form build on.

The initializer and the indicator modifier:

```swift
public init(
    _ axes: Axis.Set = .vertical,
    offset: Binding<TerminalPosition>? = nil,
    @ViewBuilder content: () -> Content
)

extension View {
    func scrollIndicators(_ visibility: ScrollIndicatorVisibility) -> some View
}

struct ScrollIndicatorVisibility: Equatable, Hashable, Sendable {
    static let automatic: ScrollIndicatorVisibility
    static let hidden: ScrollIndicatorVisibility
}
```

`automatic` is the default: the nearest scroll view draws an indicator on each axis its content overflows. `hidden` draws none and gives the content the whole frame.

A `ScrollView` takes no focus: Tab passes the view itself by, though it reaches the views in it, and it has no focus appearance of its own. Its keys are the [key table](#key-table) below, offered while it holds the focused view, and wherever focus is once nothing nearer the focus uses the key, so there is nothing to register or compose to make it scroll.

The offset binding is both the app's programmatic-scroll input and the recipient of keyboard and wheel scroll changes. Without a binding the viewport's node keeps the offset, starting at the origin, and keeps it while the app's body is evaluated again (key D4); with one, the binding is its one owner. Either way the node holds the port of the last layout (the offset drawn, the content size, and the viewport size), which tools read as the `scroll`, `content`, and `viewport` state keys in rows, the same three suffixed `Columns` when the viewport scrolls columns, and `wheeled`. The scroll view's keys are the library's fallback and come after every key the program declares: a program that wants Page Down for itself declares it with `keyBinding`, which wins, is listed in the key legend, and hands the key back to the scroll view while it is disabled. A program that handles keys only in `Application.apply` is invisible to the graph, so an overflowing scroll view takes them first; declare those keys with `keyBinding`. A scroll view whose offset binding refuses every write still declares its keys, and a key that moves nothing goes on. Its effective enabled state gates all of this, so a disabled viewport does not consume scroll keys. Disabled-axis components render and behave as zero. A binding value outside the newly measured range is effectively clamped for layout and rendering, but passive reconciliation does not write a corrective value into app state; the next user scroll begins from that effective value.

A view with `stick` never writes the binding as rows come and go, so the row it draws may not be the one the binding holds. Writing the offset the binding already holds changes nothing, so it moves nothing: a view that follows its end over a binding that still holds row 0 does not go to its first row when the program writes 0. A program moves such a view in one of these ways:

- It writes an offset the binding does not hold, counted in the content the view has at that update. The last row follows the end again, and any other row lets go.
- It gives `pinned`, the binding of `followsEnd(_:)`, a new value, which follows the end, or lets go where the view stands.
- It moves focus to a view in the content that is out of sight, which brings that view into sight.
- On a described page, it sends the `scroll` operation, which moves the view from where it stands and does not depend on an offset asked for before. The operation is not built.

> Drag scrolling is not planned: indicators are output-only (key F2).

## Prior art

- Ratatui scrollbar: `https://github.com/ratatui/ratatui/blob/main/ratatui-widgets/src/scrollbar.rs` -- copy its distinct vertical/horizontal orientations and thumb geometry derived from content length, viewport length, and position. Reject its separately constructed, caller-owned `ScrollbarState` and endpoint arrows. Tessera derives indicator state from the viewport and reads glyphs from the catalog. Tessera's look is one curated `ScrollIndicatorStyle` preset, fixing each thumb and track pair, which reverses the earlier rejection of configurable styles (owner decision, omp2 review, 2026-10; presets owner decision, 2026-10-10; see [ScrollIndicator](../primitives/scroll-indicator.md#decisions)).
- Ratatui paragraph: `https://github.com/ratatui/ratatui/blob/main/ratatui-widgets/src/paragraph.rs` -- copy the two-dimensional offset concept and the discipline of rendering only into the intersected area (its `scroll((y, x))` is intentionally reversed from Tessera's `TerminalPosition(x:y:)`). Reject paragraph-specific post-wrap scrolling: the child wraps itself against the cross-axis width ScrollView proposes, and ScrollView then translates the laid-out rows before clipping; it never reflows or reinterprets the child.
- Ratatui list state: `https://github.com/ratatui/ratatui/blob/main/ratatui-widgets/src/list/state.rs` -- copy the visible-offset invariant and saturating boundary behavior. Reject coupling offset to a selected row and the hand-managed state object; ScrollView has neither a selection nor business state.
- Apple [SwiftUI `ScrollView`](https://developer.apple.com/documentation/swiftui/scrollview) (verified 2026-07-12) -- copy `Axis.Set` vocabulary, horizontal/vertical/both coverage, programmatic-position intent, and the explicit absence of zoom. Reject temporary, gesture-timed indicators and `ScrollViewReader`: terminal indicators remain stable while overflow exists, and the optional position binding is the single programmatic mechanism.
- omp2 `Scroll`, ScrollView's counterpart in the [translation key](../translation-key.md#coverage) ([scroll.rs](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/scroll.rs#L19)) -- a vertical scrolling stack that keeps its offset in its own state ([state](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/scroll.rs#L12-L16)); Tessera takes position from an optional `Binding<TerminalPosition>` and keeps it in the viewport's node when none is given (key D4). Copy its one-row arrow and wheel steps, paging by the viewport height, Home and End ([keys](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/scroll.rs#L200-L219), [wheel](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/scroll.rs#L257-L271)), and its boundary pass-through, which becomes innermost-first bubbling (key F7). Its `chase` of a focused descendant ([chase](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/scroll.rs#L55-L68)) is reveal on focus change (key D4). Its nested paint into a scratch frame ([paint](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/scroll.rs#L133-L166)) is a translated, clipped `RenderRegion` with no copy (key H2), and its scrollbar is [ScrollIndicator](../primitives/scroll-indicator.md)'s `standard` preset (key K8). Reject its click and drag on the bar (key F2), its swallowing of horizontal wheels on a vertical viewport (an unlisted event bubbles), and its always-focusable slot: focus comes from `.focusable` or `focusable(whileScrollable:)` (key E1). Its Ctrl-u and Ctrl-d half pages have no key-table row.

## Anatomy

Natural fixture: both axes overflow. The proposed frame is `52x12`. The child is a build log of 24 preformatted source lines, each 64 cells wide; a two-axis ScrollView proposes `nil` on both axes, so the lines keep their source breaks and the content's ideal extent is `64x24`. Effective offset is `(12, 8)`, so the viewport shows content rows 8-18 and columns 12-62. The content viewport is `51x11`: the vertical and horizontal indicator edges reserve one cell each. Its vertical thumb is five cells (`max(1, floor(11 * 11 / 24))`) at r3-r7. The horizontal thumb is forty cells (`max(1, floor(51 * 51 / 64))`) beginning at c10. The component has no border, title, or padding of its own.

```wireframe 52x12 id=axes-52
pile  TesseraShowcase        ok     0.69s  cache hi│
k     tessera-showcase       ok     0.21s  cache hi│
t     TesseraCoreTests       ok     4.12s  cache hi│
t     TesseraLayoutTests     ok     5.63s  cache hi█
t     TesseraWidgetsTests    ok     9.40s  cache hi█
t     TesseraSnapshotTests   ok     2.97s  cache hi█
t     swift-format           ok     8.20s  cache hi█
t     check-wireframes       ok     7.84s  cache hi█
s     Tessera.docc           ok     0.61s  cache hi│
s     catalog index          ok     2.28s  cache hi│
ch    layout passes          ok     5.33s  cache hi│
──────────🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋─
```

```text
Callouts (52x12, 0-based):
0. r0-r10 c0-c50  Viewport content -- child `View` rendered through a translated, clipped
                   `RenderRegion`; this is the primary wheel and click region
1. r0-r10 c51     Vertical scroll indicator -- `█` thumb (`accent`) on a `│` track
                   (`border`); five-cell thumb at r3-r7, present only for vertical overflow
2. r11 c0-c50     Horizontal scroll indicator -- `🬋` thumb (`accent`) on a `─` track
                   (`border`); forty-cell thumb at c10-c49, present only for horizontal
                   overflow
3. r11 c51        Indicator corner -- reserved intersection of the two indicator edges; no
                   content and no independent action
```

Indicators have no endpoint arrows. If only one axis overflows, only its one-cell edge is reserved; if neither overflows, the child receives the whole assigned rectangle. A visible vertical indicator narrows the width proposed to a vertical-only child by its one column (see [cross-axis proposal](#cross-axis-proposal)). A fixed cross-axis proposal owns that reservation inside its assigned extent. When the cross axis is unspecified, `ScrollView` includes the one-cell edge in its natural size so an indicator never replaces the content's final row or column. For each overflowing axis, with track length `T`, viewport extent `V`, content extent `C`, and effective offset `O`, the thumb has `max(1, floor(T * V / C))` cells and starts at `floor(O * (T - thumb) / max(1, C - V))`. The last formula puts the thumb exactly at the trailing/bottom end when the position is maximum. An indicator is visible only when its enabled axis overflows and the stabilized reservation leaves a content viewport at least `1x1`; otherwise that edge is omitted.

## Cross-axis proposal

ScrollView proposes `nil` on each scrolling axis and its own finite viewport extent on the other (owner decision, 2026-10-18):

- **Vertical only:** the child is proposed the content viewport's width and a `nil` height. Content therefore wraps to the viewport (README rule 1) and gets every row it needs (rule 2); Text draws no truncation mark inside a vertical ScrollView unless the app sets a `lineLimit`.
- **Horizontal only, or both axes:** the child is proposed a `nil` width, so nothing wraps and source lines stay rows. A horizontal-only child receives the viewport height as its row budget.
- **Nil width proposal to the ScrollView itself:** the child is proposed a `nil` width as well and reports its unwrapped ideal; a vertical indicator then adds its column to the natural size.

Width and overflow depend on each other, so the order is fixed: measure the child at the full assigned width; if it overflows vertically, reserve the indicator column and measure again at one column less. Wrapping at a narrower width never yields fewer rows, so the overflow stands; for any child, a reserved edge stays reserved for the rest of that layout pass. The mobile and degraded fixtures wrap at 39 columns for this reason.

## Rows and variable-height content

List, Picker menus, and Form build on this contract whether they embed a ScrollView or keep their own scroll offset (owner decision, 2026-10-18):

- **Unit:** the vertical offset, the indicator, and paging are measured in terminal rows, never in items. Offset `O` counts the content rows above the viewport; content extent `C` is the sum of every item's measured height; viewport extent `V` is the visible rows.
- **Item heights vary.** Each item is measured at the content width with a `nil` height, so a wrapping item reports every row it needs. A width change re-measures every item.
- **A partially visible item draws its visible rows.** An item cut by the top or bottom edge draws the rows that fall inside the viewport. It is not hidden, not snapped to an item boundary, and gets no truncation mark; the indicator is the overflow cue.
- **Paging** moves the offset by `V` rows, whatever item boundaries it crosses, clamped to `0...C - V`.
- **Paging with a selection** (owner decision, 2026-10-23): in a collection that carries a selection or cursor (List, Table, Outline, the Picker and MultiPicker menus, the Form cursor), a page key moves the offset by a page first and the selection by the same number of rows, so the selection keeps its screen row. Near the end the offset stops at its maximum and the selection moves the rest of the way, landing on the last row. PgUp mirrors this at the top. A selection moves to the item that contains the target row, the row `V` rows below or above its first row. Without a selection binding the collection pages its offset by `V` rows exactly as ScrollView does. This replaces "move the selection one viewport, then reveal minimally", which scrolled one row on the first press and disagreed with the paging rule above.
- **Reveal:** to bring an item into view after a move that carries no offset of its own (an arrow key, a Home or End key, a programmatic selection), a collection changes the offset by the fewest rows that show every row of the item; an item taller than the viewport aligns its first row with the viewport's top. A page key pages first, then applies reveal only when the item containing the target row is cut by an edge.
- **Selection** belongs to the collection and covers every row of the selected item; a partially visible selected item paints its visible rows. ScrollView itself has no selection.
- **Resize:** ScrollView only clamps the offset after a width change re-wraps the items; a collection with a selection then applies reveal to it, unless the wheel moved the rows last and left the selection out of view: a resize never hides the selection, and never brings back one the reader scrolled away.

A vertical ScrollView at `40x6` holds release notes of 3, 1, 3, and 2 rows separated by one-row Dividers, so `C = 12`. Offset is 2 rows: the first note shows only its last row and the third note only its first two. The thumb is `max(1, floor(6 * 6 / 12)) = 3` cells starting at `floor(2 * (6 - 3) / (12 - 6)) = 1`.

```wireframe 40x6 id=rows-40
instead of being cut off.              │
───────────────────────────────────────█
ScrollView offsets are counted in rows.█
───────────────────────────────────────█
Lists and picker menus draw rows of    │
different heights, and a partially     │
```

```text
Callouts (40x6, 0-based):
0. r0 c0-c38     Partial item, top -- third row of a three-row note (content row 2); its
                 first two rows sit above the viewport; content, wraps
1. r1, r3 c0-c38 Item separators -- Divider, one row each
2. r2 c0-c38     Whole item -- one-row note (content row 4)
3. r4-r5 c0-c38  Partial item, bottom -- first two rows of a three-row note (content rows
                 6-7); its third row is below the viewport, no mark
4. r0-r5 c39     Vertical scroll indicator -- three-cell thumb at r1-r3, counted in rows
```

## Indicator styles

The default look is omp2's vertical one: an accent `█` thumb on a `border` `│` track. For horizontal scrolling the thumb is `🬋`, a centred one-third bar on a `─` track, which is thicker than omp2's `━` (owner decision, 2026-10-11). The look is one curated `ScrollIndicatorStyle` preset, set with `.scrollIndicatorStyle(_ style: ScrollIndicatorStyle)`; each preset fixes its thumb and track together for both axes, so a mismatched pair cannot be written. Placement inside a box's border is a separate opt-in modifier. The preset list (confirmed, owner decision, 2026-10-11) and its glyphs for both axes are in [ScrollIndicator](../primitives/scroll-indicator.md#variants). All of them ship in 1.0 (owner decision, 2026-10-10).

### Standard

Six rows show the default `standard` preset: the thumb is three cells at r1-r3 and the track is `border`.

```wireframe 40x6 id=standard-40
step 04 compile tui                    │
step 05 compile cli                    █
step 06 link binaries                  █
step 07 run unit tests                 █
step 08 run doc tests                  │
step 09 run lints                      │
```

```text
Callouts (40x6, 0-based):
0. r0-r5 c0-c38  Viewport content -- child rows translated and clipped; the same region as
                 Anatomy callout 0
1. r0, r4-r5 c39 Vertical track -- `border` `│` (the `standard` track)
2. r1-r3 c39     Vertical thumb -- `accent` `█` (the `standard` thumb), three cells
```

```text
── chars ──
step 04 compile tui                    │
step 05 compile cli                    █
step 06 link binaries                  █
step 07 run unit tests                 █
step 08 run doc tests                  │
step 09 run lints                      │
── style ──
.......................................A
.......................................B
.......................................B
.......................................B
.......................................A
.......................................A
── legend ──
.  default
A  fg=border
B  fg=accent
```

### Placement in a box border

When a ScrollView fills a bordered Box, the thumb replaces part of the box's right border instead of taking a column of its own, as lazygit does. The border line is the track, so the preset's track glyph does not paint and no cell is reserved; Box paints the thumb on its ring, which lies outside the ScrollView's region ([ScrollIndicator](../primitives/scroll-indicator.md#parent-contract-and-absence-states)). The placement applies only when the ScrollView's nearest ancestor is a bordered Box and the ScrollView's right side is the right side of the box's content; otherwise the view takes a column of its own, so a list beside a detail pane, or the left of two lists side by side, keeps its own column. Owner decision, omp2 review, 2026-10. Each box names its preset in its title and shows the thumb in the top band at rows 2-4 and in the bottom band at rows 10-12. The `border()` modifier is not such a Box, and it keeps one above it from hosting the thumb, so a scroll view inside it keeps its column.

```wireframe 40x16 id=ring-40
┌─ standard ───────┐┌─ thin ───────────┐
│ 04 compile tui   ││ 04 compile tui   │
│ 05 compile cli   █│ 05 compile cli   ┃
│ 06 link binaries █│ 06 link binaries ┃
│ 07 run unit test █│ 07 run unit test ┃
│ 08 run doc tests ││ 08 run doc tests │
│ 09 run lints     ││ 09 run lints     │
└──────────────────┘└──────────────────┘
┌─ outer ──────────┐┌─ inner ──────────┐
│ 04 compile tui   ││ 04 compile tui   │
│ 05 compile cli   ▐│ 05 compile cli   ▌
│ 06 link binaries ▐│ 06 link binaries ▌
│ 07 run unit test ▐│ 07 run unit test ▌
│ 08 run doc tests ││ 08 run doc tests │
│ 09 run lints     ││ 09 run lints     │
└──────────────────┘└──────────────────┘
```

```text
Callouts (40x16, 0-based):
0. r0-r7 c0-c19    Bordered Box `standard` -- title in the top border, styled `secondary` bold
                   by the app over Box's bold `primary`; the ScrollView fills the interior
                   inside Box's padding columns, r1-r6 c2-c17
1. r0-r7 c20-c39   Bordered Box `thin` -- same placement
2. r8-r15 c0-c19   Bordered Box `outer` -- same placement
3. r8-r15 c20-c39  Bordered Box `inner` -- same placement
4. r2-r4 c19       Thumb `accent` `█` replacing part of the right border; the `border` role
                   keeps the rest of the column
5. r2-r4 c39       Thumb `accent` `┃` (`thin`)
6. r10-r12 c19     Thumb `accent` `▐` (`outer`)
7. r10-r12 c39    Thumb `accent` `▌` (`inner`)
```

```text
── chars ──
┌─ standard ───────┐┌─ thin ───────────┐
│ 04 compile tui   ││ 04 compile tui   │
│ 05 compile cli   █│ 05 compile cli   ┃
│ 06 link binaries █│ 06 link binaries ┃
│ 07 run unit test █│ 07 run unit test ┃
│ 08 run doc tests ││ 08 run doc tests │
│ 09 run lints     ││ 09 run lints     │
└──────────────────┘└──────────────────┘
┌─ outer ──────────┐┌─ inner ──────────┐
│ 04 compile tui   ││ 04 compile tui   │
│ 05 compile cli   ▐│ 05 compile cli   ▌
│ 06 link binaries ▐│ 06 link binaries ▌
│ 07 run unit test ▐│ 07 run unit test ▌
│ 08 run doc tests ││ 08 run doc tests │
│ 09 run lints     ││ 09 run lints     │
└──────────────────┘└──────────────────┘
── style ──
RRHHHHHHHHHRRRRRRRRRRRHHHHHHRRRRRRRRRRRR
R..................RR..................R
R..................BR..................B
R..................BR..................B
R..................BR..................B
R..................RR..................R
R..................RR..................R
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
RRHHHHHHHRRRRRRRRRRRRRHHHHHHHRRRRRRRRRRR
R..................RR..................R
R..................BR..................B
R..................BR..................B
R..................BR..................B
R..................RR..................R
R..................RR..................R
RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
── legend ──
.  default
B  fg=accent
H  fg=secondary bold
R  fg=border
```

## States

### Mobile

Mobile is the required `40x16` fixture. It is vertical-only; the child is one Text: a title, a blank row, the quote, a blank row, and the attribution. Measured at 40 columns it needs 19 rows, so the indicator column is reserved and the child is measured again at 39 columns, still 19 rows: content `39x19`. The effective offset is the maximum, `(0, 3)`, so `T = 16`, `V = 16`, `C = 19`, `O = 3`. Its proportional thumb is `max(1, floor(16 * 16 / 19)) = 13` cells; at the maximum offset it starts at `floor(3 * (16 - 13) / (19 - 16)) = 3`, occupying r3-r15. The quote is partially visible: its first row sits above the viewport. The width remains useful for prose because ScrollView does not add a border or inset.

```wireframe 40x16 id=mobile-40
The rebels. The troublemakers. The     │
round pegs in the square holes. The    │
ones who see things differently.       │
They're not fond of rules. And they    █
have no respect for the status quo. You█
can quote them, disagree with them,    █
glorify or vilify them. About the only █
thing you can't do is ignore them.     █
Because they change things. They push  █
the human race forward. And while some █
may see them as the crazy ones, we see █
genius. Because the people who are     █
crazy enough to think they can change  █
the world, are the ones who do.        █
                                       █
— Apple, 1997                          █
```

```text
Callouts (40x16, 0-based):
0. r0-r15 c0-c38  Viewport content -- content rows 3-18 of the child wrapped at 39 columns;
                   the same region as Anatomy callout 0; content, wraps
1. r0-r15 c39     Vertical scroll indicator -- mobile trailing edge; `accent` `█` thumb,
                   thirteen cells at r3-r15, on a `border` `│` track
```

### Declared minimum

`12x4` is the declared floor. At the floor, useful content remains eleven cells wide after the trailing indicator; the widget still clips and scrolls. ScrollView has no title, padding, or status text of its own, so its floor is a viewport floor rather than a content-derived one: the child's words follow the child's own rules. The quote needs 50 rows at 12 columns, so the indicator is reserved and the quote is measured again at 11 columns: content `11x57`, offset 0. The short thumb, `max(1, floor(4 * 4 / 57)) = 1` cell, intentionally stays visible rather than disappearing.

```wireframe 12x4 id=minimum-12
Here's to  █
the crazy  │
ones. The  │
misfits.   │
```

```text
Callouts (12x4, 0-based):
0. r0-r3 c0-c10  Viewport content -- the quote wrapped at 11 columns, first four rows
1. r0-r3 c11     Vertical scroll indicator -- one-cell minimum `accent` `█` thumb at r0
```

Below `12x4`, ScrollView takes the assigned non-negative rectangle and continues clipping. Each indicator is omitted whenever its overflowing-axis reservation would leave the content viewport narrower or shorter than one cell; visible indicator reservations therefore always leave at least one content cell on both axes. It never creates a negative proposal or a layout failure.

### Horizontal only

Horizontal scrolling reserves only a bottom edge. The fixture is `52x6`; the child is five preformatted source lines (the quote set at 80 columns), and a horizontal ScrollView proposes it a `nil` width, so the lines keep their breaks and content is `80x5`. Effective offset is `(18, 0)`; vertical movement is disabled and always remains zero. The fence shows columns 18-69 of the 80-wide content, so lines enter and exit mid-word -- that is the translation, not a typo.

```wireframe 52x6 id=columns-52
y ones. The misfits. The rebels. The troublemakers.
 holes. The ones who see things differently. They're
 have no respect for the status quo. You can quote t
, glorify or vilify them. About the only thing you c
se they change things. They push the human race forw
────────────🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋───────
```

```text
Callouts (52x6, 0-based):
0. r0-r4 c0-c51  Viewport content -- horizontally translated child cells
1. r5 c0-c51     Horizontal scroll indicator -- bottom edge; `accent` thumb on a `border`
                  track; thirty-three-cell thumb at c12-c44 (`max(1, floor(52 * 52 / 80))`
                  cells starting at `floor(18 * (52 - 33) / (80 - 52))`)
```

### No overflow and empty child

With an assigned `52x5` rectangle and `24x2` child, neither indicator appears and the child is not translated. `ScrollView` does not invent an empty view: this fixture's message is app-provided content. An `EmptyView` child renders blank cells under the same rule.

```wireframe 52x5 id=fits-52
Nothing to scroll




```

```text
Callouts (52x5, 0-based):
0. r0-r4 c0-c51  Viewport content -- un-translated child; no indicator region exists because
                  neither axis overflows
```

Loading and error are likewise child/app states, not ScrollView state: a loading child can render its static loading message and an error child its recovery message. Either receives normal measurement, translation, and clipping; indicators appear only if that child actually overflows. This keeps the container controlled rather than making it own business status.

### Degraded

This `40x6` vertical-overflow fixture uses the canonical ASCII glyph replacements and no color. Geometry and input routing match the full-capability state. The child is the quote alone: 15 rows at 40 columns overflow six, so it is measured again at 39 columns (still 15 rows). At offset 0 the thumb is `max(1, floor(6 * 6 / 15)) = 2` cells at r0-r1.

```wireframe 40x6 id=degraded-40
Here's to the crazy ones. The misfits. #
The rebels. The troublemakers. The     #
round pegs in the square holes. The    |
ones who see things differently.       |
They're not fond of rules. And they    |
have no respect for the status quo. You|
```

```text
Callouts (40x6, 0-based):
0. r0-r5 c0-c38  Viewport content -- the quote wrapped at 39 columns, rows 0-5
1. r0-r5 c39     Vertical scroll indicator -- `scrollIndicator.ascii`: `|` track, `#` thumb at
                  r0-r1
```

## State model

| State                           | Owner       | Type                          | Reset or clamp rule                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                 |
| ------------------------------- | ----------- | ----------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| axes                            | derived     | `Axis.Set`                    | Re-derived from the immutable initializer on every reconciliation; disabled components of every offset are zero.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| controlled offset               | Binding     | `Binding<TerminalPosition>?`  | Exists only when supplied; app mutations are read on every layout, then effective offset clamps to the current bounds without passively rewriting the binding. Without one, the node keeps the offset, which survives the app's body being evaluated again.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| effective offset                | derived     | `TerminalPosition`            | Uses the supplied binding when present, otherwise the node's offset (key D4). It zeroes disabled axes and clamps to `0...maximum` on every layout before rendering or event handling; the node holds it as the port of the last layout.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                             |
| content extent                  | derived     | `TerminalSize`                | Re-measured each layout; scrollable axes are proposed `nil`, and a non-scrollable axis is proposed the content viewport's extent after indicator reservation, so vertical-only content wraps to the viewport width.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                 |
| viewport extent                 | derived     | `TerminalSize`                | Recomputed after reserving only visible indicator edges; never negative and, whenever an edge is reserved, remains at least `1x1`.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| maximum offset                  | derived     | `TerminalPosition`            | Recomputed as `max(0, content extent - viewport extent)` per enabled axis after resize, content, axes, or binding changes.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          |
| reported geometry               | reader node | `ScrollPort?`                 | The content extent, container extent (the viewport without the indicator's cells), effective offset, and maximum offset last given to the view that reads them with `onScrollGeometryChange(for:of:action:)`, held on that view's node; `nil` before the first. The reader's scroll view is the first in document order that no other scroll view inside the reader holds: a reader that holds no scroll view is given nothing, of two side by side it reads the first, and of nested scroll views the outer. After a layout that leaves the geometry different, the graph makes the reader's value of the old geometry (of zero sizes and offsets at the first layout) and of the new, and runs the action with both only when they differ. So the action first runs when the value of the first geometry differs from the value of an empty one, and an app starts its state from the value of an empty geometry; the case to watch is a value that holds for an empty geometry, such as `maximumOffset.row == 0` (everything fits), which runs no action at a first layout whose content fits. A program can make a geometry of its own, whose maximum offset is the content extent less the container extent and never negative, to check its transform. Only when an action ran does it evaluate the app's body again and lay out again before drawing, so the app's answer shows in the same frame; it lays out at most three times before drawing, and a geometry the last of those leaves is given when something next lays the view out, counted meanwhile in the graph statistics as unreported scroll geometries. A reader that leaves the hierarchy forgets it. A graph that routes no input reports none: the described surface owns the offset there. |
| vertical indicator visibility   | derived     | `Bool`                        | True exactly when axes contains vertical, content height exceeds the stabilized viewport height, and the trailing-edge reservation leaves the stabilized content viewport at least `1x1`; otherwise no trailing edge is reserved.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| horizontal indicator visibility | derived     | `Bool`                        | True exactly when axes contains horizontal, content width exceeds the stabilized viewport width, and the bottom-edge reservation leaves the stabilized content viewport at least `1x1`; otherwise no bottom edge is reserved.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| indicator placement             | Environment | `ScrollIndicatorPlacement`    | Read on every layout from `scrollIndicatorPlacement`; `.border` under a nearest Box reserves no indicator edge, and Box paints the thumb on its ring ([ScrollIndicator](../primitives/scroll-indicator.md#parent-contract-and-absence-states)); otherwise `.reserved`. Where none is set, a `ScrollView` takes `.border`.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |
| scroll view styles              | Environment | semantic `Style` roles        | Resolve `primary`, `border` (tracks), and `accent` (thumbs) each render ([scroll indicators](../tokens.md#scroll-indicators)); never retain style in widget state.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| holds focus                     | derived     | `Bool`                        | Whether the viewport holds the focused view; its keys then come before those of a viewport elsewhere.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| motion model                    | derived     | immediate integer translation | Every accepted input writes a whole-cell offset synchronously; there is no zoom factor, fractional position, animation, or momentum state.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          |

The potentially circular indicator calculation resolves deterministically: first measure content with `nil` on enabled axes and the full assigned extent on a non-scrolling axis; start with the full assigned rectangle; reserve an axis edge only when its enabled axis overflows and that reservation leaves the candidate content viewport at least `1x1`; when a reservation narrows the non-scrolling axis, measure the content again at the narrowed extent; re-evaluate the other axis after that reservation until visibility is stable (at most one additional reservation per axis, and a reserved edge is never withdrawn within the pass); then compute viewport, maxima, offset, and thumbs.

## Key table

These keys are the program's keys of a ScrollView whose content overflows an axis it scrolls, offered after the keys of the focused view, of the views that hold it, and of every kind and button, so a list inside a scroll view takes its own arrows first. `h`, `j`, `k`, `l`, `g` and `G` do what Left, Down, Up, Right, Home and End do, in the same place in that order: a letter typed in a field inside the view, or one that picks a row of an open menu, is that view's. They come after every key the program declares with `keyBinding`, which wins them, and after the arrows of a focus group. The ScrollViews that hold the focused view are offered them first, the innermost first. A key that none of them declares goes to the first ScrollView in sight that declares it, in the order the walk finishes the views (innermost first), and then to the ScrollViews that hold that one; it never passes to a sibling. Each key finds its own view, so a sideways ScrollView above a page takes Right and leaves Page Down to the page (owner to weigh). A ScrollView at its end still declares its keys, so End pressed twice in the pane that holds the focus never moves another pane (owner to weigh). So Page Down scrolls the page beside a focused list or a one-line field, which has no use for the key, and Down scrolls it once the list is at its end. An [Editor](editor.md) keeps Up, Down and the page keys while the caret can move that way, and otherwise leaves them. A letter never scrolls anything while the focused view, or one around it, takes text. While a layer that takes focus is open only the ScrollViews in the layer are offered the keys, so nothing scrolls behind it. Beside a companion layer, such as the suggestions under a field, the ScrollViews that hold the focused view are offered the keys the layer leaves, and no other is. The repeats of a held key are offered to no ScrollView but the one that took the press: a held Down stops at the end of a list, also of one inside the page, and at the end of the inner of two ScrollViews, and a new press goes on (owner to weigh). This holds where the terminal reports repeats; elsewhere a held arrow is a row of presses and runs on from the list into the page. A focused view that is wholly out of sight, such as a wide table the page has scrolled away, is not offered the keys that would only scroll it. They apply to unmodified press and repeat events alike, so a held key keeps scrolling. A key that does not move the view is not consumed and goes on to the next view offered it, so the inner of two ScrollViews hands a key it cannot use to the outer (key E3). Every successful movement writes through the offset binding, or the node's own offset when there is none. A page is the viewport's height less one row, and at least one. The key legend lists one entry for them labelled `scroll`: Page Down, and Page Up at the end of the content, or Right and Left for a view that scrolls columns only (owner to weigh). The keys that scroll a focused block join it, as `→/⇟ scroll`. While a view that takes focus has it, the ScrollView's key has only the room the other keys leave, so it never pushes one out, not even from an entry the two share; when nothing takes focus it has priority 0, as a program's key has by default, and once dropped it still has the room that is left.

| Key        | Precondition                                                                    | Effect                                                                                                                   | Consumed |
| ---------- | ------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------ | -------- |
| Down, `j`  | offered, axes contains vertical, effective offset is below vertical maximum     | increments the effective vertical offset by one                                                                          | yes      |
| Up, `k`    | offered, axes contains vertical, effective offset is above 0                    | decrements the effective vertical offset by one                                                                          | yes      |
| Right, `l` | offered, axes contains horizontal, effective offset is below horizontal maximum | increments the effective horizontal offset by one                                                                        | yes      |
| Left, `h`  | offered, axes contains horizontal, effective offset is above 0                  | decrements the effective horizontal offset by one                                                                        | yes      |
| PgDn       | offered, axes contains vertical, effective offset is below vertical maximum     | increments the effective vertical offset by the viewport's rows less one (at least one), clamped to the vertical maximum | yes      |
| PgUp       | offered, axes contains vertical, effective offset is above 0                    | decrements the effective vertical offset by the viewport's rows less one (at least one), clamped to 0                    | yes      |
| Home, `g`  | offered, effective offset is not origin                                         | sets every enabled component to 0                                                                                        | yes      |
| End, `G`   | offered, effective offset is below maximum offset                               | sets every enabled component to maximum offset                                                                           | yes      |
| Down, `j`  | offered, axes contains vertical, effective offset is at vertical maximum        | leaves offset unchanged for the next view offered the key                                                                | no       |
| Up, `k`    | offered, axes contains vertical, effective offset is at origin vertically       | leaves offset unchanged for the next view offered the key                                                                | no       |
| Right, `l` | offered, axes contains horizontal, effective offset is at horizontal maximum    | leaves offset unchanged for the next view offered the key                                                                | no       |
| Left, `h`  | offered, axes contains horizontal, effective offset is at origin horizontally   | leaves offset unchanged for the next view offered the key                                                                | no       |

`Tab` remains unclaimed, so it moves focus as everywhere. A ScrollView whose content fits declares no key. There is no key for zoom, inertial motion, or animation.

Tab and Shift-Tab walk every view that takes focus in the topmost scope in document order, those a scroll view has scrolled out of sight included, and the scroll views that hold the one focus lands on bring it into sight, the innermost first (case 1 of reveal on focus change, below). A view hidden for any other reason takes no part: one that is inert, disabled, or zero-sized, one a screen covers, one under a layer that takes focus, and one that a view that does not scroll clips away, as a `Box` does what does not fit it, inside a scroll view too, where no scrolling can show it. A list, a table, or a tree is one stop, and its rows are its own. With no view focused, Tab takes the first view on screen and Shift-Tab the last; with none on screen, Tab goes on from where the scroll views stand, to the first view below or to the right of what they show, and Shift-Tab to the view before that one, both wrapping. A press, hover, and default focus go only to what shows, so a view scrolled out of sight takes no click and is not the default. A program that focuses a view scrolled out of sight, as a form does its first invalid field, is granted it, and the view is revealed. Where the program owns the offset and refuses the reveal's write, focus moves all the same: the view holds focus out of sight, takes its keys, shows when the program moves the offset, and Tab goes on from it.

A button in the content keeps its `keyboardShortcut` while the viewport has scrolled it wholly out of sight: the key presses it, and the key legend lists the key, since the button's own keycap is not on screen. The graph offers it such a key after every visible view, so a visible view that declares the same key takes it first, and before every key the program declares with `keyBinding`. It never takes a key a scroll view that holds it declares, which is each key that moves the view (arrows, `h`, `j`, `k`, `l`, Page Up, Page Down, Home, End, `g`, `G`) while the content overflows an axis the view scrolls: the scroll view keeps the key, so Page Down moves the view rather than pressing a button the user cannot see, and the button takes the key once it is in sight. At the end of the content the scroll view still declares Page Down; it moves nothing and leaves the key to the program, and the button scrolled away stays silent. The button takes no focus and no click while out of sight, as the clip gives, and a hidden, inert, or disabled button declares no key, in sight or not. A button group scrolled away keeps the keys of its buttons, each once, and a card's head and body buttons keep theirs, as the card's own buttons. Only buttons keep keys: a confirmation, a menu bar, a nav, or tabs scrolled away take none of theirs, nor do the buttons inside a confirmation or a status bar. A button the content clips by any other means than a viewport keeps no key, such as one under a zero-height frame, past a box's border, or past a folded card's preview; a button in a nested scroll view keeps its key once.

Reveal on focus change (key D4): after a layout the graph brings a rectangle into sight by moving each scroll view that holds it, innermost first, the fewest cells that show it on each axis the view scrolls. On an axis where the rectangle already covers the viewport the view stays; where it is larger than the viewport without covering it, the view goes to the rectangle's first row or column. Then the graph lays the tree out again before it draws: a scroll view whose offset alone changed places its content again and measures none of it, and a move through the program's binding evaluates the program's body again first, which measures what that changed. That layout does not count against the three the graph allows for the program's scroll geometry readers, nor does the one that follows a change of focus, and no geometry is reported until the pass after them, so what a reader is told is what the frame draws. The rectangle is the focused view's `revealRect`, in the view's own coordinates (the chosen row of a `List`, a `Table`, or a `Tree`), or its whole frame when it gives none. A move goes through the offset binding when the program gives one, and otherwise to the offset the scroll view keeps itself. The graph reveals in three cases:

1. Focus lands on a view that does not show whole, by Tab, the program, default focus, a screen stack going back to the screen that has it, a click, or a press on the label of a field: the view's frame comes into sight first, then its rectangle. A view with more rows than a scroll view that holds it brings its rectangle alone, so a list's header stays while the chosen row shows; a list with no chosen row names its first row in view. A press on a `Code` or a `Diff` brings nothing into sight: it is pressed on one of many lines, which would leave from under the pointer. Neither does one on the words of a `Stacktrace`, which chooses nothing, or on its `Copy`.
2. The focused view's rectangle moves within it. When the view moved it on an event it took, as when a key or a click moves the chosen row, every scroll view that holds it moves. When the program moved it, as by adding a row above the chosen one, a scroll view the user moved last stays where it is, and so does one whose offset the program set through its binding since then. A turn of the wheel that moves the rows of the view itself reveals nothing.
3. A layout hides a rectangle that showed at the last one, as a resize or a dock does. The same scroll views stay where they are as in case 2 when the program moved the rectangle.

While a press is held the reveal waits for the end of the hold, so the press keeps what it landed on under the pointer; a key pressed or a paste during the hold ends the wait, letting go of a key does not, and a turn of the wheel during it settles the reveal with nothing moved, so the page stays where the wheel put it.

A scroll by the user, with the wheel or a scroll view's keys, reveals nothing and moves focus nowhere: a focused view scrolled out of sight keeps focus, and a key that moves its row brings the row back into sight (case 2), so Down on a list the page's End carried away shows the list again. A key that would only scroll the focused view, such as Right in a wide block, is not offered to it while it is out of sight, since nobody would see it move, and goes on to the views in sight. While no view has focus, default focus passes over a view the user's scroll brought into sight, for as long as a scroll view the user moved last holds it, so a list the user scrolls into sight takes focus from Tab or a click and not from the scroll, while a list the program adds in sight afterwards takes it; while every focusable view on screen is one the scroll brought, no view has focus and the scroll view keeps the keys. A scroll view counts as moved by the user until the graph moves it or its content no longer overflows it. When the focused view goes, focus returns to the view that has it by default, wherever it is.

## Focus appearance

A `ScrollView` takes no focus and paints no focus treatment of its own: not its content, not its indicator, which keeps the `accent` thumbs and `border` track whatever holds focus. When a view inside it holds focus, an enclosing willing focus host such as `Box` shows focus-within: that host paints after descendants without acquiring a focus-list entry or any key events, and its border glyphs use `focus` (the terminal's default foreground in bold, no hue) as a foreground-only overlay, with their background unchanged. Scrolled content is never restyled.

## Mouse table

A turn of the wheel is offered to the views under the pointer innermost first, as Slice 5 routes it (key F3), and a scroll view is among them wherever its viewport shows, over blank cells too, while its content overflows it. A view inside it that takes the turn, such as a list with rows left to show, keeps it from the scroll view, and one that moves nothing returns ignored, so the scroll view moves instead. A move goes through the offset binding when the program gives one, and otherwise to the offset the scroll view keeps itself.

> The indicators are output-only (key F2); the rows for them and the corner say what a press or drag on one does. Their regions are the Anatomy callouts hit-tested by Slice 5 (key F1).

| Event       | Region                      | Precondition                                                             | Effect                                                                                                                                                                      | Consumed |
| ----------- | --------------------------- | ------------------------------------------------------------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| click       | Viewport content            | always                                                                   | a view inside the viewport that takes focus takes it by Slice 5's built-in click-to-focus; ScrollView takes none, returns ignored, and does not reinterpret the child click | no       |
| wheel-down  | Viewport                    | axes contains vertical, effective offset is below vertical maximum       | increments the effective vertical offset by one row, unless the offset binding refuses the move, which returns ignored as at a boundary                                     | yes      |
| wheel-up    | Viewport                    | axes contains vertical, effective offset is above 0 vertically           | decrements the effective vertical offset by one row, unless the offset binding refuses the move, which returns ignored as at a boundary                                     | yes      |
| wheel-down  | Viewport                    | axes contains vertical, and effective offset is at vertical maximum      | leaves effective offset unchanged and returns ignored so an enclosing ScrollView may handle the event                                                                       | no       |
| wheel-up    | Viewport                    | axes contains vertical, and effective offset is at origin vertically     | leaves effective offset unchanged and returns ignored so an enclosing ScrollView may handle the event                                                                       | no       |
| wheel-right | Viewport                    | axes contains horizontal, effective offset is below horizontal maximum   | increments the effective horizontal offset by one column, unless the offset binding refuses the move, which returns ignored as at a boundary                                | yes      |
| wheel-left  | Viewport                    | axes contains horizontal, effective offset is above 0 horizontally       | decrements the effective horizontal offset by one column, unless the offset binding refuses the move, which returns ignored as at a boundary                                | yes      |
| wheel-right | Viewport                    | axes contains horizontal, and effective offset is at horizontal maximum  | leaves effective offset unchanged and returns ignored so an enclosing ScrollView may handle the event                                                                       | no       |
| wheel-left  | Viewport                    | axes contains horizontal, and effective offset is at origin horizontally | leaves effective offset unchanged and returns ignored so an enclosing ScrollView may handle the event                                                                       | no       |
| click       | Vertical scroll indicator   | vertical indicator visibility                                            | returns ignored; indicators are output-only and a click never moves the offset (key F2)                                                                                     | no       |
| drag        | Vertical scroll indicator   | vertical indicator visibility                                            | returns ignored; indicators are output-only and never capture a drag (key F2)                                                                                               | no       |
| click       | Horizontal scroll indicator | horizontal indicator visibility                                          | returns ignored; indicators are output-only and a click never moves the offset (key F2)                                                                                     | no       |
| drag        | Horizontal scroll indicator | horizontal indicator visibility                                          | returns ignored; indicators are output-only and never capture a drag (key F2)                                                                                               | no       |
| click       | Indicator corner            | always                                                                   | returns ignored; the corner has no independent action                                                                                                                       | no       |

Each wheel event moves one row or column, the arrow keys' step and omp2's ([wheel](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/scroll.rs#L257-L271)). Terminal touchpads and touch terminals that synthesize wheel events use these same rows: no second gesture recognizer or pointer capture is introduced. Hit testing is deepest-first and clips before routing, so an inner ScrollView gets a wheel first (key F7); it consumes only while it can advance on the event's matching enabled axis. At its boundary it returns ignored, permitting the normal ancestor bubble to scroll the outer viewport. The terminal substrate already normalizes vertical and horizontal wheel reports to `wheel-up`, `wheel-down`, `wheel-left`, and `wheel-right`; ScrollView does not reinterpret Shift-wheel or signed deltas. A wheel event on an axis the viewport does not scroll matches no row, so it bubbles.

## Sizing

The first table uses the `64x24` intrinsic child from Anatomy on both axes. ScrollView takes a finite proposed width. One that scrolls rows takes a finite proposed height too, whether its content is shorter or longer, and is as tall as its content where no height is proposed; one that scrolls only columns is as tall as its content and its indicator, up to the proposed height. A `nil` component means "report the child's ideal on that component" and gives the child a `nil` proposal on that scrollable axis.

| Proposal  | Result | Rule                                                                                                                                                                                            |
| --------- | ------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| nil x nil | 64x24  | Both axes are ideal: child receives `nil x nil`, and ScrollView reports its complete ideal extent with no clipping.                                                                             |
| 52x12     | 52x12  | Tight proposal fills exactly; after overflow determination, one trailing and one bottom cell become indicator edges and the child is translated/clipped into `51x11`.                           |
| 12x4      | 12x4   | Declared minimum fills exactly; a vertical indicator consumes the trailing cell and the remaining `11x4` viewport clips content.                                                                |
| 10x3      | 10x3   | Under minimum fills exactly; both overflowing axes reserve edges because the remaining `9x2` viewport retains at least one content cell on both axes, while any edge that would not is omitted. |
| 120x40    | 120x40 | Over maximum fills exactly; the child is measured with nil enabled axes, and no indicator appears if content no longer overflows.                                                               |

For a vertical-only instance under a `nil x 12` parent proposal, the child receives an unspecified scrolling-axis proposal and reports its `64x24` ideal size; the viewport reports `65x12`, including the vertical indicator column. The symmetric horizontal case under `52 x nil` reports `52x25`, including the horizontal indicator row. Degenerate `5x1` horizontal and `1x5` vertical content similarly report `3x2` and `2x3` viewports when constrained to three cells on the scrolling axis. These cases pin the nil-axis indicator contract without introducing a second measurement protocol.

The cross-axis proposal decides how wrapping content sizes. A vertical-only ScrollView whose child is `Text` holding the 549-cell quote from the States fixtures (the last row is a horizontal-only instance with the same child):

| Proposal            | Result | Rule                                                                                                                                 |
| ------------------- | ------ | ------------------------------------------------------------------------------------------------------------------------------------ |
| nil x nil           | 549x1  | A nil width reaches the child, so the quote stays one unwrapped row.                                                                 |
| 40xnil              | 40x15  | The child wraps at 40 columns and a nil height reports all 15 rows; nothing overflows, so no indicator is reserved.                  |
| 40x16               | 40x16  | Fifteen rows fit in sixteen, so no indicator is reserved and the child keeps all 40 columns.                                         |
| 40x6                | 40x6   | Fifteen rows overflow six: the indicator takes c39 and the child is measured again at 39 columns, still 15 rows.                     |
| 12x4                | 12x4   | Fifty rows at 12 columns overflow; measured again at 11 columns, the child needs 57 rows.                                            |
| `.horizontal`, 52x6 | 52x2   | The child is proposed a nil width and keeps one 549-cell row; the indicator takes a second row under it, and the view takes no more. |

## Environment

Existing canonical tokens consumed by the standard/default rendering are:

- `scrollIndicator.ascii` for the ASCII fallback of proportional edge indicators (`|` track, `#` thumb). Thumb and track glyphs come from the indicator's style selection, see [ScrollIndicator](../primitives/scroll-indicator.md#environment); their token rows are in [scroll indicators](../tokens.md#scroll-indicators).
- the [focus](../tokens.md#focus) role when the surrounding style elects to expose focus (migration map: `focus.border`, `focus.content`); ScrollView adds no focus chrome by itself.
- `truncation.mark` only when a child draws it under its own row budget, such as an app `lineLimit`. ScrollView content has an unbounded height, so wrapped content shows every row and draws no mark; ScrollView clips at the viewport, never inserts a truncation glyph, and leaves the indicator as the overflow cue.

The semantic environment roles are complete `Style` values named `primary`, `secondary`, `accent`, `disabled`, and `destructive`, never colors or partial foreground values. Standard rendering uses `primary` for child-default text, `border` for tracks, and `accent` for thumbs, focused or not; the viewport has no focus telegraph of its own, and an enclosing host paints `focus` ([focus](../tokens.md#focus)). Custom applications replace those same environment values; ScrollView does not introduce a parallel `ScrollViewStyle` protocol. No hex colors, ANSI sequences, or noncanonical glyph set is introduced here.

## Primitive dependencies

- Viewport substrate -- [Slice 2](../../spec/phase-4/slice-02-layout-protocol-and-stacks.md): `ProposedSize`, child ideal measurement, absolute placement, clipping, and the translated `RenderRegion` operation are required before a static viewport can exist.
- [Text](../primitives/text.md) -- supplies normal content measurement; wrapping, row budgets, and truncation remain Text's responsibility. ScrollView only chooses the cross-axis proposal Text wraps against.
- Focus/key dispatch -- [Slice 4](../../spec/phase-4/slice-04-focus-and-key-routing.md): required for key routing and boundary bubbling.
- Mouse/hit testing -- [Slice 5](../../spec/phase-4/slice-05-mouse-and-hit-testing.md): required for wheel routing, clipped hit testing, and touch-generated wheel delivery.
- [ScrollIndicator](../primitives/scroll-indicator.md) -- the indicator geometry, presets, and placement. ScrollView, List and Table draw their marks with it, so one owner has the geometry.
- [Box](../primitives/box.md) -- the focus-appearance host and the ring that `.border` indicator placement rides; a bare viewport needs neither.
- `Form`, `Outline`, and a separate `ScrollViewStyle` protocol are neither dependencies nor proposals before 1.0.

## What is built

- **The viewport:** both axes, the optional `offset` binding, measuring and clipping, and holding the offset to the content.
- **The keys and the wheel:** the [key table](#key-table) and the [mouse table](#mouse-table), with what a view at its end does not take going to the view around it.
- **Bringing focus into sight:** a view that takes focus out of sight is scrolled to by every scroll view that holds it.
- **The mark:** the eight styles, chosen with `.scrollIndicatorStyle(_:)`, on the border of the box around it, or in a column of its own under `.scrollIndicatorPlacement(.reserved)` and where no box holds it. A scroll view short of the box's right side, a second overflowing scroll view under the same box, and one behind a bare `.border()` keep the column ([ScrollIndicator](../primitives/scroll-indicator.md#parent-contract-and-absence-states)).
- **The kind:** all of its props. `stick` with its pill, `fade` with its quiet edges and its chip, and the bindings for the offset and for `pinned`.

The ring of [focus within](#focus-within) is the [Box's](../primitives/box.md#focus-within) to draw, and a box or a card around a scroll view draws it.

A [screen reader](#what-a-screen-reader-hears) hears the pill and the chip as buttons. That a scroll with `stick` is a log, and how far down it is, are designed and not built. The [`scroll` operation](#what-a-described-scroll-sends) is not built either.

## Requirements

- `vertical scrolling translates and clips arbitrary child content` (Anatomy: viewport content)
- `both-axis indicators preserve a one-cell viewport` (Anatomy: vertical and horizontal scroll indicators; state model: indicator visibility)
- `scroll indicator thumb is proportional and reaches the trailing bound` (Anatomy: thumb formula; states: mobile)
- `intrinsic sizing reserves indicator edges only for overflowing axes` (sizing: `nil x 12`, `52 x nil`, and single-row/single-column degenerate content)
- `vertical scroll view proposes its content viewport width so content wraps` (cross-axis proposal: vertical only; sizing: `40xnil` and `40x16`)
- `vertical indicator reservation re-measures the child one column narrower` (cross-axis proposal; sizing: `40x6` and `12x4`; states: degraded and declared minimum)
- `horizontal scrolling proposes a nil width so content keeps its source lines` (cross-axis proposal: horizontal only; states: horizontal only; sizing: `.horizontal`, `52x6`)
- `partially visible items draw their visible rows without a mark` (rows and variable-height content: Partial item, top and Partial item, bottom; states: mobile)
- `a width change re-measures items and clamps the offset` (rows and variable-height content: item heights and resize; state model: content extent)
- `controlled offsets clamp without rewriting app state` (state model: controlled offset)
- `disabled axes always render and retain zero offset components` (state model: axes)
- `no-overflow child renders with no reserved indicator edge` (states: no overflow and empty child)
- `indicator reservation preserves one content cell per axis` (states: declared minimum; sizing: `10x3`)
- `empty loading and error child states remain app-owned` (states: no overflow and empty child)
- `minimum viewport clips without a negative proposal or layout failure` (states: declared minimum; sizing: `10x3`)
- `standard preset paints an accent block thumb on a border track` (Indicator styles: standard)
- `a preset fixes its thumb and track glyphs and keeps the proportional geometry` (Indicator styles; ScrollIndicator Variants)
- `thumbOnly preset paints no track cells` (ScrollIndicator Variants: presets)
- `the indicator look is set only by a curated preset; no thumb or track parameter exists` (Indicator styles)
- `on-border placement rides the edge and reserves no cell` (Indicator styles: placement; state model: indicator placement)
- `border placement without a box ancestor falls back to reserved placement` (Indicator styles: placement; state model: indicator placement)
- `the thumb rides the edge rows beside the viewport, not a header or footer` (Placement in a box border; state model: indicator placement)
- `of two scroll views side by side the one beside the edge rides it` (Placement in a box border; state model: indicator placement)
- `a scroll view short of the box's right side keeps its own column` (Placement in a box border; state model: indicator placement)
- `a box sized to its content keeps a second rider's column` (Placement in a box border; state model: indicator placement)
- `a bare border between the scroll view and the box keeps the reserved placement` (Placement in a box border; state model: indicator placement)

### Focus

- `a box around a scroll view shows a foreground-only focus border while a view inside holds focus` (focus appearance)
- `a scroll view paints its thumbs in accent whether or not a view inside holds focus` (focus appearance; states: no overflow and empty child)
- `a scroll view declares no key while its content fits` (Key table)
- `a scroll view beside the focused list takes the keys the list leaves` (Key table)
- `a held key that moved the list stops at its end until it is pressed anew` (Key table)
- `a held Down stops at the end of a list inside the page` (Key table)
- `a held key stops at the end of the inner of two scroll views` (Key table)
- `a letter sent as text long after its press is a new press` (Key table)
- `each key goes to the first scroll view that declares it` (Key table)
- `a key of the pane with focus never scrolls another` (Key table)
- `the page around the focus scrolls beside a companion layer` (Key table)
- `a letter scrolls nothing while a view that takes pastes has focus` (Key table)
- `a scroll view out of sight leaves its keys to one in sight` (Key table)
- `an editor leaves the page keys it has no use for, and the legend says so` (Key table)
- `the hint of a scroll view names the way back at its end` (Key table)
- `the hint of a scroll view is the first to go only while a view has focus` (Key table)
- `with no focus the hint of a scroll view outranks lower keys and fills spare room` (Key table)
- `a page's key that joins a block's entry pushes nothing out` (Key table)
- `the hint of a scroll view has only the room the others leave` (Key table)
- `a field keeps its letters and leaves the page keys to a scroll view` (Key table)
- `scroll views around the focus come before one elsewhere` (Key table)
- `of two scroll views without focus only the first takes keys` (Key table)
- `a focus group moves focus before a scroll view elsewhere scrolls` (Key table)
- `the page under an open layer does not scroll` (Key table)
- `a scroll view in a layer scrolls while a view beside it there has focus` (Key table)
- `a disabled scroll view takes no key` (Key table)
- `a key the program declares beats a scroll view elsewhere` (Key table)
- `a key no scroll view can use reaches the program` (Key table)
- `a focused block scrolled out of sight leaves its scroll keys` (Key table)
- `a focused table scrolled out of sight leaves Right and the legend's hint` (Key table)
- `the keys that scroll two views are one entry of the legend` (Key table)
- `a list inside a scroll view takes its own arrows first` (Key table)
- `a key the program declares around a scroll view beats the scroll view's` (Key table)
- `a key the program declares beats a scroll view that holds the focused view` (Key table)
- `without focus only the first scroll view of siblings takes keys` (Key table)
- `scroll view leaves tab and unlisted keys unconsumed` (Key table)

### Pointer

- `clicks and drags on indicators and the corner return ignored` (mouse table: indicator and corner rows)
- `click on viewport content gets click-to-focus and the scroll view returns ignored without reinterpreting it` (Mouse table: click)
- `the words of the pill and the chip are underlined under the pointer` (what moves the kind)
- `scroll view introduces no pointer capture or second gesture recognizer` (Decisions; Mouse table)

### Scroll

- `vertical offset indicator and paging count rows not items` (rows and variable-height content: unit and paging; key table: PgDn and PgUp)
- `reveal scrolls the fewest rows that show a whole item and top-aligns a taller one` (rows and variable-height content: reveal)
- `each key moves a scroll view while no view takes focus` (key table: arrows, page, Home, End)
- `a scroll view of columns moves with Left and Right and Home and End` (key table: Right and Left)
- `the legend lists one entry for a scroll view's keys` (Key table)
- `page home and end keys clamp to the viewport bounds` (key table: PgDn, PgUp, Home, End)
- `a key that moves nothing is not consumed` (key table: boundary rows)
- `key repeats scroll exactly like presses` (key table preamble)
- `the inner of two scroll views hands a key it cannot use to the outer` (Key table)
- `ascii degradation preserves scroll geometry and boundary routing` (states: degraded)
- `unbound scroll view keeps its offset in its node` (state model: effective offset)
- `a turn of the wheel over a scroll view's blank cells moves it one row` (mouse table: wheel rows below the maximum and above 0)
- `a turn of the wheel writes the row it moves to through the scroll view's binding` (mouse table: wheel rows below the maximum and above 0)
- `a sideways turn moves a scroll view one column only when it scrolls columns` (mouse table: wheel-right; unlisted events)
- `a turn at either end of a scroll view passes to the scroll view that holds it` (mouse table: boundary wheel rows)
- `a turn a scroll view's program refuses passes to the scroll view that holds it` (mouse table: wheel rows)
- `a list at its last row passes a turn to the scroll view that holds it` (mouse table preamble)
- `focus that lands on a view partly out of sight moves the page to show it whole` (key table: reveal on focus change, case 1)
- `a list taller than the viewport leaves what is above it while its row shows` (key table: reveal on focus change, case 1)
- `a list taller than the viewport scrolls by the fewest rows to its selected row` (key table: reveal on focus change, cases 1 and 2)
- `a move of the chosen row brings it into sight through two scroll views at once` (key table: reveal on focus change, case 2)
- `a resize that hides the focused view moves the page to show it again` (key table: reveal on focus change, case 3)
- `a resize after the wheel moved the page leaves the focused view out of sight` (key table: reveal on focus change, case 3)
- `default focus passes over a list the user scrolled into sight` (key table: reveal on focus change)
- `a list the program adds in sight after the wheel takes focus` (key table: reveal on focus change)
- `focus returns to the default when the focused list goes, after the wheel` (key table: reveal on focus change)
- `default focus on a list partly out of sight is told to the program once` (key table: reveal on focus change)
- `a page that stops overflowing gives default focus again` (key table: reveal on focus change)
- `a row added above the chosen one leaves the page where the user put it` (key table: reveal on focus change, case 2)
- `a turn of the wheel that moves the list's own rows moves no page` (key table: reveal on focus change, case 2)
- `a resize that hides the view a Tab revealed after the wheel moves the page again` (key table: reveal on focus change, case 3)
- `landing on a row in an inner scroll view counts the move that showed the view` (key table: reveal on focus change, case 1)
- `a key that moves the chosen row keeps the columns the user scrolled to` (key table: reveal on focus change)
- `a click on a row of a tall list leaves the page where it is` (key table: reveal on focus change)
- `the program is told the offset the reveal drew` (key table: reveal on focus change)
- `a resize the page reveals after is told to the program once, as drawn` (key table: reveal on focus change)
- `scroll view ignores shift-wheel and signed wheel deltas` (Mouse table)
- `the next user movement writes from the effective value of an out-of-range controlled offset` (state model: controlled offset)
- `a button scrolled out of sight fires on its key once and is listed` (key table: buttons scrolled out of sight)
- `a button scrolled out of sight to the side fires on its key once` (key table: buttons scrolled out of sight)
- `a button a scroll view shows in part fires on its key once` (key table: buttons scrolled out of sight)
- `a button in sight that declares the same key wins over one scrolled away` (key table: buttons scrolled out of sight)
- `a button under the column of the mark scrolled out of sight fires on its key` (key table: buttons scrolled out of sight)
- `a button scrolled out of sight leaves the scroll view its keys until in sight` (key table: buttons scrolled out of sight)
- `a button scrolled out of sight leaves Page Down to a scroll view at its end` (key table: buttons scrolled out of sight)
- `a button only under the column of the mark is silent while the mark is drawn` (key table: buttons scrolled out of sight)
- `a button scrolled out of sight is not pressed by a click` (key table: buttons scrolled out of sight)
- `a button scrolled out of sight that cannot be pressed stays silent` (key table: buttons scrolled out of sight)
- `a button scrolled out of sight keeps the legend's keys handled` (key table: buttons scrolled out of sight)
- `a button group scrolled out of sight fires each key once and lists each once` (key table: buttons scrolled out of sight)
- `a card scrolled out of sight keeps its head and body buttons' keys` (key table: buttons scrolled out of sight)
- `a button in a folded card scrolled out of sight stays silent` (key table: buttons scrolled out of sight)
- `a button a box clips away and that is scrolled out of sight stays silent` (key table: buttons scrolled out of sight)
- `a button in a nested scroll view scrolled out of sight fires on its key once` (key table: buttons scrolled out of sight)
- `a button leaves its key to whichever scroll view that holds it declares it` (key table: buttons scrolled out of sight)
- `a confirmation scrolled out of sight takes none of its keys` (key table: buttons scrolled out of sight)
- `a menu bar and tab bars scrolled out of sight take none of their keys` (key table: buttons scrolled out of sight)
- `buttons placed alone and then as a list keep keys as the content moves` (key table: buttons scrolled out of sight)
- `Tab walks every control of a long page, shows each, and wraps both ways` (key table: Tab and views out of sight)
- `Tab goes through a nested scroll view in document order and both ports reveal` (key table: Tab and views out of sight)
- `Tab walks a page scrolled sideways` (key table: Tab and views out of sight)
- `Tab passes over views that something other than the scroll view hides` (key table: Tab and views out of sight)
- `under a layer that takes focus Tab walks the layer and nothing of the page` (key table: Tab and views out of sight)
- `default focus goes to a view on screen, not one scrolled away that asks for it` (key table: Tab and views out of sight)
- `with nothing on screen to focus, Tab takes the first view and Shift-Tab the last` (key table: Tab and views out of sight)
- `the program's focus on a view scrolled away is granted and the view revealed` (key table: Tab and views out of sight)
- `focus moves though the program refuses the offset, and Tab goes on from there` (key table: Tab and views out of sight)
- `Tab never reaches a control on a covered screen` (key table: Tab and views out of sight)
- `Tab never reaches a covered screen of a stack in a page that scrolls` (key table: Tab and views out of sight)
- `controls on a covered screen are no stops of Tab, in sight or not` (key table: Tab and views out of sight)
- `a pushed screen with its controls below the fold gives Tab its first` (key table: Tab and views out of sight)
- `back brings the opener scrolled out of sight into sight, and Tab goes on from it` (key table: reveal on focus change, case 1)
- `the first layout tells the program the scroll view's geometry` (state model: reported geometry)
- `a resize tells the program the new viewport` (state model: reported geometry, container extent)
- `a change of content tells the program the new content size` (state model: reported geometry, content extent)
- `a move tells the program the new offset` (state model: reported geometry, effective offset)
- `a layout that leaves the geometry as it was tells the program nothing` (state model: reported geometry)
- `an action given after the first layout is told the geometry at the next frame` (state model: reported geometry)
- `what the program does with the geometry shows in the frame of the same step` (state model: reported geometry)
- `a program that answers every change with another is told twice in one frame` (state model: reported geometry)
- `a geometry the last pass leaves untold is counted until something lays the view out` (state model: reported geometry)
- `an action taken away and given again is told the geometry again` (state model: reported geometry)
- `a graph that routes no input reports no geometry` (state model: reported geometry)
- `the viewport a program is told leaves out the column the mark takes` (state model: reported geometry, container extent)
- `the first layout runs the action only when the value differs from that of zero` (state model: reported geometry)
- `a move that leaves the value as it was runs no action` (state model: reported geometry)
- `a move that leaves the value as it was costs what a move with nothing asked does` (state model: reported geometry)
- `a view that holds no scroll view never runs its action` (state model: reported geometry)
- `a view that holds two scroll views side by side reads the first` (state model: reported geometry)
- `a view that holds nested scroll views reads the outer one` (state model: reported geometry)
- `the action reads the same geometry before and after another modifier` (state model: reported geometry)
- `the documented example tells the program whether there is anything to scroll` (state model: reported geometry)
- `two readers of one scroll view are both told, the inner first` (state model: reported geometry)
- `a geometry made by a program has the maximum a scroll view reports` (state model: reported geometry, maximum offset)

### Clock

- `scroll view exposes no zoom or smooth animation transition` (state model: motion model)

## Degradation

- `NO_COLOR`: keep the same glyph geometry; a host's focus falls back to bold and any child selection uses reverse video according to the [degradation ladder](../tokens.md#degradation-ladder).
- 16-color: resolve `primary`, `border`, and `accent` to indexed terminal styles; tracks use `border` and thumbs `accent`, while a host border remains foreground-only in `focus`.
- ASCII-only: every preset draws `#` as its thumb and `|` (vertical) or `-` (horizontal) as its track, and `thumbOnly` draws no track, as the degraded fixture shows; a child that draws a truncation mark degrades it to `~` under its own rules. No Unicode-only gesture affordance carries meaning.
- Below `12x4`: fill the proposed non-negative rectangle, clip first, then omit any indicator edge whose reservation would leave the content viewport below `1x1`. No content is fabricated and no layout failure is allowed.

## Decisions

- **Horizontal wheel input:** The terminal substrate decodes horizontal wheel reports as `wheel-left` and `wheel-right`. ScrollView applies each wheel event to its matching enabled axis and uses the same boundary-bubbling rule on both axes. It does not infer a direction from Shift-wheel or a signed delta.
- **Controlled out-of-range writeback:** Layout clamps only the derived effective offset. Passive reconciliation never rewrites the binding and exposes no separate clamp callback. The next accepted user movement writes from the effective value.
- **Styling:** ScrollView consumes shared semantic complete-`Style` environment values, following [system and custom style plumbing](../../spec/phase-4/slice-03-styling-and-decoration.md#system-and-custom-style-plumbing). It has no separate style protocol.
- **Indicator presentation (owner decision, omp2 review, 2026-10):** omp2's look stays the default vertically: an accent `█` thumb on a `border` `│` track. Horizontally the default thumb is `🬋` on `─` (owner decision, 2026-10-11). The look is one curated `ScrollIndicatorStyle` preset, set with `.scrollIndicatorStyle(_ style:)`; each preset fixes its thumb and track together for both axes. The confirmed preset list is `standard` (default), `thin`, `inner`, `outer`, `dashed`, `dotted`, `heavy`, and `thumbOnly`; `thick`, `smooth`, and `stipple` were dropped in review. Placement inside a box's border is a separate opt-in modifier, `.scrollIndicatorPlacement(.border)`; it applies only when the ScrollView's nearest ancestor is a bordered Box, and the border line then serves as the track. Without one it falls back to `reserved`. This reverses the earlier rejection of configurable indicator styles recorded in [ScrollIndicator](../primitives/scroll-indicator.md#decisions). Every preset and `.border` placement ship in 1.0 (owner decision, 2026-10-10).
- **Reconciliation:** Unchanged ScrollView subtrees skip reconciliation and reuse cached measurements; this is a performance property, not a behavior or API change.
- **Pointer drag:** Indicators are output-only in 1.0, as Slice 5's [pointer cutover](../../spec/phase-4/slice-05-mouse-and-hit-testing.md#pointer-cutover-for-controls-fields-panes-and-viewports) states. Clicks and drags return ignored, and omp2's click-to-jump on the bar is rejected (key F2); wheel boundary bubbling remains the only pointer-scroll contract.
- **Unbound offset (key D4):** without an offset binding the viewport's node keeps the offset, and the viewport's port moves it, so a viewport scrolls without the app binding anything. With a binding the binding is the one owner, and the node keeps nothing of its own. Content that shrinks under the node's offset draws it held to the content and keeps the offset asked for, so the content growing back shows the same rows.
- **Wheel step:** one row or column per wheel event, the arrow keys' step and omp2's.
- **Cross-axis proposal and rows (owner decision, 2026-10-18):** a vertical ScrollView proposes its finite content width so content wraps, and a horizontal one proposes a `nil` width. The vertical offset, indicator, and paging count rows; items may differ in height; a partially visible item draws its visible rows. List, Picker menus, and Form build on this contract rather than scrolling by whole items.

This design was reviewed against the [Phase 4 theses](../../spec/phase-4.md): content is controlled, a bound position is controlled and an unbound one lives in the viewport's node, input changes integer state synchronously, and rendering is a translated clipped region.

## Inspiration

- The anatomy treats a scroll viewport as a translated clipped rectangle around a child that has already laid itself out against the cross-axis proposal. ScrollView decides only that proposal; wrapping stays in the child. That preserves arbitrary composition and matches the Ratatui paragraph source's explicit two-dimensional scroll offset while rejecting its text coupling.
- Mobile uses the content edge rather than a border because `40x16` has no spare chrome; this is the constraint that made ScrollView the first advanced mobile-critical widget.
- Stable, compact indicators communicate extent in a terminal better than transient animated overlays, while the explicit binding supplies the programmatic-position affordance users expect from SwiftUI vocabulary.
