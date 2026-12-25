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

A picture in a box of terminal cells: a photograph beside a report, a plot a program made, a logo. Where the terminal takes pictures it gets the real pixels, elsewhere two pixels share a cell, and where neither can be shown a labelled box holds the place.

TSP reference: `elements/data.md#image`.

The pixels go through the [Kitty graphics substrate](../../spec/phase-3/slice-07-kitty-graphics-protocol.md). Image follows the controlled-widget rule in [Slice 7](../../spec/phase-4/slice-07-catalog-integration.md): the program owns the source.

Owner decision, omp2 review, 2026-10: Image moves to 1.0 and is drawn as omp2 draws it, with Tessera's role names. Sub-cell rasters beyond the half block (braille, sparklines, QR) are post-1.0, as plan 032 step 4.1 classified them. The lines of a [Chart](chart.md), and only those, are drawn in braille dots (owner decision, 2026-12-24).

## Prior art

- **omp2 `Img`.** [Its props](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/img.rs#L94-L119) are a source, a width, a height, `max-rows` and `trim`. Copy them as a path, `.frame` (keys B2, G8), `.maxRows(_:)` (key B8) and `.trim()`. Reject the source as markup: it is display data, declared again on each update (keys D2, A8).
- **Fit.** [omp2's rule](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/img.rs#L40-L65): the row limit narrows the picture so that it keeps its shape. Copy it.
- **Half blocks.** [One cell carries two pixels](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/img.rs#L428-L444), the upper as foreground and the lower as background, and a cell with two clear pixels is skipped. Copy both, and the `#` for ink in ASCII.
- **Load phases.** [omp2 has four](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/img.rs#L67-L74). Copy the enum. Its [placeholder](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/img.rs#L354-L409) stays until the picture is ready; copy the timing and reject its border and `[img: name]` label for the `░` box below.
- **Graphics tiers.** [omp2 chooses among five](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/context.rs#L735-L749) from its context. Copy that the terminal decides and never a prop (key M5); Tessera has two tiers, Kitty and cells.

## API direction

```swift
Image(path: "harbour.png", label: "Gull Quay at high tide")
    .frame(width: 32, height: 16)
    .maxRows(8)
    .trim()
```

`path` names the source. `label` describes the picture in words (owner decision, 2026-10-18); it mirrors SwiftUI's `Image(_:label:)` and is what the box shows when the picture cannot be drawn. `frame` sets the box in cells. `maxRows` limits the height and narrows the width with it. `trim()` cuts clear margins off before the picture is scaled. The modifier names are a proposal, and plan 032 step 16.3 settles them.

The described kind takes `path` or `blob` as its source, `alt` as the label, and `w` and `h` as the size in pixels, from which the shape follows. A `builtin` name belongs to another program's collection of pictures; Tessera has none, so it draws the box with the label.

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

The colours are the picture's data and not Tessera roles, so its cells have no styled grid. Two opaque pixels of different colours draw as `▀` with the lower one as its background.

- **Kitty graphics.** The terminal gets the pixels and the same 32 by 8 cells are left for them, so nothing on the page moves between one terminal and another.
- **Shape.** A cell counts as one pixel wide and two high.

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

Two pictures with `maxRows` 4, side by side:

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

### Loading

Until the picture is ready its box is filled with `░`, with `Loading…` in the middle (owner decision, 2026-10-10). The box has the size the picture will have, or the requested one while that is unknown.

```wireframe 40x8 id=loading-40
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░Loading…░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
```

```text
Callouts (40x8, 0-based):
1. r0-r7 c0-c31 Box -- `image.placeholder`, `border`
2. r3 c12-c19 Text -- `secondary`; chrome, one row
```

```text
── chars ──
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░Loading…░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
── style ──
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
rrrrrrrrrrrrssssssssrrrrrrrrrrrr
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
── legend ──
.  default
r  fg=border -- the box
s  fg=secondary -- the text in it
```

It holds still: there is no spinner.

### Not shown

A picture that could not be read keeps the same box, now with its label, or the name of the file when it has none (owner decision, 2026-10-18). The label is content and wraps, with one `░` cell or more at each edge.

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
1. r0-r7 c0-c31 Box -- the size it had while loading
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

At 80 columns the box is the same.

### Trim

`trim()` cuts the clear rows and columns around the ink away first, so a small mark on a large clear canvas fills its box. The harbour reaches three edges of its own canvas and loses nothing.

## State model

| State       | Owner     | Type                                    | Reset or clamp rule                                                                          |
| ----------- | --------- | --------------------------------------- | -------------------------------------------------------------------------------------------- |
| Source path | Binding   | `String`                                | a new path starts a new load and drops the old bitmap (key D2)                               |
| Label       | Binding   | `String?`                               | the file name stands in when it is nil (key D2)                                              |
| Load phase  | NodeState | `Unloaded`, `Loading`, `Ready`, `Boxed` | `Unloaded` at first and after a path change; see Open questions for who writes it            |
| Bitmap      | NodeState | decoded pixels                          | decoded again when the path changes; losing it loses no data                                 |
| Drawn cells | derived   | cells                                   | worked out at each render from the bitmap, frame, `maxRows` and `trim`, never kept (key D10) |

`Boxed` covers every picture that ends without pixels: a failed read, a failed decode, or a format that Tessera only recognizes. There is no separate failed phase (owner decision, 2026-10-10).

## Key table

None. Image takes no focus and no keys (owner decision, 2026-10-10). Put it in a [Button](button.md) to make it something to press.

## Mouse table

None, for the same reason (owner decision, 2026-10-10). The described kind's `actions` belong to every kind, and a click on a picture runs its `click` action when it has one.

## Sizing

The box that layout reserves is the requested frame, and the picture sits inside it with its shape kept (owner decision, 2026-10-10). Rows use the 64 by 32 pixel harbour.

| Proposal               | Result | Rule                                                                         |
| ---------------------- | ------ | ---------------------------------------------------------------------------- |
| nil x nil              | 64x16  | one cell per pixel column, two pixel rows per cell                           |
| nil x nil, `maxRows` 8 | 32x8   | the height is limited and the width narrows with it                          |
| 32x8 (tight)           | 32x8   | the Anatomy box, filled exactly                                              |
| 32x16                  | 32x16  | the picture fits by width to 32x8; the spare rows stay blank                 |
| 80x8 (over-maximum)    | 80x8   | the picture fits by height to 32x8; the spare columns stay blank             |
| 32 x nil, `maxRows` 4  | 32x4   | 32 columns are reserved and the picture is 16x4 (owner decision, 2026-10-10) |
| 0x0 (under-minimum)    | 0x0    | the proposed box is reserved; the one drawn cell is clipped away             |
| 32x8 (`Boxed`)         | 32x8   | the label wraps at 30 cells, and rows past the box are cut                   |

## Environment

Roles: `border` for the box (`image.placeholder`, [bars and ramps](../tokens.md#bars-and-ramps)); `secondary` for `Loading…`, the label and the `image` icon ([text roles](../tokens.md#text-roles)). Image has no disabled look. The box is a fill and not a frame, so it has no row in the [border](../primitives/border.md) glyph table.

## Primitive dependencies

- [Text](../primitives/text.md): the cells, `Loading…` and the wrapping label.
- [Label](../primitives/label.md#icon-catalog): the optional `image` icon.
- [Kitty graphics](../../spec/phase-3/slice-07-kitty-graphics-protocol.md): pixels in place of cells.

## Requirements

- `image draws two pixel rows per cell with half-block glyphs` (Anatomy)
- `image leaves clear pixels as blank cells inside its box` (Anatomy)
- `image reserves the same cells for Kitty graphics as for half blocks` (Anatomy)
- `image keeps the aspect ratio when it fits the requested box` (Sizing)
- `image narrows its drawn width to fit max-rows and keeps its reserved width` (Small; Sizing; owner decision, 2026-10-10)
- `image trim crops fully transparent margins before sampling` (Trim)
- `image draws a ░ box in border with secondary Loading… text until the phase is Ready` (Loading)
- `image boxed phase draws the label, wrapped within the box, or the file name when there is no label` (Not shown; owner decision, 2026-10-18)
- `image boxed phase ends the last visible label row in an ellipsis when the box cuts it` (Not shown; owner decision, 2026-10-18)
- `image draws the optional image icon before the boxed label` (Not shown; owner decision, 2026-10-18)
- `image takes no focus` (Key table)
- `image draws 16-colour cells as the nearest indexed colour per pixel` (Degradation)
- `image draws ink cells as # and its box as . under the ASCII charset` (Degradation)
- `image without colour draws the labelled box` (Degradation; Open questions)

## Degradation

Follows the [degradation ladder](../tokens.md#degradation-ladder).

- **Kitty graphics missing.** Half blocks, as drawn above.
- **16 colours.** Each pixel takes the nearest indexed colour; the cell keeps its upper pixel as foreground and its lower one as background (owner decision, 2026-10-10).

`NO_COLOR` draws the labelled box, since a picture without its colours is a silhouette at best (see Open questions):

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

ASCII with colour keeps the picture and draws each ink cell as `#` in its own colour, one `#` for one or two pixels of ink:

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

- **Without colour.** Proposed: the labelled box above, because the label says what the picture shows, where ten shades of punctuation only hint at it, and slice 5.3 of the [plan](../../plans/kind-layer.md) asks for it. It changes an owner decision of 2026-10-10. (owner to weigh) The alternative is that decision, density art from the ramp of [bars and ramps](../tokens.md#bars-and-ramps), inverted on a light scheme (owner decision, 2026-10-19):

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

- **Protocol tier (key M5).** The [Kitty graphics slice](../../spec/phase-3/slice-07-kitty-graphics-protocol.md) makes direct Kitty transmission the only protocol, so the tiers are Kitty and cells. Still undecided: how the Kitty tier takes its box from the pixel size of a cell, how a picture clips inside a ScrollView, how the tier shows in snapshots, and what opts into sending it. Blocks `ready`.
- **Who decodes.** Image reads and decodes its path away from the UI thread, so its phase changes outside event handling, which the [state model](../../design.md#state-model-table) forbids. The [plan](../../plans/kind-layer.md) recommends that the program passes PNG bytes for Kitty and, when it has them, decoded pixels for the cells, with the box drawn when it has none; that would move the phase into the program's model. Blocks `ready`.
