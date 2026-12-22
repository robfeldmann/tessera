---
kind: view
status: wireframed
wire: overlay
swift: Overlay
page: Chrome
group: chrome
milestone: 3
cells: fallback
described: true
props:
- anchor
- head
- icon
- meta
- modal
- side
- size
- variant
---

# Overlay

A floating card in `layer`: a popup beside a control, a dialog, an edge sheet or a bottom drawer, with a head and a foot of buttons.

TSP reference: `elements/chrome.md#overlay`.

This page also holds what every layer shares: [who has the keys](#the-layer-rule), [where a layer opens](#placement) and [how it looks over the page](#over-the-page). [Picker](picker.md), [Menu](menu.md), [Select](select.md), [Toast](toast.md) and the open menus of [Menubar](menubar.md) follow them.

## The layer rule

1. **Opening takes focus, closing gives it back.** The view that had focus gets it again when the layer closes. If that view is gone, focus starts where the page's default focus is.
2. **The topmost layer has every key but Ctrl-C.** A key it does not use does nothing; it never reaches the page. Tab and Shift-Tab stay inside the layer.
3. **Escape closes the topmost layer, and only that one.** A layer opened from a layer closes first. A button in the layer that shows `esc` runs its own action instead, and the layer closes when the program takes it away.
4. **A press outside closes the topmost layer and goes no further.** What was under the press does not act, so a press that closes a menu never also saves the form. The wheel outside does nothing.
5. **A person can always close a layer.** The kind stops drawing it at once and tells the program; it stays closed until the program closes it too and opens it again, whatever the program does with the event.

A kind departs from the rule only here:

| Kind                        | Departure                                                                                                                                         | Why                                                   |
| --------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------- |
| Overlay with `modal: false` | The page stays live. A press outside goes to the page and moves focus there, and the overlay stays open; Escape closes it only while it has focus | The person works on both: a list beside its inspector |
| Overlay at a caret          | Focus stays in the field. The card takes ↑, ↓, Enter, Tab and Escape; every other key goes to the field. A press outside closes it and goes on    | The person is still typing                            |
| Menu, Select, Picker        | None                                                                                                                                              |                                                       |
| Toast                       | Takes no focus and no key. Presses beside it reach the page; a press on it takes it down                                                          | It must never interrupt                               |

## Placement

A layer beside a control opens where it fits, in this order. Cells are measured against the window, or against the terminal's visible rows inline.

1. **Below**, on the row after the control, its left edge on the control's first cell. A layer that asks for `above` tries above first.
2. **Moved left** until its right edge is in the window. It never moves past column 0.
3. **Above**, its last row on the row before the control, when it does not fit below and there is more room above.
4. **Shorter**, on the side with more room, when it fits on neither. The body scrolls and the head and foot stay; the smallest is one body row.
5. **Not drawn** when the control is scrolled away or gone. It stays open and is drawn again when the control returns.

A layer is never wider than the window: at 40 columns every size below is the full width. It is placed again after every resize and every update, so it follows its control.

## Over the page

- **Edge.** A rounded ring in `border`, or one rule on the open side of a sheet or a drawer that touches the window's edge.
- **Inside.** The terminal's own background, so text in a layer reads as it does on the page.
- **Shadow.** None. A cell can only darken what it covers, which on a light theme looks like dirt and on a dark one is not seen.
- **Page behind a layer that is not modal.** Unchanged, up to the ring.
- **Page behind a modal layer.** Every glyph stays in place in `disabled`, with no fills and no motion. The page can still be read, and only the layer looks alive.

## Anatomy

- **Head**: set into the top edge as [Card](card.md) sets it: icon, title in bold, `meta` in `secondary`, and the `end` control at the right. A sheet at a side edge has no top edge, so its head is a row over a rule. An overlay with no `head` and no `end` has a plain edge. When the head is short of room `meta` goes first, then the title is cut with `…`; the `end` control always stays.
- **Body**: the children, one cell in from the ring. When it is taller than the card it scrolls, and the thumb replaces part of the right edge, so scrolling takes no column.
- **Foot**: under a rule, never scrolled. A `Row` of buttons at the right end, the main one last. [Button](button.md) draws them; each shows its key.

## Sizing

| Proposal   | Result                                                           | Rule                                                              |
| ---------- | ---------------------------------------------------------------- | ----------------------------------------------------------------- |
| `sm`       | 40 columns                                                       | The default beside a node or a caret                              |
| `md`       | 60 columns; a side sheet 50; a drawer half the rows              | The default elsewhere                                             |
| `lg`       | 90 columns; a side sheet 70; a drawer three quarters of the rows | At 80 columns a card is the full 80                               |
| `full`     | The whole window, ring on its outermost cells                    | Docked, it reads as `md`                                          |
| A fraction | That part of the window, rounded                                 | Docked only; anything else reads as `md`                          |
| Height     | The content's rows, at most the window's                         | A side sheet is always the full height                            |
| 34 columns | Everything is 34 columns wide                                    | Below 20 columns the foot's keys go first, then its buttons stack |

A side sheet leaves four columns of the page in sight while the window is wider than 60; at 60 and below it covers the window.

## States

Every state lies over one page, a settings form, so the edge and what stays visible can be judged. At 40 columns a card is as wide as the window. The style fences are given where a drawing shows a style for the first time.

### center

A modal dialog, `sm`, in the middle of the window.

```wireframe 80x15 id=center-80
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾
                    ╭─ ⌫ Remove 3 notes?  in acme-api ─ ✘ ─╮
Owner       platform│ This can't be undone.                │
                    ├──────────────────────────────────────┤
Timeout     30 s    │             Cancel  esc  ▐Delete  ⏎▌ │
                    ╰──────────────────────────────────────╯
Notify      #deploys             ▾

Log level   info                 ▾

▐Save  ⌃s▌   Discard
```

```text
Callouts (80x15, 0-based):
1. r0-r14 c0-c79  Page behind -- drawn as it was, in `disabled` and with no fills; it takes no key and no press
2. r5-r9 c20-c59  Card -- a rounded ring in `border` over the terminal's own background; no shadow
3. r5 c23-c53     Head -- icon, title and meta set into the ring, as [Card](card.md) sets them
4. r5 c56         End control -- the program's quiet close button
5. r6 c22-c57     Body -- the children, one cell in from the ring
6. r8 c22-c57     Foot -- under a rule: the buttons at the right end, the main one last, each with its key
7. r0-r4 c0-c79   Outside -- every cell that is not the card's
```

```text
── chars ──
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾
                    ╭─ ⌫ Remove 3 notes?  in acme-api ─ ✘ ─╮
Owner       platform│ This can't be undone.                │
                    ├──────────────────────────────────────┤
Timeout     30 s    │             Cancel  esc  ▐Delete  ⏎▌ │
                    ╰──────────────────────────────────────╯
Notify      #deploys             ▾

Log level   info                 ▾

▐Save  ⌃s▌   Discard
── style ──
DDDDDDDD..DDDDDDDD

DDDD........DDDDDDDD

DDDDDD......DDDDDDDDD............D
....................LL.k.bbbbbb.b.bbbbbb..dd.dddddddd.L.d.LL
DDDDD.......DDDDDDDDL.dddd.ddddd.dd.ddddddd................L
....................LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
DDDDDDD.....DD.D....L.....................ddd..jJJJJJJJJJj.L
....................LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
DDDDDD......DDDDDDDD.............D

DDD.DDDDD...DDDD.................D

DDDDD..DDD...DDDDDDD
── legend ──
.  default
L  fg=border -- rings and rules
k  fg=accent -- icons, checks and scroll thumbs
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
j  fg=faint(destructive) -- the caps of a danger button
J  fg=destructive bg=faint(destructive) -- a danger button
D  fg=disabled -- the page behind a modal layer
```

```wireframe 40x15 id=center-40
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾
╭─ ⌫ Remove 3 notes?  in acme-api ─ ✘ ─╮
│ This can't be undone.                │
├──────────────────────────────────────┤
│             Cancel  esc  ▐Delete  ⏎▌ │
╰──────────────────────────────────────╯
Notify      #deploys             ▾

Log level   info                 ▾

▐Save  ⌃s▌   Discard
```

```text
── chars ──
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾
╭─ ⌫ Remove 3 notes?  in acme-api ─ ✘ ─╮
│ This can't be undone.                │
├──────────────────────────────────────┤
│             Cancel  esc  ▐Delete  ⏎▌ │
╰──────────────────────────────────────╯
Notify      #deploys             ▾

Log level   info                 ▾

▐Save  ⌃s▌   Discard
── style ──
DDDDDDDD..DDDDDDDD

DDDD........DDDDDDDD

DDDDDD......DDDDDDDDD............D
LL.k.bbbbbb.b.bbbbbb..dd.dddddddd.L.d.LL
L.dddd.ddddd.dd.ddddddd................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.....................ddd..jJJJJJJJJJj.L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
DDDDDD......DDDDDDDD.............D

DDD.DDDDD...DDDD.................D

DDDDD..DDD...DDDDDDD
── legend ──
.  default
L  fg=border -- rings and rules
k  fg=accent -- icons, checks and scroll thumbs
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
j  fg=faint(destructive) -- the caps of a danger button
J  fg=destructive bg=faint(destructive) -- a danger button
D  fg=disabled -- the page behind a modal layer
```

At 34 columns, the narrowest width a settings form is used at, `meta` has gone and the rest is unchanged.

```wireframe 34x15 id=center-34
Settings  acme-api

Name        acme-api

Region      eu-west-1           ▾
╭─ ⌫ Remove 3 notes? ──────── ✘ ─╮
│ This can't be undone.          │
├────────────────────────────────┤
│       Cancel  esc  ▐Delete  ⏎▌ │
╰────────────────────────────────╯
Notify      #deploys            ▾

Log level   info                ▾

▐Save  ⌃s▌   Discard
```

### size

`sm`, then `md`, `lg` and `full`. None is modal, so the page keeps its colours.

```wireframe 80x11 id=size-small-80
Settings  acme-api

Name        acme-api

Region      eu-west-╭─ Small ──────────────────────────────╮
                    │ 320 px wide                          │
Owner       platform╰──────────────────────────────────────╯

Timeout     30 s

▐Save  ⌃s▌   Discard
```

```wireframe 80x11 id=size-medium-80
Settings  acme-api

Name        acme-api

Region    ╭─ Medium ─────────────────────────────────────────────────╮
          │ 480 px wide                                              │
Owner     ╰──────────────────────────────────────────────────────────╯

Timeout     30 s

▐Save  ⌃s▌   Discard
```

```text
── chars ──
Settings  acme-api

Name        acme-api

Region    ╭─ Medium ─────────────────────────────────────────────────╮
          │ 480 px wide                                              │
Owner     ╰──────────────────────────────────────────────────────────╯

Timeout     30 s

▐Save  ⌃s▌   Discard
── style ──
bbbbbbbb..dddddddd

...........uuuuuuuuuuuuuuuuuuuuuuuu

..........LL.bbbbbb.LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
..........L..........................................................L
..........LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL

...........uuuuuuuuuuuuuuuuuuuuuuuu

APPPPQQQQA
── legend ──
.  default
L  fg=border -- rings and rules
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
```

```wireframe 80x11 id=size-large-80
Settings  acme-api

Name        acme-api

╭─ Large ──────────────────────────────────────────────────────────────────────╮
│ 600 px wide                                                                  │
╰──────────────────────────────────────────────────────────────────────────────╯

Timeout     30 s

▐Save  ⌃s▌   Discard
```

```wireframe 80x11 id=size-full-80
╭─ Full ───────────────────────────────────────────────────────────────────────╮
│ a panel covering the layer                                                   │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
╰──────────────────────────────────────────────────────────────────────────────╯
```

At 40 columns the first three are the same card.

```wireframe 40x11 id=size-medium-40
Settings  acme-api

Name        acme-api

╭─ Medium ─────────────────────────────╮
│ 480 px wide                          │
╰──────────────────────────────────────╯

Timeout     30 s

▐Save  ⌃s▌   Discard
```

```wireframe 40x11 id=size-full-40
╭─ Full ───────────────────────────────╮
│ a panel covering the layer           │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
╰──────────────────────────────────────╯
```

### anchor

On the top and bottom anchors the card keeps one row clear of that edge or of the dock.

#### top

```wireframe 80x15 id=anchor-top-80
Settings  acme-api
                    ╭─ Top ────────────────────────────────╮
Name        acme-api│ 24 px from the top                   │
                    ╰──────────────────────────────────────╯
Region      eu-west-1            ▾

Owner       platform

Timeout     30 s

Notify      #deploys             ▾

Log level   info                 ▾
────────────────────────────────────────────────────────────────────────────────
> /re▏
```

```wireframe 40x15 id=anchor-top-40
Settings  acme-api
╭─ Top ────────────────────────────────╮
│ 24 px from the top                   │
╰──────────────────────────────────────╯
Region      eu-west-1            ▾

Owner       platform

Timeout     30 s

Notify      #deploys             ▾

Log level   info                 ▾
────────────────────────────────────────
> /re▏
```

#### bottom

```wireframe 80x15 id=anchor-bottom-80
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s
          ╭─ Bottom ─────────────────────────────────────────────────╮
Notify    │ 12 px from the bottom                                    │
          ╰──────────────────────────────────────────────────────────╯
Log level   info                 ▾
────────────────────────────────────────────────────────────────────────────────
> /re▏
```

```wireframe 40x15 id=anchor-bottom-40
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s
╭─ Bottom ─────────────────────────────╮
│ 12 px from the bottom                │
╰──────────────────────────────────────╯
Log level   info                 ▾
────────────────────────────────────────
> /re▏
```

#### above a node

The target is the Timeout field, `r8 c11-c34`. The card has no head, so its edge is plain. At 40 columns the card has moved left to column 0.

```wireframe 80x15 id=anchor-above-80
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾
           ╭──────────────────────────────────────╮
Owner      │ above the target                     │
           ╰──────────────────────────────────────╯
Timeout     30 s

Notify      #deploys             ▾

Log level   info                 ▾
────────────────────────────────────────────────────────────────────────────────
> /re▏
```

```wireframe 40x15 id=anchor-above-40
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾
╭──────────────────────────────────────╮
│ above the target                     │
╰──────────────────────────────────────╯
Timeout     30 s

Notify      #deploys             ▾

Log level   info                 ▾
────────────────────────────────────────
> /re▏
```

#### below a node

```wireframe 80x15 id=anchor-below-80
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s
           ╭─ Below ──────────────────────────────╮
Notify     │ below the target                     │
           ╰──────────────────────────────────────╯
Log level   info                 ▾
────────────────────────────────────────────────────────────────────────────────
> /re▏
```

```wireframe 40x15 id=anchor-below-40
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s
╭─ Below ──────────────────────────────╮
│ below the target                     │
╰──────────────────────────────────────╯
Log level   info                 ▾
────────────────────────────────────────
> /re▏
```

#### at a caret

The editor is on the last row, so the card opens above it. Its rows are a [List](list.md); their text starts under the typed text where there is room. The caret stays in the editor.

```wireframe 80x15 id=anchor-caret-80
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s
╭──────────────────────────────────────╮
│▌ /review  check the working tree     │
│  /revert  discard the last change    │
│  /rename  retitle the session        │
╰──────────────────────────────────────╯────────────────────────────────────────
> /re▏
```

```text
── chars ──
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s
╭──────────────────────────────────────╮
│▌ /review  check the working tree     │
│  /revert  discard the last change    │
│  /rename  retitle the session        │
╰──────────────────────────────────────╯────────────────────────────────────────
> /re▏
── style ──
bbbbbbbb..dddddddd

...........uuuuuuuuuuuuuuuuuuuuuuuu

...........uuuuuuuuuuuuuuuuuuuuuuvu

...........uuuuuuuuuuuuuuuuuuuuuuuu

...........uuuuuuuuuuuuuuuuuuuuuuuu
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
LBSSSSSSSSSSTTTTTTTTTTTTTTTTTTTTTTSSSSSL
L...........ddddddd.ddd.dddd.dddddd....L
L...........ddddddd.ddd.ddddddd........L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
k....C
── legend ──
.  default
L  fg=border -- rings and rules
k  fg=accent -- icons, checks and scroll thumbs
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
B  fg=accent bg=selection.fill -- the selection bar, and an icon or mark on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
C  fg=focus -- the caret, a stand-in for the terminal's own cursor
```

```wireframe 40x15 id=anchor-caret-40
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s
╭──────────────────────────────────────╮
│▌ /review  check the working tree     │
│  /revert  discard the last change    │
│  /rename  retitle the session        │
╰──────────────────────────────────────╯
> /re▏
```

### sheet

#### right, modal

`lg`. The page keeps its first ten columns at 80.

```wireframe 80x15 id=sheet-right-80
Settings  │ Inspector                                                         ✘
          ├─────────────────────────────────────────────────────────────────────
Name      │ service   api-gateway
          │ replicas  3
Region    │
          │
Owner     │
          │
Timeout   │
          │
Notify    │
          │
Log level │
          ├─────────────────────────────────────────────────────────────────────
▐Save  ⌃s▌│                                             Cancel  esc  ▐Apply  ⏎▌
```

```text
── chars ──
Settings  │ Inspector                                                         ✘
          ├─────────────────────────────────────────────────────────────────────
Name      │ service   api-gateway
          │ replicas  3
Region    │
          │
Owner     │
          │
Timeout   │
          │
Notify    │
          │
Log level │
          ├─────────────────────────────────────────────────────────────────────
▐Save  ⌃s▌│                                             Cancel  esc  ▐Apply  ⏎▌
── style ──
DDDDDDDD..L.bbbbbbbbb.........................................................d
..........LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
DDDD......L.ddddddd
..........L.dddddddd
DDDDDD....L
..........L
DDDDD.....L
..........L
DDDDDDD...L
..........L
DDDDDD....L
..........L
DDD.DDDDD.L
..........LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
DDDDD..DDDL.....................................................ddd..APPPPPQQQA
── legend ──
.  default
L  fg=border -- rings and rules
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
D  fg=disabled -- the page behind a modal layer
```

```wireframe 40x15 id=sheet-right-40
│ Inspector                           ✘
├───────────────────────────────────────
│ service   api-gateway
│ replicas  3
│
│
│
│
│
│
│
│
│
├───────────────────────────────────────
│               Cancel  esc  ▐Apply  ⏎▌
```

#### left, not modal

`sm`. The form beside it still takes keys and presses.

```wireframe 80x15 id=sheet-left-80
 ≡ Services                          ✘ │
───────────────────────────────────────┤
 api-gateway  4                        │
 billing      2                        │
                                       │
                                       │
                                       │
                                       │
                                       │
                                       │
                                       │
                                       │
                                       │
                                       │
                                       │
```

```text
── chars ──
 ≡ Services                          ✘ │
───────────────────────────────────────┤
 api-gateway  4                        │
 billing      2                        │
                                       │
                                       │
                                       │
                                       │
                                       │
                                       │
                                       │
                                       │
                                       │
                                       │
                                       │
── style ──
.k.bbbbbbbb..........................d.L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
.bbbbbbbbbbb..d........................L
.......................................L
.......................................L
.......................................L
.......................................L
.......................................L
.......................................L
.......................................L
.......................................L
.......................................L
.......................................L
.......................................L
.......................................L
── legend ──
.  default
L  fg=border -- rings and rules
k  fg=accent -- icons, checks and scroll thumbs
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
```

```wireframe 40x15 id=sheet-left-40
 ≡ Services                          ✘ │
───────────────────────────────────────┤
 api-gateway  4                        │
 billing      2                        │
                                       │
                                       │
                                       │
                                       │
                                       │
                                       │
                                       │
                                       │
                                       │
                                       │
                                       │
```

#### bottom, not modal

A drawer of 0.55 of the rows. Its top edge is a rule across the window.

```wireframe 80x15 id=sheet-bottom-80
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform
── Logs  api-gateway ────────────────────────────────────────────────────── ✘ ──
 GET /health  200
 GET /search  503





```

```text
── chars ──
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform
── Logs  api-gateway ────────────────────────────────────────────────────── ✘ ──
 GET /health  200
 GET /search  503





── style ──
bbbbbbbb..dddddddd

...........uuuuuuuuuuuuuuuuuuuuuuuu

...........uuuuuuuuuuuuuuuuuuuuuuvu

...........uuuuuuuuuuuuuuuuuuuuuuuu
LL.bbbb..ddddddddddd.LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL.d.LL
.ddd.ddddddd..ggg
.ddd.ddddddd..eee





── legend ──
.  default
L  fg=border -- rings and rules
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
e  fg=error -- the error tone
g  fg=success -- the success tone
```

```wireframe 40x15 id=sheet-bottom-40
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform
── Logs  api-gateway ────────────── ✘ ──
 GET /health  200
 GET /search  503





```

#### inset, right

0.4 of the columns, one cell clear of every edge and with a full ring. At 60 columns and below there is no room to stand clear, so it covers the window.

```wireframe 80x15 id=sheet-inset-80
Settings  acme-api
                                               ╭─ Inset sheet ────────────────╮
Name        acme-api                           │ floats 8 px off the edges    │
                                               │                              │
Region      eu-west-1            ▾             │                              │
                                               │                              │
Owner       platform                           │                              │
                                               │                              │
Timeout     30 s                               │                              │
                                               │                              │
Notify      #deploys             ▾             │                              │
                                               ├──────────────────────────────┤
Log level   info                 ▾             │                      ▐Apply▌ │
                                               ╰──────────────────────────────╯
▐Save  ⌃s▌   Discard
```

```text
── chars ──
Settings  acme-api
                                               ╭─ Inset sheet ────────────────╮
Name        acme-api                           │ floats 8 px off the edges    │
                                               │                              │
Region      eu-west-1            ▾             │                              │
                                               │                              │
Owner       platform                           │                              │
                                               │                              │
Timeout     30 s                               │                              │
                                               │                              │
Notify      #deploys             ▾             │                              │
                                               ├──────────────────────────────┤
Log level   info                 ▾             │                      ▐Apply▌ │
                                               ╰──────────────────────────────╯
▐Save  ⌃s▌   Discard
── style ──
bbbbbbbb..dddddddd
...............................................LL.bbbbb.bbbbb.LLLLLLLLLLLLLLLLL
...........uuuuuuuuuuuuuuuuuuuuuuuu............L..............................L
...............................................L..............................L
...........uuuuuuuuuuuuuuuuuuuuuuvu............L..............................L
...............................................L..............................L
...........uuuuuuuuuuuuuuuuuuuuuuuu............L..............................L
...............................................L..............................L
...........uuuuuuuuuuuuuuuuuuuuuuuu............L..............................L
...............................................L..............................L
...........uuuuuuuuuuuuuuuuuuuuuuvu............L..............................L
...............................................LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
...........uuuuuuuuuuuuuuuuuuuuuuvu............L......................APPPPPA.L
...............................................LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
APPPPQQQQA
── legend ──
.  default
L  fg=border -- rings and rules
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
```

```wireframe 40x15 id=sheet-inset-40
╭─ Inset sheet ────────────────────────╮
│ floats off the edges                 │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
├──────────────────────────────────────┤
│                              ▐Apply▌ │
╰──────────────────────────────────────╯
```

#### inset, bottom, modal

```wireframe 80x15 id=sheet-drawer-80
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s
 ╭─ ↻ Restart acme-api? ──────────────────────────────────────────────────────╮
N│ Running requests end.                                                      │
 ├────────────────────────────────────────────────────────────────────────────┤
L│                                                  Cancel  esc  ▐Restart  ⏎▌ │
 ╰────────────────────────────────────────────────────────────────────────────╯
▐Save  ⌃s▌   Discard
```

```text
── chars ──
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s
 ╭─ ↻ Restart acme-api? ──────────────────────────────────────────────────────╮
N│ Running requests end.                                                      │
 ├────────────────────────────────────────────────────────────────────────────┤
L│                                                  Cancel  esc  ▐Restart  ⏎▌ │
 ╰────────────────────────────────────────────────────────────────────────────╯
▐Save  ⌃s▌   Discard
── style ──
DDDDDDDD..DDDDDDDD

DDDD........DDDDDDDD

DDDDDD......DDDDDDDDD............D

DDDDD.......DDDDDDDD

DDDDDDD.....DD.D
.LL.k.bbbbbbb.bbbbbbbbb.LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
DL............................................................................L
.LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
DL..........................................................ddd..jJJJJJJJJJJj.L
.LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
DDDDD..DDD...DDDDDDD
── legend ──
.  default
L  fg=border -- rings and rules
k  fg=accent -- icons, checks and scroll thumbs
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
j  fg=faint(destructive) -- the caps of a danger button
J  fg=destructive bg=faint(destructive) -- a danger button
D  fg=disabled -- the page behind a modal layer
```

```wireframe 40x15 id=sheet-drawer-40
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s

╭─ ↻ Restart acme-api? ────────────────╮
│ Running requests end.                │
├──────────────────────────────────────┤
│            Cancel  esc  ▐Restart  ⏎▌ │
╰──────────────────────────────────────╯
```

### preview-sheet

A body of forty lines. The head and the foot stay; the body scrolls between them, and the thumb stands on the window's last column.

```wireframe 80x15 id=preview-sheet-80
Settings  acme-api            │ Inspector
                              ├─────────────────────────────────────────────────
Name        acme-api          │ replica 1: healthy                             █
                              │ replica 2: healthy                             █
Region      eu-west-1         │ replica 3: healthy                             █
                              │ replica 4: healthy                             │
Owner       platform          │ replica 5: healthy                             │
                              │ replica 6: healthy                             │
Timeout     30 s              │ replica 7: healthy                             │
                              │ replica 8: healthy                             │
Notify      #deploys          │ replica 9: healthy                             │
                              │ replica 10: healthy                            │
Log level   info              │ replica 11: healthy                            │
                              ├─────────────────────────────────────────────────
▐Save  ⌃s▌   Discard          │                                         ▐Apply▌
```

```text
── chars ──
Settings  acme-api            │ Inspector
                              ├─────────────────────────────────────────────────
Name        acme-api          │ replica 1: healthy                             █
                              │ replica 2: healthy                             █
Region      eu-west-1         │ replica 3: healthy                             █
                              │ replica 4: healthy                             │
Owner       platform          │ replica 5: healthy                             │
                              │ replica 6: healthy                             │
Timeout     30 s              │ replica 7: healthy                             │
                              │ replica 8: healthy                             │
Notify      #deploys          │ replica 9: healthy                             │
                              │ replica 10: healthy                            │
Log level   info              │ replica 11: healthy                            │
                              ├─────────────────────────────────────────────────
▐Save  ⌃s▌   Discard          │                                         ▐Apply▌
── style ──
bbbbbbbb..dddddddd............L.bbbbbbbbb
..............................LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
...........uuuuuuuuuuuuuuuuuuuL................................................k
..............................L................................................k
...........uuuuuuuuuuuuuuuuuuuL................................................k
..............................L................................................L
...........uuuuuuuuuuuuuuuuuuuL................................................L
..............................L................................................L
...........uuuuuuuuuuuuuuuuuuuL................................................L
..............................L................................................L
...........uuuuuuuuuuuuuuuuuuuL................................................L
..............................L................................................L
...........uuuuuuuuuuuuuuuuuuuL................................................L
..............................LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
APPPPQQQQA....................L.........................................cuuuuuc
── legend ──
.  default
L  fg=border -- rings and rules
k  fg=accent -- icons, checks and scroll thumbs
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
c  fg=surface -- the caps of a raised control, in its fill
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
```

```wireframe 40x15 id=preview-sheet-40
│ Inspector
├───────────────────────────────────────
│ replica 30: healthy                  │
│ replica 31: healthy                  │
│ replica 32: healthy                  │
│ replica 33: healthy                  │
│ replica 34: healthy                  │
│ replica 35: healthy                  │
│ replica 36: healthy                  │
│ replica 37: healthy                  │
│ replica 38: healthy                  █
│ replica 39: healthy                  █
│ replica 40: healthy                  █
├───────────────────────────────────────
│                               ▐Apply▌
```

### preview-in-place

The dialog of [center](#center) drawn where the view stands and not in the layer. It is the same card with no page behind it.

```wireframe 40x5 id=preview-in-place-40
╭─ ⌫ Remove 3 notes?  in acme-api ─ ✘ ─╮
│ This can't be undone.                │
├──────────────────────────────────────┤
│             Cancel  esc  ▐Delete  ⏎▌ │
╰──────────────────────────────────────╯
```

### A layer over a layer

Only the topmost layer is alive: the card under it goes to `disabled` with the page. Escape or a press outside closes the small card and leaves the large one.

```wireframe 80x15 id=nested-80
Settings  acme-api

Name      ╭─ Edit service ─────────────────────────────────────── ✘ ─╮
          │ Name      api-gateway                                    │
Region    │                                                          │
          │ Region  ╭─ Discard changes? ───────────────────╮         │
Owner     │         │ 2 fields changed.                    │         │
          │         ├──────────────────────────────────────┤         │
Timeout   │         │              Keep  esc  ▐Discard  ⏎▌ │         │
          │         ╰──────────────────────────────────────╯         │
Notify    ├──────────────────────────────────────────────────────────┤
          │                                  Cancel  esc  ▐Apply  ⏎▌ │
Log level ╰──────────────────────────────────────────────────────────╯

▐Save  ⌃s▌   Discard
```

```text
── chars ──
Settings  acme-api

Name      ╭─ Edit service ─────────────────────────────────────── ✘ ─╮
          │ Name      api-gateway                                    │
Region    │                                                          │
          │ Region  ╭─ Discard changes? ───────────────────╮         │
Owner     │         │ 2 fields changed.                    │         │
          │         ├──────────────────────────────────────┤         │
Timeout   │         │              Keep  esc  ▐Discard  ⏎▌ │         │
          │         ╰──────────────────────────────────────╯         │
Notify    ├──────────────────────────────────────────────────────────┤
          │                                  Cancel  esc  ▐Apply  ⏎▌ │
Log level ╰──────────────────────────────────────────────────────────╯

▐Save  ⌃s▌   Discard
── style ──
DDDDDDDD..DDDDDDDD

DDDD......DD.DDDD.DDDDDDD.DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD.D.DD
..........D.DDDD......DDDDDDDDDDD....................................D
DDDDDD....D..........................................................D
..........D.DDDDDD..LL.bbbbbbb.bbbbbbbb.LLLLLLLLLLLLLLLLLLLL.........D
DDDDD.....D.........L......................................L.........D
..........D.........LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL.........D
DDDDDDD...D.........L....................ddd..jJJJJJJJJJJj.L.........D
..........D.........LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL.........D
DDDDDD....DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
..........D..................................DDDDDD..DDD..DDDDDD..DD.D
DDD.DDDDD.DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD

DDDDD..DDD...DDDDDDD
── legend ──
.  default
L  fg=border -- rings and rules
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
j  fg=faint(destructive) -- the caps of a danger button
J  fg=destructive bg=faint(destructive) -- a danger button
D  fg=disabled -- the page behind a modal layer
```

## ASCII

The ring is `+-|`, a button's caps are `[ ]`, the close button is `x`, the keys are words. Icons with no ASCII form go with their space.

```wireframe 80x15 id=ascii-80
Settings  acme-api

Name        acme-api

Region      eu-west-1            v
                    +- Remove 3 notes?  in acme-api --- x -+
Owner       platform| This can't be undone.                |
                    +--------------------------------------+
Timeout     30 s    |         Cancel  esc  [Delete  enter] |
                    +--------------------------------------+
Notify      #deploys             v

Log level   info                 v

[Save  ctrl-s]   Discard
```

```text
── chars ──
Settings  acme-api

Name        acme-api

Region      eu-west-1            v
                    +- Remove 3 notes?  in acme-api --- x -+
Owner       platform| This can't be undone.                |
                    +--------------------------------------+
Timeout     30 s    |         Cancel  esc  [Delete  enter] |
                    +--------------------------------------+
Notify      #deploys             v

Log level   info                 v

[Save  ctrl-s]   Discard
── style ──
DDDDDDDD..DDDDDDDD

DDDD........DDDDDDDD

DDDDDD......DDDDDDDDD............D
....................LL.bbbbbb.b.bbbbbb..dd.dddddddd.LLL.d.LL
DDDDD.......DDDDDDDDL.dddd.ddddd.dd.ddddddd................L
....................LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
DDDDDDD.....DD.D....L.................ddd..jJJJJJJJJJJJJJj.L
....................LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
DDDDDD......DDDDDDDD.............D

DDD.DDDDD...DDDD.................D

DDDDD..DDDDDDD...DDDDDDD
── legend ──
.  default
L  fg=border -- rings and rules
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
j  fg=faint(destructive) -- the caps of a danger button
J  fg=destructive bg=faint(destructive) -- a danger button
D  fg=disabled -- the page behind a modal layer
```

```wireframe 40x15 id=ascii-40
Settings  acme-api

Name        acme-api

Region      eu-west-1            v
+- Remove 3 notes?  in acme-api --- x -+
| This can't be undone.                |
+--------------------------------------+
|         Cancel  esc  [Delete  enter] |
+--------------------------------------+
Notify      #deploys             v

Log level   info                 v

[Save  ctrl-s]   Discard
```

## Without colour

The same cells as [center](#center). The page behind is `dim`, its fields with the `│` edges they have [without colour](input.md#degradation), the title bold, `Delete` keeps its caps and is reverse video. A terminal with neither colour nor dim shows the ring as the only edge, which is why every layer has one.

```wireframe 80x15 id=mono-80
Settings  acme-api

Name       │acme-api              │

Region     │eu-west-1            ▾│
                    ╭─ ⌫ Remove 3 notes?  in acme-api ─ ✘ ─╮
Owner      │platform│ This can't be undone.                │
                    ├──────────────────────────────────────┤
Timeout    │30 s    │             Cancel  esc  ▐Delete  ⏎▌ │
                    ╰──────────────────────────────────────╯
Notify     │#deploys             ▾│

Log level  │info                 ▾│

▐Save  ⌃s▌   Discard
```

```text
── chars ──
Settings  acme-api

Name       │acme-api              │

Region     │eu-west-1            ▾│
                    ╭─ ⌫ Remove 3 notes?  in acme-api ─ ✘ ─╮
Owner      │platform│ This can't be undone.                │
                    ├──────────────────────────────────────┤
Timeout    │30 s    │             Cancel  esc  ▐Delete  ⏎▌ │
                    ╰──────────────────────────────────────╯
Notify     │#deploys             ▾│

Log level  │info                 ▾│

▐Save  ⌃s▌   Discard
── style ──
qqqqqqqq..qqqqqqqq

qqqq.......qqqqqqqqq..............q

qqqqqq.....qqqqqqqqqq............qq
.........................KKKKKK.K.KKKKKK
qqqqq......qqqqqqqqq

qqqqqqq....qqq.q................................ZZZZZZZZZ

qqqqqq.....qqqqqqqqq.............qq

qqq.qqqqq..qqqqq.................qq

qqqqq..qqq...qqqqqqq
── legend ──
.  default
K  bold -- the title, a match, or the edges of a focused field
q  dim -- a page behind a modal layer, or a disabled row
Z  reverse -- the current row after its bar, or a raised button
```

## Key table

These rows hold while the overlay has focus. Its children come first: a field in the card takes the keys a field takes.

| Key                         | Precondition                                           | Effect                                                                                    | Consumed |
| --------------------------- | ------------------------------------------------------ | ----------------------------------------------------------------------------------------- | -------- |
| Escape                      | the overlay is topmost and no button in it shows `esc` | closes it: `action` with the id `close`; focus goes back                                  | yes      |
| a key shown on a button     | an enabled button in the overlay shows it              | runs that button, as a press on it does                                                   | yes      |
| Tab, Shift-Tab              | modal                                                  | next or previous child that takes focus, round and round inside the card                  | yes      |
| Tab, Shift-Tab              | not modal                                              | moves on through the page: the card stands after the control it is anchored to, else last | yes      |
| ↑, ↓, PgUp, PgDn, Home, End | no child uses them and the body scrolls                | scrolls the body by a row, by a page, or to an end                                        | yes      |
| ↑, ↓, Enter, Tab            | at a caret                                             | go to the list in the card; Enter and Tab choose the current row                          | yes      |
| any other key               | modal                                                  | nothing                                                                                   | yes      |
| any other key               | not modal, or at a caret                               | goes on to the page or to the field                                                       | no       |
| Ctrl-C                      | always                                                 | the program's own                                                                         | no       |

When it opens, focus goes to the first child that takes it. A card with only buttons, such as the dialog above, has none, since [a button never takes focus](button.md); the card itself then has the keys, so `esc` and `⏎` work at once.

## Mouse table

Regions are the callouts of `center-80`.

| Event      | Region      | Precondition                  | Effect                                                             | Consumed |
| ---------- | ----------- | ----------------------------- | ------------------------------------------------------------------ | -------- |
| click      | Foot        | on an enabled button          | runs it when the button is let go on it                            | yes      |
| click      | End control | always                        | runs the program's button                                          | yes      |
| click      | Body        | on a child that takes presses | the child's own; it takes focus                                    | yes      |
| click      | Card        | on nothing that takes presses | nothing; the overlay stays open                                    | yes      |
| click      | Outside     | modal                         | closes it: `action` with the id `close`; the press goes no further | yes      |
| click      | Outside     | not modal                     | goes to the page, which takes focus; the overlay stays open        | no       |
| wheel-up   | Body        | scrolled down                 | scrolls the body up                                                | yes      |
| wheel-down | Body        | more below                    | scrolls the body down                                              | yes      |
| wheel-down | Outside     | modal                         | nothing                                                            | yes      |
| move       | Page behind | modal                         | no control lights up                                               | yes      |

### Touch

A tap is a press and its release in one cell, or in a cell beside it when that cell is blank ([Button](button.md)). A finger that moves over the body scrolls it. The foot's buttons are one row high and stand two cells apart, so a tap between two of them runs neither. On a phone a card covers the width, so "outside" is the rows above and below it; a card that covers the whole window has no outside, and needs a close button or a Cancel button.

## What it reports

One event of its own: `action` with the id `close`, sent once when Escape or a press outside closes it, before focus goes back. Everything else comes from its children. Scrolling and resizing are not reported.

## State model

| State                | Owner   | Type                     | Reset or clamp rule                                              |
| -------------------- | ------- | ------------------------ | ---------------------------------------------------------------- |
| shown                | program | the node is in the layer | a close by the person holds until the node leaves and comes back |
| closed by the person | kind    | `Bool`                   | reset when the node leaves                                       |
| focus to give back   | runtime | view id                  | taken on open, used on close, dropped when that view is gone     |
| body offset          | kind    | rows                     | 0 on open; clamped when the content or the window changes        |
| place                | kind    | `Rect`                   | worked out again on every update                                 |

## Colour

| Part                      | Role                            |
| ------------------------- | ------------------------------- |
| ring, rules               | `border`                        |
| inside                    | the terminal's background       |
| title                     | `primary` bold                  |
| icon                      | its default role, else `accent` |
| meta, close button        | `secondary`                     |
| scroll thumb              | `accent`                        |
| page behind a modal layer | `disabled`, no fills            |

## Degradation

- ASCII and no colour: drawn above.
- No motion: a layer appears and goes in one frame in every mode. The reference's pop, slide and fade need part cells.
- The reference draws a grabber bar on a drawer. It is left out: a drawer is not dragged, and a bar that looks draggable would lie.
- Fewer than 5 rows for a card with a foot: the rules go first, then the head's own row in a side sheet, so a button and one body row always show.

## Open questions

- **The page behind a modal layer.** It turns `disabled`. The alternative is to leave it as it was, so only the ring and the missing focus say that it is off.
- **A press outside a modal dialog.** It closes the dialog, one rule for every layer. The alternative is the reference's: the press does nothing, and a dialog closes by Escape or its buttons only.
- **Shadow.** None. The alternative is a `surface` shadow one cell right and below.
