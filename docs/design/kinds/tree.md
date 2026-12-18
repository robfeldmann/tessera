---
kind: view
status: implemented
wire: tree
swift: Tree
page: Data
group: data
milestone: 2
cells: drawn
described: true
props:
- nodes
---

# Tree

A hierarchy of items, one row each, indented by depth, with a chevron on every item that has children. A reader opens and closes parents; the tree has no selection, only a cursor of its own that the keys act on and the program hears of.

TSP reference: `elements/data.md#tree`.

## Anatomy

Each row, left to right: the gutter, two cells per level of depth, the chevron and a blank, the icon slot, and the label.

- **Chevron.** `▾` on an open parent and `▸` on a closed one, in `secondary`. A leaf keeps the chevron's two cells blank, so labels at one depth line up. An item is a parent only when it has at least one child; an open item with no children is a leaf.
- **Cursor.** The reference defines no event for a row cursor, so the tree keeps one of its own: it starts on the first row, and the program never sets it. Whenever the cursor comes to rest on another row the tree sends `cursor` with the row's `id`, to the program's `onCursor` handler when it has one; the start on the first row is not a move and sends nothing, and a cursor that stays on its row sends nothing. The cursor row draws the `selection.bar` `▌` in the gutter and the selection fill after it: `selection.fill` while the tree is focused, `selection.inactive` otherwise. When the cursor's row folds away under a closing parent, the cursor moves to that parent and the tree sends `cursor` for it; when the program's `nodes` change and the cursor's row is gone, the cursor moves to the nearest parent that shows, else the first row, and the tree sends `cursor` for that row too.
- **Guides.** Under an open parent, `│` in `border` stands in its chevron column beside every row it holds.
- **Gutter.** Two cells: the bar and a blank on the cursor row, blank elsewhere.
- **Icon slot.** The node's icon in `accent`, then blanks to fill the slot. The slot is two cells in the Unicode charset and four in ASCII, whose icon forms such as `[D]` are three cells wide, so labels at one depth line up in either. An icon with no glyph in the active charset, or a name the catalogue does not know, leaves the slot blank.
- **Label.** The node's text or spans, in `primary` unless a span says otherwise. A label wider than the room left truncates at its end with `…`; rows never wrap.

Items start closed unless `open`. The tree keeps open state itself: `open` sets where an item starts, a reader's toggles hold from then on, and a changed `open` overrides them, as the reference says. The tree is as tall as its visible rows.

### Left out

- **Hover.** The `hover` fill behind a row is not drawn: a move over a row changes nothing.

## States

The catalogue's states, drawn at 80 and at 40 columns at their natural height. Icons draw their Unicode glyphs from the [icon catalog](../tokens.md#icon-catalog). The default state draws a focused tree, the preview an unfocused one.

### default

An open folder holding two files and a closed folder, an open folder with no children, and a file at the top level.

```wireframe 80x6 id=default-80
▌ ▾   src
  │   ▯ main.rs
  │   ▯ lib.rs
  │ ▸   kinds
      docs
      Cargo.toml
```

```text
── chars ──
▌ ▾   src
  │   ▯ main.rs
  │   ▯ lib.rs
  │ ▸   kinds
      docs
      Cargo.toml
── style ──
abcbbbdddbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
..e...a.fffffff
..e...a.gggggg
..e.g...fffff
......ffff
......ffffffffff
── legend ──
a  fg=accent -- `selection.bar` while focused, icons
b  bg=selection.fill -- the cursor row: the fill starts after the bar
c  fg=secondary bg=selection.fill -- the chevron on the cursor row
d  fg=primary bg=selection.fill -- the label on the cursor row
e  fg=border -- guides
f  fg=primary -- labels
g  fg=secondary -- chevrons, muted text
```

```text
Callouts (80x6, 0-based):
1. r0 c0            Cursor -- `selection.bar` (`▌`) in `accent`, the tree focused; the fill starts after it
2. r0 c2            Open parent -- `▾` in `secondary`; a click closes it
3. r0 c4-c5         Empty icon slot -- `folder` has no Unicode glyph, so its two cells stay blank and the labels still line up
4. r1-r3 c2         Guide -- `│` in `border` under the open parent, beside each of its descendants
5. r1 c6            Icon -- `file-code` (`▯`) in `accent`, one blank, then the label
6. r2 c8-c13        Styled label -- a `muted` span draws in `secondary`
7. r3 c4            Closed parent -- `▸`; its child `data.rs` is not drawn
8. r4 c6-c9         Leaf -- `docs` is open but has no children, so it is a leaf: no chevron, its two cells kept
9. r5 c6-c15        Leaf -- `file` has no Unicode glyph either
```

```wireframe 40x6 id=default-40
▌ ▾   src
  │   ▯ main.rs
  │   ▯ lib.rs
  │ ▸   kinds
      docs
      Cargo.toml
```

```text
Callouts (40x6, 0-based):
1. r0-r5            Narrow -- the same rows; a label wider than the tree truncates at its end with `…`
```

```wireframe 40x6 id=default-ascii-40
> - [D] src
  |       main.rs
  |       lib.rs
  | + [D] kinds
    [D] docs
    [F] Cargo.toml
```

```text
Callouts (40x6, 0-based):
1. r0 c0            ASCII cursor -- `>`; without colour the fill is reverse video, the bar cell excepted
2. r0 c2            ASCII chevrons -- `-` open, `+` closed
3. r0 c4-c7         Four-cell icon slot -- `folder` draws `[D]` and a blank
4. r1 c6-c9         Blank slot -- `file-code` has no ASCII form; `main.rs` lines up with `kinds`
5. r1-r3 c2         ASCII guide -- `|`
```

### preview

The preview: an open folder with a file and a closed folder, and a file.

```wireframe 80x4 id=preview-80
▌ ▾   src
  │   ▯ main.rs
  │ ▸   kinds
      Cargo.toml
```

```text
── chars ──
▌ ▾   src
  │   ▯ main.rs
  │ ▸   kinds
      Cargo.toml
── style ──
abcbbbdddbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
..e...f.ggggggg
..e.a...ggggg
......gggggggggg
── legend ──
a  fg=secondary -- chevrons, the unfocused `selection.bar`
b  bg=selection.inactive -- the cursor row while the tree is not focused
c  fg=secondary bg=selection.inactive
d  fg=primary bg=selection.inactive
e  fg=border -- guides
f  fg=accent -- icons
g  fg=primary -- labels
```

```text
Callouts (80x4, 0-based):
1. r0 c0            Cursor, unfocused -- `selection.bar` in `secondary`, then the `selection.inactive` fill
2. r0 c2            Open parent
3. r2 c4            Closed parent, one level in
```

```wireframe 40x4 id=preview-40
▌ ▾   src
  │   ▯ main.rs
  │ ▸   kinds
      Cargo.toml
```

```text
Callouts (40x4, 0-based):
1. r0-r3            Narrow -- the same rows
```

## Key table

The keys reach the tree while it has focus; it takes focus as a single stop. The key legend lists ↑ and ↓ as `move`, and → and ← as one `open` entry on a parent, where → shows its children or steps into them and ← folds it; ← alone, which moves the cursor to the parent from a leaf or from a closed parent below the top level, is its own `out` entry; Home, End, Enter and Space are not listed, since `move` and `open` stand for them. Moves change the tree's own cursor and send `cursor` with the row's id; opening or closing a parent sends the reference's `toggle` with the item's id as `key` and `collapsed`. The keys act on the tree's own state, so they are declared whether or not the program reads `cursor`.

| Key            | Precondition                                                 | Effect                                                                                  | Consumed |
| -------------- | ------------------------------------------------------------ | --------------------------------------------------------------------------------------- | -------- |
| ↓, ↑           | a row after or before the cursor                             | moves the kind's own cursor to the next or the previous row; sends `cursor` with its id | yes      |
| ↓, ↑           | no row further that way                                      | nothing moves; the key stops here                                                       | yes      |
| Home, End      | always                                                       | moves the kind's own cursor to the first or the last row; sends `cursor`                | yes      |
| →              | the cursor on a closed parent                                | sends `toggle` with `collapsed = false`; the parent opens                               | yes      |
| →              | the cursor on an open parent                                 | moves the kind's own cursor to its first child; sends `cursor`                          | yes      |
| →              | the cursor on a leaf                                         | none                                                                                    | no       |
| ←              | the cursor on an open parent                                 | sends `toggle` with `collapsed = true`; the parent closes                               | yes      |
| ←              | the cursor on a closed parent or a leaf, below the top level | moves the kind's own cursor to the item's parent; sends `cursor`                        | yes      |
| ←              | the cursor on a closed parent or a leaf at the top level     | none                                                                                    | no       |
| Enter, Space   | the cursor on a parent                                       | sends `toggle` with the new `collapsed`; the parent opens or closes                     | yes      |
| Enter, Space   | the cursor on a leaf                                         | none                                                                                    | no       |
| PgDn, PgUp     | always                                                       | none; the tree does not scroll itself                                                   | no       |
| Tab, Shift-Tab | always                                                       | none; focus moves to the next or the previous stop                                      | no       |

## Mouse table

| Event | Region  | Precondition | Effect                                                                                                                                  | Consumed |
| ----- | ------- | ------------ | --------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| click | Chevron | a parent     | focuses the tree, moves its cursor to the row, sends `cursor` when the row is another one, then sends `toggle` with the new `collapsed` | yes      |
| click | Label   | always       | focuses the tree and moves its cursor to the row; sends `cursor` when the row is another one                                            | yes      |
| move  | Row     | always       | the `hover` fill behind the row; sends nothing                                                                                          | no       |

## Colour

| Part                    | Role                                                      |
| ----------------------- | --------------------------------------------------------- |
| chevron                 | `secondary`                                               |
| cursor row, focused     | `selection.bar` in `accent`, then `selection.fill`        |
| cursor row, not focused | `selection.bar` in `secondary`, then `selection.inactive` |
| guides                  | `border`                                                  |
| hover                   | `hover` fill behind the row                               |
| icon                    | `accent`                                                  |
| label                   | `primary`, or its spans' roles                            |

## Degradation

- ASCII: the chevrons are `-` (open) and `+` (closed), the guide `|`, the bar `>`, the truncation mark `~`; icons take their ASCII forms from the [icon catalog](../tokens.md#icon-catalog) in a four-cell slot, so `folder` draws `[D]` and `file` `[F]`, and `file-code`, which has none, leaves its slot blank.
- `NO_COLOR`: guides, chevrons and icons lose their hue and keep their shapes; the cursor row's fill is reverse video, the bar cell excepted.

## Open questions

- **Blank folders.** In the Unicode charset `folder`, `folder-open` and `file` have no glyph, so a tree of folders and files draws blank icon slots until a Nerd Font is in use; folders still read by their chevrons, but an empty folder reads as a file (owner to weigh).
- **Keys beyond the reference.** The reference's tree is pointer-only, toggled by its chevrons; in a terminal it must be reachable by keyboard, so the tree keeps a cursor of its own and sends `toggle` from Enter, Space, ← and →.
- **Cursor event.** The reference's tree sends nothing for a row cursor, since it has none; the tree sends `cursor` with the row's `id` whenever its cursor comes to rest on another row, so a program can show the row's detail beside it (owner decision).
- **Kept slot.** The [Icon](icon.md) page closes a row up around an icon with no glyph; the tree keeps the two cells, as the reference keeps an empty slot for an unknown name, so labels at one depth line up (owner to weigh).
