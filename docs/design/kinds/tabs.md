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

Tabs do not take focus. Choosing a tab replaces the content under the strip, so when that content held focus, focus goes to the view that has it by default: the first on screen that `prefersDefaultFocus()` marks, or else the first that takes focus, which is the new content's own when nothing before it takes focus ([focus and key routing](../../spec/phase-4/slice-04-focus-and-key-routing.md)). An `underline` strip declares `[` and `]` while the program reads the pick with `onSelect`, and binds them itself, so the keys are its own and not the program's; so they switch tabs whatever has focus, unless the focused view or its ancestors take them first. A `segmented` strip declares none. A click or a key sends `select` with the tab's id, the active one included; the strip moves when the program sets `active`. A strip too narrow for its tabs drops whole tabs from the end, never the active one, as a [priority row](../primitives/priority-row.md) does; the reference clips them instead.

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

| Key      | Precondition                                              | Effect                                                        | Consumed |
| -------- | --------------------------------------------------------- | ------------------------------------------------------------- | -------- |
| `]`      | declared: an `underline` strip is visible, `onSelect` set | sends `select` for the next tab; from the last, the first     | yes      |
| `[`      | declared: an `underline` strip is visible, `onSelect` set | sends `select` for the previous tab; from the first, the last | yes      |
| `[`, `]` | a `segmented` strip                                       | none; a filter's keys are the program's to declare            | no       |
| Tab      | always                                                    | none; Tab moves focus, which a strip does not take            | no       |

## Mouse table

| Event | Region   | Precondition | Effect                                              | Consumed |
| ----- | -------- | ------------ | --------------------------------------------------- | -------- |
| click | Tab      | always       | sends `select` for the tab, the active one included | yes      |
| click | Segment  | always       | sends `select` for the segment                      | yes      |
| move  | Tab      | always       | the label turns `primary`; sends nothing            | no       |
| click | Hairline | always       | none                                                | no       |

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
- ASCII: the hairline is `-` and the active underline `=`; the caps are `[` `]`.

## Open questions

- **Active tab mark.** A `━` under the active tab on the hairline. The alternative is a chip, `solid(accent)` behind the label, which takes no second row but is a second look beside the segmented one.
- **Wrapping keys.** `]` on the last tab goes to the first. The alternative stops at the ends, as a list's ↓ does.
- **Keys on a segmented strip.** It declares none, so two strips on a screen never both claim `[` and `]`. The alternative gives it `[` and `]` when it is the only strip visible.
- **Dropping tabs.** A narrow strip drops whole tabs from the end. The alternative is the reference's clip, which can cut a label in half.
