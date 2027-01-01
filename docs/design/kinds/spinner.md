---
kind: view
status: implemented
wire: spinner
swift: Spinner
page: Motion
group: motion
milestone: 4
cells: drawn
described: true
props:
- label
- style
component: ProgressView
---

# Spinner

One small glyph that turns beside the name of the work it stands for.

TSP reference: `elements/motion.md#spinner`.

Use a spinner for work with a name and no known size: "Fetching hosts", not "Loading". Work that knows how far it is takes a [`ProgressView`](progress.md); a view still waiting for what it shows takes a [`Skeleton`](skeleton.md).

## Anatomy

- **Glyph.** The frame of its `style` for this instant, in the colour of its `tone`, or `accent` without one. It is one cell wide, and three for `dots`.
- **Label.** One blank after the glyph, in `primary`; its spans keep their own tokens. It wraps in the columns after the glyph and its next lines start under its first. Without a label the glyph stands alone, with no blank.

An unknown `style` draws `braille`.

The four are styles: `.spinnerStyle(.dots)` gives one spinner that look, or every spinner in a view, and `.automatic`, the default, draws as `braille` does. A change of style while the program runs goes on from the same instant of the shared clock.

## Frames

The frame is `floor(now / interval) mod frames`, on [the clock every moving kind shares](../tokens.md#motion). The instants below are milliseconds on that clock; each frame stays until the next instant, and the last is followed by the first. Every set that turns, turns clockwise; `dots` runs left to right and `starburst` grows and shrinks.

```text
braille: a frame every 80 ms, a turn in 800 ms
  ms   0    80   160  240  320  400  480  560  640  720
       ⠋    ⠙    ⠹    ⠸    ⠼    ⠴    ⠦    ⠧    ⠇    ⠏

starburst: a frame every 120 ms, a turn in 1200 ms
  ms   0    120  240  360  480  600  720  840  960  1080
       ·    ✢    ✳    ✶    ✻    ✽    ✻    ✶    ✳    ✢

orbit: a frame every 80 ms, a turn in 640 ms
  ms   0    80   160  240  320  400  480  560
       ⣾    ⣷    ⣯    ⣟    ⡿    ⢿    ⣻    ⣽

dots: a frame every 320 ms, a turn in 1280 ms
  ms   0    320  640  960
       •··  ·•·  ··•  ···

line, the ASCII form of braille, starburst and orbit: a frame every 120 ms, a turn in 480 ms
  ms   0    120  240  360
       |    /    -    \

dots, ASCII: a frame every 320 ms, a turn in 1280 ms
  ms   0    320  640  960
       o..  .o.  ..o  ...
```

- **At time zero** every spinner draws the first frame of its set. Snapshots and still pictures show that frame, so a braille spinner there is `⠋`, as on a [`ProgressView`](progress.md) with no value.
- **In step.** The frame depends on the clock and the set alone, never on when the spinner appeared, so every braille spinner on a page shows the same glyph.
- **What changes.** One cell a frame; with `dots`, two of its three cells at most. The label is never drawn again.
- **Ticks.** While a cell of the glyph is in view the spinner asks for a frame every interval of its set, 80, 120 or 320 ms. Scrolled out of view, still, or on a described surface it asks for none.

## States

### looks

Every style, a label of spans with a tone, no label, and a spinner with a name of its own for assistive technology. At time zero:

```wireframe 80x7 id=looks-80
⠋ braille
· starburst
•·· dots
⣾ orbit
•·· Syncing 3 feeds
⠋
⠋ Fetching
```

```text
Callouts (80x7, 0-based):
1. r0 c0       Glyph -- one cell, in the tone or `accent`; it alone changes from frame to frame
2. r0 c2-c8    Label -- `primary`, one blank after the glyph; it never moves
3. r2 c0-c2    Dots -- three cells, so the label starts at column 4
4. r4 c4-c18   Label of spans -- each span keeps its own colour
5. r5 c0       No label -- the glyph alone, with no blank after it
```

```text
── chars ──
⠋ braille
· starburst
•·· dots
⣾ orbit
•·· Syncing 3 feeds
⠋
⠋ Fetching
── style ──
a.bbbbbbb
a.bbbbbbbbb
aaa.bbbb
a.bbbbb
ccc.bbbbbbb.ddddddd
e
a.bbbbbbbb
── legend ──
.  default
a  fg=accent -- the glyph, with no tone
b  fg=primary -- the label; the glyph of a neutral spinner
c  fg=info -- the glyph, info
d  fg=secondary -- a muted span or a muted glyph
e  fg=success -- the glyph, success
```

The same page 360 ms later, when every glyph has turned:

```wireframe 80x7 id=looks-later-80
⠼ braille
✶ starburst
·•· dots
⡿ orbit
·•· Syncing 3 feeds
⠼
⠼ Fetching
```

```text
── chars ──
⠼ braille
✶ starburst
·•· dots
⡿ orbit
·•· Syncing 3 feeds
⠼
⠼ Fetching
── style ──
a.bbbbbbb
a.bbbbbbbbb
aaa.bbbb
a.bbbbb
ccc.bbbbbbb.ddddddd
e
a.bbbbbbbb
── legend ──
.  default
a  fg=accent -- the glyph, with no tone
b  fg=primary -- the label; the glyph of a neutral spinner
c  fg=info -- the glyph, info
d  fg=secondary -- a muted span or a muted glyph
e  fg=success -- the glyph, success
```

At 40 columns it is the same page:

```wireframe 40x7 id=looks-40
⠋ braille
· starburst
•·· dots
⣾ orbit
•·· Syncing 3 feeds
⠋
⠋ Fetching
```

```text
── chars ──
⠋ braille
· starburst
•·· dots
⣾ orbit
•·· Syncing 3 feeds
⠋
⠋ Fetching
── style ──
a.bbbbbbb
a.bbbbbbbbb
aaa.bbbb
a.bbbbb
ccc.bbbbbbb.ddddddd
e
a.bbbbbbbb
── legend ──
.  default
a  fg=accent -- the glyph, with no tone
b  fg=primary -- the label; the glyph of a neutral spinner
c  fg=info -- the glyph, info
d  fg=secondary -- a muted span or a muted glyph
e  fg=success -- the glyph, success
```

In ASCII, at time zero and at 360 ms:

```wireframe 40x7 id=looks-ascii-40
| braille
| starburst
o.. dots
| orbit
o.. Syncing 3 feeds
|
| Fetching
```

```text
── chars ──
| braille
| starburst
o.. dots
| orbit
o.. Syncing 3 feeds
|
| Fetching
── style ──
a.bbbbbbb
a.bbbbbbbbb
aaa.bbbb
a.bbbbb
ccc.bbbbbbb.ddddddd
e
a.bbbbbbbb
── legend ──
.  default
a  fg=accent -- the glyph, with no tone
b  fg=primary -- the label; the glyph of a neutral spinner
c  fg=info -- the glyph, info
d  fg=secondary -- a muted span or a muted glyph
e  fg=success -- the glyph, success
```

```wireframe 40x7 id=looks-ascii-later-40
\ braille
\ starburst
.o. dots
\ orbit
.o. Syncing 3 feeds
\
\ Fetching
```

```text
── chars ──
\ braille
\ starburst
.o. dots
\ orbit
.o. Syncing 3 feeds
\
\ Fetching
── style ──
a.bbbbbbb
a.bbbbbbbbb
aaa.bbbb
a.bbbbb
ccc.bbbbbbb.ddddddd
e
a.bbbbbbbb
── legend ──
.  default
a  fg=accent -- the glyph, with no tone
b  fg=primary -- the label; the glyph of a neutral spinner
c  fg=info -- the glyph, info
d  fg=secondary -- a muted span or a muted glyph
e  fg=success -- the glyph, success
```

### tones

`dots` in every tone. The tone colours the glyph and leaves the label alone.

```wireframe 80x9 id=tones-80
•·· neutral
•·· accent
•·· info
•·· success
•·· warning
•·· error
•·· pending
•·· muted
•·· user
```

```text
── chars ──
•·· neutral
•·· accent
•·· info
•·· success
•·· warning
•·· error
•·· pending
•·· muted
•·· user
── style ──
aaa.aaaaaaa
bbb.aaaaaa
ccc.aaaa
ddd.aaaaaaa
eee.aaaaaaa
fff.aaaaa
ggg.aaaaaaa
hhh.aaaaa
iii.aaaa
── legend ──
.  default
a  fg=primary -- the label; the glyph of a neutral spinner
b  fg=accent -- the glyph, with no tone
c  fg=info -- the glyph, info
d  fg=success -- the glyph, success
e  fg=warning -- the glyph, warning
f  fg=error -- the glyph, error
g  fg=pending -- the glyph, pending
h  fg=secondary -- a muted span or a muted glyph
i  fg=user -- the glyph, user
```

```wireframe 40x9 id=tones-40
•·· neutral
•·· accent
•·· info
•·· success
•·· warning
•·· error
•·· pending
•·· muted
•·· user
```

```text
── chars ──
•·· neutral
•·· accent
•·· info
•·· success
•·· warning
•·· error
•·· pending
•·· muted
•·· user
── style ──
aaa.aaaaaaa
bbb.aaaaaa
ccc.aaaa
ddd.aaaaaaa
eee.aaaaaaa
fff.aaaaa
ggg.aaaaaaa
hhh.aaaaa
iii.aaaa
── legend ──
.  default
a  fg=primary -- the label; the glyph of a neutral spinner
b  fg=accent -- the glyph, with no tone
c  fg=info -- the glyph, info
d  fg=success -- the glyph, success
e  fg=warning -- the glyph, warning
f  fg=error -- the glyph, error
g  fg=pending -- the glyph, pending
h  fg=secondary -- a muted span or a muted glyph
i  fg=user -- the glyph, user
```

```wireframe 40x9 id=tones-ascii-40
o.. neutral
o.. accent
o.. info
o.. success
o.. warning
o.. error
o.. pending
o.. muted
o.. user
```

```text
── chars ──
o.. neutral
o.. accent
o.. info
o.. success
o.. warning
o.. error
o.. pending
o.. muted
o.. user
── style ──
aaa.aaaaaaa
bbb.aaaaaa
ccc.aaaa
ddd.aaaaaaa
eee.aaaaaaa
fff.aaaaa
ggg.aaaaaaa
hhh.aaaaa
iii.aaaa
── legend ──
.  default
a  fg=primary -- the label; the glyph of a neutral spinner
b  fg=accent -- the glyph, with no tone
c  fg=info -- the glyph, info
d  fg=success -- the glyph, success
e  fg=warning -- the glyph, warning
f  fg=error -- the glyph, error
g  fg=pending -- the glyph, pending
h  fg=secondary -- a muted span or a muted glyph
i  fg=user -- the glyph, user
```

### Still

With motion off, a spinner draws its first frame and keeps it: the drawing is the one of time zero, `looks-80`. The label carries the meaning, so a spinner that may be still needs one.

### Too narrow

`Fetching the service list from vale-api` in 16 columns. The glyph never gives way to the label.

```wireframe 16x3 id=narrow-16
⠋ Fetching the
  service list
  from vale-api
```

```text
── chars ──
⠋ Fetching the
  service list
  from vale-api
── style ──
a.bbbbbbbb.bbb
..bbbbbbb.bbbb
..bbbb.bbbbbbbb
── legend ──
.  default
a  fg=accent -- the glyph, with no tone
b  fg=primary -- the label; the glyph of a neutral spinner
```

```wireframe 16x3 id=narrow-ascii-16
| Fetching the
  service list
  from vale-api
```

```text
── chars ──
| Fetching the
  service list
  from vale-api
── style ──
a.bbbbbbbb.bbb
..bbbbbbb.bbbb
..bbbb.bbbbbbbb
── legend ──
.  default
a  fg=accent -- the glyph, with no tone
b  fg=primary -- the label; the glyph of a neutral spinner
```

In one column the glyph draws alone and the label is not drawn; `dots` cut to fewer than three columns draws `braille` instead.

### Without colour

An `accent` glyph is bold and a `muted` one dim; the other tones are lost, so the label has to say what they mean ("Retrying", not "Working" in `warning`).

```wireframe 40x9 id=mono-40
•·· neutral
•·· accent
•·· info
•·· success
•·· warning
•·· error
•·· pending
•·· muted
•·· user
```

```text
── chars ──
•·· neutral
•·· accent
•·· info
•·· success
•·· warning
•·· error
•·· pending
•·· muted
•·· user
── style ──
...........
aaa.......
........
...........
...........
.........
...........
bbb......
........
── legend ──
.  default
a  bold -- the accent glyph
b  dim -- the muted glyph
```

## Key table

| Key     | Precondition | Effect                         | Consumed |
| ------- | ------------ | ------------------------------ | -------- |
| any key | always       | none: a spinner takes no focus | no       |

## Mouse table

| Event | Region  | Precondition | Effect                              | Consumed |
| ----- | ------- | ------------ | ----------------------------------- | -------- |
| any   | Spinner | always       | none: it goes to the view behind it | no       |

## State model

| State                | Owner       | Type                  | Reset or clamp rule                                                              |
| -------------------- | ----------- | --------------------- | -------------------------------------------------------------------------------- |
| label, `style`, tone | program     | props                 | an unknown style is `braille`                                                    |
| now                  | environment | milliseconds          | the shared clock; zero at the first frame                                        |
| motion off           | environment | `Bool`                | `TESSERA_REDUCE_MOTION`, unless the program sets it; then the frame is the first |
| frame                | derived     | an index into the set | worked out at each draw, never stored                                            |
| tick requirement     | derived     | an interval, or none  | the set's interval while in view; none when still or on a described surface      |

## Described form

`label`, `style` and the tone, once. The terminal turns the glyph itself, so no frame is ever sent and the program asks for no ticks. The node is sent again only when one of them changes.

## Accessibility

A screen reader meets an image whose name is the label's words, and "Working" where there is no label; a name the program sets replaces it. The frames are never read out. A change of the label is announced when the person is idle.

## Sizing

| Proposal                  | Result | Rule                         |
| ------------------------- | ------ | ---------------------------- |
| nil x nil, `Fetching`     | 10x1   | glyph, blank, label          |
| nil x nil, `dots`, `dots` | 8x1    | three cells, blank, label    |
| nil x nil, no label       | 1x1    | the glyph                    |
| 80 x nil, `Fetching`      | 10x1   | no wider than what it shows  |
| 16 x nil, the label above | 15x3   | the label wraps under itself |
| 1 x nil                   | 1x1    | the glyph alone              |

A frame never changes the size, so nothing around a spinner moves.

## Colour

| Part  | Role                                                           | `NO_COLOR`                                     |
| ----- | -------------------------------------------------------------- | ---------------------------------------------- |
| glyph | the tone's role, `accent` without one, `primary` for `neutral` | bold for `accent`, dim for `muted`, else plain |
| label | `primary`, or each span's token                                | plain, or each span's form                     |

## Degradation

- **ASCII.** `braille`, `starburst` and `orbit` turn as `| / - \` every 120 ms; `dots` keeps its own frames with `o` and `.`.
- **Terminal under load.** A frame that comes late shows the glyph of the instant it is drawn at; the frames missed are skipped, not caught up.
