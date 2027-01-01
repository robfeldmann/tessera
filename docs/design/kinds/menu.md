---
kind: view
status: implemented
wire: menu
swift: Menu
page: Lists
group: choices
milestone: 3
cells: drawn
described: true
props:
- active
- align
- caret
- disabled
- icon
- items
- open
- size
- text
- trigger
- variant
---

# Menu

A trigger that drops down a list of things to do. Entries can carry an icon and a key, be checked on their own or as one of a set, and open further menus.

TSP reference: `elements/lists.md#menu`.

## Anatomy

- **Trigger**: a [Button](button.md) in every way, in its `default`, `primary` or `quiet` look: `trigger(.primary)` gives it a role, and `buttonStyle(.plain)` draws it quiet. With neither `text` nor `icon` it is `▐⋯▌`. `caret` adds `▾` after the label. While its menu is open it is drawn pressed, `accent` on `faint(accent)`. Like a button it never takes focus.
- **Menu**: the open menu of [MenuBar](menubar.md), in the same ring and rows. It opens [where every layer opens](overlay.md#placement), its left edge on the trigger's first cell, or its right edge on the trigger's last cell with `align: end`.
- **Row**: the bar's cell, a blank, the mark column, a blank, the label, and, set flush right, the keys that pick the row or the `▸` that marks a submenu, two cells clear of the label. A submenu row shows no key and has none. A row's id is unique in the whole menu, submenus included. The mark column is there when any row has an icon that shows or a mark; an icon with no glyph in the charset does not show, nor does one whose glyph is wider than a cell, such as `image`'s `[img]`. It shows the icon, and in a row that is `checked` the check in place of it: `✔`, or `◉` in a radio group.
- **Detail**: under `.automatic`, a line of its own below the label, inside the row; in the `dense` style, set with `menuStyle(.dense)` on a menu or on anything that holds one, after the label on the same line. A disabled row's reason is drawn as its detail, since a phone has no pointer to hover with.
- **Separator** `├─┤`, and a **header** in `secondary`. The cursor skips both, and disabled rows.

## Opening it by key

The trigger takes no focus, so Tab does not reach it. Give it a key with `keyboardShortcut`; the trigger shows the key as a button does, and the key opens the menu with the cursor on its first enabled row. A trigger with no key can still be opened by the program, through `open`.

## The layer rule

[The rule for every layer](overlay.md#the-layer-rule), with no departure: open, the menu has every key but Ctrl-C; Escape closes it, a submenu first; a press outside closes the whole menu, submenus too, and goes no further. Focus goes back to the view that had it, not to the trigger.

## States

The page is a settings form; the menu lies over it and the rest of the page keeps its colours.

### more

Shut. The trigger closes off the line with the title, and `align: end` goes with that.

```wireframe 80x15 id=more-80
Settings  vale-api                                                      ▐≡ More▌

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys                                                       ▾

   Log level   info                                                           ▾

▐Save  ⌃s▌   Discard
```

```text
── chars ──
Settings  vale-api                                                      ▐≡ More▌

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys                                                       ▾

   Log level   info                                                           ▾

▐Save  ⌃s▌   Discard
── style ──
bbbbbbbb..dddddddd......................................................cVuuuuuc

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu

APPPPQQQQA
── legend ──
.  default
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
V  fg=accent bg=surface -- an icon on a raised control
c  fg=surface -- the caps of a raised control, in its fill
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
```

```wireframe 40x15 id=more-40
Settings  vale-api              ▐≡ More▌

        Name   vale-api

      Region   eu-west-1              ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys               ▾

   Log level   info                   ▾

▐Save  ⌃s▌   Discard
```

### more-step-1

Open, with the cursor on `Export`, whose submenu opens with it. `Copy URL`, `Bookmark service` and `Open file` have icons with no glyph in text, so their mark column is blank. `Tail output` is checked, so its check stands in place of its icon. `⌘` keys are the catalogue's sample data; a terminal delivers them only under the kitty keyboard protocol.

```wireframe 80x20 id=more-open-80
Settings  vale-api                                                      ▐≡ More▌
                                                        ╭──────────────────────╮
        Name   vale-api                                 │  Deployment          │
                                                        │  ≡ Open logs      ⌘l │
      Region   eu-west-1                                │  ✔ Tail output       │
                                                        ├──────────────────────┤
       Owner   platform                                 │    Copy URL      ⌘⇧c │
                                                        │  ⇩ Send preview      │
     Timeout   30 s                                     │    Expires in 7 days │
                                                        │    Bookmark service  │
      Notify   #deploys                ╭───────────────╮│    Needs a sidebar   │
                                       │  JSON         ││▌ ⇩ Export          ▸ │
   Log level   info                    │  CSV          │├──────────────────────┤
                                       │  Spreadsheet  ││    Mute alerts       │
    Replicas   3                       │  Logs text    ││  ⌫ Delete...         │
                                       ╰───────────────╯│    Open file         │
                                                        ╰──────────────────────╯


▐Save  ⌃s▌   Discard
```

```text
Callouts (80x20, 0-based):
1. r0 c72-c79       Trigger -- drawn pressed while the menu is open
2. r1-r16 c56-c79   Menu -- ring in `border`, right edge on the trigger's last cell; the page around it is unchanged
3. r2 c57-c78       Header -- not a row: the cursor skips it
4. r3 c57-c78       Menu row -- icon, label, keys at the right
5. r7-r8 c57-c78    Rich row -- two lines, one row: the bar and the fill cover both
6. r9-r10 c57-c78   Disabled row -- with its reason as the detail
7. r11 c57-c78      Submenu row -- current: `▌` in `accent` and the fill to the ring; `▸` says it opens another menu
8. r10-r15 c39-c55  Submenu -- first line level with its row; on the left here, since the right has no room
9. r1-r16 c0-c38    Outside -- any cell of neither menu
```

```text
── chars ──
Settings  vale-api                                                      ▐≡ More▌
                                                        ╭──────────────────────╮
        Name   vale-api                                 │  Deployment          │
                                                        │  ≡ Open logs      ⌘l │
      Region   eu-west-1                                │  ✔ Tail output       │
                                                        ├──────────────────────┤
       Owner   platform                                 │    Copy URL      ⌘⇧c │
                                                        │  ⇩ Send preview      │
     Timeout   30 s                                     │    Expires in 7 days │
                                                        │    Bookmark service  │
      Notify   #deploys                ╭───────────────╮│    Needs a sidebar   │
                                       │  JSON         ││▌ ⇩ Export          ▸ │
   Log level   info                    │  CSV          │├──────────────────────┤
                                       │  Spreadsheet  ││    Mute alerts       │
    Replicas   3                       │  Logs text    ││  ⌫ Delete...         │
                                       ╰───────────────╯│    Open file         │
                                                        ╰──────────────────────╯


▐Save  ⌃s▌   Discard
── style ──
bbbbbbbb..dddddddd......................................................oOOOOOOo
........................................................LLLLLLLLLLLLLLLLLLLLLLLL
..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuL..dddddddddd..........L
........................................................L..k................dd.L
..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuL..k...................L
........................................................LLLLLLLLLLLLLLLLLLLLLLLL
..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuL..................ddd.L
........................................................L..k...................L
..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuL....ddddddddddddddddd.L
........................................................L....xxxxxxxxxxxxxxxx..L
..............uuuuuuuuuuuuuuuuuuuuuuuuuLLLLLLLLLLLLLLLLLL....xxxxxxxxxxxxxxx...L
.......................................L...............LLBSBSSSSSSSSSSSSSSSSSTSL
..............uuuuuuuuuuuuuuuuuuuuuuuuuL...............LLLLLLLLLLLLLLLLLLLLLLLLL
.......................................L..ddddddddddd..LL....xxxxxxxxxxx.......L
..............uuuuuuuuuuuuuuuuuuuuuuuuuL...............LL..r.rrrrrrrrr.........L
.......................................LLLLLLLLLLLLLLLLLL......................L
........................................................LLLLLLLLLLLLLLLLLLLLLLLL


APPPPQQQQA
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
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
o  fg=faint(accent) -- the caps of a pressed button or an active choice
O  fg=accent bg=faint(accent) -- a pressed button or an active choice
x  fg=disabled -- a disabled row or control
r  fg=destructive -- a danger row
```

At 40 columns there is no room beside the menu, so the submenu lies over it, inside its ring and next to its row: above the row here, since there are more lines above it than below. The row stays in sight. Here → has moved the cursor into it, and `Export` is drawn as the current row of a part without focus.

```wireframe 40x20 id=more-open-40
Settings  vale-api              ▐≡ More▌
                ╭──────────────────────╮
        Name   a│  Deployment          │
                │  ≡ Open logs      ⌘l │
      Region   e│  ✔ Tail output       │
                ├────╭───────────────╮─┤
       Owner   p│    │▌ JSON         │ │
                │  ⇩ │  CSV          │ │
     Timeout   3│    │  Spreadsheet  │ │
                │    │  Logs text    │ │
      Notify   #│    ╰───────────────╯ │
                │▌ ⇩ Export          ▸ │
   Log level   i├──────────────────────┤
                │    Mute alerts       │
    Replicas   3│  ⌫ Delete...         │
                │    Open file         │
                ╰──────────────────────╯


▐Save  ⌃s▌   Discard
```

```text
── chars ──
Settings  vale-api              ▐≡ More▌
                ╭──────────────────────╮
        Name   a│  Deployment          │
                │  ≡ Open logs      ⌘l │
      Region   e│  ✔ Tail output       │
                ├────╭───────────────╮─┤
       Owner   p│    │▌ JSON         │ │
                │  ⇩ │  CSV          │ │
     Timeout   3│    │  Spreadsheet  │ │
                │    │  Logs text    │ │
      Notify   #│    ╰───────────────╯ │
                │▌ ⇩ Export          ▸ │
   Log level   i├──────────────────────┤
                │    Mute alerts       │
    Replicas   3│  ⌫ Delete...         │
                │    Open file         │
                ╰──────────────────────╯


▐Save  ⌃s▌   Discard
── style ──
bbbbbbbb..dddddddd..............oOOOOOOo
................LLLLLLLLLLLLLLLLLLLLLLLL
..............uuL..dddddddddd..........L
................L..k................dd.L
..............uuL..k...................L
................LLLLLLLLLLLLLLLLLLLLLLLL
..............uuL....LBSSSSSSSSSSSSSSL.L
................L..k.L...............L.L
..............uuL....L..ddddddddddd..L.L
................L....L...............L.L
..............uuL....LLLLLLLLLLLLLLLLL.L
................LIiIiiiiiiiiiiiiiiiiiIiL
..............uuLLLLLLLLLLLLLLLLLLLLLLLL
................L....xxxxxxxxxxx.......L
..............uuL..r.rrrrrrrrr.........L
................L......................L
................LLLLLLLLLLLLLLLLLLLLLLLL


APPPPQQQQA
── legend ──
.  default
L  fg=border -- rings and rules
k  fg=accent -- icons, checks and scroll thumbs
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
B  fg=accent bg=selection.fill -- the selection bar, and an icon or mark on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
o  fg=faint(accent) -- the caps of a pressed button or an active choice
O  fg=accent bg=faint(accent) -- a pressed button or an active choice
i  bg=selection.inactive -- the current row while another part has focus
I  fg=secondary bg=selection.inactive -- its bar, details and facts while another part has focus
x  fg=disabled -- a disabled row or control
r  fg=destructive -- a danger row
```

At 34 columns, the narrowest width a settings form is used at:

```wireframe 34x20 id=more-open-34
Settings  vale-api        ▐≡ More▌
          ╭──────────────────────╮
        Na│  Deployment          │
          │▌ ≡ Open logs      ⌘l │
      Regi│  ✔ Tail output       │
          ├──────────────────────┤
       Own│    Copy URL      ⌘⇧c │
          │  ⇩ Send preview      │
     Timeo│    Expires in 7 days │
          │    Bookmark service  │
      Noti│    Needs a sidebar   │
          │  ⇩ Export          ▸ │
   Log lev├──────────────────────┤
          │    Mute alerts       │
    Replic│  ⌫ Delete...         │
          │    Open file         │
          ╰──────────────────────╯


▐Save  ⌃s▌   Discard
```

### sort

Two groups in a `dense` menu, one of radio rows and one of checked rows. Choosing a radio row reports it; the program turns it on and the others of its group off.

```wireframe 80x15 id=sort-80
Settings  vale-api                                                      ▐≡ Sort▌
                                                         ╭─────────────────────╮
        Name   vale-api                                  │  Sort by            │
                                                         │  ◉ Name             │
      Region   eu-west-1                                 │    Last run       d │
                                                         │▌   Size             │
       Owner   platform                                  ├─────────────────────┤
                                                         │  Show               │
     Timeout   30 s                                      │  ✔ Hidden hosts  ⇧h │
                                                         │    Archived         │
      Notify   #deploys                                  ╰─────────────────────╯

   Log level   info                                                           ▾

▐Save  ⌃s▌   Discard
```

```text
── chars ──
Settings  vale-api                                                      ▐≡ Sort▌
                                                         ╭─────────────────────╮
        Name   vale-api                                  │  Sort by            │
                                                         │  ◉ Name             │
      Region   eu-west-1                                 │    Last run       d │
                                                         │▌   Size             │
       Owner   platform                                  ├─────────────────────┤
                                                         │  Show               │
     Timeout   30 s                                      │  ✔ Hidden hosts  ⇧h │
                                                         │    Archived         │
      Notify   #deploys                                  ╰─────────────────────╯

   Log level   info                                                           ▾

▐Save  ⌃s▌   Discard
── style ──
bbbbbbbb..dddddddd......................................................oOOOOOOo
.........................................................LLLLLLLLLLLLLLLLLLLLLLL
..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuL..ddddddd............L
.........................................................L..k..................L
..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuL...................d.L
.........................................................LBSSSSSSSSSSSSSSSSSSSSL
..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuLLLLLLLLLLLLLLLLLLLLLLL
.........................................................L..dddd...............L
..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuL..k...............dd.L
.........................................................L.....................L
..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuLLLLLLLLLLLLLLLLLLLLLLL

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu

APPPPQQQQA
── legend ──
.  default
L  fg=border -- rings and rules
k  fg=accent -- icons, checks and scroll thumbs
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
B  fg=accent bg=selection.fill -- the selection bar, and an icon or mark on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
o  fg=faint(accent) -- the caps of a pressed button or an active choice
O  fg=accent bg=faint(accent) -- a pressed button or an active choice
```

```wireframe 40x15 id=sort-40
Settings  vale-api              ▐≡ Sort▌
                 ╭─────────────────────╮
        Name   ac│  Sort by            │
                 │  ◉ Name             │
      Region   eu│    Last run       d │
                 │▌   Size             │
       Owner   pl├─────────────────────┤
                 │  Show               │
     Timeout   30│  ✔ Hidden hosts  ⇧h │
                 │    Archived         │
      Notify   #d╰─────────────────────╯

   Log level   info                   ▾

▐Save  ⌃s▌   Discard
```

### triggers

The looks of a trigger: `default` with a caret, `primary`, `quiet` with an icon only, and two disabled ones.

```wireframe 80x13 id=triggers-80
▐⇑ Release  ▾▌  ▐Run▌  ≡  [◉ Pin]  [Archive]

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys                                                       ▾

▐Save  ⌃s▌   Discard
```

```text
── chars ──
▐⇑ Release  ▾▌  ▐Run▌  ≡  [◉ Pin]  [Archive]

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys                                                       ▾

▐Save  ⌃s▌   Discard
── style ──
cVuuuuuuuuvvvc..APPPA..k..xxxxxxx..xxxxxxxxx

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu

APPPPQQQQA
── legend ──
.  default
k  fg=accent -- icons, checks and scroll thumbs
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
V  fg=accent bg=surface -- an icon on a raised control
c  fg=surface -- the caps of a raised control, in its fill
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
x  fg=disabled -- a disabled row or control
```

```wireframe 40x13 id=triggers-40
▐⇑ Release  ▾▌  ▐Run▌  ≡  [◉ Pin]
[Archive]
        Name   vale-api

      Region   eu-west-1              ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys               ▾

▐Save  ⌃s▌   Discard
```

The menu of `Release`, whose rows have a sentence each:

```wireframe 80x13 id=triggers-release-80
▐⇑ Release  ▾▌  ▐Run▌  ≡  [◉ Pin]  [Archive]
╭──────────────────────────────╮
│▌ ⇑ Promote                   │
│▌   Promote the staging build │
│  ↩ Roll back                 │                                              ▾
│    Go back one release       │
│  ◉ Pause canary              │
│    Hold after 25% of hosts   │
╰──────────────────────────────╯

      Notify   #deploys                                                       ▾

▐Save  ⌃s▌   Discard
```

```text
── chars ──
▐⇑ Release  ▾▌  ▐Run▌  ≡  [◉ Pin]  [Archive]
╭──────────────────────────────╮
│▌ ⇑ Promote                   │
│▌   Promote the staging build │
│  ↩ Roll back                 │                                              ▾
│    Go back one release       │
│  ◉ Pause canary              │
│    Hold after 25% of hosts   │
╰──────────────────────────────╯

      Notify   #deploys                                                       ▾

▐Save  ⌃s▌   Discard
── style ──
oOOOOOOOOOOOOo..APPPA..k..xxxxxxx..xxxxxxxxx
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
LBSBSSSSSSSSSSSSSSSSSSSSSSSSSSSLuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu
LBSSSTTTTTTTTTTTTTTTTTTTTTTTTTSL
L..k...........................Luuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu
L....ddddddddddddddddddd.......L
L..k...........................Luuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu
L....ddddddddddddddddddddddd...L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu

APPPPQQQQA
── legend ──
.  default
L  fg=border -- rings and rules
k  fg=accent -- icons, checks and scroll thumbs
d  fg=secondary -- keys, details, headers and captions
B  fg=accent bg=selection.fill -- the selection bar, and an icon or mark on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
o  fg=faint(accent) -- the caps of a pressed button or an active choice
O  fg=accent bg=faint(accent) -- a pressed button or an active choice
x  fg=disabled -- a disabled row or control
```

```wireframe 40x13 id=triggers-release-40
▐⇑ Release  ▾▌  ▐Run▌  ≡  [◉ Pin]
╭──────────────────────────────╮
│▌ ⇑ Promote                   │
│▌   Promote the staging build │
│  ↩ Roll back                 │      ▾
│    Go back one release       │
│  ◉ Pause canary              │
│    Hold after 25% of hosts   │
╰──────────────────────────────╯

      Notify   #deploys               ▾

▐Save  ⌃s▌   Discard
```

The menu of `Run`, which is `dense`, so each sentence is on its row's line:

```wireframe 80x13 id=triggers-run-80
▐⇑ Release  ▾▌  ▐Run▌  ≡  [◉ Pin]  [Archive]
                ╭────────────────────────────────╮
        Name   a│  ϟ Run now  On this laptop  ⌘⏎ │
                │  ↺ Schedule  Weekdays at 06:15 │
      Region   e├────────────────────────────────┤                            ▾
                │▌ ⌫ Clear queue  3 jobs waiting │
       Owner   p╰────────────────────────────────╯

     Timeout   30 s

      Notify   #deploys                                                       ▾

▐Save  ⌃s▌   Discard
```

```text
── chars ──
▐⇑ Release  ▾▌  ▐Run▌  ≡  [◉ Pin]  [Archive]
                ╭────────────────────────────────╮
        Name   a│  ϟ Run now  On this laptop  ⌘⏎ │
                │  ↺ Schedule  Weekdays at 06:15 │
      Region   e├────────────────────────────────┤                            ▾
                │▌ ⌫ Clear queue  3 jobs waiting │
       Owner   p╰────────────────────────────────╯

     Timeout   30 s

      Notify   #deploys                                                       ▾

▐Save  ⌃s▌   Discard
── style ──
cVuuuuuuuuvvvc..oOOOo..k..xxxxxxx..xxxxxxxxx
................LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
..............uuL..k..........dddddddddddddd..dd.Luuuuuuuuuuuuuuuuuuuuuuuuuuuuuu
................L..k...........ddddddddddddddddd.L
..............uuLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu
................LBSRSRRRRRRRRRRRSSTTTTTTTTTTTTTTSL
..............uuLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu

APPPPQQQQA
── legend ──
.  default
L  fg=border -- rings and rules
k  fg=accent -- icons, checks and scroll thumbs
d  fg=secondary -- keys, details, headers and captions
B  fg=accent bg=selection.fill -- the selection bar, and an icon or mark on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
R  fg=destructive bg=selection.fill -- a danger row that is current
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
V  fg=accent bg=surface -- an icon on a raised control
c  fg=surface -- the caps of a raised control, in its fill
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
o  fg=faint(accent) -- the caps of a pressed button or an active choice
O  fg=accent bg=faint(accent) -- a pressed button or an active choice
x  fg=disabled -- a disabled row or control
```

```wireframe 40x13 id=triggers-run-40
▐⇑ Release  ▾▌  ▐Run▌  ≡  [◉ Pin]
[Archi╭────────────────────────────────╮
      │  ϟ Run now  On this laptop  ⌘⏎ │
      │  ↺ Schedule  Weekdays at 06:15 │
      ├────────────────────────────────┤
      │▌ ⌫ Clear queue  3 jobs waiting │
      ╰────────────────────────────────╯

     Timeout   30 s

      Notify   #deploys               ▾

▐Save  ⌃s▌   Discard
```

### preview

Four triggers in a row, with the view options open.

```wireframe 80x13 id=preview-80
▐⇑ Release  ▾▌  ▐Run▌  ▐≡▌  [◉ Pin]
                       ╭─────────────────╮
        Name   vale-api│▌   Compact rows │
                       │  ✔ Wrap labels  │
      Region   eu-west-╰─────────────────╯                                    ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys                                                       ▾

▐Save  ⌃s▌   Discard
```

```wireframe 40x13 id=preview-40
▐⇑ Release  ▾▌  ▐Run▌  ▐≡▌  [◉ Pin]
                     ╭─────────────────╮
        Name   vale-a│▌   Compact rows │
                     │  ✔ Wrap labels  │
      Region   eu-wes╰─────────────────╯

       Owner   platform

     Timeout   30 s

      Notify   #deploys               ▾

▐Save  ⌃s▌   Discard
```

### No room below

The trigger is in the dock, so its menu opens above it.

```wireframe 80x15 id=above-80
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

╭──────────────────────────────╮
│▌ ⇑ Promote                   │
│▌   Promote the staging build │
│  ↩ Roll back                 │
│    Go back one release       │                                              ▾
│  ◉ Pause canary              │
│    Hold after 25% of hosts   │                                              ▾
╰──────────────────────────────╯
▐⇑ Release  r ▾▌   Discard
```

```text
── chars ──
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

╭──────────────────────────────╮
│▌ ⇑ Promote                   │
│▌   Promote the staging build │
│  ↩ Roll back                 │
│    Go back one release       │                                              ▾
│  ◉ Pause canary              │
│    Hold after 25% of hosts   │                                              ▾
╰──────────────────────────────╯
▐⇑ Release  r ▾▌   Discard
── style ──
bbbbbbbb..dddddddd

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu

LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu
LBSBSSSSSSSSSSSSSSSSSSSSSSSSSSSL
LBSSSTTTTTTTTTTTTTTTTTTTTTTTTTSLuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu
L..k...........................L
L....ddddddddddddddddddd.......Luuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu
L..k...........................L
L....ddddddddddddddddddddddd...Luuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
oOOOOOOOOOOOOOOo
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
o  fg=faint(accent) -- the caps of a pressed button or an active choice
O  fg=accent bg=faint(accent) -- a pressed button or an active choice
```

```wireframe 40x15 id=above-40
Settings  vale-api

        Name   vale-api

      Region   eu-west-1              ▾

╭──────────────────────────────╮
│▌ ⇑ Promote                   │
│▌   Promote the staging build │
│  ↩ Roll back                 │
│    Go back one release       │      ▾
│  ◉ Pause canary              │
│    Hold after 25% of hosts   │      ▾
╰──────────────────────────────╯
▐⇑ Release  r ▾▌   Discard
```

### Longer than the window

The menu takes the rows there are and scrolls. The thumb replaces part of the right edge.

```wireframe 80x12 id=scroll-80
Settings  vale-api                                                      ▐≡ More▌
                                                        ╭──────────────────────╮
        Name   vale-api                                 │  ✔ Tail output       │
                                                        ├──────────────────────█
      Region   eu-west-1                                │    Copy URL      ⌘⇧c █
                                       ╭───────────────╮│  ⇩ Send preview      █
       Owner   platform                │  JSON         ││    Expires in 7 days █
                                       │  CSV          ││    Bookmark service  │
     Timeout   30 s                    │  Spreadsheet  ││    Needs a sidebar   │
                                       │  Logs text    ││▌ ⇩ Export          ▸ │
                                       ╰───────────────╯╰──────────────────────╯
▐Save  ⌃s▌   Discard
```

```text
── chars ──
Settings  vale-api                                                      ▐≡ More▌
                                                        ╭──────────────────────╮
        Name   vale-api                                 │  ✔ Tail output       │
                                                        ├──────────────────────█
      Region   eu-west-1                                │    Copy URL      ⌘⇧c █
                                       ╭───────────────╮│  ⇩ Send preview      █
       Owner   platform                │  JSON         ││    Expires in 7 days █
                                       │  CSV          ││    Bookmark service  │
     Timeout   30 s                    │  Spreadsheet  ││    Needs a sidebar   │
                                       │  Logs text    ││▌ ⇩ Export          ▸ │
                                       ╰───────────────╯╰──────────────────────╯
▐Save  ⌃s▌   Discard
── style ──
bbbbbbbb..dddddddd......................................................oOOOOOOo
........................................................LLLLLLLLLLLLLLLLLLLLLLLL
..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuL..k...................L
........................................................LLLLLLLLLLLLLLLLLLLLLLLk
..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuL..................ddd.k
.......................................LLLLLLLLLLLLLLLLLL..k...................k
..............uuuuuuuuuuuuuuuuuuuuuuuuuL...............LL....ddddddddddddddddd.k
.......................................L...............LL....xxxxxxxxxxxxxxxx..L
..............uuuuuuuuuuuuuuuuuuuuuuuuuL..ddddddddddd..LL....xxxxxxxxxxxxxxx...L
.......................................L...............LLBSBSSSSSSSSSSSSSSSSSTSL
.......................................LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
APPPPQQQQA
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
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
o  fg=faint(accent) -- the caps of a pressed button or an active choice
O  fg=accent bg=faint(accent) -- a pressed button or an active choice
x  fg=disabled -- a disabled row or control
```

```wireframe 40x12 id=scroll-40
Settings  vale-api              ▐≡ More▌
                ╭──────────────────────╮
        Name   a│  ✔ Tail output       │
                ├────╭───────────────╮─█
      Region   e│    │  JSON         │ █
                │  ⇩ │  CSV          │ █
       Owner   p│    │  Spreadsheet  │ █
                │    │  Logs text    │ │
     Timeout   3│    ╰───────────────╯ │
                │▌ ⇩ Export          ▸ │
                ╰──────────────────────╯
▐Save  ⌃s▌   Discard
```

## ASCII

Rows have no icons, only `x` for a check and `*` for a radio; `>` is the cursor on the left and a submenu on the right.

```wireframe 80x20 id=ascii-80
Settings  vale-api                                                        [More]
                                                    +--------------------------+
        Name   vale-api                             |  Deployment              |
                                                    |    Open logs       cmd-l |
      Region   eu-west-1                            |  x Tail output           |
                                                    +--------------------------+
       Owner   platform                             |    Copy URL  cmd-shift-c |
                                                    |    Send preview          |
     Timeout   30 s                                 |    Expires in 7 days     |
                                                    |    Bookmark service      |
      Notify   #deploys            +---------------+|    Needs a sidebar       |
                                   |  JSON         ||>   Export              > |
   Log level   info                |  CSV          |+--------------------------+
                                   |  Spreadsheet  ||    Mute alerts           |
    Replicas   3                   |  Logs text    ||    Delete...             |
                                   +---------------+|    Open file             |
                                                    +--------------------------+


[Save  ctrl-s]   Discard
```

```wireframe 40x15 id=ascii-40
Settings  vale-api                [Sort]
            +--------------------------+
        Name|  Sort by                 |
            |  * Name                  |
      Region|    Last run            d |
            |>   Size                  |
       Owner+--------------------------+
            |  Show                    |
     Timeout|  x Hidden hosts  shift-h |
            |    Archived              |
      Notify+--------------------------+

   Log level   info                   v

[Save  ctrl-s]   Discard
```

## Without colour

The current row keeps its `▌` and is reverse video after it; a disabled row is dim. A danger row looks like any other, so its label must say what it does.

```wireframe 80x20 id=mono-80
Settings  vale-api                                                      ▐≡ More▌
                                                        ╭──────────────────────╮
        Name  │vale-api                                 │  Deployment          │
                                                        │  ≡ Open logs      ⌘l │
      Region  │eu-west-1                                │  ✔ Tail output       │
                                                        ├──────────────────────┤
       Owner  │platform                                 │    Copy URL      ⌘⇧c │
                                                        │  ⇩ Send preview      │
     Timeout  │30 s                                     │    Expires in 7 days │
                                                        │    Bookmark service  │
      Notify  │#deploys                ╭───────────────╮│    Needs a sidebar   │
                                       │  JSON         ││▌ ⇩ Export          ▸ │
   Log level  │info                    │  CSV          │├──────────────────────┤
                                       │  Spreadsheet  ││    Mute alerts       │
    Replicas  │3                       │  Logs text    ││  ⌫ Delete...         │
                                       ╰───────────────╯│    Open file         │
                                                        ╰──────────────────────╯


▐Save  ⌃s▌   Discard
```

```text
── chars ──
Settings  vale-api                                                      ▐≡ More▌
                                                        ╭──────────────────────╮
        Name  │vale-api                                 │  Deployment          │
                                                        │  ≡ Open logs      ⌘l │
      Region  │eu-west-1                                │  ✔ Tail output       │
                                                        ├──────────────────────┤
       Owner  │platform                                 │    Copy URL      ⌘⇧c │
                                                        │  ⇩ Send preview      │
     Timeout  │30 s                                     │    Expires in 7 days │
                                                        │    Bookmark service  │
      Notify  │#deploys                ╭───────────────╮│    Needs a sidebar   │
                                       │  JSON         ││▌ ⇩ Export          ▸ │
   Log level  │info                    │  CSV          │├──────────────────────┤
                                       │  Spreadsheet  ││    Mute alerts       │
    Replicas  │3                       │  Logs text    ││  ⌫ Delete...         │
                                       ╰───────────────╯│    Open file         │
                                                        ╰──────────────────────╯


▐Save  ⌃s▌   Discard
── style ──
KKKKKKKK.................................................................ZZZZZZ
........................................................qqqqqqqqqqqqqqqqqqqqqqqq
........................................................q..qqqqqqqqqq..........q
........................................................q..K................qq.q
........................................................q..K...................q
........................................................qqqqqqqqqqqqqqqqqqqqqqqq
........................................................q..................qqq.q
........................................................q..K...................q
........................................................q....qqqqqqqqqqqqqqqqq.q
........................................................q....qqqqqqqqqqqqqqqq..q
.......................................qqqqqqqqqqqqqqqqqq....qqqqqqqqqqqqqqq...q
.......................................q...............qqKZBZZZZZZZZZZZZZZZZZTZq
.......................................q...............qqqqqqqqqqqqqqqqqqqqqqqqq
.......................................q..qqqqqqqqqqq..qq....qqqqqqqqqqq.......q
.......................................q...............qq......................q
.......................................qqqqqqqqqqqqqqqqqq......................q
........................................................qqqqqqqqqqqqqqqqqqqqqqqq

── legend ──
.  default
K  bold -- the title, an icon or mark, and the selection bar
q  dim -- rings and rules, keys, details, headers and disabled rows
Z  reverse -- a pressed button, and the current row after its bar
B  bold reverse -- an icon or mark on the current row
T  dim reverse -- keys and details on the current row
```

## Key table

The trigger's own key works while the menu is closed and while it is open. The keys of the rows work while it is closed too, and a key legend lists one only where the row has a word for it, set with `keyLegend(_:priority:)`, among the program's keys: in the place of a `keyBinding` for the same key, and before them all where there is none. The others hold while it is open, when the legend lists neither the trigger's key nor those the rows draw.

| Key               | Precondition                                                                  | Effect                                                                        | Consumed |
| ----------------- | ----------------------------------------------------------------------------- | ----------------------------------------------------------------------------- | -------- |
| the trigger's key | closed, trigger enabled and in sight                                          | opens the menu: `toggle` with `open: true`                                    | yes      |
| the trigger's key | open                                                                          | closes it: `toggle` with `open: false`                                        | yes      |
| ↓, ↑              | open                                                                          | next or previous enabled row, round from the last to the first                | yes      |
| Home, End         | open                                                                          | first or last enabled row                                                     | yes      |
| PgUp, PgDn        | open, the ring with the cursor scrolls                                        | a page of the enabled rows in view, stopping at the first and the last        | yes      |
| →, Enter          | on a submenu row                                                              | moves into the submenu, onto its first enabled row                            | yes      |
| ←                 | in a submenu                                                                  | closes it and goes back to its row                                            | yes      |
| Enter, Space      | on a command                                                                  | `action` with the row's id, then closes                                       | yes      |
| Enter, Space      | a row that checks, alone or in a group                                        | `action` with the row's id and its new `checked`, then closes                 | yes      |
| a row's keys      | open, the row enabled                                                         | chooses that row                                                              | yes      |
| a row's keys      | closed, also scrolled out of sight or dropped by a [button group](buttons.md) | choose the row, without opening the menu; not after a view with focus took it | yes      |
| Escape            | in a submenu                                                                  | closes the submenu                                                            | yes      |
| Escape            | in the menu                                                                   | closes the menu                                                               | yes      |
| any other key     | open                                                                          | nothing                                                                       | yes      |

**Acting once.** Enter, Space and a row's key choose once: their repeats do nothing more, whether in the menu or in what is under it once it closed. A held Enter can still act twice: see [Held keys and double clicks](../guide.md#held-keys-and-double-clicks).

## Mouse table

Regions are the callouts of `more-open-80`.

| Event      | Region       | Precondition | Effect                                                                                      | Consumed |
| ---------- | ------------ | ------------ | ------------------------------------------------------------------------------------------- | -------- |
| click      | Trigger      | enabled      | opens the menu, or closes it, when the pointer is let go on it, as on a [Button](button.md) | yes      |
| click      | Trigger      | disabled     | nothing                                                                                     | no       |
| move       | Menu row     | enabled      | moves the cursor to it; its submenu opens and another row's closes                          | yes      |
| click      | Menu row     | enabled      | chooses it on the press, as Enter does                                                      | yes      |
| click      | Rich row     | either line  | chooses it                                                                                  | yes      |
| click      | Submenu row  | always       | moves into its submenu, opening it when it is closed; again, closes it                      | yes      |
| click      | Disabled row | always       | nothing; the menu stays open                                                                | yes      |
| click      | Header       | always       | nothing; the menu stays open                                                                | yes      |
| click      | Outside      | always       | closes the menu and its submenus; the press goes no further                                 | yes      |
| wheel-up   | Menu         | it scrolls   | scrolls the menu, not the cursor                                                            | yes      |
| wheel-down | Menu         | it scrolls   | scrolls the menu, not the cursor                                                            | yes      |
| wheel-down | Outside      | always       | nothing                                                                                     | yes      |

The cursor follows the pointer, as in [MenuBar](menubar.md#mouse-table), so one row is lit and it is the row Enter chooses; a disabled row is never lit. The trigger underlines as a [Button](button.md#mouse-table) does. (owner to weigh) The alternative leaves the cursor where the keys put it and gives the row under the pointer the `hover` fill, without colour an underline on its label, so two rows can be lit.

### Touch

A tap on a row chooses it. A swipe scrolls the menu, which the terminal sends as wheel events, and chooses nothing. There is no hover, so a submenu opens by a tap, and a disabled row's reason is on the row. Rows are one line high; a menu made for a phone is better with details, whose rows are two.

## What it reports

- `toggle` with `open`: sent for the person's own opening and shutting of the menu; a program that does either is told nothing.
- `action` with the menu's id and `act`, the row's id; and, where the row is one that checks, `checked` as it now stands. It is sent before the `toggle` that closes the menu.

A check or radio shows the program's `checked` and nothing else: it turns when the program answers `action` with the new value.

## State model

| State        | Owner                                   | Type           | Reset or clamp rule                                                                                                                                |
| ------------ | --------------------------------------- | -------------- | -------------------------------------------------------------------------------------------------------------------------------------------------- |
| `open`       | program, or the person until it changes | `Bool`         | [a person's close holds](overlay.md#the-layer-rule) until `open` changes                                                                           |
| cursor       | kind                                    | row id         | on opening: the row `active` names, else the first enabled row; a change of `active` moves it; a row that goes moves it to the next enabled one    |
| submenu path | kind                                    | row ids        | empty on opening; the rows that lead to `active`                                                                                                   |
| `checked`    | program                                 | `Bool` per row | moves only when the program answers `action`                                                                                                       |
| offset       | kind                                    | lines          | after a key in the menu, in a smaller window, or when its line changes while in sight, brings the cursor's row whole into sight; clamped on resize |

A menu with no enabled row opens and has no cursor. A menu with no rows does not open. A menu that is disabled or loses its rows while open closes without a `toggle`.

## Sizing

| Proposal     | Result                 | Rule                                                                        |
| ------------ | ---------------------- | --------------------------------------------------------------------------- |
| the trigger  | as [Button](button.md) | the menu never moves the page                                               |
| width        | the widest row         | at most the window's; then a label is cut with `…`, and the keys stay whole |
| height       | every row              | at most the rows on the side it opens; then it scrolls                      |
| 34 columns   | the same               | a submenu lies over its menu                                                |
| under 5 rows | one row and the ring   | scrolls by one                                                              |

## Colour

| Part                                           | Role                                                      |
| ---------------------------------------------- | --------------------------------------------------------- |
| trigger                                        | as [Button](button.md); open: `accent` on `faint(accent)` |
| ring, separator                                | `border`                                                  |
| label                                          | `primary`                                                 |
| icon, check, radio                             | `accent`                                                  |
| keys, detail, header, `▸`                      | `secondary`                                               |
| current row                                    | `▌` in `accent`, `selection.fill` to the ring             |
| current row while the cursor is in its submenu | `▌` in `secondary`, `selection.inactive`                  |
| danger row                                     | `destructive`                                             |
| disabled row and its reason                    | `disabled`                                                |
| scroll thumb                                   | `accent`                                                  |

## Degradation

- ASCII and no colour: drawn above.
- No pointer: every row has a key path; a trigger with no key is opened by the program.
- A menu over a menu never goes deeper than the window is wide: from the second level on, each submenu lies over its parent when neither side has room.

## Open questions

- **A menu taken away while open.** Proposed: it closes without a `toggle`, and stays closed until `open` changes or a person opens it, since the program that disabled or emptied it knows. (owner to weigh) The alternative sends `toggle` with `open: false`.
- **A submenu row's key.** Proposed: it has none, and shows none, as the reference only draws keys. (owner to weigh) The alternative is a key that opens the submenu.
- **The key that opens it.** Proposed: the trigger's `keyboardShortcut`, drawn on it. (owner to weigh) The alternative keeps the reference's way: the program binds a key and sets `open`, and the trigger can only show it by hand.
- **When a row acts.** Proposed: on the press, as the rows of [MenuBar](menubar.md) and [every menu](../guide.md#letting-go-on-a-button) do. (owner to weigh) The alternative acts when the pointer is let go on the row it pressed, as a button does, so dragging off takes the press back; every menu would then change.
