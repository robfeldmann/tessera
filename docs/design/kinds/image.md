---
kind: view
status: wireframed
wire: image
swift: Image
page: Data
group: images-and-stand-ins
milestone: 5
cells: fallback
described: true
props:
- actions
- alt
- blob
- builtin
- h
- path
- w
---

# Image

A picture in a box of terminal cells: a photograph beside a report, a plot a program made, a logo. Where the terminal takes pictures it gets the real pixels, elsewhere two pixels share a cell, and where neither can be drawn a labelled box holds the place.

TSP reference: `elements/data.md#image`.

The pixels go through the [Kitty graphics substrate](../../spec/phase-3/slice-07-kitty-graphics-protocol.md). Image follows the controlled-widget rule in [Slice 7](../../spec/phase-4/slice-07-catalog-integration.md): the program owns the picture and hands it over, and the kind reads no file.

Owner decision, omp2 review, 2026-10: Image moves to 1.0 and is drawn as omp2 draws it, with Tessera's role names. Sub-cell rasters beyond the half block (braille, sparklines, QR) are post-1.0, as plan 032 step 4.1 classified them. The lines of a [Chart](chart.md), and only those, are drawn in braille dots (owner decision, 2026-12-24).

## Prior art

- **omp2 `Img`.** [Its props](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/img.rs#L94-L119) are a source, a width, a height, `max-rows` and `trim`. Copy the size as `.frame` (keys B2, G8). Its row limit is a `.frame(maxHeight:)`. Reject the source as markup: it is display data, declared again on each update (keys D2, A8).
- **Fit.** [omp2's rule](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/img.rs#L40-L65): the row limit narrows the picture so that it keeps its shape. Copy it.
- **Half blocks.** [One cell carries two pixels](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/img.rs#L428-L444), the upper as foreground and the lower as background, and a cell with two clear pixels is skipped. Copy both, and the `#` for ink in ASCII.
- **Load phases.** [omp2 has four](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/img.rs#L67-L74), and [a placeholder](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/img.rs#L354-L409) until the picture is ready. Reject both: a view that loads would change its state outside event handling, which the [state model](../../design.md#state-model-table) forbids.
- **Graphics tiers.** [omp2 chooses among five](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/context.rs#L735-L749) from its context. Copy that the terminal decides and never a prop (key M5); Tessera has two tiers, Kitty and cells.

## API direction

```swift
Image(blob: harbour.id, alt: "Gull Quay at high tide") {
  Badge("1 comment")
}
.naturalSize(width: 64, height: 32)
.frame(maxHeight: 8)
```

- **`blob`** is the source: the identifier of data the program has handed over. That data is the bytes of a PNG and, when the program has them, its decoded pixels. How it hands them over is part of the first open question.
- **`alt`** says what the picture shows. It is the name a screen reader speaks and what the box shows.
- **`path`** is the file the picture came from. It is never read; the last part of it stands in for a missing `alt`.
- **`naturalSize`** is the size in pixels, for a program that knows it better than the data does.
- **Children** are drawn over the picture.
- **A `builtin` name** belongs to another program's collection of pictures. Tessera has none, so it draws the box with the label.

The limit on the height is the kind's common `max`. Possible addition, no prop of the kind: `trim`, which cuts clear margins off before scaling.

What is drawn follows from what there is:

| The program passed      | Kitty graphics | Half blocks |
| ----------------------- | -------------- | ----------- |
| the PNG and its pixels  | the picture    | the picture |
| the PNG alone           | the picture    | the box     |
| pixels alone            | the picture    | the picture |
| nothing under that name | the box        | the box     |

## Anatomy

The harbour is 64 by 32 pixels with a clear sky, drawn 32 cells wide.

```wireframe 80x8 id=anatomy-80
    ▄▄▄
    █▄█                  █▄
    ███     ▄█▄    ▄     ███▄
   ▄███▄   █▀█▀█ ▄███▄   █▀▀▀▀
   █████   █▀█▀█ █▄█▄█  ▄█▄▄▄▄▄
███████████████████████  ▀▀▀▀▀
▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀
 ▀▀▄▄▀▀▀▄▄▀▀ ▄█▀▀ ▄█▀  ██▀  ██
```

```text
Callouts (80x8, 0-based):
1. r0-r7 c0-c31 Picture -- 32 by 8 cells, in the picture's own colours
2. r3 c4 Ink -- two pixel rows in one cell: `█` both, `▀` the upper, `▄` the lower
3. r0 c7-c31 Clear pixels -- blank cells; the page shows through
```

The colours are the picture's data and not Tessera roles, so its cells have no styled grid. Two opaque pixels of different colours draw as `▀` with the lower one as its background. A clear pixel keeps the background that is there.

- **Scaling.** Each pixel drawn is the mean of the pixels it stands for, weighted by how opaque they are, so thin lines fade and do not drop out. An enlarged picture repeats its pixels.
- **Partly clear pixels.** A pixel at least half opaque is drawn in its full colour, and any other is clear.
- **Odd heights.** Where the rows of pixels drawn are odd, the last one fills the upper half of its cells and the lower half stays clear.
- **Kitty graphics.** The terminal gets the picture itself and the same 32 by 8 cells are left for them, so nothing on the page moves between one terminal and another. The terminal stretches the picture to those cells, whatever the shape of its font. How it is placed, cut, and removed is in the [Kitty graphics slice](../../spec/phase-3/slice-07-kitty-graphics-protocol.md#placing-a-picture-from-a-view).
- **Clear parts with Kitty graphics.** They show the background of the terminal and not a fill of the page, such as that of a filled card: the picture lies below the backgrounds of cells, so its cells can have none. In half blocks the fill shows through.
- **Shape.** A cell counts as one pixel wide and two high. The size comes from `naturalSize`, else from the data.

## States

### At 40 columns

```wireframe 40x8 id=anatomy-40
    ▄▄▄
    █▄█                  █▄
    ███     ▄█▄    ▄     ███▄
   ▄███▄   █▀█▀█ ▄███▄   █▀▀▀▀
   █████   █▀█▀█ █▄█▄█  ▄█▄▄▄▄▄
███████████████████████  ▀▀▀▀▀
▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀
 ▀▀▄▄▀▀▀▄▄▀▀ ▄█▀▀ ▄█▀  ██▀  ██
```

```text
Callouts (40x8, 0-based):
1. r0-r7 c0-c31 Picture -- it fits, so it stays the same size; a wider one narrows to 40
```

### Small

Two pictures in a frame at most 4 rows high, side by side:

```wireframe 40x4 id=small-40
  █▄        ▄       █▄        ▄
  ██ ▄█▄ ▄▄ ██▄     ██ ▄█▄ ▄▄ ██▄
▄███▄██████▄▀██   ▄███▄██████▄▀██
▀█████▀█▀█▀▄▄ ▄   ▀█████▀█▀█▀▄▄ ▄
```

```text
Callouts (40x4, 0-based):
1. r0-r3 c0-c15 First -- narrowed to 16 cells to keep its shape
2. r0-r3 c18-c33 Second -- the same
```

The floor is one cell: a box with no room for the picture still draws one.

### Children

Children are a column over the picture that starts in its upper left corner; it is as high as the picture and as wide as the place reserved for it. A child's cells take the place of the picture's; where it draws nothing the picture shows. Here a [Badge](badge.md):

```wireframe 40x8 id=children-40
▐1 comment▌
    █▄█                  █▄
    ███     ▄█▄    ▄     ███▄
   ▄███▄   █▀█▀█ ▄███▄   █▀▀▀▀
   █████   █▀█▀█ █▄█▄█  ▄█▄▄▄▄▄
███████████████████████  ▀▀▀▀▀
▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀
 ▀▀▄▄▀▀▀▄▄▀▀ ▄█▀▀ ▄█▀  ██▀  ██
```

```text
Callouts (40x8, 0-based):
1. r0 c0-c10 Child -- a badge over the picture, with its own fill
2. r1-r7 c0-c31 Picture -- as without the child; the size stays that of the picture
```

- **Kitty graphics.** The picture lies below the text and its background, so a child's fill covers it there as well. Around the letters of a child without a fill the picture shows.
- **The box.** Children are drawn over it in the same place, and the label keeps to the rows they leave free.
- **Room.** Children do not make the picture larger. What passes its edge is cut.

### Not shown

A picture that cannot be drawn leaves a box of the same size filled with `░`, with its `alt` in the middle, else the last part of `path`, else `Image` (owner decision, 2026-10-18). The label is content and wraps, with one `░` cell or more at each edge.

```wireframe 40x8 id=boxed-40
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░[img] Gull Quay at high░░░░░
░░░░tide, with the lamp lit░░░░░
░░░░░░and one boat tied up░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
```

```text
Callouts (40x8, 0-based):
1. r0-r7 c0-c31 Box -- the size the picture would have: `image.placeholder`, `border`
2. r2 c4-c8 Icon -- optional, the `image` icon in its Unicode form, `secondary`
3. r2-r4 c4-c27 Label -- `secondary`; content, wraps in the middle rows
```

```text
── chars ──
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░[img] Gull Quay at high░░░░░
░░░░tide, with the lamp lit░░░░░
░░░░░░and one boat tied up░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
── style ──
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
rrrrsssss.ssss.ssss.ss.ssssrrrrr
rrrrsssss.ssss.sss.ssss.sssrrrrr
rrrrrrsss.sss.ssss.ssss.ssrrrrrr
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
── legend ──
.  default
r  fg=border -- the box
s  fg=secondary -- the icon and the label
```

> Wrap exception (rule 1): a label longer than the box ends its last row in `…`, because the box has the picture's height and must not push the page.

At 80 columns the box is the same. With no size known it is one row: the label with one `░` at each side.

```wireframe 40x1 id=unsized-40
░Gull Quay at high tide░
```

```text
Callouts (40x1, 0-based):
1. r0 c1-c22 Label -- `alt`; wraps at the width it is given, and the box grows with it
```

```text
── chars ──
░Gull Quay at high tide░
── style ──
rssss.ssss.ss.ssss.ssssr
── legend ──
.  default
r  fg=border -- the box
s  fg=secondary -- the label
```

## State model

| State         | Owner   | Type                                                         | Reset or clamp rule                                                         |
| ------------- | ------- | ------------------------------------------------------------ | --------------------------------------------------------------------------- |
| picture       | program | PNG bytes, decoded pixels, or both, under the name in `blob` | redrawn when the program replaces it; the box while there is none           |
| `alt`, `path` | program | `String?`                                                    | redrawn with each update                                                    |
| `naturalSize` | program | width and height in pixels, either may be missing            | a missing one follows from the other and the data                           |
| drawn cells   | derived | cells                                                        | worked out at each render from the pixels and the box, never kept (key D10) |

The view holds nothing of its own. A program that is still fetching a picture shows the box, or a [Skeleton](skeleton.md) in its place, and passes the picture when it has it.

## Key table

None. Image takes no focus and no keys (owner decision, 2026-10-10). Put it in a [Button](button.md) to make it something to press.

## Mouse table

The region is the callout of `anatomy-80`; the box counts the same.

| Event | Region  | Precondition            | Effect                   | Consumed |
| ----- | ------- | ----------------------- | ------------------------ | -------- |
| click | Picture | it has a `click` action | runs that action         | yes      |
| click | Picture | it has none             | nothing                  | no       |
| click | Child   | the child takes it      | as the child's page says | yes      |

There is no viewer that enlarges a picture. In cells it would show the same coarse pixels again, so a program that wants one gives the picture a `click` action and a page of its own.

## Sizing

The box that layout reserves is the requested frame, and the picture sits inside it with its shape kept (owner decision, 2026-10-10). Rows use the 64 by 32 pixel harbour.

| Proposal                  | Result | Rule                                                                         |
| ------------------------- | ------ | ---------------------------------------------------------------------------- |
| nil x nil                 | 64x16  | one cell per pixel column, two pixel rows per cell                           |
| nil x nil, at most 8 high | 32x8   | the height is limited and the width narrows with it                          |
| 32x8 (tight)              | 32x8   | the Anatomy box, filled exactly                                              |
| 32x16                     | 32x16  | the picture fits by width to 32x8; the spare rows stay blank                 |
| 80x8 (over-maximum)       | 80x8   | the picture fits by height to 32x8; the spare columns stay blank             |
| 32 x nil, at most 4 high  | 32x4   | 32 columns are reserved and the picture is 16x4 (owner decision, 2026-10-10) |
| 0x0 (under-minimum)       | 0x0    | the proposed box is reserved; the one drawn cell is clipped away             |
| 32x8 (the box)            | 32x8   | the label wraps at 30 cells, and rows past the box are cut                   |

## Environment

Roles: `border` for the box (`image.placeholder`, [bars and ramps](../tokens.md#bars-and-ramps)); `secondary` for the label and the `image` icon ([text roles](../tokens.md#text-roles)). Image has no disabled look: in disabled content, and on a page dimmed below a layer, the picture keeps its own colours, in half blocks as with Kitty graphics. A child's fill over it stays a fill there, while the child's text takes the disabled colour. The box is a fill and not a frame, so it has no row in the [border](../primitives/border.md) glyph table.

## Primitive dependencies

- [Text](../primitives/text.md): the cells and the wrapping label.
- [Label](../primitives/label.md#icon-catalog): the optional `image` icon.
- [Kitty graphics](../../spec/phase-3/slice-07-kitty-graphics-protocol.md): pixels in place of cells.

## Requirements

- `image draws two pixel rows per cell with half-block glyphs` (Anatomy)
- `image leaves clear pixels as blank cells inside its box` (Anatomy)
- `image reserves the same cells for Kitty graphics as for half blocks` (Anatomy)
- `image keeps the aspect ratio when it fits the requested box` (Sizing)
- `image narrows its drawn width to fit a height limit and keeps its reserved width` (Small; Sizing; owner decision, 2026-10-10)
- `image draws the box on half blocks when it was given a PNG without pixels` (API direction)
- `image draws children over the picture without changing its size` (Children)
- `image runs its click action` (Mouse table)
- `image keeps one placement in the frame with a child in its upper left corner` (Children)
- `image box draws alt, wrapped within the box, or the file name when there is no alt` (Not shown; owner decision, 2026-10-18)
- `image box ends the last visible label row in an ellipsis when the box cuts it` (Not shown; owner decision, 2026-10-18)
- `image draws the optional image icon before the label in the box` (Not shown; owner decision, 2026-10-18)
- `image keeps its colours, and the fill of a child, on a dimmed page and in disabled content` (Environment)
- `image takes no focus` (Key table)
- `image draws 16-colour cells as the nearest indexed colour per pixel` (Degradation)
- `image draws ink cells as # and its box as . under the ASCII charset` (Degradation)
- `image without colour draws the labelled box` (Degradation; Open questions)

## Degradation

Follows the [degradation ladder](../tokens.md#degradation-ladder).

- **Kitty graphics missing.** Half blocks, as drawn above.
- **16 colours.** Each pixel takes the nearest indexed colour; the cell keeps its upper pixel as foreground and its lower one as background (owner decision, 2026-10-10).

`NO_COLOR` draws the labelled box, which needs no pixels (see Open questions):

```wireframe 40x8 id=mono-40
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░Gull Quay at high tide░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
```

```text
Callouts (40x8, 0-based):
1. r3 c5-c26 Label -- plain; the box is dim
```

ASCII with colour keeps the picture and draws each ink cell as `#`, one `#` for one or two pixels of ink. It has the colour of its pixel, or the mean of the two:

```text standalone
── chars ──
    ###
    ###                  ##
    ###     ###    #     ####
   #####   ##### #####   #####
   #####   ##### #####  #######
#######################  #####
#######################
 ########### #### ###  ###  ##
── style ──
....ppp
....ppp..................pp
....ppp.....ppp....p.....pppp
...ppppp...ppppp.ppppp...ppppp
...ppppp...ppppp.ppppp..ppppppp
ppppppppppppppppppppppp..ppppp
ppppppppppppppppppppppp
.ppppppppppp.pppp.ppp..ppp..pp
── legend ──
.  default
p  fg=primary -- ink, here in one role; on the screen in the picture's colours
```

ASCII without colour, or a picture that cannot be read, draws the box in `.`, the lightest glyph, so that the label stands out (owner decision, 2026-10-18):

```wireframe 40x8 id=ascii-box-40
................................
................................
................................
.....Gull Quay at high tide.....
................................
................................
................................
................................
```

```text
Callouts (40x8, 0-based):
1. r3 c5-c26 Label -- unchanged
```

## Open questions

- **Who decodes.** Proposed: the program passes the bytes of the PNG and, when it has them, the decoded pixels, as the [plan](../../plans/kind-layer.md) recommends. A terminal with Kitty graphics reads the PNG itself, and Tessera gains no dependency. Its price: a PNG alone shows as the box in every other terminal. The box with `Loading…` (owner decision, 2026-10-10) goes with it, because the view then loads nothing. (owner to weigh) The alternative is that Tessera decodes PNG itself. Every PNG then draws everywhere, at the price of a decoder as a dependency or one for each platform, and `Loading…` returns while it works. The answer also settles how a program hands the data over under its `blob` name. Blocks `ready`.
- **Without colour.** Proposed: the labelled box above, because density art needs decoded pixels, which many programs will not have, while every picture can have a label. It changes the owner decision of 2026-10-10. (owner to weigh) The alternative keeps that decision: density art from the ramp of [bars and ramps](../tokens.md#bars-and-ramps), inverted on a light scheme (owner decision, 2026-10-19), and the box where there are no pixels:

```text standalone
── chars ──
    ===
    @=@                  *-
    @@@     -+-    -     ***-
   =@@@=   +-+-+ -+++-   *----
   @@@@@   +-+-+ +-+-+  -*-----
=======================  -----
:::::::::::::::::::::::
 ::::::::::: :-:: :-:  --:  --
── style ──
....ppp
....ppp..................pp
....ppp.....ppp....p.....pppp
...ppppp...ppppp.ppppp...ppppp
...ppppp...ppppp.ppppp..ppppppp
ppppppppppppppppppppppp..ppppp
ppppppppppppppppppppppp
.ppppppppppp.pppp.ppp..ppp..pp
── legend ──
.  default
p  fg=primary -- ink whose density stands for the brightness of the cell
```

Other pages follow the answer and are left as they are until then:

- **The box:** in the [tokens](../tokens.md) the rows for `image.ramp` and for Image without colour go, with the paragraph on the ramp and the requirement `image density ramp inverts on a light scheme`. [Terminal capabilities](../../spec/phase-3/slice-06-terminal-capability-detection.md) then has no reason to ask for the background under `NO_COLOR`.
- **Density art:** the drawing for `NO_COLOR` and the requirement for it change on this page, and so do the tiles without colour on the page of [Attachment](attachment.md).
