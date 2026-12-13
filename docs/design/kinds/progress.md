---
kind: view
status: implemented
wire: progress
swift: ProgressView
page: Motion
group: data
milestone: 1
cells: drawn
described: true
props:
- label
- value
---

# ProgressView

`progress` (`ProgressView`) shows progress in one row: a bar that fills to the value, with the label after it. Without a value it draws an indeterminate bar that slides, and the label is optional. The label is content and wraps in its column. The app owns every number and string: value, label and tone come from the initializer or modifiers, redeclared on every update (key D2). The view stores none of them. The indeterminate form is a [motion view](../../spec/phase-4/motion-views-and-the-tick-requirement.md): it derives its frame from a clock the environment supplies (key L1), so it keeps no timer, and it declares a tick requirement while indeterminate (key L2; see State model).

The determinate and indeterminate forms share one doc because they share a row, a label, and the same width rules.

## Kind states

The row is the reference's: the bar comes first and grows to fill the row; the label follows it after one blank cell, in `secondary`, its spans keeping their own tokens; a bar with no label takes the whole row. The track keeps at least 4 cells. Filled cells are `round(value × cells)`, with the value clamped to 0 through 1. `tone` colours the fill; `neutral` and no tone fill in `accent`. This departs from the [tone marks](../tokens.md#tone-marks), which map `neutral` to `primary`: the reference fills a neutral bar in its accent, and a `primary` fill would draw a neutral bar as bright as the label beside it (see Open questions).

Without a value the bar is indeterminate: a fill 30% of the track wide slides from the left edge to the right and starts again, every 1.3 s, frames derived from the clock like a spinner's. The drawings show the frame at the clock's zero, with the fill at the start of the track. A determinate bar draws a new value at once; the reference's 0.3 s ease has no counterpart in cells.

| Part  | Unicode | ASCII | Role                         |
| ----- | ------- | ----- | ---------------------------- |
| Fill  | `█`     | `#`   | `accent`, or the tone's role |
| Track | `░`     | `.`   | `border`                     |

Under `NO_COLOR` the fill and the track still differ by glyph, and `accent` turns bold; the other tones lose their hue and draw like the plain fill, so a toned bar says what its tone means in its label (`90%` over a limit, `Failed`), never by colour alone.

The catalogue has two states, `default` and `moving`, which has two further steps.

### Default

Eight bars in a column, one per row: a label of spans, each tone, the indeterminate bar, a bar without a label, and an empty one.

#### 80 columns

```wireframe 80x8 id=default-80
████████████████████████████░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ 40% 12 MB
█████████████████████████████████████████████████████████████████░░░░░░░░░░░ 85%
█████████████████████░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ Preparing…
███████████████████████████████████████████░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ neutral
███████████████████████░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ 30%
████████████████████████████████████████████████████████████████████░░░░░░░░ 90%
████████████████████████████████████████░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
```

```text
Callouts (80x8, 0-based):
1. r0 c0-c69  0.4 -- a label of spans: `40% ` with the strong token, then `12 MB` muted; 28 of 70 cells filled
2. r1 c0-c75  0.85 -- the `success` tone; 65 of 76 cells filled
3. r2 c0-c68  No value -- indeterminate: no value, a fill 30% of the track wide at the start of its slide; 21 of 69 cells filled
4. r3 c0-c71  0.6 -- the `neutral` tone, which fills in the accent as no tone does; 43 of 72 cells filled
5. r4 c0-c75  0.3 -- the `warning` tone; 23 of 76 cells filled
6. r5 c0-c75  0.9 -- the `error` tone; 68 of 76 cells filled
7. r6 c0-c79  0.5 -- the `info` tone and no label: the track takes the whole row; 40 of 80 cells filled
8. r7 c0-c79  0 -- 0 and no label: an empty track; 0 of 80 cells filled
```

```text
── chars ──
████████████████████████████░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ 40% 12 MB
█████████████████████████████████████████████████████████████████░░░░░░░░░░░ 85%
█████████████████████░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ Preparing…
███████████████████████████████████████████░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ neutral
███████████████████████░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ 30%
████████████████████████████████████████████████████████████████████░░░░░░░░ 90%
████████████████████████████████████████░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAABBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB.CCCCDDDDD
EEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEBBBBBBBBBBB.DDD
AAAAAAAAAAAAAAAAAAAAABBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB.DDDDDDDDDD
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABBBBBBBBBBBBBBBBBBBBBBBBBBBBB.DDDDDDD
FFFFFFFFFFFFFFFFFFFFFFFBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB.DDD
GGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGBBBBBBBB.DDD
HHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
── legend ──
.  default
A  fg=accent -- fill, no tone, or the neutral tone
B  fg=border -- track
C  fg=primary bold -- a label span with the strong token
D  fg=secondary -- label
E  fg=success -- fill, success tone
F  fg=warning -- fill, warning tone
G  fg=error -- fill, error tone
H  fg=info -- fill, info tone
```

#### 40 columns

```wireframe 40x8 id=default-40
████████████░░░░░░░░░░░░░░░░░░ 40% 12 MB
███████████████████████████████░░░░░ 85%
█████████░░░░░░░░░░░░░░░░░░░░ Preparing…
███████████████████░░░░░░░░░░░░░ neutral
███████████░░░░░░░░░░░░░░░░░░░░░░░░░ 30%
████████████████████████████████░░░░ 90%
████████████████████░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
```

```text
Callouts (40x8, 0-based):
1. r0 c0-c29  0.4 -- a label of spans: `40% ` with the strong token, then `12 MB` muted; 12 of 30 cells filled
2. r1 c0-c35  0.85 -- the `success` tone; 31 of 36 cells filled
3. r2 c0-c28  No value -- indeterminate: no value, a fill 30% of the track wide at the start of its slide; 9 of 29 cells filled
4. r3 c0-c31  0.6 -- the `neutral` tone, which fills in the accent as no tone does; 19 of 32 cells filled
5. r4 c0-c35  0.3 -- the `warning` tone; 11 of 36 cells filled
6. r5 c0-c35  0.9 -- the `error` tone; 32 of 36 cells filled
7. r6 c0-c39  0.5 -- the `info` tone and no label: the track takes the whole row; 20 of 40 cells filled
8. r7 c0-c39  0 -- 0 and no label: an empty track; 0 of 40 cells filled
```

```text
── chars ──
████████████░░░░░░░░░░░░░░░░░░ 40% 12 MB
███████████████████████████████░░░░░ 85%
█████████░░░░░░░░░░░░░░░░░░░░ Preparing…
███████████████████░░░░░░░░░░░░░ neutral
███████████░░░░░░░░░░░░░░░░░░░░░░░░░ 30%
████████████████████████████████░░░░ 90%
████████████████████░░░░░░░░░░░░░░░░░░░░
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
── style ──
AAAAAAAAAAAABBBBBBBBBBBBBBBBBB.CCCCDDDDD
EEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEBBBBB.DDD
AAAAAAAAABBBBBBBBBBBBBBBBBBBB.DDDDDDDDDD
AAAAAAAAAAAAAAAAAAABBBBBBBBBBBBB.DDDDDDD
FFFFFFFFFFFBBBBBBBBBBBBBBBBBBBBBBBBB.DDD
GGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGBBBB.DDD
HHHHHHHHHHHHHHHHHHHHBBBBBBBBBBBBBBBBBBBB
BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
── legend ──
.  default
A  fg=accent -- fill, no tone, or the neutral tone
B  fg=border -- track
C  fg=primary bold -- a label span with the strong token
D  fg=secondary -- label
E  fg=success -- fill, success tone
F  fg=warning -- fill, warning tone
G  fg=error -- fill, error tone
H  fg=info -- fill, info tone
```

#### 40 columns, ASCII

```wireframe 40x8 id=default-ascii-40
############.................. 40% 12 MB
###############################..... 85%
#########.................... Preparing…
###################............. neutral
###########......................... 30%
################################.... 90%
####################....................
........................................
```

```text
Callouts (40x8, 0-based):
1. every row as in the Unicode drawing, with `#` for the fill and `.` for the track
```

```text
── chars ──
############.................. 40% 12 MB
###############################..... 85%
#########.................... Preparing…
###################............. neutral
###########......................... 30%
################################.... 90%
####################....................
........................................
── style ──
AAAAAAAAAAAABBBBBBBBBBBBBBBBBB.CCCCDDDDD
EEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEBBBBB.DDD
AAAAAAAAABBBBBBBBBBBBBBBBBBBB.DDDDDDDDDD
AAAAAAAAAAAAAAAAAAABBBBBBBBBBBBB.DDDDDDD
FFFFFFFFFFFBBBBBBBBBBBBBBBBBBBBBBBBB.DDD
GGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGBBBB.DDD
HHHHHHHHHHHHHHHHHHHHBBBBBBBBBBBBBBBBBBBB
BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
── legend ──
.  default
A  fg=accent -- fill, no tone, or the neutral tone
B  fg=border -- track
C  fg=primary bold -- a label span with the strong token
D  fg=secondary -- label
E  fg=success -- fill, success tone
F  fg=warning -- fill, warning tone
G  fg=error -- fill, error tone
H  fg=info -- fill, info tone
```

### Moving

One bar labelled `Uploading…` at 0, then at 0.7, then at 1 labelled `Done`.

#### 80 columns

```wireframe 80x1 id=moving-80
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ Uploading…
```

```text
Callouts (80x1, 0-based):
1. r0 c0-c68  Bar -- 0: 0 of 69 cells filled in `accent`
2. r0 c70-c79  Label -- `Uploading…`, `secondary`
```

```text
── chars ──
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ Uploading…
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA.BBBBBBBBBB
── legend ──
.  default
A  fg=border -- track
B  fg=secondary -- label
```

```wireframe 80x1 id=moving-step-1-80
████████████████████████████████████████████████░░░░░░░░░░░░░░░░░░░░░ Uploading…
```

```text
Callouts (80x1, 0-based):
1. r0 c0-c68  Bar -- 0.7: 48 of 69 cells filled in `accent`
2. r0 c70-c79  Label -- `Uploading…`, `secondary`
```

```text
── chars ──
████████████████████████████████████████████████░░░░░░░░░░░░░░░░░░░░░ Uploading…
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABBBBBBBBBBBBBBBBBBBBB.CCCCCCCCCC
── legend ──
.  default
A  fg=accent -- fill, no tone, or the neutral tone
B  fg=border -- track
C  fg=secondary -- label
```

```wireframe 80x1 id=moving-step-2-80
███████████████████████████████████████████████████████████████████████████ Done
```

```text
Callouts (80x1, 0-based):
1. r0 c0-c74  Bar -- 1: 75 of 75 cells filled in `accent`
2. r0 c76-c79  Label -- `Done`, `secondary`
```

```text
── chars ──
███████████████████████████████████████████████████████████████████████████ Done
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA.BBBB
── legend ──
.  default
A  fg=accent -- fill, no tone, or the neutral tone
B  fg=secondary -- label
```

#### 40 columns

```wireframe 40x1 id=moving-40
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ Uploading…
```

```text
Callouts (40x1, 0-based):
1. r0 c0-c28  Bar -- 0: 0 of 29 cells filled in `accent`
2. r0 c30-c39  Label -- `Uploading…`, `secondary`
```

```text
── chars ──
░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ Uploading…
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAAA.BBBBBBBBBB
── legend ──
.  default
A  fg=border -- track
B  fg=secondary -- label
```

```wireframe 40x1 id=moving-step-1-40
████████████████████░░░░░░░░░ Uploading…
```

```text
Callouts (40x1, 0-based):
1. r0 c0-c28  Bar -- 0.7: 20 of 29 cells filled in `accent`
2. r0 c30-c39  Label -- `Uploading…`, `secondary`
```

```text
── chars ──
████████████████████░░░░░░░░░ Uploading…
── style ──
AAAAAAAAAAAAAAAAAAAABBBBBBBBB.CCCCCCCCCC
── legend ──
.  default
A  fg=accent -- fill, no tone, or the neutral tone
B  fg=border -- track
C  fg=secondary -- label
```

```wireframe 40x1 id=moving-step-2-40
███████████████████████████████████ Done
```

```text
Callouts (40x1, 0-based):
1. r0 c0-c34  Bar -- 1: 35 of 35 cells filled in `accent`
2. r0 c36-c39  Label -- `Done`, `secondary`
```

```text
── chars ──
███████████████████████████████████ Done
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA.BBBB
── legend ──
.  default
A  fg=accent -- fill, no tone, or the neutral tone
B  fg=secondary -- label
```

## Prior art

- omp2 `Progress` ([progress.rs](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/progress.rs#L12-L111)): copy the value clamped to `[0, max]`. Its one-row form is the label, the bar, then the percent; the kind takes the reference's bar-first row instead, and the widget's order is the alternative in Open questions. omp2's `value` and `max` attributes become plain initializer parameters (keys D2, A8).
- omp2 `Spinner` ([spinner.rs](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/spinner.rs#L16-L139)): the glyph-then-label row and the braille default are the alternative to the sliding bar (see Open questions). Reject its markup path: `<spinner>` renders no label from `label=` or from its body, so markup puts a sibling `Text` in a row. Tessera's label is an initializer argument, so the label is always drawn.
- omp2 frame timing ([context.rs](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/context.rs#L288-L306), [anim.rs](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/anim.rs#L222-L241)): copy the frame choice from elapsed time: `(now / interval) mod frames.count` (key L3). The clock itself is supplied by the environment (key L1). Reject the per-node wake deadline ([`PaintCtx::wake`](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/component.rs#L1453-L1458)): the view declares a tick requirement that the graph aggregates instead (key L2).
- SwiftUI [`ProgressView`](https://developer.apple.com/documentation/swiftui/progressview) and [`ProgressViewStyle`](https://developer.apple.com/documentation/swiftui/progressviewstyle) supply the vocabulary: `value` and `total`, a label, a `currentValueLabel`, and styles chosen with `progressViewStyle(_:)`.

## API direction

The catalogue's calls are the API: a `ProgressView` with a value is determinate, and without one it is indeterminate.

```swift
ProgressView(0.4, label: [span("40% ", .strong), span("12 MB", .muted)])
ProgressView(0.85, label: "85%").tone(.success)
ProgressView(nil, label: "Preparing…")
ProgressView(0)
```

The value is clamped to 0 through 1. The label is a string or spans, and `tone(_:)` names the fill's role.

## State model

Schema: [README](../../design.md#state-model-table). The `Binding` rows are app-owned display data, plain initializer parameters redeclared on every update (key D2); the view writes none of them.

| State            | Owner       | Type                    | Reset or clamp rule                                                                                                                                        |
| ---------------- | ----------- | ----------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------- |
| value            | Binding     | `Double?`               | clamped to 0 through 1 each render; `nil` selects the indeterminate bar                                                                                    |
| label            | Binding     | `Text` spans            | app content; wraps in its column                                                                                                                           |
| tone             | Binding     | `tone(_:)` role         | colours the fill; none or `neutral` draws in `accent`                                                                                                      |
| clock            | Environment | instant                 | graph-owned (key L1): the app or the runtime supplies it; the view stores none                                                                             |
| slide position   | derived     | fraction of the track   | recomputed each render from the clock, as a spinner's frame is; never stored (key L3)                                                                      |
| tick requirement | derived     | frame interval, or none | while indeterminate, the interval of the animation; none when determinate; recomputed on every update and aggregated by the graph over live nodes (key L2) |

The view stores no state, so it has no `NodeState` row and no responder.

## Key table

Schema: [README](../../design.md#key-table).

None. The view is not focusable and consumes no key input.

## Mouse table

Schema: [README](../../design.md#mouse-table).

None. The view has no pointer regions and consumes no pointer input.

## Sizing

Schema: [README](../../design.md#sizing-table). The fixture is the `40% 12 MB` row.

| Proposal  | Result | Rule                                                             |
| --------- | ------ | ---------------------------------------------------------------- |
| nil x nil | 14x1   | Ideal: the 4-cell track, one blank cell, and the 9-cell label.   |
| 14 x 1    | 14x1   | Tight fit: the ideal width, so the track keeps its 4 cells.      |
| 40 x nil  | 40x1   | The track takes what the label and the gap leave: 30 cells.      |
| 80 x nil  | 80x1   | Over maximum: no cap; the track takes the extra width, 70 cells. |

Below the 4-cell track floor the catalogue draws no state; the label is content and wraps by the [Text](../primitives/text.md) rules.

## Environment

- `secondary`: the label ([text roles](../tokens.md#text-roles)).
- `accent`: the fill with no tone and with `neutral`. Tones `success`, `warning`, `error`, `info`: [hue roles](../tokens.md#hue-roles).
- `border`: the bar track.
- `bar.fill` and `bar.track`: the bar glyphs ([bars and ramps](../tokens.md#bars-and-ramps); key K9).

## Primitive dependencies

- [Text](../primitives/text.md) (`ready`): the label, wrapping in its column.
- [Linear stacks](../primitives/stacks.md) (`ready`): the bar row, and the label after it.

## Requirements

- `progress draws the bar first and the label after it in the secondary role` (Kind states: Default)
- `progress fills round(value × cells) cells and clamps the value to 0 through 1` (Kind states)
- `progress keeps at least four track cells` (Kind states)
- `progress draws a bar with no label across the whole row` (Kind states: Default)
- `progress without a value draws a fill 30% of the track wide, sliding from the left edge` (Kind states: Default)
- `progress tone colours the fill, and neutral and no tone fill in accent` (Kind states: Default)
- `progress fill and track differ by glyph under NO_COLOR` (Degradation)

### Pointer

- `progress takes no focus, keys or pointer input` (Key table; Mouse table)

### Clock

- `progress frame derives from the supplied clock and stores no state` (State model: slide position)
- `progress declares a tick requirement only while indeterminate` (State model: tick requirement)

## Degradation

- ASCII-only: the bar draws `#` for fill and `.` for track.
- `NO_COLOR` and 16-colour: roles resolve to their fallbacks per the [roles](../tokens.md#roles) rules. The fill and track differ by glyph, and a toned bar says what its tone means in its label.
- A label wraps by the [Text](../primitives/text.md) rules at any width; nothing is truncated or dropped.

## Open questions

- **The fill for `neutral`.** The kind fills `neutral` in `accent`, as the reference does, where the [tone marks](../tokens.md#tone-marks) map `neutral` to `primary`; [badge](badge.md#drawing) fills its own `neutral` in `primary`, and [seg](seg.md#open-questions) asks the same question of its own. The alternative fills `neutral` in `primary`, so a neutral bar is distinct from an untoned one and the tone means the same on every kind.

- **The row's order.** The kind draws the reference's row: the bar first, then the label after one blank cell in `secondary`. The alternative is the widget's row: the label first in `primary`, the bar after it, and the percent after the bar.

  Reference row (drawn on this page):

  ```text
  ████████████░░░░░░░░░░░░░░░░░░ 40% 12 MB
  ```

  Widget row (alternative):

  ```text
  Downloading ██████████░░░░░░░░░░░░░░░░ 40%
  ```

- **The indeterminate form.** The kind draws a bar with a fill 30% of the track wide, sliding from the left edge. The alternative is a spinner glyph before the label, with its frames in [spinners](../tokens.md#spinners); the label starts at column 2 for every frame set.

  Sliding bar at its first frame (drawn on this page):

  ```text
  █████████░░░░░░░░░░░░░░░░░░░░ Preparing…
  ```

  Spinner (alternative):

  ```text
  ⠋ Preparing…
  ```

- **Shimmer and elapsed time (key L5).** The omp2 review puts shimmer, omp2's brightness crest sweeping across text ([anim.rs#L252-L262](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/anim.rs#L252-L262)), and elapsed time, a running count since a start instant, into 1.0 beside the indeterminate form. [Spinners](../tokens.md#spinners) names the spinner as the catalogue's only animation, and no catalogue doc defines shimmer or elapsed time. The open part is whether shimmer and elapsed time ship in 1.0, and whether each is a style of this kind or a separate kind; the drawings above show the kind without either.
