---
kind: view
status: wireframed
wire: nav
swift: Nav
page: Lists
group: lists
milestone: 2
cells: fallback
described: true
props:
- active
- items
- open
- variant
---

# Nav

The sections of an app, as pills or links, with groups that open on their sub-items.

TSP reference: `elements/lists.md#nav`.

## Anatomy

Each item is its icon and one blank cell, its label, then `˅` when it is a group (` ˄` while open) and its count after one blank cell, with one blank cell on each side; items abut, so they sit two cells apart. An item is active when its id is `active`, and a group is active when one of its sub-items is.

- `links`: the items on one row, then a hairline in `border` across the full width; under the active item, padding included, it turns to `━` in `accent`, the [Tabs](tabs.md) underline. The active label is bold; counts are `secondary`.
- `pills` (the default): the items on the `surface` well. The active item is `solid(accent)` between [caps](../tokens.md#caps); counts are `secondary`, `contrast` on the solid.

An open group hangs its sub-items under it as a menu, the [Menubar](menubar.md) menu: a rounded ring, a `✔` on the active sub-item, then the icon, the label, and the detail at the right edge in `secondary`. A menu narrower than its rows cuts the details with `…`. A nav too narrow for its items drops whole items from the end, never the active one.

A nav does not take focus and declares no keys; the program binds the keys it wants, such as digits for sections. A click on an item or a sub-item sends `select` with its id; a click on a group opens or closes it, which the nav keeps by itself.

## States

The catalogue's states at 80 and 40 columns.

### pills

Pills with the Deploys group open on its four sub-items, `Production` active. At 40 columns `Issues` drops and the details are cut.

```wireframe 80x7 id=pills-80 waits=menu
 ◉ Overview ▐Deploys ˄▌ Usage new  Issues 3
            ╭───────────────────────────────────────────╮
            │ ✔ ⇑ Production        Live in each region │
            │   ↺ History           Full history, undos │
            │   ◉ Previews                           12 │
            │   ϟ Hooks       Smoke tests before a push │
            ╰───────────────────────────────────────────╯
```

```text
Callouts (80x7, 0-based):
1. r0 c12-c22  Group -- `Deploys` holds the active sub-item, so it is the active pill, `solid(accent)` between caps; `˄` says its menu is open
2. r0 c0-c11  Well -- items on the `surface` well; the `eye` icon `◉` in `accent`
3. r1-r6 c12-c56  Menu -- the group's sub-items: icon, label, detail in `secondary`; `✔` marks the active one
```

```text
── chars ──
 ◉ Overview ▐Deploys ˄▌ Usage new  Issues 3
            ╭───────────────────────────────────────────╮
            │ ✔ ⇑ Production        Live in each region │
            │   ↺ History           Full history, undos │
            │   ◉ Previews                           12 │
            │   ϟ Hooks       Smoke tests before a push │
            ╰───────────────────────────────────────────╯
── style ──
wIwwwwwwwwwwpPPPPPPPPPpwwwwwwwnnnwwwwwwwwwnw
............LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
............L.k.i...................ddddddddddddddddddd.L
............L...i...................ddddddddddddddddddd.L
............L...i....................................dd.L
............L...i.............ddddddddddddddddddddddddd.L
............LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
d  fg=secondary -- keys, details and headers
k  fg=accent -- a check mark
i  fg=accent -- an icon, in its default role
w  fg=primary bg=surface -- an item on the pills' well
n  fg=secondary bg=surface -- a count on the well
P  fg=contrast bg=accent bold -- the active pill, solid(accent)
p  fg=accent -- the active pill's caps
I  fg=accent bg=surface -- an icon on the well
```

```wireframe 40x7 id=pills-40 waits=menu
 ◉ Overview ▐Deploys ˄▌ Usage new
╭──────────────────────────────────────╮
│ ✔ ⇑ Production   Live in each region │
│   ↺ History      Full history, undos │
│   ◉ Previews                      12 │
│   ϟ Hooks       Smoke tests before … │
╰──────────────────────────────────────╯
```

```text
Callouts (40x7, 0-based):
1. dropped -- `Issues`: the last item that is not active drops whole
2. r0 c12-c22  Group -- `Deploys` holds the active sub-item, so it is the active pill, `solid(accent)` between caps; `˄` says its menu is open
3. r0 c0-c11  Well -- items on the `surface` well; the `eye` icon `◉` in `accent`
4. r1-r6 c0-c39  Menu -- the group's sub-items: icon, label, detail in `secondary`; `✔` marks the active one
```

```text
── chars ──
 ◉ Overview ▐Deploys ˄▌ Usage new
╭──────────────────────────────────────╮
│ ✔ ⇑ Production   Live in each region │
│   ↺ History      Full history, undos │
│   ◉ Previews                      12 │
│   ϟ Hooks       Smoke tests before … │
╰──────────────────────────────────────╯
── style ──
wIwwwwwwwwwwpPPPPPPPPPpwwwwwwwnnnw
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.k.i..............ddddddddddddddddddd.L
L...i..............ddddddddddddddddddd.L
L...i...............................dd.L
L...i.............dddddddddddddddddddd.L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
d  fg=secondary -- keys, details and headers
k  fg=accent -- a check mark
i  fg=accent -- an icon, in its default role
w  fg=primary bg=surface -- an item on the pills' well
n  fg=secondary bg=surface -- a count on the well
P  fg=contrast bg=accent bold -- the active pill, solid(accent)
p  fg=accent -- the active pill's caps
I  fg=accent bg=surface -- an icon on the well
```

### pills-step-1

After a click on Usage: it is active and the group is closed. At 40 columns `Issues` drops.

```wireframe 80x1 id=pills-step-1-80
 ◉ Overview  Deploys ˅ ▐Usage new▌ Issues 3
```

```text
Callouts (80x1, 0-based):
1. r0 c23-c33  Pill -- `Usage` active; its count `new` stays `contrast` on the solid
2. r0 c12-c22  Group -- `Deploys` closed: `˅`
```

```text
── chars ──
 ◉ Overview  Deploys ˅ ▐Usage new▌ Issues 3
── style ──
wIwwwwwwwwwwwwwwwwwwwwwpPPPPPPPPPpwwwwwwwwnw
── legend ──
.  default
w  fg=primary bg=surface -- an item on the pills' well
n  fg=secondary bg=surface -- a count on the well
P  fg=contrast bg=accent bold -- the active pill, solid(accent)
p  fg=accent -- the active pill's caps
I  fg=accent bg=surface -- an icon on the well
```

```wireframe 40x1 id=pills-step-1-40
 ◉ Overview  Deploys ˅ ▐Usage new▌
```

```text
Callouts (40x1, 0-based):
1. dropped -- `Issues`: the last item that is not active drops whole
2. r0 c23-c33  Pill -- `Usage` active; its count `new` stays `contrast` on the solid
3. r0 c12-c22  Group -- `Deploys` closed: `˅`
```

```text
── chars ──
 ◉ Overview  Deploys ˅ ▐Usage new▌
── style ──
wIwwwwwwwwwwwwwwwwwwwwwpPPPPPPPPPp
── legend ──
.  default
w  fg=primary bg=surface -- an item on the pills' well
P  fg=contrast bg=accent bold -- the active pill, solid(accent)
p  fg=accent -- the active pill's caps
I  fg=accent bg=surface -- an icon on the well
```

### links

Links over a hairline, the Deploys group open. At 40 columns `Issues` and `Settings` drop.

```wireframe 80x8 id=links-80 waits=menu
 ◉ Overview  Deploys ˄  Usage  ⚠ Issues 3  ▶ Settings
────────────━━━━━━━━━━━─────────────────────────────────────────────────────────
            ╭───────────────────────────────────────────╮
            │ ✔ ⇑ Production        Live in each region │
            │   ↺ History           Full history, undos │
            │   ◉ Previews                           12 │
            │   ϟ Hooks       Smoke tests before a push │
            ╰───────────────────────────────────────────╯
```

```text
Callouts (80x8, 0-based):
1. r0 c12-c22  Group -- `Deploys` holds the active sub-item: bold, `━` under it
2. r2-r7 c12-c56  Menu -- the group opens as a menu under its link
```

```text
── chars ──
 ◉ Overview  Deploys ˄  Usage  ⚠ Issues 3  ▶ Settings
────────────━━━━━━━━━━━─────────────────────────────────────────────────────────
            ╭───────────────────────────────────────────╮
            │ ✔ ⇑ Production        Live in each region │
            │   ↺ History           Full history, undos │
            │   ◉ Previews                           12 │
            │   ϟ Hooks       Smoke tests before a push │
            ╰───────────────────────────────────────────╯
── style ──
.i...........AAAAAAAAD.........w........D..i
LLLLLLLLLLLLUUUUUUUUUUULLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
............LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
............L.k.i...................ddddddddddddddddddd.L
............L...i...................ddddddddddddddddddd.L
............L...i....................................dd.L
............L...i.............ddddddddddddddddddddddddd.L
............LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
d  fg=secondary -- keys, details and headers
k  fg=accent -- a check mark
i  fg=accent -- an icon, in its default role
w  fg=primary bg=surface -- an item on the pills' well
A  fg=primary bold -- the active link
D  fg=secondary -- a link, a count
U  fg=accent -- the active link's underline
```

```wireframe 40x8 id=links-40 waits=menu
 ◉ Overview  Deploys ˄  Usage
────────────━━━━━━━━━━━─────────────────
╭──────────────────────────────────────╮
│ ✔ ⇑ Production   Live in each region │
│   ↺ History      Full history, undos │
│   ◉ Previews                      12 │
│   ϟ Hooks       Smoke tests before … │
╰──────────────────────────────────────╯
```

```text
Callouts (40x8, 0-based):
1. dropped -- `Settings`: the last link that is not active drops whole
2. dropped -- `Issues`: the last link that is not active drops whole
3. r0 c12-c22  Group -- `Deploys` holds the active sub-item: bold, `━` under it
4. r2-r7 c0-c39  Menu -- the group opens as a menu under its link
```

```text
── chars ──
 ◉ Overview  Deploys ˄  Usage
────────────━━━━━━━━━━━─────────────────
╭──────────────────────────────────────╮
│ ✔ ⇑ Production   Live in each region │
│   ↺ History      Full history, undos │
│   ◉ Previews                      12 │
│   ϟ Hooks       Smoke tests before … │
╰──────────────────────────────────────╯
── style ──
.i...........AAAAAAAAD
LLLLLLLLLLLLUUUUUUUUUUULLLLLLLLLLLLLLLLL
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.k.i..............ddddddddddddddddddd.L
L...i..............ddddddddddddddddddd.L
L...i...............................dd.L
L...i.............dddddddddddddddddddd.L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
d  fg=secondary -- keys, details and headers
k  fg=accent -- a check mark
i  fg=accent -- an icon, in its default role
A  fg=primary bold -- the active link
D  fg=secondary -- a link, a count
U  fg=accent -- the active link's underline
```

### preview

Pills with Usage active, and links with Production active, one row apart.

```wireframe 80x4 id=preview-80
 ◉ Overview  Deploys ˅ ▐Usage new▌ Issues 3

 ◉ Overview  Deploys ˅  Usage new  ⚠ Issues 3
────────────━━━━━━━━━━━─────────────────────────────────────────────────────────
```

```text
Callouts (80x4, 0-based):
1. r0  Pills -- `Usage` active
2. r2-r3  Links -- `Production` active, so `Deploys` is underlined
```

```text
── chars ──
 ◉ Overview  Deploys ˅ ▐Usage new▌ Issues 3

 ◉ Overview  Deploys ˅  Usage new  ⚠ Issues 3
────────────━━━━━━━━━━━─────────────────────────────────────────────────────────
── style ──
wIwwwwwwwwwwwwwwwwwwwwwpPPPPPPPPPpwwwwwwwwnw

.i...........AAAAAAAAD........DDD..w........D
LLLLLLLLLLLLUUUUUUUUUUULLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
i  fg=accent -- an icon, in its default role
w  fg=primary bg=surface -- an item on the pills' well
n  fg=secondary bg=surface -- a count on the well
P  fg=contrast bg=accent bold -- the active pill, solid(accent)
p  fg=accent -- the active pill's caps
I  fg=accent bg=surface -- an icon on the well
A  fg=primary bold -- the active link
D  fg=secondary -- a link, a count
U  fg=accent -- the active link's underline
```

```wireframe 40x4 id=preview-40
 ◉ Overview  Deploys ˅ ▐Usage new▌

 ◉ Overview  Deploys ˅  Usage new
────────────━━━━━━━━━━━─────────────────
```

```text
Callouts (40x4, 0-based):
1. r0  Pills -- `Usage` active
2. r2-r3  Links -- `Production` active, so `Deploys` is underlined
```

```text
── chars ──
 ◉ Overview  Deploys ˅ ▐Usage new▌

 ◉ Overview  Deploys ˅  Usage new
────────────━━━━━━━━━━━─────────────────
── style ──
wIwwwwwwwwwwwwwwwwwwwwwpPPPPPPPPPp

.i...........AAAAAAAAD........DDD
LLLLLLLLLLLLUUUUUUUUUUULLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
i  fg=accent -- an icon, in its default role
w  fg=primary bg=surface -- an item on the pills' well
P  fg=contrast bg=accent bold -- the active pill, solid(accent)
p  fg=accent -- the active pill's caps
I  fg=accent bg=surface -- an icon on the well
A  fg=primary bold -- the active link
D  fg=secondary -- a link, a count
U  fg=accent -- the active link's underline
```

## Key table

A nav is no focus stop and declares no keys.

| Key     | Precondition | Effect                                                | Consumed |
| ------- | ------------ | ----------------------------------------------------- | -------- |
| any key | always       | none; the program binds keys and sets `active` itself | no       |
| Esc     | a group open | closes the group                                      | yes      |

## Mouse table

| Event | Region   | Precondition | Effect                                       | Consumed |
| ----- | -------- | ------------ | -------------------------------------------- | -------- |
| click | Group    | always       | opens its menu, or closes it when open       | yes      |
| click | Item     | not a group  | sends `select` with its id                   | yes      |
| click | Outside  | a group open | closes the group; the click goes on          | no       |
| click | Sub-item | always       | sends `select` with its id; closes the group | yes      |
| move  | Item     | always       | the `hover` fill under the pointer           | no       |

## Colour

| Part                   | Role                                  |
| ---------------------- | ------------------------------------- |
| active link            | `primary`, bold; `━` in `accent`      |
| active pill            | `solid(accent)`; caps in `accent`     |
| count, chevron, detail | `secondary`; on the solid, `contrast` |
| hairline, menu ring    | `border`                              |
| icon                   | its default role; `warn` in `warning` |
| item                   | `primary`; on the well, on `surface`  |
| sub-item check         | `accent`                              |

## Degradation

- `NO_COLOR`: the active pill keeps its caps and turns reverse; the active link keeps its bold and its `━`.
- ASCII: caps are `[` `]`, chevrons `v` and `^`, the underline `=` on a `-` hairline, and checks `x`.

## Open questions

- **Active pill.** `solid(accent)`, the look of a selected segment. The alternative is a neutral raised pill, which keeps `accent` for the one primary action of a screen.
- **Keys.** A nav declares none, so a screen with Tabs and a Nav never has two kinds claiming one key. The alternative declares digits for the first nine sections.
- **Sub-item menu with no cursor.** The menu shows the active sub-item's `✔` and no `❯`, since the nav takes no keys. The alternative gives an open group ↑ ↓ and Enter, as a Menubar menu has.
