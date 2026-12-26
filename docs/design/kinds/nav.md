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

Moves between an app's main areas: a row of pills or of links, in which an entry may be a group that holds further entries in a menu.

TSP reference: `elements/lists.md#nav`.

## Anatomy

Each item is its icon and one blank cell, its label, then `˅` when it is a group (` ˄` while open) and its count after one blank cell, with one blank cell on each side; items abut, so they sit two cells apart. An item is active when its id is `active`, and a group is active when one of its sub-items is.

- `links`: the items on one row, then a hairline in `border` across the full width; under the active item, padding included, it turns to `━` in `accent`, the [Tabs](tabs.md) underline. The active label is bold; counts are `secondary`.
- `pills` (the default): a `surface` well holds the items. The active item is `solid(accent)` between [caps](../tokens.md#caps); counts are `secondary`, `contrast` on the solid.

Both are styles, set with `navStyle(_:)` on a nav or on anything that holds one; `.automatic` draws `pills`.

An open group hangs its sub-items under it as a menu, the [Menubar](menubar.md) menu: a rounded ring, then an icon column when any row has an icon that shows, the label, and the detail at the right edge in `secondary`. The icon column is blank in a row with no icon and in one whose icon does not show, having no glyph or one wider than a cell such as `image`'s `[img]`, so the labels line up, and ASCII draws none. The menu's current row is a cursor the nav keeps by itself: it starts on the active sub-item, else on the first, moves with ↑ and ↓, stopping at the ends, and follows the pointer, and it is drawn as the [current row](../tokens.md#selection), `▌` in `accent` and `selection.fill` to the ring. A menu narrower than its rows cuts the details with `…`.

The nav keeps one row. When its items do not all fit, it ends in a `More N ˅` item, `N` the count of the items it holds, drawn as a closed group is, `˄` while its menu is open. The items that show are the longest run from the first that fits together with `More`. The active item and an open group always show, since an open group's menu needs its pill to hang from: one the run leaves out takes the last place of the run, and the item there goes into `More`, so `More` holds the items it does not show in their order. A click on `More` opens a menu of those items under it, the group's menu with its ring, cursor, keys and clicks; each row is the item's icon and label with its count at the right edge, where a sub-item has its detail. Choosing a row sends `select` with its id and closes the menu, and once the program sets `active` the item shows in the last place before `More`. An item that is a group is chosen whole from that menu, as its digit chooses it: the row sends `select` with the group's id, and the program decides what the group shows; once active it shows in the strip, where a click or its digit opens its own menu. While `More` is open it keeps the items it opened on, whatever the width, so its menu does not change under the pointer; the strip fits its width again once the menu closes. When even the kept items and `More` do not fit, `More` takes the strip's last cells, whole, and the kept items are cut where `More` starts, so `More` always shows while the strip is at least as wide as it; narrower than that, the frame cuts `More` too. A click lands on the cells drawn: on what shows of a cut item, and on `More`.

The nav's size is its closed rows, one row for `pills` and two for `links`, its hairline included. An open menu is a [layer](overlay.md) over the page and takes no room in the layout, so the nav lies in a `VStack` with the content under it. A nav too narrow to show the open group's pill keeps the menu open and hangs it under the nav.

A nav is no focus stop, though an open menu of its holds focus and gives it back on close. While no group is open it declares the digits `1` to `9` for its first nine items, which the key legend lists as one entry, `section`. A nav of one item that is no group declares no digit, since none changes anything. An item's digit sends `select` with its id, a group's included, and the program decides what a group shows, such as its first sub-item. The digit of the active item opens its group, and is taken and does nothing when the active item is no group. A digit counts the items in order, so the digit of an item `More` holds still selects it. While `More` shows, `0` opens its menu and closes it again, as a group's digit does, so the items past the ninth are in reach of the keyboard too; the legend lists it as `more`, and a nav whose items all fit declares no `0`. While a group or `More` is open the nav takes every key, as an open [Menubar](menubar.md) menu does: ↑ and ↓ move the cursor, Enter chooses the sub-item under it and closes the group, Esc and the group's digit, or `0` for `More`, close it and choose nothing, and every other key does nothing, so a program's `q` or another digit waits until the group closes. The program sets `active` itself. The digits are the nav's own, as the arrows are a list's, and a kind's key beats a program's key of the same name, so a program binds no digit of its own beside a nav. A click on an item or a sub-item sends `select` with its id; a click on a group opens or closes it, which the nav keeps by itself, since the reference sends no event for it. A group the program names in `open` is open. A person can always close it, with Esc, a press outside or a choice; the close holds until the program gives `open` another value, whatever the program does with what the nav tells it. The same rule holds for the [Menubar](menubar.md) and the [Breadcrumb](breadcrumb.md).

## States

The catalogue's states at 80 and 40 columns.

### pills

Pills with the Deploys group open on its four sub-items, `Production` active. At 40 columns `Usage` and `Issues` go into `More 2 ˅` and the details are cut.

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
 ◉ Overview ▐Deploys ˄▌ More 2 ˅
╭──────────────────────────────────────╮
│▌ ⇑ Production    Live in each region │
│  ↺ History       Full history, undos │
│  ◉ Previews                       12 │
│  ϟ Hooks       Smoke tests before a… │
╰──────────────────────────────────────╯
```

```text
Callouts (40x7, 0-based):
1. r0 c23-c31  More -- `Usage` and `Issues` do not fit, so `More 2 ˅` ends the strip and holds them
2. r0 c12-c22  Group -- `Deploys` holds the active sub-item, so it is the active pill, `solid(accent)` between caps; `˄` says its menu is open
3. r0 c0-c11  Well -- items on the `surface` well; the `eye` icon `◉` in `accent`
4. r1-r6 c0-c39  Menu -- the group's sub-items: icon, label, detail in `secondary`; the active sub-item is the current row, `▌` and `selection.fill`
```

```text
── chars ──
 ◉ Overview ▐Deploys ˄▌ More 2 ˅
╭──────────────────────────────────────╮
│▌ ⇑ Production    Live in each region │
│  ↺ History       Full history, undos │
│  ◉ Previews                       12 │
│  ϟ Hooks       Smoke tests before a… │
╰──────────────────────────────────────╯
── style ──
wIwwwwwwwwwwpPPPPPPPPPpwwwwwwnwww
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
 o Overview [Deploys ^] More 2 v
+--------------------------------------+
|> Production      Live in each region |
|  History         Full history, undos |
|  Previews                         12 |
|  Hooks       Smoke tests before a p~ |
+--------------------------------------+
```

```text
Callouts (40x7, 0-based):
1. r0 c11-c21  Group -- the active pill between `[` `]`; reverse video carries the solid
2. r2-r2 c1-c1  Current row -- `>` in the bar's cell; the fill is reverse video
3. r1-r6 c0-c39  Menu -- rings in `+`, `-` and `|`; the menu draws no icons; cuts end in `~`
```

```text
── chars ──
 o Overview [Deploys ^] More 2 v
+--------------------------------------+
|> Production      Live in each region |
|  History         Full history, undos |
|  Previews                         12 |
|  Hooks       Smoke tests before a p~ |
+--------------------------------------+
── style ──
wIwwwwwwwwwwpPPPPPPPPPpwwwwwwnwww
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
LBSSSSSSSSSSSSSSSSSTTTTTTTTTTTTTTTTTTTSL
L..................ddddddddddddddddddd.L
L...................................dd.L
L..............ddddddddddddddddddddddd.L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
d  fg=secondary -- keys, details and headers
w  fg=primary bg=surface -- an item on the pills' well
n  fg=secondary bg=surface -- a count on the well
P  fg=contrast bg=accent bold -- the active pill, solid(accent)
p  fg=accent -- the active pill's caps
I  fg=accent bg=surface -- an icon on the well
B  fg=accent bg=selection.fill -- the selection bar on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
```

#### 40 columns, More open

After Esc closes the group, a click on `More 2 ˅` opens its menu: the items it holds in their order, each count at the right edge, the cursor on the first.

```wireframe 40x5 id=more-open-40
 ◉ Overview ▐Deploys ˅▌ More 2 ˄
                       ╭──────────────╮
                       │▌ Usage   new │
                       │  Issues    3 │
                       ╰──────────────╯
```

```text
Callouts (40x5, 0-based):
1. r0 c23-c31  More -- open: `˄`
2. r1-r4 c23-c38  Menu -- the group's menu, hung under `More`; a count stands where a sub-item's detail does
```

```text
── chars ──
 ◉ Overview ▐Deploys ˅▌ More 2 ˄
                       ╭──────────────╮
                       │▌ Usage   new │
                       │  Issues    3 │
                       ╰──────────────╯
── style ──
wIwwwwwwwwwwpPPPPPPPPPpwwwwwwnwww
.......................LLLLLLLLLLLLLLLL
.......................LBSSSSSSSSSTTTSL
.......................L............d.L
.......................LLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
d  fg=secondary -- keys, details and headers
w  fg=primary bg=surface -- an item on the pills' well
n  fg=secondary bg=surface -- a count on the well
P  fg=contrast bg=accent bold -- the active pill, solid(accent)
p  fg=accent -- the active pill's caps
I  fg=accent bg=surface -- an icon on the well
B  fg=accent bg=selection.fill -- the selection bar on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
```

### pills-step-1

After a click on Usage: it is active and the group is closed. At 40 columns `Usage` takes the place of `Deploys`, which goes into `More 2 ˅` with `Issues`.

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
 ◉ Overview ▐Usage new▌ More 2 ˅
```

```text
Callouts (40x1, 0-based):
1. r0 c12-c22  Pill -- `Usage` active; its count `new` stays `contrast` on the solid
2. r0 c23-c31  More -- the run that fits with `More` is `Overview` and `Deploys`; `Usage`, active, takes the last place of it, so `More 2 ˅` holds `Deploys` and `Issues`
```

```text
── chars ──
 ◉ Overview ▐Usage new▌ More 2 ˅
── style ──
wIwwwwwwwwwwpPPPPPPPPPpwwwwwwnwww
── legend ──
.  default
w  fg=primary bg=surface -- an item on the pills' well
n  fg=secondary bg=surface -- a count on the well
P  fg=contrast bg=accent bold -- the active pill, solid(accent)
p  fg=accent -- the active pill's caps
I  fg=accent bg=surface -- an icon on the well
```

### links

Links over a hairline, the Deploys group open. At 40 columns `Issues` and `Settings` go into `More 2 ˅`.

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
 ◉ Overview  Deploys ˄  Usage  More 2 ˅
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
1. r0 c30-c38  More -- `Issues` and `Settings` do not fit, so `More 2 ˅` ends the strip and holds them; its count and chevron are `secondary`, as a link's are
2. r0 c12-c22  Group -- `Deploys` holds the active sub-item: bold, `━` under it
3. r2-r7 c0-c39  Menu -- the group opens as a menu under its link
```

```text
── chars ──
 ◉ Overview  Deploys ˄  Usage  More 2 ˅
────────────━━━━━━━━━━━─────────────────
╭──────────────────────────────────────╮
│▌ ⇑ Production    Live in each region │
│  ↺ History       Full history, undos │
│  ◉ Previews                       12 │
│  ϟ Hooks       Smoke tests before a… │
╰──────────────────────────────────────╯
── style ──
.i...........AAAAAAAAD..............D.D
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
 o Overview  Deploys ^  Usage  More 2 v
------------===========-----------------
+--------------------------------------+
|> Production      Live in each region |
|  History         Full history, undos |
|  Previews                         12 |
|  Hooks       Smoke tests before a p~ |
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
 o Overview  Deploys ^  Usage  More 2 v
------------===========-----------------
+--------------------------------------+
|> Production      Live in each region |
|  History         Full history, undos |
|  Previews                         12 |
|  Hooks       Smoke tests before a p~ |
+--------------------------------------+
── style ──
.i...........AAAAAAAAD..............D.D
LLLLLLLLLLLLUUUUUUUUUUULLLLLLLLLLLLLLLLL
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
LBSSSSSSSSSSSSSSSSSTTTTTTTTTTTTTTTTTTTSL
L..................ddddddddddddddddddd.L
L...................................dd.L
L..............ddddddddddddddddddddddd.L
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
 ◉ Overview ▐Usage new▌ More 2 ˅

 ◉ Overview  Deploys ˅  More 2 ˅
────────────━━━━━━━━━━━─────────────────
```

```text
Callouts (40x4, 0-based):
1. r0  Pills -- `Usage` active
2. r2-r3  Links -- `Production` active, so `Deploys` is underlined
```

```text
── chars ──
 ◉ Overview ▐Usage new▌ More 2 ˅

 ◉ Overview  Deploys ˅  More 2 ˅
────────────━━━━━━━━━━━─────────────────
── style ──
wIwwwwwwwwwwpPPPPPPPPPpwwwwwwnwww

.i...........AAAAAAAAD.......D.D
LLLLLLLLLLLLUUUUUUUUUUULLLLLLLLLLLLLLLLL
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

## Key table

A nav is no focus stop. It declares the digits of its first nine items while no menu is open, listed by the key legend as `section`, and `0` while `More` shows, listed as `more`, which a legend too narrow for every key keeps longer than a menubar's F10 and drops before the keys that switch views and quit; while a group or `More` is open it takes every key, listing ↑↓ `move`, Esc `close` and Enter `choose`.

| Key               | Precondition                             | Effect                                                                | Consumed |
| ----------------- | ---------------------------------------- | --------------------------------------------------------------------- | -------- |
| an item's digit   | no group open, the item not active       | sends `select` with the item's id, a group's too                      | yes      |
| an item's digit   | no group open, the item an active group  | opens its group, which the nav keeps; no event                        | yes      |
| an item's digit   | no group open, the item active, no group | none                                                                  | yes      |
| `0`               | no group open, `More` showing            | opens `More`'s menu, which the nav keeps; no event                    | yes      |
| ↓                 | a group or `More` open                   | moves the nav's own cursor to the next row, stopping at the last      | yes      |
| ↑                 | a group or `More` open                   | moves the nav's own cursor to the previous one, stopping at the first | yes      |
| Enter             | a group or `More` open                   | sends `select` with the row under the cursor; closes the menu         | yes      |
| Esc               | a group or `More` open                   | closes the menu, which the nav keeps; no event                        | yes      |
| the group's digit | a group open                             | closes the group, as Esc does; not listed                             | yes      |
| `0`               | `More` open                              | closes the menu, as Esc does; not listed                              | yes      |
| any other key     | a group or `More` open                   | none; the menu stays open                                             | yes      |

## Mouse table

The rows from Menu row on are the [Menubar menu](menubar.md#mouse-table)'s rows; the group, or `More`, stands for the menu's title.

| Event | Region       | Precondition | Effect                                               | Consumed |
| ----- | ------------ | ------------ | ---------------------------------------------------- | -------- |
| click | Group        | always       | opens its menu, or closes it when open; no event     | yes      |
| click | Item         | not a group  | sends `select` with its id                           | yes      |
| click | More         | always       | opens its menu, or closes it when open; no event     | yes      |
| move  | Item         | always       | the `hover` fill under the pointer                   | no       |
| move  | Menu row     | enabled      | moves the kind's own cursor to the row, no event     | yes      |
| click | Menu row     | enabled      | sends `select` with the row's id; closes the menu    | yes      |
| click | Disabled row | always       | none; the menu stays open                            | yes      |
| click | Outside      | a menu open  | closes the menu, no event; the click goes no further | yes      |

The `hover` fill shows under an item, a group and `More`, with a menu open or closed, and under the active link; the active pill keeps its own fill.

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
- ASCII: caps are `[` `]`, chevrons `v` and `^`, `More`'s too, the underline `=` on a `-` hairline, and the current row's bar `>`.

## Open questions

- **Active pill.** `solid(accent)`, the look of a selected segment. The alternative is a neutral raised pill, which keeps `accent` for the one primary action of a screen.
- **More.** A strip too narrow for its items ends in `More N ˅`, which holds the rest in a menu. The alternatives are dropping items without a mark, which hides that they exist; wrapping onto more rows, which moves what is under the nav with the width; and a scrolling strip, which hides items as dropping does until a person scrolls.
- **More by key.** `0` opens `More` while it shows, as a group's digit opens the group, so an item past the ninth is in reach of the keyboard. The alternative opens `More` by the pointer alone and leaves the items past the ninth to it.
- **A group in More.** A group `More` holds is chosen whole, as its digit chooses it, and opens its own menu once it shows in the strip. The alternative nests its sub-items under its row in the `More` menu, a second level of menu for a strip that is already short of room.
- **Digits of held items.** A digit counts the items in order, so an item `More` holds keeps its digit and the digit selects it, which then draws it in the last place before `More`. The alternative gives digits only to the items drawn, so a digit's item changes with the width.
- **Two navs.** A nav declares only its own items' digits, so on a screen of two navs the second's items past the first's count take the later digits, and the legend lists the two runs apart: a screen should hold one live nav. The alternative has a nav take all nine digits, so the first nav owns them, which takes the digits past its items from the program.
- **Digits off.** The digits are the nav's own and a program cannot turn them off or rename them, as it cannot a list's arrows or the [Tabs](tabs.md)' `[` and `]`. The alternative is a modifier on the nav that names its keys or drops them, for a screen whose digits mean something else.
