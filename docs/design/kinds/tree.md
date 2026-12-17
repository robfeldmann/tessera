---
kind: view
status: wireframed
wire: tree
swift: Tree
page: Data
group: data
milestone: 2
cells: fallback
described: true
props:
- nodes
---

# Tree

A hierarchy of items, one row each, indented by depth, with a chevron on every item that has children. A reader opens and closes parents; the tree has no selection.

TSP reference: `elements/data.md#tree`.

## Anatomy

Each row, left to right: two cells per level of depth, the chevron and a blank, the icon and a blank, and the label.

- **Chevron.** `▾` on an open parent and `▸` on a closed one, in `secondary`. A leaf keeps the chevron's two cells blank, so labels at one depth line up. An item is a parent only when it has at least one child; an open item with no children is a leaf.
- **Guides.** Under an open parent, `│` in `border` stands in its chevron column beside every row it holds.
- **Icon.** The node's icon in `accent`. An icon with no glyph in the active charset, or a name the catalogue does not know, leaves its two cells blank.
- **Label.** The node's text or spans, in `primary` unless a span says otherwise. A label wider than the room left truncates at its end with `…`; rows never wrap.

Items start closed unless `open`. The tree is as tall as its visible rows.

## Key table

The tree keeps open state itself: `open` sets where an item starts, and a reader's toggles hold from then on. The tree takes focus; the cursor row is view state the tree keeps, and its label draws bold in `focus` while the tree is focused.

| Input           | Effect                                                 |
| --------------- | ------------------------------------------------------ |
| `↑` `↓`         | move the cursor                                        |
| `→`             | open the cursor's parent, or move into its first child |
| `←`             | close the cursor's parent, or move to its parent       |
| `⏎`, `space`    | open or close the cursor's parent                      |
| click a chevron | open or close that parent                              |
| click a label   | nothing                                                |

## Events

| Event    | When                     | Value                                         |
| -------- | ------------------------ | --------------------------------------------- |
| `toggle` | a parent opens or closes | the item's id as `key`, and whether it closed |

Moving the cursor sends nothing.

## States

The catalogue's states, drawn at 80 and at 40 columns at their natural height. Icons draw their Unicode glyphs from the [icon catalog](../tokens.md#icon-catalog).

### default

An open folder holding two files and a closed folder, an open folder with no children, and a file at the top level.

```wireframe 80x6 id=default-80
▾   src
│   ▯ main.rs
│   ▯ lib.rs
│ ▸   kinds
    docs
    Cargo.toml
```

```text
── chars ──
▾   src
│   ▯ main.rs
│   ▯ lib.rs
│ ▸   kinds
    docs
    Cargo.toml
── style ──
a...bbb
c...d.bbbbbbb
c...d.aaaaaa
c.a...bbbbb
....bbbb
....bbbbbbbbbb
── legend ──
a  fg=secondary -- chevrons, muted text
b  fg=primary -- labels
c  fg=border -- guides
d  fg=accent -- icons
```

```text
Callouts (80x6, 0-based):
1. r0 c0            Open parent -- `▾` in `secondary`; a click closes it
2. r0 c2-c3         Empty icon slot -- `folder` has no Unicode glyph, so its two cells stay blank and the labels still line up
3. r1-r3 c0         Guide -- `│` in `border` under the open parent, beside each of its descendants
4. r1 c4            Icon -- `file-code` (`▯`) in `accent`, one blank, then the label
5. r2 c6-c11        Styled label -- a `muted` span draws in `secondary`
6. r3 c2            Closed parent -- `▸`; its child `data.rs` is not drawn
7. r4 c4-c7         Leaf -- `docs` is open but has no children, so it is a leaf: no chevron, its two cells kept
8. r5 c4-c13        Leaf -- `file` has no Unicode glyph either
```

```wireframe 40x6 id=default-40
▾   src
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

### preview

The preview: an open folder with a file and a closed folder, and a file.

```wireframe 80x4 id=preview-80
▾   src
│   ▯ main.rs
│ ▸   kinds
    Cargo.toml
```

```text
Callouts (80x4, 0-based):
1. r0               Open parent
2. r2               Closed parent, one level in
```

```wireframe 40x4 id=preview-40
▾   src
│   ▯ main.rs
│ ▸   kinds
    Cargo.toml
```

```text
Callouts (40x4, 0-based):
1. r0-r3            Narrow -- the same rows
```

## Colour

| Part       | Role                                |
| ---------- | ----------------------------------- |
| chevron    | `secondary`                         |
| cursor row | label bold in `focus` while focused |
| guides     | `border`                            |
| hover      | `hover` fill behind the row         |
| icon       | `accent`                            |
| label      | `primary`, or its spans' roles      |

## Degradation

- `NO_COLOR`: guides, chevrons and icons lose their hue and keep their shapes; the cursor row keeps its bold.
- ASCII: the chevrons are `-` (open) and `+` (closed), the guide `|`, the truncation mark `~`; icons take their ASCII forms from the [icon catalog](../tokens.md#icon-catalog), so `folder` draws `[D]` and `file` `[F]`, and `file-code`, which has none, leaves its slot blank.

## Open questions

- **Blank folders.** In the Unicode charset `folder`, `folder-open` and `file` have no glyph, so a tree of folders and files draws blank icon slots until a Nerd Font is in use; folders still read by their chevrons, but an empty folder reads as a file (owner to weigh).
- **Kept slot.** The [Icon](icon.md) page closes a row up around an icon with no glyph; the tree keeps the two cells, as the reference keeps an empty slot for an unknown name, so labels at one depth line up (owner to weigh).
