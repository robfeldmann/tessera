---
kind: view
status: wireframed
wire: menubar
swift: Menubar
page: Lists
group: lists
milestone: 2
cells: fallback
described: true
props:
- active
- icon
- menus
- open
- variant
---

# Menubar

A row of menu titles, each opening a menu of actions.

TSP reference: `elements/lists.md#menubar`.

## Anatomy

Each title is its label with one blank cell on each side, so titles sit two cells apart. An open menu hangs under its title, its left edge on the title's first cell, moved left when it would cross the right edge; it is drawn over what is below, in a rounded ring.

- `dock`: the strip pinned to an edge of the window by the program's layout. The catalogue draws it as a strip; docked at the bottom, its menus open upward.
- `pill`: one row in a rounded ring as wide as its titles, led by the `mark` glyph in `accent`. The open title is `accent` on `faint(accent)` between [caps](../tokens.md#caps). A pill too narrow for its titles drops whole titles from the end, never the open one.
- `strip` (the default): the titles, then a hairline across the full width. The open title is `primary` bold on `surface`, its padding drawn as caps.

A menu row is a cursor column, a check column when any row has a check, the icon and a blank cell, the label, and the row's keys at the right edge, two cells clear of the label. Separators run the ring's width as `├─┤`; a header is `secondary`. The active row shows the `❯` cursor and a bold `focus` label; a disabled row is `disabled` and the cursor skips it; a danger row is `destructive`. A row's keys are shown, never bound: the program binds them. One-letter keys are drawn as typed, lower case, by the [key rule](../tokens.md#keys).

The menubar does not take focus. It declares F10, which opens the first menu; while a menu is open it takes the keys below, and closing it gives them back. A click or Enter on a row sends `action` with the row's id and closes the menu; opening or closing a menu sends `toggle` with the title's id, and the program owns which menu is open.

## States

The catalogue's states at 80 and 40 columns. Every strip fits at 40 columns, so the 40-column drawings differ only in the hairline.

### strip

A strip with the View menu open and `Zoom out` active; Sidebar and Footer are checked.

```wireframe 80x10 id=strip-80 waits=menu
 File  Edit ▐View▌ Go  Help
────────────────────────────────────────────────────────────────────────────────
            ╭────────────────────╮
            │     Zoom in     ⌘+ │
            │ ❯   Zoom out    ⌘- │
            │     Reset zoom  ⌘0 │
            ├────────────────────┤
            │   ✔ Sidebar        │
            │   ✔ Footer         │
            ╰────────────────────╯
```

```text
Callouts (80x10, 0-based):
1. r1 c0-c79  Hairline -- the strip's rule, in `border`
2. r0 c12-c17  Title -- `View` open: `primary` bold on `surface`, its padding drawn as `▐` `▌` caps; the other titles are `primary`
3. r2-r9 c12-c33  Menu -- the open menu hangs under its title: a rounded ring, keys at the right in `secondary`, checks `✔` in `accent`
4. r4 c14-c31  Menu row -- `Zoom out` active: the `❯` cursor and a bold label, the [cursor row](../tokens.md#focus) look
```

```text
── chars ──
 File  Edit ▐View▌ Go  Help
────────────────────────────────────────────────────────────────────────────────
            ╭────────────────────╮
            │     Zoom in     ⌘+ │
            │ ❯   Zoom out    ⌘- │
            │     Reset zoom  ⌘0 │
            ├────────────────────┤
            │   ✔ Sidebar        │
            │   ✔ Footer         │
            ╰────────────────────╯
── style ──
............COOOOC
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
............LLLLLLLLLLLLLLLLLLLLLL
............L.................dd.L
............L.c...FFFFFFFF....dd.L
............L.................dd.L
............LLLLLLLLLLLLLLLLLLLLLL
............L...k................L
............L...k................L
............LLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
c  fg=accent -- the cursor `❯` on the active row
F  fg=focus bold -- the active row's label
d  fg=secondary -- keys, details and headers
k  fg=accent -- a check mark
O  fg=primary bg=surface bold -- the open title of a strip
C  fg=surface -- its caps
```

```wireframe 40x10 id=strip-40 waits=menu
 File  Edit ▐View▌ Go  Help
────────────────────────────────────────
            ╭────────────────────╮
            │     Zoom in     ⌘+ │
            │ ❯   Zoom out    ⌘- │
            │     Reset zoom  ⌘0 │
            ├────────────────────┤
            │   ✔ Sidebar        │
            │   ✔ Footer         │
            ╰────────────────────╯
```

```text
Callouts (40x10, 0-based):
1. r1 c0-c39  Hairline -- the strip's rule, in `border`
2. r0 c12-c17  Title -- `View` open: `primary` bold on `surface`, its padding drawn as `▐` `▌` caps; the other titles are `primary`
3. r2-r9 c12-c33  Menu -- the open menu hangs under its title: a rounded ring, keys at the right in `secondary`, checks `✔` in `accent`
4. r4 c14-c31  Menu row -- `Zoom out` active: the `❯` cursor and a bold label, the [cursor row](../tokens.md#focus) look
```

```text
── chars ──
 File  Edit ▐View▌ Go  Help
────────────────────────────────────────
            ╭────────────────────╮
            │     Zoom in     ⌘+ │
            │ ❯   Zoom out    ⌘- │
            │     Reset zoom  ⌘0 │
            ├────────────────────┤
            │   ✔ Sidebar        │
            │   ✔ Footer         │
            ╰────────────────────╯
── style ──
............COOOOC
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
............LLLLLLLLLLLLLLLLLLLLLL
............L.................dd.L
............L.c...FFFFFFFF....dd.L
............L.................dd.L
............LLLLLLLLLLLLLLLLLLLLLL
............L...k................L
............L...k................L
............LLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
c  fg=accent -- the cursor `❯` on the active row
F  fg=focus bold -- the active row's label
d  fg=secondary -- keys, details and headers
k  fg=accent -- a check mark
O  fg=primary bg=surface bold -- the open title of a strip
C  fg=surface -- its caps
```

### strip-step-1

After ←: the File menu is open, and the active row keeps its place, the second row.

```wireframe 80x8 id=strip-step-1-80 waits=menu
▐File▌ Edit  View  Go  Help
────────────────────────────────────────────────────────────────────────────────
╭────────────────────╮
│   New terminal  ⌘N │
│ ❯ Open…         ⌘O │
├────────────────────┤
│   Close         ⌘W │
╰────────────────────╯
```

```text
Callouts (80x8, 0-based):
1. r1 c0-c79  Hairline -- the strip's rule, in `border`
2. r0 c0-c5  Title -- `File` open: `primary` bold on `surface`, its padding drawn as `▐` `▌` caps; the other titles are `primary`
3. r2-r7 c0-c21  Menu -- the open menu hangs under its title: a rounded ring, keys at the right in `secondary`
4. r4 c2-c19  Menu row -- `Open…` active: the `❯` cursor and a bold label, the [cursor row](../tokens.md#focus) look
```

```text
── chars ──
▐File▌ Edit  View  Go  Help
────────────────────────────────────────────────────────────────────────────────
╭────────────────────╮
│   New terminal  ⌘N │
│ ❯ Open…         ⌘O │
├────────────────────┤
│   Close         ⌘W │
╰────────────────────╯
── style ──
COOOOC
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
LLLLLLLLLLLLLLLLLLLLLL
L.................dd.L
L.c.FFFFF.........dd.L
LLLLLLLLLLLLLLLLLLLLLL
L.................dd.L
LLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
c  fg=accent -- the cursor `❯` on the active row
F  fg=focus bold -- the active row's label
d  fg=secondary -- keys, details and headers
O  fg=primary bg=surface bold -- the open title of a strip
C  fg=surface -- its caps
```

```wireframe 40x8 id=strip-step-1-40 waits=menu
▐File▌ Edit  View  Go  Help
────────────────────────────────────────
╭────────────────────╮
│   New terminal  ⌘N │
│ ❯ Open…         ⌘O │
├────────────────────┤
│   Close         ⌘W │
╰────────────────────╯
```

```text
Callouts (40x8, 0-based):
1. r1 c0-c39  Hairline -- the strip's rule, in `border`
2. r0 c0-c5  Title -- `File` open: `primary` bold on `surface`, its padding drawn as `▐` `▌` caps; the other titles are `primary`
3. r2-r7 c0-c21  Menu -- the open menu hangs under its title: a rounded ring, keys at the right in `secondary`
4. r4 c2-c19  Menu row -- `Open…` active: the `❯` cursor and a bold label, the [cursor row](../tokens.md#focus) look
```

```text
── chars ──
▐File▌ Edit  View  Go  Help
────────────────────────────────────────
╭────────────────────╮
│   New terminal  ⌘N │
│ ❯ Open…         ⌘O │
├────────────────────┤
│   Close         ⌘W │
╰────────────────────╯
── style ──
COOOOC
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
LLLLLLLLLLLLLLLLLLLLLL
L.................dd.L
L.c.FFFFF.........dd.L
LLLLLLLLLLLLLLLLLLLLLL
L.................dd.L
LLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
c  fg=accent -- the cursor `❯` on the active row
F  fg=focus bold -- the active row's label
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
1. r0-r2 c0-c38  Pill -- a rounded ring as wide as its titles, led by the `bolt` mark `ϟ` in `accent`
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
1. r0-r2 c0-c38  Pill -- a rounded ring as wide as its titles, led by the `bolt` mark `ϟ` in `accent`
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

After a click on Services: its menu is open, `Degraded` active.

```wireframe 80x10 id=pill-step-1-80 waits=menu
╭─────────────────────────────────────╮
│ ϟ Deploys ▐Services▌ Logs  Settings │
╰─────────────────────────────────────╯
            ╭──────────────────────╮
            │   ≡ Every service    │
            │ ❯ ⚠ Degraded         │
            │   ↺ Paused           │
            ├──────────────────────┤
            │   New host…        n │
            ╰──────────────────────╯
```

```text
Callouts (80x10, 0-based):
1. r0-r2 c0-c38  Pill -- a rounded ring as wide as its titles, led by the `bolt` mark `ϟ` in `accent`
2. r1 c12-c21  Title -- `Services` open: `accent` on `faint(accent)` between its caps
3. r3-r9 c12-c35  Menu -- icons in their default role; `warn` in `warning`
4. r5 c14-c33  Menu row -- `Degraded` active
```

```text
── chars ──
╭─────────────────────────────────────╮
│ ϟ Deploys ▐Services▌ Logs  Settings │
╰─────────────────────────────────────╯
            ╭──────────────────────╮
            │   ≡ Every service    │
            │ ❯ ⚠ Degraded         │
            │   ↺ Paused           │
            ├──────────────────────┤
            │   New host…        n │
            ╰──────────────────────╯
── style ──
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.m.........qQQQQQQQQq................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
............LLLLLLLLLLLLLLLLLLLLLLLL
............L...i..................L
............L.c.w.FFFFFFFF.........L
............L...i..................L
............LLLLLLLLLLLLLLLLLLLLLLLL
............L....................d.L
............LLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
c  fg=accent -- the cursor `❯` on the active row
F  fg=focus bold -- the active row's label
d  fg=secondary -- keys, details and headers
i  fg=accent -- an icon, in its default role
w  fg=warning -- the `warn` icon
Q  fg=accent bg=faint(accent) bold -- the open title of a pill
q  fg=faint(accent) -- its caps
m  fg=accent -- the app's mark
```

```wireframe 40x10 id=pill-step-1-40 waits=menu
╭─────────────────────────────────────╮
│ ϟ Deploys ▐Services▌ Logs  Settings │
╰─────────────────────────────────────╯
            ╭──────────────────────╮
            │   ≡ Every service    │
            │ ❯ ⚠ Degraded         │
            │   ↺ Paused           │
            ├──────────────────────┤
            │   New host…        n │
            ╰──────────────────────╯
```

```text
Callouts (40x10, 0-based):
1. r0-r2 c0-c38  Pill -- a rounded ring as wide as its titles, led by the `bolt` mark `ϟ` in `accent`
2. r1 c12-c21  Title -- `Services` open: `accent` on `faint(accent)` between its caps
3. r3-r9 c12-c35  Menu -- icons in their default role; `warn` in `warning`
4. r5 c14-c33  Menu row -- `Degraded` active
```

```text
── chars ──
╭─────────────────────────────────────╮
│ ϟ Deploys ▐Services▌ Logs  Settings │
╰─────────────────────────────────────╯
            ╭──────────────────────╮
            │   ≡ Every service    │
            │ ❯ ⚠ Degraded         │
            │   ↺ Paused           │
            ├──────────────────────┤
            │   New host…        n │
            ╰──────────────────────╯
── style ──
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.m.........qQQQQQQQQq................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
............LLLLLLLLLLLLLLLLLLLLLLLL
............L...i..................L
............L.c.w.FFFFFFFF.........L
............L...i..................L
............LLLLLLLLLLLLLLLLLLLLLLLL
............L....................d.L
............LLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
c  fg=accent -- the cursor `❯` on the active row
F  fg=focus bold -- the active row's label
d  fg=secondary -- keys, details and headers
i  fg=accent -- an icon, in its default role
w  fg=warning -- the `warn` icon
Q  fg=accent bg=faint(accent) bold -- the open title of a pill
q  fg=faint(accent) -- its caps
m  fg=accent -- the app's mark
```

### dock

A dock with the File menu open. Docked at the top it hangs down, as drawn; at the bottom, the menu opens upward over the content.

```wireframe 80x8 id=dock-80 waits=menu
▐File▌ Help
────────────────────────────────────────────────────────────────────────────────
╭────────────────────╮
│   New terminal  ⌘N │
│ ❯ Open…         ⌘O │
├────────────────────┤
│   Close         ⌘W │
╰────────────────────╯
```

```text
Callouts (80x8, 0-based):
1. r1 c0-c79  Hairline -- the strip's rule, in `border`
2. r0 c0-c5  Title -- `File` open: `primary` bold on `surface`, its padding drawn as `▐` `▌` caps; the other titles are `primary`
3. r2-r7 c0-c21  Menu -- the open menu hangs under its title: a rounded ring, keys at the right in `secondary`
4. r4 c2-c19  Menu row -- `Open…` active: the `❯` cursor and a bold label, the [cursor row](../tokens.md#focus) look
```

```text
── chars ──
▐File▌ Help
────────────────────────────────────────────────────────────────────────────────
╭────────────────────╮
│   New terminal  ⌘N │
│ ❯ Open…         ⌘O │
├────────────────────┤
│   Close         ⌘W │
╰────────────────────╯
── style ──
COOOOC
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
LLLLLLLLLLLLLLLLLLLLLL
L.................dd.L
L.c.FFFFF.........dd.L
LLLLLLLLLLLLLLLLLLLLLL
L.................dd.L
LLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
c  fg=accent -- the cursor `❯` on the active row
F  fg=focus bold -- the active row's label
d  fg=secondary -- keys, details and headers
O  fg=primary bg=surface bold -- the open title of a strip
C  fg=surface -- its caps
```

```wireframe 40x8 id=dock-40 waits=menu
▐File▌ Help
────────────────────────────────────────
╭────────────────────╮
│   New terminal  ⌘N │
│ ❯ Open…         ⌘O │
├────────────────────┤
│   Close         ⌘W │
╰────────────────────╯
```

```text
Callouts (40x8, 0-based):
1. r1 c0-c39  Hairline -- the strip's rule, in `border`
2. r0 c0-c5  Title -- `File` open: `primary` bold on `surface`, its padding drawn as `▐` `▌` caps; the other titles are `primary`
3. r2-r7 c0-c21  Menu -- the open menu hangs under its title: a rounded ring, keys at the right in `secondary`
4. r4 c2-c19  Menu row -- `Open…` active: the `❯` cursor and a bold label, the [cursor row](../tokens.md#focus) look
```

```text
── chars ──
▐File▌ Help
────────────────────────────────────────
╭────────────────────╮
│   New terminal  ⌘N │
│ ❯ Open…         ⌘O │
├────────────────────┤
│   Close         ⌘W │
╰────────────────────╯
── style ──
COOOOC
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
LLLLLLLLLLLLLLLLLLLLLL
L.................dd.L
L.c.FFFFF.........dd.L
LLLLLLLLLLLLLLLLLLLLLL
L.................dd.L
LLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings, hairlines and menu separators
c  fg=accent -- the cursor `❯` on the active row
F  fg=focus bold -- the active row's label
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

| Key           | Precondition                       | Effect                                                               | Consumed |
| ------------- | ---------------------------------- | -------------------------------------------------------------------- | -------- |
| F10           | declared: no menu open             | opens the first menu; sends `toggle`                                 | yes      |
| →             | a menu open                        | opens the next title's menu, from the last the first; sends `toggle` | yes      |
| ←             | a menu open                        | opens the previous title's menu; sends `toggle`                      | yes      |
| ↓             | a menu open                        | moves the active row down, skipping disabled rows and separators     | yes      |
| ↑             | a menu open                        | moves the active row up                                              | yes      |
| Enter         | a menu open, an enabled row active | sends `action` with the row's id; closes the menu                    | yes      |
| Esc           | a menu open                        | closes the menu; sends `toggle`                                      | yes      |
| a row's keys  | always                             | none; the program binds them                                         | no       |
| any other key | a menu open                        | none; the menu stays open                                            | yes      |

## Mouse table

| Event | Region       | Precondition | Effect                                                     | Consumed |
| ----- | ------------ | ------------ | ---------------------------------------------------------- | -------- |
| click | Title        | always       | opens its menu, or closes it when open; sends `toggle`     | yes      |
| move  | Title        | a menu open  | opens that title's menu instead                            | yes      |
| move  | Menu row     | enabled      | makes the row active                                       | yes      |
| click | Menu row     | enabled      | sends `action`; closes the menu                            | yes      |
| click | Disabled row | always       | none                                                       | yes      |
| click | Outside      | a menu open  | closes the menu; sends `toggle`; the click goes no further | yes      |

## Colour

| Part                 | Role                                                 |
| -------------------- | ---------------------------------------------------- |
| active row           | `❯` in `accent`; label `focus`, bold                 |
| check                | `accent`                                             |
| disabled row         | `disabled`                                           |
| danger row           | `destructive`                                        |
| hairline, ring, rule | `border`                                             |
| icon                 | its default role; `warn` in `warning`                |
| keys, header         | `secondary`                                          |
| mark                 | `accent`                                             |
| open title, pill     | `accent` on `faint(accent)`, caps in `faint(accent)` |
| open title, strip    | `primary` bold on `surface`, caps in `surface`       |
| title                | `primary`                                            |

## Degradation

- `NO_COLOR`: the open title keeps its caps and turns reverse; the active row keeps its `❯` and bold label; disabled rows are dim.
- ASCII: rings are `+-|`, caps `[` `]`, the cursor `>`, checks `x`, and keys spell their names (`cmd`, `shift`).

## Open questions

- **Menu under a docked bar.** A bottom dock opens its menus upward. The alternative always opens down and lets a bottom menu cover the bar.
- **Opening on hover.** With a menu open, moving the pointer to another title opens it, as desktop menu bars do. The alternative opens menus only on a click.
- **Strip open title.** `primary` bold on `surface`. The alternative uses the pill's `faint(accent)`, one look for both variants.
- **The F10 key.** The bar declares F10, which some terminals take for themselves. The alternative leaves the opening key to the program.
