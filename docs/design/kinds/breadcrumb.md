---
kind: view
status: wireframed
wire: breadcrumb
swift: Breadcrumb
page: Lists
group: lists
milestone: 2
cells: fallback
described: true
props:
- active
- items
- max
- open
- variant
---

# Breadcrumb

The trail from the root to where the user is, each crumb a step back.

TSP reference: `elements/lists.md#breadcrumb`.

## Anatomy

One row: the crumbs, separated by `›` (`chevron`, the default) or `/` (`path`). Each crumb is its icon and one blank cell, then its label; an icon with no glyph in the charset takes no cell. Parents are `secondary`; the current crumb, the last, is `primary` and bold. The `active` crumb, the one the program points at, shows the `hover` fill and an underline. A crumb with an `href` is an OSC 8 hyperlink and is underlined.

With `max`, the trail keeps the first crumb and the last `max − 1`, and folds the rest into one fold: the `▐…▌` chip on `surface` in a chevron trail, a bare `…` in `secondary` in a path. A chevron fold opens as a menu of the folded crumbs, the [Menubar](menubar.md) menu.

A trail too wide for its row fits in this order: fold middle crumbs, from the one after the first; then cut parents in the middle, down to six cells each; then cut the current crumb in the middle to the cells left. The current crumb is the last to give way, since it says where the user is.

A breadcrumb does not take focus and declares no keys. A click on a crumb sends `select` with its id; a click on the fold opens or closes its menu.

## States

The catalogue's states at 80 and 40 columns. Only the long trail needs folding at 40 columns.

### chevron

A chevron trail with `clusters` active and a link on the current crumb, then a path.

```wireframe 80x3 id=chevron-80
acme › infra › k8s › clusters › prod-eu

work / src / main.ts
```

```text
Callouts (80x3, 0-based):
1. r0 c0-c17  Parents -- `secondary`, ` › ` between; the `folder` icon has no Unicode glyph, so it takes no cell
2. r0 c21-c28  Active -- `clusters`: the `hover` fill and an underline
3. r0 c32-c38  Current -- `prod-eu` bold; it has an `href`, so it is a link and underlined
4. r2  Path -- the `path` variant: ` / ` between
```

```text
── chars ──
acme › infra › k8s › clusters › prod-eu

work / src / main.ts
── style ──
dddddddddddddddddddddHHHHHHHHddduuuuuuu

dddddddddddddBBBBBBB
── legend ──
.  default
d  fg=secondary -- a parent crumb, a separator, a bare fold
B  fg=primary bold -- the current crumb
H  fg=primary bg=hover underline -- the active crumb
u  fg=primary bold underline -- a current crumb that is a link
```

```wireframe 40x3 id=chevron-40
acme › infra › k8s › clusters › prod-eu

work / src / main.ts
```

```text
Callouts (40x3, 0-based):
1. r0 c0-c17  Parents -- `secondary`, ` › ` between; the `folder` icon has no Unicode glyph, so it takes no cell
2. r0 c21-c28  Active -- `clusters`: the `hover` fill and an underline
3. r0 c32-c38  Current -- `prod-eu` bold; it has an `href`, so it is a link and underlined
4. r2  Path -- the `path` variant: ` / ` between
```

```text
── chars ──
acme › infra › k8s › clusters › prod-eu

work / src / main.ts
── style ──
dddddddddddddddddddddHHHHHHHHddduuuuuuu

dddddddddddddBBBBBBB
── legend ──
.  default
d  fg=secondary -- a parent crumb, a separator, a bare fold
B  fg=primary bold -- the current crumb
H  fg=primary bg=hover underline -- the active crumb
u  fg=primary bold underline -- a current crumb that is a link
```

### fold

A path folded to two crumbs, then a chevron trail folded to three with its menu open and `infra` active.

```wireframe 80x7 id=fold-80 waits=menu
acme / … / prod-eu

acme › ▐…▌ › clusters › prod-eu
       ╭─────────╮
       │ ❯ infra │
       │   k8s   │
       ╰─────────╯
```

```text
Callouts (80x7, 0-based):
1. r0 c7  Fold -- `max` 2: `…` in `secondary` holds the middle crumbs, `k8s` the active one among them
2. r2 c7-c9  Fold chip -- `max` 3: the `▐…▌` chip on `surface`, open
3. r3-r6 c7-c17  Menu -- the folded crumbs, `infra` active
```

```text
── chars ──
acme / … / prod-eu

acme › ▐…▌ › clusters › prod-eu
       ╭─────────╮
       │ ❯ infra │
       │   k8s   │
       ╰─────────╯
── style ──
dddddddddddBBBBBBB

dddddddkKkddddddddddddddBBBBBBB
.......LLLLLLLLLLL
.......L.c.FFFFF.L
.......L.........L
.......LLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
c  fg=accent -- the cursor `❯` on the active row
F  fg=focus bold -- the active row's label
d  fg=secondary -- a parent crumb, a separator, a bare fold
k  fg=surface -- its caps
B  fg=primary bold -- the current crumb
K  fg=secondary bg=surface -- the fold chip
```

```wireframe 40x7 id=fold-40 waits=menu
acme / … / prod-eu

acme › ▐…▌ › clusters › prod-eu
       ╭─────────╮
       │ ❯ infra │
       │   k8s   │
       ╰─────────╯
```

```text
Callouts (40x7, 0-based):
1. r0 c7  Fold -- `max` 2: `…` in `secondary` holds the middle crumbs, `k8s` the active one among them
2. r2 c7-c9  Fold chip -- `max` 3: the `▐…▌` chip on `surface`, open
3. r3-r6 c7-c17  Menu -- the folded crumbs, `infra` active
```

```text
── chars ──
acme / … / prod-eu

acme › ▐…▌ › clusters › prod-eu
       ╭─────────╮
       │ ❯ infra │
       │   k8s   │
       ╰─────────╯
── style ──
dddddddddddBBBBBBB

dddddddkKkddddddddddddddBBBBBBB
.......LLLLLLLLLLL
.......L.c.FFFFF.L
.......L.........L
.......LLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
c  fg=accent -- the cursor `❯` on the active row
F  fg=focus bold -- the active row's label
d  fg=secondary -- a parent crumb, a separator, a bare fold
k  fg=surface -- its caps
B  fg=primary bold -- the current crumb
K  fg=secondary bg=surface -- the fold chip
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
ddddddddddddddddddddddddddddddddddBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
── legend ──
.  default
d  fg=secondary -- a parent crumb, a separator, a bare fold
B  fg=primary bold -- the current crumb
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
dddddddddkKkdddBBBBBBBBBBBBBBBBBBBBBBBBB
── legend ──
.  default
d  fg=secondary -- a parent crumb, a separator, a bare fold
k  fg=surface -- its caps
B  fg=primary bold -- the current crumb
K  fg=secondary bg=surface -- the fold chip
```

### preview

A chevron trail, a path, and a trail folded by `max`, one row apart.

```wireframe 80x5 id=preview-80
acme › infra › k8s › clusters › prod-eu

work / src / main.ts

acme › ▐…▌ › clusters › prod-eu
```

```text
Callouts (80x5, 0-based):
1. r0  Chevron -- `clusters` active
2. r2  Path -- three crumbs
3. r4  Folded -- `max` 3, closed
```

```text
── chars ──
acme › infra › k8s › clusters › prod-eu

work / src / main.ts

acme › ▐…▌ › clusters › prod-eu
── style ──
dddddddddddddddddddddHHHHHHHHdddBBBBBBB

dddddddddddddBBBBBBB

dddddddkKkddddddddddddddBBBBBBB
── legend ──
.  default
d  fg=secondary -- a parent crumb, a separator, a bare fold
k  fg=surface -- its caps
B  fg=primary bold -- the current crumb
H  fg=primary bg=hover underline -- the active crumb
K  fg=secondary bg=surface -- the fold chip
```

```wireframe 40x5 id=preview-40
acme › infra › k8s › clusters › prod-eu

work / src / main.ts

acme › ▐…▌ › clusters › prod-eu
```

```text
Callouts (40x5, 0-based):
1. r0  Chevron -- `clusters` active
2. r2  Path -- three crumbs
3. r4  Folded -- `max` 3, closed
```

```text
── chars ──
acme › infra › k8s › clusters › prod-eu

work / src / main.ts

acme › ▐…▌ › clusters › prod-eu
── style ──
dddddddddddddddddddddHHHHHHHHdddBBBBBBB

dddddddddddddBBBBBBB

dddddddkKkddddddddddddddBBBBBBB
── legend ──
.  default
d  fg=secondary -- a parent crumb, a separator, a bare fold
k  fg=surface -- its caps
B  fg=primary bold -- the current crumb
H  fg=primary bg=hover underline -- the active crumb
K  fg=secondary bg=surface -- the fold chip
```

## Key table

A breadcrumb is no focus stop and declares no keys; the program binds a key to go up, such as Backspace in a file browser.

| Key     | Precondition    | Effect                                                   | Consumed |
| ------- | --------------- | -------------------------------------------------------- | -------- |
| ↓       | the fold open   | moves the active row down                                | yes      |
| ↑       | the fold open   | moves the active row up                                  | yes      |
| Enter   | the fold open   | sends `select` with the active row's id; closes the fold | yes      |
| Esc     | the fold open   | closes the fold                                          | yes      |
| any key | the fold closed | none                                                     | no       |

## Mouse table

| Event | Region     | Precondition  | Effect                                        | Consumed |
| ----- | ---------- | ------------- | --------------------------------------------- | -------- |
| click | Crumb      | not a link    | sends `select` with its id                    | yes      |
| click | Fold       | chevron       | opens the fold's menu, or closes it when open | yes      |
| click | Fold row   | the fold open | sends `select` with its id; closes the fold   | yes      |
| click | Link crumb | always        | the terminal opens the link; sends `select`   | yes      |
| move  | Crumb      | always        | the `hover` fill under the pointer            | no       |

## Colour

| Part                    | Role                             |
| ----------------------- | -------------------------------- |
| active crumb            | `primary` on `hover`, underlined |
| current crumb           | `primary`, bold                  |
| fold chip               | `secondary` on `surface`         |
| link crumb              | its role, underlined             |
| parent, separator, fold | `secondary`                      |

## Degradation

- `NO_COLOR`: the current crumb keeps its bold; the active crumb keeps its underline.
- ASCII: the separator is `>`, the fold `...`, the chip's caps `[` `]`, and cuts end in `~`.

## Open questions

- **Fit order.** Folding before cutting keeps every label it shows whole. The alternative cuts every crumb evenly first, which keeps every step but can leave none readable.
- **A fold in a path.** A bare `…`, which opens nothing. The alternative gives a path the chevron's chip and menu.
- **Keys.** None declared. The alternative declares Backspace for the parent crumb, which a text field on the same screen would also want.
