---
kind: view
status: implemented
wire: menubar
swift: MenuBar
page: Lists
group: lists
milestone: 2
cells: drawn
described: true
props:
- active
- icon
- menus
- open
- variant
---

# MenuBar

Titles set side by side, each of which opens its own list of actions.

TSP reference: `elements/lists.md#menubar`.

## Anatomy

Each title is its label with one blank cell on each side, so titles sit two cells apart. An open menu hangs under its title, its left edge on the title's first cell, moved left when it would cross the right edge; it is drawn over what is below, in a rounded ring. A `strip` too narrow to show the open title keeps the menu open and hangs it under the bar.

- `pill`: one row inside a rounded ring that fits its titles exactly, with the `mark` glyph in `accent` in front of them. The open title is `accent` on `faint(accent)` between [caps](../tokens.md#caps). A pill too narrow for its titles drops whole titles from the end, never the open one.
- `strip` (the default): the titles, then a hairline across the full width. The open title is `primary` bold on `surface`, its padding drawn as caps.

Both are styles, set with `menuBarStyle(_:)` on a bar or on anything that holds one; `.automatic` draws `strip`.

A strip pinned to the top or bottom edge of the window is a placement, not a style: the bar takes its edge from its place in the layout. Docked at the bottom, its hairline sits above the titles and its menus open upward, their last row just above the hairline. An open menu is a [layer](overlay.md) over the page and takes no room in the layout, so the bar lies in a `VStack` above or below the content.

A menu row is the bar's cell and a blank cell, the mark column and a blank cell, the label, and the row's keys at the right edge, two cells clear of the label, as a row of a [Menu](menu.md). A menu is at most as wide as the window; there a label is cut with `…` and the keys stay whole. The mark column is there when any row has an icon that shows or a mark. It shows the icon, and in a row that is `checked` the check in place of it: `✔`, or `◉` in a radio group, whose other rows show neither. It stays blank in a row with no icon and in one whose icon does not show, having no glyph or one wider than a cell such as `image`'s `[img]`, so the labels of a menu line up, and ASCII draws no icons, since an icon's name would not fit it. Separators run the ring's width as `├─┤`; a header is `secondary`. The current row is the [current row](../tokens.md#selection) of every kind: `▌` in `accent` and `selection.fill` to the ring. A disabled row is `disabled` and the cursor skips it; a danger row is `destructive`. A `✔` or a `◉` shows a row's `checked` value, not the cursor. A row's keys are shown, and the program binds them while no menu is open ([key rules](../tokens.md#keys)); while one is open, a key shown on one of its enabled rows chooses that row, and the keys of a disabled row or of a row in another menu do nothing. A capital letter written without Shift reads as Shift held, so it draws `⇧r` (`shift-r` in ASCII) and the capital `R` is the key bound, by the program while no menu is open and by the menubar while that row's menu is open; `r` draws and binds the lower case one. One-letter keys draw lower case.

The menubar is no focus stop: Tab does not reach it. It declares F10. An open menu is a layer that holds focus and takes the keys below, and closing it gives both back. The program's `open` opens a menu: the kind sends `toggle` with a title's id and draws the menu once the program sets `open`. A person can always close it, with Esc, a press outside or a choice; the close holds until the program gives `open` another value, whatever the program does with `toggle`. The same rule holds for the [TabBar](tab-bar.md) and the [Breadcrumb](breadcrumb.md). The reference describes no event for moving among a menu's rows, so the kind keeps a cursor of its own: it starts on the row `active` names, or on the first enabled row, and the kind never writes `active`. Enter or a click on a row sends `action` with the row's id, then `toggle` to close the menu.

## States

The catalogue's states at 80 and 40 columns. Every strip fits at 40 columns, so the 40-column drawings differ only in the hairline.

### strip

A strip with the View menu open and the cursor on `Zoom out`; Sidebar and Footer are checked. The keys `⌘+`, `⌘-` and `⌘0` are the catalogue's own sample data; a terminal delivers `⌘` only under the kitty keyboard protocol.

```wireframe 80x10 id=strip-80
 File  Edit ▐View▌ Go  Help
────────────────────────────────────────────────────────────────────────────────
            ╭───────────────────╮
            │    Zoom in     ⌘+ │
            │▌   Zoom out    ⌘- │
            │    Reset zoom  ⌘0 │
            ├───────────────────┤
            │  ✔ Sidebar        │
            │  ✔ Footer         │
            ╰───────────────────╯
```

```text
Callouts (80x10, 0-based):
1. r1 c0-c79  Hairline -- the strip's rule, in `border`
2. r0 c12-c17  Title -- `View` open: `primary` bold on `surface` between `▐` `▌` caps
3. r2-r9 c12-c32  Menu -- a rounded ring over what is below; keys at the right in `secondary`, which choose the row while the menu is closed too, checks `✔` in `accent` from the rows' `checked`
4. r4 c13-c31  Current row -- `Zoom out`: the kind's own cursor, `▌` in `accent` and `selection.fill` to the ring
```

```text
── chars ──
 File  Edit ▐View▌ Go  Help
────────────────────────────────────────────────────────────────────────────────
            ╭───────────────────╮
            │    Zoom in     ⌘+ │
            │▌   Zoom out    ⌘- │
            │    Reset zoom  ⌘0 │
            ├───────────────────┤
            │  ✔ Sidebar        │
            │  ✔ Footer         │
            ╰───────────────────╯
── style ──
............COOOOC
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
............LLLLLLLLLLLLLLLLLLLLL
............L................dd.L
............LBSSSSSSSSSSSSSSSTTSL
............L................dd.L
............LLLLLLLLLLLLLLLLLLLLL
............L..k................L
............L..k................L
............LLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
B  fg=accent bg=selection.fill -- the selection bar on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
d  fg=secondary -- keys, details and headers
k  fg=accent -- a check mark
O  fg=primary bg=surface bold -- the open title of a strip
C  fg=surface -- its caps
```

```wireframe 40x10 id=strip-40
 File  Edit ▐View▌ Go  Help
────────────────────────────────────────
            ╭───────────────────╮
            │    Zoom in     ⌘+ │
            │▌   Zoom out    ⌘- │
            │    Reset zoom  ⌘0 │
            ├───────────────────┤
            │  ✔ Sidebar        │
            │  ✔ Footer         │
            ╰───────────────────╯
```

```text
Callouts (40x10, 0-based):
1. r1 c0-c39  Hairline -- the strip's rule, in `border`
2. r0 c12-c17  Title -- `View` open: `primary` bold on `surface` between `▐` `▌` caps
3. r2-r9 c12-c32  Menu -- a rounded ring over what is below; keys at the right in `secondary`, which choose the row while the menu is closed too, checks `✔` in `accent` from the rows' `checked`
4. r4 c13-c31  Current row -- `Zoom out`: the kind's own cursor, `▌` in `accent` and `selection.fill` to the ring
```

```text
── chars ──
 File  Edit ▐View▌ Go  Help
────────────────────────────────────────
            ╭───────────────────╮
            │    Zoom in     ⌘+ │
            │▌   Zoom out    ⌘- │
            │    Reset zoom  ⌘0 │
            ├───────────────────┤
            │  ✔ Sidebar        │
            │  ✔ Footer         │
            ╰───────────────────╯
── style ──
............COOOOC
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
............LLLLLLLLLLLLLLLLLLLLL
............L................dd.L
............LBSSSSSSSSSSSSSSSTTSL
............L................dd.L
............LLLLLLLLLLLLLLLLLLLLL
............L..k................L
............L..k................L
............LLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
B  fg=accent bg=selection.fill -- the selection bar on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
d  fg=secondary -- keys, details and headers
k  fg=accent -- a check mark
O  fg=primary bg=surface bold -- the open title of a strip
C  fg=surface -- its caps
```

#### 40 columns, ASCII

Rings, caps, the bar and the checks take their ASCII forms; a chord spells as KeyCaps' ASCII words joined by a hyphen, `cmd-+`, so the menu is three cells wider.

```wireframe 40x10 id=strip-ascii-40
 File  Edit [View] Go  Help
----------------------------------------
            +----------------------+
            |    Zoom in     cmd-+ |
            |>   Zoom out    cmd-- |
            |    Reset zoom  cmd-0 |
            +----------------------+
            |  x Sidebar           |
            |  x Footer            |
            +----------------------+
```

```text
Callouts (40x10, 0-based):
1. r0 c12-c17  Title -- `View` open between `[` `]`
2. r4 c13-c13  Current row -- `>` marks the current row in the bar's cell; the fill is reverse video, from the next cell
3. r2-r9 c12-c34  Menu -- rings in `+`, `-` and `|`; checks `x`; chords spelled `cmd-+`
```

```text
── chars ──
 File  Edit [View] Go  Help
----------------------------------------
            +----------------------+
            |    Zoom in     cmd-+ |
            |>   Zoom out    cmd-- |
            |    Reset zoom  cmd-0 |
            +----------------------+
            |  x Sidebar           |
            |  x Footer            |
            +----------------------+
── style ──
............COOOOC
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
............LLLLLLLLLLLLLLLLLLLLLLLL
............L................ddddd.L
............LBSSSSSSSSSSSSSSSTTTTTSL
............L................ddddd.L
............LLLLLLLLLLLLLLLLLLLLLLLL
............L..k...................L
............L..k...................L
............LLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
B  fg=accent bg=selection.fill -- the selection bar on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
d  fg=secondary -- keys, details and headers
k  fg=accent -- a check mark
O  fg=primary bg=surface bold -- the open title of a strip
C  fg=surface -- its caps
```

### strip-step-1

After Left: the kind sends `toggle` for File, the program opens it, and the cursor starts on `Open…`, the row the catalogue's `active` names.

```wireframe 80x8 id=strip-step-1-80
▐File▌ Edit  View  Go  Help
────────────────────────────────────────────────────────────────────────────────
╭───────────────────╮
│  New terminal  ⌘n │
│▌ Open…         ⌘o │
├───────────────────┤
│  Close         ⌘w │
╰───────────────────╯
```

```text
Callouts (80x8, 0-based):
1. r1 c0-c79  Hairline -- the strip's rule, in `border`
2. r0 c0-c5  Title -- `File` open: `primary` bold on `surface` between `▐` `▌` caps
3. r2-r7 c0-c20  Menu -- a rounded ring over what is below; keys at the right in `secondary`, which choose the row while the menu is closed too
4. r4 c1-c19  Current row -- `Open…`: the kind's own cursor, `▌` in `accent` and `selection.fill` to the ring
```

```text
── chars ──
▐File▌ Edit  View  Go  Help
────────────────────────────────────────────────────────────────────────────────
╭───────────────────╮
│  New terminal  ⌘n │
│▌ Open…         ⌘o │
├───────────────────┤
│  Close         ⌘w │
╰───────────────────╯
── style ──
COOOOC
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
LLLLLLLLLLLLLLLLLLLLL
L................dd.L
LBSSSSSSSSSSSSSSSTTSL
LLLLLLLLLLLLLLLLLLLLL
L................dd.L
LLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
B  fg=accent bg=selection.fill -- the selection bar on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
d  fg=secondary -- keys, details and headers
O  fg=primary bg=surface bold -- the open title of a strip
C  fg=surface -- its caps
```

```wireframe 40x8 id=strip-step-1-40
▐File▌ Edit  View  Go  Help
────────────────────────────────────────
╭───────────────────╮
│  New terminal  ⌘n │
│▌ Open…         ⌘o │
├───────────────────┤
│  Close         ⌘w │
╰───────────────────╯
```

```text
Callouts (40x8, 0-based):
1. r1 c0-c39  Hairline -- the strip's rule, in `border`
2. r0 c0-c5  Title -- `File` open: `primary` bold on `surface` between `▐` `▌` caps
3. r2-r7 c0-c20  Menu -- a rounded ring over what is below; keys at the right in `secondary`, which choose the row while the menu is closed too
4. r4 c1-c19  Current row -- `Open…`: the kind's own cursor, `▌` in `accent` and `selection.fill` to the ring
```

```text
── chars ──
▐File▌ Edit  View  Go  Help
────────────────────────────────────────
╭───────────────────╮
│  New terminal  ⌘n │
│▌ Open…         ⌘o │
├───────────────────┤
│  Close         ⌘w │
╰───────────────────╯
── style ──
COOOOC
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
LLLLLLLLLLLLLLLLLLLLL
L................dd.L
LBSSSSSSSSSSSSSSSTTSL
LLLLLLLLLLLLLLLLLLLLL
L................dd.L
LLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
B  fg=accent bg=selection.fill -- the selection bar on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
d  fg=secondary -- keys, details and headers
O  fg=primary bg=surface bold -- the open title of a strip
C  fg=surface -- its caps
```

### pill

A pill led by the `ϟ` mark, every menu closed. It is 39 cells wide, so it fits at 40 columns.

```wireframe 80x3 id=pill-80
╭─────────────────────────────────────╮
│ ϟ Deploys  Services  Logs  Settings │
╰─────────────────────────────────────╯
```

```text
Callouts (80x3, 0-based):
1. r0-r2 c0-c38  Pill -- a rounded ring fitted to its titles, opening with the `bolt` mark `ϟ` in `accent`
```

```text
── chars ──
╭─────────────────────────────────────╮
│ ϟ Deploys  Services  Logs  Settings │
╰─────────────────────────────────────╯
── style ──
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.m...................................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
m  fg=accent -- the app's mark
```

```wireframe 40x3 id=pill-40
╭─────────────────────────────────────╮
│ ϟ Deploys  Services  Logs  Settings │
╰─────────────────────────────────────╯
```

```text
Callouts (40x3, 0-based):
1. r0-r2 c0-c38  Pill -- a rounded ring fitted to its titles, opening with the `bolt` mark `ϟ` in `accent`
```

```text
── chars ──
╭─────────────────────────────────────╮
│ ϟ Deploys  Services  Logs  Settings │
╰─────────────────────────────────────╯
── style ──
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.m...................................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
m  fg=accent -- the app's mark
```

### pill-step-1

After a click on Services: its menu is open and the cursor is on `Degraded`.

```wireframe 80x10 id=pill-step-1-80
╭─────────────────────────────────────╮
│ ϟ Deploys ▐Services▌ Logs  Settings │
╰─────────────────────────────────────╯
            ╭─────────────────────╮
            │  ≡ Every service    │
            │▌ ⚠ Degraded         │
            │  ↺ Paused           │
            ├─────────────────────┤
            │    New host…      n │
            ╰─────────────────────╯
```

```text
Callouts (80x10, 0-based):
1. r0-r2 c0-c38  Pill -- a rounded ring fitted to its titles, opening with the `bolt` mark `ϟ` in `accent`
2. r1 c12-c21  Title -- `Services` open: `accent` on `faint(accent)` between its caps
3. r3-r9 c12-c34  Menu -- a rounded ring over what is below; keys at the right in `secondary`, which choose the row while the menu is closed too; `warn` in `warning`
4. r5 c13-c33  Current row -- `Degraded`: the kind's own cursor, `▌` in `accent` and `selection.fill` to the ring
```

```text
── chars ──
╭─────────────────────────────────────╮
│ ϟ Deploys ▐Services▌ Logs  Settings │
╰─────────────────────────────────────╯
            ╭─────────────────────╮
            │  ≡ Every service    │
            │▌ ⚠ Degraded         │
            │  ↺ Paused           │
            ├─────────────────────┤
            │    New host…      n │
            ╰─────────────────────╯
── style ──
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.m.........qQQQQQQQQq................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
............LLLLLLLLLLLLLLLLLLLLLLL
............L..i..................L
............LBSJSSSSSSSSSSSSSSSSSSL
............L..i..................L
............LLLLLLLLLLLLLLLLLLLLLLL
............L...................d.L
............LLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
B  fg=accent bg=selection.fill -- the selection bar on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
J  fg=accent bg=selection.fill -- an icon or check on the current row
d  fg=secondary -- keys, details and headers
i  fg=accent -- an icon, in its default role
Q  fg=accent bg=faint(accent) bold -- the open title of a pill
q  fg=faint(accent) -- its caps
m  fg=accent -- the app's mark
```

```wireframe 40x10 id=pill-step-1-40
╭─────────────────────────────────────╮
│ ϟ Deploys ▐Services▌ Logs  Settings │
╰─────────────────────────────────────╯
            ╭─────────────────────╮
            │  ≡ Every service    │
            │▌ ⚠ Degraded         │
            │  ↺ Paused           │
            ├─────────────────────┤
            │    New host…      n │
            ╰─────────────────────╯
```

```text
Callouts (40x10, 0-based):
1. r0-r2 c0-c38  Pill -- a rounded ring fitted to its titles, opening with the `bolt` mark `ϟ` in `accent`
2. r1 c12-c21  Title -- `Services` open: `accent` on `faint(accent)` between its caps
3. r3-r9 c12-c34  Menu -- a rounded ring over what is below; keys at the right in `secondary`, which choose the row while the menu is closed too; `warn` in `warning`
4. r5 c13-c33  Current row -- `Degraded`: the kind's own cursor, `▌` in `accent` and `selection.fill` to the ring
```

```text
── chars ──
╭─────────────────────────────────────╮
│ ϟ Deploys ▐Services▌ Logs  Settings │
╰─────────────────────────────────────╯
            ╭─────────────────────╮
            │  ≡ Every service    │
            │▌ ⚠ Degraded         │
            │  ↺ Paused           │
            ├─────────────────────┤
            │    New host…      n │
            ╰─────────────────────╯
── style ──
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.m.........qQQQQQQQQq................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
............LLLLLLLLLLLLLLLLLLLLLLL
............L..i..................L
............LBSJSSSSSSSSSSSSSSSSSSL
............L..i..................L
............LLLLLLLLLLLLLLLLLLLLLLL
............L...................d.L
............LLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
B  fg=accent bg=selection.fill -- the selection bar on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
J  fg=accent bg=selection.fill -- an icon or check on the current row
d  fg=secondary -- keys, details and headers
i  fg=accent -- an icon, in its default role
Q  fg=accent bg=faint(accent) bold -- the open title of a pill
q  fg=faint(accent) -- its caps
m  fg=accent -- the app's mark
```

### dock

A dock at the bottom of the window with the File menu open: the menu opens upward over the content, its last row above the hairline. The catalogue's dock state sets `.docked()`, which places the bar at the bottom edge as its row in a window would.

```wireframe 80x8 id=dock-80
╭───────────────────╮
│  New terminal  ⌘n │
│▌ Open…         ⌘o │
├───────────────────┤
│  Close         ⌘w │
╰───────────────────╯
────────────────────────────────────────────────────────────────────────────────
▐File▌ Help
```

```text
Callouts (80x8, 0-based):
1. r6 c0-c79  Hairline -- the strip's rule, in `border`
2. r7 c0-c5  Title -- `File` open, on the bottom row
3. r0-r5 c0-c20  Menu -- a rounded ring over what is below; keys at the right in `secondary`, which choose the row while the menu is closed too; docked at the bottom, it opens upward, its last row on the hairline's row above
4. r2 c1-c19  Current row -- `Open…`: the kind's own cursor, `▌` in `accent` and `selection.fill` to the ring
```

```text
── chars ──
╭───────────────────╮
│  New terminal  ⌘n │
│▌ Open…         ⌘o │
├───────────────────┤
│  Close         ⌘w │
╰───────────────────╯
────────────────────────────────────────────────────────────────────────────────
▐File▌ Help
── style ──
LLLLLLLLLLLLLLLLLLLLL
L................dd.L
LBSSSSSSSSSSSSSSSTTSL
LLLLLLLLLLLLLLLLLLLLL
L................dd.L
LLLLLLLLLLLLLLLLLLLLL
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
COOOOC
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
B  fg=accent bg=selection.fill -- the selection bar on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
d  fg=secondary -- keys, details and headers
O  fg=primary bg=surface bold -- the open title of a strip
C  fg=surface -- its caps
```

```wireframe 40x8 id=dock-40
╭───────────────────╮
│  New terminal  ⌘n │
│▌ Open…         ⌘o │
├───────────────────┤
│  Close         ⌘w │
╰───────────────────╯
────────────────────────────────────────
▐File▌ Help
```

```text
Callouts (40x8, 0-based):
1. r6 c0-c39  Hairline -- the strip's rule, in `border`
2. r7 c0-c5  Title -- `File` open, on the bottom row
3. r0-r5 c0-c20  Menu -- a rounded ring over what is below; keys at the right in `secondary`, which choose the row while the menu is closed too; docked at the bottom, it opens upward, its last row on the hairline's row above
4. r2 c1-c19  Current row -- `Open…`: the kind's own cursor, `▌` in `accent` and `selection.fill` to the ring
```

```text
── chars ──
╭───────────────────╮
│  New terminal  ⌘n │
│▌ Open…         ⌘o │
├───────────────────┤
│  Close         ⌘w │
╰───────────────────╯
────────────────────────────────────────
▐File▌ Help
── style ──
LLLLLLLLLLLLLLLLLLLLL
L................dd.L
LBSSSSSSSSSSSSSSSTTSL
LLLLLLLLLLLLLLLLLLLLL
L................dd.L
LLLLLLLLLLLLLLLLLLLLL
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
COOOOC
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
B  fg=accent bg=selection.fill -- the selection bar on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
d  fg=secondary -- keys, details and headers
O  fg=primary bg=surface bold -- the open title of a strip
C  fg=surface -- its caps
```

### preview

A strip and a pill, every menu closed, one row apart.

```wireframe 80x6 id=preview-80
 File  View  Help
────────────────────────────────────────────────────────────────────────────────

╭────────────────────╮
│ ϟ File  View  Help │
╰────────────────────╯
```

```text
Callouts (80x6, 0-based):
1. r0-r1  Strip -- File, View and Help, closed
2. r3-r5  Pill -- the same menus in a pill, led by `ϟ`
```

```text
── chars ──
 File  View  Help
────────────────────────────────────────────────────────────────────────────────

╭────────────────────╮
│ ϟ File  View  Help │
╰────────────────────╯
── style ──

LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL

LLLLLLLLLLLLLLLLLLLLLL
L.m..................L
LLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
m  fg=accent -- the app's mark
```

```wireframe 40x6 id=preview-40
 File  View  Help
────────────────────────────────────────

╭────────────────────╮
│ ϟ File  View  Help │
╰────────────────────╯
```

```text
Callouts (40x6, 0-based):
1. r0-r1  Strip -- File, View and Help, closed
2. r3-r5  Pill -- the same menus in a pill, led by `ϟ`
```

```text
── chars ──
 File  View  Help
────────────────────────────────────────

╭────────────────────╮
│ ϟ File  View  Help │
╰────────────────────╯
── style ──

LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL

LLLLLLLLLLLLLLLLLLLLLL
L.m..................L
LLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
m  fg=accent -- the app's mark
```

## Key table

The menubar declares F10, listed by the key legend as `menus`, and the keys below only while a menu is open. A key not in the table that a row of the open menu shows is declared too, but the legend leaves it out, since the row draws it.

| Key           | Precondition                                   | Effect                                                                        | Consumed |
| ------------- | ---------------------------------------------- | ----------------------------------------------------------------------------- | -------- |
| F10           | declared: no menu open                         | sends `toggle` with the first title's id                                      | yes      |
| →             | a menu open                                    | sends `toggle` with the next title's id, from the last the first              | yes      |
| ←             | a menu open                                    | sends `toggle` with the previous title's id, from the first the last          | yes      |
| ↓             | a menu open                                    | moves the kind's own cursor to the next enabled row, no event                 | yes      |
| ↑             | a menu open                                    | moves the kind's own cursor to the previous enabled row, no event             | yes      |
| Home, End     | a menu open                                    | moves the kind's own cursor to the first or last enabled row, no event        | yes      |
| Enter, Space  | a menu open, the cursor on an enabled row      | sends `action` with the row's id, then `toggle` with the title's id to close  | yes      |
| Esc           | a menu open                                    | closes the menu and sends `toggle` with the open title's id                   | yes      |
| a row's keys  | no menu open                                   | choose the row, without opening its menu; not after a view with focus took it | yes      |
| a row's keys  | a menu open, the row of the open menu, enabled | sends `action` with the row's id, then `toggle` to close, as Enter on it does | yes      |
| a row's keys  | a menu open, any other row                     | none; the menu stays open                                                     | yes      |
| any other key | a menu open                                    | none; the menu stays open                                                     | yes      |

**Acting once.** Enter, Space and a row's key choose once: their repeats do nothing more, whether in a menu or in what is under it once it closed. A held Enter can still act twice: see [Held keys and double clicks](../guide.md#held-keys-and-double-clicks).

## Mouse table

The rows for an open menu, from Menu row on, hold for every kind that draws this menu: [TabBar](tab-bar.md) and [Breadcrumb](breadcrumb.md) use the same rows. A press outside closes the menu, as the reference has it; the reference does not say whether that press goes further, and here it is consumed, so a click that closes a menu never also acts on what is under it.

| Event | Region       | Precondition | Effect                                                     | Consumed |
| ----- | ------------ | ------------ | ---------------------------------------------------------- | -------- |
| click | Title        | always       | sends `toggle` with the title's id                         | yes      |
| move  | Title        | no menu open | the `hover` fill under the pointer                         | no       |
| move  | Title        | a menu open  | sends `toggle` with that title's id                        | yes      |
| move  | Menu row     | enabled      | moves the kind's own cursor to the row, no event           | yes      |
| click | Menu row     | enabled      | sends `action` with the row's id, then `toggle` to close   | yes      |
| click | Disabled row | always       | none; the menu stays open                                  | yes      |
| click | Outside      | a menu open  | closes the menu: sends `toggle`; the click goes no further | yes      |

## Colour

| Part                 | Role                                                 |
| -------------------- | ---------------------------------------------------- |
| current row          | `▌` in `accent`; `selection.fill` to the ring        |
| check, radio mark    | `accent`                                             |
| disabled row         | `disabled`                                           |
| danger row           | `destructive`                                        |
| hairline, ring, rule | `border`                                             |
| hovered title        | `primary` on `hover`                                 |
| icon                 | its default role; `warn` in `warning`                |
| keys, header         | `secondary`                                          |
| mark                 | `accent`                                             |
| open title, pill     | `accent` on `faint(accent)`, caps in `faint(accent)` |
| open title, strip    | `primary` bold on `surface`, caps in `surface`       |
| title                | `primary`                                            |

## Degradation

- `NO_COLOR`: the open title keeps its caps and turns reverse; the current row keeps its `▌` and its fill turns reverse video from the next cell; disabled rows are dim.
- ASCII: rings are `+-|`, caps `[` `]`, the bar `>`, checks `x`, a radio group's mark `*`, menu rows have no icons, and a chord spells as lower-case words joined by a hyphen (`cmd-0`), as the strip's ASCII fence draws.

## Open questions

- **Menu under a docked bar.** A bottom dock opens its menus upward. The alternatives always open down, or take the edge from a prop. The catalogue's dock state sets `.docked()` until the kind learns its row in the window.
- **The menu cursor.** The kind keeps its own cursor, starting on `active`, since the reference sends no event for it. The alternative leaves `active` to the program, which would need an event for every move.
- **Keys beyond the reference.** The reference's menubar is driven by the pointer and by the program's keys; in a terminal the kind takes F10, the arrows, Enter and Esc so a menu is reachable by keyboard.
- **Current row look.** `▌` and `selection.fill`, one look with List. The alternative is the `❯` cursor and a bold label, the look of a Picker menu.
- **Opening on hover.** With a menu open, moving the pointer to another title opens it, as desktop menu bars do. The alternative opens menus only on a click.
- **Strip open title.** `primary` bold on `surface`. The alternative uses the pill's `faint(accent)`, one look for both styles.
- **The F10 key.** The bar declares F10, which some terminals take for themselves. The alternative leaves the opening key to the program.
