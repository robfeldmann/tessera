---
kind: view
status: implemented
wire: kv
swift: KeyValueView
page: Data
group: data
milestone: 1
cells: drawn
described: true
props:
- items
- layout
---

# KeyValueView

`kv` (`KeyValueView`) is a read-only list of key and value pairs: each key in `secondary`, its value beside it. It has no focus, keys or pointer behaviour; use it for status and metadata lists, not inputs.

The view is public: its DocC page shows it and says how to use it, and this page keeps the rules. It is not lazy, so it is for short lists. Short of rows, it cuts long pairs before it loses one: a stack shrinks it no further than a row for each pair (two when the value is under its key, and in the inline layout one for each line of pairs), the rows to spare go from the top, and each cut pair ends with the truncation mark, as a `Text` does. Where even that does not fit, the pairs with no row left are not drawn.

## Kind states

The kind draws two layouts. `grid`, the default, has two columns: the keys, in `secondary`, padded to the longest of them, then two blank cells, then the values, which all start at the same column and wrap within it. `inline` runs the pairs along the line, `key value` after `key value` with `·` in `border` between them, and breaks between pairs: no line starts or ends with a separator, and a pair is split only when it alone is wider than the line, by word like a value. Every key counts towards the column's width, including those a long list has not scrolled into view, so scrolling never moves the values.

A grid row never wraps its key, since the column is sized to the longest one. When the value column would be narrower than 8 cells, the row stacks: the key sits on its own line and the value starts at column 0 and wraps within the row width. A key in a stacked row wraps only when it is wider than the row, and then it breaks between grapheme clusters, the same as a value; nothing is truncated or dropped. The catalogue does not draw a stacked row.

Both halves of a pair are spans, so their tokens colour them; a key stays `secondary` unless a token names a hue.

A pair may also carry an icon and a tone. The icon draws before the value with one blank after it (none when the value is empty), in the tone's role, or in `accent` with no tone; a value that wraps keeps the icon with its first word when the two fit the column, breaking before the icon rather than between the two, and where they cannot fit a row the icon ends its row and the word starts the next (whole if it fits, broken by character if not), the icon itself splitting only in a column narrower than the icon, which only the 4-cell ASCII icon `[ok]` meets (at 3 columns); the value keeps `primary` or its spans' roles, so a toned icon leaves the text as it was (the status segment lifts its text to `primary` beside a toned icon, and a value is `primary` already). A pair with a tone and no icon to draw, because it has none or the charset has no glyph for it, colours its value in the tone's role instead, except a span that names a role of its own. This tone differs from a [table](table.md#cells) cell's, which colours the icon and the text together. Values align on the start of the value column, not on their text: a value with no icon starts its text where the other values draw their icons, and the text after an icon starts after the icon and its blank (see the wireframes below). The icon is drawn with the value, not written into it: it counts in the width of the value column and in wrapping, in the grid and in the inline layout, and a value that wraps keeps the icon with its first word, but the value's text, and any name made from it, holds no icon.

The catalogue has two states. `default` is a grid of four pairs, then an inline line of three, stacked with no gap; nothing in it wraps at 40 columns, so the two widths draw the same rows. `tone` shows the icon and the tone.

### Default

#### 80 columns

```wireframe 80x5 id=default-80
context    prod
namespace  default
pods       9 running
region     eu-west-1
branch main · ahead 2 · draft yes
```

```text
Callouts (80x5, 0-based):
1. r0-r3 c0-c8  Key column -- `secondary`, sized to its longest key (`namespace`, 9 cells); keys never wrap
2. r0-r3 c9-c10  Gap -- two cells, the reference's 14 px column gap
3. r0-r3 c11-c79  Value column -- `primary`, or the value's span tokens; values wrap within the column
4. r0  context -- `prod` in `error` bold
5. r2  pods -- `9 running` in `success`
6. r3  region -- a muted key span (`secondary`, as every key) and a mono value span, which cells draw like any value
7. r4  Inline layout -- every pair on one line, `key value`, pairs joined by ` · ` in `border`; it wraps between pairs, never inside one
```

```text
── chars ──
context    prod
namespace  default
pods       9 running
region     eu-west-1
branch main · ahead 2 · draft yes
── style ──
AAAAAAA....BBBB
AAAAAAAAA..CCCCCCC
AAAA.......DDDDDDDDD
AAAAAA.....CCCCCCCCC
AAAAAA.CCCC.E.AAAAA.C.E.AAAAA.CCC
── legend ──
.  default
A  fg=secondary -- keys
B  fg=error bold -- a value span with the error and strong tokens
C  fg=primary -- values
D  fg=success -- a value span with the success token
E  fg=border -- the separator between inline pairs
```

#### 40 columns

```wireframe 40x5 id=default-40
context    prod
namespace  default
pods       9 running
region     eu-west-1
branch main · ahead 2 · draft yes
```

```text
Callouts (40x5, 0-based):
1. r0-r3 c0-c8  Key column -- `secondary`, sized to its longest key (`namespace`, 9 cells); keys never wrap
2. r0-r3 c9-c10  Gap -- two cells, the reference's 14 px column gap
3. r0-r3 c11-c39  Value column -- `primary`, or the value's span tokens; values wrap within the column
4. r0  context -- `prod` in `error` bold
5. r2  pods -- `9 running` in `success`
6. r3  region -- a muted key span (`secondary`, as every key) and a mono value span, which cells draw like any value
7. r4  Inline layout -- every pair on one line, `key value`, pairs joined by ` · ` in `border`; it wraps between pairs, never inside one
```

```text
── chars ──
context    prod
namespace  default
pods       9 running
region     eu-west-1
branch main · ahead 2 · draft yes
── style ──
AAAAAAA....BBBB
AAAAAAAAA..CCCCCCC
AAAA.......DDDDDDDDD
AAAAAA.....CCCCCCCCC
AAAAAA.CCCC.E.AAAAA.C.E.AAAAA.CCC
── legend ──
.  default
A  fg=secondary -- keys
B  fg=error bold -- a value span with the error and strong tokens
C  fg=primary -- values
D  fg=success -- a value span with the success token
E  fg=border -- the separator between inline pairs
```

#### 40 columns, ASCII

The separator `·` is not ASCII; it becomes `|`.

```wireframe 40x5 id=default-ascii-40
context    prod
namespace  default
pods       9 running
region     eu-west-1
branch main | ahead 2 | draft yes
```

```text
Callouts (40x5, 0-based):
1. r0-r3 c0-c8  Key column -- `secondary`, sized to its longest key (`namespace`, 9 cells); keys never wrap
2. r0-r3 c9-c10  Gap -- two cells, the reference's 14 px column gap
3. r0-r3 c11-c39  Value column -- `primary`, or the value's span tokens; values wrap within the column
4. r0  context -- `prod` in `error` bold
5. r2  pods -- `9 running` in `success`
6. r3  region -- a muted key span (`secondary`, as every key) and a mono value span, which cells draw like any value
7. r4  Inline layout -- every pair on one line, `key value`, pairs joined by ` | ` in `border`; it wraps between pairs, never inside one
```

```text
── chars ──
context    prod
namespace  default
pods       9 running
region     eu-west-1
branch main | ahead 2 | draft yes
── style ──
AAAAAAA....BBBB
AAAAAAAAA..CCCCCCC
AAAA.......DDDDDDDDD
AAAAAA.....CCCCCCCCC
AAAAAA.CCCC.E.AAAAA.C.E.AAAAA.CCC
── legend ──
.  default
A  fg=secondary -- keys
B  fg=error bold -- a value span with the error and strong tokens
C  fg=primary -- values
D  fg=success -- a value span with the success token
E  fg=border -- the separator between inline pairs
```

### Tone

A fact may carry an icon and a tone: the icon draws before the value with one blank after it, in the tone's role, and a fact with a tone and no icon colours its value instead. The state shows a fact for each tone with an icon, a fact with a tone and no icon, a fact with an icon and no tone, and an inline line of the same kinds of fact.

#### 80 columns

```wireframe 80x12 id=tone-80
success  ✔ passing
warning  ⚠ 2 flaky
error    ✘ 1 failing
info     ℹ 3 notes
pending  ◷ queued
muted    ⏸ paused
neutral  ⌗ v1.2
accent   ϟ fast
user     ◯ kim
no icon  failing
no tone  ✔ passing
build ✔ passing · tests ✘ 1 failing · docs stale
```

```text
Callouts (80x12, 0-based):
1. r0-r8 c9-c10  Icon and blank -- the icon takes its tone's role, one blank cell after it; the key and the value are not changed, and the value starts at the next cell
2. r5  muted -- the icon draws in `secondary`, the role of the `muted` tone
3. r6  neutral -- the icon draws in `primary`, the role of the `neutral` tone
4. r9  no icon -- a tone with no icon colours the value in `error`; the value starts in the column where the other values' icons do
5. r10 no tone -- an icon with no tone stays `accent`
6. r11 Inline layout -- the icon before the value, one blank after it; `docs` has a tone and no icon, so `stale` takes `warning`
```

```text
── chars ──
success  ✔ passing
warning  ⚠ 2 flaky
error    ✘ 1 failing
info     ℹ 3 notes
pending  ◷ queued
muted    ⏸ paused
neutral  ⌗ v1.2
accent   ϟ fast
user     ◯ kim
no icon  failing
no tone  ✔ passing
build ✔ passing · tests ✘ 1 failing · docs stale
── style ──
AAAAAAA..BBCCCCCCC
AAAAAAA..DDCCCCCCC
AAAAA....EECCCCCCCCC
AAAA.....FFCCCCCCC
AAAAAAA..GGCCCCCC
AAAAA....AACCCCCC
AAAAAAA..CCCCCC
AAAAAA...HHCCCC
AAAA.....IICCC
AAAAAAA..EEEEEEE
AAAAAAA..HHCCCCCCC
AAAAA.BBCCCCCCC.J.AAAAA.EECCCCCCCCC.J.AAAA.DDDDD
── legend ──
.  default
A  fg=secondary -- keys; the `muted` icon, whose role is `secondary`
B  fg=success -- the `success` icon
C  fg=primary -- values; the `neutral` icon, whose role is `primary`
D  fg=warning -- the `warning` icon; the `docs` value, which has a tone and no icon
E  fg=error -- the `error` icon; the `no icon` value, which has a tone and no icon
F  fg=info -- the `info` icon
G  fg=pending -- the `pending` icon
H  fg=accent -- the `accent` icon; the icon of `no tone`, which has none
I  fg=user -- the `user` icon
J  fg=border -- the separator between inline pairs
```

#### 40 columns

The inline line wraps between its pairs.

```wireframe 40x13 id=tone-40
success  ✔ passing
warning  ⚠ 2 flaky
error    ✘ 1 failing
info     ℹ 3 notes
pending  ◷ queued
muted    ⏸ paused
neutral  ⌗ v1.2
accent   ϟ fast
user     ◯ kim
no icon  failing
no tone  ✔ passing
build ✔ passing · tests ✘ 1 failing
docs stale
```

```text
Callouts (40x13, 0-based):
1. r0-r8 c9-c10  Icon and blank -- the icon takes its tone's role, one blank cell after it; the key and the value are not changed, and the value starts at the next cell
2. r5  muted -- the icon draws in `secondary`, the role of the `muted` tone
3. r6  neutral -- the icon draws in `primary`, the role of the `neutral` tone
4. r9  no icon -- a tone with no icon colours the value in `error`; the value starts in the column where the other values' icons do
5. r10 no tone -- an icon with no tone stays `accent`
6. r11 Inline layout -- the icon before the value, one blank after it; `docs` has a tone and no icon, so `stale` takes `warning`; the line wraps between pairs and the separator at the break is dropped
```

```text
── chars ──
success  ✔ passing
warning  ⚠ 2 flaky
error    ✘ 1 failing
info     ℹ 3 notes
pending  ◷ queued
muted    ⏸ paused
neutral  ⌗ v1.2
accent   ϟ fast
user     ◯ kim
no icon  failing
no tone  ✔ passing
build ✔ passing · tests ✘ 1 failing
docs stale
── style ──
AAAAAAA..BBCCCCCCC
AAAAAAA..DDCCCCCCC
AAAAA....EECCCCCCCCC
AAAA.....FFCCCCCCC
AAAAAAA..GGCCCCCC
AAAAA....AACCCCCC
AAAAAAA..CCCCCC
AAAAAA...HHCCCC
AAAA.....IICCC
AAAAAAA..EEEEEEE
AAAAAAA..HHCCCCCCC
AAAAA.BBCCCCCCC.J.AAAAA.EECCCCCCCCC
AAAA.DDDDD
── legend ──
.  default
A  fg=secondary -- keys; the `muted` icon, whose role is `secondary`
B  fg=success -- the `success` icon
C  fg=primary -- values; the `neutral` icon, whose role is `primary`
D  fg=warning -- the `warning` icon; the `docs` value, which has a tone and no icon
E  fg=error -- the `error` icon; the `no icon` value, which has a tone and no icon
F  fg=info -- the `info` icon
G  fg=pending -- the `pending` icon
H  fg=accent -- the `accent` icon; the icon of `no tone`, which has none
I  fg=user -- the `user` icon
J  fg=border -- the separator between inline pairs
```

#### 40 columns, ASCII

The icons take their ASCII forms from the [icon catalog](../tokens.md#icon-catalog), which are as wide as `[!!]` and as narrow as `!`. Every value starts at the value column, icon or not, so the text after an icon of another width sits further right and the text of a value with no icon sits under the icons.

```wireframe 40x13 id=tone-ascii-40
success  [ok] passing
warning  [!] 2 flaky
error    [!!] 1 failing
info     (i) 3 notes
pending  [*] queued
muted    = paused
neutral  # v1.2
accent   ! fast
user     @ kim
no icon  failing
no tone  [ok] passing
build [ok] passing
tests [!!] 1 failing | docs stale
```

```text
Callouts (40x13, 0-based):
1. r0-r8 c9-c12  Icon and blank -- the icon takes its tone's role, one blank cell after it; the key and the value are not changed, and the value starts at the next cell (an ASCII icon is `[ok]`, `[!]`, `[!!]`, `(i)`, `[*]`, `=`, `#`, `!` or `@`, so the values do not line up)
2. r5  muted -- the icon draws in `secondary`, the role of the `muted` tone
3. r6  neutral -- the icon draws in `primary`, the role of the `neutral` tone
4. r9  no icon -- a tone with no icon colours the value in `error`; the value starts in the column where the other values' icons do
5. r10 no tone -- an icon with no tone stays `accent`
6. r11 Inline layout -- the icon before the value, one blank after it; `docs` has a tone and no icon, so `stale` takes `warning`; the line wraps between pairs and the separator at the break is dropped
```

```text
── chars ──
success  [ok] passing
warning  [!] 2 flaky
error    [!!] 1 failing
info     (i) 3 notes
pending  [*] queued
muted    = paused
neutral  # v1.2
accent   ! fast
user     @ kim
no icon  failing
no tone  [ok] passing
build [ok] passing
tests [!!] 1 failing | docs stale
── style ──
AAAAAAA..BBBBBCCCCCCC
AAAAAAA..DDDDCCCCCCC
AAAAA....EEEEECCCCCCCCC
AAAA.....FFFFCCCCCCC
AAAAAAA..GGGGCCCCCC
AAAAA....AACCCCCC
AAAAAAA..CCCCCC
AAAAAA...HHCCCC
AAAA.....IICCC
AAAAAAA..EEEEEEE
AAAAAAA..HHHHHCCCCCCC
AAAAA.BBBBBCCCCCCC
AAAAA.EEEEECCCCCCCCC.J.AAAA.DDDDD
── legend ──
.  default
A  fg=secondary -- keys; the `muted` icon, whose role is `secondary`
B  fg=success -- the `success` icon
C  fg=primary -- values; the `neutral` icon, whose role is `primary`
D  fg=warning -- the `warning` icon; the `docs` value, which has a tone and no icon
E  fg=error -- the `error` icon; the `no icon` value, which has a tone and no icon
F  fg=info -- the `info` icon
G  fg=pending -- the `pending` icon
H  fg=accent -- the `accent` icon; the icon of `no tone`, which has none
I  fg=user -- the `user` icon
J  fg=border -- the separator between inline pairs
```

## Prior art

- omp2 Fact, [fact.rs](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/fact.rs#L15-L25), defines the label/value row. Its geometry is at [#L74-L114](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/fact.rs#L74-L114) and its paint at [#L131-L215](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/fact.rs#L131-L215). Copy the inline/stacked split and the wrap under the value column. The gap is two cells (`sm`), the reference grid's 14 px column gap, a stack's `spacing: .sm`, where Fact's is one column (key B4). Fact stacks when the label, the gap, and the value's minimum width do not fit ([L94-L98](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/fact.rs#L94-L98)). The grid is the reference's `grid` layout, a shared key column (see Open questions). Reject the `<fact>` markup tag (key A5) and the omp2-only `color` prop: colour is a span token that names a role (keys B6 and J4; see Styling).
- SwiftUI's `LabeledContent` gives the one-pair shape. Its label is drawn in the secondary style and its content in the primary style.

## API direction

```swift
KeyValueView([
    KeyValueItem("context", [TextSpan("prod", tokens: [.error, .strong])]),
    KeyValueItem("namespace", "default"),
])

KeyValueView([
    KeyValueItem("branch", "main"),
    KeyValueItem("ahead", "2"),
])
.keyValueViewStyle(.inline)
```

A `KeyValueItem` takes a key and a value, each as spans, and optionally an `icon` and a `tone`: `KeyValueItem("build", "passing", icon: .check, tone: .success)`. `KeyValueViewStyle` has `grid` and `inline`, and `automatic`, the default, draws as `grid` and is sent with no layout. The reference's fact has no icon or tone; both are additions beyond it, listed under [Open questions](#open-questions).

### Styling

Style the spans, not the list: a value is `TextSpan("prod", tokens: [.error, .strong])`, and its tokens name roles, never colours (key J1). A key span keeps `secondary` unless it names a hue. There is no `color` prop; a program picks the colour of a status mark with `tone`, which takes a tone, never a colour.

## State model

Schema: [README](../../design.md#state-model-table). KeyValueView holds no `NodeState`.

| State  | Owner   | Type                 | Reset or clamp rule                                                     |
| ------ | ------- | -------------------- | ----------------------------------------------------------------------- |
| items  | App     | `[KeyValueItem]`     | app-owned, passed on every update; KeyValueView keeps no copy           |
| layout | App     | `KeyValueViewStyle`  | `grid` unless the app sets `inline`; read on every render               |
| widths | derived | key and value column | recomputed at the proposed width on every layout (Sizing); never stored |

## Key table

KeyValueView handles no keys and joins no focus ring, so every key bubbles (key E3).

## Mouse table

KeyValueView installs no pointer handler: no region is a hit target, and every pointer event bubbles (key F1).

## Sizing

Schema: [README](../../design.md#sizing-table). Mandatory rows: nil x nil, tight, under-minimum, over-maximum.

| Proposal  | Result | Rule                                                                                                          |
| --------- | ------ | ------------------------------------------------------------------------------------------------------------- |
| nil x nil | 20x4   | Default grid: key column 9, gap 2, widest value 9 (`9 running`, `eu-west-1`); a nil width does not wrap.      |
| 20 x 4    | 20x4   | Tight fit: the grid's ideal width, so no value wraps.                                                         |
| 33 x 1    | 33x1   | Inline: the line is 33 cells wide and fits on one row.                                                        |
| 80 x nil  | 20x4   | Over maximum: no stretch; the grid reports its measured width.                                                |
| 8 x nil   | 8 wide | Minimum: rows stack, each value starts at column 0 and wraps within 8 cells; the height is the wrapped lines. |

## Environment

- Key role `secondary`: [text roles](../tokens.md#text-roles).
- Value role `primary`: [text roles](../tokens.md#text-roles).
- Tones `success`, `warning`, `error`, and `accent`: [hue roles](../tokens.md#hue-roles); with `tone`, every tone, in the role of its name (`muted` in `secondary`, `neutral` in `primary`).
- Roles, never colours (key J1): a span token names a role (keys B6 and J4).

## Primitive dependencies

- [Text](../primitives/text.md) (`ready`): value wrapping and the stacked key.
- [Linear stacks](../primitives/stacks.md) (`ready`): the two-cell (`sm`) gap between key and value, and the stacked column (key B4).
- A grid layout of its own, which the stacks cannot be: the choice between the grid and stacked rows depends on the width the grid is offered, which only a layout sees, and no stack aligns every value to the widest key's column. The inline line is the tile flow the [stats](stats.md) strip uses, for the separator that is left out where a line starts.

## Requirements

- `kv draws the grid with a key column as wide as the widest key and values two cells (sm) after it, in one shared column` (Kind states: Default, 80 columns)
- `kv draws the inline layout as pairs on one line joined by a separator and wraps only between pairs` (Kind states: Default, inline line)
- `kv keeps a key on one line in a grid row` (Kind states: Default)
- `kv wraps a value within its column and stacks a row whose value column is narrower than 8 cells` (Kind states)
- `kv keeps the widest key's column while a long list scrolls` (Kind states)
- `kv draws the key in the secondary role and the value in the primary role` (Default)
- `kv colours a value span by its own tokens` (Default: error, success)

### Pointer

- `kv holds no node state and lets every key and pointer event bubble` (State model; Key table; Mouse table)

## Degradation

- `NO_COLOR`: the key and value text still separate the two parts. The secondary key stays dim per the [degradation ladder](../tokens.md#degradation-ladder). Hue tokens lose their colour; the text is unchanged.
- 16-colour: roles follow their slots columns in [roles](../tokens.md#roles) and the [degradation ladder](../tokens.md#degradation-ladder).
- Below 8 columns: the row stacks, and words break between grapheme clusters; nothing is truncated or dropped.

KeyValueView is a stateless list of app-supplied spans: its styling comes from roles in the environment, and its layout is deterministic integer layout.

## Open questions

- **Icon and tone beyond the reference.** The reference's fact has a key and a value only. A pair's `icon` and `tone` are additions for status marks whose colour the program picks (owner decision: the status segment's rule, the icon in the tone's role, or the text when there is no icon). The icon is one of the listed [icons](../tokens.md#icon-catalog), and `enabled`, the legacy dot, draws as it does in a table cell.
