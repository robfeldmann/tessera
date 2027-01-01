---
kind: view
status: implemented
wire:
- nav
- tabs
swift: TabBar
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

# TabBar

A row of the places of an app or of a page, one of them current. The bar draws the row; the program draws the page of the current entry beside it.

TSP reference: `elements/lists.md#nav` and `elements/lists.md#tabs`.

To choose a value rather than a place, such as a filter, use a [Picker](../widgets/picker.md) in its `segmented` style: it is one Tab stop with the arrows inside, and it takes no `[` and `]`.

## Anatomy

Each entry is its icon and one blank cell when it has one, its label, its count after one blank cell, and `˅` when it opens a menu (`˄` while open), with one blank cell on each side; entries abut, so labels sit two cells apart. Icon, count and menu are optional. An entry is active when its value is the selection, and an entry with a menu also when the value of one of its rows is. Labels are spans: a run with a style of its own, such as a muted number, keeps it.

- `underlined`: two rows. The entries, then a hairline in `border` across the full width; under the active entry, padding included, the hairline turns to `━` in `accent`. The active label is `primary` and bold, the others are `secondary`, and so are counts and chevrons.
- `filled`: one row on a `surface` well as wide as its entries. The active entry is `solid(accent)` and its padding cells draw as the `▐` `▌` [caps](../tokens.md#caps), so the bar keeps its width whichever entry is active; counts are `secondary`, `contrast` on the solid.

Both are styles, set with `tabBarStyle(_:)` on a bar or on anything that holds one. `automatic` draws `filled` when an entry has an icon or a menu, which is how an app's own navigation looks, and `underlined` otherwise. A style never changes the keys.

An open menu is the [MenuBar](menubar.md) menu, hung under its entry: a rounded ring, then an icon column when any row has an icon that shows, the label, and the detail at the right edge in `secondary`. The icon column is blank in a row with no icon and in one whose icon does not show, having no glyph or one wider than a cell such as `image`'s `[img]`, so the labels line up, and ASCII draws none. The menu's current row is a cursor the bar keeps by itself: it starts on the active row, else on the first, moves with ↑ and ↓, stopping at the ends, and follows the pointer, and it is drawn as the [current row](../tokens.md#selection), `▌` in `accent` and `selection.fill` to the ring. A menu narrower than its rows cuts the details with `…`. The menu is a [layer](overlay.md) over the page and takes no room in the layout.

### Overflow

The bar keeps one row of entries. When they do not all fit, it ends in a `More N ˅` entry, `N` the count of the entries it holds, drawn as a closed group is. The entries that show are the longest run from the first that fits together with `More`. The active entry always shows, and so does one whose menu is open while there are cells for it: one the run leaves out takes the last place of the run, and the entry there goes into `More`, which holds the entries it does not show in their order. The bar remembers nothing between draws: the same entries, selection and width always show the same row.

A click on `More` opens a menu of the entries it holds, with the ring, cursor, keys and clicks of any other; each row is the entry's icon and label with its count at the right edge. Choosing a row selects the entry and closes the menu, and once it is active it shows in the last place before `More`. An entry with a menu is chosen whole from there; once active it shows in the row, where a click opens its own menu. While `More` is open its menu keeps the entries it opened on, whatever the width, so it does not change under the pointer; an entry a narrower width then leaves out counts in `N` and joins the menu when it next opens.

When the entries that show and `More` do not fit, `More` takes the last cells, whole, the active entry takes what it needs of the others, and the rest go to the other entries from the left, each cut with `…`. An entry left with no cells counts in `N`, even one whose menu is open, and an open menu stays open. The least the active entry shows beside `More` is its icon, when it has one, and a character of its name before the `…`, or its icon alone when it has no name; with less room it is drawn alone, without `More`, cut with `…` when it does not fit whole. Narrower than a character and its `…`, the frame cuts it. The active entry always shows, a click lands on the cells drawn, and the bar is never wider than it is offered.

The entries that an entry drawn alone leaves out stay in reach of the keys: the brackets step through them, their digits choose them, and `0` opens the menu of them that `More` would. A menu of `More` that is open when the bar gets that narrow stays open, with its cursor and its keys. A menu whose entry, or `More`, is not drawn hangs from the start of the bar, right under it.

### Selection and keys

Each entry and menu row has a value of the program's type, and entries with one label are told apart by it. The program owns the selection. The bar shows it and asks for another: it writes the binding, when it was given one, and calls `onSelect`, the active entry included. A bar over a constant binding, and an inert one, show their selection and take no key and no press. Two bars, or a bar and its page, never disagree, since neither keeps a selection of its own.

The bar is no focus stop, though an open menu of its holds focus and gives it back on close. Choosing an entry replaces the page beside the bar, so when that page held focus, focus goes to the view that has it by default: the first on screen that `prefersDefaultFocus()` marks, or else the first that takes focus ([focus and key routing](../../spec/phase-4/slice-04-focus-and-key-routing.md)). Its keys work wherever focus is, unless the focused view or its ancestors take them first. `keys(_:)` names them:

- `brackets`, the default: `[` and `]` step to the previous and the next place and wrap at the ends. A menu's rows are places too, stepped through where their entry stands, and entries in `More` are stepped through where they stand among the others.
- `digits`: `1` to `9` choose the first nine entries by their place, whether they show or `More` holds them, and the digit of an active entry with a menu opens it. `0` opens `More` while there are entries it holds, those of a bar too narrow to draw `More` among them. A bar of one entry with no menu declares no digit, since none changes anything.
- `none`: no key. Use it when the program binds its own.

Two bars on a screen whose keys are the same both declare them, and the first takes them; give the one that switches the app's places `digits` and the one inside a page `brackets`. The [key legend](../widgets/key-legend.md) names the digits `section` and the brackets `view`, so the two read apart.

### How it is sent

A host that draws its own controls is sent one of two elements. A bar is sent as `nav` when its style is `filled` or an entry has an icon or a menu, and as `tabs` otherwise; a count is part of either. It is sent under the look the style names, `pills` or `links` and `underline`, and `automatic` sends none, which leaves the look to the host. The element can change while the bar is on screen, as an entry gets an icon or a menu or the style changes; the bar stays the same view, and an open menu stays open with its cursor.

## States

The catalogue's states at 80 and 40 columns, then bars too [narrow](#narrow) for their entries.

### default

Three plain entries, the second with a muted number in its label, `Files` active.

```wireframe 80x2 id=default-80
 Files  Commits 12  Checks
━━━━━━━─────────────────────────────────────────────────────────────────────────
```

```text
Callouts (80x2, 0-based):
1. r0 c0-c6  Entry -- `Files` active: `primary` bold, `━` under it in `accent`
2. r0 c7-c18  Entry -- `Commits 12`: `secondary`
3. r0 c19-c26  Entry -- `Checks`: `secondary`
4. r1 c27-c79  Hairline -- the rule runs to the full width, in `border`
```

```text
── chars ──
 Files  Commits 12  Checks
━━━━━━━─────────────────────────────────────────────────────────────────────────
── style ──
.AAAAA..dddddddddd..dddddd
UUUUUUULLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
A  fg=primary bold -- the active entry's label
d  fg=secondary -- another entry's label, a count
U  fg=accent -- the active entry's underline
L  fg=border -- the bar's hairline
```

```wireframe 40x2 id=default-40
 Files  Commits 12  Checks
━━━━━━━─────────────────────────────────
```

```text
Callouts (40x2, 0-based):
1. r0 c0-c6  Entry -- `Files` active: `primary` bold, `━` under it in `accent`
2. r0 c7-c18  Entry -- `Commits 12`: `secondary`
3. r0 c19-c26  Entry -- `Checks`: `secondary`
4. r1 c27-c39  Hairline -- the rule runs to the full width, in `border`
```

```text
── chars ──
 Files  Commits 12  Checks
━━━━━━━─────────────────────────────────
── style ──
.AAAAA..dddddddddd..dddddd
UUUUUUULLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
A  fg=primary bold -- the active entry's label
d  fg=secondary -- another entry's label, a count
U  fg=accent -- the active entry's underline
L  fg=border -- the bar's hairline
```

#### 40 columns, ASCII

The hairline is `-` and the underline `=`.

```wireframe 40x2 id=default-ascii-40
 Files  Commits 12  Checks
=======---------------------------------
```

```text
Callouts (40x2, 0-based):
1. r1 c0-c6  Underline -- `=` under the active entry, on a `-` hairline
```

```text
── chars ──
 Files  Commits 12  Checks
=======---------------------------------
── style ──
.AAAAA..dddddddddd..dddddd
UUUUUUULLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
A  fg=primary bold -- the active entry's label
d  fg=secondary -- another entry's label, a count
U  fg=accent -- the active entry's underline
L  fg=border -- the bar's hairline
```

### default-step-1

After `]`: `Commits` is active. Its count stays `secondary` while the label turns bold.

```wireframe 80x2 id=default-step-1-80
 Files  Commits 12  Checks
───────━━━━━━━━━━━━─────────────────────────────────────────────────────────────
```

```text
Callouts (80x2, 0-based):
1. r0 c0-c6  Entry -- `Files`: `secondary`
2. r0 c7-c18  Entry -- `Commits 12` active: `primary` bold, `━` under it in `accent`
3. r0 c19-c26  Entry -- `Checks`: `secondary`
4. r1 c27-c79  Hairline -- the rule runs to the full width, in `border`
```

```text
── chars ──
 Files  Commits 12  Checks
───────━━━━━━━━━━━━─────────────────────────────────────────────────────────────
── style ──
.ddddd..AAAAAAAAdd..dddddd
LLLLLLLUUUUUUUUUUUULLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
A  fg=primary bold -- the active entry's label
d  fg=secondary -- another entry's label, a count
U  fg=accent -- the active entry's underline
L  fg=border -- the bar's hairline
```

```wireframe 40x2 id=default-step-1-40
 Files  Commits 12  Checks
───────━━━━━━━━━━━━─────────────────────
```

```text
Callouts (40x2, 0-based):
1. r0 c0-c6  Entry -- `Files`: `secondary`
2. r0 c7-c18  Entry -- `Commits 12` active: `primary` bold, `━` under it in `accent`
3. r0 c19-c26  Entry -- `Checks`: `secondary`
4. r1 c27-c39  Hairline -- the rule runs to the full width, in `border`
```

```text
── chars ──
 Files  Commits 12  Checks
───────━━━━━━━━━━━━─────────────────────
── style ──
.ddddd..AAAAAAAAdd..dddddd
LLLLLLLUUUUUUUUUUUULLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
A  fg=primary bold -- the active entry's label
d  fg=secondary -- another entry's label, a count
U  fg=accent -- the active entry's underline
L  fg=border -- the bar's hairline
```

### narrow

Four entries that need 39 columns, in fewer. At 34 with `Deploys` active, `Activity` and `Config` go into `More`.

```wireframe 34x2 id=narrow-34
 Deploys 48  Pods 12  More 2 ˅
━━━━━━━━━━━━──────────────────────
```

```text
Callouts (34x2, 0-based):
1. r0 c0-c11  Entry -- `Deploys 48` active
2. r0 c21-c30  More -- `Activity` and `Config` do not fit
```

```text
── chars ──
 Deploys 48  Pods 12  More 2 ˅
━━━━━━━━━━━━──────────────────────
── style ──
.AAAAAAAddd..ddddddd..dddddd.d
UUUUUUUUUUUULLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
A  fg=primary bold -- the active entry's label
d  fg=secondary -- another entry's label, a count, a chevron
U  fg=accent -- the active entry's underline
L  fg=border -- the bar's hairline
```

After `]` three times: `Config` is active and takes the last place before `More`.

```wireframe 34x2 id=narrow-step-3-34
 Deploys 48  Config  More 2 ˅
────────────━━━━━━━━──────────────
```

```text
Callouts (34x2, 0-based):
1. r0 c12-c19  Entry -- `Config` active, in the last place before `More`
2. r0 c20-c29  More -- holds `Pods` and `Activity`
```

```text
── chars ──
 Deploys 48  Config  More 2 ˅
────────────━━━━━━━━──────────────
── style ──
.dddddddddd..AAAAAA..dddddd.d
LLLLLLLLLLLLUUUUUUUULLLLLLLLLLLLLL
── legend ──
.  default
A  fg=primary bold -- the active entry's label
d  fg=secondary -- another entry's label, a count, a chevron
U  fg=accent -- the active entry's underline
L  fg=border -- the bar's hairline
```

At 16 not even the active entry fits beside `More`, so its label is cut.

```wireframe 16x2 id=narrow-16
 Act…  More 3 ˅
━━━━━━──────────
```

```text
Callouts (16x2, 0-based):
1. r0 c0-c5  Entry -- `Activity` active, cut with `…` where `More` starts
2. r0 c6-c15  More -- holds the other three
```

```text
── chars ──
 Act…  More 3 ˅
━━━━━━──────────
── style ──
.AAAA..dddddd.d
UUUUUULLLLLLLLLL
── legend ──
.  default
A  fg=primary bold -- the active entry's label
d  fg=secondary -- another entry's label, a count, a chevron
U  fg=accent -- the active entry's underline
L  fg=border -- the bar's hairline
```

At 13 a character of the active entry and its `…` do not fit beside `More`, so the entry is drawn alone.

```wireframe 13x2 id=narrow-13
 Activity
━━━━━━━━━━───
```

```text
Callouts (13x2, 0-based):
1. r0 c0-c9  Entry -- `Activity` active, alone; `0` opens the menu of the other three
```

```text
── chars ──
 Activity
━━━━━━━━━━───
── style ──
.AAAAAAAA
UUUUUUUUUULLL
── legend ──
.  default
A  fg=primary bold -- the active entry's label
U  fg=accent -- the active entry's underline
L  fg=border -- the bar's hairline
```

At 8 it does not fit whole.

```wireframe 8x2 id=narrow-8
 Activ…
━━━━━━━━
```

```text
Callouts (8x2, 0-based):
1. r0 c0-c7  Entry -- `Activity` active, alone and cut with `…`
```

```text
── chars ──
 Activ…
━━━━━━━━
── style ──
.AAAAAA
UUUUUUUU
── legend ──
.  default
A  fg=primary bold -- the active entry's label
U  fg=accent -- the active entry's underline
```

### filled

Entries with icons, counts and a menu, in the `filled` style, with the `Deploys` menu open on its four rows, `Production` active. At 40 columns `Usage` and `Issues` go into `More 2 ˅` and the details are cut.

```wireframe 80x7 id=filled-80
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
wIwwwwwwwwwwpPPPPPPPPPpwwwwwwnnnnwwwwwwwwnnw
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
w  fg=primary bg=surface -- an entry on the well
n  fg=secondary bg=surface -- a count on the well
P  fg=contrast bg=accent bold -- the active entry, solid(accent)
p  fg=accent -- the active entry's caps
I  fg=accent bg=surface -- an icon on the well
B  fg=accent bg=selection.fill -- the selection bar on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
J  fg=accent bg=selection.fill -- an icon or check on the current row
```

```wireframe 40x7 id=filled-40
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
wIwwwwwwwwwwpPPPPPPPPPpwwwwwnnwww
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
w  fg=primary bg=surface -- an entry on the well
n  fg=secondary bg=surface -- a count on the well
P  fg=contrast bg=accent bold -- the active entry, solid(accent)
p  fg=accent -- the active entry's caps
I  fg=accent bg=surface -- an icon on the well
B  fg=accent bg=selection.fill -- the selection bar on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
J  fg=accent bg=selection.fill -- an icon or check on the current row
```

#### 40 columns, ASCII

Caps become `[` `]`, the chevron `^`, rings `+-|`, and the current row's bar `>`.

```wireframe 40x7 id=filled-ascii-40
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
wIwwwwwwwwwwpPPPPPPPPPpwwwwwnnwww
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
w  fg=primary bg=surface -- an entry on the well
n  fg=secondary bg=surface -- a count on the well
P  fg=contrast bg=accent bold -- the active entry, solid(accent)
p  fg=accent -- the active entry's caps
I  fg=accent bg=surface -- an icon on the well
B  fg=accent bg=selection.fill -- the selection bar on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
```

#### 40 columns, More open

After Esc closes the menu, a click on `More 2 ˅` opens its own: the entries it holds in their order, each count at the right edge, the cursor on the first.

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
wIwwwwwwwwwwpPPPPPPPPPpwwwwwnnwww
.......................LLLLLLLLLLLLLLLL
.......................LBSSSSSSSSSTTTSL
.......................L............d.L
.......................LLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
d  fg=secondary -- keys, details and headers
w  fg=primary bg=surface -- an entry on the well
n  fg=secondary bg=surface -- a count on the well
P  fg=contrast bg=accent bold -- the active entry, solid(accent)
p  fg=accent -- the active entry's caps
I  fg=accent bg=surface -- an icon on the well
B  fg=accent bg=selection.fill -- the selection bar on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
```

### filled-step-1

After a click on `Usage`: it is active and the menu is closed. At 40 columns `Usage` takes the place of `Deploys`, which goes into `More 2 ˅` with `Issues`.

```wireframe 80x1 id=filled-step-1-80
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
wIwwwwwwwwwwwwwwwwwwwwwpPPPPPPPPPpwwwwwwwnnw
── legend ──
.  default
w  fg=primary bg=surface -- an entry on the well
n  fg=secondary bg=surface -- a count on the well
P  fg=contrast bg=accent bold -- the active entry, solid(accent)
p  fg=accent -- the active entry's caps
I  fg=accent bg=surface -- an icon on the well
```

```wireframe 40x1 id=filled-step-1-40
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
wIwwwwwwwwwwpPPPPPPPPPpwwwwwnnwww
── legend ──
.  default
w  fg=primary bg=surface -- an entry on the well
n  fg=secondary bg=surface -- a count on the well
P  fg=contrast bg=accent bold -- the active entry, solid(accent)
p  fg=accent -- the active entry's caps
I  fg=accent bg=surface -- an icon on the well
```

### underlined

The `underlined` style with icons and a menu, the `Deploys` menu open. At 40 columns `Issues` and `Settings` go into `More 2 ˅`.

```wireframe 80x8 id=underlined-80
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
2. r2-r7 c12-c55  Menu -- the group opens as a menu under its entry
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
.i.DDDDDDDD..AAAAAAA.D..DDDDD..W.DDDDDDDD..i.DDDDDDDD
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
A  fg=primary bold -- the active entry's label
D  fg=secondary -- an entry's label, count and chevron
U  fg=accent -- the active entry's underline
B  fg=accent bg=selection.fill -- the selection bar on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
J  fg=accent bg=selection.fill -- an icon or check on the current row
```

```wireframe 40x8 id=underlined-40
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
1. r0 c30-c38  More -- `Issues` and `Settings` do not fit, so `More 2 ˅` ends the strip and holds them
2. r0 c12-c22  Group -- `Deploys` holds the active sub-item: bold, `━` under it
3. r2-r7 c0-c39  Menu -- the group opens as a menu under its entry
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
.i.DDDDDDDD..AAAAAAA.D..DDDDD..DDDDDD.D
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
A  fg=primary bold -- the active entry's label
D  fg=secondary -- an entry's label, count and chevron
U  fg=accent -- the active entry's underline
B  fg=accent bg=selection.fill -- the selection bar on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
J  fg=accent bg=selection.fill -- an icon or check on the current row
```

#### 40 columns, ASCII

The underline is `=` on a `-` hairline.

```wireframe 40x8 id=underlined-ascii-40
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
1. r1 c12-c22  Underline -- `=` under the active entry, on a `-` hairline
2. r3-r3 c1-c1  Current row -- `>` in the bar's cell
3. r2-r7 c0-c39  Menu -- the same menu as the `filled` ASCII drawing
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
.i.DDDDDDDD..AAAAAAA.D..DDDDD..DDDDDD.D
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
A  fg=primary bold -- the active entry's label
D  fg=secondary -- an entry's label, count and chevron
U  fg=accent -- the active entry's underline
B  fg=accent bg=selection.fill -- the selection bar on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
```

### preview

The `filled` style with `Usage` active, and the `underlined` style with `Production` active, one row apart.

```wireframe 80x4 id=preview-80
 ◉ Overview  Deploys ˅ ▐Usage new▌ Issues 3

 ◉ Overview  Deploys ˅  Usage new  ⚠ Issues 3
────────────━━━━━━━━━━━─────────────────────────────────────────────────────────
```

```text
Callouts (80x4, 0-based):
1. r0  Filled -- `Usage` active
2. r2-r3  Underlined -- `Production` active, so `Deploys` is underlined
```

```text
── chars ──
 ◉ Overview  Deploys ˅ ▐Usage new▌ Issues 3

 ◉ Overview  Deploys ˅  Usage new  ⚠ Issues 3
────────────━━━━━━━━━━━─────────────────────────────────────────────────────────
── style ──
wIwwwwwwwwwwwwwwwwwwwwwpPPPPPPPPPpwwwwwwwnnw

.i.DDDDDDDD..AAAAAAA.D..DDDDDDDDD..W.DDDDDDDD
LLLLLLLLLLLLUUUUUUUUUUULLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
i  fg=accent -- an icon, in its default role
w  fg=primary bg=surface -- an entry on the well
W  fg=warning -- the warning icon
n  fg=secondary bg=surface -- a count on the well
P  fg=contrast bg=accent bold -- the active entry, solid(accent)
p  fg=accent -- the active entry's caps
I  fg=accent bg=surface -- an icon on the well
A  fg=primary bold -- the active entry's label
D  fg=secondary -- an entry's label, count and chevron
U  fg=accent -- the active entry's underline
```

```wireframe 40x4 id=preview-40
 ◉ Overview ▐Usage new▌ More 2 ˅

 ◉ Overview  Deploys ˅  More 2 ˅
────────────━━━━━━━━━━━─────────────────
```

```text
Callouts (40x4, 0-based):
1. r0  Filled -- `Usage` active
2. r2-r3  Underlined -- `Production` active, so `Deploys` is underlined
```

```text
── chars ──
 ◉ Overview ▐Usage new▌ More 2 ˅

 ◉ Overview  Deploys ˅  More 2 ˅
────────────━━━━━━━━━━━─────────────────
── style ──
wIwwwwwwwwwwpPPPPPPPPPpwwwwwnnwww

.i.DDDDDDDD..AAAAAAA.D..DDDDDD.D
LLLLLLLLLLLLUUUUUUUUUUULLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
i  fg=accent -- an icon, in its default role
w  fg=primary bg=surface -- an entry on the well
n  fg=secondary bg=surface -- a count on the well
P  fg=contrast bg=accent bold -- the active entry, solid(accent)
p  fg=accent -- the active entry's caps
I  fg=accent bg=surface -- an icon on the well
A  fg=primary bold -- the active entry's label
D  fg=secondary -- an entry's label, count and chevron
U  fg=accent -- the active entry's underline
```

## Key table

The bar declares its keys only while it can change the selection: it has a binding that is not constant, or `onSelect`. Without either, its keys go on to the program and the key legend does not list them; opening a menu needs neither. The legend lists the brackets as `[/] view`, the digits as one entry `section`, and `0` as `menu`, which a legend too narrow for every key keeps longer than a menubar's F10 and drops before the keys that switch views and quit. While a menu is open it takes every key, listing ↑↓ `move`, Esc `close` and Enter `choose`.

| Key                                  | Precondition                                         | Effect                                                             | Consumed |
| ------------------------------------ | ---------------------------------------------------- | ------------------------------------------------------------------ | -------- |
| `]`                                  | `brackets`, no menu open                             | selects the next place; from the last, the first                   | yes      |
| `[`                                  | `brackets`, no menu open                             | selects the previous place; from the first, the last               | yes      |
| an entry's digit                     | `digits`, no menu open, the entry not active         | selects the entry, one with a menu too                             | yes      |
| an entry's digit                     | `digits`, no menu open, the entry active with a menu | opens its menu; selects nothing                                    | yes      |
| an entry's digit                     | `digits`, no menu open, the entry active, no menu    | none                                                               | yes      |
| `0`                                  | `digits`, no menu open, entries that do not show     | opens `More`'s menu; selects nothing                               | yes      |
| ↓                                    | a menu open                                          | moves the menu's cursor to the next row, stopping at the last      | yes      |
| ↑                                    | a menu open                                          | moves the menu's cursor to the previous one, stopping at the first | yes      |
| Enter                                | a menu open                                          | selects the row under the cursor; closes the menu                  | yes      |
| Esc                                  | a menu open                                          | closes the menu; selects nothing                                   | yes      |
| the entry's digit, or `0` for `More` | `digits`, its menu open                              | closes the menu, as Esc does; not listed                           | yes      |
| any other key                        | a menu open                                          | none; the menu stays open                                          | yes      |
| Tab                                  | no menu open                                         | none; Tab moves focus, which a bar does not take                   | no       |

**Acting once.** Enter chooses a row of a menu once: its repeats do nothing more. A held Enter can still act twice: see [Held keys and double clicks](../guide.md#held-keys-and-double-clicks).

## Mouse table

The rows from Menu row on are the [MenuBar menu](menubar.md#mouse-table)'s rows; the entry, or `More`, stands for the menu's title.

| Event | Region       | Precondition       | Effect                                                  | Consumed |
| ----- | ------------ | ------------------ | ------------------------------------------------------- | -------- |
| click | Entry        | no menu of its own | selects it, the active one included                     | yes      |
| click | Entry        | with a menu        | opens its menu, or closes it when open; selects nothing | yes      |
| click | More         | always             | opens its menu, or closes it when open; selects nothing | yes      |
| click | Hairline     | always             | none                                                    | no       |
| move  | Entry        | always             | the `hover` fill under the pointer, the label `primary` | no       |
| move  | Menu row     | enabled            | moves the menu's cursor to the row; selects nothing     | yes      |
| click | Menu row     | enabled            | selects the row; closes the menu                        | yes      |
| click | Disabled row | always             | none; the menu stays open                               | yes      |
| click | Outside      | a menu open        | closes the menu; the click goes no further              | yes      |

The `hover` fill shows under any entry and `More`, with a menu open or closed, and under the active entry when it is `underlined`; the active `filled` entry keeps its own fill.

## Colour

| Part                       | Role                                     |
| -------------------------- | ---------------------------------------- |
| active entry, `underlined` | `primary`, bold; `━` in `accent`         |
| active entry, `filled`     | `solid(accent)`; caps in `accent`        |
| other entry, `underlined`  | `secondary`; `primary` under the pointer |
| other entry, `filled`      | `primary` on `surface`                   |
| count, chevron, detail     | `secondary`; on the solid, `contrast`    |
| hairline, menu ring        | `border`                                 |
| icon                       | its default role; `warn` in `warning`    |
| active menu row            | `▌` in `accent`; `selection.fill`        |

## Degradation

- `NO_COLOR`: the active `filled` entry keeps its caps and turns reverse; the active `underlined` entry keeps its bold label and its `━` against the `─` hairline.
- ASCII: caps are `[` `]`, chevrons `v` and `^`, `More`'s too, the underline `=` on a `-` hairline, the current row's bar `>`, and a cut label ends in `~`.

## Open questions

- **Active mark.** `solid(accent)` between caps when `filled` and a `━` when `underlined`. The alternatives are a neutral raised pill, which keeps `accent` for the one primary action of a screen, and a one-row chip in place of the underline, which takes no second row.
- **More.** A bar too narrow for its entries ends in `More N ˅`. The alternatives are a row that slides along with the active entry between chevrons, which moves every label as the selection moves and never says what it hides; dropping entries without a mark; wrapping onto more rows, which moves the page with the width; and a scrolling row.
- **An entry with a menu in More.** It is chosen whole and opens its own menu once it shows in the row. The alternative nests its rows in the `More` menu, a second level of menu for a bar that is already short of room.
- **Digits of held entries.** A digit counts the entries in order, so an entry `More` holds keeps its digit. The alternative gives digits only to the entries drawn, so a digit's entry changes with the width.
- **Wrapping keys.** `]` on the last place goes to the first. The alternative stops at the ends, as a list's ↓ does.
- **Two bars with the same keys.** The first takes them. The alternative shares them by focus, which a bar does not have.
