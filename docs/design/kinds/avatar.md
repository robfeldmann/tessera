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
- **Pictures and logos.** A picture (`blob`) cannot be drawn in cells and a provider's logo has no Unicode glyph, so both show the initials of the name or id. A terminal with an image protocol could draw the picture; that is outside this kind for now.
- **Status.** A glyph in the cell right after the tile, on the middle row (the bottom row at `lg`), in the tone's colour. Each tone has its own glyph so the dot keeps its meaning without colour: `✔` success, `✘` error, `⚠` warning, `ℹ` info, `◌` pending, `●` accent and user, `○` neutral and muted.
- **Row.** Avatars in a row are centred on the middle row. A row that does not wrap is cut at the view's edge.

In monochrome the fill is gone: the caps draw in the text colour and the initials in reverse, so the tile keeps its shape.

Everything here is text with a foreground and background; `lg` uses the quadrant characters `▗ ▖ ▝ ▘`.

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
▐ GR ▌○  ▐ GR ▌●  ▐ GR ▌ℹ  ▐ GR ▌✔  ▐ GR ▌⚠  ▐ GR ▌✘  ▐ GR ▌◌  ▐ GR ▌○  ▐ GR ▌●
         ▗▄▄▄▄▖
▐ ci ▌✔  ▐ k8 ▌
         ▝▀▀▀▀▘✘
```

```text
── chars ──
▐ GR ▌○  ▐ GR ▌●  ▐ GR ▌ℹ  ▐ GR ▌✔  ▐ GR ▌⚠  ▐ GR ▌✘  ▐ GR ▌◌  ▐ GR ▌○  ▐ GR ▌●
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
s  fg=success -- status dot
r  fg=error -- status dot
w  fg=warning -- status dot
i  fg=info -- status dot
a  fg=accent -- status dot
p  fg=secondary -- status dot, pending
n  fg=secondary -- status dot, neutral
m  fg=disabled -- status dot, muted
u  fg=primary -- status dot, user
```

The same 80 columns in monochrome (`NO_COLOR`):

```text
── chars ──
▐ GR ▌○  ▐ GR ▌●  ▐ GR ▌ℹ  ▐ GR ▌✔  ▐ GR ▌⚠  ▐ GR ▌✘  ▐ GR ▌◌  ▐ GR ▌○  ▐ GR ▌●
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
1. r0       Status dots -- `Grace` at `md` with a status in each tone: a glyph in the cell after the tile, in the tone's colour; a row that does not wrap is cut at the view's edge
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
s  fg=success -- status dot
r  fg=error -- status dot
i  fg=info -- status dot
a  fg=accent -- status dot
n  fg=secondary -- status dot, neutral
```

```text
Callouts (40x4, 0-based):
1. r0       Status dots -- `Grace` at `md` with a status in each tone: a glyph in the cell after the tile, in the tone's colour; a row that does not wrap is cut at the view's edge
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
▐ GR ▌✔   ▐ GR ▌⚠   ▐ GR ▌✘   ▐ GR ▌◌   ▐ GR ▌ℹ   ▐ GR ▌○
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
▐ GR ▌✔   ▐ GR ▌⚠   ▐ GR ▌✘   ▐ GR ▌◌   ▐ GR ▌ℹ   ▐ GR ▌○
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
s  fg=success -- status dot
r  fg=error -- status dot
w  fg=warning -- status dot
i  fg=info -- status dot
p  fg=secondary -- status dot, pending
m  fg=disabled -- status dot, muted
x  fg=secondary -- the stack's label
```

```text
Callouts (80x11, 0-based):
1. r0-r2    Sizes -- `Ada Lim` at `xs` to `lg`, `gap: md` (three cells); the initials are the first two non-space characters
2. r3-r5    Squares -- `ci` with `success`, `k8` at `lg`, and `main` with the `branch` icon in place of initials
3. r6       Status dots -- six tones on `Grace`, cut at the edge when the row is wider than the view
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
▐ GR ▌✔   ▐ GR ▌⚠   ▐ GR ▌✘   ▐ GR ▌◌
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
▐ GR ▌✔   ▐ GR ▌⚠   ▐ GR ▌✘   ▐ GR ▌◌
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
s  fg=success -- status dot
r  fg=error -- status dot
w  fg=warning -- status dot
p  fg=secondary -- status dot, pending
x  fg=secondary -- the stack's label
```

```text
Callouts (40x11, 0-based):
1. r0-r2    Sizes -- `Ada Lim` at `xs` to `lg`, `gap: md` (three cells); the initials are the first two non-space characters
2. r3-r5    Squares -- `ci` with `success`, `k8` at `lg`, and `main` with the `branch` icon in place of initials
3. r6       Status dots -- six tones on `Grace`, cut at the edge when the row is wider than the view
4. r7-r9    Blank and provider -- an avatar with nothing to show draws the `user` icon; Anthropic's logo has no Unicode glyph, so the tile falls back to the provider id's initials
5. r10      Stack -- seven people, `max: 4`: four tiles and a `+3` chip, then the label
```
