---
kind: view
status: implemented
wire: avatar
swift: Avatar
page: Data
group: text-and-marks
milestone: 1
cells: drawn
described: true
props:
- blob
- icon
- seed
- size
- status
- text
- variant
---

# Avatar

Stands for someone or something, a person, an agent or a service, as a small block showing its initials or a symbol. It can say with a dot whether that one is around.

TSP reference: `elements/data.md#avatar`.

The view is public: `Avatar(_:icon:)`, with `square(_:)`, `status(_:)` and `controlSize(_:)`. Its DocC page shows how to use it, and this page keeps the rules. A host is also sent the `seed` and the `blob` of a picture, which a program does not set, and the size as `size`.

## Drawing

A tile is the avatar's initials on a fill, between half-block caps in the fill's colour, like a [badge](badge.md). The fill is `faint(secondary)` for everyone: Tessera has no palette of seeded colours, so `seed` draws nothing, and the initials tell people apart.

| Size           | Rows | Drawing                                  |
| -------------- | ---- | ---------------------------------------- |
| `xs`           | 1    | the initials on the fill, no caps        |
| `sm`           | 1    | `▐AD▌`                                   |
| `md` (default) | 1    | `▐ AD ▌`                                 |
| `lg`           | 3    | a quadrant-cornered fill around `▐ AD ▌` |

- **Initials.** The first characters of the first and last words of the name, or the first two of its only word; punctuation and characters that take no cell are skipped, and so are ASCII symbols that would lead a word's initials. A `circle` upper-cases them and draws them bold in `primary`, a `square` draws them as written, not bold. `square(_:)` is an argument and not a style, since a circle is a person or a provider and a square a bot or a repository. That is the only difference between the two: a cell grid has no round corners.
- **Icon.** `icon` replaces the initials with the icon's glyph and a blank cell; an avatar with neither text nor icon draws the `user` icon.
- **Pictures and logos.** A picture (`blob`) cannot be drawn in cells and a provider's logo has no Unicode glyph, so both show the initials of the name or id. The kind draws no image.
- **Status.** A mark in the cell right after the tile, on the middle row (the bottom row at `lg`), in the tone's role. The mark is the tone's icon from the [icon catalog](../tokens.md#icon-catalog): `✔` success, `✘` error, `⚠` warning, `ℹ` info and `◷` pending. The tones the catalog gives no icon draw a dot, a shape to a tone, so no two statuses read alike without colour: a filled `●` for `accent`, a hollow `○` for `neutral`, a dotted `◌` for `muted` and a `◆` for `user`.
- **Row.** Avatars in a row are centred on the middle row. A row that does not wrap is cut at the view's edge. A tile does not shrink where a row is short of room: it asks for its whole width, and a face given less is cut with no truncation mark.

In monochrome the caps keep their glyphs in the default foreground, and the initials are reversed on the fill, so the tile keeps its shape.

Everything here is text with a foreground and background; `lg` uses the quadrant characters `▗ ▖ ▝ ▘`.

Under the ASCII charset a tile is `[AD]` on one row at every size, with no fill. The status marks are the icon catalog's ASCII forms: `[ok]`, `[!!]`, `[!]`, `(i)` and `[*]`, and the dots are `*`, `o`, `.` and `#`. The blank avatar's icon is `@`.

## States

The catalogue's state `sources` (an icon name outside the list) is a gap: `Avatar(icon:)` cannot hold an unknown name. It draws like the blank avatar in `preview`.

### sizes

At 80 columns:

```wireframe 80x6 id=sizes-80
                  ▗▄▄▄▄▖
AD  ▐AD▌  ▐ AD ▌  ▐ AD ▌
                  ▝▀▀▀▀▘
                  ▗▄▄▄▄▖
ci  ▐ci▌  ▐ ci ▌  ▐ ci ▌
                  ▝▀▀▀▀▘
```

```text
── chars ──
                  ▗▄▄▄▄▖
AD  ▐AD▌  ▐ AD ▌  ▐ AD ▌
                  ▝▀▀▀▀▘
                  ▗▄▄▄▄▖
ci  ▐ci▌  ▐ ci ▌  ▐ ci ▌
                  ▝▀▀▀▀▘
── style ──
..................FFFFFF
LL..FLLF..FLLLLF..FLLLLF
..................FFFFFF
..................FFFFFF
QQ..FQQF..FQQQQF..FQQQQF
..................FFFFFF
── legend ──
.  default
F  fg=faint(secondary) -- the tile's half blocks, in its fill colour
L  fg=primary bg=faint(secondary) bold -- a circle's initials on the fill
Q  fg=primary bg=faint(secondary) -- a square's initials, as written
```

```text
Callouts (80x6, 0-based):
1. r0-r2    Circles -- four sizes of `Ada`, smallest first, `gap: sm`, centred on the middle row: `xs` is the two initials on the fill, `sm` adds half-block caps, `md` (the default) a padding cell inside each cap, `lg` a fill two rows high drawn with quadrant corners
2. r3-r5    Squares -- `ci` at the same sizes: the initials as written and not bold; `help` (the seed) is not drawn
```

At 40 columns:

```wireframe 40x6 id=sizes-40
                  ▗▄▄▄▄▖
AD  ▐AD▌  ▐ AD ▌  ▐ AD ▌
                  ▝▀▀▀▀▘
                  ▗▄▄▄▄▖
ci  ▐ci▌  ▐ ci ▌  ▐ ci ▌
                  ▝▀▀▀▀▘
```

```text
── chars ──
                  ▗▄▄▄▄▖
AD  ▐AD▌  ▐ AD ▌  ▐ AD ▌
                  ▝▀▀▀▀▘
                  ▗▄▄▄▄▖
ci  ▐ci▌  ▐ ci ▌  ▐ ci ▌
                  ▝▀▀▀▀▘
── style ──
..................FFFFFF
LL..FLLF..FLLLLF..FLLLLF
..................FFFFFF
..................FFFFFF
QQ..FQQF..FQQQQF..FQQQQF
..................FFFFFF
── legend ──
.  default
F  fg=faint(secondary) -- the tile's half blocks, in its fill colour
L  fg=primary bg=faint(secondary) bold -- a circle's initials on the fill
Q  fg=primary bg=faint(secondary) -- a square's initials, as written
```

```text
Callouts (40x6, 0-based):
1. r0-r2    Circles -- four sizes of `Ada`, smallest first, `gap: sm`, centred on the middle row: `xs` is the two initials on the fill, `sm` adds half-block caps, `md` (the default) a padding cell inside each cap, `lg` a fill two rows high drawn with quadrant corners
2. r3-r5    Squares -- `ci` at the same sizes: the initials as written and not bold; `help` (the seed) is not drawn
```

### status

At 80 columns:

```wireframe 80x4 id=status-80
▐ GR ▌○  ▐ GR ▌●  ▐ GR ▌ℹ  ▐ GR ▌✔  ▐ GR ▌⚠  ▐ GR ▌✘  ▐ GR ▌◷  ▐ GR ▌◌  ▐ GR ▌◆
         ▗▄▄▄▄▖
▐ ci ▌✔  ▐ k8 ▌
         ▝▀▀▀▀▘✘
```

```text
── chars ──
▐ GR ▌○  ▐ GR ▌●  ▐ GR ▌ℹ  ▐ GR ▌✔  ▐ GR ▌⚠  ▐ GR ▌✘  ▐ GR ▌◷  ▐ GR ▌◌  ▐ GR ▌◆
         ▗▄▄▄▄▖
▐ ci ▌✔  ▐ k8 ▌
         ▝▀▀▀▀▘✘
── style ──
FLLLLFn..FLLLLFa..FLLLLFi..FLLLLFs..FLLLLFw..FLLLLFr..FLLLLFp..FLLLLFm..FLLLLFu
.........FFFFFF
FQQQQFs..FQQQQF
.........FFFFFFr
── legend ──
.  default
F  fg=faint(secondary) -- the tile's half blocks, in its fill colour
L  fg=primary bg=faint(secondary) bold -- a circle's initials on the fill
Q  fg=primary bg=faint(secondary) -- a square's initials, as written
s  fg=success -- status mark
r  fg=error -- status mark
w  fg=warning -- status mark
i  fg=info -- status mark
p  fg=pending -- status mark, pending
n  fg=primary -- status dot, neutral
a  fg=accent -- status dot, accent
m  fg=secondary -- status dot, muted
u  fg=user -- status dot, user
```

The same 80 columns in monochrome (`NO_COLOR`):

```text
── chars ──
▐ GR ▌○  ▐ GR ▌●  ▐ GR ▌ℹ  ▐ GR ▌✔  ▐ GR ▌⚠  ▐ GR ▌✘  ▐ GR ▌◷  ▐ GR ▌◌  ▐ GR ▌◆
         ▗▄▄▄▄▖
▐ ci ▌✔  ▐ k8 ▌
         ▝▀▀▀▀▘✘
── style ──
.RRRR.....RRRR.B...RRRR.....RRRR.....RRRR.....RRRR.....RRRR.....RRRR.D...RRRR

.rrrr.....rrrr

── legend ──
.  default
R  bold reverse -- a circle's initials
r  reverse -- a square's initials or the overflow count
B  bold -- the accent dot
D  dim -- the muted dot
```

```text
Callouts (80x4, 0-based):
1. r0       Status marks -- `Grace` at `md` with a status in each tone: the tone's mark in the cell after the tile, in its role; `neutral` draws a hollow dot, `accent` a filled one, `muted` a dotted one and `user` a diamond; a row that does not wrap is cut at the view's edge
2. r1-r3    Squares with status -- `ci` (`success`) and `k8` at `lg` (`error`), whose dot sits beside the bottom row
```

At 40 columns:

```wireframe 40x4 id=status-40
▐ GR ▌○  ▐ GR ▌●  ▐ GR ▌ℹ  ▐ GR ▌✔  ▐ GR
         ▗▄▄▄▄▖
▐ ci ▌✔  ▐ k8 ▌
         ▝▀▀▀▀▘✘
```

```text
── chars ──
▐ GR ▌○  ▐ GR ▌●  ▐ GR ▌ℹ  ▐ GR ▌✔  ▐ GR
         ▗▄▄▄▄▖
▐ ci ▌✔  ▐ k8 ▌
         ▝▀▀▀▀▘✘
── style ──
FLLLLFn..FLLLLFa..FLLLLFi..FLLLLFs..FLLL
.........FFFFFF
FQQQQFs..FQQQQF
.........FFFFFFr
── legend ──
.  default
F  fg=faint(secondary) -- the tile's half blocks, in its fill colour
L  fg=primary bg=faint(secondary) bold -- a circle's initials on the fill
Q  fg=primary bg=faint(secondary) -- a square's initials, as written
s  fg=success -- status mark
r  fg=error -- status mark
i  fg=info -- status mark
n  fg=primary -- status dot, neutral
a  fg=accent -- status dot, accent
```

```text
Callouts (40x4, 0-based):
1. r0       Status marks -- `Grace` at `md` with a status in each tone: the tone's mark in the cell after the tile, in its role; `neutral` draws a hollow dot, `accent` a filled one, `muted` a dotted one and `user` a diamond; a row that does not wrap is cut at the view's edge
2. r1-r3    Squares with status -- `ci` (`success`) and `k8` at `lg` (`error`), whose dot sits beside the bottom row
```

### preview

At 80 columns:

```wireframe 80x11 id=preview-80
                     ▗▄▄▄▄▖
IM   ▐IM▌   ▐ IM ▌   ▐ IM ▌
                     ▝▀▀▀▀▘
          ▗▄▄▄▄▖
▐ ci ▌✔   ▐ k8 ▌   ▐ ⎇  ▌
          ▝▀▀▀▀▘
▐ GR ▌✔   ▐ GR ▌⚠   ▐ GR ▌✘   ▐ GR ▌◷   ▐ GR ▌ℹ   ▐ GR ▌◌
         ▗▄▄▄▄▖
▐ ◯  ▌   ▐ AN ▌
         ▝▀▀▀▀▘
▐ AD ▌▐ GR ▌▐ LI ▌▐ EV ▌▐ +3 ▌  7 approvers
```

```text
── chars ──
                     ▗▄▄▄▄▖
IM   ▐IM▌   ▐ IM ▌   ▐ IM ▌
                     ▝▀▀▀▀▘
          ▗▄▄▄▄▖
▐ ci ▌✔   ▐ k8 ▌   ▐ ⎇  ▌
          ▝▀▀▀▀▘
▐ GR ▌✔   ▐ GR ▌⚠   ▐ GR ▌✘   ▐ GR ▌◷   ▐ GR ▌ℹ   ▐ GR ▌◌
         ▗▄▄▄▄▖
▐ ◯  ▌   ▐ AN ▌
         ▝▀▀▀▀▘
▐ AD ▌▐ GR ▌▐ LI ▌▐ EV ▌▐ +3 ▌  7 approvers
── style ──
.....................FFFFFF
LL...FLLF...FLLLLF...FLLLLF
.....................FFFFFF
..........FFFFFF
FQQQQFs...FQQQQF...FQQQQF
..........FFFFFF
FLLLLFs...FLLLLFw...FLLLLFr...FLLLLFp...FLLLLFi...FLLLLFm
.........FFFFFF
FQQQQF...FLLLLF
.........FFFFFF
FLLLLFFLLLLFFLLLLFFLLLLFFCCCCF..xxxxxxxxxxx
── legend ──
.  default
F  fg=faint(secondary) -- the tile's half blocks, in its fill colour
L  fg=primary bg=faint(secondary) bold -- a circle's initials on the fill
Q  fg=primary bg=faint(secondary) -- a square's initials, as written
C  fg=secondary bg=faint(secondary) -- the overflow chip's count
s  fg=success -- status mark
r  fg=error -- status mark
w  fg=warning -- status mark
i  fg=info -- status mark
p  fg=pending -- status mark, pending
m  fg=secondary -- status dot, muted
x  fg=secondary -- the stack's label
```

```text
Callouts (80x11, 0-based):
1. r0-r2    Sizes -- every size of `Ivy Moe`, `gap: md` (three cells); the initials are those of its first and last words
2. r3-r5    Squares -- `ci` with `success`, `k8` at `lg`, and `main` with the `branch` icon in place of initials
3. r6       Status marks -- six tones on `Grace`: `success`, `warning`, `error`, `pending` and `info` with their marks, and `muted` with its dotted one; cut at the edge when the row is wider than the view
4. r7-r9    Blank and provider -- an avatar with nothing to show draws the `user` icon; Anthropic's logo has no Unicode glyph, so the tile falls back to the provider id's initials
5. r10      Stack -- seven people, `max: 4`: four tiles and a `+3` chip, then the label
```

At 40 columns:

```wireframe 40x11 id=preview-40
                     ▗▄▄▄▄▖
IM   ▐IM▌   ▐ IM ▌   ▐ IM ▌
                     ▝▀▀▀▀▘
          ▗▄▄▄▄▖
▐ ci ▌✔   ▐ k8 ▌   ▐ ⎇  ▌
          ▝▀▀▀▀▘
▐ GR ▌✔   ▐ GR ▌⚠   ▐ GR ▌✘   ▐ GR ▌◷
         ▗▄▄▄▄▖
▐ ◯  ▌   ▐ AN ▌
         ▝▀▀▀▀▘
▐ AD ▌▐ GR ▌▐ LI ▌▐ EV ▌▐ +3 ▌  7 appro…
```

```text
── chars ──
                     ▗▄▄▄▄▖
IM   ▐IM▌   ▐ IM ▌   ▐ IM ▌
                     ▝▀▀▀▀▘
          ▗▄▄▄▄▖
▐ ci ▌✔   ▐ k8 ▌   ▐ ⎇  ▌
          ▝▀▀▀▀▘
▐ GR ▌✔   ▐ GR ▌⚠   ▐ GR ▌✘   ▐ GR ▌◷
         ▗▄▄▄▄▖
▐ ◯  ▌   ▐ AN ▌
         ▝▀▀▀▀▘
▐ AD ▌▐ GR ▌▐ LI ▌▐ EV ▌▐ +3 ▌  7 appro…
── style ──
.....................FFFFFF
LL...FLLF...FLLLLF...FLLLLF
.....................FFFFFF
..........FFFFFF
FQQQQFs...FQQQQF...FQQQQF
..........FFFFFF
FLLLLFs...FLLLLFw...FLLLLFr...FLLLLFp
.........FFFFFF
FQQQQF...FLLLLF
.........FFFFFF
FLLLLFFLLLLFFLLLLFFLLLLFFCCCCF..xxxxxxxx
── legend ──
.  default
F  fg=faint(secondary) -- the tile's half blocks, in its fill colour
L  fg=primary bg=faint(secondary) bold -- a circle's initials on the fill
Q  fg=primary bg=faint(secondary) -- a square's initials, as written
C  fg=secondary bg=faint(secondary) -- the overflow chip's count
s  fg=success -- status mark
r  fg=error -- status mark
w  fg=warning -- status mark
p  fg=pending -- status mark, pending
x  fg=secondary -- the stack's label
```

```text
Callouts (40x11, 0-based):
1. r0-r2    Sizes -- every size of `Ivy Moe`, `gap: md` (three cells); the initials are those of its first and last words
2. r3-r5    Squares -- `ci` with `success`, `k8` at `lg`, and `main` with the `branch` icon in place of initials
3. r6       Status marks -- six tones on `Grace`: `success`, `warning`, `error`, `pending` and `info` with their marks, and `muted` with its dotted one; cut at the edge when the row is wider than the view
4. r7-r9    Blank and provider -- an avatar with nothing to show draws the `user` icon; Anthropic's logo has no Unicode glyph, so the tile falls back to the provider id's initials
5. r10      Stack -- seven people, `max: 4`: four tiles and a `+3` chip, then the label
```

## Open questions

- **Colour from `seed`.** Every tile is `faint(secondary)`, and the initials tell people apart. The alternative is a palette of eight tints picked by `seed`, closer to the reference's seeded gradient; it needs eight new fill tokens and still reads the same under `NO_COLOR`.
