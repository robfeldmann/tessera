---
kind: view
status: implemented
wire: status
swift: Status
page: Chrome
group: chrome
milestone: 1
cells: drawn
described: true
props:
- transparent
---

# Status

A status bar strip for the dock: facts along the bottom of a page, each one a [`StatusItem`](seg.md). The strip owns its segments, in the order given. A `Spacer` among them divides them into a group held against the left edge and one held against the right; without a `Spacer` every segment starts from the left.

TSP reference: `elements/chrome.md#status`.

## Anatomy

Two rows: a rule of `─` in `border` across the full width, standing in for the reference's hairline on top, then the segment row. Each segment draws its own one-cell padding on either side ([StatusItem](seg.md#anatomy)), so two neighbours sit two cells apart. The left group starts at column 0; the right group ends at the last column; the space between the groups is what the segments leave. A second `Spacer` shares that space. A strip with nothing to show keeps both rows, so that the page above it does not move when a dialog empties its key legend; a page that wants no strip leaves it out.

The strip fills its cells with the page's background, so it hides whatever is behind it in a `ZStack` or an overlay. `transparent` leaves the cells it does not draw untouched, so the view behind it shows through the blanks. On a plain page the two look the same, as the catalogue's `transparent` state shows. `aria` is the accessible name; cells do not draw it, and the description carries it.

## Fitting

The strip fits its segments to its width by dropping whole segments, by the same rule as every row that drops its least important children (the table's columns, the key legend):

1. Each segment counts its natural width, padding included, or, when it has `min`, the smaller of that and its minimum. A `min` counts cells of the segment's text; its padding comes on top.
2. While the counted widths exceed the row, the segment with the lowest `layoutPriority` drops. On a tie, the one farthest from its edge drops first: counting in from the edges, take the first of the left group, then the first of the right, then the second of each, and so on; the one counted later goes first.
3. If the survivors' natural widths still exceed the row, the segments with `min` truncate down to it with `…`, in their text; one segment is never dropped, and is cut instead.
4. What is left over goes to the gap between the groups, the one part of the row that grows.

Children that are not segments never drop or shrink. A child that fits itself to whatever width it is offered, as a [KeyLegend](../widgets/key-legend.md) does by dropping entries, is measured at the width of the row, so it takes no more than the row; every other child, a `Text` among them, is measured at its natural width and clipped to the row.

The strip stays visible whatever it drops, so it declares the key of every enabled [Button](button.md) its segments hold, as a [Buttons](buttons.md) group does for its dropped children: the key of a button in a segment that dropped is not drawn, the [key legend](../widgets/key-legend.md) lists it unless the button is busy, and pressing it sends that button's `click`. A key a drawn button shows itself is not listed twice. The strip finds a button through the modifiers and stacks around it and inside a [Buttons](buttons.md), [Row](row.md), [Col](col.md) or [Card](card.md); a button inside any other kind, such as a `Section`, `Scroll` or `Split`, or inside a view of the program's own with a body, is not found, so its key is not declared by the strip.

## States

The catalogue has two states, `default` and `transparent`.

### Default

A line of text, then the strip the reference builds: a branch, a path that shrinks to 12 cells, a `ready` word in `success` that shrinks to 0.3 of the row, and on the right an error count, a menu, and a clock. At 80 columns every segment fits (49 of 80 cells).

#### 80 columns

```wireframe 80x3 id=default-80
Deployments: booking-api, billing, search
────────────────────────────────────────────────────────────────────────────────
 ⎇ main  src/server.lua  ready                                 ⚠ 2  menu  12:00
```

```text
Callouts (80x3, 0-based):
1. r0  Text -- the catalogue's line above the strip, `primary`; content, wraps
2. r1 c0-c79  Rule -- `─` in `border`, the reference's hairline on top of the strip
3. r2 c0-c7  main -- `branch` icon and text, untoned, `secondary`; priority 3
4. r2 c8-c23  Path -- a `path` span, `secondary`; priority 5, shrinks to 12 cells before it drops
5. r2 c24-c30  ready -- the `success` tone; priority 2, shrinks to 0.3 of the row before it drops
6. r2 c62-c66  Errors -- `warn` icon in `error`, text lifted to `primary`; right group, priority 4
7. r2 c67-c72  menu -- right group, priority 0
8. r2 c73-c79  Clock -- right group, priority 1
9. r2 c31-c61  Gap -- the 31 cells the surviving segments leave, given to the space between the groups
```

```text
── chars ──
Deployments: booking-api, billing, search
────────────────────────────────────────────────────────────────────────────────
 ⎇ main  src/server.lua  ready                                 ⚠ 2  menu  12:00
── style ──

AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
.B.BBBB..BBBBBBBBBBBBBB..CCCCC.................................D.E..BBBB..BBBBB
── legend ──
.  default
A  fg=border -- the strip's top rule
B  fg=secondary -- untoned segment text and icons
C  fg=success -- the success tone
D  fg=error -- the error tone
E  fg=primary -- a toned segment's text, lifted
```

#### 40 columns

At 40 the counted widths are 8 + 14 + 7 + 5 + 6 + 7 = 47: `menu` (priority 0) drops, then `12:00` (priority 1), leaving 34. The survivors' natural widths, 8 + 16 + 7 + 5 = 36, fit, so nothing truncates, and the 4 cells left over open the gap before `⚠ 2`. The text above wraps at its last word.

```wireframe 40x4 id=default-40
Deployments: booking-api, billing,
search
────────────────────────────────────────
 ⎇ main  src/server.lua  ready      ⚠ 2
```

```text
Callouts (40x4, 0-based):
1. r0-r1  Text -- the catalogue's line above the strip, `primary`; content, wraps
2. r2 c0-c39  Rule -- `─` in `border`, the reference's hairline on top of the strip
3. r3 c0-c7  main -- `branch` icon and text, untoned, `secondary`; priority 3
4. r3 c8-c23  Path -- a `path` span, `secondary`; priority 5, shrinks to 12 cells before it drops
5. r3 c24-c30  ready -- the `success` tone; priority 2, shrinks to 0.3 of the row before it drops
6. r3 c35-c39  Errors -- `warn` icon in `error`, text lifted to `primary`; right group, priority 4
7. r3 c31-c34  Gap -- the 4 cells the surviving segments leave, given to the space between the groups
8. dropped -- `menu`, priority 0
9. dropped -- `12:00`, priority 1
```

```text
── chars ──
Deployments: booking-api, billing,
search
────────────────────────────────────────
 ⎇ main  src/server.lua  ready      ⚠ 2
── style ──


AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
.B.BBBB..BBBBBBBBBBBBBB..CCCCC......D.E
── legend ──
.  default
A  fg=border -- the strip's top rule
B  fg=secondary -- untoned segment text and icons
C  fg=success -- the success tone
D  fg=error -- the error tone
E  fg=primary -- a toned segment's text, lifted
```

### Transparent

Two segments, one in each group, with `transparent` and the accessible name `Build status`. The catalogue draws it with nothing behind the strip, so its drawing is the default strip's: `transparent` shows only where something is behind it, and the [over text](#over-text) drawing puts the strip over a line of text to show it.

#### 80 columns

```wireframe 80x3 id=transparent-80
The strip shows the view behind it.
────────────────────────────────────────────────────────────────────────────────
 ⎇ main                                                                     ⚠ 2
```

```text
Callouts (80x3, 0-based):
1. r0  Text -- the catalogue's line above the strip, `primary`; content, wraps
2. r1 c0-c79  Rule -- `─` in `border`, the reference's hairline on top of the strip
3. r2 c0-c7  main -- `branch` icon and text, untoned, `secondary`; priority 3
4. r2 c75-c79  Errors -- `warn` icon in `error`, text lifted to `primary`; right group, priority 4
5. r2 c8-c74  Gap -- the 67 cells the surviving segments leave, given to the space between the groups
```

```text
── chars ──
The strip shows the view behind it.
────────────────────────────────────────────────────────────────────────────────
 ⎇ main                                                                     ⚠ 2
── style ──

AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
.B.BBBB.....................................................................C.D
── legend ──
.  default
A  fg=border -- the strip's top rule
B  fg=secondary -- untoned segment text and icons
C  fg=error -- the error tone
D  fg=primary -- a toned segment's text, lifted
```

#### 40 columns

```wireframe 40x3 id=transparent-40
The strip shows the view behind it.
────────────────────────────────────────
 ⎇ main                             ⚠ 2
```

```text
Callouts (40x3, 0-based):
1. r0  Text -- the catalogue's line above the strip, `primary`; content, wraps
2. r1 c0-c39  Rule -- `─` in `border`, the reference's hairline on top of the strip
3. r2 c0-c7  main -- `branch` icon and text, untoned, `secondary`; priority 3
4. r2 c35-c39  Errors -- `warn` icon in `error`, text lifted to `primary`; right group, priority 4
5. r2 c8-c34  Gap -- the 27 cells the surviving segments leave, given to the space between the groups
```

```text
── chars ──
The strip shows the view behind it.
────────────────────────────────────────
 ⎇ main                             ⚠ 2
── style ──

AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
.B.BBBB.............................C.D
── legend ──
.  default
A  fg=border -- the strip's top rule
B  fg=secondary -- untoned segment text and icons
C  fg=error -- the error tone
D  fg=primary -- a toned segment's text, lifted
```

#### Over text

The catalogue has no view behind the strip, so the drawings above show no difference between the two states. This drawing is not a catalogue state: it puts the strip over a line of text in a `ZStack`, at 80 columns, so each state can be seen. The default strip fills its blank cells with the page background and hides the text; `transparent` leaves those cells alone, so the text shows through them.

```wireframe 80x3 id=over-text-80
Deployments: booking-api, billing, search
────────────────────────────────────────────────────────────────────────────────
 ⎇ main                                                                     ⚠ 2
```

```text
Callouts (80x3, 0-based):
1. r0 c0-c40  Text -- the view behind the strip, in `primary`; the strip does not cover this row
2. r1 c0-c79  Rule -- `─` in `border`, drawn over the text in both states
3. r2 c1-c6  Branch -- `⎇ main`, untoned segment text in `secondary`
4. r2 c76-c78  Warnings -- `⚠` in `error` and `2` lifted to `primary`; the blank cells between the segments are the page background
```

```text
── chars ──
Deployments: booking-api, billing, search
────────────────────────────────────────────────────────────────────────────────
 ⎇ main                                                                     ⚠ 2
── style ──
DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
.B.BBBB.....................................................................C.D
── legend ──
.  default
A  fg=border -- the strip's top rule
B  fg=secondary -- untoned segment text and icons
C  fg=error -- the error tone
D  fg=primary -- text behind or above the strip, and the lifted text of the toned segment
```

With `transparent`, the same row:

```wireframe 80x3 id=over-text-transparent-80
Deployments: booking-api, billing, search
────────────────────────────────────────────────────────────────────────────────
 ⎇ main  billing: 3 jobs queued, cache warm, search indexed                 ⚠ 2
```

```text
Callouts (80x3, 0-based):
1. r0 c0-c40  Text -- as in the default
2. r1 c0-c79  Rule -- as in the default
3. r2 c1-c6  Branch -- as in the default
4. r2 c9-c58  Build text -- the text behind the strip shows in its blank cells, which the default strip draws blank
5. r2 c76-c78  Warnings -- as in the default
```

```text
── chars ──
Deployments: booking-api, billing, search
────────────────────────────────────────────────────────────────────────────────
 ⎇ main  billing: 3 jobs queued, cache warm, search indexed                 ⚠ 2
── style ──
DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
.B.BBBB..DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD.................C.D
── legend ──
.  default
A  fg=border -- the strip's top rule
B  fg=secondary -- untoned segment text and icons
C  fg=error -- the error tone
D  fg=primary -- text behind or above the strip, and the lifted text of the toned segment
```

## Degradation

- `NO_COLOR`: the rule is dim; a toned segment's icon loses its hue, and its icon or word still says what it is (`⚠ 2`).
- ASCII: the rule draws `-`, and icons take their ASCII forms from the [icon catalog](../tokens.md#icon-catalog) (`git:` for the branch, `[!]` for the warning); the fit runs on the ASCII widths, so an ASCII strip may drop a segment the Unicode one keeps.

## Drawing

The strip is one layout of two children: a rule in `border`, one row high, over the segment row, which sits on the row below it. The segment row is the priority-fitting row layout, which also serves the table's columns and the key legend: it places the left group, the gap and the right group in one pass, each `Spacer` being one of the fit's growing spacers. Dropping whole segments by priority is not something stacks do, which is why the row is not an `HStack`. Truncating a segment down to its `min` is that layout's second pass. The segment row is offered the strip's width and its natural height, so a segment that grows with the height it is offered does not make the strip taller than two rows; where the strip is offered fewer rows than that, the row is offered the rows it is left, so a wrapping segment is cut with its ellipsis. When a stacking strip's segments do not fit side by side, it gives each a row of its own and takes the rule's row for them.
