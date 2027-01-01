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

A hierarchy of items, one row each, indented by depth, with a chevron on every item that has children. A reader opens and closes parents; the tree has no selection, only a cursor that the keys act on, which the program can own and hear of.

TSP reference: `elements/data.md#tree`.

## Public view

`Tree` is the public view, over the program's own values: `Tree(files, children: \.children, selection: $path) { file in TreeItem(file.name) }`, with `.expanded($open)`, `.onSelect`, `.onActivate`, and `.empty`. It draws as the `tree` kind and keeps its wire; the string-keyed `TreeControl` over `TreeNode` stays behind `@_spi(Kinds)`. What differs from the rest of this page:

- **Selection.** The public view calls the cursor its selection and follows `List`: a `Value?`, a `Binding<Value>`, a `Binding<Value?>`, or none, when the tree keeps it itself. Over a `.constant` binding it does not move and no leaf activates, while branches still fold.
- **A row that goes.** When the data no longer holds the selected row, the next row that is not under it is selected, else the one before it.
- **A fold over the selection.** A person who folds a branch over the selected row selects the branch. A program that folds one through `expanded(_:)` leaves its binding as it is, and the bar is on the branch. A tree that keeps the selection moves it to the branch and tells `onSelect(_:)`. A selection that has never shown and is under a closed branch draws no bar, since that branch is not read.
- **Leaves and branches.** A value whose `children` is `nil` is a leaf; an empty collection is a branch with a chevron and nothing under it.
- **Open branches.** `expanded(_:)` binds the set of identities that are open. Without it the tree keeps them, and `TreeItem.expanded(_:)` says which start open. An identity the data does not hold keeps its fold, so a branch filtered out and restored is as it was.
- **Cost.** The rows are built once for the folds they show, and the children of a closed branch are never read.
- **Identity on the wire.** A `String` identity is sent as `id`. Any other sends the row's place beside it, so two that print alike do not collide.

## Anatomy

Each row, left to right: the gutter, two cells per level of depth, the chevron and a blank, the icon slot, and the label.

- **Chevron.** `▾` on an open parent and `▸` on a closed one, in `secondary`. A leaf keeps the chevron's two cells blank, so labels at one depth line up. Having children is what makes an item a parent: one without any is a leaf, even if it says it is open.
- **Cursor.** The row the keys act on. It carries the `selection.bar` `▌` in the gutter and the selection fill after it: `selection.fill` while the tree is focused, `selection.inactive` otherwise. The reference defines no event for a row cursor, so the cursor is either the tree's own or the program's.
  - A tree whose program does not call `cursor` keeps the cursor itself: it starts on the first row, a move changes it and sends nothing, and `onCursor` is never called. When the cursor's row folds away under a closing parent, the cursor goes to the nearest parent that still shows; when the program's `nodes` change and the cursor's item is gone, it goes to the first row, and so it does for a tree emptied and filled again.
  - A tree whose program calls `cursor` with an id, or `nil`, is owned by the program, as a table's `selected` row is: the program states the row, the tree never writes it, and a key or a click that asks for another row sends `cursor` with that row's `id` to `onCursor`, once and only when the program does not already state that row. The bar moves when the program states that row; a program that does not, keeps the bar where it was. A program that removes the cursor's row, or folds it away, states the next row in the same update, so the frame after it already names a row that is there; the tree sends nothing when its `nodes` change. A program that draws anything from the cursor, such as the detail of the row beside the tree, owns it.
  - A cursor the program states as `nil`, or as an item the tree does not have, draws no bar. When the tree gains focus so, with `onCursor` set and focus coming any way but a press on a row, it sends `cursor` for the first row, so the focused tree shows where it stands; a program that does not state that row keeps the tree with no bar, and the first move comes to the first row (`↓`, `j`, `Home`, `g`) or the last (`↑`, `k`, `End`, `G`). A cursor that names an item under a closed parent draws the bar on the nearest parent that shows and writes and sends nothing; opening that parent moves the bar to the item, or to the nearest parent of it that now shows, a move before that is from the parent, and a click on the parent or a move that lands on it asks for the parent.
- **Activation.** A leaf activates: the tree sends `activate` with the leaf's `id` to `onActivate`, from Enter on the cursor's leaf or from a press on its label, which the view's [`rowActivates(on:)`](../guide.md#activating-a-row) value decides: the second press of a double press by default, the release of the first press under `.firstPress`. The cursor comes to the leaf first, so an owned cursor hears `cursor`, then `activate`. A parent never activates: the same press on its label opens or closes it. A described `activate` naming a parent, a row a closed parent hides, or an id the tree does not have is refused. Enter on a leaf is declared only while `onActivate` is set, so without it a program's own Enter keeps working.
- **Guides.** Under an open parent, `│` in `border` stands in its chevron column beside every row it holds.
- **Gutter.** Two cells: the bar and a blank on the cursor row, blank elsewhere.
- **Icon slot.** The node's icon in `accent`, or in the role of its `tone`, then blanks to fill the slot. The slot is two cells in the Unicode charset and four in ASCII, whose icon forms such as `[D]` are three cells wide, so labels at one depth line up in either. An icon with no glyph in the active charset, or a name the catalogue does not know, leaves the slot blank.
- **Label.** The node's text or spans, in `primary` unless a span says otherwise, or, for a toned node whose slot draws no icon, in the tone's role, except a span that names a role of its own. A label wider than the room left truncates at its end with `…`; rows never wrap.

Items start closed unless `open`. The tree keeps open state itself: `open` sets where an item starts, a reader's toggles hold from then on, and a changed `open` overrides them, as the reference says.

### Sizing

The tree takes a line for each row that shows, and takes the height it is offered when that is less: in a frame, or in a stack that offers less than all its rows, it shows the rows that fit. A tree whose rows fit its frame draws every row and no mark, as it would with no offset.

### Scrolling

The tree keeps a row offset, the first row in view, and draws the rows from it.

- **Scroll mark.** While the rows are more than the frame holds, the last column beside the rows in view is a [ScrollIndicator](../primitives/scroll-indicator.md), as a capped list draws one: `█` in `accent` for the thumb and `│` in `border` for the track; the rows and the cursor's fill end one cell before it.
- **Wheel.** The wheel scrolls the rows three a notch, as the list and the table do, and leaves the cursor where it is: the cursor can scroll out of view, and nothing marks where it went. A turn at the first or the last row, or at a tree whose rows fit, goes on to the view behind it.
- **Keys.** A key that moves the cursor, or folds or unfolds a row, scrolls the rows the least distance that shows the cursor, so the cursor is never out of sight after a key, and the first key after the wheel brings the rows back to it.
- **Pages.** PgDn and PgUp move the cursor one view of rows less one and scroll the rows as many, so the cursor keeps its line on screen and one row of the last view stays in sight; at the last or the first row, a page key scrolls the rows back to a cursor the wheel left out of view and stops at the tree, and goes on to the views around the tree (a scroll view scrolls, the program hears it) only when the cursor already shows. A tree with every row on screen declares no page keys; one that an outer scroll view cuts off declares them, since some of its rows are off screen.
- **Clicks.** A click lands on the row drawn under it and leaves the rows where they are.
- **Resizes.** When the frame shrinks, or rows fold or unfold above the window, the rows scroll the least distance that shows the cursor, unless the wheel moved them last and left the cursor out of view: a resize never hides the cursor, and never brings back one the reader scrolled away.
- **The program's cursor.** When the program moves `cursor`, the rows scroll at the next layout to show the new cursor.

## States

The catalogue's states, drawn at 80 and at 40 columns at their natural height, the `bounded` state in a frame six lines high. Icons draw their Unicode glyphs from the [icon catalog](../tokens.md#icon-catalog). The default state draws a focused tree, the preview and the tone state unfocused ones.

### default

An open folder holding two files and a closed folder, an open folder with no children, and a file at the top level.

```wireframe 80x6 id=default-80
▌ ▾   src
  │   ▯ main.rs
  │   ▯ lib.rs
  │ ▸   pages
      docs
      Cargo.toml
```

```text
── chars ──
▌ ▾   src
  │   ▯ main.rs
  │   ▯ lib.rs
  │ ▸   pages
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
7. r3 c4            Closed parent -- `▸`; its child `menu.rs` is not drawn
8. r4 c6-c9         Leaf -- `docs` is open but has no children, so it is a leaf: no chevron, its two cells kept
9. r5 c6-c15        Leaf -- `file` has no Unicode glyph either
```

```wireframe 40x6 id=default-40
▌ ▾   src
  │   ▯ main.rs
  │   ▯ lib.rs
  │ ▸   pages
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
  | + [D] pages
    [D] docs
    [F] Cargo.toml
```

```text
Callouts (40x6, 0-based):
1. r0 c0            ASCII cursor -- `>`; without colour the fill is reverse video, the bar cell excepted
2. r0 c2            ASCII chevrons -- `-` open, `+` closed
3. r0 c4-c7         Four-cell icon slot -- `folder` draws `[D]` and a blank
4. r1 c6-c9         Blank slot -- `file-code` has no ASCII form; `main.rs` lines up with `pages`
5. r1-r3 c2         ASCII guide -- `|`
```

### preview

The preview: an open folder with a file and a closed folder, and a file.

```wireframe 80x4 id=preview-80
▌ ▾   src
  │   ▯ main.rs
  │ ▸   pages
      Cargo.toml
```

```text
── chars ──
▌ ▾   src
  │   ▯ main.rs
  │ ▸   pages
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
  │ ▸   pages
      Cargo.toml
```

```text
Callouts (40x4, 0-based):
1. r0-r3            Narrow -- the same rows
```

### tone

A leaf for each tone, its icon in the tone's role and its label in `primary`, after one with no tone, whose icon stays `accent`, and a leaf with a tone and no icon, whose label takes the colour. The tree draws unfocused.

```wireframe 80x11 id=tone-80
▌   ⇑ untoned
    ⇑ success
    ⚠ warning
    ⊗ error
    ℹ info
    ◷ pending
    ⏸ muted
    ⌗ neutral
    ϟ accent
    ◯ user
      no icon
```

```text
Callouts (80x11, 0-based):
1. r0 c0            Cursor, unfocused -- `selection.bar` in `secondary`, then the `selection.inactive` fill
2. r0 c4          Untoned icon -- `accent`, as before, here over the cursor row's fill
3. r1-r9 c4       Toned icons -- each in its tone's role; the label stays `primary`
4. r6 c4          `muted` -- the icon draws in `secondary`, the role of the `muted` tone
5. r7 c4          `neutral` -- the icon draws in `primary`, the role of the `neutral` tone
6. r10 c6-c12      A tone and no icon -- the slot stays blank and the label takes the tone's role, `error`
```

```text
── chars ──
▌   ⇑ untoned
    ⇑ success
    ⚠ warning
    ⊗ error
    ℹ info
    ◷ pending
    ⏸ muted
    ⌗ neutral
    ϟ accent
    ◯ user
      no icon
── style ──
ABBBCBDDDDDDDBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
....E.FFFFFFF
....G.FFFFFFF
....H.FFFFF
....I.FFFF
....J.FFFFFFF
....A.FFFFF
....F.FFFFFFF
....K.FFFFFF
....L.FFFF
......HHHHHHH
── legend ──
.  default
A  fg=secondary -- the unfocused `selection.bar`; the `muted` icon, whose role is `secondary`
B  bg=selection.inactive -- the cursor row while the tree is not focused
C  fg=accent bg=selection.inactive -- the untoned icon on the cursor row, `accent` over the fill
D  fg=primary bg=selection.inactive -- the label of the cursor row
E  fg=success -- the `success` icon
F  fg=primary -- labels, and the `neutral` icon, whose role is `primary`
G  fg=warning -- the `warning` icon
H  fg=error -- the `error` icon; the `no icon` label, which has a tone and no icon
I  fg=info -- the `info` icon
J  fg=pending -- the `pending` icon
K  fg=accent -- the `accent` icon
L  fg=user -- the `user` icon
```

```wireframe 40x11 id=tone-40
▌   ⇑ untoned
    ⇑ success
    ⚠ warning
    ⊗ error
    ℹ info
    ◷ pending
    ⏸ muted
    ⌗ neutral
    ϟ accent
    ◯ user
      no icon
```

```text
Callouts (40x11, 0-based):
1. r0-r10           Narrow -- the same rows
```

```text
── chars ──
▌   ⇑ untoned
    ⇑ success
    ⚠ warning
    ⊗ error
    ℹ info
    ◷ pending
    ⏸ muted
    ⌗ neutral
    ϟ accent
    ◯ user
      no icon
── style ──
ABBBCBDDDDDDDBBBBBBBBBBBBBBBBBBBBBBBBBBB
....E.FFFFFFF
....G.FFFFFFF
....H.FFFFF
....I.FFFF
....J.FFFFFFF
....A.FFFFF
....F.FFFFFFF
....K.FFFFFF
....L.FFFF
......HHHHHHH
── legend ──
.  default
A  fg=secondary -- the unfocused `selection.bar`; the `muted` icon, whose role is `secondary`
B  bg=selection.inactive -- the cursor row while the tree is not focused
C  fg=accent bg=selection.inactive -- the untoned icon on the cursor row, `accent` over the fill
D  fg=primary bg=selection.inactive -- the label of the cursor row
E  fg=success -- the `success` icon
F  fg=primary -- labels, and the `neutral` icon, whose role is `primary`
G  fg=warning -- the `warning` icon
H  fg=error -- the `error` icon; the `no icon` label, which has a tone and no icon
I  fg=info -- the `info` icon
J  fg=pending -- the `pending` icon
K  fg=accent -- the `accent` icon
L  fg=user -- the `user` icon
```

```wireframe 40x11 id=tone-ascii-40
>   ^   untoned
    ^   success
    [!] warning
    x   error
    (i) info
    [*] pending
    =   muted
    #   neutral
    !   accent
    @   user
        no icon
```

```text
Callouts (40x11, 0-based):
1. r0 c0            ASCII cursor -- `>`
2. r1-r9 c4-c6      Toned icons -- each in its tone's role, in its ASCII form
3. r10 c8-c14      A tone and no icon -- the label takes the tone's role, `error`
```

```text
── chars ──
>   ^   untoned
    ^   success
    [!] warning
    x   error
    (i) info
    [*] pending
    =   muted
    #   neutral
    !   accent
    @   user
        no icon
── style ──
ABBBCBBBDDDDDDDBBBBBBBBBBBBBBBBBBBBBBBBB
....E...FFFFFFF
....GGG.FFFFFFF
....H...FFFFF
....III.FFFF
....JJJ.FFFFFFF
....A...FFFFF
....F...FFFFFFF
....K...FFFFFF
....L...FFFF
........HHHHHHH
── legend ──
.  default
A  fg=secondary -- the unfocused `selection.bar`; the `muted` icon, whose role is `secondary`
B  bg=selection.inactive -- the cursor row while the tree is not focused
C  fg=accent bg=selection.inactive -- the untoned icon on the cursor row, `accent` over the fill
D  fg=primary bg=selection.inactive -- the label of the cursor row
E  fg=success -- the `success` icon
F  fg=primary -- labels, and the `neutral` icon, whose role is `primary`
G  fg=warning -- the `warning` icon
H  fg=error -- the `error` icon; the `no icon` label, which has a tone and no icon
I  fg=info -- the `info` icon
J  fg=pending -- the `pending` icon
K  fg=accent -- the `accent` icon
L  fg=user -- the `user` icon
```

### bounded

A tree of thirteen rows in a frame six lines high: the rows from the top draw beside the scroll mark, which stands in the last column, then after a turn of the wheel, the cursor scrolled out of view. The wheel moves the rows and leaves the cursor on `src`; the next key that moves it brings the rows back to it.

```wireframe 80x6 id=bounded-80
▌ ▾   src                                                                      █
  │   ▯ main.rs                                                                █
  │   ▯ lib.rs                                                                 │
  │ ▾   pages                                                                  │
  │ │   ▯ menu.rs                                                              │
  │ │   ▯ table.rs                                                             │
```

```text
Callouts (80x6, 0-based):
1. r0-r5 c79        Scroll mark -- a 2-row `█` thumb in `accent` at the top of a 6-row `│` track in `border`: rows one to six of thirteen showing
2. r0 c0            Cursor -- on the first row, its fill running through to the cell before the mark
```

```wireframe 40x6 id=bounded-40
▌ ▾   src                              █
  │   ▯ main.rs                        █
  │   ▯ lib.rs                         │
  │ ▾   pages                          │
  │ │   ▯ menu.rs                      │
  │ │   ▯ table.rs                     │
```

```text
Callouts (40x6, 0-based):
1. r0-r5 c39        Scroll mark -- the same thumb and track at 40 columns
```

```wireframe 80x6 id=bounded-wheeled-80
  │ ▾   pages                                                                  │
  │ │   ▯ menu.rs                                                              █
  │ │   ▯ table.rs                                                             █
  │ │   ▯ tree.rs                                                              │
  ▸   tests                                                                    │
  ▾   docs                                                                     │
```

```text
Callouts (80x6, 0-based):
1. r0-r5            Rows -- `pages` to `docs`, the rows from the fourth: one turn of the wheel moved them three rows
2. r1-r2 c79        Scroll mark -- the thumb moved down the track to the second and third rows, six of thirteen rows in view from the fourth; the cursor on `src` is above them, out of view, and nothing marks it
```

```wireframe 40x6 id=bounded-wheeled-40
  │ ▾   pages                          │
  │ │   ▯ menu.rs                      █
  │ │   ▯ table.rs                     █
  │ │   ▯ tree.rs                      │
  ▸   tests                            │
  ▾   docs                             │
```

```text
Callouts (40x6, 0-based):
1. r0-r5 c39        Scroll mark -- the same rows, thumb and track at 40 columns
```

## Key table

Only a focused tree hears its keys; it takes focus as a single stop. One view has focus whenever any view on screen takes it, so a tree that is the first view to take focus, or that `prefersDefaultFocus()` marks, has focus from launch ([focus and key routing](../../spec/phase-4/slice-04-focus-and-key-routing.md)). The key legend lists ↑ and ↓ as `move`, and → and ← as one `open` entry on a parent, where → shows its children or steps into them and ← folds it; ← alone, which moves the cursor to the parent from a leaf or from a closed parent below the top level, is its own `out` entry; Home, End, `h`, `j`, `k`, `l`, `g`, `G`, Enter and Space are not listed, since `move` and `open` stand for them. The letters move as the arrows and Home and End do, and a program's key of the same letter does not run while the tree has focus and its moves are declared. A move comes to a row: on a tree that keeps its cursor the cursor goes there and nothing is sent; on a tree whose cursor the program owns, `cursor` is sent with the row's id when the program does not already state that row, and nothing else changes. Opening or closing a parent sends the reference's `toggle` with the item's id as `key` and `collapsed`. The keys that open and close a parent are declared whether or not the program reads `cursor`; the moves are declared on a tree that keeps its cursor, and on an owned one only while `onCursor` is set, as a table's moves need `onSelect`; a move with no handler goes on to the program. The keys below act on the row that carries the bar, except where no row does.

| Key                                 | Precondition                                                                         | Effect                                                                                          | Consumed |
| ----------------------------------- | ------------------------------------------------------------------------------------ | ----------------------------------------------------------------------------------------------- | -------- |
| ↓, ↑, `j`, `k`                      | a row after or before the cursor                                                     | comes to the next or the previous row                                                           | yes      |
| ↓, ↑, `j`, `k`, Home, End, `g`, `G` | no row further that way, or the cursor already on the row asked for, and in view     | none; the key goes on to the views around the tree: a scroll view scrolls, the program hears it | no       |
| ↓, ↑, `j`, `k`, Home, End, `g`, `G` | no row further that way, or the cursor already on the row asked for, and out of view | the rows scroll back to the cursor                                                              | yes      |
| ↓, ↑, `j`, `k`                      | no row carries the bar                                                               | comes to the first row (↓) or the last (↑)                                                      | yes      |
| Home, End, `g`, `G`                 | a row other than the cursor's                                                        | comes to the first or the last row                                                              | yes      |
| →, `l`                              | the cursor on a closed parent                                                        | sends `toggle` with `collapsed = false`; the parent opens                                       | yes      |
| →, `l`                              | the cursor on an open parent                                                         | comes to its first child                                                                        | yes      |
| →, `l`                              | the cursor on a leaf                                                                 | none                                                                                            | no       |
| ←, `h`                              | the cursor on an open parent                                                         | sends `toggle` with `collapsed = true`; the parent closes                                       | yes      |
| ←, `h`                              | the cursor on a closed parent or a leaf, below the top level                         | comes to the item's parent                                                                      | yes      |
| ←, `h`                              | the cursor on a closed parent or a leaf at the top level                             | none                                                                                            | no       |
| Enter, Space                        | the cursor on a parent                                                               | sends `toggle` with the new `collapsed`; the parent opens or closes                             | yes      |
| Enter                               | the cursor on a leaf, `onActivate` set                                               | sends `activate` for the leaf                                                                   | yes      |
| Enter                               | the cursor on a leaf, no `onActivate`                                                | none                                                                                            | no       |
| Space                               | the cursor on a leaf                                                                 | none                                                                                            | no       |
| PgDn, PgUp                          | some row is off screen, a row a page further that way                                | the cursor comes to the row one view less one further; the rows scroll as many                  | yes      |
| PgDn, PgUp                          | some row is off screen, fewer rows than a page that way                              | the cursor comes to the last or the first row; the rows scroll to show it                       | yes      |
| PgDn, PgUp                          | some row is off screen, the cursor at the last or the first row and out of view      | the rows scroll back to the cursor                                                              | yes      |
| PgDn, PgUp                          | every row is on screen, or the cursor at the last or the first row and in view       | none; the key goes on to the views around the tree: a scroll view scrolls, the program hears it | no       |
| Tab, Shift-Tab                      | always                                                                               | none; focus moves to the next or the previous stop                                              | no       |

**Acting once.** A press of Enter or Space, or a double press, acts once: the repeats of the key and the rest of a multiple click do nothing more, whatever row has taken the pressed one's place. A held Enter can still act twice: see [Held keys and double clicks](../guide.md#held-keys-and-double-clicks).

## Mouse table

| Event                | Region  | Precondition                                            | Effect                                                                                                                                                                             | Consumed |
| -------------------- | ------- | ------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| click                | Chevron | a parent                                                | focuses the tree, comes to the row, then sends `toggle` with the new `collapsed`; on an owned cursor, `cursor` goes first, when the row does not carry the bar                     | yes      |
| click                | Label   | always                                                  | focuses the tree and comes to the row; under [`.firstPress`](../guide.md#activating-a-row), its release on the same row then sends `activate` for a leaf, or `toggle` for a parent | yes      |
| double-click         | Label   | always                                                  | under `.secondPress`, sends `activate` for a leaf, or `toggle` for a parent; under `.firstPress`, nothing more; a third click or later does nothing                                | yes      |
| move                 | Row     | always                                                  | the `hover` fill behind the row; sends nothing                                                                                                                                     | no       |
| wheel-down, wheel-up | Rows    | the rows overflow the frame, a row further that way     | the rows scroll three rows that way, clamped; the cursor stays                                                                                                                     | yes      |
| wheel-down, wheel-up | Rows    | the rows fit the frame, or the rows already at that end | none; the wheel goes on to the view behind the tree                                                                                                                                | no       |

The cursor row keeps its selection fill under the pointer. [`rowHover(false)`](../tokens.md#fill-roles) on the tree or a view around it turns the look off, and with it the request for the pointer's movements.

## Colour

| Part                    | Role                                                                                      |
| ----------------------- | ----------------------------------------------------------------------------------------- |
| chevron                 | `secondary`                                                                               |
| cursor row, focused     | `selection.bar` in `accent`, then `selection.fill`                                        |
| cursor row, not focused | `selection.bar` in `secondary`, then `selection.inactive`                                 |
| guides                  | `border`                                                                                  |
| hover                   | `hover` fill behind the row                                                               |
| scroll thumb, track     | `accent`, `border`                                                                        |
| icon                    | `accent`, or the role of its `tone`                                                       |
| label                   | `primary`, or its spans' roles; the role of the node's `tone` when its slot draws no icon |

## Degradation

- ASCII: the chevrons are `-` (open) and `+` (closed), the guide `|`, the bar `>`, the truncation mark `~`, the scroll indicator's ASCII glyphs, `#` for the thumb on a `|` track; icons take their ASCII forms from the [icon catalog](../tokens.md#icon-catalog) in a four-cell slot, so `folder` draws `[D]` and `file` `[F]`, and `file-code`, which has none, leaves its slot blank.
- `NO_COLOR`: guides, chevrons and icons lose their hue and keep their shapes; the cursor row's fill is reverse video, the bar cell excepted.

## Open questions

- **Blank folders.** In the Unicode charset `folder`, `folder-open` and `file` have no glyph, so a tree of folders and files draws blank icon slots until a Nerd Font is in use; folders still read by their chevrons, but an empty folder reads as a file (owner to weigh). The alternative shown ends every folder's label with `/`; an ASCII icon in the slot, or a suffix on empty folders alone, were also considered.
- **A parent's label under `.firstPress`.** One press on a parent's label opens or closes it, as Enter does there, since a two-cell chevron is hard to hit on a phone (owner to weigh). The alternative keeps a press on the label to moving the cursor under both values.
- **Keys beyond the reference.** The reference's tree is pointer-only, toggled by its chevrons; in a terminal it must be reachable by keyboard, so the tree has a cursor the keys act on and sends `toggle` from Enter, Space, ← and →.
- **Cursor event.** The reference's tree sends nothing for a row cursor, since it has none; a tree whose program owns the cursor (`cursor`) sends `cursor` with the row's `id` when a key or a click asks for another row, so a program can show the row's detail beside it (owner decision). That the program then states the row, as a table's `selected` row, so that the bar and the detail cannot disagree after the program removes or folds away the row, is the lead's reading of the decision (owner to weigh); the alternative is a cursor the tree keeps and reports from its own update, which names a removed row for one frame.
- **Tone beyond the reference.** The reference's tree node has no `tone`. A node's `tone` is an addition for a status mark whose colour the program picks, by the status segment's rule (owner decision): the icon takes the tone's role, or the label does when the slot draws no icon. A label already draws in `primary`, which is what the segment lifts its text to beside a toned icon, so the label beside a toned icon keeps its role. This tone differs from a [table](table.md#cells) cell's, which paints the icon and its words alike. The cursor row's fill sits under the tone, so a toned mark keeps its colour on the cursor row, whether the tree keeps the cursor or the program owns it, and on the parent that stands in for a cursor its closed fold hides.
- **ASCII icons of four cells.** The ASCII slot is four cells, and `check` and `x` draw `[ok]` and `[!!]`, four cells wide, so no blank follows them and the label abuts the icon; icons of three cells or fewer line up (owner to weigh).
- **Kept slot.** The [Icon](icon.md) page closes a row up around an icon with no glyph; the tree keeps the two cells, as the reference keeps an empty slot for an unknown name, so labels at one depth line up (owner to weigh).
