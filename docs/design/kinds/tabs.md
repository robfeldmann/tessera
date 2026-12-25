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

A row of names, one of them current, that either chooses what the content below shows or, drawn as segments, narrows it.

TSP reference: `elements/lists.md#tabs`.

## Anatomy

Each tab is its label with one blank cell on each side; the tabs abut, so labels sit two cells apart. Labels are spans: a count after a label keeps its `muted` style.

- `segmented`: one row, as wide as its segments, on the `surface` well. The selected segment is `solid(accent)` and its padding cells draw as the `▐` `▌` [caps](../tokens.md#caps), so the strip keeps its width whichever segment is selected; this is the [segmented control](../tokens.md#text-roles) rule.
- `underline` (the default): two rows. The labels, then a hairline in `border` across the full width; under the active tab, padding included, the hairline turns to `━` in `accent`. The active label is `primary` and bold, the others `secondary`.

Both are styles, set with `tabsStyle(_:)` on a strip or on anything that holds one; `.automatic` draws `underline`.

Tabs do not take focus. Choosing a tab replaces the content under the strip, so when that content held focus, focus goes to the view that has it by default: the first on screen that `prefersDefaultFocus()` marks, or else the first that takes focus, which is the new content's own when nothing before it takes focus ([focus and key routing](../../spec/phase-4/slice-04-focus-and-key-routing.md)). An `underline` strip declares `[` and `]` while the program reads the pick with `onSelect`, and binds them itself, so the keys are its own and not the program's; so they switch tabs whatever has focus, unless the focused view or its ancestors take them first. A `segmented` strip declares none. A click or a key sends `select` with the tab's id, the active one included; the strip moves when the program sets `active`.

The strip keeps one row. When its tabs do not all fit, it slides along with the active tab: it shows a run of neighbouring tabs in their order, the active one always among them. Where tabs are cut a chevron stands in for them, `‹` before the run and `›` after it, so the strip says that `[` and `]` go on; no chevron stands where nothing is cut. A chevron is two cells, its glyph at the strip's outer side and a blank cell toward the tabs, in `secondary`, on the well in a segmented strip. The hairline runs under it.

The run starts at the first tab whenever a run from there holds the active one, and takes as many tabs as fit. Otherwise it ends at the active tab and reaches back as far as fits. With no active tab it starts at the first. The strip remembers nothing between draws: the same tabs, active tab and width always show the same run.

Pressing a chevron sends `select` for the nearest tab cut on its side, so clicks on the tabs that show and on the chevrons reach every tab, on a segmented strip too, which has no keys. When even the active tab and the chevrons it needs do not fit, the chevrons stay whole at the two ends and the tab's label is cut between them with `…`, its blank cells or caps kept; narrower than the chevrons, the frame cuts them. A click lands on the cells drawn, a chevron's blank cell included, and the strip is never wider than it is offered.

## States

The catalogue's states at 80 and 40 columns; the three tabs fit both widths, so the 40-column strips differ only in the hairline's length. [Narrow](#narrow) draws strips too narrow for their tabs.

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

A segmented filter with `Failed` selected. At 80 columns and at 40 it takes only what its segments need.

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

### narrow

Four tabs that need 39 columns, in fewer: the strip shows the tabs around the active one, and a chevron where tabs are cut. At 34 with `Deploys` active only `Config` is cut.

```wireframe 34x2 id=narrow-34
 Deploys 48  Pods 12  Activity  ›
━━━━━━━━━━━━──────────────────────
```

```text
Callouts (34x2, 0-based):
1. r0 c0-c11  Tab -- `Deploys 48` active, the first of the run
2. r0 c31-c32  Chevron -- `Config` is cut here: a blank cell and `›`, `secondary`
3. r1 c12-c33  Hairline -- runs on under the chevron, in `border`
```

```text
── chars ──
 Deploys 48  Pods 12  Activity  ›
━━━━━━━━━━━━──────────────────────
── style ──
.AAAAAAAAdd..ddddddd..dddddddd.dd
UUUUUUUUUUUULLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
A  fg=primary bold -- the active tab's label
d  fg=secondary -- an inactive tab, a muted count, a chevron
U  fg=accent -- the active tab's underline
L  fg=border -- the strip's hairline
```

After `]` three times: `Config` is active, the run ends at it, and `Deploys` is cut.

```wireframe 34x2 id=narrow-step-3-34
‹  Pods 12  Activity  Config
─────────────────────━━━━━━━━─────
```

```text
Callouts (34x2, 0-based):
1. r0 c0-c1  Chevron -- `Deploys` is cut here: `‹` and a blank cell, `secondary`
2. r0 c21-c28  Tab -- `Config` active, the last of the run
```

```text
── chars ──
‹  Pods 12  Activity  Config
─────────────────────━━━━━━━━─────
── style ──
dd.ddddddd..dddddddd..AAAAAA
LLLLLLLLLLLLLLLLLLLLLUUUUUUUULLLLL
── legend ──
.  default
A  fg=primary bold -- the active tab's label
d  fg=secondary -- an inactive tab, a muted count, a chevron
U  fg=accent -- the active tab's underline
L  fg=border -- the strip's hairline
```

At 26 with `Activity` active, tabs are cut on both sides.

```wireframe 26x2 id=narrow-26
‹  Pods 12  Activity  ›
───────────━━━━━━━━━━─────
```

```text
Callouts (26x2, 0-based):
1. r0 c0-c1  Chevron -- `Deploys` is cut here
2. r0 c11-c20  Tab -- `Activity` active
3. r0 c21-c22  Chevron -- `Config` is cut here
```

```text
── chars ──
‹  Pods 12  Activity  ›
───────────━━━━━━━━━━─────
── style ──
dd.ddddddd..AAAAAAAA.dd
LLLLLLLLLLLUUUUUUUUUULLLLL
── legend ──
.  default
A  fg=primary bold -- the active tab's label
d  fg=secondary -- an inactive tab, a muted count, a chevron
U  fg=accent -- the active tab's underline
L  fg=border -- the strip's hairline
```

At 12 not even `Activity` fits between its chevrons, so its label is cut.

```wireframe 12x2 id=narrow-12
‹  Activ…  ›
──━━━━━━━━──
```

```text
Callouts (12x2, 0-based):
1. r0 c0-c1  Chevron -- `Deploys` and `Pods` are cut here
2. r0 c2-c9  Tab -- `Activity` active, its label cut with `…` between its blank cells
3. r0 c10-c11  Chevron -- `Config` is cut here
```

```text
── chars ──
‹  Activ…  ›
──━━━━━━━━──
── style ──
dd.AAAAAA.dd
LLUUUUUUUULL
── legend ──
.  default
A  fg=primary bold -- the active tab's label
d  fg=secondary -- an inactive tab, a muted count, a chevron
U  fg=accent -- the active tab's underline
L  fg=border -- the strip's hairline
```

Segmented, the chevrons sit on the well.

```wireframe 26x1 id=narrow-segmented-26
‹  Pods 12 ▐Activity▌ ›
```

```text
Callouts (26x1, 0-based):
1. r0 c0-c1  Chevron -- `Deploys` is cut here
2. r0 c11-c20  Segment -- `Activity` selected
3. r0 c21-c22  Chevron -- `Config` is cut here
```

```text
── chars ──
‹  Pods 12 ▐Activity▌ ›
── style ──
wwwwwwwwwwwCPPPPPPPPCww
── legend ──
.  default
w  fg=secondary bg=surface -- an unselected segment, a chevron, on the well
P  fg=contrast bg=accent bold -- the selected segment, solid(accent)
C  fg=accent -- the selected segment's caps
```

In ASCII the chevrons are `<` and `>`.

```wireframe 26x2 id=narrow-ascii-26
<  Pods 12  Activity  >
-----------==========-----
```

```text
Callouts (26x2, 0-based):
1. r0 c0-c1  Chevron -- `<`
2. r0 c21-c22  Chevron -- `>`
```

```text
── chars ──
<  Pods 12  Activity  >
-----------==========-----
── style ──
dd.ddddddd..AAAAAAAA.dd
LLLLLLLLLLLUUUUUUUUUULLLLL
── legend ──
.  default
A  fg=primary bold -- the active tab's label
d  fg=secondary -- an inactive tab, a muted count, a chevron
U  fg=accent -- the active tab's underline
L  fg=border -- the strip's hairline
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
| click | Chevron  | tabs cut     | sends `select` for the nearest tab cut on its side  | yes      |

The active tab and the selected segment look the same under the pointer, and so do the chevrons.

## Colour

| Part                        | Role                              |
| --------------------------- | --------------------------------- |
| active label                | `primary`, bold                   |
| inactive label, muted count | `secondary`                       |
| active underline            | `accent`                          |
| chevron                     | `secondary`                       |
| hairline                    | `border`                          |
| hovered label               | `primary`                         |
| segment well                | `secondary` on `surface`          |
| selected segment            | `solid(accent)`; caps in `accent` |

## Degradation

- `NO_COLOR`: the active tab keeps its bold label and its `━` against the `─` hairline, so it reads without hue. The selected segment keeps its caps and turns reverse and bold.
- ASCII: the hairline is `-` and the active underline `=`; the caps are `[` `]`; the chevrons are `<` and `>`, and a cut label ends in `~`.

## Open questions

- **Active tab mark.** A `━` under the active tab on the hairline. The alternative is a chip, `solid(accent)` behind the label, which takes no second row but is a second look beside the segmented one.
- **Wrapping keys.** `]` on the last tab goes to the first. The alternative stops at the ends, as a list's ↓ does.
- **Keys on a segmented strip.** It declares none, so two strips on a screen never both claim `[` and `]`. The alternative gives it `[` and `]` when it is the only strip visible.
- **Sliding.** A strip too narrow for its tabs shows those around the active one. The alternatives are a `More` tab that holds the rest in a menu, as a [nav](nav.md) has, which `[` and `]` step through without showing it; a strip that keeps its place, as a scroll view does, which makes what shows depend on how the active tab was reached; and wrapping onto more rows, which moves the content with the width.
- **What a chevron does.** It picks the nearest tab cut on its side. The alternative steps from the active tab as `[` and `]` do, which can pick a tab that already shows.
- **Where `›` stands.** Straight after the last tab that shows, as a tab would. The alternative puts it in the strip's last cell, where it keeps its place while the tabs change under it.
