---
kind: view
status: implemented
wire: overlay
swift: Overlay
page: Chrome
group: chrome
milestone: 3
cells: drawn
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

A card that floats over the page, titled and with its buttons below. It can sit by the control it belongs to, stand in the middle as a dialog, or slide in from a side or the bottom.

TSP reference: `elements/chrome.md#overlay`.

This page also holds what every layer shares: [who has the keys](#the-layer-rule), [where a layer opens](#placement) and [how it looks over the page](#over-the-page). [SearchPanel](picker.md), [Menu](menu.md), the menu of a [Picker](../widgets/picker.md), [Date](date.md), [Toast](toast.md) and the open menus of [MenuBar](menubar.md) follow them.

## Presenting

A program presents an overlay with a binding: `isPresented:` opens it while the value is `true`, and `item:` while there is an `Identifiable` value, from which it takes its title and views. Another item is another card. When the person closes it the binding is set back, then `onDismiss` runs. An overlay with no binding is open while it is in the tree; `onDismiss` lets the person close it, and it stays closed until it leaves the tree. One with neither cannot be closed by the person: it has no `esc`, and Escape and a press outside do nothing to it. One with no title, icon or meta whose slots hold no view is not presented.

It is modal unless `modal(false)` says otherwise.

## The layer rule

1. **Opening takes focus, closing gives it back.** The view that had focus gets it again when the layer closes. If that view is gone, focus starts where the page's default focus is.
2. **The topmost layer has every key but Ctrl-C.** A key it does not use does nothing; it never reaches the page. Tab and Shift-Tab stay inside the layer.
3. **Escape closes the topmost layer, and only that one.** A layer opened from a layer closes first. A button in the layer that shows `esc` runs its own action instead, and the layer closes when the program takes it away.
4. **A press outside closes the topmost layer and goes no further.** What was under the press does not act, so a press that closes a menu never also saves the form. The wheel outside does nothing.
5. **A person can close every layer the program lets them close.** The kind stops drawing it at once and tells the program. A binding set back to `true` opens it again; with no binding it stays closed until it leaves the tree.

A kind departs from the rule, or from [the placement](#placement), only here:

| Kind                        | Departure                                                                                                                                                                                 | Why                                                           |
| --------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------- |
| Overlay with `modal: false` | The page stays live. A press outside goes to the page and moves focus there, and the overlay stays open; Escape closes it only while it has focus                                         | The person works on both: a list beside its inspector         |
| Overlay at a caret          | Focus stays in the field. The card takes ↑, ↓, Enter, Tab and Escape, and PgUp and PgDn when a view in it pages; every other key goes to the field. A press outside closes it and goes on | The person is still typing                                    |
| Menu, Picker, SearchPanel   | None                                                                                                                                                                                      |                                                               |
| Date                        | With room neither below nor above, its calendar is not cut shorter: it lies over its field, whole, moved up until its last row is in the window                                           | Every week stays in reach of a finger, with nothing to scroll |
| Toast                       | Takes no focus and only its button's key. Presses beside it reach the page; a press on it takes it down                                                                                   | It must never interrupt                                       |

## Placement

A layer beside a control opens where it fits, in this order. Cells are measured against the window, or against the terminal's visible rows inline.

1. **Below**, on the row after the control, its left edge on the control's first cell. A layer that asks for `above` tries above first.
2. **Moved left** until its right edge is in the window. It never moves past column 0.
3. **Above**, its last row on the row before the control, if the space underneath cannot hold it and the space over the control is greater.
4. **Shorter**, on the side with more room, when it fits on neither. The body scrolls and the head and foot stay; the smallest is one body row.
5. **Closed** when the control is scrolled away or gone, and the program is told, as when a person closes it. (owner to weigh) The alternative keeps the layer open, not drawn, until the control returns; a menu, a picker or a calendar would then still take keys unseen.
6. **Beside an item** of the layer it opens from, as a submenu is: right of the item, else left of it, else above or below it on the side with more room, so the item stays in sight. Beside it, it moves up as far as it takes to fit.

The window's width bounds every layer: at 40 columns every size below is the full width. It is placed again after every resize and every update, so it follows its control.

## Over the page

- **Edge.** A rounded ring in `border`, or one rule on the open side of a sheet or a drawer that touches the window's edge. A side sheet as wide as the window has no open side, so it draws no side rule: its content starts in that column, and the rule under its head runs the whole width. A column of page beside it brings the side rule back. A drawer as tall as the window drops its top rule in the same way when it has no head; a head is set into that rule, which then stays. A sheet drawn in the page rather than as a layer keeps its rule at any width, and an inset sheet that covers the window keeps its whole ring.

- **Inside.** The terminal's own background, so text in a layer reads as it does on the page.

- **Shadow.** None. A cell can only darken what it covers, which on a light theme looks like dirt and on a dark one is not seen.

- **Page behind a layer that is not modal.** Unchanged, up to the ring.

- **Page behind a modal layer.** Every glyph stays in place in `disabled`, with no fills and no motion, but for the ends and the weight below. The page can still be read, and only the layer looks alive.

- **Ends of a fill behind a modal layer.** A half block that ends a fill goes with the fill, or it would stand alone as a bright bar. Its cell stays, so nothing moves:

  | End of                                                                                                                                           | Behind a modal layer | Why                                                                    |
  | ------------------------------------------------------------------------------------------------------------------------------------------------ | -------------------- | ---------------------------------------------------------------------- |
  | a button, whatever its variant or palette, in a table cell too                                                                                   | `[` `]`              | a row of buttons agrees, and a disabled one is not the only one marked |
  | a badge, a chip, a large avatar                                                                                                                  | blank                | the text still says what it is                                         |
  | a switch box, on or off                                                                                                                          | `[` `]`              | without them an off box is not there                                   |
  | the one chosen of several: a segment of a toggle or a picker, a tab, a page, a calendar day, a SearchPanel's tab, filter and row chip that is on | `[` `]`              | without them nothing tells which                                       |

  A SearchPanel's focused tab or filter loses its bars the same way, to brackets where it is chosen and to blanks where it is not. The layer takes the focus, so a field has no focus bars there; a picker's menu the program holds open loses them to blanks. A `quiet` button has no ends, so it gets none. A half block the program writes as text is its own and stays, and so does a cut mark. (owner to weigh) The alternative brackets only a button that has no fill to tell it by, and gives a menubar title, a breadcrumb and a chip in a table brackets too. The bars that mark a current row or a chosen calendar preset stay behind a modal layer: they mark a choice and end no fill.

- **A pressed toggle behind a modal layer** keeps its label in bold, since its fill was its only sign and every button now ends in brackets. (owner to weigh) A terminal that shows only one of bold and dim draws it, without colour, like any other button. The alternative is a pair of ends of its own.

## Anatomy

The look is a style, set by `.overlayStyle(_:)` on one overlay or on every overlay in a view. The default, `.automatic`, lies flush against its edge and sends no `variant`; `.edge` and `.inset` send their own names. It changes nothing about an overlay that is not docked.

- **Head**: set into the top edge as [Card](card.md) sets it: icon, title in bold, `meta` in `secondary`, and the `end` control at the right. A sheet at a side edge has no top edge, so its head is a row over a rule. An overlay with no `head` and no `end` has a plain edge. When the head is short of room `meta` goes first, then the title is cut with `…`; the `end` control always stays.
- **Way out**: an overlay that can be closed, with a head, nothing at its `end` and no button in sight that shows `esc` shows `esc` closing off its head, in `secondary`, on the first frame and whenever its buttons change. A press on it closes the overlay; it is no focus stop, is underlined under the pointer, and is in the tree as a button named `Close`. A cut title keeps it. An overlay with no head has none.
- **Body**: the children, one cell in from the ring. When it is taller than the card it scrolls, and the thumb replaces part of the right edge, so scrolling takes no column.
- **Foot**: under a rule, never scrolled. An `HStack` of buttons at the right end, the main one last. [Button](button.md) draws them; each shows its key.

## Sizing

| Proposal   | Result                                                           | Rule                                                             |
| ---------- | ---------------------------------------------------------------- | ---------------------------------------------------------------- |
| `sm`       | 40 columns                                                       | What a popup anchored to a control or the caret gets unless told |
| `md`       | 60 columns; a side sheet 50; a drawer half the rows              | The default elsewhere                                            |
| `lg`       | 90 columns; a side sheet 70; a drawer three quarters of the rows | At 80 columns a card is the full 80                              |
| `full`     | The whole window, ring on its outermost cells                    | Docked, it reads as `md`                                         |
| A fraction | That part of the window, rounded                                 | Columns, or a drawer's rows                                      |
| Height     | The content's rows, at most the window's                         | A side sheet is always the full height                           |
| 34 columns | Everything is 34 columns wide                                    | A foot that does not fit drops its keys, stacks, wraps a label   |

A side sheet leaves four columns of the page in sight while the window is wider than 60; at 60 and below it covers the window. An inset one stands clear from 61, with its margin on top of the four.

## States

Every state lies over one page, a settings form, so the edge and what stays visible can be judged. At 40 columns the card fills the window from side to side. The style fences are given where a drawing shows a style for the first time.

### center

A modal dialog, `sm`, in the middle of the window.

```wireframe 80x15 id=center-80
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾
                    ╭─ ⌫ Remove 3 notes?  in vale-api ─ ✘ ─╮
       Owner   platf│ They can't come back.                │
                    ├──────────────────────────────────────┤
     Timeout   30 s │             Cancel  esc  ▐Delete  ⏎▌ │
                    ╰──────────────────────────────────────╯
      Notify   #deploys                                                       ▾

   Log level   info                                                           ▾

[Save  ⌃s]   Discard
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
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾
                    ╭─ ⌫ Remove 3 notes?  in vale-api ─ ✘ ─╮
       Owner   platf│ They can't come back.                │
                    ├──────────────────────────────────────┤
     Timeout   30 s │             Cancel  esc  ▐Delete  ⏎▌ │
                    ╰──────────────────────────────────────╯
      Notify   #deploys                                                       ▾

   Log level   info                                                           ▾

[Save  ⌃s]   Discard
── style ──
DDDDDDDD..DDDDDDDD

........DDDD...DDDDDDDD

......DDDDDD...DDDDDDDDD......................................................D
....................LL.k.bbbbbb.b.bbbbbb..dd.dddddddd.L.k.LL
.......DDDDD...DDDDDL.dddd.ddddd.dddd.ddddd................L
....................LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
.....DDDDDDD...DD.D.L.....................ddd..jJJJJJJJJJj.L
....................LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
......DDDDDD...DDDDDDDD.......................................................D

...DDD.DDDDD...DDDD...........................................................D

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
Settings  vale-api

        Name   vale-api

      Region   eu-west-1              ▾
╭─ ⌫ Remove 3 notes?  in vale-api ─ ✘ ─╮
│ They can't come back.                │
├──────────────────────────────────────┤
│             Cancel  esc  ▐Delete  ⏎▌ │
╰──────────────────────────────────────╯
      Notify   #deploys               ▾

   Log level   info                   ▾

[Save  ⌃s]   Discard
```

```text
── chars ──
Settings  vale-api

        Name   vale-api

      Region   eu-west-1              ▾
╭─ ⌫ Remove 3 notes?  in vale-api ─ ✘ ─╮
│ They can't come back.                │
├──────────────────────────────────────┤
│             Cancel  esc  ▐Delete  ⏎▌ │
╰──────────────────────────────────────╯
      Notify   #deploys               ▾

   Log level   info                   ▾

[Save  ⌃s]   Discard
── style ──
DDDDDDDD..DDDDDDDD

........DDDD...DDDDDDDD

......DDDDDD...DDDDDDDDD..............D
LL.k.bbbbbb.b.bbbbbb..dd.dddddddd.L.k.LL
L.dddd.ddddd.dddd.ddddd................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.....................ddd..jJJJJJJJJJj.L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
......DDDDDD...DDDDDDDD...............D

...DDD.DDDDD...DDDD...................D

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
Settings  vale-api

        Name   vale-api

      Region   eu-west-1        ▾
╭─ ⌫ Remove 3 notes? ──────── ✘ ─╮
│ They can't come back.          │
├────────────────────────────────┤
│       Cancel  esc  ▐Delete  ⏎▌ │
╰────────────────────────────────╯
      Notify   #deploys         ▾

   Log level   info             ▾

[Save  ⌃s]   Discard
```

### size

`sm`, then `md`, `lg` and `full`. None is modal, so the page keeps its colours.

```wireframe 80x11 id=size-small-80
Settings  vale-api

        Name   vale-api

      Region   eu-we╭─ Small ──────────────────────── esc ─╮                  ▾
                    │ 320 px wide                          │
       Owner   platf╰──────────────────────────────────────╯

     Timeout   30 s

▐Save  ⌃s▌   Discard
```

```wireframe 80x11 id=size-medium-80
Settings  vale-api

        Name   vale-api

      Regi╭─ Medium ─────────────────────────────────────────── esc ─╮        ▾
          │ 480 px wide                                              │
       Own╰──────────────────────────────────────────────────────────╯

     Timeout   30 s

▐Save  ⌃s▌   Discard
```

```text
── chars ──
Settings  vale-api

        Name   vale-api

      Regi╭─ Medium ─────────────────────────────────────────── esc ─╮        ▾
          │ 480 px wide                                              │
       Own╰──────────────────────────────────────────────────────────╯

     Timeout   30 s

▐Save  ⌃s▌   Discard
── style ──
bbbbbbbb..dddddddd

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..........LL.bbbbbb.LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL.ddd.LLuuuuuuuuvu
..........L..........................................................L
..........LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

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

```wireframe 80x11 id=size-large-80
Settings  vale-api

        Name   vale-api

╭─ Large ──────────────────────────────────────────────────────────────── esc ─╮
│ 600 px wide                                                                  │
╰──────────────────────────────────────────────────────────────────────────────╯

     Timeout   30 s

▐Save  ⌃s▌   Discard
```

```wireframe 80x11 id=size-full-80
╭─ Full ───────────────────────────────────────────────────────────────── esc ─╮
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
Settings  vale-api

        Name   vale-api

╭─ Medium ─────────────────────── esc ─╮
│ 480 px wide                          │
╰──────────────────────────────────────╯

     Timeout   30 s

▐Save  ⌃s▌   Discard
```

```wireframe 40x11 id=size-full-40
╭─ Full ───────────────────────── esc ─╮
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

On the top and bottom anchors the card keeps one row clear of that edge or of what `safeAreaInset` holds there, the dock at the bottom.

#### top

In these four the card takes focus as it opens ([rule 1](#the-layer-rule)), so the editor shows no cursor.

```wireframe 80x15 id=anchor-top-80
Settings  vale-api
                    ╭─ Top ────────────────────────── esc ─╮
        Name   vale-│ 24 px from the top                   │
                    ╰──────────────────────────────────────╯
      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys                                                       ▾

   Log level   info                                                           ▾
────────────────────────────────────────────────────────────────────────────────
> /re
```

```wireframe 40x15 id=anchor-top-40
Settings  vale-api
╭─ Top ────────────────────────── esc ─╮
│ 24 px from the top                   │
╰──────────────────────────────────────╯
      Region   eu-west-1              ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys               ▾

   Log level   info                   ▾
────────────────────────────────────────
> /re
```

#### bottom

```wireframe 80x15 id=anchor-bottom-80
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout   30 s
          ╭─ Bottom ─────────────────────────────────────────── esc ─╮
      Noti│ 12 px from the bottom                                    │        ▾
          ╰──────────────────────────────────────────────────────────╯
   Log level   info                                                           ▾
────────────────────────────────────────────────────────────────────────────────
> /re
```

```wireframe 40x15 id=anchor-bottom-40
Settings  vale-api

        Name   vale-api

      Region   eu-west-1              ▾

       Owner   platform

     Timeout   30 s
╭─ Bottom ─────────────────────── esc ─╮
│ 12 px from the bottom                │
╰──────────────────────────────────────╯
   Log level   info                   ▾
────────────────────────────────────────
> /re
```

#### above a node

The target is the Timeout field, `r8 c14-c79`. Having no head, the card shows an unbroken top edge. At 40 columns the card has moved left to column 0.

```wireframe 80x15 id=anchor-above-80
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾
              ╭──────────────────────────────────────╮
       Owner  │ above the target                     │
              ╰──────────────────────────────────────╯
     Timeout   30 s

      Notify   #deploys                                                       ▾

   Log level   info                                                           ▾
────────────────────────────────────────────────────────────────────────────────
> /re
```

```wireframe 40x15 id=anchor-above-40
Settings  vale-api

        Name   vale-api

      Region   eu-west-1              ▾
╭──────────────────────────────────────╮
│ above the target                     │
╰──────────────────────────────────────╯
     Timeout   30 s

      Notify   #deploys               ▾

   Log level   info                   ▾
────────────────────────────────────────
> /re
```

#### below a node

```wireframe 80x15 id=anchor-below-80
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout   30 s
              ╭─ Below ──────────────────────── esc ─╮
      Notify  │ below the target                     │                        ▾
              ╰──────────────────────────────────────╯
   Log level   info                                                           ▾
────────────────────────────────────────────────────────────────────────────────
> /re
```

```wireframe 40x15 id=anchor-below-40
Settings  vale-api

        Name   vale-api

      Region   eu-west-1              ▾

       Owner   platform

     Timeout   30 s
╭─ Below ──────────────────────── esc ─╮
│ below the target                     │
╰──────────────────────────────────────╯
   Log level   info                   ▾
────────────────────────────────────────
> /re
```

#### at a caret

The editor is on the last row, so the card opens above it. Its rows are a [List](list.md); their text starts under the typed text where there is room. The caret stays in the editor.

```wireframe 80x15 id=anchor-caret-80
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout   30 s
╭──────────────────────────────────────╮
│▌ /recipe  look up a saved recipe     │                                      ▾
│  /resize  shrink the chosen photo    │
│  /remind  ping the next guest        │                                      ▾
╰──────────────────────────────────────╯────────────────────────────────────────
> /re▏
```

```text
── chars ──
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout   30 s
╭──────────────────────────────────────╮
│▌ /recipe  look up a saved recipe     │                                      ▾
│  /resize  shrink the chosen photo    │
│  /remind  ping the next guest        │                                      ▾
╰──────────────────────────────────────╯────────────────────────────────────────
> /re▏
── style ──
bbbbbbbb..dddddddd

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
LkSSSSSSSSSSTTTTTTTTTTTTTTTTTTTTTTSSSSSLuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu
L...........dddddd.ddd.dddddd.ddddd....L
L...........dddd.ddd.dddd.ddddd........Luuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
k....C
── legend ──
.  default
L  fg=border -- rings and rules
k  fg=accent -- icons, checks, scroll thumbs and the selection bar
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
C  fg=focus -- the caret, a stand-in for the terminal's own cursor
```

```wireframe 40x15 id=anchor-caret-40
Settings  vale-api

        Name   vale-api

      Region   eu-west-1              ▾

       Owner   platform

     Timeout   30 s
╭──────────────────────────────────────╮
│▌ /recipe  look up a saved recipe     │
│  /resize  shrink the chosen photo    │
│  /remind  ping the next guest        │
╰──────────────────────────────────────╯
> /re▏
```

### sheet

#### right, modal

`lg`. The page keeps its first ten columns at 80.

```wireframe 80x15 id=sheet-right-80
Settings  │ Inspector                                                         ✘
          ├─────────────────────────────────────────────────────────────────────
        Na│ service   booking-api
          │ replicas  3
      Regi│
          │
       Own│
          │
     Timeo│
          │
      Noti│
          │
   Log lev│
          ├─────────────────────────────────────────────────────────────────────
[Save  ⌃s]│                                             Cancel  esc  ▐Apply  ⏎▌
```

```text
── chars ──
Settings  │ Inspector                                                         ✘
          ├─────────────────────────────────────────────────────────────────────
        Na│ service   booking-api
          │ replicas  3
      Regi│
          │
       Own│
          │
     Timeo│
          │
      Noti│
          │
   Log lev│
          ├─────────────────────────────────────────────────────────────────────
[Save  ⌃s]│                                             Cancel  esc  ▐Apply  ⏎▌
── style ──
DDDDDDDD..L.bbbbbbbbb.........................................................A
..........LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
........DDL.ddddddd
..........L.dddddddd
......DDDDL
..........L
.......DDDL
..........L
.....DDDDDL
..........L
......DDDDL
..........L
...DDD.DDDL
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
 Inspector                            ✘
────────────────────────────────────────
 service   booking-api
 replicas  3









────────────────────────────────────────
                Cancel  esc  ▐Apply  ⏎▌
```

#### left, not modal

`sm`. The form beside it still takes keys and presses.

```wireframe 80x15 id=sheet-left-80
 ≡ Services                          ✘ │
───────────────────────────────────────┤
 booking-api  4                        │
 billing      2                        │
                                       │                                      ▾
                                       │
                                       │
                                       │
                                       │
                                       │
                                       │                                      ▾
                                       │
                                       │                                      ▾
                                       │
                                       │
```

```text
── chars ──
 ≡ Services                          ✘ │
───────────────────────────────────────┤
 booking-api  4                        │
 billing      2                        │
                                       │                                      ▾
                                       │
                                       │
                                       │
                                       │
                                       │
                                       │                                      ▾
                                       │
                                       │                                      ▾
                                       │
                                       │
── style ──
.k.bbbbbbbb..........................k.L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
.bbbbbbbbbbb..d........................Luuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu
.......................................L
.......................................Luuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu
.......................................L
.......................................Luuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu
.......................................L
.......................................Luuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu
.......................................L
.......................................Luuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu
.......................................L
.......................................Luuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu
.......................................L
.......................................L
── legend ──
.  default
L  fg=border -- rings and rules
k  fg=accent -- icons, checks and scroll thumbs
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
```

```wireframe 40x15 id=sheet-left-40
 ≡ Services                           ✘
────────────────────────────────────────
 booking-api  4
 billing      2











```

#### bottom, not modal

A drawer of 0.55 of the rows. Its top edge is a rule across the window. Over a dock its last row is the one above the dock. A side sheet covers the dock, being as tall as the window.

```wireframe 80x15 id=sheet-bottom-80
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform
── Logs  booking-api ────────────────────────────────────────────────────── ✘ ──
 GET /health  200
 GET /search  503





```

```text
── chars ──
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform
── Logs  booking-api ────────────────────────────────────────────────────── ✘ ──
 GET /health  200
 GET /search  503





── style ──
bbbbbbbb..dddddddd

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu
LL.bbbb..ddddddddddd.LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL.k.LL
.ddd.ddddddd..ggg
.ddd.ddddddd..eee





── legend ──
.  default
L  fg=border -- rings and rules
k  fg=accent -- icons, checks and scroll thumbs
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
e  fg=error -- the error tone
g  fg=success -- the success tone
```

```wireframe 40x15 id=sheet-bottom-40
Settings  vale-api

        Name   vale-api

      Region   eu-west-1              ▾

       Owner   platform
── Logs  booking-api ────────────── ✘ ──
 GET /health  200
 GET /search  503





```

#### inset, right

0.4 of the columns, one cell clear of every edge and with a full ring. At 60 columns and below there is no room to stand clear, so it covers the window.

```wireframe 80x15 id=sheet-inset-80
Settings  vale-api
                                               ╭─ Inset sheet ────────── esc ─╮
        Name   vale-api                        │ sits 8 px from every edge    │
                                               │                              │
      Region   eu-west-1                       │                              │
                                               │                              │
       Owner   platform                        │                              │
                                               │                              │
     Timeout   30 s                            │                              │
                                               │                              │
      Notify   #deploys                        │                              │
                                               ├──────────────────────────────┤
   Log level   info                            │                      ▐Apply▌ │
                                               ╰──────────────────────────────╯
▐Save  ⌃s▌   Discard
```

```text
── chars ──
Settings  vale-api
                                               ╭─ Inset sheet ────────── esc ─╮
        Name   vale-api                        │ sits 8 px from every edge    │
                                               │                              │
      Region   eu-west-1                       │                              │
                                               │                              │
       Owner   platform                        │                              │
                                               │                              │
     Timeout   30 s                            │                              │
                                               │                              │
      Notify   #deploys                        │                              │
                                               ├──────────────────────────────┤
   Log level   info                            │                      ▐Apply▌ │
                                               ╰──────────────────────────────╯
▐Save  ⌃s▌   Discard
── style ──
bbbbbbbb..dddddddd
...............................................LL.bbbbb.bbbbb.LLLLLLLLLL.ddd.LL
..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuL..............................Lu
...............................................L..............................L
..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuL..............................Lu
...............................................L..............................L
..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuL..............................Lu
...............................................L..............................L
..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuL..............................Lu
...............................................L..............................L
..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuL..............................Lu
...............................................LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuL......................APPPPPA.Lu
...............................................LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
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

```wireframe 40x15 id=sheet-inset-40
╭─ Inset sheet ────────────────── esc ─╮
│ hangs clear of edges                 │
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
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout   30 s
 ╭─ ↻ Restart vale-api? ──────────────────────────────────────────────────────╮
 │ Running requests end.                                                      │
 ├────────────────────────────────────────────────────────────────────────────┤
 │                                                  Cancel  esc  ▐Restart  ⏎▌ │
 ╰────────────────────────────────────────────────────────────────────────────╯
[Save  ⌃s]   Discard
```

```text
── chars ──
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout   30 s
 ╭─ ↻ Restart vale-api? ──────────────────────────────────────────────────────╮
 │ Running requests end.                                                      │
 ├────────────────────────────────────────────────────────────────────────────┤
 │                                                  Cancel  esc  ▐Restart  ⏎▌ │
 ╰────────────────────────────────────────────────────────────────────────────╯
[Save  ⌃s]   Discard
── style ──
DDDDDDDD..DDDDDDDD

........DDDD...DDDDDDDD

......DDDDDD...DDDDDDDDD......................................................D

.......DDDDD...DDDDDDDD

.....DDDDDDD...DD.D
.LL.k.bbbbbbb.bbbbbbbbb.LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
.L............................................................................L
.LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
.L..........................................................ddd..jJJJJJJJJJJj.L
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
Settings  vale-api

        Name   vale-api

      Region   eu-west-1              ▾

       Owner   platform

     Timeout   30 s

╭─ ↻ Restart vale-api? ────────────────╮
│ Running requests end.                │
├──────────────────────────────────────┤
│            Cancel  esc  ▐Restart  ⏎▌ │
╰──────────────────────────────────────╯
```

### preview-sheet

A body of forty lines. The head and the foot stay; the body scrolls between them, and the thumb stands on the window's last column.

```wireframe 80x15 id=preview-sheet-80
Settings  vale-api            │ Inspector                                   esc
                              ├─────────────────────────────────────────────────
        Name   vale-api       │ replica 1: healthy                             █
                              │ replica 2: healthy                             █
      Region   eu-west-1      │ replica 3: healthy                             █
                              │ replica 4: healthy                             │
       Owner   platform       │ replica 5: healthy                             │
                              │ replica 6: healthy                             │
     Timeout   30 s           │ replica 7: healthy                             │
                              │ replica 8: healthy                             │
      Notify   #deploys       │ replica 9: healthy                             │
                              │ replica 10: healthy                            │
   Log level   info           │ replica 11: healthy                            │
                              ├─────────────────────────────────────────────────
▐Save  ⌃s▌   Discard          │                                         ▐Apply▌
```

```text
── chars ──
Settings  vale-api            │ Inspector                                   esc
                              ├─────────────────────────────────────────────────
        Name   vale-api       │ replica 1: healthy                             █
                              │ replica 2: healthy                             █
      Region   eu-west-1      │ replica 3: healthy                             █
                              │ replica 4: healthy                             │
       Owner   platform       │ replica 5: healthy                             │
                              │ replica 6: healthy                             │
     Timeout   30 s           │ replica 7: healthy                             │
                              │ replica 8: healthy                             │
      Notify   #deploys       │ replica 9: healthy                             │
                              │ replica 10: healthy                            │
   Log level   info           │ replica 11: healthy                            │
                              ├─────────────────────────────────────────────────
▐Save  ⌃s▌   Discard          │                                         ▐Apply▌
── style ──
bbbbbbbb..dddddddd............L.bbbbbbbbb...................................ddd
..............................LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
..............uuuuuuuuuuuuuuuuL................................................k
..............................L................................................k
..............uuuuuuuuuuuuuuuuL................................................k
..............................L................................................L
..............uuuuuuuuuuuuuuuuL................................................L
..............................L................................................L
..............uuuuuuuuuuuuuuuuL................................................L
..............................L................................................L
..............uuuuuuuuuuuuuuuuL................................................L
..............................L................................................L
..............uuuuuuuuuuuuuuuuL................................................L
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
 Inspector                          esc
────────────────────────────────────────
 replica 30: healthy                   │
 replica 31: healthy                   │
 replica 32: healthy                   │
 replica 33: healthy                   │
 replica 34: healthy                   │
 replica 35: healthy                   │
 replica 36: healthy                   │
 replica 37: healthy                   │
 replica 38: healthy                   █
 replica 39: healthy                   █
 replica 40: healthy                   █
────────────────────────────────────────
                                ▐Apply▌
```

### preview-in-place

The dialog of [center](#center) drawn where the view stands and not in the layer. It is the same card with no page behind it.

```wireframe 40x5 id=preview-in-place-40
╭─ ⌫ Remove 3 notes?  in vale-api ─ ✘ ─╮
│ They can't come back.                │
├──────────────────────────────────────┤
│             Cancel  esc  ▐Delete  ⏎▌ │
╰──────────────────────────────────────╯
```

### A layer over a layer

Only the topmost layer is alive: the card under it goes to `disabled` with the page. Escape or a press outside closes the small card and leaves the large one.

```wireframe 80x15 id=nested-80
Settings  vale-api

        Na╭─ Edit service ─────────────────────────────────────── ✘ ─╮
          │         Name   booking-api                               │
      Regi│                                                          │        ▾
          │       Re╭─ Discard changes? ───────────────────╮         │
       Own│         │ 2 fields changed.                    │         │
          │         ├──────────────────────────────────────┤         │
     Timeo│         │              Keep  esc  ▐Discard  ⏎▌ │         │
          │         ╰──────────────────────────────────────╯         │
      Noti├──────────────────────────────────────────────────────────┤        ▾
          │                                  Cancel  esc  [Apply  ⏎] │
   Log lev╰──────────────────────────────────────────────────────────╯        ▾

[Save  ⌃s]   Discard
```

```text
── chars ──
Settings  vale-api

        Na╭─ Edit service ─────────────────────────────────────── ✘ ─╮
          │         Name   booking-api                               │
      Regi│                                                          │        ▾
          │       Re╭─ Discard changes? ───────────────────╮         │
       Own│         │ 2 fields changed.                    │         │
          │         ├──────────────────────────────────────┤         │
     Timeo│         │              Keep  esc  ▐Discard  ⏎▌ │         │
          │         ╰──────────────────────────────────────╯         │
      Noti├──────────────────────────────────────────────────────────┤        ▾
          │                                  Cancel  esc  [Apply  ⏎] │
   Log lev╰──────────────────────────────────────────────────────────╯        ▾

[Save  ⌃s]   Discard
── style ──
DDDDDDDD..DDDDDDDD

........DDDD.DDDD.DDDDDDD.DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD.D.DD
..........D.........DDDD...DDDDDDDDDDD...............................D
......DDDDD..........................................................D........D
..........D.......DDLL.bbbbbbb.bbbbbbbb.LLLLLLLLLLLLLLLLLLLL.........D
.......DDDD.........L......................................L.........D
..........D.........LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL.........D
.....DDDDDD.........L....................ddd..jJJJJJJJJJJj.L.........D
..........D.........LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL.........D
......DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD........D
..........D..................................DDDDDD..DDD..DDDDDD..DD.D
...DDD.DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD........D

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
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      v
                    +- Remove 3 notes?  in vale-api --- x -+
       Owner   platf| They can't come back.                |
                    +--------------------------------------+
     Timeout   30 s |         Cancel  esc  [Delete  enter] |
                    +--------------------------------------+
      Notify   #deploys                                                       v

   Log level   info                                                           v

[Save  ctrl-s]   Discard
```

```text
── chars ──
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      v
                    +- Remove 3 notes?  in vale-api --- x -+
       Owner   platf| They can't come back.                |
                    +--------------------------------------+
     Timeout   30 s |         Cancel  esc  [Delete  enter] |
                    +--------------------------------------+
      Notify   #deploys                                                       v

   Log level   info                                                           v

[Save  ctrl-s]   Discard
── style ──
DDDDDDDD..DDDDDDDD

........DDDD...DDDDDDDD

......DDDDDD...DDDDDDDDD......................................................D
....................LL.bbbbbb.b.bbbbbb..dd.dddddddd.LLL...LL
.......DDDDD...DDDDDL.dddd.ddddd.dddd.ddddd................L
....................LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
.....DDDDDDD...DD.D.L.................ddd..JJJJJJJJJJJJJJJ.L
....................LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
......DDDDDD...DDDDDDDD.......................................................D

...DDD.DDDDD...DDDD...........................................................D

DDDDD..DDDDDDD...DDDDDDD
── legend ──
.  default
L  fg=border -- rings and rules
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
J  fg=destructive bg=faint(destructive) -- a danger button
D  fg=disabled -- the page behind a modal layer
```

```wireframe 40x15 id=ascii-40
Settings  vale-api

        Name   vale-api

      Region   eu-west-1              v
+- Remove 3 notes?  in vale-api --- x -+
| They can't come back.                |
+--------------------------------------+
|         Cancel  esc  [Delete  enter] |
+--------------------------------------+
      Notify   #deploys               v

   Log level   info                   v

[Save  ctrl-s]   Discard
```

## Without colour

The same cells as [center](#center). The page behind is `dim`, its fields with the `│` edges they have [without colour](input.md#degradation), the title bold, `Delete` draws between ASCII brackets, without reverse video. A terminal with neither colour nor dim shows the ring as the only edge, which is why every layer has one.

```wireframe 80x15 id=mono-80
Settings  vale-api

        Name  │vale-api                                                        │

      Region  │eu-west-1                                                      ▾│
                    ╭─ ⌫ Remove 3 notes?  in vale-api ─ ✘ ─╮
       Owner  │platf│ They can't come back.                │                   │
                    ├──────────────────────────────────────┤
     Timeout  │30 s │             Cancel  esc  [Delete  ⏎] │                   │
                    ╰──────────────────────────────────────╯
      Notify  │#deploys                                                       ▾│

   Log level  │info                                                           ▾│

[Save  ⌃s]   Discard
```

```text
── chars ──
Settings  vale-api

        Name  │vale-api                                                        │

      Region  │eu-west-1                                                      ▾│
                    ╭─ ⌫ Remove 3 notes?  in vale-api ─ ✘ ─╮
       Owner  │platf│ They can't come back.                │                   │
                    ├──────────────────────────────────────┤
     Timeout  │30 s │             Cancel  esc  [Delete  ⏎] │                   │
                    ╰──────────────────────────────────────╯
      Notify  │#deploys                                                       ▾│

   Log level  │info                                                           ▾│

[Save  ⌃s]   Discard
── style ──
qqqqqqqq..qqqqqqqq

........qqqq..qqqqqqqqq........................................................q

......qqqqqq..qqqqqqqqqq......................................................qq
....................qq.K.KKKKKK.K.KKKKKK..qq.qqqqqqqq.q.K.qq
.......qqqqq..qqqqqqq.qqqq.qqqqq.qqqq.qqqqq................q...................q
....................qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
.....qqqqqqq..qqq.q.q.....................qqq...........q..q...................q
....................qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
......qqqqqq..qqqqqqqqq.......................................................qq

...qqq.qqqqq..qqqqq...........................................................qq

qqqqq..qqq...qqqqqqq
── legend ──
.  default
K  bold -- the title, a match, or a focused field: its edges and its label
q  dim -- a page behind a modal layer, or a disabled row
```

## Key table

These rows hold while the overlay has focus. Its children come first: a field in the card takes the keys a field takes.

| Key                         | Precondition                                           | Effect                                                                                    | Consumed |
| --------------------------- | ------------------------------------------------------ | ----------------------------------------------------------------------------------------- | -------- |
| Escape                      | topmost, can be closed, and nothing in it takes Escape | closes it: `action` with the id `close`; focus goes back                                  | yes      |
| a key shown on a button     | an enabled button in the overlay shows it              | runs that button, as a press on it does                                                   | yes      |
| Tab, Shift-Tab              | modal                                                  | next or previous child that takes focus, round and round inside the card                  | yes      |
| Tab, Shift-Tab              | not modal                                              | moves on through the page: the card stands after the control it is anchored to, else last | yes      |
| ↑, ↓, PgUp, PgDn, Home, End | no child uses them and the body scrolls                | scrolls the body by a row, by a page, or to an end                                        | yes      |
| ↑, ↓, Enter, Tab            | at a caret                                             | go to the list in the card; Enter and Tab choose the current row                          | yes      |
| PgUp, PgDn                  | at a caret, and a view in the card pages               | move a page in the card; otherwise they are the field's                                   | yes      |
| any other key               | modal                                                  | nothing                                                                                   | yes      |
| any other key               | not modal, or at a caret                               | goes on to the page or to the field                                                       | no       |
| Ctrl-C                      | always                                                 | the program's own                                                                         | no       |

When the page's last view that can take focus goes while a card that is not modal is open, the card's owner takes the keys, so Escape still closes it.

When it opens, focus goes to the first child that takes it. A card with only buttons, such as the dialog above, has none, since [focus passes over buttons](button.md); the card itself then has the keys, so `esc` and `⏎` work at once.

## Mouse table

Regions are the callouts of `center-80`.

| Event      | Region       | Precondition                  | Effect                                                             | Consumed |
| ---------- | ------------ | ----------------------------- | ------------------------------------------------------------------ | -------- |
| click      | Foot         | on an enabled button          | runs it when the button is let go on it                            | yes      |
| click      | End control  | always                        | runs the program's button                                          | yes      |
| click      | Head's `esc` | it shows                      | closes it: `action` with the id `close`                            | yes      |
| click      | Body         | on a child that takes presses | the child's own; it takes focus                                    | yes      |
| click      | Card         | on nothing that takes presses | nothing; the overlay stays open                                    | yes      |
| click      | Outside      | modal, can be closed          | closes it: `action` with the id `close`; the press goes no further | yes      |
| click      | Outside      | not modal                     | goes to the page, which takes focus; the overlay stays open        | no       |
| wheel-up   | Body         | scrolled down                 | scrolls the body up                                                | yes      |
| wheel-down | Body         | more below                    | scrolls the body down                                              | yes      |
| wheel-down | Outside      | modal                         | nothing                                                            | yes      |
| move       | Page behind  | modal                         | no control lights up                                               | yes      |

Where a button out of sight or a key binding in the overlay owns Escape, the key runs that, and a press on the head's `esc` closes the overlay.

The card, its head and its body have no hover look. The foot's buttons, the end control and the head's `esc` underline as a [Button](button.md#mouse-table) does, and the children follow their own pages. (owner to weigh) The alternative brightens the ring under the pointer, which says nothing a press could use.

### Touch

A tap runs a button on the button's own cells; [`buttonPressArea(_:)`](../guide.md#pressing-a-button-from-the-row-beside-it) applies as on any button. A swipe over the body scrolls it. The foot's buttons are one row high and stand two cells apart, so a tap between two of them runs neither. On a phone a card covers the width, so "outside" is the rows above and below it; a card that covers the whole window has no outside: the `esc` in its head, a close button or a Cancel button closes it, and one with no head needs a button.

## What it reports

One event of its own: `action` with the id `close`, sent once when Escape or a press outside closes it, before focus goes back. The kind answers it by setting the binding to `false` and running `onDismiss`. Everything else comes from its children. Scrolling and resizing are not reported.

## State model

| State                | Owner   | Type                     | Reset or clamp rule                                          |
| -------------------- | ------- | ------------------------ | ------------------------------------------------------------ |
| shown                | program | the binding, or the node | the person closing it sets the binding to `false`            |
| closed by the person | kind    | `Bool`                   | without a binding only; reset when the node leaves           |
| focus to give back   | runtime | view id                  | taken on open, used on close, dropped when that view is gone |
| body offset          | kind    | rows                     | 0 on open; clamped when the content or the window changes    |
| place                | kind    | `Rect`                   | worked out again on every update                             |

## Colour

| Part                      | Role                            |
| ------------------------- | ------------------------------- |
| ring, rules               | `border`                        |
| inside                    | the terminal's background       |
| title                     | `primary` bold                  |
| icon                      | its default role, else `accent` |
| meta                      | `secondary`                     |
| close button              | `accent`, as a quiet icon       |
| head's `esc`              | `secondary`                     |
| scroll thumb              | `accent`                        |
| page behind a modal layer | `disabled`, no fills            |

## Degradation

- ASCII and no colour: drawn above. Behind a modal layer the ends go in every charset and palette, as [Over the page](#over-the-page) sets out; an ASCII end is a bracket already and stays.
- No motion: a layer appears and goes in one frame in every mode. The reference's pop, slide and fade need part cells.
- The reference draws a grabber bar on a drawer. It is left out: a drawer is not dragged, and a bar that looks draggable would lie.
- Fewer than 5 rows for a card with a foot: the rules go first, then the head's own row in a side sheet, so a button and one body row always show.

## Open questions

- **The page behind a modal layer.** Proposed: it turns `disabled`. (owner to weigh) The alternative is to leave it as it was, so only the ring and the missing focus say that it is off.
- **A press outside a modal dialog.** Proposed: it closes the dialog, one rule for every layer. (owner to weigh) The alternative is the reference's: the press does nothing, and a dialog closes by Escape or its buttons only.
