---
kind: view
status: implemented
wire: kv
swift: KV
page: Data
group: data
milestone: 1
cells: drawn
described: true
props:
- items
- layout
---

# KV

`kv` (`KV`) is a read-only list of key and value pairs: each key in `secondary`, its value beside it. It has no focus, keys or pointer behaviour; use it for status and metadata lists, not inputs.

## Kind states

The kind draws two layouts. `grid`, the default, is a two-column grid: a key column as wide as the widest key, in `secondary`, then two blank cells, then the values, which start in one column for every row and wrap inside it. `inline` puts every pair on one line, `key value`, joined by `·` in `border`, and wraps between pairs: no line starts or ends with a separator, and a pair breaks inside itself only when it alone is wider than the line, by word like a value. The widest key sets the column even when only part of a long list is on screen, so the values stay put as the list scrolls.

Keys do not wrap in a grid row, because the key column is as wide as the widest key. When the value column would be narrower than 8 cells, the row stacks: the key sits on its own line and the value starts at column 0 and wraps within the row width. A key in a stacked row wraps only when it is wider than the row, and then it breaks between grapheme clusters, the same as a value; nothing is truncated or dropped. The catalogue does not draw a stacked row.

Keys and values are spans: a span's tokens colour it, and a key span keeps `secondary` unless it names a hue.

The catalogue has one state, `default`: a grid of four pairs, then an inline line of three, stacked with no gap. Nothing in it wraps at 40 columns, so the two widths draw the same rows.

### Default

#### 80 columns

```wireframe 80x5 id=default-80
context    prod
namespace  default
pods       9 running
region     eu-west-1
branch main · ahead 2 · dirty yes
```

```text
Callouts (80x5, 0-based):
1. r0-r3 c0-c8  Key column -- `secondary`, as wide as the widest key (`namespace`, 9 cells); keys never wrap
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
branch main · ahead 2 · dirty yes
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
branch main · ahead 2 · dirty yes
```

```text
Callouts (40x5, 0-based):
1. r0-r3 c0-c8  Key column -- `secondary`, as wide as the widest key (`namespace`, 9 cells); keys never wrap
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
branch main · ahead 2 · dirty yes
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
branch main | ahead 2 | dirty yes
```

```text
Callouts (40x5, 0-based):
1. r0-r3 c0-c8  Key column -- `secondary`, as wide as the widest key (`namespace`, 9 cells); keys never wrap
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
branch main | ahead 2 | dirty yes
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

## Prior art

- omp2 Fact, [fact.rs](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/fact.rs#L15-L25), defines the label/value row. Its geometry is at [#L74-L114](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/fact.rs#L74-L114) and its paint at [#L131-L215](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/fact.rs#L131-L215). Copy the inline/stacked split and the wrap under the value column. The gap is two cells (`sm`), the reference grid's 14 px column gap, a stack's `spacing: .sm`, where Fact's is one column (key B4). Fact stacks when the label, the gap, and the value's minimum width do not fit ([L94-L98](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/fact.rs#L94-L98)). The grid is the reference's `grid` layout, a shared key column (see Open questions). Reject the `<fact>` markup tag (key A5) and the omp2-only `color` prop: colour is a span token that names a role (keys B6 and J4; see Styling).
- SwiftUI's `LabeledContent` gives the one-pair shape. Its label is drawn in the secondary style and its content in the primary style.

## API direction

```swift
KV([
    KVItem("context", [span("prod", .error, .strong)]),
    KVItem("namespace", "default"),
])

KV(
    [
        KVItem("branch", "main"),
        KVItem("ahead", "2"),
    ],
    layout: .inline
)
```

A `KVItem` takes a key and a value, each as spans. `KVLayout` has `grid` (the default) and `inline`.

### Styling

Style the spans, not the list: a value is `span("prod", .error, .strong)`, and its tokens name roles, never colours (key J1). A key span keeps `secondary` unless it names a hue. There is no `color` prop.

## State model

Schema: [README](../../design.md#state-model-table). KV holds no `NodeState`.

| State  | Owner   | Type                 | Reset or clamp rule                                                     |
| ------ | ------- | -------------------- | ----------------------------------------------------------------------- |
| items  | App     | `[KVItem]`           | app-owned, passed on every update; KV keeps no copy                     |
| layout | App     | `KVLayout`           | `grid` unless the app sets `inline`; read on every render               |
| widths | derived | key and value column | recomputed at the proposed width on every layout (Sizing); never stored |

## Key table

KV handles no keys and joins no focus ring, so every key bubbles (key E3).

## Mouse table

KV installs no pointer handler: no region is a hit target, and every pointer event bubbles (key F1).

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
- Tones `success`, `warning`, `error`, and `accent`: [hue roles](../tokens.md#hue-roles).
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

KV is a stateless list of app-supplied spans: its styling comes from roles in the environment, and its layout is deterministic integer layout.

## Open questions

- **A shared key column.** The catalogue's `grid` puts every value two cells (`sm`) after the widest key, so the values line up. The alternative gives each value one column after its own key, so each row is as narrow as it can be and the values do not line up. This page draws the shared column, as the reference's grid does.

  Shared column (drawn on this page):

  ```text
  context    prod
  namespace  default
  pods       9 running
  region     eu-west-1
  ```

  Own column (alternative):

  ```text
  context prod
  namespace default
  pods 9 running
  region eu-west-1
  ```
