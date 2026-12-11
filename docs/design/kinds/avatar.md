---
kind: view
status: wireframed
wire: avatar
swift: Avatar
page: Data
group: text-and-marks
milestone: 1
cells: fallback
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

A person's, bot's or provider's mark: initials on a seeded gradient, a tinted squircle tile, an icon or a picture, with a status dot.

TSP reference: `elements/data.md#avatar`.

## Drawing

A tile is the avatar's initials on a fill, between half-block caps in the fill's colour, like a [badge](badge.md). The fill is `faint(secondary)` for everyone: Tessera has no palette of seeded colours, so `seed` draws nothing, and the initials tell people apart.

| Size           | Rows | Drawing                                  |
| -------------- | ---- | ---------------------------------------- |
| `xs`           | 1    | the initials on the fill, no caps        |
| `sm`           | 1    | `▐AD▌`                                   |
| `md` (default) | 1    | `▐ AD ▌`                                 |
| `lg`           | 3    | a quadrant-cornered fill around `▐ AD ▌` |

- **Initials.** The first two characters of `text` that are not spaces; a `circle` upper-cases them and draws them bold in `primary`, a `square` draws them as written, not bold. That is the only difference between the variants: a cell grid has no round corners.
- **Icon.** `icon` replaces the initials with the icon's glyph and a blank cell; an avatar with neither text nor icon draws the `user` icon.
- **Pictures and logos.** A picture (`blob`) cannot be drawn in cells and a provider's logo has no Unicode glyph, so both show the initials of the name or id. The kind draws no image.
- **Status.** A mark in the cell right after the tile, on the middle row (the bottom row at `lg`), in the tone's role. The mark is the tone's icon from the [icon catalog](../tokens.md#icon-catalog): `✔` success, `✘` error, `⚠` warning, `ℹ` info and `◷` pending. The tones with no mark, `neutral`, `accent`, `muted` and `user`, leave the cell blank.
- **Row.** Avatars in a row are centred on the middle row. A row that does not wrap is cut at the view's edge.

In monochrome the caps keep their glyphs in the default foreground, and the initials are reversed on the fill, so the tile keeps its shape.

Everything here is text with a foreground and background; `lg` uses the quadrant characters `▗ ▖ ▝ ▘`.

Under the ASCII charset a tile is `[AD]` on one row at every size, with no fill. The status marks are the icon catalog's ASCII forms: `[ok]`, `[!!]`, `[!]`, `(i)` and `[*]`. The blank avatar's icon is `@`.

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
1. r0-r2    Circles -- `Ada` at `xs`, `sm`, `md` and `lg`, `gap: sm`, centred on the middle row: `xs` is the two initials on the fill, `sm` adds half-block caps, `md` (the default) a padding cell inside each cap, `lg` a fill two rows high drawn with quadrant corners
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
1. r0-r2    Circles -- `Ada` at `xs`, `sm`, `md` and `lg`, `gap: sm`, centred on the middle row: `xs` is the two initials on the fill, `sm` adds half-block caps, `md` (the default) a padding cell inside each cap, `lg` a fill two rows high drawn with quadrant corners
2. r3-r5    Squares -- `ci` at the same sizes: the initials as written and not bold; `help` (the seed) is not drawn
```

### status

At 80 columns:

```wireframe 80x4 id=status-80
▐ GR ▌   ▐ GR ▌   ▐ GR ▌ℹ  ▐ GR ▌✔  ▐ GR ▌⚠  ▐ GR ▌✘  ▐ GR ▌◷  ▐ GR ▌   ▐ GR ▌
         ▗▄▄▄▄▖
▐ ci ▌✔  ▐ k8 ▌
         ▝▀▀▀▀▘✘
```

```text
── chars ──
▐ GR ▌   ▐ GR ▌   ▐ GR ▌ℹ  ▐ GR ▌✔  ▐ GR ▌⚠  ▐ GR ▌✘  ▐ GR ▌◷  ▐ GR ▌   ▐ GR ▌
         ▗▄▄▄▄▖
▐ ci ▌✔  ▐ k8 ▌
         ▝▀▀▀▀▘✘
── style ──
FLLLLF...FLLLLF...FLLLLFi..FLLLLFs..FLLLLFw..FLLLLFr..FLLLLFp..FLLLLF...FLLLLF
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
```

The same 80 columns in monochrome (`NO_COLOR`):

```text
── chars ──
▐ GR ▌   ▐ GR ▌   ▐ GR ▌ℹ  ▐ GR ▌✔  ▐ GR ▌⚠  ▐ GR ▌✘  ▐ GR ▌◷  ▐ GR ▌   ▐ GR ▌
         ▗▄▄▄▄▖
▐ ci ▌✔  ▐ k8 ▌
         ▝▀▀▀▀▘✘
── style ──
.RRRR.....RRRR.....RRRR.....RRRR.....RRRR.....RRRR.....RRRR.....RRRR.....RRRR

.rrrr.....rrrr

── legend ──
.  default
R  bold reverse -- a circle's initials
r  reverse -- a square's initials or the overflow count
```

```text
Callouts (80x4, 0-based):
1. r0       Status marks -- `Grace` at `md` with a status in each tone: the tone's mark in the cell after the tile, in its role; `neutral`, `accent`, `muted` and `user` have no mark and leave the cell blank; a row that does not wrap is cut at the view's edge
2. r1-r3    Squares with status -- `ci` (`success`) and `k8` at `lg` (`error`), whose dot sits beside the bottom row
```

At 40 columns:

```wireframe 40x4 id=status-40
▐ GR ▌   ▐ GR ▌   ▐ GR ▌ℹ  ▐ GR ▌✔  ▐ GR
         ▗▄▄▄▄▖
▐ ci ▌✔  ▐ k8 ▌
         ▝▀▀▀▀▘✘
```

```text
── chars ──
▐ GR ▌   ▐ GR ▌   ▐ GR ▌ℹ  ▐ GR ▌✔  ▐ GR
         ▗▄▄▄▄▖
▐ ci ▌✔  ▐ k8 ▌
         ▝▀▀▀▀▘✘
── style ──
FLLLLF...FLLLLF...FLLLLFi..FLLLLFs..FLLL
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
```

```text
Callouts (40x4, 0-based):
1. r0       Status marks -- `Grace` at `md` with a status in each tone: the tone's mark in the cell after the tile, in its role; `neutral`, `accent`, `muted` and `user` have no mark and leave the cell blank; a row that does not wrap is cut at the view's edge
2. r1-r3    Squares with status -- `ci` (`success`) and `k8` at `lg` (`error`), whose dot sits beside the bottom row
```

### preview

At 80 columns:

```wireframe 80x11 id=preview-80
                     ▗▄▄▄▄▖
AD   ▐AD▌   ▐ AD ▌   ▐ AD ▌
                     ▝▀▀▀▀▘
          ▗▄▄▄▄▖
▐ ci ▌✔   ▐ k8 ▌   ▐ ⎇  ▌
          ▝▀▀▀▀▘
▐ GR ▌✔   ▐ GR ▌⚠   ▐ GR ▌✘   ▐ GR ▌◷   ▐ GR ▌ℹ   ▐ GR ▌
         ▗▄▄▄▄▖
▐ ◯  ▌   ▐ AN ▌
         ▝▀▀▀▀▘
▐ AD ▌▐ GR ▌▐ LI ▌▐ EV ▌▐ +3 ▌  7 reviewers
```

```text
── chars ──
                     ▗▄▄▄▄▖
AD   ▐AD▌   ▐ AD ▌   ▐ AD ▌
                     ▝▀▀▀▀▘
          ▗▄▄▄▄▖
▐ ci ▌✔   ▐ k8 ▌   ▐ ⎇  ▌
          ▝▀▀▀▀▘
▐ GR ▌✔   ▐ GR ▌⚠   ▐ GR ▌✘   ▐ GR ▌◷   ▐ GR ▌ℹ   ▐ GR ▌
         ▗▄▄▄▄▖
▐ ◯  ▌   ▐ AN ▌
         ▝▀▀▀▀▘
▐ AD ▌▐ GR ▌▐ LI ▌▐ EV ▌▐ +3 ▌  7 reviewers
── style ──
.....................FFFFFF
LL...FLLF...FLLLLF...FLLLLF
.....................FFFFFF
..........FFFFFF
FQQQQFs...FQQQQF...FQQQQF
..........FFFFFF
FLLLLFs...FLLLLFw...FLLLLFr...FLLLLFp...FLLLLFi...FLLLLF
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
x  fg=secondary -- the stack's label
```

```text
Callouts (80x11, 0-based):
1. r0-r2    Sizes -- `Ada Lim` at `xs` to `lg`, `gap: md` (three cells); the initials are the first two non-space characters
2. r3-r5    Squares -- `ci` with `success`, `k8` at `lg`, and `main` with the `branch` icon in place of initials
3. r6       Status marks -- six tones on `Grace`: `success`, `warning`, `error`, `pending` and `info` with their marks, and `muted` blank; cut at the edge when the row is wider than the view
4. r7-r9    Blank and provider -- an avatar with nothing to show draws the `user` icon; Anthropic's logo has no Unicode glyph, so the tile falls back to the provider id's initials
5. r10      Stack -- seven people, `max: 4`: four tiles and a `+3` chip, then the label
```

At 40 columns:

```wireframe 40x11 id=preview-40
                     ▗▄▄▄▄▖
AD   ▐AD▌   ▐ AD ▌   ▐ AD ▌
                     ▝▀▀▀▀▘
          ▗▄▄▄▄▖
▐ ci ▌✔   ▐ k8 ▌   ▐ ⎇  ▌
          ▝▀▀▀▀▘
▐ GR ▌✔   ▐ GR ▌⚠   ▐ GR ▌✘   ▐ GR ▌◷
         ▗▄▄▄▄▖
▐ ◯  ▌   ▐ AN ▌
         ▝▀▀▀▀▘
▐ AD ▌▐ GR ▌▐ LI ▌▐ EV ▌▐ +3 ▌  7 revie…
```

```text
── chars ──
                     ▗▄▄▄▄▖
AD   ▐AD▌   ▐ AD ▌   ▐ AD ▌
                     ▝▀▀▀▀▘
          ▗▄▄▄▄▖
▐ ci ▌✔   ▐ k8 ▌   ▐ ⎇  ▌
          ▝▀▀▀▀▘
▐ GR ▌✔   ▐ GR ▌⚠   ▐ GR ▌✘   ▐ GR ▌◷
         ▗▄▄▄▄▖
▐ ◯  ▌   ▐ AN ▌
         ▝▀▀▀▀▘
▐ AD ▌▐ GR ▌▐ LI ▌▐ EV ▌▐ +3 ▌  7 revie…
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
1. r0-r2    Sizes -- `Ada Lim` at `xs` to `lg`, `gap: md` (three cells); the initials are the first two non-space characters
2. r3-r5    Squares -- `ci` with `success`, `k8` at `lg`, and `main` with the `branch` icon in place of initials
3. r6       Status marks -- six tones on `Grace`: `success`, `warning`, `error`, `pending` and `info` with their marks, and `muted` blank; cut at the edge when the row is wider than the view
4. r7-r9    Blank and provider -- an avatar with nothing to show draws the `user` icon; Anthropic's logo has no Unicode glyph, so the tile falls back to the provider id's initials
5. r10      Stack -- seven people, `max: 4`: four tiles and a `+3` chip, then the label
```

## Open questions

- **Marks for the tones with none.** The drawing leaves the status cell blank for `neutral`, `accent`, `muted` and `user`, because the icon catalog gives those tones no mark. The alternative is a dot in each: `●` for `accent` and `user`, `○` for `neutral` and `muted`. Neither dot is in the icon catalog or has an ASCII form, so the alternative needs one. The alternative's status row:

```text
▐ GR ▌○  ▐ GR ▌●  ▐ GR ▌ℹ  ▐ GR ▌✔  ▐ GR ▌⚠  ▐ GR ▌✘  ▐ GR ▌◷  ▐ GR ▌○  ▐ GR ▌●
```

- **Colour from `seed`.** Every tile is `faint(secondary)`, and the initials tell people apart. The alternative is a palette of eight tints picked by `seed`, closer to the reference's seeded gradient; it needs eight new fill tokens and still reads the same under `NO_COLOR`.
