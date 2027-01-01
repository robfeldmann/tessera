---
kind: view
status: implemented
wire: buttons
swift: Buttons
page: Input
group: input
milestone: 2
cells: drawn
described: true
props:
- label
- size
- variant
---

# Buttons

Groups related [buttons](button.md) into a single strip, where they sit edge to edge, share one action and a menu of its variants, or line up as tools.

How a program writes it is in the documentation of [`Buttons`](../../../Sources/TesseraWidgets/TesseraWidgets.docc/Extensions/Buttons.md).

TSP reference: `elements/input.md#buttons`.

The group never takes focus, and neither do its buttons. Each child keeps its own key, its own `click`, and its look and state inside the group; the group adds the shape around them and fits them to the width. `label` is the group's accessible name and draws nothing; `size` is every child's size, which in cells changes nothing ([Button](button.md#shape)).

## Anatomy

### Shape

| Look               | Drawing             | Children                                                                                                |
| ------------------ | ------------------- | ------------------------------------------------------------------------------------------------------- |
| `joined` (default) | `▐↩ Undo ┊ ↪ Redo▌` | one pair of caps around them all, a divider `┊` with a blank cell each side between them                |
| `split`            | `▐⇑ Deploy ┊ ˅▌`    | `joined` for two: the action, then its menu part, usually the icon-only `chev`                          |
| `toolbar`          | `▐ Find  ◉  ⋯  ⌫ ▌` | a raised well holding bare buttons, each with a blank cell each side, so neighbours sit two cells apart |

`joined` and `toolbar` are styles, set with `buttonsStyle(_:)` on a group or on anything that holds groups; `.automatic`, the default, draws `joined`. `split()` belongs to the group, because it says that the parts are one control, and it wins: a split group under `.buttonsStyle(.toolbar)` draws and is sent as `split`.

- Children lose their own caps and keep their colours: inside the group's `surface` fill a `default` child draws as it would alone, a `danger` child keeps its tint, a pressed child takes the accent tint over its own cells, a disabled one is dim, and a busy one shows the spinner. Two `primary` children, as in a primary split button, read as one solid pill, the divider in `contrast`.
- The divider is `divider.dotted` from the [divider glyphs](../tokens.md#divider-glyphs): a hairline inside a chip, lighter than the light line that frames panes, so stacked groups never read as one box.
- A child's key draws after its label inside the group, as on a lone button, and is bound by that child, as a [button's key](button.md#keys) is: pressing it sends the child's `click`.
- An icon-only child whose icon has no glyph draws its `title` (`help`) instead: the `search` icon has no Unicode glyph, so the toolbar's first button draws `Find`.

### Fitting

The group is a [priority row](../primitives/priority-row.md): when the width it is offered is less than its natural width, it drops whole children, lowest `layoutPriority` first and, among equals, the trailing one first, and draws the rest with the group's shape closed after the last one kept. It never truncates a child and never wraps. The group stays visible, so it declares the keys of its dropped children: such a key still sends that child's `click`, and the key legend lists it unless the child is busy, so an action that loses its button keeps its key. A dropped [menu](menu.md) keeps the keys of its rows, but not the key that opens it; a dropped child with no key is reachable by neither until the width returns, which `tessera check` reports.

## States

The catalogue's states, drawn at 80 and at 40 columns at their natural height. Icons draw the glyphs of the [icon catalog](../tokens.md#icon-catalog): `undo` ↩, `redo` ↪, `arrow-left` ←, `arrow-right` →, `rocket` ⇑, `chev` ˅, `run` ▶, `eye` ◉, `more` ⋯, `trash` ⌫, `bold` B, `italic` I and `code` ⟨; `search` has no Unicode glyph. A busy child draws the first braille [spinner](../tokens.md#spinners) frame, `⠋`.

### default

Two joined groups and a joined compact group with a danger, a disabled and a busy child; a primary and a default split button; a toolbar with a pressed, a disabled and a danger child; and a compact group with no style set, so joined, with a pressed child. The groups in a row are [`lg`](../tokens.md#spacing-scale) apart and the rows `md` apart.

```wireframe 80x5 id=default-80
▐↩ Undo ┊ ↪ Redo▌    ▐← ┊ Today ┊ →▌    ▐Keep ┊ Discard ┊ Commit ┊ ⠋ Saving▌

▐⇑ Deploy ┊ ˅▌    ▐▶ Run ┊ ˅▌

▐ Find  ◉  ⋯  ⌫ ▌    ▐B Bold ┊ I Italic ┊ ⟨ Mono▌
```

```text
Callouts (80x5, 0-based):
1. r0 c0-c16   Joined -- `History`: one raised chip, the children divided by `┊`; the label draws nothing
2. r0 c21-c35  Stepper -- `Dates`: two icon-only children around `Today`; `Previous` and `Next` are their tooltips
3. r0 c40-c75  Children keep their state -- `Discard` tinted in `destructive`, `Commit` dim, `Saving` with the spinner leading its label
4. r2 c0-c13   Primary split -- one solid accent pill; the divider and the `chev` in `contrast`
5. r2 c18-c28  Default split -- `Run` and its menu part on the raised fill
6. r4 c0-c16   Toolbar -- the well; `Find` for the glyphless `search`, `◉` pressed in the accent tint, `⋯` disabled, `⌫` in `destructive`
7. r4 c21-c48  Joined, compact -- `Bold` pressed: its cells take the accent tint inside the chip
```

```text
── chars ──
▐↩ Undo ┊ ↪ Redo▌    ▐← ┊ Today ┊ →▌    ▐Keep ┊ Discard ┊ Commit ┊ ⠋ Saving▌

▐⇑ Deploy ┊ ˅▌    ▐▶ Run ┊ ˅▌

▐ Find  ◉  ⋯  ⌫ ▌    ▐B Bold ┊ I Italic ┊ ⟨ Mono▌
── style ──
DEFFFFFMMMEFFFFFD....DEMMMFFFFFMMMED....DFFFFMMMKKKKKKKMMMNNNNNNMMMEFFFFFFFD

ACCBBBBBBCCCCA....DEFFFFMMMED

DFFFFFFIIINNNOOOD....DIIIIIIMMMEFFFFFFFMMMEFFFFFD
── legend ──
.  default
A  fg=accent -- the caps of a primary split button
B  fg=contrast bg=accent bold -- a primary label, `solid(accent)`
C  fg=contrast bg=accent -- an icon, the divider and the menu part on the solid fill
D  fg=surface -- the group's caps, in its fill colour
E  fg=accent bg=surface -- an icon or spinner on the raised fill
F  fg=primary bg=surface -- a label on the raised fill
I  fg=accent bg=faint(accent) -- a pressed child, `faint(accent)`
K  fg=destructive bg=faint(destructive) -- a danger child, `faint(destructive)`
M  fg=border bg=surface -- a divider and its blank cells
N  fg=disabled bg=surface -- a disabled child
O  fg=destructive bg=surface -- a danger icon in the toolbar's well
```

```wireframe 40x5 id=default-40
▐↩ Undo▌    ▐← ┊ Today ┊ →▌    ▐Keep▌

▐⇑ Deploy ┊ ˅▌    ▐▶ Run ┊ ˅▌

▐ Find  ◉  ⋯  ⌫ ▌    ▐B Bold ┊ I Italic▌
```

```text
Callouts (40x5, 0-based):
1. r0          Dropped -- each group gets a share of the row and drops its trailing children to fit it: `Redo`; `Discard`, `Commit` and `Saving`
2. r0 c12-c26  Stepper -- `Dates` needs less than the group beside it, so it is whole; in a narrower row a group whose children only make sense together drops them apart (see Open questions)
3. r2          The split buttons fit
4. r4          Dropped -- `Mono` from the compact group; the toolbar keeps all four, as the row gives the cells the compact group leaves to the group that dropped something
```

The row's division of its width is approximate here; the goldens hold the exact cells, as on [HStack](row.md).

### preview

Four stacked with no gap: a joined group, a decision group, a split button in the primary look and a toolbar.

```wireframe 80x4 id=preview-80
▐↩ Undo ┊ ↪ Redo▌
▐Keep ┊ Discard ┊ Commit ┊ ⠋ Saving▌
▐⇑ Deploy ┊ ˅▌
▐ Find  ◉  ⋯ ▌
```

```text
Callouts (80x4, 0-based):
1. r0 c0-c16   Joined -- `History`
2. r1 c0-c35   Decision -- `Keep`, the danger `Discard`, `Commit` disabled with the reason `Nothing to commit` as its tooltip, and the busy `Saving`
3. r2 c0-c13   Primary split -- `Deploy` and `Deploy options`
4. r3 c0-c13   Toolbar -- `Find`, `Preview` pressed, `More`
```

```wireframe 40x4 id=preview-40
▐↩ Undo ┊ ↪ Redo▌
▐Keep ┊ Discard ┊ Commit ┊ ⠋ Saving▌
▐⇑ Deploy ┊ ˅▌
▐ Find  ◉  ⋯ ▌
```

```text
Callouts (40x4, 0-based):
1. r1 c0-c35   The widest group takes 36 cells, so nothing drops
```

## Key table

The group declares the keys of its children, as [Fitting](#fitting) says, so a child it drops keeps its key; a key sends the `click` of the child it names ([Button](button.md#key-table)).

## Mouse table

The group handles no event of its own. A child handles the clicks on its own cells ([Button](button.md#mouse-table)): the child under the pointer underlines and sends its own `click` when the pointer is let go on it, and a press on one child let go on another sends neither's; a divider belongs to the child after it, so a click on a divider is that child's, and so is the blank a toolbar pads a child with; the group's caps belong to no child and neither does the well's own padding: a click there sends nothing and falls through to the views behind. Under `buttonPressArea(.adjacentRows)` a click on the blank row above or below the group is the child's in that column, and beside a cap it is no child's. The group hit-tests whole children, never cells inside one, so the drawing's glyph widths and fills never move a click from one child to another.

## Colour

The group's fill is a `default` button's: caps in `surface`, labels `primary` on `surface`, icons `accent`. The dividers are `border` on the fill. A primary split button is `solid(accent)` throughout, with its icon, divider and menu part in `contrast`, not bold. Each child's own look, pressed, danger or busy, is [Button's](button.md#colour) over its own cells; a disabled child draws `disabled` on the group's `surface` and no brackets, since the group's fill is the one fill under every child and its caps are the group's, where a lone disabled button draws brackets and no fill; a toolbar's danger child colours its icon `destructive` on the well.

## Degradation

- **`NO_COLOR`.** The group looks the way a `default` button on its own would: square brackets for caps, as the fill they would end is absent, and dividers around plain labels (`[↩ Roll back  ⇧ r ┊ Logs  l]`). A primary split button is reversed and bold end to end; a pressed child is reversed; a disabled child is dim. On a fill that reverse video paints, such as a [confirm](../widgets/confirm.md)'s row, a primary group draws without reverse video, bold between brackets, and a pressed child unreversed, as a lone [Button](button.md) does there. A danger child is plain, its verb or its tooltip carrying it.
- **ASCII.** The caps become `[` and `]`, the divider the `ascii` vertical `|`, icons their ASCII forms or none, and the spinner the `line` set's `|`. `search` has an ASCII form, `[/]`, so the toolbar draws it instead of `Find`. The preview, at 40 columns:

```wireframe 40x4 id=preview-ascii-40
[< Undo | > Redo]
[Keep | Discard | Commit | | Saving]
[^ Deploy | v]
[ [/]  o  ... ]
```

```text
Callouts (40x4, 0-based):
1. r0 c0-c16   Joined -- one pair of brackets, the children divided by `|` with a blank cell each side
2. r1 c25-c27  Divider, then spinner -- the divider at c25 and the busy child's `line` frame at c27; the spinner turns, the divider does not
3. r2 c0-c13   Split -- `^` for `rocket`, `v` for `chev`; reversed and bold without colour
4. r3 c0-c14   Toolbar -- `[/]` for `search`, `o` for the pressed `eye`, `...` for `more`; bare children padded one cell each side inside the brackets
```

## Open questions

- **Folding instead of dropping.** Proposed: dropped children are gone until the width returns, their keys in the legend. The alternative folds them into a `⋯` child at the end that opens a [menu](menu.md) of the dropped actions, which keeps them under the pointer at the cost of one more child and a layer. (owner to weigh)
- **Labels before buttons.** A labelled child with an icon could drop its label and keep its icon (`▐↩ ┊ ↪▌`) before any child drops, which keeps every action at a smaller width. The cost is a second fitting step the priority row does not have. (owner to weigh)
- **Groups that drop together.** A stepper (`← Today →`) is meaningless in part. The alternative gives its children one priority, so they drop as one, as the key legend drops equal priorities; the priority row drops equals one at a time. (owner to weigh)
- **The divider.** Proposed: `divider.dotted` (`┊`). The alternative is the light line (`│`), closer to the reference's hairline, which reads as a pane edge when groups stack and draws a broken box where their dividers fall a cell or two apart. (owner to weigh)
- **The toolbar's glyphless icon.** `Find` for `search` makes the toolbar uneven. The alternative gives `search` a Unicode glyph in the icon catalog. (owner to weigh)
