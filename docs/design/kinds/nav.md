---
kind: view
status: implemented
wire: nav
swift: Nav
page: Lists
group: lists
milestone: 2
cells: drawn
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

An open group hangs its sub-items under it as a menu, the [Menubar](menubar.md) menu: a rounded ring, then the icon, the label, and the detail at the right edge in `secondary`. The menu's current row is a cursor the nav keeps by itself: it starts on the active sub-item, else on the first, moves with ↑ and ↓, stopping at the ends, and follows the pointer, and it is drawn as the [current row](../tokens.md#selection), `▌` in `accent` and `selection.fill` to the ring. A menu narrower than its rows cuts the details with `…`. A nav too narrow for its items drops whole items from the end, never the active one or the open group, whose menu would otherwise hold the keys with no pill to hang from.

The nav's size includes its open menu, so the menu takes rows of its own: in a `VStack` an open group pushes what is below it down. Put the nav in a `ZStack` over the content, as the [Menubar](menubar.md) is, and the menu is drawn over what is below and moves none of it; the program leaves the nav's closed rows free in the content, one row for `pills` and two for `links`, its hairline included. A view cannot draw outside its own frame, so the nav draws no menu over siblings of a stack.

A nav does not take focus. While no group is open it declares the digits `1` to `9` for its first nine items, which the key legend lists as one entry, `section`, and takes the digits past its items, which do nothing and are not listed, so on a screen of two navs every digit belongs to the first in document order and none reaches the second. A nav of one item that is no group lists no digit, since none changes anything: an item's digit sends `select` with its id, a group's included, and the program decides what a group shows, such as its first sub-item. The digit of the active item opens its group, and is taken and does nothing when the active item is no group. A digit counts the items in order, so the digit of an item dropped for want of room still selects it. While a group is open the nav takes every key, as an open [Menubar](menubar.md) menu does: ↑ and ↓ move the cursor, Enter chooses the sub-item under it and closes the group, Esc and the group's digit close it and choose nothing, and every other key does nothing, so a program's `q` or another digit waits until the group closes. The program sets `active` itself. The digits are the nav's own, as the arrows are a list's, and a kind's key beats a program's key of the same name, so a program binds no digit of its own beside a nav. A click on an item or a sub-item sends `select` with its id; a click on a group opens or closes it, which the nav keeps by itself, since the reference sends no event for it. A group the program names in `open` is open. A person can always close it, with Esc, a press outside or a choice; the close holds until the program gives `open` another value, whatever the program does with what the nav tells it. The same rule holds for the [Menubar](menubar.md) and the [Breadcrumb](breadcrumb.md).

## States

The catalogue's states at 80 and 40 columns.

### pills

Pills with the Deploys group open on its four sub-items, `Production` active. At 40 columns `Issues` drops and the details are cut.

```wireframe 80x7 id=pills-80
 ◉ Overview ▐Deploys ˄▌ Usage new  Issues 3
            ╭──────────────────────────────────────────╮
            │▌ ⇑ Production        Live in each region │
            │  ↺ History           Full history, undos │
            │  ◉ Previews                           12 │
            │  ϟ Hooks       Smoke tests before a push │
            ╰──────────────────────────────────────────╯
```

```text
Callouts (80x7, 0-based):
1. r0 c12-c22  Group -- `Deploys` holds the active sub-item, so it is the active pill, `solid(accent)` between caps; `˄` says its menu is open
2. r0 c0-c11  Well -- items on the `surface` well; the `eye` icon `◉` in `accent`
3. r1-r6 c12-c55  Menu -- the group's sub-items: icon, label, detail in `secondary`; the active sub-item is the current row, `▌` and `selection.fill`
```

```text
── chars ──
 ◉ Overview ▐Deploys ˄▌ Usage new  Issues 3
            ╭──────────────────────────────────────────╮
            │▌ ⇑ Production        Live in each region │
            │  ↺ History           Full history, undos │
            │  ◉ Previews                           12 │
            │  ϟ Hooks       Smoke tests before a push │
            ╰──────────────────────────────────────────╯
── style ──
wIwwwwwwwwwwpPPPPPPPPPpwwwwwwwnnnwwwwwwwwwnw
............LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
............LBSJSSSSSSSSSSSSSSSSSSSTTTTTTTTTTTTTTTTTTTSL
............L..i...................ddddddddddddddddddd.L
............L..i....................................dd.L
............L..i.............ddddddddddddddddddddddddd.L
............LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
d  fg=secondary -- keys, details and headers
i  fg=accent -- an icon, in its default role
w  fg=primary bg=surface -- an item on the pills' well
n  fg=secondary bg=surface -- a count on the well
P  fg=contrast bg=accent bold -- the active pill, solid(accent)
p  fg=accent -- the active pill's caps
I  fg=accent bg=surface -- an icon on the well
B  fg=accent bg=selection.fill -- the selection bar on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
J  fg=accent bg=selection.fill -- an icon or check on the current row
```

```wireframe 40x7 id=pills-40
 ◉ Overview ▐Deploys ˄▌ Usage new
╭──────────────────────────────────────╮
│▌ ⇑ Production    Live in each region │
│  ↺ History       Full history, undos │
│  ◉ Previews                       12 │
│  ϟ Hooks       Smoke tests before a… │
╰──────────────────────────────────────╯
```

```text
Callouts (40x7, 0-based):
1. dropped -- `Issues`: the last item that is not active drops whole
2. r0 c12-c22  Group -- `Deploys` holds the active sub-item, so it is the active pill, `solid(accent)` between caps; `˄` says its menu is open
3. r0 c0-c11  Well -- items on the `surface` well; the `eye` icon `◉` in `accent`
4. r1-r6 c0-c39  Menu -- the group's sub-items: icon, label, detail in `secondary`; the active sub-item is the current row, `▌` and `selection.fill`
```

```text
── chars ──
 ◉ Overview ▐Deploys ˄▌ Usage new
╭──────────────────────────────────────╮
│▌ ⇑ Production    Live in each region │
│  ↺ History       Full history, undos │
│  ◉ Previews                       12 │
│  ϟ Hooks       Smoke tests before a… │
╰──────────────────────────────────────╯
── style ──
wIwwwwwwwwwwpPPPPPPPPPpwwwwwwwnnnw
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
LBSJSSSSSSSSSSSSSSSTTTTTTTTTTTTTTTTTTTSL
L..i...............ddddddddddddddddddd.L
L..i................................dd.L
L..i.............ddddddddddddddddddddd.L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
d  fg=secondary -- keys, details and headers
i  fg=accent -- an icon, in its default role
w  fg=primary bg=surface -- an item on the pills' well
n  fg=secondary bg=surface -- a count on the well
P  fg=contrast bg=accent bold -- the active pill, solid(accent)
p  fg=accent -- the active pill's caps
I  fg=accent bg=surface -- an icon on the well
B  fg=accent bg=selection.fill -- the selection bar on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
J  fg=accent bg=selection.fill -- an icon or check on the current row
```

#### 40 columns, ASCII

Caps become `[` `]`, the chevron `^`, rings `+-|`, and the current row's bar `>`.

```wireframe 40x7 id=pills-ascii-40
 o Overview [Deploys ^] Usage new
+--------------------------------------+
|> ^ Production    Live in each region |
|  History         Full history, undos |
|  o Previews                       12 |
|  ! Hooks       Smoke tests before a~ |
+--------------------------------------+
```

```text
Callouts (40x7, 0-based):
1. r0 c11-c21  Group -- the active pill between `[` `]`; reverse video carries the solid
2. r2-r2 c1-c1  Current row -- `>` in the bar's cell; the fill is reverse video
3. r1-r6 c0-c39  Menu -- rings in `+`, `-` and `|`; icons take their ASCII forms, and `history` has none and takes no cell; cuts end in `~`
```

```text
── chars ──
 o Overview [Deploys ^] Usage new
+--------------------------------------+
|> ^ Production    Live in each region |
|  History         Full history, undos |
|  o Previews                       12 |
|  ! Hooks       Smoke tests before a~ |
+--------------------------------------+
── style ──
wIwwwwwwwwwwpPPPPPPPPPpwwwwwwwnnnw
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
LBSJSSSSSSSSSSSSSSSTTTTTTTTTTTTTTTTTTTSL
L..................ddddddddddddddddddd.L
L..i................................dd.L
L..i.............ddddddddddddddddddddd.L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
d  fg=secondary -- keys, details and headers
i  fg=accent -- an icon, in its default role
w  fg=primary bg=surface -- an item on the pills' well
n  fg=secondary bg=surface -- a count on the well
P  fg=contrast bg=accent bold -- the active pill, solid(accent)
p  fg=accent -- the active pill's caps
I  fg=accent bg=surface -- an icon on the well
B  fg=accent bg=selection.fill -- the selection bar on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
J  fg=accent bg=selection.fill -- an icon or check on the current row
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

```wireframe 80x8 id=links-80
 ◉ Overview  Deploys ˄  Usage  ⚠ Issues 3  ▶ Settings
────────────━━━━━━━━━━━─────────────────────────────────────────────────────────
            ╭──────────────────────────────────────────╮
            │▌ ⇑ Production        Live in each region │
            │  ↺ History           Full history, undos │
            │  ◉ Previews                           12 │
            │  ϟ Hooks       Smoke tests before a push │
            ╰──────────────────────────────────────────╯
```

```text
Callouts (80x8, 0-based):
1. r0 c12-c22  Group -- `Deploys` holds the active sub-item: bold, `━` under it
2. r2-r7 c12-c55  Menu -- the group opens as a menu under its link
```

```text
── chars ──
 ◉ Overview  Deploys ˄  Usage  ⚠ Issues 3  ▶ Settings
────────────━━━━━━━━━━━─────────────────────────────────────────────────────────
            ╭──────────────────────────────────────────╮
            │▌ ⇑ Production        Live in each region │
            │  ↺ History           Full history, undos │
            │  ◉ Previews                           12 │
            │  ϟ Hooks       Smoke tests before a push │
            ╰──────────────────────────────────────────╯
── style ──
.i...........AAAAAAAAD.........W........D..i
LLLLLLLLLLLLUUUUUUUUUUULLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
............LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
............LBSJSSSSSSSSSSSSSSSSSSSTTTTTTTTTTTTTTTTTTTSL
............L..i...................ddddddddddddddddddd.L
............L..i....................................dd.L
............L..i.............ddddddddddddddddddddddddd.L
............LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
d  fg=secondary -- keys, details and headers
i  fg=accent -- an icon, in its default role
W  fg=warning -- the warning icon
A  fg=primary bold -- the active link
D  fg=secondary -- a link, a count
U  fg=accent -- the active link's underline
B  fg=accent bg=selection.fill -- the selection bar on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
J  fg=accent bg=selection.fill -- an icon or check on the current row
```

```wireframe 40x8 id=links-40
 ◉ Overview  Deploys ˄  Usage
────────────━━━━━━━━━━━─────────────────
╭──────────────────────────────────────╮
│▌ ⇑ Production    Live in each region │
│  ↺ History       Full history, undos │
│  ◉ Previews                       12 │
│  ϟ Hooks       Smoke tests before a… │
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
│▌ ⇑ Production    Live in each region │
│  ↺ History       Full history, undos │
│  ◉ Previews                       12 │
│  ϟ Hooks       Smoke tests before a… │
╰──────────────────────────────────────╯
── style ──
.i...........AAAAAAAAD
LLLLLLLLLLLLUUUUUUUUUUULLLLLLLLLLLLLLLLL
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
LBSJSSSSSSSSSSSSSSSTTTTTTTTTTTTTTTTTTTSL
L..i...............ddddddddddddddddddd.L
L..i................................dd.L
L..i.............ddddddddddddddddddddd.L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
d  fg=secondary -- keys, details and headers
i  fg=accent -- an icon, in its default role
A  fg=primary bold -- the active link
D  fg=secondary -- a link, a count
U  fg=accent -- the active link's underline
B  fg=accent bg=selection.fill -- the selection bar on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
J  fg=accent bg=selection.fill -- an icon or check on the current row
```

#### 40 columns, ASCII

The underline is `=` on a `-` hairline.

```wireframe 40x8 id=links-ascii-40
 o Overview  Deploys ^  Usage
------------===========-----------------
+--------------------------------------+
|> ^ Production    Live in each region |
|  History         Full history, undos |
|  o Previews                       12 |
|  ! Hooks       Smoke tests before a~ |
+--------------------------------------+
```

```text
Callouts (40x8, 0-based):
1. r1 c12-c22  Underline -- `=` under the active link, on a `-` hairline
2. r3-r3 c1-c1  Current row -- `>` in the bar's cell
3. r2-r7 c0-c39  Menu -- the same menu as the pills' ASCII drawing
```

```text
── chars ──
 o Overview  Deploys ^  Usage
------------===========-----------------
+--------------------------------------+
|> ^ Production    Live in each region |
|  History         Full history, undos |
|  o Previews                       12 |
|  ! Hooks       Smoke tests before a~ |
+--------------------------------------+
── style ──
.i...........AAAAAAAAD
LLLLLLLLLLLLUUUUUUUUUUULLLLLLLLLLLLLLLLL
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
LBSJSSSSSSSSSSSSSSSTTTTTTTTTTTTTTTTTTTSL
L..................ddddddddddddddddddd.L
L..i................................dd.L
L..i.............ddddddddddddddddddddd.L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
d  fg=secondary -- keys, details and headers
i  fg=accent -- an icon, in its default role
A  fg=primary bold -- the active link
D  fg=secondary -- a link, a count
U  fg=accent -- the active link's underline
B  fg=accent bg=selection.fill -- the selection bar on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
J  fg=accent bg=selection.fill -- an icon or check on the current row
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

.i...........AAAAAAAAD........DDD..W........D
LLLLLLLLLLLLUUUUUUUUUUULLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
i  fg=accent -- an icon, in its default role
w  fg=primary bg=surface -- an item on the pills' well
W  fg=warning -- the warning icon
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

A nav is no focus stop. It declares the nine digits while no group is open, those of its items listed by the key legend as `section`, and while a group is open it takes every key, listing ↑↓ `move`, Esc `close` and Enter `choose`.

| Key                    | Precondition                             | Effect                                                                | Consumed |
| ---------------------- | ---------------------------------------- | --------------------------------------------------------------------- | -------- |
| an item's digit        | no group open, the item not active       | sends `select` with the item's id, a group's too                      | yes      |
| an item's digit        | no group open, the item an active group  | opens its group, which the nav keeps; no event                        | yes      |
| an item's digit        | no group open, the item active, no group | none                                                                  | yes      |
| a digit past the items | no group open                            | none; not listed                                                      | yes      |
| ↓                      | a group open                             | moves the nav's own cursor to the next sub-item, stopping at the last | yes      |
| ↑                      | a group open                             | moves the nav's own cursor to the previous one, stopping at the first | yes      |
| Enter                  | a group open                             | sends `select` with the sub-item under the cursor; closes the group   | yes      |
| Esc                    | a group open                             | closes the group, which the nav keeps; no event                       | yes      |
| the group's digit      | a group open                             | closes the group, as Esc does; not listed                             | yes      |
| any other key          | a group open                             | none; the group stays open                                            | yes      |

## Mouse table

The rows from Menu row on are the [Menubar menu](menubar.md#mouse-table)'s rows; the group stands for the menu's title.

| Event | Region       | Precondition | Effect                                                | Consumed |
| ----- | ------------ | ------------ | ----------------------------------------------------- | -------- |
| click | Group        | always       | opens its menu, or closes it when open; no event      | yes      |
| click | Item         | not a group  | sends `select` with its id                            | yes      |
| move  | Item         | always       | the `hover` fill under the pointer                    | no       |
| move  | Menu row     | enabled      | moves the kind's own cursor to the row, no event      | yes      |
| click | Menu row     | enabled      | sends `select` with the row's id; closes the group    | yes      |
| click | Disabled row | always       | none; the menu stays open                             | yes      |
| click | Outside      | a group open | closes the group, no event; the click goes no further | yes      |

The `move` row on an item is specified and not yet built: a nav never draws item hover, and with a group open it acts on motion only over the menu rows. The `move` row on a menu row is built.

## Colour

| Part                   | Role                                  |
| ---------------------- | ------------------------------------- |
| active link            | `primary`, bold; `━` in `accent`      |
| active pill            | `solid(accent)`; caps in `accent`     |
| count, chevron, detail | `secondary`; on the solid, `contrast` |
| hairline, menu ring    | `border`                              |
| icon                   | its default role; `warn` in `warning` |
| item                   | `primary`; on the well, on `surface`  |
| active sub-item        | `▌` in `accent`; `selection.fill`     |

## Degradation

- `NO_COLOR`: the active pill keeps its caps and turns reverse; the active link keeps its bold and its `━`.
- ASCII: caps are `[` `]`, chevrons `v` and `^`, the underline `=` on a `-` hairline, and the current row's bar `>`.

## Open questions

- **Active pill.** `solid(accent)`, the look of a selected segment. The alternative is a neutral raised pill, which keeps `accent` for the one primary action of a screen.
- **Digits of dropped items.** A digit counts the items in order, so an item dropped for want of room keeps its digit and the digit selects it, which then draws it in the last place. The alternative gives digits only to the items drawn, so a digit's item changes with the width.
- **Two navs.** The first nav in document order takes all nine digits, so a second nav on the screen has none, even a digit the first has no item for. The alternative splits the digits, the second nav's items taking those past the first's, which a person cannot tell from the legend.
- **Digits off.** The digits are the nav's own and a program cannot turn them off or rename them, as it cannot a list's arrows or the [Tabs](tabs.md)' `[` and `]`. The alternative is a modifier on the nav that names its keys or drops them, for a screen whose digits mean something else.
