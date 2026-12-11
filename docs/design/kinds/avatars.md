---
kind: view
status: wireframed
wire: avatars
swift: Avatars
page: Data
group: text-and-marks
milestone: 1
cells: fallback
described: true
props:
- items
- label
- max
- size
---

# Avatars

An overlapping stack of avatars with a `+N` overflow chip and a label in `secondary`.

TSP reference: `elements/data.md#avatars`.

## Drawing

The stack draws the first `max` avatars as tiles that touch, so each pair of caps `▌▐` is the ring between two people, the way the reference overlaps them; at `xs`, which has no caps, one blank cell does the same. When more avatars are hidden than one, a square chip with `+N` in `secondary` follows; a single hidden avatar shows itself instead, since its tile is no wider than the chip. Status dots are not drawn in a stack. The `label` follows two cells after in `secondary` and is cut at the end with `…`; the tiles are never cut before the label.

In monochrome the tiles are drawn as in [avatar](avatar.md) and the chip like a square's initials.

Under the ASCII charset each tile is `[AD]`, and the tiles touch as `[AD][GR]`; the `+N` chip is `[+2]`.

Everything here is text with a foreground and background.

## States

### default

At 80 columns:

```wireframe 80x6 id=default-80
▐ AD ▌▐ GR ▌▐ LI ▌▐ EV ▌▐ BE ▌  5 reviewers
▗▄▄▄▄▖▗▄▄▄▄▖▗▄▄▄▄▖
▐ AN ▌▐ OP ▌▐ LL ▌
▝▀▀▀▀▘▝▀▀▀▀▘▝▀▀▀▀▘
▐in▌▐we▌▐ap▌▐+2▌  acme/infra - 5 repos
AD EV +2  9 watching
```

```text
── chars ──
▐ AD ▌▐ GR ▌▐ LI ▌▐ EV ▌▐ BE ▌  5 reviewers
▗▄▄▄▄▖▗▄▄▄▄▖▗▄▄▄▄▖
▐ AN ▌▐ OP ▌▐ LL ▌
▝▀▀▀▀▘▝▀▀▀▀▘▝▀▀▀▀▘
▐in▌▐we▌▐ap▌▐+2▌  acme/infra - 5 repos
AD EV +2  9 watching
── style ──
FLLLLFFLLLLFFLLLLFFLLLLFFLLLLF..xxxxxxxxxxx
FFFFFFFFFFFFFFFFFF
FLLLLFFLLLLFFLLLLF
FFFFFFFFFFFFFFFFFF
FQQFFQQFFQQFFCCF..xxxxxxxxxxxxxxxxxxxx
LL.LL.CC..xxxxxxxxxx
── legend ──
.  default
F  fg=faint(secondary) -- the tile's half blocks, in its fill colour
L  fg=primary bg=faint(secondary) bold -- a circle's initials on the fill
Q  fg=primary bg=faint(secondary) -- a square's initials, as written
C  fg=secondary bg=faint(secondary) -- the overflow chip's count
x  fg=secondary -- the stack's label
```

```text
Callouts (80x6, 0-based):
1. r0       People -- five, `max: 4`, `md`: one hidden avatar shows itself instead of a `+1` chip; tiles touch, so each pair of caps `▌▐` is the ring between them; status dots are not drawn in a stack; the label two cells after in `secondary`, cut at the end when it does not fit
2. r1-r3    Providers -- three logos at `lg`; with no Unicode logo each falls back to its id's initials
3. r4       Repositories -- five squares, `max: 3`, `sm`: three tiles and a `+2` chip, then the label
4. r5       Pictures -- `xs`, `max: 2`: a picture cannot be drawn in cells, so `Ada`'s shows her initials; `xs` tiles have no caps, so one blank cell is the ring
```

At 40 columns:

```wireframe 40x6 id=default-40
▐ AD ▌▐ GR ▌▐ LI ▌▐ EV ▌▐ BE ▌  5 revie…
▗▄▄▄▄▖▗▄▄▄▄▖▗▄▄▄▄▖
▐ AN ▌▐ OP ▌▐ LL ▌
▝▀▀▀▀▘▝▀▀▀▀▘▝▀▀▀▀▘
▐in▌▐we▌▐ap▌▐+2▌  acme/infra - 5 repos
AD EV +2  9 watching
```

```text
── chars ──
▐ AD ▌▐ GR ▌▐ LI ▌▐ EV ▌▐ BE ▌  5 revie…
▗▄▄▄▄▖▗▄▄▄▄▖▗▄▄▄▄▖
▐ AN ▌▐ OP ▌▐ LL ▌
▝▀▀▀▀▘▝▀▀▀▀▘▝▀▀▀▀▘
▐in▌▐we▌▐ap▌▐+2▌  acme/infra - 5 repos
AD EV +2  9 watching
── style ──
FLLLLFFLLLLFFLLLLFFLLLLFFLLLLF..xxxxxxxx
FFFFFFFFFFFFFFFFFF
FLLLLFFLLLLFFLLLLF
FFFFFFFFFFFFFFFFFF
FQQFFQQFFQQFFCCF..xxxxxxxxxxxxxxxxxxxx
LL.LL.CC..xxxxxxxxxx
── legend ──
.  default
F  fg=faint(secondary) -- the tile's half blocks, in its fill colour
L  fg=primary bg=faint(secondary) bold -- a circle's initials on the fill
Q  fg=primary bg=faint(secondary) -- a square's initials, as written
C  fg=secondary bg=faint(secondary) -- the overflow chip's count
x  fg=secondary -- the stack's label
```

```text
Callouts (40x6, 0-based):
1. r0       People -- five, `max: 4`, `md`: one hidden avatar shows itself instead of a `+1` chip; tiles touch, so each pair of caps `▌▐` is the ring between them; status dots are not drawn in a stack; the label two cells after in `secondary`, cut at the end when it does not fit
2. r1-r3    Providers -- three logos at `lg`; with no Unicode logo each falls back to its id's initials
3. r4       Repositories -- five squares, `max: 3`, `sm`: three tiles and a `+2` chip, then the label
4. r5       Pictures -- `xs`, `max: 2`: a picture cannot be drawn in cells, so `Ada`'s shows her initials; `xs` tiles have no caps, so one blank cell is the ring
```

## Open questions

- **Tiles that touch.** The stack draws tiles edge to edge, so each pair of caps `▌▐` stands in for the reference's ring, and one hidden avatar is drawn in place of a `+1` chip. The alternative puts one blank cell between tiles, which reads more clearly and costs a cell per person:

```text
▐AD▌ ▐GR▌ ▐KL▌ ▐MN▌ +2
```
