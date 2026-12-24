---
kind: view
status: wireframed
wire: carousel
swift: Carousel
page: Data
group: data
milestone: 4
cells: fallback
described: true
props:
- h
- index
- loop
- variant
---

# Carousel

Slides on a track that slides sideways: a peek and counter, arrows and dots, or a filmstrip.

TSP reference: `elements/data.md#carousel`.

Use a carousel for a handful of things of one kind that the user flips through: the pictures a run made, a set of charts, some designs to pick from. More than a dozen, or things to compare, belong in a [`List`](list.md) or a [`Table`](table.md).

## Anatomy

One slide shows at a time, always `h` rows tall, so a move never shifts the page under it. The row under the slide says where the user is.

- **Slides.** A picture fills its slide from edge to edge. Any other slide stands in a ring in `border`, with a blank column inside it, so its edge shows where it stops and where the next one begins; without the ring only a gap would say that the words at the right are another slide. (owner to weigh) A [`Card`](card.md) keeps its own ring and gets no second one. In these drawings a picture is a field of `░` with its `alt`; the real one is its pixels, as [`Image`](image.md) draws them.
- **`peek`** (the default): the slide takes 84% of the width, two columns stay blank, and the near edge of the next slide fills the rest, all of it in `disabled`. On the last slide the one before shows its far edge at the left. The caption row under it holds the slide's title, the count and the two arrows, one cell apart, as on a [`Pager`](pager.md).
- **`arrows`:** the slide with `‹` and `›` beside it, halfway down, each in a column of its own with a blank to the slide. Dots centred under it, `●` in `accent` for the slide shown and `○` for the others. Dots that would not fit in the slide's width give way to the count, `17 / 40`.
- **`strip`:** the slide at the full width, and a row of tiles under it with every slide's title, all as wide as the longest. The current tile is `solid(accent)`. Small pictures in the tiles would take three rows more, and 16 by 6 pixels show a colour and not a shape. (owner to weigh) When the titles do not all fit, every tile shows its number instead, since titles cut short look alike; when the numbers do not fit, the tiles around the current one show, with it in the middle where it can be and `…` where more follow.
- **Title.** A slide's `title`, else a picture's `alt`. A slide with neither leaves the caption row's left blank, and its tile shows its number.
- **Ends.** Without `loop` the arrow at an end is in `disabled` in `peek`, and blank in `arrows`. With `loop` both arrows always show, and the last slide moves on to the first.
- **Focus.** The part that says where the user is turns to `focus`, bold: the count and the current dot underlined, and the caps of the current tile. The slide itself never changes.
- **Moving** takes one frame. The reference glides; a track that slides by whole cells flickers more than it explains. (owner to weigh)

## State model

| State    | Owner   | Type           | Reset or clamp rule                                                                                                 |
| -------- | ------- | -------------- | ------------------------------------------------------------------------------------------------------------------- |
| `index`  | program | a whole number | held within the slides as drawn; past the last shows the last                                                       |
| position | view    | a whole number | starts at `index`; a move by the user sets it; a change of `index` replaces it; held within the slides when some go |
| focused  | library | `Bool`         | a carousel of one slide, or one that nobody listens to, takes no focus                                              |

Slides that are not shown keep their state, such as the place a list in them was scrolled to.

## States

### carousel

A `peek` with `h` of 200 pixels on its second slide, an `arrows` that loops with `h` of 10 lines on its last, and a `strip` with `h` of 40 characters on its first.

```wireframe 80x46 id=carousel-80 waits=image
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  ╭──────────
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │ Release n
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │ • faster
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ Chart ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  ╰──────────
screenshot-2.png                                                      2 / 3  ‹ ›

  ╭──────────────────────────────────────────────────────────────────────────╮
  │ Release notes                                                            │
  │                                                                          │
  │ • faster sync                                                            │
  │                                                                          │
‹ │                                                                          │ ›
  │                                                                          │
  │                                                                          │
  │                                                                          │
  ╰──────────────────────────────────────────────────────────────────────────╯
                                     ○ ○ ●

░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ Mountain ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
▐frame-1.png▌  2
```

```text
── chars ──
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  ╭──────────
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │ Release n
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │ • faster
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ Chart ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  ╰──────────
screenshot-2.png                                                      2 / 3  ‹ ›

  ╭──────────────────────────────────────────────────────────────────────────╮
  │ Release notes                                                            │
  │                                                                          │
  │ • faster sync                                                            │
  │                                                                          │
‹ │                                                                          │ ›
  │                                                                          │
  │                                                                          │
  │                                                                          │
  ╰──────────────────────────────────────────────────────────────────────────╯
                                     ○ ○ ●

░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ Mountain ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
▐frame-1.png▌  2
── style ──
ggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg..kkkkkkkkkkk
ggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg..k.kkkkkkk.k
ggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg..k
ggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg..k.k.kkkkkk
ggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg..k
gggggggggggggggggggggggggggggg.ddddd.gggggggggggggggggggggggggggggg..k
ggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg..k
ggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg..k
ggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg..k
ggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg..k
ggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg..kkkkkkkkkkk
......................................................................d.d.d..A.A

..bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
..b.HHHHHHHHHHHHH............................................................b
..b..........................................................................b
..b..........................................................................b
..b..........................................................................b
A.b..........................................................................b.A
..b..........................................................................b
..b..........................................................................b
..b..........................................................................b
..bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
.....................................d.d.q

gggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg
gggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg
gggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg
gggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg
gggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg
gggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg
gggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg
gggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg
gggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg
gggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg
ggggggggggggggggggggggggggggggggggg.dddddddd.ggggggggggggggggggggggggggggggggggg
gggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg
gggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg
gggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg
gggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg
gggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg
gggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg
gggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg
gggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg
gggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg
qPPPPPPPPPPPq..d
── legend ──
.  default
H  fg=primary bold underline -- a heading
d  fg=secondary -- the count, a dot, a tile, a picture's name
b  fg=border -- a ring
g  fg=border -- the picture, drawn here as `░`
k  fg=disabled -- the slide that peeks in
A  fg=primary -- an arrow that can move
q  fg=accent -- the current dot, the caps of the current tile
P  fg=contrast bg=accent bold -- the current tile, `solid(accent)`
```

```wireframe 40x46 id=carousel-40 waits=image
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  ╭───
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │ Re
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │ •
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │
░░░░░░░░░░░░░ Chart ░░░░░░░░░░░░░░  │
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  ╰───
screenshot-2.png              2 / 3  ‹ ›

  ╭──────────────────────────────────╮
  │ Release notes                    │
  │                                  │
  │ • faster sync                    │
  │                                  │
‹ │                                  │ ›
  │                                  │
  │                                  │
  │                                  │
  ╰──────────────────────────────────╯
                 ○ ○ ●

░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░ Mountain ░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
▐frame-1.png▌  2
```

```wireframe 120x46 id=carousel-120 waits=image
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  ╭────────────────
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │ Release notes
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │ • faster sync
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ Chart ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  │
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░  ╰────────────────
screenshot-2.png                                                                                              2 / 3  ‹ ›

  ╭──────────────────────────────────────────────────────────────────────────────────────────────────────────────────╮
  │ Release notes                                                                                                    │
  │                                                                                                                  │
  │ • faster sync                                                                                                    │
  │                                                                                                                  │
‹ │                                                                                                                  │ ›
  │                                                                                                                  │
  │                                                                                                                  │
  │                                                                                                                  │
  ╰──────────────────────────────────────────────────────────────────────────────────────────────────────────────────╯
                                                         ○ ○ ●

░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ Mountain ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
▐frame-1.png▌  2
```

### preview

The three looks over slides of text without titles, on the second.

```wireframe 80x26 id=preview-80
╭─────────────────────────────────────────────────────────────────╮  ╭──────────
│ Slide 2                                                         │  │ Slide 3
│                                                                 │  │
│ Some release notes.                                             │  │ Some rele
│                                                                 │  │
│                                                                 │  │
╰─────────────────────────────────────────────────────────────────╯  ╰──────────
                                                                      2 / 3  ‹ ›

  ╭──────────────────────────────────────────────────────────────────────────╮
  │ Slide 2                                                                  │
  │                                                                          │
‹ │ Some release notes.                                                      │ ›
  │                                                                          │
  │                                                                          │
  ╰──────────────────────────────────────────────────────────────────────────╯
                                     ○ ● ○

╭──────────────────────────────────────────────────────────────────────────────╮
│ Slide 2                                                                      │
│                                                                              │
│ Some release notes.                                                          │
│                                                                              │
│                                                                              │
╰──────────────────────────────────────────────────────────────────────────────╯
 1  ▐2▌  3
```

```text
── chars ──
╭─────────────────────────────────────────────────────────────────╮  ╭──────────
│ Slide 2                                                         │  │ Slide 3
│                                                                 │  │
│ Some release notes.                                             │  │ Some rele
│                                                                 │  │
│                                                                 │  │
╰─────────────────────────────────────────────────────────────────╯  ╰──────────
                                                                      2 / 3  ‹ ›

  ╭──────────────────────────────────────────────────────────────────────────╮
  │ Slide 2                                                                  │
  │                                                                          │
‹ │ Some release notes.                                                      │ ›
  │                                                                          │
  │                                                                          │
  ╰──────────────────────────────────────────────────────────────────────────╯
                                     ○ ● ○

╭──────────────────────────────────────────────────────────────────────────────╮
│ Slide 2                                                                      │
│                                                                              │
│ Some release notes.                                                          │
│                                                                              │
│                                                                              │
╰──────────────────────────────────────────────────────────────────────────────╯
 1  ▐2▌  3
── style ──
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb..kkkkkkkkkkk
b.HHHHHHH.........................................................b..k.kkkkk.k
b.................................................................b..k
b.................................................................b..k.kkkk.kkkk
b.................................................................b..k
b.................................................................b..k
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb..kkkkkkkkkkk
......................................................................d.d.d..A.A

..bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
..b.HHHHHHH..................................................................b
..b..........................................................................b
A.b..........................................................................b.A
..b..........................................................................b
..b..........................................................................b
..bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
.....................................d.q.d

bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
b.HHHHHHH......................................................................b
b..............................................................................b
b..............................................................................b
b..............................................................................b
b..............................................................................b
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
.d..qPq..d
── legend ──
.  default
H  fg=primary bold underline -- a heading
d  fg=secondary -- the count, a dot, a tile, a picture's name
b  fg=border -- a ring
k  fg=disabled -- the slide that peeks in
A  fg=primary -- an arrow that can move
q  fg=accent -- the current dot, the caps of the current tile
P  fg=contrast bg=accent bold -- the current tile, `solid(accent)`
```

```wireframe 40x26 id=preview-40
╭────────────────────────────────╮  ╭───
│ Slide 2                        │  │ Sl
│                                │  │
│ Some release notes.            │  │ So
│                                │  │
│                                │  │
╰────────────────────────────────╯  ╰───
                              2 / 3  ‹ ›

  ╭──────────────────────────────────╮
  │ Slide 2                          │
  │                                  │
‹ │ Some release notes.              │ ›
  │                                  │
  │                                  │
  ╰──────────────────────────────────╯
                 ○ ● ○

╭──────────────────────────────────────╮
│ Slide 2                              │
│                                      │
│ Some release notes.                  │
│                                      │
│                                      │
╰──────────────────────────────────────╯
 1  ▐2▌  3
```

```wireframe 120x26 id=preview-120
╭───────────────────────────────────────────────────────────────────────────────────────────────────╮  ╭────────────────
│ Slide 2                                                                                           │  │ Slide 3
│                                                                                                   │  │
│ Some release notes.                                                                               │  │ Some release no
│                                                                                                   │  │
│                                                                                                   │  │
╰───────────────────────────────────────────────────────────────────────────────────────────────────╯  ╰────────────────
                                                                                                              2 / 3  ‹ ›

  ╭──────────────────────────────────────────────────────────────────────────────────────────────────────────────────╮
  │ Slide 2                                                                                                          │
  │                                                                                                                  │
‹ │ Some release notes.                                                                                              │ ›
  │                                                                                                                  │
  │                                                                                                                  │
  ╰──────────────────────────────────────────────────────────────────────────────────────────────────────────────────╯
                                                         ○ ● ○

╭──────────────────────────────────────────────────────────────────────────────────────────────────────────────────────╮
│ Slide 2                                                                                                              │
│                                                                                                                      │
│ Some release notes.                                                                                                  │
│                                                                                                                      │
│                                                                                                                      │
╰──────────────────────────────────────────────────────────────────────────────────────────────────────────────────────╯
 1  ▐2▌  3
```

### First and last

The first and the last slide without `loop`. On the last, the slide before it shows its far edge.

```wireframe 40x8 id=first-peek-40
╭────────────────────────────────╮  ╭───
│ Slide 1                        │  │ Sl
│                                │  │
│ Some release notes.            │  │ So
│                                │  │
│                                │  │
╰────────────────────────────────╯  ╰───
                              1 / 3  ‹ ›
```

```wireframe 40x8 id=last-peek-40
───╮  ╭────────────────────────────────╮
   │  │ Slide 3                        │
   │  │                                │
   │  │ Some release notes.            │
   │  │                                │
   │  │                                │
───╯  ╰────────────────────────────────╯
                              3 / 3  ‹ ›
```

```text
── chars ──
───╮  ╭────────────────────────────────╮
   │  │ Slide 3                        │
   │  │                                │
   │  │ Some release notes.            │
   │  │                                │
   │  │                                │
───╯  ╰────────────────────────────────╯
                              3 / 3  ‹ ›
── style ──
kkkk..bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
...k..b.HHHHHHH........................b
...k..b................................b
...k..b................................b
...k..b................................b
...k..b................................b
kkkk..bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
..............................d.d.d..A.x
── legend ──
.  default
H  fg=primary bold underline -- a heading
d  fg=secondary -- the count, a dot, a tile, a picture's name
b  fg=border -- a ring
k  fg=disabled -- the slide that peeks in
A  fg=primary -- an arrow that can move
x  fg=disabled -- an arrow at an end
```

```wireframe 40x8 id=first-arrows-40
  ╭──────────────────────────────────╮
  │ Slide 1                          │
  │                                  │
  │ Some release notes.              │ ›
  │                                  │
  │                                  │
  ╰──────────────────────────────────╯
                 ● ○ ○
```

```wireframe 40x8 id=last-arrows-40
  ╭──────────────────────────────────╮
  │ Slide 3                          │
  │                                  │
‹ │ Some release notes.              │
  │                                  │
  │                                  │
  ╰──────────────────────────────────╯
                 ○ ○ ●
```

### Looping

The last slide with `loop`: both arrows are live. The slide before still peeks in, so the picture of the track does not depend on `loop`.

```wireframe 40x8 id=loop-peek-40
───╮  ╭────────────────────────────────╮
   │  │ Slide 3                        │
   │  │                                │
   │  │ Some release notes.            │
   │  │                                │
   │  │                                │
───╯  ╰────────────────────────────────╯
                              3 / 3  ‹ ›
```

```wireframe 40x8 id=loop-arrows-40
  ╭──────────────────────────────────╮
  │ Slide 3                          │
  │                                  │
‹ │ Some release notes.              │ ›
  │                                  │
  │                                  │
  ╰──────────────────────────────────╯
                 ○ ○ ●
```

### Focused

```wireframe 40x26 id=focused-40
╭────────────────────────────────╮  ╭───
│ Slide 2                        │  │ Sl
│                                │  │
│ Some release notes.            │  │ So
│                                │  │
│                                │  │
╰────────────────────────────────╯  ╰───
                              2 / 3  ‹ ›

  ╭──────────────────────────────────╮
  │ Slide 2                          │
  │                                  │
‹ │ Some release notes.              │ ›
  │                                  │
  │                                  │
  ╰──────────────────────────────────╯
                 ○ ● ○

╭──────────────────────────────────────╮
│ Slide 2                              │
│                                      │
│ Some release notes.                  │
│                                      │
│                                      │
╰──────────────────────────────────────╯
 1  ▐2▌  3
```

```text
── chars ──
╭────────────────────────────────╮  ╭───
│ Slide 2                        │  │ Sl
│                                │  │
│ Some release notes.            │  │ So
│                                │  │
│                                │  │
╰────────────────────────────────╯  ╰───
                              2 / 3  ‹ ›

  ╭──────────────────────────────────╮
  │ Slide 2                          │
  │                                  │
‹ │ Some release notes.              │ ›
  │                                  │
  │                                  │
  ╰──────────────────────────────────╯
                 ○ ● ○

╭──────────────────────────────────────╮
│ Slide 2                              │
│                                      │
│ Some release notes.                  │
│                                      │
│                                      │
╰──────────────────────────────────────╯
 1  ▐2▌  3
── style ──
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb..kkkk
b.HHHHHHH........................b..k.kk
b................................b..k
b................................b..k.kk
b................................b..k
b................................b..k
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb..kkkk
..............................FFFFF..A.A

..bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
..b.HHHHHHH..........................b
..b..................................b
A.b..................................b.A
..b..................................b
..b..................................b
..bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
.................d.F.d

bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
b.HHHHHHH..............................b
b......................................b
b......................................b
b......................................b
b......................................b
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
.d..fPf..d
── legend ──
.  default
H  fg=primary bold underline -- a heading
d  fg=secondary -- the count, a dot, a tile, a picture's name
b  fg=border -- a ring
k  fg=disabled -- the slide that peeks in
A  fg=primary -- an arrow that can move
P  fg=contrast bg=accent bold -- the current tile, `solid(accent)`
F  fg=focus bold underline -- the count of a focused carousel
f  fg=focus bold -- the caps of a focused tile
```

### Slides of different heights

Both slides take `h` rows. A short one leaves the rest of its ring blank and starts at the top; a tall one is cut off inside its ring. It has no scroll of its own: a slide that must scroll holds a [`Scroll`](scroll.md).

```wireframe 40x8 id=short-slide-40
╭────────────────────────────────╮  ╭───
│ All checks passed.             │  │ Mi
│                                │  │
│                                │  │ •
│                                │  │ •
│                                │  │ •
╰────────────────────────────────╯  ╰───
Summary                       1 / 2  ‹ ›
```

```wireframe 40x8 id=tall-slide-40
───╮  ╭────────────────────────────────╮
   │  │ Migration guide                │
   │  │                                │
   │  │ • rename the old keys          │
   │  │ • run the check                │
   │  │ • restart the workers          │
───╯  ╰────────────────────────────────╯
Migration guide               2 / 2  ‹ ›
```

### One slide

No peek, no count, no arrows, no dots, no tiles. In `peek` a titled slide keeps its caption.

```wireframe 40x6 id=one-peek-40
╭──────────────────────────────────────╮
│ All checks passed.                   │
│                                      │
│                                      │
╰──────────────────────────────────────╯
Summary
```

```wireframe 40x5 id=one-strip-40
╭──────────────────────────────────────╮
│ Slide 1                              │
│                                      │
│ Some release notes.                  │
╰──────────────────────────────────────╯
```

### No slides

Nothing draws and no rows are taken. The words for "nothing yet" are the program's, in an [`Empty`](empty.md) in its place. (owner to weigh)

### Many slides

Forty pictures, on the seventeenth.

```wireframe 40x6 id=many-arrows-40 waits=image
  ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
  ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
‹ ░░░░░░░░░░░░░ Frame 17 ░░░░░░░░░░░░░ ›
  ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
  ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
                17 / 40
```

```wireframe 80x6 id=many-strip-80 waits=image
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ Frame 17 ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
…  10   11   12   13   14   15   16  ▐17▌  18   19   20   21   22   23   24    …
```

```text
── chars ──
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ Frame 17 ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
…  10   11   12   13   14   15   16  ▐17▌  18   19   20   21   22   23   24    …
── style ──
gggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg
gggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg
ggggggggggggggggggggggggggggggggggg.ddddd.dd.ggggggggggggggggggggggggggggggggggg
gggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg
gggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg
d..dd...dd...dd...dd...dd...dd...dd..qPPq..dd...dd...dd...dd...dd...dd...dd....d
── legend ──
.  default
d  fg=secondary -- the count, a dot, a tile, a picture's name
g  fg=border -- the picture, drawn here as `░`
q  fg=accent -- the current dot, the caps of the current tile
P  fg=contrast bg=accent bold -- the current tile, `solid(accent)`
```

### Narrow

At 22 columns. Below 24 a `peek` shows its slide at the full width.

```wireframe 22x23 id=narrow-22
╭────────────────────╮
│ Release notes      │
│                    │
│ • faster sync      │
│                    │
╰────────────────────╯
Release n…  2 / 3  ‹ ›

  ╭────────────────╮
  │ Release notes  │
  │                │
‹ │ • faster sync  │ ›
  │                │
  ╰────────────────╯
        ○ ● ○

╭────────────────────╮
│ Release notes      │
│                    │
│ • faster sync      │
│                    │
╰────────────────────╯
 1  ▐2▌  3
```

## ASCII

```wireframe 40x26 id=ascii-preview-40
+--------------------------------+  +---
| Slide 2                        |  | Sl
|                                |  |
| Some release notes.            |  | So
|                                |  |
|                                |  |
+--------------------------------+  +---
                              2 / 3  < >

  +----------------------------------+
  | Slide 2                          |
  |                                  |
< | Some release notes.              | >
  |                                  |
  |                                  |
  +----------------------------------+
                 o * o

+--------------------------------------+
| Slide 2                              |
|                                      |
| Some release notes.                  |
|                                      |
|                                      |
+--------------------------------------+
 1  [2]  3
```

```wireframe 80x46 id=ascii-carousel-80 waits=image
...................................................................  +----------
...................................................................  | Release n
...................................................................  |
...................................................................  | - faster
...................................................................  |
.............................. Chart ..............................  |
...................................................................  |
...................................................................  |
...................................................................  |
...................................................................  |
...................................................................  +----------
screenshot-2.png                                                      2 / 3  < >

  +--------------------------------------------------------------------------+
  | Release notes                                                            |
  |                                                                          |
  | - faster sync                                                            |
  |                                                                          |
< |                                                                          | >
  |                                                                          |
  |                                                                          |
  |                                                                          |
  +--------------------------------------------------------------------------+
                                     o o *

................................................................................
................................................................................
................................................................................
................................................................................
................................................................................
................................................................................
................................................................................
................................................................................
................................................................................
................................................................................
................................... Mountain ...................................
................................................................................
................................................................................
................................................................................
................................................................................
................................................................................
................................................................................
................................................................................
................................................................................
................................................................................
[frame-1.png]  2
```

## Without colour

The current dot differs from the others by its shape and the current tile by reverse video; the slide that peeks in is dim.

```wireframe 40x26 id=no-colour-40
╭────────────────────────────────╮  ╭───
│ Slide 2                        │  │ Sl
│                                │  │
│ Some release notes.            │  │ So
│                                │  │
│                                │  │
╰────────────────────────────────╯  ╰───
                              2 / 3  ‹ ›

  ╭──────────────────────────────────╮
  │ Slide 2                          │
  │                                  │
‹ │ Some release notes.              │ ›
  │                                  │
  │                                  │
  ╰──────────────────────────────────╯
                 ○ ● ○

╭──────────────────────────────────────╮
│ Slide 2                              │
│                                      │
│ Some release notes.                  │
│                                      │
│                                      │
╰──────────────────────────────────────╯
 1  ▐2▌  3
```

```text
── chars ──
╭────────────────────────────────╮  ╭───
│ Slide 2                        │  │ Sl
│                                │  │
│ Some release notes.            │  │ So
│                                │  │
│                                │  │
╰────────────────────────────────╯  ╰───
                              2 / 3  ‹ ›

  ╭──────────────────────────────────╮
  │ Slide 2                          │
  │                                  │
‹ │ Some release notes.              │ ›
  │                                  │
  │                                  │
  ╰──────────────────────────────────╯
                 ○ ● ○

╭──────────────────────────────────────╮
│ Slide 2                              │
│                                      │
│ Some release notes.                  │
│                                      │
│                                      │
╰──────────────────────────────────────╯
 1  ▐2▌  3
── style ──
dddddddddddddddddddddddddddddddddd..dddd
d.HHHHHHH........................d..d.dd
d................................d..d
d................................d..d.dd
d................................d..d
d................................d..d
dddddddddddddddddddddddddddddddddd..dddd
..............................d.d.d

..dddddddddddddddddddddddddddddddddddd
..d.HHHHHHH..........................d
..d..................................d
..d..................................d
..d..................................d
..d..................................d
..dddddddddddddddddddddddddddddddddddd
.................d.B.d

dddddddddddddddddddddddddddddddddddddddd
d.HHHHHHH..............................d
d......................................d
d......................................d
d......................................d
d......................................d
dddddddddddddddddddddddddddddddddddddddd
.d...P...d
── legend ──
.  default
H  bold underline -- a heading
d  dim -- the count, a dot, a tile, a ring, a picture
B  bold -- the current dot
P  reverse bold -- the current tile
```

## Key table

| Key            | Precondition                       | Effect                                               | Consumed |
| -------------- | ---------------------------------- | ---------------------------------------------------- | -------- |
| ←              | focused, a slide before, or `loop` | shows the slide before and sends `change`            | yes      |
| →              | focused, a slide after, or `loop`  | shows the slide after and sends `change`             | yes      |
| Home           | focused, not on the first slide    | shows the first slide and sends `change`             | yes      |
| End            | focused, not on the last slide     | shows the last slide and sends `change`              | yes      |
| ← → Home End   | focused, no slide to move to       | goes on to the view around the carousel              | no       |
| Tab, Shift-Tab | always                             | into the slide shown, if it holds a control, then on | no       |
| any other key  | always                             | none                                                 | no       |

As in a [`List`](list.md), a key that moves nothing is passed on, so a page that binds `→` still gets it on the last slide. Only the slide shown is in the Tab order. A key pressed in a control inside the slide is that control's first; the arrows it does not use move the carousel.

## Mouse table

| Event                   | Region                              | Precondition                  | Effect                                                     | Consumed |
| ----------------------- | ----------------------------------- | ----------------------------- | ---------------------------------------------------------- | -------- |
| press                   | Arrow of `peek`, a cell around it   | a slide that way, or `loop`   | moves one slide and sends `change`                         | yes      |
| press                   | Arrow's column and its blank column | `arrows`, the arrow shows     | the same, on every row of the slide                        | yes      |
| press                   | Peeking slide                       | `peek`                        | shows that slide and sends `change`                        | yes      |
| press                   | Dot, or the blank after it          | `arrows`, not the current one | shows that slide and sends `change`                        | yes      |
| press                   | Tile                                | `strip`, not the current one  | shows that slide and sends `change`                        | yes      |
| press                   | Slide shown                         | always                        | goes to what is in the slide                               | no       |
| wheel-left              | Carousel                            | a slide before, or `loop`     | moves one slide back, once for each swipe                  | yes      |
| wheel-right             | Carousel                            | a slide after, or `loop`      | moves one slide on, once for each swipe                    | yes      |
| wheel-left, wheel-right | Carousel                            | no slide that way             | goes to the page                                           | no       |
| wheel-up                | Carousel                            | always                        | goes to the page                                           | no       |
| wheel-down              | Carousel                            | always                        | goes to the page                                           | no       |
| move                    | Arrow, peeking slide, dot, tile     | a press there would move      | draws it in `accent`; the peeking slide in its own colours | no       |

- **One swipe, one slide.** A trackpad sends many wheel events for one swipe. The first moves the carousel, and the rest are swallowed until none has come for 150 ms or the direction turns, so a swipe that reaches the last slide does not run on into the page. (owner to weigh)
- **A press on a control moves focus** to the carousel; a press inside the slide does what the slide does with it.

### Touch

A tap is a press, and the arrow columns of `arrows` and the peeking slide are tall enough for a finger. The arrows of `peek` are one cell each, so the peeking slide is the easier target. A swipe reaches a terminal as wheel events, where the terminal sends them.

## What it reports

| Event    | Payload                      | When                            |
| -------- | ---------------------------- | ------------------------------- |
| `change` | `value`: the index now shown | the user moved to another slide |

Nothing is sent for the slide already shown, for a move the program makes with `index`, or at an end without `loop`. The carousel moves at once and does not wait for the program. A program that sets `index` in answer to `change` changes nothing on screen.

To assistive technology it is a group named by its `title` with the value `Slide 2 of 3, screenshot-2.png`, which steps to the next and the slide before. A new slide's name is read when the user moves, and not when the program does. The slides not shown, the one that peeks in among them, are hidden from it. Dots and tiles are buttons named `Slide 2, screenshot-2.png`, the current one selected.

## Described form

- **`variant`** it does not know draws `peek`.
- **`h`** in lines is rows. In pixels it is divided by 18, the height of the reference's line, and rounded: 200 is 11 rows and 120 is 7. In characters it is halved, since a cell is twice as tall as it is wide: 40 is 20 rows. The least is 3.
- **Children** are the slides, of any kind. A hidden child is not a slide and is not counted.
- **A surface that does not listen** draws and does not move: no focus, no arrows, no answer to the pointer. The count, dots and tiles stay.

## Sizing

| Proposal                 | Result                                     | Rule                                               |
| ------------------------ | ------------------------------------------ | -------------------------------------------------- |
| 80 columns, `peek`       | slide 67, blank 2, peek 11; `h` and a row  | the slide is 84% of the width, rounded             |
| 40 columns, `peek`       | slide 34, blank 2, peek 4                  | the same                                           |
| 120 columns, `peek`      | slide 101, blank 2, peek 17                | the same                                           |
| under 24 columns, `peek` | slide at the full width                    | a peek of one column says nothing                  |
| any width, `arrows`      | slide 4 less than the width; `h` and a row | an arrow and a blank at each side                  |
| any width, `strip`       | slide at the full width; `h` and a row     | tiles from the left, a blank between               |
| a title too long, `peek` | cut with `…`                               | the count and the arrows stay                      |
| under 12 columns         | the slide and the arrows                   | the count goes, then the title                     |
| fewer rows than it needs | the slide loses rows from the bottom       | the row under it stays, so the way on is never cut |
| no width given           | the widest slide and what stands beside it | a carousel otherwise fills                         |

## Colour

| Part                     | Role                                 | `NO_COLOR`       |
| ------------------------ | ------------------------------------ | ---------------- |
| ring                     | `border`                             | dim              |
| slide that peeks in      | `disabled`, a picture's pixels faded | dim              |
| title                    | `primary`                            | plain            |
| count, other dots, tiles | `secondary`                          | dim              |
| arrow; at an end         | `primary`; `disabled`                | plain; dim       |
| current dot              | `accent`                             | bold             |
| current tile             | `solid(accent)`, squared caps        | reverse, bold    |
| focus                    | `focus` bold on the position         | bold, underlined |

## Degradation

- **ASCII and no colour:** drawn above. The tiles' caps are `[` and `]`, the dots `*` and `o`.
- **No pictures:** an `Image` draws its own fallback inside the slide; a picture that peeks in and cannot be faded draws as `░` in `border`.
- **No horizontal wheel:** the arrows, the peeking slide and the keys do the same.

## Open questions

### Keys

Proposed: the carousel takes focus, a Tab stop, and moves with ← and →, so it works without a pointer. (owner to weigh) The count of the focused one is bold and underlined:

```text standalone
── chars ──
╭────────────────────────────────────────────────╮  ╭───────
│ Slide 2                                        │  │ Slide
│                                                │  │
│ Some release notes.                            │  │ Some r
│                                                │  │
│                                                │  │
╰────────────────────────────────────────────────╯  ╰───────
                                                  2 / 3  ‹ ›
── style ──
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb..kkkkkkkk
b.HHHHHHH........................................b..k.kkkkk
b................................................b..k
b................................................b..k.kkkk.k
b................................................b..k
b................................................b..k
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb..kkkkkkkk
..................................................FFFFF..A.A
── legend ──
.  default
H  fg=primary bold underline -- a heading
b  fg=border -- a ring
k  fg=disabled -- the slide that peeks in
A  fg=primary -- an arrow that can move
F  fg=focus bold underline -- the count of a focused carousel
```

The alternative is the reference's: no focus, and the program binds keys and sets `index`. That saves a Tab stop where a page already has keys for it, and leaves a carousel nobody bound out of the keyboard's reach. The carousel then never changes its looks, and the keys stand in the program's legend at the bottom of the page:

```text standalone
── chars ──
╭────────────────────────────────────────────────╮  ╭───────
│ Slide 2                                        │  │ Slide
│                                                │  │
│ Some release notes.                            │  │ Some r
│                                                │  │
│                                                │  │
╰────────────────────────────────────────────────╯  ╰───────
                                                  2 / 3  ‹ ›

[ ] slide · esc back
── style ──
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb..kkkkkkkk
b.HHHHHHH........................................b..k.kkkkk
b................................................b..k
b................................................b..k.kkkk.k
b................................................b..k
b................................................b..k
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb..kkkkkkkk
..................................................d.d.d..A.A

K.K.ddddd.d.KKK.dddd
── legend ──
.  default
H  fg=primary bold underline -- a heading
d  fg=secondary -- the count, a dot, a tile, a picture's name
b  fg=border -- a ring
k  fg=disabled -- the slide that peeks in
A  fg=primary -- an arrow that can move
K  fg=primary bold -- a key in the legend
```
