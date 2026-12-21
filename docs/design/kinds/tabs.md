---
kind: view
status: implemented
wire: tabs
swift: Tabs
page: Lists
group: lists
milestone: 2
cells: drawn
described: true
props:
- active
- items
- variant
---

# Tabs

A strip of tabs that switches the view under it, or a segmented filter.

TSP reference: `elements/lists.md#tabs`.

## Anatomy

Each tab is its label with one blank cell on each side; the tabs abut, so labels sit two cells apart. Labels are spans: a count after a label keeps its `muted` style.

- `segmented`: one row, as wide as its segments, on the `surface` well. The selected segment is `solid(accent)` and its padding cells draw as the `▐` `▌` [caps](../tokens.md#caps), so the strip keeps its width whichever segment is selected; this is the [segmented control](../tokens.md#text-roles) rule.
- `underline` (the default): two rows. The labels, then a hairline in `border` across the full width; under the active tab, padding included, the hairline turns to `━` in `accent`. The active label is `primary` and bold, the others `secondary`.

Tabs do not take focus. Choosing a tab replaces the content under the strip, so when that content held focus, focus goes to the view that has it by default: the first on screen that `prefersDefaultFocus()` marks, or else the first that takes focus, which is the new content's own when nothing before it takes focus ([focus and key routing](../../spec/phase-4/slice-04-focus-and-key-routing.md)). An `underline` strip declares `[` and `]` while the program reads the pick with `onSelect`, and binds them itself, so the keys are its own and not the program's; so they switch tabs whatever has focus, unless the focused view or its ancestors take them first. A `segmented` strip declares none. A click or a key sends `select` with the tab's id, the active one included; the strip moves when the program sets `active`.

The strip keeps one row. When its tabs do not all fit, it ends in a `More N ˅` tab, `N` the count of the tabs it holds, `˄` while its menu is open and `v` and `^` in ASCII; on a segmented strip it is a segment on the well. The tabs that show are the longest run from the first that fits together with `More`; the active tab always shows, and when the run leaves it out it takes the run's last place and the tab there goes into `More`, so `More` holds the tabs it does not show in their order. A click on `More` opens a menu of those tabs under it, the [Nav](nav.md)'s group menu with its ring, cursor, keys and clicks; each row is the tab's label, its spans and their styles kept. Choosing a row sends `select` with the tab's id and closes the menu, and once the program sets `active` the tab shows in the last place before `More`. `More` opens by the pointer alone: `[` and `]` already step through every tab, those `More` holds included, so the keyboard reaches each one without the menu. While the menu is open it takes every key, keeps the tabs it opened on whatever the width, and the strip fits its width again once it closes. When even the active tab and `More` do not fit, `More` takes the strip's last cells, whole, and the active tab is cut where `More` starts, so `More` always shows while the strip is at least as wide as it; narrower than that, the frame cuts `More` too. A click lands on the cells drawn: on what shows of the cut tab, and on `More`.

## States

The catalogue's states at 80 and 40 columns; the three tabs fit both widths, so the 40-column strips differ only in the hairline's length.

### default

Underlined tabs with a muted count, `Files` active.

```wireframe 80x2 id=default-80
 Files  Commits 12  Checks
━━━━━━━─────────────────────────────────────────────────────────────────────────
```

```text
Callouts (80x2, 0-based):
1. r0 c0-c6  Tab -- `Files` active: `primary` bold, `━` under it in `accent`
2. r0 c7-c18  Tab -- `Commits 12`: `secondary`
3. r0 c19-c26  Tab -- `Checks`: `secondary`
4. r1 c27-c79  Hairline -- the strip's rule runs to the full width, in `border`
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
A  fg=primary bold -- the active tab's label
d  fg=secondary -- an inactive tab, a muted count
U  fg=accent -- the active tab's underline
L  fg=border -- the strip's hairline
```

```wireframe 40x2 id=default-40
 Files  Commits 12  Checks
━━━━━━━─────────────────────────────────
```

```text
Callouts (40x2, 0-based):
1. r0 c0-c6  Tab -- `Files` active: `primary` bold, `━` under it in `accent`
2. r0 c7-c18  Tab -- `Commits 12`: `secondary`
3. r0 c19-c26  Tab -- `Checks`: `secondary`
4. r1 c27-c39  Hairline -- the strip's rule runs to the full width, in `border`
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
A  fg=primary bold -- the active tab's label
d  fg=secondary -- an inactive tab, a muted count
U  fg=accent -- the active tab's underline
L  fg=border -- the strip's hairline
```

### default-step-1

After `]`: `Commits` is active. Its count stays `secondary` while the label turns bold.

```wireframe 80x2 id=default-step-1-80
 Files  Commits 12  Checks
───────━━━━━━━━━━━━─────────────────────────────────────────────────────────────
```

```text
Callouts (80x2, 0-based):
1. r0 c0-c6  Tab -- `Files`: `secondary`
2. r0 c7-c18  Tab -- `Commits 12` active: `primary` bold, `━` under it in `accent`
3. r0 c19-c26  Tab -- `Checks`: `secondary`
4. r1 c27-c79  Hairline -- the strip's rule runs to the full width, in `border`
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
A  fg=primary bold -- the active tab's label
d  fg=secondary -- an inactive tab, a muted count
U  fg=accent -- the active tab's underline
L  fg=border -- the strip's hairline
```

```wireframe 40x2 id=default-step-1-40
 Files  Commits 12  Checks
───────━━━━━━━━━━━━─────────────────────
```

```text
Callouts (40x2, 0-based):
1. r0 c0-c6  Tab -- `Files`: `secondary`
2. r0 c7-c18  Tab -- `Commits 12` active: `primary` bold, `━` under it in `accent`
3. r0 c19-c26  Tab -- `Checks`: `secondary`
4. r1 c27-c39  Hairline -- the strip's rule runs to the full width, in `border`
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
A  fg=primary bold -- the active tab's label
d  fg=secondary -- an inactive tab, a muted count
U  fg=accent -- the active tab's underline
L  fg=border -- the strip's hairline
```

### segmented

A segmented filter with `Failed` selected. It is as wide as its segments at both widths.

```wireframe 80x1 id=segmented-80
 All ▐Failed▌ Running
```

```text
Callouts (80x1, 0-based):
1. r0 c0-c4  Segment -- `All`: `secondary` on the `surface` well
2. r0 c5-c12  Segment -- `Failed` selected: `solid(accent)` between `▐` `▌` caps
3. r0 c13-c21  Segment -- `Running`: `secondary` on the `surface` well
```

```text
── chars ──
 All ▐Failed▌ Running
── style ──
wwwwwCPPPPPPCwwwwwwwww
── legend ──
.  default
w  fg=secondary bg=surface -- an unselected segment, on the well
P  fg=contrast bg=accent bold -- the selected segment, solid(accent)
C  fg=accent -- the selected segment's caps
```

```wireframe 40x1 id=segmented-40
 All ▐Failed▌ Running
```

```text
Callouts (40x1, 0-based):
1. r0 c0-c4  Segment -- `All`: `secondary` on the `surface` well
2. r0 c5-c12  Segment -- `Failed` selected: `solid(accent)` between `▐` `▌` caps
3. r0 c13-c21  Segment -- `Running`: `secondary` on the `surface` well
```

```text
── chars ──
 All ▐Failed▌ Running
── style ──
wwwwwCPPPPPPCwwwwwwwww
── legend ──
.  default
w  fg=secondary bg=surface -- an unselected segment, on the well
P  fg=contrast bg=accent bold -- the selected segment, solid(accent)
C  fg=accent -- the selected segment's caps
```

#### 40 columns, ASCII

The underline strip, then the segmented strip, one row apart: the hairline is `-`, the underline `=`, and the caps `[` `]`.

```wireframe 40x4 id=ascii-40
 Files  Commits 12  Checks
=======---------------------------------

 All [Failed] Running
```

```text
Callouts (40x4, 0-based):
1. r1 c0-c6  Underline -- `=` under the active tab, on a `-` hairline
2. r3 c5-c12  Segment -- caps `[` `]` around the selected segment; reverse video carries the solid
```

```text
── chars ──
 Files  Commits 12  Checks
=======---------------------------------

 All [Failed] Running
── style ──
.AAAAA..dddddddddd..dddddd
UUUUUUULLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL

wwwwwCPPPPPPCwwwwwwwww
── legend ──
.  default
A  fg=primary bold -- the active tab's label
d  fg=secondary -- an inactive tab, a muted count
U  fg=accent -- the active tab's underline
L  fg=border -- the strip's hairline
w  fg=secondary bg=surface -- an unselected segment, on the well
P  fg=contrast bg=accent bold -- the selected segment, solid(accent)
C  fg=accent -- the selected segment's caps
```

### preview

The underlined strip with `Files` active, and the segmented filter, one row apart.

```wireframe 80x4 id=preview-80
 Files  Commits 12  Checks
━━━━━━━─────────────────────────────────────────────────────────────────────────

 All ▐Failed▌ Running
```

```text
Callouts (80x4, 0-based):
1. r0-r1  Strip -- underlined, `Files` active
2. r3  Segmented -- `Failed` selected
```

```text
── chars ──
 Files  Commits 12  Checks
━━━━━━━─────────────────────────────────────────────────────────────────────────

 All ▐Failed▌ Running
── style ──
.AAAAA..dddddddddd..dddddd
UUUUUUULLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL

wwwwwCPPPPPPCwwwwwwwww
── legend ──
.  default
A  fg=primary bold -- the active tab's label
d  fg=secondary -- an inactive tab, a muted count
U  fg=accent -- the active tab's underline
L  fg=border -- the strip's hairline
w  fg=secondary bg=surface -- an unselected segment, on the well
P  fg=contrast bg=accent bold -- the selected segment, solid(accent)
C  fg=accent -- the selected segment's caps
```

```wireframe 40x4 id=preview-40
 Files  Commits 12  Checks
━━━━━━━─────────────────────────────────

 All ▐Failed▌ Running
```

```text
Callouts (40x4, 0-based):
1. r0-r1  Strip -- underlined, `Files` active
2. r3  Segmented -- `Failed` selected
```

```text
── chars ──
 Files  Commits 12  Checks
━━━━━━━─────────────────────────────────

 All ▐Failed▌ Running
── style ──
.AAAAA..dddddddddd..dddddd
UUUUUUULLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL

wwwwwCPPPPPPCwwwwwwwww
── legend ──
.  default
A  fg=primary bold -- the active tab's label
d  fg=secondary -- an inactive tab, a muted count
U  fg=accent -- the active tab's underline
L  fg=border -- the strip's hairline
w  fg=secondary bg=surface -- an unselected segment, on the well
P  fg=contrast bg=accent bold -- the selected segment, solid(accent)
C  fg=accent -- the selected segment's caps
```

## Key table

The strip is no focus stop; it declares its keys, which reach it after the focused view and its ancestors pass them on. It declares them only while the program reads `select` with `onSelect`, as a disabled button declares no key; a strip nobody reads declares none, so the keys go on to the program and the key legend does not list them. The key legend lists the two keys as one entry, `[/] view`.

| Key           | Precondition                                              | Effect                                                                  | Consumed |
| ------------- | --------------------------------------------------------- | ----------------------------------------------------------------------- | -------- |
| `]`           | declared: an `underline` strip is visible, `onSelect` set | sends `select` for the next tab; from the last, the first               | yes      |
| `[`           | declared: an `underline` strip is visible, `onSelect` set | sends `select` for the previous tab; from the first, the last           | yes      |
| `[`, `]`      | a `segmented` strip                                       | none; a filter's keys are the program's to declare                      | no       |
| Tab           | always                                                    | none; Tab moves focus, which a strip does not take                      | no       |
| ↓, ↑          | `More` open                                               | moves the strip's own cursor over the menu's rows, stopping at the ends | yes      |
| Enter         | `More` open                                               | sends `select` for the tab under the cursor; closes the menu            | yes      |
| Esc           | `More` open                                               | closes the menu; no event                                               | yes      |
| any other key | `More` open                                               | none; the menu stays open                                               | yes      |

## Mouse table

| Event | Region   | Precondition | Effect                                               | Consumed |
| ----- | -------- | ------------ | ---------------------------------------------------- | -------- |
| click | Tab      | always       | sends `select` for the tab, the active one included  | yes      |
| click | Segment  | always       | sends `select` for the segment                       | yes      |
| move  | Tab      | always       | the label turns `primary`; sends nothing             | no       |
| click | Hairline | always       | none                                                 | no       |
| click | More     | always       | opens its menu, or closes it when open; no event     | yes      |
| move  | Menu row | `More` open  | moves the strip's own cursor to the row; no event    | yes      |
| click | Menu row | `More` open  | sends `select` for the tab; closes the menu          | yes      |
| click | Outside  | `More` open  | closes the menu, no event; the click goes no further | yes      |

The `move` row is specified and not yet built: a strip draws no hover and asks for no pointer motion, so a move over a tab changes nothing.

## Colour

| Part                        | Role                              |
| --------------------------- | --------------------------------- |
| active label                | `primary`, bold                   |
| inactive label, muted count | `secondary`                       |
| active underline            | `accent`                          |
| hairline                    | `border`                          |
| segment well                | `secondary` on `surface`          |
| selected segment            | `solid(accent)`; caps in `accent` |

## Degradation

- `NO_COLOR`: the active tab keeps its bold label and its `━` against the `─` hairline, so it reads without hue. The selected segment keeps its caps and turns reverse and bold.
- ASCII: the hairline is `-` and the active underline `=`; the caps are `[` `]`; `More`'s chevrons are `v` and `^`.

## Open questions

- **Active tab mark.** A `━` under the active tab on the hairline. The alternative is a chip, `solid(accent)` behind the label, which takes no second row but is a second look beside the segmented one.
- **Wrapping keys.** `]` on the last tab goes to the first. The alternative stops at the ends, as a list's ↓ does.
- **Keys on a segmented strip.** It declares none, so two strips on a screen never both claim `[` and `]`. The alternative gives it `[` and `]` when it is the only strip visible.
- **More.** A strip too narrow for its tabs ends in a `More` tab that holds the rest in a menu. The alternatives are dropping tabs without a mark, which hides that they exist; wrapping onto more rows, which moves the content with the width; and a scrolling strip, which hides tabs as dropping does until a person scrolls. The reference clips the strip, which can cut a label in half.
- **More by key.** `More` opens by the pointer alone, since `[` and `]` reach every tab. The alternative gives it a key, for a segmented strip, whose filter declares no key.
