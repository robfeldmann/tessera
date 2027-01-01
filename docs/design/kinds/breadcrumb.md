---
kind: view
status: implemented
wire: breadcrumb
swift: Breadcrumb
page: Lists
group: lists
milestone: 2
cells: drawn
described: true
props:
- active
- items
- max
- open
- variant
---

# Breadcrumb

Shows where the user stands in a hierarchy, outermost first, so that any level above can be returned to.

TSP reference: `elements/lists.md#breadcrumb`.

## Anatomy

One row: the crumbs, separated by `›` (`chevron`, the default) or `/` (`path`). In a chevron trail each crumb is its icon and one blank cell, then its label; an icon with no glyph in the charset takes no cell. A path draws no icons: each crumb is its label. Parents are `secondary`; the current crumb, the last, is `primary` and bold. The `active` crumb, the one the program points at, shows the `hover` fill and an underline. Giving a crumb an `href` makes it a hyperlink (OSC 8), underlined.

Both looks are styles, set with `breadcrumbStyle(_:)` on a trail or on anything that holds one; `.automatic` draws `chevron`.

With `max`, what stays is the first crumb and the `max - 1` at the end, and one fold stands for those between: the `▐…▌` chip on `surface` in a chevron trail, a bare `…` in `secondary` in a path. In a chevron trail, opening the fold lists what it hides, in a [MenuBar](menubar.md) menu, which the breadcrumb opens and closes by itself, since the reference sends no event for it. The reference describes no event for moving in that menu either, so the kind keeps a cursor of its own: it starts on the `active` crumb when that crumb is folded, or on the first, and it draws as the [current row](../tokens.md#selection), `▌` in `accent` and `selection.fill` to the ring. The kind never writes `active`. When any folded crumb has an icon that shows, every row of the menu keeps an icon column, blank where the crumb has none or its icon does not show, having no glyph or one wider than a cell such as `image`'s `[img]`, and ASCII draws none.

A trail too wide for its row fits in this order: fold middle crumbs, from the one after the first; then cut parents in the middle, down to six cells each; and last of all the current crumb loses its middle to fit what remains. It is kept longest, since it says where the user is.

Each crumb has a value of the program's type, which `onSelect` receives; the ids below name crumbs in what a host is sent. A breadcrumb with a parent and an `onSelect` is one stop of the Tab order; without `onSelect` it takes no focus, key or press and its fold does not open. A focused breadcrumb walked up to its first crumb keeps focus, which that crumb shows, and takes no key; once focus moves on it is no stop of the Tab order. The keys are on one parent crumb or the fold, which draws as `solid(focus)` and underlined while the trail has focus: first the `active` crumb, else the nearest parent, then wherever a person last moved or clicked. No cell moves. A click on a parent crumb sends `select` with its id; the current crumb sends nothing. A crumb with an `href` sends `select` on a click, and opens its link on the terminal's own link gesture (a modified click, such as ⌘-click or ctrl-click), which sends nothing. The program's `open` opens the fold. A person can always close it, with Esc, a press outside or a choice; the close holds until the program gives `open` another value, whatever the program does with what the breadcrumb tells it. The same rule holds for the [MenuBar](menubar.md) and the [TabBar](tab-bar.md).

## States

The catalogue's states at 80 and 40 columns. Only the long trail needs folding at 40 columns.

### chevron

A chevron trail with `clusters` active and a link on the current crumb, then a path.

```wireframe 80x3 id=chevron-80
vale › infra › k8s › clusters › prod-eu

work / src / main.ts
```

```text
Callouts (80x3, 0-based):
1. r0 c0-c17  Parents -- `secondary`, ` › ` between; the `folder` icon has no Unicode glyph, so it takes no cell
2. r0 c21-c28  Active -- `clusters`: the `hover` fill and an underline
3. r0 c32-c38  Current -- `prod-eu` bold; it has an `href`, so it is a link and underlined
4. r2  Path -- the `path` style: ` / ` between, and no icons
```

```text
── chars ──
vale › infra › k8s › clusters › prod-eu

work / src / main.ts
── style ──
dddddddddddddddddddddHHHHHHHHddduuuuuuu

dddddddXXXdddBBBBBBB
── legend ──
.  default
d  fg=secondary -- a parent crumb, a separator, a bare fold
B  fg=primary bold -- the current crumb
H  fg=primary bg=hover underline -- the active crumb
u  fg=primary bold underline -- a current crumb that is a link
X  fg=contrast bg=focus bold underline -- the crumb the keys are on
```

```wireframe 40x3 id=chevron-40
vale › infra › k8s › clusters › prod-eu

work / src / main.ts
```

```text
Callouts (40x3, 0-based):
1. r0 c0-c17  Parents -- `secondary`, ` › ` between; the `folder` icon has no Unicode glyph, so it takes no cell
2. r0 c21-c28  Active -- `clusters`: the `hover` fill and an underline
3. r0 c32-c38  Current -- `prod-eu` bold; it has an `href`, so it is a link and underlined
4. r2  Path -- the `path` style: ` / ` between, and no icons
```

```text
── chars ──
vale › infra › k8s › clusters › prod-eu

work / src / main.ts
── style ──
dddddddddddddddddddddHHHHHHHHddduuuuuuu

dddddddXXXdddBBBBBBB
── legend ──
.  default
d  fg=secondary -- a parent crumb, a separator, a bare fold
B  fg=primary bold -- the current crumb
H  fg=primary bg=hover underline -- the active crumb
u  fg=primary bold underline -- a current crumb that is a link
X  fg=contrast bg=focus bold underline -- the crumb the keys are on
```

#### 40 columns, no colour

Without colour the active crumb turns reverse video, as a tinted fill does, so it never reads as a link, which keeps only its underline. Parents and separators are dim.

```wireframe 40x3 id=chevron-nocolor-40
vale › infra › k8s › clusters › prod-eu

work / src / main.ts
```

```text
Callouts (40x3, 0-based):
1. r0 c0-c17  Parents -- dim
2. r0 c21-c28  Active -- `clusters` in reverse video, with no underline
3. r0 c32-c38  Current -- `prod-eu` bold and underlined: the link keeps its underline
```

```text
── chars ──
vale › infra › k8s › clusters › prod-eu

work / src / main.ts
── style ──
dddddddddddddddddddddRRRRRRRRdddUUUUUUU

dddddddXXXdddBBBBBBB
── legend ──
.  default
d  dim -- a parent crumb, a separator
B  bold -- the current crumb
R  reverse -- the active crumb
U  bold underline -- a current crumb that is a link
X  bold reverse underline -- the crumb the keys are on
```

### fold

A path folded to two crumbs, then a chevron trail folded to three with its menu open and `infra` active.

```wireframe 80x7 id=fold-80
vale / … / prod-eu

vale › ▐…▌ › clusters › prod-eu
       ╭────────╮
       │▌ infra │
       │  k8s   │
       ╰────────╯
```

```text
Callouts (80x7, 0-based):
1. r0 c7  Fold -- `max` 2: `…` in `secondary` holds the middle crumbs, `k8s` the active one among them
2. r2 c7-c9  Fold chip -- `max` 3: the `▐…▌` chip on `surface`, open
3. r3-r6 c7-c16  Menu -- the folded crumbs; the kind's own cursor on `infra`, the active crumb, as the current row: `▌` in `accent` and `selection.fill`
```

```text
── chars ──
vale / … / prod-eu

vale › ▐…▌ › clusters › prod-eu
       ╭────────╮
       │▌ infra │
       │  k8s   │
       ╰────────╯
── style ──
dddddddddddBBBBBBB

dddddddkKkddddddddddddddBBBBBBB
.......LLLLLLLLLL
.......LbSSSSSSSL
.......L........L
.......LLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
d  fg=secondary -- a parent crumb, a separator, a bare fold
k  fg=surface -- its caps
B  fg=primary bold -- the current crumb
K  fg=secondary bg=surface -- the fold chip
S  bg=selection.fill -- the current row: the fill runs to the ring
b  fg=accent bg=selection.fill -- the selection bar on the current row
```

```wireframe 40x7 id=fold-40
vale / … / prod-eu

vale › ▐…▌ › clusters › prod-eu
       ╭────────╮
       │▌ infra │
       │  k8s   │
       ╰────────╯
```

```text
Callouts (40x7, 0-based):
1. r0 c7  Fold -- `max` 2: `…` in `secondary` holds the middle crumbs, `k8s` the active one among them
2. r2 c7-c9  Fold chip -- `max` 3: the `▐…▌` chip on `surface`, open
3. r3-r6 c7-c16  Menu -- the folded crumbs; the kind's own cursor on `infra`, the active crumb, as the current row: `▌` in `accent` and `selection.fill`
```

```text
── chars ──
vale / … / prod-eu

vale › ▐…▌ › clusters › prod-eu
       ╭────────╮
       │▌ infra │
       │  k8s   │
       ╰────────╯
── style ──
dddddddddddBBBBBBB

dddddddkKkddddddddddddddBBBBBBB
.......LLLLLLLLLL
.......LbSSSSSSSL
.......L........L
.......LLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
d  fg=secondary -- a parent crumb, a separator, a bare fold
k  fg=surface -- its caps
B  fg=primary bold -- the current crumb
K  fg=secondary bg=surface -- the fold chip
S  bg=selection.fill -- the current row: the fill runs to the ring
b  fg=accent bg=selection.fill -- the selection bar on the current row
```

#### 40 columns, ASCII

The fold becomes `...`, the separator `>`, the chip's caps `[` `]`, rings `+-|`, and the bar `>`; the trail's icons take their ASCII forms, so `folder` shows as `[D]`, and the menu draws none; the trail is wider by the two cells of the chip and the cells of the icons.

```wireframe 40x7 id=fold-ascii-40
vale / ... / prod-eu

[D] vale > [...] > clusters > prod-eu
           +--------+
           |> infra |
           |  k8s   |
           +--------+
```

```text
Callouts (40x7, 0-based):
1. r0 c7-c9  Fold -- `...` in place of `…`, and ` / ` between crumbs
2. r2 c0-c2  Icon -- `folder` is `[D]` in ASCII, so it takes cells it took none of in Unicode; the path draws none
3. r2 c11-c15  Fold chip -- `[...]`: the chip's caps become `[` `]` and sit in the fill; separators are `>`
4. r4 c12-c12  Current row -- `>` in the bar's cell; the fill is reverse video
```

```text
── chars ──
vale / ... / prod-eu

[D] vale > [...] > clusters > prod-eu
           +--------+
           |> infra |
           |  k8s   |
           +--------+
── style ──
dddddddddddddBBBBBBB

dddddddddddKKKKKddddddddddddddBBBBBBB
...........LLLLLLLLLL
...........LbSSSSSSSL
...........L........L
...........LLLLLLLLLL
── legend ──
.  default
d  fg=secondary -- a parent crumb, a separator, a bare fold
K  fg=secondary bg=surface -- the fold chip with its caps
B  fg=primary bold -- the current crumb
L  fg=border -- rings, hairlines and menu separators
b  fg=accent bg=selection.fill -- the selection bar on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
```

### long

Crumbs longer than the row. At 80 columns the trail fits; at 40, `ingest` folds, the parent cuts to six cells, and the current crumb cuts to the rest.

```wireframe 80x1 id=long-80
observability-platform › ingest › observability-ingest-pipeline-eu-west
```

```text
Callouts (80x1, 0-based):
1. r0  Trail -- 71 cells: it fits
```

```text
── chars ──
observability-platform › ingest › observability-ingest-pipeline-eu-west
── style ──
dddddddddddddddddddddddddXXXXXXdddBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
── legend ──
.  default
d  fg=secondary -- a parent crumb, a separator, a bare fold
B  fg=primary bold -- the current crumb
X  fg=contrast bg=focus bold underline -- the crumb the keys are on
```

```wireframe 40x1 id=long-40
obs…rm › ▐…▌ › observabilit…line-eu-west
```

```text
Callouts (40x1, 0-based):
1. r0 c0-c5  Parent -- cut in the middle to six cells, the floor
2. r0 c9-c11  Fold -- `ingest` folds first
3. r0 c15-c39  Current -- cut in the middle last, to what is left
```

```text
── chars ──
obs…rm › ▐…▌ › observabilit…line-eu-west
── style ──
dddddddddfFfdddBBBBBBBBBBBBBBBBBBBBBBBBB
── legend ──
.  default
d  fg=secondary -- a parent crumb, a separator, a bare fold
B  fg=primary bold -- the current crumb
F  fg=contrast bg=focus bold -- the fold chip the keys are on
f  fg=focus -- its caps
```

### preview

A chevron trail, a path, and a trail folded by `max`, one row apart.

```wireframe 80x5 id=preview-80
vale › infra › k8s › clusters › prod-eu

work / src / main.ts

vale › ▐…▌ › clusters › prod-eu
```

```text
Callouts (80x5, 0-based):
1. r0  Chevron -- `clusters` active
2. r2  Path -- three crumbs
3. r4  Folded -- `max` 3, closed
```

```text
── chars ──
vale › infra › k8s › clusters › prod-eu

work / src / main.ts

vale › ▐…▌ › clusters › prod-eu
── style ──
dddddddddddddddddddddHHHHHHHHdddBBBBBBB

dddddddXXXdddBBBBBBB

dddddddkKkddddddddddddddBBBBBBB
── legend ──
.  default
d  fg=secondary -- a parent crumb, a separator, a bare fold
k  fg=surface -- its caps
B  fg=primary bold -- the current crumb
H  fg=primary bg=hover underline -- the active crumb
K  fg=secondary bg=surface -- the fold chip
X  fg=contrast bg=focus bold underline -- the crumb the keys are on
```

```wireframe 40x5 id=preview-40
vale › infra › k8s › clusters › prod-eu

work / src / main.ts

vale › ▐…▌ › clusters › prod-eu
```

```text
Callouts (40x5, 0-based):
1. r0  Chevron -- `clusters` active
2. r2  Path -- three crumbs
3. r4  Folded -- `max` 3, closed
```

```text
── chars ──
vale › infra › k8s › clusters › prod-eu

work / src / main.ts

vale › ▐…▌ › clusters › prod-eu
── style ──
dddddddddddddddddddddHHHHHHHHdddBBBBBBB

dddddddXXXdddBBBBBBB

dddddddkKkddddddddddddddBBBBBBB
── legend ──
.  default
d  fg=secondary -- a parent crumb, a separator, a bare fold
k  fg=surface -- its caps
B  fg=primary bold -- the current crumb
H  fg=primary bg=hover underline -- the active crumb
K  fg=secondary bg=surface -- the fold chip
X  fg=contrast bg=focus bold underline -- the crumb the keys are on
```

## Key table

A closed trail declares the first three rows below and an open fold the rest; `h`, `l` and Space are not listed in the key legend. A direction with no stop to move to, such as Left at the first crumb or Right at the nearest parent, is left to the views around and not in the legend. The current crumb is no stop, and neither is the bare `…` of a path. The keys of an open fold walk the crumbs the menu draws at the width the trail was laid out in, and are not declared before it was. A fold the program opens takes every other key too when `max` folds a crumb; where only the width folds, the keys are declared and the other keys stay with their kinds.

| Key          | Precondition          | Effect                                                         | Consumed |
| ------------ | --------------------- | -------------------------------------------------------------- | -------- |
| Left or `h`  | closed, a stop before | moves to the parent or fold before, no event                   | yes      |
| Right or `l` | closed, a stop after  | moves to the parent or fold after, no event                    | yes      |
| Enter, Space | closed                | on a parent sends `select` with its id; on the fold opens it   | yes      |
| ↓            | the fold open         | moves the kind's own cursor to the next folded crumb, no event | yes      |
| ↑            | the fold open         | moves the kind's own cursor to the previous one, no event      | yes      |
| Enter, Space | the fold open         | sends `select` with the cursor row's id; closes the fold       | yes      |
| Esc          | the fold open         | closes the fold, which the kind keeps; no event                | yes      |

**Acting once.** Enter and Space go to a crumb once: their repeats do not go on up the trail. A held Enter can still act twice: see [Held keys and double clicks](../guide.md#held-keys-and-double-clicks).

## Mouse table

The rows from Menu row on are the [MenuBar menu](menubar.md#mouse-table)'s rows; the fold stands for the menu's title.

| Event          | Region        | Precondition  | Effect                                                  | Consumed |
| -------------- | ------------- | ------------- | ------------------------------------------------------- | -------- |
| click          | Crumb, parent | always        | sends `select` with its id                              | yes      |
| click          | Crumb, last   | always        | none                                                    | yes      |
| click          | Fold          | chevron       | opens the fold's menu, or closes it when open; no event | yes      |
| modified click | Link crumb    | always        | the terminal opens the link; no event                   | no       |
| move           | Crumb         | always        | the `hover` fill under the pointer                      | no       |
| move           | Menu row      | enabled       | moves the kind's own cursor to the row, no event        | yes      |
| click          | Menu row      | enabled       | sends `select` with the row's id; closes the fold       | yes      |
| click          | Disabled row  | always        | none; the menu stays open                               | yes      |
| click          | Outside       | the fold open | closes the fold, no event; the click goes no further    | yes      |

## Colour

| Part                    | Role                                          |
| ----------------------- | --------------------------------------------- |
| active crumb            | `primary` on `hover`, underlined              |
| fold menu current row   | `▌` in `accent`; `selection.fill` to the ring |
| fold menu ring          | `border`                                      |
| current crumb           | `primary`, bold                               |
| focused crumb           | `solid(focus)`, underlined                    |
| focused fold chip       | `solid(focus)`                                |
| fold chip               | `secondary` on `surface`                      |
| link crumb              | its role, underlined                          |
| parent, separator, fold | `secondary`                                   |

## Degradation

- `NO_COLOR`: the current crumb keeps its bold; the active crumb turns reverse video and a link crumb keeps its underline, so the two differ, as the chevron's no-colour fence draws; the fold's current row keeps its `▌` and its fill turns reverse video. With focus the crumb or the fold the keys are on turns reverse, and a crumb is underlined too.
- ASCII: the separator is `>`, the fold `...`, the chip's caps `[` `]`, the fold's bar `>`, and cuts end in `~`.

## Open questions

- **Fit order.** Folding before cutting keeps every label it shows whole. The alternative cuts every crumb evenly first, which keeps every step but can leave none readable.
- **A fold in a path.** A bare `…`, which opens nothing. The alternative gives a path the chevron's chip and menu.
- **Keys.** The trail's keys and the open fold's. The alternative also declares Backspace for the parent crumb, which a text field on the same screen would also want.
- **Keys beyond the reference.** The reference's breadcrumb is driven by the pointer; in cells the trail is walked by Left and Right and an open fold by ↑, ↓, Enter and Esc.
- **Fold cursor look.** The current row of every kind, `▌` and `selection.fill`. The alternative is the `❯` cursor and a bold label.
