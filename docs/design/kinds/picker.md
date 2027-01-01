---
kind: view
status: implemented
wire: picker
swift: SearchPanel
page: Lists
group: choices
milestone: 3
cells: drawn
described: true
props:
- actions
- anchor
- columns
- completion
- confirm
- current
- cursor
- empty
- flow
- focus
- hits
- icon
- items
- itemsAdd
- itemsDel
- layout
- message
- modal
- noun
- order
- placeholder
- preview
- query
- scope
- scopes
- search
- selected
- size
- state
- strip
- subtitle
- tab
- tabs
- title
- total
---

# SearchPanel

A sheet that finds one row among many: a query over rows with facts in columns, scopes, tabs, a preview and a bar of actions.

TSP reference: `elements/lists.md#picker`.

This page records the kind `picker`. Its view is `SearchPanel`; [`Picker`](../widgets/picker.md) is the control that chooses one of a few values.

A program writes `SearchPanel`, whose rows it knows by its own values and whose selection and query the panel may keep. A host's description is drawn by `SearchPanelControl`, by the ids it sent. The public panel has no strip, timeline or formats of its facts yet. It differs from a host's in these ways:

- **Columns**: written in the braces of `columns`, which take `if`, `else` and `for`. A row's facts belong to the columns in the same place. Fewer facts leave empty cells, and those past the last column are not drawn.
- **Sections**: rows next to each other that name one section share its header. A section whose rows are apart shows its header again, and one that a search leaves no rows has none.
- **Tree**: a row holds the rows under it. Enter chooses a branch, as any row; → opens it and ← closes it. The panel keeps which are open by their values, or the program holds them, and what the program holds has the last word. Every branch is open while there is a query, also over rows the program found itself. The sheet grows when a search over closed branches finds more rows than it opened with.
- **Scopes and tabs**: chosen through a binding, which has the last word: one it refuses can be asked for again. The program sets `.loading` while the rows of a new scope are on their way, since those of the old one can be chosen until then.
- **Question**: an action with `confirm` asks about the row that was selected when it was taken. `y` does it, and Escape or a click outside the sheet keeps the row. Enter presses the button the cursor glyph marks, and ←, → and Tab go between the two. A destructive question, which is one asked by an action with that role or sent by the program that hosts the panel, starts on the button that keeps the row; any other starts on the button that does it. The rest of a multiple click answers nothing, also when the pointer slips to another cell: a press on a button counts only when no other press came within the multiple-click interval before it. When the row goes, is disabled or is selected no more, or the action goes, is disabled or would ask something else, or the rows load, the question closes and nothing is done. The button that does it has the look of `destructive` only when the action has that role.
- **Key legend**: it lists only keys that act: no → on a row that opens nothing, and no switch where there is no other scope or tab.

The public panel always has a selected row while it has rows. It tells the program of a row that took the place of another at once; a host is told with the next event. While rows a program found itself are those of an earlier query, they can be neither selected nor chosen.

Use it for hundreds of options, or for options a person compares before choosing. For a few dozen values, use a [`Picker`](../widgets/picker.md).

## Anatomy

- **Sheet**: the ring of [Overlay](overlay.md), over a page drawn in `disabled`. `md` is 60 columns, its top on the third row; `lg` is up to 120 columns and leaves a row free above and below; `screen` fills the window. The sheet keeps its height while the query narrows its rows.
- **Head**: icon, title and subtitle in the ring's top edge. `esc` stands at its right end when no button of the bar that works has that key, drawn as [Overlay](overlay.md) draws its own: underlined under the pointer, and in the tree as a button named `Close`.
- **Query line**: under the head, with the caret whenever the rows have focus, on the first letter of the hint while the query is empty, and the count at the right: what is listed, `of` the `total` when that is more.
- **Row**: the bar's cell, a blank, the lead column, the label, its badges and chips, the detail, and the facts in their columns. The lead column is there when a row has an icon that shows, a dot or a check, by the rule of [Menu](menu.md)'s mark column: an icon that would not leave its gap is left out. A row in use (`current`) has `✔` in place of its icon.
- **Badges and chips**: at most three badges, then the chips; those with no room are counted, `▐+2▌`. A chip that is on draws no dot, since its look already says so.
- **Group header**: in `secondary` with its count. The first one also carries the heads of the columns; with no groups the heads have a row of their own. The line with the heads stays while the rows scroll, and names the group of the first line in sight: the group before, when that line is another group's header. Facts leave the header's text its room before they take their own.
- **Scopes**: a column of 21 at the left from 96 columns; below that, the head's control, `This week ▾`, opens them as a [Menu](menu.md).
- **Tabs, strip, preview, action bar**: rows of their own over and under the rows, each drawn only when it is given. The preview is beside the rows from 96 columns, under them from 60, and left out below 60. A preview that shows all it holds takes no focus; one that holds more has a thumb on the ring beside it, or at the sheet's right edge under the rows. The main button is the last of the bar. Below 60 columns the preview does not take the rows' place while it has focus; it is left out.
- **Strip**: its label, then the chips. When they do not all fit, those shown are followed by `…`, or `… +2` with how many of the chips with no room are on. It opens them as a [Menu](menu.md) under the strip's label. The first chips give their places up to the one the keys are on, and the label gives its cells up when a chip needs them. Up to 25 columns wide, an action that is cut off is reached by its shortcut only.
- **Control**: one control in the head opens a menu of what has no place in the sheet: the scopes while there is no column for them, and the tabs, chips and actions of the parts a low window leaves out. It reads as the chosen scope, `This week ▾`; beside a column of scopes it reads `Filter ▾`, or `Actions ▾` when only the bar is left out. While the strip is out it counts the chips that are on, `This week +2 ▾`. The menu lists each kind in a section under its head, with the chosen scope and tab and the chips that are on marked; choosing a row does what the part would.

Four layouts draw the rows: `rows`; `cards`, two lines with an avatar; `timeline`, a mark for who acted; and `tree`, with guides and `▾` `▸`.

## Focus

The sheet has every key while it is open. Inside it one part has focus at a time: the rows first, then in this order the scopes or the head's control, the tabs, the strip and the preview, those that are there; a preview that shows all it holds is not one of them. The part with focus stands between heavy bars, `┃ ┃`, with or without a `surface`, or `> <` in ASCII; a preview with focus has a heavy thumb in `accent`, `█`, where it has a light quiet one without, `┃`, or `:` in ASCII; a scope in the column has the full selection fill. While another part has focus the selected row keeps its bar on `selection.inactive`, and the chosen tab and the chips that are on take a quiet fill on the same role, or stand between `[ ]` where nothing can be filled.

A letter goes to the query from any part and brings focus back to the rows, so a person never looks for the query first.

## The layer rule

[The rule for every layer](overlay.md#the-layer-rule), with no departure: Escape and a press outside close it, a second layer over it first; Ctrl-C passes; focus goes back to the view that had it.

## States

The page behind is a settings form.

### models

```wireframe 80x18 id=models-80
Settings  vale-api

        Na╭─ ✦ Model  Used for this session ─────────────────────────╮
          │ cl▏                                             4 of 140 │
      Regi├──────────────────────────────────────────────────────────┤        ▾
          │  Tidewater 3                             Context     $/M │
       Own│▌   tidewater/clover-meadow ▐new▌            200k      $3 │
          │  ✔ tidewater/clover-peak ▐current▌          200k     $15 │
     Timeo│  ✦ tidewater/clover-brook ●  Not on th…     200k      $1 │
          │  Local 1                                                 │
      Noti│  ● hearth/otter3  hearth is not running     8.2k    free │        ▾
          ├──────────────────────────────────────────────────────────┤
   Log lev│                                    Cancel  esc  ▐Use  ⏎▌ │        ▾
          ╰──────────────────────────────────────────────────────────╯
    Replicas   3


[Save  ⌃ s]   Discard
```

```text
Callouts (80x18, 0-based):
1. r0-r17 c0-c79   Page behind -- as it was, in `disabled` and with no fills
2. r2-r13 c10-c69  Sheet -- the ring of an overlay, 60 columns, in the middle, from row 2
3. r2 c13-c41      Head -- icon, title, subtitle
4. r3 c11-c68      Query -- always typed into while the rows have focus; the count at its right end
5. r5 c11-c68      Group -- header and count; the first one also carries the column heads
6. r6 c11-c68      Row -- selected; label, badge, then the facts in their columns
7. r7 c13          Check -- the value in use, in place of the row's icon
8. r8 c11-c68      Disabled row -- its reason stands where the detail does
9. r12 c11-c68     Action bar -- the main button last
10. r0-r1 c0-c79    Outside -- every cell that is not the sheet's
```

```text
── chars ──
Settings  vale-api

        Na╭─ ✦ Model  Used for this session ─────────────────────────╮
          │ cl▏                                             4 of 140 │
      Regi├──────────────────────────────────────────────────────────┤        ▾
          │  Tidewater 3                             Context     $/M │
       Own│▌   tidewater/clover-meadow ▐new▌            200k      $3 │
          │  ✔ tidewater/clover-peak ▐current▌          200k     $15 │
     Timeo│  ✦ tidewater/clover-brook ●  Not on th…     200k      $1 │
          │  Local 1                                                 │
      Noti│  ● hearth/otter3  hearth is not running     8.2k    free │        ▾
          ├──────────────────────────────────────────────────────────┤
   Log lev│                                    Cancel  esc  ▐Use  ⏎▌ │        ▾
          ╰──────────────────────────────────────────────────────────╯
    Replicas   3


[Save  ⌃ s]   Discard
── style ──
xxxxxxxx..xxxxxxxx

........xxLL.k.bbbbb..dddd.ddd.dddd.ddddddd.LLLLLLLLLLLLLLLLLLLLLLLLLL
..........L.ttC.............................................d.dd.ddd.L
......xxxxLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL........x
..........L..ddddddddd.d.............................ddddddd.....ddd.L
.......xxxLBSSSTTTTTTTTTTMMSSSSSSSSSSSSBPPPBSSSSSSSSSSSSTTTTSSSSSSTTSL
..........L..k.ddddddddddmm..........oOOOOOOOo..........dddd.....ddd.L
.....xxxxxL..x.xxxxxxxxxxxxxxxxxxxxxx.w..yyy.yy.yyy.....xxxx......xx.L
..........L..ddddd.d.................................................L
......xxxxL..x.xxxxxxxxxxxxx..yyyyyy.yy.yyy.yyyyyyy.....xxxx....xxxx.L........x
..........LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
...xxx.xxxL....................................tttttt..ddd..kPPPQQQk.L........x
..........LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
....xxxxxxxx...x


xxxxx..x.xx...xxxxxxx
── legend ──
.  default
x  fg=disabled -- the page behind a modal layer, or a disabled row or control
L  fg=border -- rings and rules
k  fg=accent -- icons, checks, scroll thumbs, and the caps of a primary button
b  fg=primary bold -- a title
d  fg=secondary -- keys, details, headers and captions
t  fg=primary -- a quiet button, a message that needs reading, or a preview
B  fg=accent bg=selection.fill -- the selection bar, and an icon, a mark or a cap on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
M  fg=accent bg=selection.fill bold -- a match on the current row
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
m  fg=accent bold -- a match
o  fg=faint(accent) -- the caps of a pressed button or an active choice
O  fg=accent bg=faint(accent) -- a pressed button or an active choice
w  fg=warning -- the warning tone
y  fg=disabled italic -- why a row is disabled
Q  fg=contrast bg=accent -- the key of a primary button
C  fg=focus -- the caret, a stand-in for the terminal's own cursor
```

```wireframe 40x18 id=models-40
Settings  vale-api

╭─ ✦ Model ────────────────────────────╮
│ cl▏                         4 of 140 │
├──────────────────────────────────────┤
│  Tidewater 3         Context     $/M │
│▌   t…/clover-meadow     200k      $3 │
│  ✔ tid…/clover-peak     200k     $15 │
│  ✦ ti…/clover-brook     200k      $1 │
│  Local 1                             │
│  ● hearth/otter3        8.2k    free │
├──────────────────────────────────────┤
│                Cancel  esc  ▐Use  ⏎▌ │
╰──────────────────────────────────────╯
    Replicas   3


[Save  ⌃ s]   Discard
```

At 40 columns the subtitle and the details go, and a label with a `/` is cut before it, since what follows tells the rows apart. At 34 the fact with the lowest `priority` goes too.

```wireframe 34x18 id=models-34
Settings  vale-api

╭─ ✦ Model ──────────────────────╮
│ cl▏                   4 of 140 │
├────────────────────────────────┤
│  Tidewater 3           Context │
│▌   tid…/clover-meadow     200k │
│  ✔ tidew…/clover-peak     200k │
│  ✦ tide…/clover-brook     200k │
│  Local 1                       │
│  ● hearth/otter3          8.2k │
├────────────────────────────────┤
│          Cancel  esc  ▐Use  ⏎▌ │
╰────────────────────────────────╯
    Replicas   3


[Save  ⌃ s]   Discard
```

The cursor on a disabled row: it can be selected, so its reason can be read, and the button Enter would take is disabled. The reason moves to the bar when the row has no room for it.

```wireframe 80x18 id=models-disabled-80
Settings  vale-api

        Na╭─ ✦ Model  Used for this session ─────────────────────────╮
          │ cl▏                                             4 of 140 │
      Regi├──────────────────────────────────────────────────────────┤        ▾
          │  Tidewater 3                             Context     $/M │
       Own│    tidewater/clover-meadow ▐new▌            200k      $3 │
          │  ✔ tidewater/clover-peak ▐current▌          200k     $15 │
     Timeo│▌ ✦ tidewater/clover-brook ●  Not on th…     200k      $1 │
          │  Local 1                                                 │
      Noti│  ● hearth/otter3  hearth is not running     8.2k    free │        ▾
          ├──────────────────────────────────────────────────────────┤
   Log lev│ Not on this plan                   Cancel  esc  [Use  ⏎] │        ▾
          ╰──────────────────────────────────────────────────────────╯
    Replicas   3


[Save  ⌃ s]   Discard
```

```wireframe 40x18 id=models-disabled-40
Settings  vale-api

╭─ ✦ Model ─────────────────────── esc ╮
│ cl▏                         4 of 140 │
├──────────────────────────────────────┤
│  Tidewater 3         Context     $/M │
│    t…/clover-meadow     200k      $3 │
│  ✔ tid…/clover-peak     200k     $15 │
│▌ ✦ ti…/clover-brook     200k      $1 │
│  Local 1                             │
│  ● hearth/otter3        8.2k    free │
├──────────────────────────────────────┤
│ Not on this plan            [Use  ⏎] │
╰──────────────────────────────────────╯
    Replicas   3


[Save  ⌃ s]   Discard
```

No matches. `Clear search` empties the query, as Ctrl-u does.

```wireframe 80x18 id=models-none-80
Settings  vale-api

        Na╭─ ✦ Model  Used for this session ─────────────────────────╮
          │ juniper▏                                        0 of 140 │
      Regi├──────────────────────────────────────────────────────────┤        ▾
          │ No models match juniper                                  │
       Own│ ▐Clear search▌                                           │
          │                                                          │
     Timeo│                                                          │
          │                                                          │
      Noti│                                                          │        ▾
          ├──────────────────────────────────────────────────────────┤
   Log lev│                                    Cancel  esc  [Use  ⏎] │        ▾
          ╰──────────────────────────────────────────────────────────╯
    Replicas   3


[Save  ⌃ s]   Discard
```

```text
── chars ──
Settings  vale-api

        Na╭─ ✦ Model  Used for this session ─────────────────────────╮
          │ juniper▏                                        0 of 140 │
      Regi├──────────────────────────────────────────────────────────┤        ▾
          │ No models match juniper                                  │
       Own│ ▐Clear search▌                                           │
          │                                                          │
     Timeo│                                                          │
          │                                                          │
      Noti│                                                          │        ▾
          ├──────────────────────────────────────────────────────────┤
   Log lev│                                    Cancel  esc  [Use  ⏎] │        ▾
          ╰──────────────────────────────────────────────────────────╯
    Replicas   3


[Save  ⌃ s]   Discard
── style ──
xxxxxxxx..xxxxxxxx

........xxLL.k.bbbbb..dddd.ddd.dddd.ddddddd.LLLLLLLLLLLLLLLLLLLLLLLLLL
..........L.tttttttC........................................d.dd.ddd.L
......xxxxLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL........x
..........L.dd.dddddd.ddddd.ddddddd..................................L
.......xxxL.huuuuuuuuuuuuh...........................................L
..........L..........................................................L
.....xxxxxL..........................................................L
..........L..........................................................L
......xxxxL..........................................................L........x
..........LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
...xxx.xxxL....................................tttttt..ddd..xxxx..xx.L........x
..........LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
....xxxxxxxx...x


xxxxx..x.xx...xxxxxxx
── legend ──
.  default
x  fg=disabled -- the page behind a modal layer, or a disabled row or control
L  fg=border -- rings and rules
k  fg=accent -- icons, checks, scroll thumbs, and the caps of a primary button
b  fg=primary bold -- a title
d  fg=secondary -- keys, details, headers and captions
t  fg=primary -- a quiet button, a message that needs reading, or a preview
h  fg=surface -- a skeleton bar, or the caps of a raised control
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
C  fg=focus -- the caret, a stand-in for the terminal's own cursor
```

```wireframe 40x18 id=models-none-40
Settings  vale-api

╭─ ✦ Model ────────────────────────────╮
│ juniper▏                    0 of 140 │
├──────────────────────────────────────┤
│ No models match juniper              │
│ ▐Clear search▌                       │
│                                      │
│                                      │
│                                      │
│                                      │
├──────────────────────────────────────┤
│                Cancel  esc  [Use  ⏎] │
╰──────────────────────────────────────╯
    Replicas   3


[Save  ⌃ s]   Discard
```

### models-step-1

The program has added `quartz/lens-2`, dropped `hearth/otter3` and moved the selection. The sheet keeps its place and height.

```wireframe 80x18 id=models-step-1-80
Settings  vale-api

        Na╭─ ✦ Model  Used for this session ─────────────────────────╮
          │ cl▏                                             4 of 141 │
      Regi├──────────────────────────────────────────────────────────┤        ▾
          │  Tidewater 3                             Context     $/M │
       Own│    tidewater/clover-meadow ▐new▌            200k      $3 │
          │  ✔ tidewater/clover-peak ▐current▌          200k     $15 │
     Timeo│  ✦ tidewater/clover-brook ●  Not on th…     200k      $1 │
          │  Quartz 1                                                │
      Noti│▌   quartz/lens-2                            128k      $5 │        ▾
          ├──────────────────────────────────────────────────────────┤
   Log lev│                                    Cancel  esc  ▐Use  ⏎▌ │        ▾
          ╰──────────────────────────────────────────────────────────╯
    Replicas   3


[Save  ⌃ s]   Discard
```

```wireframe 40x18 id=models-step-1-40
Settings  vale-api

╭─ ✦ Model ────────────────────────────╮
│ cl▏                         4 of 141 │
├──────────────────────────────────────┤
│  Tidewater 3         Context     $/M │
│    t…/clover-meadow     200k      $3 │
│  ✔ tid…/clover-peak     200k     $15 │
│  ✦ ti…/clover-brook     200k      $1 │
│  Quartz 1                            │
│▌   quartz/lens-2        128k      $5 │
├──────────────────────────────────────┤
│                Cancel  esc  ▐Use  ⏎▌ │
╰──────────────────────────────────────╯
    Replicas   3


[Save  ⌃ s]   Discard
```

### sessions

The scopes have focus. `⚿` marks a scope that is locked.

```wireframe 120x22 id=sessions-120
Settings  vale-api
╭───────────────────────────────────────────────────────────────────────────────────────────────────────────────── esc ╮
│ Search sessions…                                                                                            5 of 140 │
├─────────────────────┬────────────────────────────────────────────────┬───────────────────────────────────────────────┤
│  Time               │ ▐Recent 12▌ Starred  Failed 2  More 2 ˅        │ Select a session to see its turns.            │
│    Today          4 │                                  Turns     Age │                                               │
│▌ ● This week     12 │  ▶ Release review  vale-api · …     14  12m34s │                                               │
│                     │▌ ⎇ blog-feed  vale-web               6   5m20s │                                               │
│  Owner              │  ≡ retry-queue ▐slow▌ ▐+3▌          31   1h30m │                                               │
│    Mine             │    docs/preview  Preview is st…      2   1m30s │                                               │
│    Team           ⚿ │    scratch ▐local▌ ▐● auto▌                    │                                               │
│                     │                                                │                                               │
│  ↺ Archived         │                                                │                                               │
│                     │                                                │                                               │
│                     │                                                │                                               │
│                     │                                                │                                               │
│                     │                                                │                                               │
│                     │                                                │                                               │
├─────────────────────┴────────────────────────────────────────────────┴───────────────────────────────────────────────┤
│ Filters  ▐✔ Errors▌ ▐● Slow▌                                                                                         │
╰──────────────────────────────────────────────────────────────────────────────────────────────────────────────────────╯
[Save  ⌃ s]   Discard
```

```text
── chars ──
Settings  vale-api
╭───────────────────────────────────────────────────────────────────────────────────────────────────────────────── esc ╮
│ Search sessions…                                                                                            5 of 140 │
├─────────────────────┬────────────────────────────────────────────────┬───────────────────────────────────────────────┤
│  Time               │ ▐Recent 12▌ Starred  Failed 2  More 2 ˅        │ Select a session to see its turns.            │
│    Today          4 │                                  Turns     Age │                                               │
│▌ ● This week     12 │  ▶ Release review  vale-api · …     14  12m34s │                                               │
│                     │▌ ⎇ blog-feed  vale-web               6   5m20s │                                               │
│  Owner              │  ≡ retry-queue ▐slow▌ ▐+3▌          31   1h30m │                                               │
│    Mine             │    docs/preview  Preview is st…      2   1m30s │                                               │
│    Team           ⚿ │    scratch ▐local▌ ▐● auto▌                    │                                               │
│                     │                                                │                                               │
│  ↺ Archived         │                                                │                                               │
│                     │                                                │                                               │
│                     │                                                │                                               │
│                     │                                                │                                               │
│                     │                                                │                                               │
│                     │                                                │                                               │
├─────────────────────┴────────────────────────────────────────────────┴───────────────────────────────────────────────┤
│ Filters  ▐✔ Errors▌ ▐● Slow▌                                                                                         │
╰──────────────────────────────────────────────────────────────────────────────────────────────────────────────────────╯
[Save  ⌃ s]   Discard
── style ──
xxxxxxxx..xxxxxxxx
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL.ddd.L
L.dddddd.ddddddddd............................................................................................d.dd.ddd.L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L..dddd...............L.jJJJJJJJJJjvvvvvvvvvvvvvvvvvvvvvvvvvvvvv.......L.tttttt.t.ttttttt.tt.ttt.ttt.tttttt............L
L...................d.L..................................ddddd.....ddd.L...............................................L
LBSBSSSSSSSSSSSSSSSTTSL..k.................dddddddd.d.d.....dd..dddddd.L...............................................L
L.....................LIiIiccciiiiiiiiIIIIIIIIiiiiiiiiiiiiiiiIiiiIIIIIiL...............................................L
L..ddddd..............L..w.............wzzzzw.aNNa..........dd...ddddd.L...............................................L
L.....................L....xxxxxxxxxxxx..yyyyyyy.yy.yyy......x...xxxxx.L...............................................L
L....xxxx...........x.L............oOOOOOo.apNNNNNa....................L...............................................L
L.....................L................................................L...............................................L
L..k..................L................................................L...............................................L
L.....................L................................................L...............................................L
L.....................L................................................L...............................................L
L.....................L................................................L...............................................L
L.....................L................................................L...............................................L
L.....................L................................................L...............................................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.ddddddd..jJJJJJJJJj.hlsssssh.........................................................................................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
xxxxx..x.xx...xxxxxxx
── legend ──
.  default
x  fg=disabled -- the page behind a modal layer, or a disabled row or control
L  fg=border -- rings and rules
d  fg=secondary -- keys, details, headers and captions
k  fg=accent -- icons, checks, scroll thumbs, and the caps of a primary button
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
t  fg=primary -- a quiet button, a message that needs reading, or a preview
B  fg=accent bg=selection.fill -- the selection bar, and an icon, a mark or a cap on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
I  fg=secondary bg=selection.inactive -- its bar, details and facts while another part has focus
i  bg=selection.inactive -- the current row while another part has focus
c  fg=accent bg=selection.inactive bold -- a match on the current row while another part has focus
w  fg=warning -- the warning tone
z  fg=contrast bg=warning bold -- a warning badge
a  fg=faint(secondary) -- the caps of an avatar or a quiet chip
N  fg=secondary bg=faint(secondary) -- an avatar's initials, or a quiet chip
y  fg=disabled italic -- why a row is disabled
o  fg=faint(accent) -- the caps of a pressed button or an active choice
O  fg=accent bg=faint(accent) -- a pressed button or an active choice
p  fg=accent bg=faint(secondary) -- a dot on a quiet chip
h  fg=surface -- a skeleton bar, or the caps of a raised control
l  fg=warning bg=surface -- a dot on a chip
s  bg=surface -- the label of a raised control
j  fg=selection.inactive -- the caps of the chosen tab, or a chip that is on, while its row has no focus
J  bg=selection.inactive bold -- the label of the chosen tab, or a chip that is on, while its row has no focus
```

```wireframe 80x22 id=sessions-80
Settings  vale-api
╭─ ┃This week ▾┃ ───────────────────────────────────────────────────────── esc ╮
│ Search sessions…                                                    5 of 140 │
├──────────────────────────────────────────────────────────────────────────────┤
│ ▐Recent 12▌ Starred  Failed 2  All 140  Archive                              │
│                                                                Turns     Age │
│  ▶ Release review  vale-api · 14 turns                            14  12m34s │
│▌ ⎇ blog-feed  vale-web                                             6   5m20s │
│  ≡ retry-queue ▐slow▌ ▐error▌ ▐beta▌ ▐+1▌  vale-worker            31   1h30m │
│    docs/preview  Preview is still building                         2   1m30s │
│    scratch ▐local▌ ▐● auto▌  no repo                                         │
│                                                                              │
│                                                                              │
│                                                                              │
├──────────────────────────────────────────────────────────────────────────────┤
│ Select a session to see its turns.                                           │
│                                                                              │
│                                                                              │
├──────────────────────────────────────────────────────────────────────────────┤
│ Filters  ▐✔ Errors▌ ▐● Slow▌                                                 │
╰──────────────────────────────────────────────────────────────────────────────╯
[Save  ⌃ s]   Discard
```

```text
── chars ──
Settings  vale-api
╭─ ┃This week ▾┃ ───────────────────────────────────────────────────────── esc ╮
│ Search sessions…                                                    5 of 140 │
├──────────────────────────────────────────────────────────────────────────────┤
│ ▐Recent 12▌ Starred  Failed 2  All 140  Archive                              │
│                                                                Turns     Age │
│  ▶ Release review  vale-api · 14 turns                            14  12m34s │
│▌ ⎇ blog-feed  vale-web                                             6   5m20s │
│  ≡ retry-queue ▐slow▌ ▐error▌ ▐beta▌ ▐+1▌  vale-worker            31   1h30m │
│    docs/preview  Preview is still building                         2   1m30s │
│    scratch ▐local▌ ▐● auto▌  no repo                                         │
│                                                                              │
│                                                                              │
│                                                                              │
├──────────────────────────────────────────────────────────────────────────────┤
│ Select a session to see its turns.                                           │
│                                                                              │
│                                                                              │
├──────────────────────────────────────────────────────────────────────────────┤
│ Filters  ▐✔ Errors▌ ▐● Slow▌                                                 │
╰──────────────────────────────────────────────────────────────────────────────╯
[Save  ⌃ s]   Discard
── style ──
xxxxxxxx..xxxxxxxx
LL.FsssssssssssF.LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL.ddd.L
L.dddddd.ddddddddd....................................................d.dd.ddd.L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.jJJJJJJJJJjvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvv.............................L
L................................................................ddddd.....ddd.L
L..k.................dddddddd.d.dd.ddddd............................dd..dddddd.L
LIiIiccciiiiiiiiIIIIIIIIiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiIiiiIIIIIiL
L..w.............wzzzzw.efffffe.nttttn.aNNa..ddddddddddd............dd...ddddd.L
L....xxxxxxxxxxxx..yyyyyyy.yy.yyyyy.yyyyyyyy.........................x...xxxxx.L
L............oOOOOOo.apNNNNNa..dd.dddd.........................................L
L..............................................................................L
L..............................................................................L
L..............................................................................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.RRRRRR.R.RRRRRRR.RR.RRR.RRR.RRRRRR...........................................L
L..............................................................................L
L..............................................................................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.ddddddd..jJJJJJJJJj.hlsssssh.................................................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
xxxxx..x.xx...xxxxxxx
── legend ──
.  default
x  fg=disabled -- the page behind a modal layer, or a disabled row or control
L  fg=border -- rings and rules
F  fg=focus bg=surface bold -- the edges of a scope control with focus, on its fill
s  bg=surface -- the label of a raised control
d  fg=secondary -- keys, details, headers and captions
k  fg=accent -- icons, checks, scroll thumbs, and the caps of a primary button
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
I  fg=secondary bg=selection.inactive -- its bar, details and facts while another part has focus
i  bg=selection.inactive -- the current row while another part has focus
c  fg=accent bg=selection.inactive bold -- a match on the current row while another part has focus
w  fg=warning -- the warning tone
z  fg=contrast bg=warning bold -- a warning badge
e  fg=error -- the error tone
f  fg=contrast bg=error bold -- an error badge
n  fg=info -- the info tone
t  fg=contrast bg=info bold -- an info badge
a  fg=faint(secondary) -- the caps of an avatar or a quiet chip
N  fg=secondary bg=faint(secondary) -- an avatar's initials, or a quiet chip
y  fg=disabled italic -- why a row is disabled
o  fg=faint(accent) -- the caps of a pressed button or an active choice
O  fg=accent bg=faint(accent) -- a pressed button or an active choice
p  fg=accent bg=faint(secondary) -- a dot on a quiet chip
R  fg=primary -- a quiet button, a message that needs reading, or a preview
h  fg=surface -- a skeleton bar, or the caps of a raised control
l  fg=warning bg=surface -- a dot on a chip
j  fg=selection.inactive -- the caps of the chosen tab, or a chip that is on, while its row has no focus
J  bg=selection.inactive bold -- the label of the chosen tab, or a chip that is on, while its row has no focus
```

```wireframe 40x22 id=sessions-40
Settings  vale-api
╭─ ┃This week ▾┃ ───────────────── esc ╮
│ Search sessions…            5 of 140 │
├──────────────────────────────────────┤
│ ▐Recent 12▌ Starred  More 3 ˅        │
│                        Turns     Age │
│  ▶ Release review         14  12m34s │
│▌ ⎇ blog-feed  vale-w…      6   5m20s │
│  ≡ retry-queue ▐+4▌       31   1h30m │
│    docs/preview            2   1m30s │
│    scratch ▐+2▌                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
├──────────────────────────────────────┤
│ Filters  ▐✔ Errors▌ ▐● Slow▌         │
╰──────────────────────────────────────╯
[Save  ⌃ s]   Discard
```

### sessions-strip

Chips with no room stand behind `…`, which counts the ones that are on.

```wireframe 40x22 id=sessions-strip-40
Settings  vale-api
╭─ ┃This week ▾┃ ───────────────── esc ╮
│ Search sessions…            5 of 140 │
├──────────────────────────────────────┤
│ ▐Recent 12▌ Starred  More 3 ˅        │
│                        Turns     Age │
│  ▶ Release review         14  12m34s │
│▌ ⎇ blog-feed  vale-w…      6   5m20s │
│  ≡ retry-queue ▐+4▌       31   1h30m │
│    docs/preview            2   1m30s │
│    scratch ▐+2▌                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
├──────────────────────────────────────┤
│ Filters  ▐✔ Errors▌ ▐● Slow▌  … +2   │
╰──────────────────────────────────────╯
[Save  ⌃ s]   Discard
```

### sessions-step-1

The preview has focus: the arrows scroll it, and its thumb on the ring is accent. At 40 columns there is no preview, so the rows have it.

```wireframe 80x22 id=sessions-step-1-80
Settings  vale-api
╭─  This week ▾  ───────────────────────────────────────────────────────── esc ╮
│ Search sessions…                                                    5 of 140 │
├──────────────────────────────────────────────────────────────────────────────┤
│ ▐Recent 12▌ Starred  Failed 2  All 140  Archive                              │
│                                                                Turns     Age │
│  ▶ Release review  vale-api · 14 turns                            14  12m34s │
│▌ ⎇ blog-feed  vale-web                                             6   5m20s │
│  ≡ retry-queue ▐slow▌ ▐error▌ ▐beta▌ ▐+1▌  vale-worker            31   1h30m │
│    docs/preview  Preview is still building                         2   1m30s │
│    scratch ▐local▌ ▐● auto▌  no repo                                         │
│                                                                              │
│                                                                              │
│                                                                              │
├──────────────────────────────────────────────────────────────────────────────┤
│ blog-feed: 6 turns, last one ran the tests.                                  █
│ 1  read the feed renderer                                                    │
│ 2  found the undated entry path                                              │
├──────────────────────────────────────────────────────────────────────────────┤
│ Filters  ▐✔ Errors▌ ▐● Slow▌                                                 │
╰──────────────────────────────────────────────────────────────────────────────╯
[Save  ⌃ s]   Discard
```

```text
── chars ──
Settings  vale-api
╭─  This week ▾  ───────────────────────────────────────────────────────── esc ╮
│ Search sessions…                                                    5 of 140 │
├──────────────────────────────────────────────────────────────────────────────┤
│ ▐Recent 12▌ Starred  Failed 2  All 140  Archive                              │
│                                                                Turns     Age │
│  ▶ Release review  vale-api · 14 turns                            14  12m34s │
│▌ ⎇ blog-feed  vale-web                                             6   5m20s │
│  ≡ retry-queue ▐slow▌ ▐error▌ ▐beta▌ ▐+1▌  vale-worker            31   1h30m │
│    docs/preview  Preview is still building                         2   1m30s │
│    scratch ▐local▌ ▐● auto▌  no repo                                         │
│                                                                              │
│                                                                              │
│                                                                              │
├──────────────────────────────────────────────────────────────────────────────┤
│ blog-feed: 6 turns, last one ran the tests.                                  █
│ 1  read the feed renderer                                                    │
│ 2  found the undated entry path                                              │
├──────────────────────────────────────────────────────────────────────────────┤
│ Filters  ▐✔ Errors▌ ▐● Slow▌                                                 │
╰──────────────────────────────────────────────────────────────────────────────╯
[Save  ⌃ s]   Discard
── style ──
xxxxxxxx..xxxxxxxx
LL.sssssssssssss.LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL.ddd.L
L.dddddd.ddddddddd....................................................d.dd.ddd.L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.jJJJJJJJJJjvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvv.............................L
L................................................................ddddd.....ddd.L
L..k.................dddddddd.d.dd.ddddd............................dd..dddddd.L
LIiIiccciiiiiiiiIIIIIIIIiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiIiiiIIIIIiL
L..w.............wzzzzw.efffffe.nttttn.aNNa..ddddddddddd............dd...ddddd.L
L....xxxxxxxxxxxx..yyyyyyy.yy.yyyyy.yyyyyyyy.........................x...xxxxx.L
L............oOOOOOo.apNNNNNa..dd.dddd.........................................L
L..............................................................................L
L..............................................................................L
L..............................................................................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.RRRRRRRRRR.R.RRRRRR.RRRR.RRR.RRR.RRR.RRRRRR..................................k
L.R..RRRR.RRR.RRRRR.RRRRRRR....................................................L
L.R..RRRRR.RRR.RRRRRRR.RRRRR.RRRR..............................................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.ddddddd..jJJJJJJJJj.hlsssssh.................................................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
xxxxx..x.xx...xxxxxxx
── legend ──
.  default
x  fg=disabled -- the page behind a modal layer, or a disabled row or control
L  fg=border -- rings and rules
s  bg=surface -- the label of a raised control
d  fg=secondary -- keys, details, headers and captions
k  fg=accent -- icons, checks, scroll thumbs, and the caps of a primary button
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
I  fg=secondary bg=selection.inactive -- its bar, details and facts while another part has focus
i  bg=selection.inactive -- the current row while another part has focus
c  fg=accent bg=selection.inactive bold -- a match on the current row while another part has focus
w  fg=warning -- the warning tone
z  fg=contrast bg=warning bold -- a warning badge
e  fg=error -- the error tone
f  fg=contrast bg=error bold -- an error badge
n  fg=info -- the info tone
t  fg=contrast bg=info bold -- an info badge
a  fg=faint(secondary) -- the caps of an avatar or a quiet chip
N  fg=secondary bg=faint(secondary) -- an avatar's initials, or a quiet chip
y  fg=disabled italic -- why a row is disabled
o  fg=faint(accent) -- the caps of a pressed button or an active choice
O  fg=accent bg=faint(accent) -- a pressed button or an active choice
p  fg=accent bg=faint(secondary) -- a dot on a quiet chip
R  fg=primary -- a quiet button, a message that needs reading, or a preview
h  fg=surface -- a skeleton bar, or the caps of a raised control
l  fg=warning bg=surface -- a dot on a chip
j  fg=selection.inactive -- the caps of the chosen tab, or a chip that is on, while its row has no focus
J  bg=selection.inactive bold -- the label of the chosen tab, or a chip that is on, while its row has no focus
```

```wireframe 40x22 id=sessions-step-1-40
Settings  vale-api
╭─  This week ▾  ───────────────── esc ╮
│ ▏earch sessions…            5 of 140 │
├──────────────────────────────────────┤
│ ▐Recent 12▌ Starred  More 3 ˅        │
│                        Turns     Age │
│  ▶ Release review         14  12m34s │
│▌ ⎇ blog-feed  vale-w…      6   5m20s │
│  ≡ retry-queue ▐+4▌       31   1h30m │
│    docs/preview            2   1m30s │
│    scratch ▐+2▌                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
├──────────────────────────────────────┤
│ Filters  ▐✔ Errors▌ ▐● Slow▌         │
╰──────────────────────────────────────╯
[Save  ⌃ s]   Discard
```

### screen

Cards on the whole window, with the preview below.

```wireframe 80x18 id=screen-80
╭─ ✦ Providers  Logins and keys ───────────────────────────────────────────────╮
│ q▏                                                                    3 of 6 │
├──────────────────────────────────────────────────────────────────────────────┤
│▌ ▐Ti▌ Tidewater                                                              │
│▌      ● API key set, 3 models                                                │
│  ▐Qu▌ Quartz                                                                 │
│       ● No key yet                                                           │
│  ▐He▌ Hearth                                                                 │
│       ● hearth is not running                                                │
│                                                                              │
│                                                                              │
├──────────────────────────────────────────────────────────────────────────────┤
│ Tidewater: 3 models, key kept in the keychain.                               │
│                                                                              │
│                                                                              │
├──────────────────────────────────────────────────────────────────────────────┤
│                                                                   Close  esc │
╰──────────────────────────────────────────────────────────────────────────────╯
```

```text
── chars ──
╭─ ✦ Providers  Logins and keys ───────────────────────────────────────────────╮
│ q▏                                                                    3 of 6 │
├──────────────────────────────────────────────────────────────────────────────┤
│▌ ▐Ti▌ Tidewater                                                              │
│▌      ● API key set, 3 models                                                │
│  ▐Qu▌ Quartz                                                                 │
│       ● No key yet                                                           │
│  ▐He▌ Hearth                                                                 │
│       ● hearth is not running                                                │
│                                                                              │
│                                                                              │
├──────────────────────────────────────────────────────────────────────────────┤
│ Tidewater: 3 models, key kept in the keychain.                               │
│                                                                              │
│                                                                              │
├──────────────────────────────────────────────────────────────────────────────┤
│                                                                   Close  esc │
╰──────────────────────────────────────────────────────────────────────────────╯
── style ──
LL.k.bbbbbbbbb..dddddd.ddd.dddd.LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.tC....................................................................d.dd.d.L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
LBSvNNvSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSL
LBSSSSSSGSTTTTTTTTTTTTTTTTTTTTTSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSL
L..aNNa.m......................................................................L
L.......w.dd.ddd.ddd...........................................................L
L..aNNa.xxxxxx.................................................................L
L.......x.yyyyyy.yy.yyy.yyyyyyy................................................L
L..............................................................................L
L..............................................................................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.tttttttttt.t.ttttttt.ttt.tttt.tt.ttt.ttttttttt...............................L
L..............................................................................L
L..............................................................................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L...................................................................ttttt..ddd.L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
L  fg=border -- rings and rules
k  fg=accent -- icons, checks, scroll thumbs, and the caps of a primary button
b  fg=primary bold -- a title
d  fg=secondary -- keys, details, headers and captions
t  fg=primary -- a quiet button, a message that needs reading, or a preview
B  fg=accent bg=selection.fill -- the selection bar, and an icon, a mark or a cap on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
v  fg=faint(secondary) bg=selection.fill -- the caps of a quiet chip on the current row
N  fg=secondary bg=faint(secondary) -- an avatar's initials, or a quiet chip
G  fg=success bg=selection.fill -- the success tone on the current row
T  fg=secondary bg=selection.fill -- keys and details on the current row
a  fg=faint(secondary) -- the caps of an avatar or a quiet chip
m  fg=accent bold -- a match
w  fg=warning -- the warning tone
x  fg=disabled -- the page behind a modal layer, or a disabled row or control
y  fg=disabled italic -- why a row is disabled
C  fg=focus -- the caret, a stand-in for the terminal's own cursor
```

```wireframe 40x18 id=screen-40
╭─ ✦ Providers ────────────────────────╮
│ q▏                            3 of 6 │
├──────────────────────────────────────┤
│▌ ▐Ti▌ Tidewater                      │
│▌      ● API key set, 3 models        │
│  ▐Qu▌ Quartz                         │
│       ● No key yet                   │
│  ▐He▌ Hearth                         │
│       ● hearth is not running        │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
├──────────────────────────────────────┤
│                           Close  esc │
╰──────────────────────────────────────╯
```

### timeline

`●` a person, `○` an answer, and a tool's own icon in its tone.

```wireframe 80x16 id=timeline-80
Settings  vale-api
╭─ Turns ───────────────────────────────────────────────────────────────── esc ╮
│ ▏earch turns…                                                         4 of 9 │
├──────────────────────────────────────────────────────────────────────────────┤
│  ● Stop the redirect loop  09:12                                             │
│▌ ϟ bash: run tests  3 failed                                                 │
│  ○ Patched the redirect  09:14                                               │
│  ϟ bash: run tests again  all passed                                         │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
╰──────────────────────────────────────────────────────────────────────────────╯
[Save  ⌃ s]   Discard
```

```text
── chars ──
Settings  vale-api
╭─ Turns ───────────────────────────────────────────────────────────────── esc ╮
│ ▏earch turns…                                                         4 of 9 │
├──────────────────────────────────────────────────────────────────────────────┤
│  ● Stop the redirect loop  09:12                                             │
│▌ ϟ bash: run tests  3 failed                                                 │
│  ○ Patched the redirect  09:14                                               │
│  ϟ bash: run tests again  all passed                                         │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
╰──────────────────────────────────────────────────────────────────────────────╯
[Save  ⌃ s]   Discard
── style ──
xxxxxxxx..xxxxxxxx
LL.bbbbb.LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL.ddd.L
L.Cddddd.dddddd.........................................................d.dd.d.L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L..k.........................ddddd.............................................L
LBSESSSSSSSSSSSSSSSSSSTTTTTTTTSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSL
L..d.......................ddddd...............................................L
L..g........................ddd.dddddd.........................................L
L..............................................................................L
L..............................................................................L
L..............................................................................L
L..............................................................................L
L..............................................................................L
L..............................................................................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
xxxxx..x.xx...xxxxxxx
── legend ──
.  default
x  fg=disabled -- the page behind a modal layer, or a disabled row or control
L  fg=border -- rings and rules
b  fg=primary bold -- a title
d  fg=secondary -- keys, details, headers and captions
k  fg=accent -- icons, checks, scroll thumbs, and the caps of a primary button
B  fg=accent bg=selection.fill -- the selection bar, and an icon, a mark or a cap on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
E  fg=error bg=selection.fill -- the error tone on the current row
T  fg=secondary bg=selection.fill -- keys and details on the current row
g  fg=success -- the success tone
C  fg=focus -- the caret, a stand-in for the terminal's own cursor
```

```wireframe 40x16 id=timeline-40
Settings  vale-api
╭─ Turns ───────────────────────── esc ╮
│ ▏earch turns…                 4 of 9 │
├──────────────────────────────────────┤
│  ● Stop the redirect loop  09:12     │
│▌ ϟ bash: run tests  3 failed         │
│  ○ Patched the redirect  09:14       │
│  ϟ bash: run tests again  all passed │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
╰──────────────────────────────────────╯
[Save  ⌃ s]   Discard
```

### tree

The tabs have focus. The guide of the selected row's parent is in `accent`.

```wireframe 80x16 id=tree-80
Settings  vale-api
╭─ Files ───────────────────────────────────────────────────────────────── esc ╮
│ main                                                                       5 │
├──────────────────────────────────────────────────────────────────────────────┤
│  Changed 2 ┃All┃                                                             │
│  ▾ src                                                                       │
│  │ ▾ lib ●                                                                   │
│▌ │ │ ● main.rs                                                               │
│  │ │   util.rs                                                               │
│  ▸ docs                                                                      │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
╰──────────────────────────────────────────────────────────────────────────────╯
[Save  ⌃ s]   Discard
```

```text
── chars ──
Settings  vale-api
╭─ Files ───────────────────────────────────────────────────────────────── esc ╮
│ main                                                                       5 │
├──────────────────────────────────────────────────────────────────────────────┤
│  Changed 2 ┃All┃                                                             │
│  ▾ src                                                                       │
│  │ ▾ lib ●                                                                   │
│▌ │ │ ● main.rs                                                               │
│  │ │   util.rs                                                               │
│  ▸ docs                                                                      │
│                                                                              │
│                                                                              │
│                                                                              │
│                                                                              │
╰──────────────────────────────────────────────────────────────────────────────╯
[Save  ⌃ s]   Discard
── style ──
xxxxxxxx..xxxxxxxx
LL.bbbbb.LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL.ddd.L
L.tttt.......................................................................d.L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.vvvvvvvvvvvHPPPH.............................................................L
L..d...........................................................................L
L..L.d.....k...................................................................L
LIiRRUUUicccciiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiL
L..L.k.........................................................................L
L..d...........................................................................L
L..............................................................................L
L..............................................................................L
L..............................................................................L
L..............................................................................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
xxxxx..x.xx...xxxxxxx
── legend ──
.  default
x  fg=disabled -- the page behind a modal layer, or a disabled row or control
L  fg=border -- rings and rules
b  fg=primary bold -- a title
d  fg=secondary -- keys, details, headers and captions
t  fg=primary -- a quiet button, a message that needs reading, or a preview
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
H  fg=focus bold -- the control that has focus: its heavy edges, and the label of its field
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
k  fg=accent -- icons, checks, scroll thumbs, and the caps of a primary button
I  fg=secondary bg=selection.inactive -- its bar, details and facts while another part has focus
i  bg=selection.inactive -- the current row while another part has focus
R  fg=border bg=selection.inactive -- a guide on the current row
U  fg=accent bg=selection.inactive -- the guide and the dot of the current row
c  fg=accent bg=selection.inactive bold -- a match on the current row while another part has focus
```

```wireframe 40x16 id=tree-40
Settings  vale-api
╭─ Files ───────────────────────── esc ╮
│ main                               5 │
├──────────────────────────────────────┤
│  Changed 2 ┃All┃                     │
│  ▾ src                               │
│  │ ▾ lib ●                           │
│▌ │ │ ● main.rs                       │
│  │ │   util.rs                       │
│  ▸ docs                              │
│                                      │
│                                      │
│                                      │
│                                      │
╰──────────────────────────────────────╯
[Save  ⌃ s]   Discard
```

### states

Loading: eight skeleton rows, and `…` after the title.

```wireframe 80x14 id=states-80
Settings  vale-api

        Na╭─ Services  … ─────────────────────────────────────── esc ╮
          │  ██████████████                                          │
      Regi│  █████████████████████                                   │        ▾
          │  ███████████████                                         │
       Own│  ██████████████████████                                  │
          │  ████████████████                                        │
     Timeo│  ███████████████████████                                 │
          │  █████████████████                                       │
      Noti│  ████████████████████████                                │        ▾
          ╰──────────────────────────────────────────────────────────╯

[Save  ⌃ s]   Discard
```

```text
── chars ──
Settings  vale-api

        Na╭─ Services  … ─────────────────────────────────────── esc ╮
          │  ██████████████                                          │
      Regi│  █████████████████████                                   │        ▾
          │  ███████████████                                         │
       Own│  ██████████████████████                                  │
          │  ████████████████                                        │
     Timeo│  ███████████████████████                                 │
          │  █████████████████                                       │
      Noti│  ████████████████████████                                │        ▾
          ╰──────────────────────────────────────────────────────────╯

[Save  ⌃ s]   Discard
── style ──
xxxxxxxx..xxxxxxxx

........xxLL.bbbbbbbb..d.LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL.ddd.L
..........L..hhhhhhhhhhhhhh..........................................L
......xxxxL..hhhhhhhhhhhhhhhhhhhhh...................................L........x
..........L..hhhhhhhhhhhhhhh.........................................L
.......xxxL..hhhhhhhhhhhhhhhhhhhhhh..................................L
..........L..hhhhhhhhhhhhhhhh........................................L
.....xxxxxL..hhhhhhhhhhhhhhhhhhhhhhh.................................L
..........L..hhhhhhhhhhhhhhhhh.......................................L
......xxxxL..hhhhhhhhhhhhhhhhhhhhhhhh................................L........x
..........LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL

xxxxx..x.xx...xxxxxxx
── legend ──
.  default
x  fg=disabled -- the page behind a modal layer, or a disabled row or control
L  fg=border -- rings and rules
b  fg=primary bold -- a title
d  fg=secondary -- keys, details, headers and captions
h  fg=surface -- a skeleton bar, or the caps of a raised control
```

```wireframe 40x14 id=states-40
Settings  vale-api

╭─ Services  … ─────────────────── esc ╮
│  ██████████████                      │
│  █████████████████████               │
│  ███████████████                     │
│  ██████████████████████              │
│  ████████████████                    │
│  ███████████████████████             │
│  █████████████████                   │
│  ████████████████████████            │
╰──────────────────────────────────────╯

[Save  ⌃ s]   Discard
```

### states-step-1

The load failed: the message in place of the rows, and no query line, since there is nothing to search.

```wireframe 80x12 id=states-step-1-80
Settings  vale-api

        Na╭─ Services ───────────────────────────────────────────────╮
          │ ✘ Could not load services: timeout                       │
      Regi│                                                          │        ▾
          │                                                          │
       Own├──────────────────────────────────────────────────────────┤
          │                                   Close  esc  ▐Retry  ⏎▌ │
     Timeo╰──────────────────────────────────────────────────────────╯


[Save  ⌃ s]   Discard
```

```text
── chars ──
Settings  vale-api

        Na╭─ Services ───────────────────────────────────────────────╮
          │ ✘ Could not load services: timeout                       │
      Regi│                                                          │        ▾
          │                                                          │
       Own├──────────────────────────────────────────────────────────┤
          │                                   Close  esc  ▐Retry  ⏎▌ │
     Timeo╰──────────────────────────────────────────────────────────╯


[Save  ⌃ s]   Discard
── style ──
xxxxxxxx..xxxxxxxx

........xxLL.bbbbbbbb.LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
..........L.e.ttttt.ttt.tttt.ttttttttt.eeeeeee.......................L
......xxxxL..........................................................L........x
..........L..........................................................L
.......xxxLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
..........L...................................ttttt..ddd..kPPPPPQQQk.L
.....xxxxxLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL


xxxxx..x.xx...xxxxxxx
── legend ──
.  default
x  fg=disabled -- the page behind a modal layer, or a disabled row or control
L  fg=border -- rings and rules
b  fg=primary bold -- a title
e  fg=error -- the error tone
t  fg=primary -- a quiet button, a message that needs reading, or a preview
d  fg=secondary -- keys, details, headers and captions
k  fg=accent -- icons, checks, scroll thumbs, and the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
```

```wireframe 40x12 id=states-step-1-40
Settings  vale-api

╭─ Services ───────────────────────────╮
│ ✘ Could not load services: timeout   │
│                                      │
│                                      │
├──────────────────────────────────────┤
│               Close  esc  ▐Retry  ⏎▌ │
╰──────────────────────────────────────╯


[Save  ⌃ s]   Discard
```

### states-step-2

Loaded, with nothing in it.

```wireframe 80x12 id=states-step-2-80
Settings  vale-api

        Na╭─ Services ───────────────────────────────────────────────╮
          │ ▏earch services…                                       0 │
      Regi├──────────────────────────────────────────────────────────┤        ▾
          │ No services yet                                          │
       Own│                                                          │
          ├──────────────────────────────────────────────────────────┤
     Timeo│                                Close  esc  ▐New host  ⇥▌ │
          ╰──────────────────────────────────────────────────────────╯

[Save  ⌃ s]   Discard
```

```wireframe 40x12 id=states-step-2-40
Settings  vale-api

╭─ Services ───────────────────────────╮
│ ▏earch services…                   0 │
├──────────────────────────────────────┤
│ No services yet                      │
│                                      │
├──────────────────────────────────────┤
│            Close  esc  ▐New host  ⇥▌ │
╰──────────────────────────────────────╯

[Save  ⌃ s]   Discard
```

### columns

Each format of a fact: text at the left of its column, everything else at the right, a share of one as a bar of six cells.

```wireframe 80x18 id=columns-80
Settings  vale-api
╭─ Fleet ───────────────────────────────────────────────────────────────── esc ╮
│ ▏earch services…                                                           3 │
├──────────────────────────────────────────────────────────────────────────────┤
│  Running 1,234      Owner          Runs  $/day  Health   Seen  Uptime  Share │
│▌ api  vale-api      Ada            272k    $12  █████░  09:14    2h6m    46% │
│  web  vale-web      Grace         14.5k     $3  ██░░░░  09:02      2m    24% │
│  Stopped 2                                                                   │
│  cron  vale-jobs    Ada               3     $0  ██████  08:45    1d1h     3% │
│                                                                              │
│                                                                              │
│                                                                              │
├──────────────────────────────────────────────────────────────────────────────┤
│ api: 272k runs today, health 82%.                                            │
│                                                                              │
│                                                                              │
╰──────────────────────────────────────────────────────────────────────────────╯
[Save  ⌃ s]   Discard
```

```text
── chars ──
Settings  vale-api
╭─ Fleet ───────────────────────────────────────────────────────────────── esc ╮
│ ▏earch services…                                                           3 │
├──────────────────────────────────────────────────────────────────────────────┤
│  Running 1,234      Owner          Runs  $/day  Health   Seen  Uptime  Share │
│▌ api  vale-api      Ada            272k    $12  █████░  09:14    2h6m    46% │
│  web  vale-web      Grace         14.5k     $3  ██░░░░  09:02      2m    24% │
│  Stopped 2                                                                   │
│  cron  vale-jobs    Ada               3     $0  ██████  08:45    1d1h     3% │
│                                                                              │
│                                                                              │
│                                                                              │
├──────────────────────────────────────────────────────────────────────────────┤
│ api: 272k runs today, health 82%.                                            │
│                                                                              │
│                                                                              │
╰──────────────────────────────────────────────────────────────────────────────╯
[Save  ⌃ s]   Discard
── style ──
xxxxxxxx..xxxxxxxx
LL.bbbbb.LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL.ddd.L
L.Cddddd.ddddddddd...........................................................d.L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L..ddddddd.ddddd......ddddd..........dddd..ddddd..dddddd...dddd..dddddd..ddddd.L
LBSSSSSSTTTTTTTTSSSSSSTTTSSSSSSSSSSSSTTTTSSSSTTTSSBBBBBTSSTTTTTSSSSTTTTSSSSTTTSL
L.......dddddddd......ddddd.........ddddd.....dd..kkdddd..ddddd......dd....ddd.L
L..ddddddd.d...................................................................L
L........ddddddddd....ddd...............d.....dd..kkkkkk..ddddd....dddd.....dd.L
L..............................................................................L
L..............................................................................L
L..............................................................................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.tttt.tttt.tttt.tttttt.tttttt.tttt............................................L
L..............................................................................L
L..............................................................................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
xxxxx..x.xx...xxxxxxx
── legend ──
.  default
x  fg=disabled -- the page behind a modal layer, or a disabled row or control
L  fg=border -- rings and rules
b  fg=primary bold -- a title
d  fg=secondary -- keys, details, headers and captions
B  fg=accent bg=selection.fill -- the selection bar, and an icon, a mark or a cap on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
k  fg=accent -- icons, checks, scroll thumbs, and the caps of a primary button
t  fg=primary -- a quiet button, a message that needs reading, or a preview
C  fg=focus -- the caret, a stand-in for the terminal's own cursor
```

```wireframe 40x18 id=columns-40
Settings  vale-api
╭─ Fleet ───────────────────────── esc ╮
│ ▏earch services…                   3 │
├──────────────────────────────────────┤
│  Running 1,234          Runs  Health │
│▌ api  vale-api          272k  █████░ │
│  web  vale-web         14.5k  ██░░░░ │
│  Stopped 2                           │
│  cron  vale-jobs           3  ██████ │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
╰──────────────────────────────────────╯
[Save  ⌃ s]   Discard
```

### actions

The bar with every look of a button, and a question that stands in the row it is about. The action is destructive, so the question starts on the button that keeps: `y` removes, and Enter and Escape keep.

```wireframe 80x16 id=actions-80
Settings  vale-api
╭─ ▶ Jobs  vale-api ───────────────────────────────────────────────────────────╮
│ job                                                                  3 of 14 │
├──────────────────────────────────────────────────────────────────────────────┤
│  ▶ build  12s                                                                │
│▌ Delete 2 jobs?                                      ❯Keep  esc  ▐Remove  y▌ │
│  ▶ migrate  locked                                                           │
│                                                                              │
│                                                                              │
│                                                                              │
├──────────────────────────────────────────────────────────────────────────────┤
│ Show  ▐✔ All▌ ┃● Failed┃                                                     │
├──────────────────────────────────────────────────────────────────────────────┤
│                        Close  esc  ▐Pause  ⇧ p▌  [Retry]  ▐Delete▌  ▐Run  ⏎▌ │
╰──────────────────────────────────────────────────────────────────────────────╯
[Save  ⌃ s]   Discard
```

```text
── chars ──
Settings  vale-api
╭─ ▶ Jobs  vale-api ───────────────────────────────────────────────────────────╮
│ job                                                                  3 of 14 │
├──────────────────────────────────────────────────────────────────────────────┤
│  ▶ build  12s                                                                │
│▌ Delete 2 jobs?                                      ❯Keep  esc  ▐Remove  y▌ │
│  ▶ migrate  locked                                                           │
│                                                                              │
│                                                                              │
│                                                                              │
├──────────────────────────────────────────────────────────────────────────────┤
│ Show  ▐✔ All▌ ┃● Failed┃                                                     │
├──────────────────────────────────────────────────────────────────────────────┤
│                        Close  esc  ▐Pause  ⇧ p▌  [Retry]  ▐Delete▌  ▐Run  ⏎▌ │
╰──────────────────────────────────────────────────────────────────────────────╯
[Save  ⌃ s]   Discard
── style ──
xxxxxxxx..xxxxxxxx
LL.k.bbbb..dddddddd.LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.ttt..................................................................d.dd.dd.L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L..g........ddd................................................................L
Lr.bbbbbb.b.bbbbb......................................Htttt..ddd..jJJJJJJJJJj.L
L..x.xxxxxxx..xxxxxx...........................................................L
L..............................................................................L
L..............................................................................L
L..............................................................................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.dddd..oOOOOOo.HFsssssssH.....................................................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L........................ttttt..ddd..oOOOOOOOOOOo..xxxxxxx..jJJJJJJj..kPPPQQQk.L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
xxxxx..x.xx...xxxxxxx
── legend ──
.  default
x  fg=disabled -- the page behind a modal layer, or a disabled row or control
L  fg=border -- rings and rules
k  fg=accent -- icons, checks, scroll thumbs, and the caps of a primary button
b  fg=primary bold -- a title
d  fg=secondary -- keys, details, headers and captions
t  fg=primary -- a quiet button, a message that needs reading, or a preview
g  fg=success -- the success tone
r  fg=destructive -- a danger row
j  fg=faint(destructive) -- the caps of a danger button
J  fg=destructive bg=faint(destructive) -- a danger button
o  fg=faint(accent) -- the caps of a pressed button or an active choice
O  fg=accent bg=faint(accent) -- a pressed button or an active choice
H  fg=focus bold -- the control that has focus: its heavy edges, and the label of its field
F  fg=error bg=surface -- a dot on a chip
s  bg=surface -- the label of a raised control
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
```

```wireframe 40x16 id=actions-40
Settings  vale-api
╭─ ▶ Jobs ──────────────────────── esc ╮
│ job                          3 of 14 │
├──────────────────────────────────────┤
│  ▶ build  12s                        │
│▌ Delete 2 jobs?      ❯Keep  ▐Remove▌ │
│  ▶ migrate  locked                   │
│                                      │
│                                      │
│                                      │
├──────────────────────────────────────┤
│ Show  ▐✔ All▌ ┃● Failed┃             │
├──────────────────────────────────────┤
│    ▐Pause▌  [Retry]  ▐Delete▌  ▐Run▌ │
╰──────────────────────────────────────╯
[Save  ⌃ s]   Discard
```

### preview-cards

```wireframe 80x17 id=preview-cards-80
Settings  vale-api

        Na╭─ ⚷ Sign in to your providers  You can connect mor… ─ esc ╮
          │ ▏earch providers…                                3 of 96 │
      Regi├──────────────────────────────────────────────────────────┤        ▾
          │  ▐QP▌ Quartz Plus/Pro                                    │
       Own│       ● Not configured                                   │
          │▌ ▐TC▌ Tidewater (Clover Pro/Max)                         │
     Timeo│▌      ● Signed in                                        │
          │  ▐LA▌ Larkspur (Coding Plan)                             │
      Noti│       ● Not configured                                   │        ▾
          ├──────────────────────────────────────────────────────────┤
   Log lev│                                                ▐Sign in▌ │        ▾
          ╰──────────────────────────────────────────────────────────╯


[Save  ⌃ s]   Discard
```

```wireframe 40x17 id=preview-cards-40
Settings  vale-api

╭─ ⚷ Sign in to your providers ─── esc ╮
│ ▏earch providers…            3 of 96 │
├──────────────────────────────────────┤
│  ▐QP▌ Quartz Plus/Pro                │
│       ● Not configured               │
│▌ ▐TC▌ Tidewater (Clover Pro/Max)     │
│▌      ● Signed in                    │
│  ▐LA▌ Larkspur (Coding Plan)         │
│       ● Not configured               │
├──────────────────────────────────────┤
│                            ▐Sign in▌ │
╰──────────────────────────────────────╯


[Save  ⌃ s]   Discard
```

### preview-rows-with-a-preview

```wireframe 80x17 id=preview-rows-with-a-preview-80
Settings  vale-api

        Na╭─ ↺ Sessions ─────────────────────────────────────────────╮
          │ fix▏                                                   2 │
      Regi├──────────────────────────────────────────────────────────┤        ▾
          │  Earlier 2                                   When   Size │
       Own│  ✔ Add a greet function                       now  2.0KB │
          │▌ ↺ Fix the flaky upload test                   1d  4.0KB │
     Timeo├──────────────────────────────────────────────────────────┤
          │ Fix the flaky upload test                                │
      Noti│                                                          │        ▾
          │                                                          │
   Log lev├──────────────────────────────────────────────────────────┤        ▾
          │                                     Close  esc  ▐Resume▌ │
          ╰──────────────────────────────────────────────────────────╯

[Save  ⌃ s]   Discard
```

```wireframe 40x17 id=preview-rows-with-a-preview-40
Settings  vale-api

╭─ ↺ Sessions ─────────────────────────╮
│ fix▏                               2 │
├──────────────────────────────────────┤
│  Earlier 2               When   Size │
│  ✔ Add a greet function   now  2.0KB │
│▌ ↺ Fix the flaky uploa…    1d  4.0KB │
├──────────────────────────────────────┤
│                 Close  esc  ▐Resume▌ │
╰──────────────────────────────────────╯

   Log level   info                   ▾



[Save  ⌃ s]   Discard
```

### preview-crowded-chips

More rows than lines: the thumb stands in the sheet's right edge, from the first line that scrolls.

```wireframe 80x22 id=preview-crowded-chips-80
Settings  vale-api
╭─ ▣ Select model ──────────────────────────────────────────────────────── esc ╮
│ ▏earch, @ for roles…                                                20 of 21 │
├──────────────────────────────────────────────────────────────────────────────┤
│  Recent 12                                         Int  t/s   Ctx        $/M │
│▌ ✔ clover-peak-5-5 ▐default▌ ▐slow▌ ▐plan▌ ▐+2▌     59   53    1M      $4·20 █
│    clover-brook-5-5 ▐smol▌ ▐● commit▌ ▐+8▌          37  194    1M   $0.1·0.5 █
│    clover-meadow-5-5 ▐medium▌                       55   75    1M      $2·10 █
│    clover-ridge-5-2 ▐x-large▌                       65   88    1M      $8·40 █
│    clover-ridge-5-1                                 49   71    1M     $10·50 █
│    clover-peak-5                                    44   63    1M      $5·25 █
│    clover-meadow-5 ▐new▌ ▐beta▌ ▐ctx>200k▌               87    1M      $2·10 █
│    clover-brook-4-5                                      51  200k       $1·5 █
│    clover-meadow-4-5                                41   69  200k      $3·15 █
│    clover-peak-4-1                                  38   30  200k     $15·75 █
│    clover-peak-4                                    36   28  200k     $15·75 │
│    clover-meadow-4                                  35   65  200k      $3·15 │
│  All 8                                                                       │
│    clover-3-7-meadow                                33   60  200k      $3·15 │
│    clover-3-5-brook                                     110  200k     $0.8·4 │
╰──────────────────────────────────────────────────────────────────────────────╯
[Save  ⌃ s]   Discard
```

```text
── chars ──
Settings  vale-api
╭─ ▣ Select model ──────────────────────────────────────────────────────── esc ╮
│ ▏earch, @ for roles…                                                20 of 21 │
├──────────────────────────────────────────────────────────────────────────────┤
│  Recent 12                                         Int  t/s   Ctx        $/M │
│▌ ✔ clover-peak-5-5 ▐default▌ ▐slow▌ ▐plan▌ ▐+2▌     59   53    1M      $4·20 █
│    clover-brook-5-5 ▐smol▌ ▐● commit▌ ▐+8▌          37  194    1M   $0.1·0.5 █
│    clover-meadow-5-5 ▐medium▌                       55   75    1M      $2·10 █
│    clover-ridge-5-2 ▐x-large▌                       65   88    1M      $8·40 █
│    clover-ridge-5-1                                 49   71    1M     $10·50 █
│    clover-peak-5                                    44   63    1M      $5·25 █
│    clover-meadow-5 ▐new▌ ▐beta▌ ▐ctx>200k▌               87    1M      $2·10 █
│    clover-brook-4-5                                      51  200k       $1·5 █
│    clover-meadow-4-5                                41   69  200k      $3·15 █
│    clover-peak-4-1                                  38   30  200k     $15·75 █
│    clover-peak-4                                    36   28  200k     $15·75 │
│    clover-meadow-4                                  35   65  200k      $3·15 │
│  All 8                                                                       │
│    clover-3-7-meadow                                33   60  200k      $3·15 │
│    clover-3-5-brook                                     110  200k     $0.8·4 │
╰──────────────────────────────────────────────────────────────────────────────╯
[Save  ⌃ s]   Discard
── style ──
xxxxxxxx..xxxxxxxx
LL.k.bbbbbb.bbbbb.LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL.ddd.L
L.Cdddddd.d.ddd.dddddd................................................dd.dd.dd.L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L..dddddd.dd.........................................ddd..ddd...ddd........ddd.L
LBSBSSSSSSSSSSSSSSSSSqOOOOOOOqSqOOOOqSqOOOOqSvNNvSSSSSTTSSSTTSSSSTTSSSSSSTTTTTSk
L.....................oOOOOo.aNNNNNNNNa.aNNa..........dd..ddd....dd...dddddddd.k
L......................oOOOOOOo.......................dd...dd....dd......ddddd.k
L.....................oOOOOOOOo.......................dd...dd....dd......ddddd.k
L.....................................................dd...dd....dd.....dddddd.k
L.....................................................dd...dd....dd......ddddd.k
L....................kPPPk.wzzzzw.wzzzzzzzzw...............dd....dd......ddddd.k
L..........................................................dd..dddd.......dddd.k
L.....................................................dd...dd..dddd......ddddd.k
L.....................................................dd...dd..dddd.....dddddd.k
L.....................................................dd...dd..dddd.....dddddd.L
L.....................................................dd...dd..dddd......ddddd.L
L..ddd.d.......................................................................L
L.....................................................dd...dd..dddd......ddddd.L
L.........................................................ddd..dddd.....dddddd.L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
xxxxx..x.xx...xxxxxxx
── legend ──
.  default
x  fg=disabled -- the page behind a modal layer, or a disabled row or control
L  fg=border -- rings and rules
k  fg=accent -- icons, checks, scroll thumbs, and the caps of a primary button
b  fg=primary bold -- a title
d  fg=secondary -- keys, details, headers and captions
B  fg=accent bg=selection.fill -- the selection bar, and an icon, a mark or a cap on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
q  fg=faint(accent) bg=selection.fill -- the caps of an active choice on the current row
O  fg=accent bg=faint(accent) -- a pressed button or an active choice
v  fg=faint(secondary) bg=selection.fill -- the caps of a quiet chip on the current row
N  fg=secondary bg=faint(secondary) -- an avatar's initials, or a quiet chip
T  fg=secondary bg=selection.fill -- keys and details on the current row
o  fg=faint(accent) -- the caps of a pressed button or an active choice
a  fg=faint(secondary) -- the caps of an avatar or a quiet chip
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
w  fg=warning -- the warning tone
z  fg=contrast bg=warning bold -- a warning badge
C  fg=focus -- the caret, a stand-in for the terminal's own cursor
```

```wireframe 40x22 id=preview-crowded-chips-40
Settings  vale-api
╭─ ▣ Select model ──────────────── esc ╮
│ ▏earch, @ for roles…        20 of 21 │
├──────────────────────────────────────┤
│  Recent 12                  Int  t/s │
│▌ ✔ clover-peak-5-5 ▐+5▌      59   53 █
│    clover-brook-5-5 ▐+10▌    37  194 █
│    clover-meadow-5-5 ▐+1▌    55   75 █
│    clover-ridge-5-2 ▐+1▌     65   88 █
│    clover-ridge-5-1          49   71 █
│    clover-peak-5             44   63 █
│    clover-meadow-5 ▐+3▌           87 █
│    clover-brook-4-5               51 █
│    clover-meadow-4-5         41   69 █
│    clover-peak-4-1           38   30 █
│    clover-peak-4             36   28 │
│    clover-meadow-4           35   65 │
│  All 8                               │
│    clover-3-7-meadow         33   60 │
│    clover-3-5-brook              110 │
╰──────────────────────────────────────╯
[Save  ⌃ s]   Discard
```

### preview-mention-palette

Not modal: a small ring over the line being typed, with no head and no query of its own. The editor keeps the caret and every key but ↑, ↓, Enter, Tab and Escape, and PgUp and PgDn while the list pages. It opens upward, so the best match is the row nearest the caret.

Not drawn yet: a picker has no `modal`, `search`, `anchor`, `flow` or `completion` in Swift, so these two pictures are the proposal and nothing pins them.

```text standalone
── chars ──
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform

╭──────────────────────────────────────╮
│  src/fields.rs  4 KB                 │
│  docs/fieldwork.md  2 KB             │                                      ▾
│▌ docs/field.md  9 KB                 │
╰──────────────────────────────────────╯                                      ▾
────────────────────────────────────────────────────────────────────────────────
> Review @fie▏
── style ──
bbbbbbbb..dddddddd

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu
L..ddddmmm........d.dd.................L
L..dddddmmm...........d.dd.............Luuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu
LBSTTTTTMMMSSSSSSSTTTTSSSSSSSSSSSSSSSSSL
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
k............C
── legend ──
.  default
L  fg=border -- rings and rules
k  fg=accent -- icons, checks and scroll thumbs
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
B  fg=accent bg=selection.fill -- the selection bar, and an icon or mark on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
M  fg=accent bg=selection.fill bold -- a match on the current row
m  fg=accent bold -- a match
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
C  fg=focus -- the caret, a stand-in for the terminal's own cursor
```

```text
Settings  vale-api

        Name   vale-api

      Region   eu-west-1              ▾

       Owner   platform

╭──────────────────────────────────────╮
│  src/fields.rs  4 KB                 │
│  docs/fieldwork.md  2 KB             │
│▌ docs/field.md  9 KB                 │
╰──────────────────────────────────────╯
────────────────────────────────────────
> Review @fie▏
```

## ASCII

```wireframe 80x18 id=ascii-80
Settings  vale-api

        Na+- Model  Used for this session ---------------------------+
          | cl|                                             4 of 140 |
      Regi+----------------------------------------------------------+        v
          |  Tidewater 3                             Context     $/M |
       Own|>   tidewater/clover-meadow [new]            200k      $3 |
          |  x tidewater/clover-peak [current]          200k     $15 |
     Timeo|    tidewater/clover-brook  Not on this~     200k      $1 |
          |  Local 1                                                 |
      Noti|    hearth/otter3  hearth is not running     8.2k    free |        v
          +----------------------------------------------------------+
   Log lev|                                Cancel  esc  [Use  enter] |        v
          +----------------------------------------------------------+
    Replicas   3


[Save  ctrl-s]   Discard
```

```wireframe 40x18 id=ascii-40
Settings  vale-api

+- Model ------------------------------+
| cl|                         4 of 140 |
+--------------------------------------+
|  Tidewater 3         Context     $/M |
|>   t~/clover-meadow     200k      $3 |
|  x tid~/clover-peak     200k     $15 |
|    ti~/clover-brook     200k      $1 |
|  Local 1                             |
|    hearth/otter3        8.2k    free |
+--------------------------------------+
|            Cancel  esc  [Use  enter] |
+--------------------------------------+
    Replicas   3


[Save  ctrl-s]   Discard
```

## Without colour

The page behind is `dim`, the selected row is reverse video after its `▌`, a match is bold, and a disabled row is `dim`. A control with focus has a heavy bar, `┃`, at each end.

```wireframe 40x18 id=mono-40
Settings  vale-api

╭─ ✦ Model ────────────────────────────╮
│ cl▏                         4 of 140 │
├──────────────────────────────────────┤
│  Tidewater 3         Context     $/M │
│▌   t…/clover-meadow     200k      $3 │
│  ✔ tid…/clover-peak     200k     $15 │
│  ✦ ti…/clover-brook     200k      $1 │
│  Local 1                             │
│  ● hearth/otter3        8.2k    free │
├──────────────────────────────────────┤
│                Cancel  esc  ▐Use  ⏎▌ │
╰──────────────────────────────────────╯
    Replicas  │3                       │


[Save  ⌃ s]   Discard
```

```text
── chars ──
Settings  vale-api

╭─ ✦ Model ────────────────────────────╮
│ cl▏                         4 of 140 │
├──────────────────────────────────────┤
│  Tidewater 3         Context     $/M │
│▌   t…/clover-meadow     200k      $3 │
│  ✔ tid…/clover-peak     200k     $15 │
│  ✦ ti…/clover-brook     200k      $1 │
│  Local 1                             │
│  ● hearth/otter3        8.2k    free │
├──────────────────────────────────────┤
│                Cancel  esc  ▐Use  ⏎▌ │
╰──────────────────────────────────────╯
    Replicas  │3                       │


[Save  ⌃ s]   Discard
── style ──
qqqqqqqq..qqqqqqqq

qq.K.KKKKK.qqqqqqqqqqqqqqqqqqqqqqqqqqqqq
q.............................q.qq.qqq.q
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
q..qqqqqqqqq.q.........qqqqqqq.....qqq.q
qKZZZTTTBBZZZZZZZZZZZZZZZZTTTTZZZZZZTTZq
q..K.qqqqqKK..............qqqq.....qqq.q
q..q.qqqqqqqqqqqqqqqq.....qqqq......qq.q
q..qqqqq.q.............................q
q..q.qqqqqqqqqqqqq........qqqq....qqqq.q
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
q........................qqq...BBBBBB..q
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
....qqqqqqqq..qq.......................q


qqqqq..q.qq...qqqqqqq
── legend ──
.  default
q  dim -- rings, rules, secondary text, the page behind, and a disabled row
K  bold -- the title, an icon, a match, and the selection bar
Z  reverse -- the current row after its bar
T  dim reverse -- details on the current row
B  bold reverse -- a match on the current row, or the main button
```

## Key table

| Key                           | Precondition                                                                                    | Effect                                                                                                                                | Consumed |
| ----------------------------- | ----------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| text, Backspace, ←, →, Ctrl-u | rows have focus, a query line                                                                   | edits the query, with the keys of an [Input](input.md)                                                                                | yes      |
| Ctrl-Shift-z, Ctrl-_, Ctrl-y  | rows have focus, a query line                                                                   | [takes back](input.md#undo) an edit of the query, `Clear search` too, or makes it again; nothing with no such edit                    | yes      |
| a letter or a digit           | another part has focus                                                                          | an action's own key; else into the query, and focus goes to the rows                                                                  | yes      |
| ↑, ↓                          | rows have focus                                                                                 | previous or next row, disabled ones too, headers skipped; stops at the ends                                                           | yes      |
| PgUp, PgDn                    | rows have focus                                                                                 | a page                                                                                                                                | yes      |
| Ctrl-Home, Ctrl-End           | rows have focus                                                                                 | first or last row; Home and End alone when there is no query line                                                                     | yes      |
| →, ←                          | `tree`, the query empty                                                                         | opens the folder, or goes into it; closes it, or goes to its parent                                                                   | yes      |
| Enter                         | rows have focus, an enabled row                                                                 | `activate`, and the bar's Enter action                                                                                                | yes      |
| Enter                         | rows have focus, a disabled row or none, or the rows load                                       | nothing                                                                                                                               | yes      |
| Enter                         | rows have focus, an error stands in place of them                                               | the bar's Enter action, such as `Retry`                                                                                               | yes      |
| Tab, Shift-Tab                | no action has the key                                                                           | next or previous part, round from the last to the first                                                                               | yes      |
| ↑, ↓                          | scopes have focus                                                                               | previous or next enabled scope; from a disabled one, the nearest enabled one on that side                                             | yes      |
| ←, →                          | tabs or strip have focus                                                                        | previous or next tab; previous or next chip, past the last one the `…`, and back                                                      | yes      |
| Space, Enter                  | strip has focus, on a chip                                                                      | turns the chip on or off                                                                                                              | yes      |
| Enter, Space, ↓               | strip has focus, on its `…`                                                                     | opens the chips with no room as a menu                                                                                                | yes      |
| Enter, ↓                      | the head's control has focus                                                                    | opens its menu                                                                                                                        | yes      |
| ↑, ↓, PgUp, PgDn, Home, End   | preview has focus                                                                               | scrolls it                                                                                                                            | yes      |
| an action's key               | the action enabled; a single letter only while the rows have no focus or there is no query line | that action                                                                                                                           | yes      |
| Enter                         | a question stands in a row in sight                                                             | presses the button with the cursor, which starts on the one that keeps a destructive question's row and on the other one of any other | yes      |
| `y`                           | a question stands in a row in sight                                                             | does it; every key but those of this table's question rows and Ctrl-C does nothing                                                    | yes      |
| ←, →, Tab, Shift-Tab          | a question stands in a row in sight                                                             | ← goes to the button that keeps the row, → to the other; Tab goes between them                                                        | yes      |
| Escape                        | a question stands in a row                                                                      | keeps the row; the sheet stays                                                                                                        | yes      |
| Escape                        | else                                                                                            | closes the sheet                                                                                                                      | yes      |
| Ctrl-C                        | always                                                                                          | passes to the program                                                                                                                 | no       |
| any other key                 | always                                                                                          | nothing                                                                                                                               | yes      |

**Acting once.** A key that chooses, opens or does an action acts once, in a picker's menu and in a search panel: its repeats do nothing more, whatever row is under them by then. A held Enter can still act twice: see [Held keys and double clicks](../guide.md#held-keys-and-double-clicks).

## Mouse table

Regions are the callouts of `models-80` and the parts of `sessions-120`. A press gives its part focus.

| Event      | Region                                | Precondition                             | Effect                                                                                                                                                              | Consumed |
| ---------- | ------------------------------------- | ---------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| click      | Row                                   | no question stands in one                | selects it on the press; the second press of a click activates it, and under [`.firstPress`](../guide.md#activating-a-row) its release on the same row activates it | yes      |
| click      | Disabled row                          | no question stands in one                | selects it; never activates                                                                                                                                         | yes      |
| click      | Group                                 | always                                   | nothing                                                                                                                                                             | yes      |
| click      | a folder's `▾` `▸`                    | `tree`, and the folder can open or close | opens or closes the folder; the selection stays. Otherwise it is a click on the row                                                                                 | yes      |
| click      | Query                                 | always                                   | puts the caret there                                                                                                                                                | yes      |
| click      | a scope, a tab, a chip                | enabled                                  | chooses it; the chip turns on or off                                                                                                                                | yes      |
| click      | `More 2 ˅` of the tabs                | always                                   | opens the tabs with no room as a menu                                                                                                                               | yes      |
| click      | the strip's `…`                       | chips have no room                       | opens them as a menu                                                                                                                                                | yes      |
| click      | the head's control                    | always                                   | opens its menu                                                                                                                                                      | yes      |
| click      | a button of the bar, or of a question | let go on the button it was pressed on   | that action; the rest of the multiple click that opened a question answers nothing                                                                                  | yes      |
| click      | `esc`                                 | always                                   | closes the sheet                                                                                                                                                    | yes      |
| click      | Outside                               | always                                   | closes the sheet; the press goes no further                                                                                                                         | yes      |
| move       | Row                                   | enabled                                  | draws it hovered; the selection stays, since it drives the preview                                                                                                  | yes      |
| move       | A tab, a chip, `More`, `…`, a control | always                                   | underlines it                                                                                                                                                       | yes      |
| wheel-up   | the rows, the scopes or the preview   | it scrolls                               | scrolls what is under the pointer, not the selection                                                                                                                | yes      |
| wheel-down | the rows, the scopes or the preview   | it scrolls                               | scrolls what is under the pointer, not the selection                                                                                                                | yes      |
| wheel-down | Outside                               | always                                   | nothing                                                                                                                                                             | yes      |

Rows and scopes under the pointer take the `hover` fill, without colour an underline on the label; the selected one keeps its selection fill, and a disabled one shows nothing. Tabs, chips, `More`, the strip's `…`, the head's control, the buttons of the bar and of a question, and `esc` in the head underline, as a [Button](button.md#mouse-table) does. The query has no hover look.

### Touch

A swipe scrolls the rows, which the terminal sends as wheel events, and activates nothing. On a phone the program sets `.firstPress`, so one tap chooses, and `esc` or `Cancel` is the way out by tap; a press outside is not there when the sheet is as wide as the window. The query has the terminal's cursor, so the keyboard stays up; the sheet then takes the rows that are left, and gives up its parts in the order [Sizing](#sizing) says.

## What it reports

- `edit` with the query's text and its caret, a character offset into that text, for each change a person makes to the query.
- `select` with the row's id, when a person moves the selection. When rows change under a new query, or the selected row goes, another takes its place: the first match; or the row a person had just moved to, the next row, else the one before. A row that comes back is selected again if the program still says so. The answer to a query that has the same rows and hits, or only adds rows after them, leaves the selection. A sheet that matches by itself sends it right after `edit`. Where the program sent the rows, the sheet draws the new row as selected at once and sends `select` before the next event a person causes, since a view reports nothing between events (owner to weigh). A program that draws a preview selects a listed row itself when it changes the rows, or the preview stays the old row's until that event.
- `activate` with the row's id, for Enter and a press that activates. An action bound to Enter sends its `action` in place of it. A second press on a row does exactly what Enter does, so with such an action it sends that `action` (owner to weigh).
- `action` with the action's id, or a question's `ok` and `cancel`, or `clear` for `Clear search`, which sends an empty `edit` too. A question is about the row that is selected when it is asked, to which the sheet scrolls: `ok` comes once, right after a `select` of that row, so a program that is late still has it selected (owner to weigh). That `select` must leave the question up, or the `ok` finds none to answer. When the row goes or the program selects another, the question closes and the sheet sends `cancel` before the next event a person causes. The sheet does not close a question merely because the program has not answered a `select`: it cannot tell a refusal from a late answer, and a program that refuses could then never ask.
- `scope`, `tab` and `toggle` with the id a person chose; `toggle` for a chip and for a folder.
- `action` with the id of the action bound to Escape, else `close`, when a person closes the sheet. The sheet closes at once.

The selection, the scope, the tab and the chips show what the program says and nothing else: each moves when the program answers its event with a new value.

## Filtering

When the program sends `total` or `hits` it does the matching: the sheet lists the rows it is given, in the order given, and marks the `hits`. When it sends neither, the sheet matches each label itself, letter case ignored.

## State model

| State                 | Owner                                | Type             | Reset or clamp rule                                                                                                                                                                                                                                                     |
| --------------------- | ------------------------------------ | ---------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `selected`            | program                              | row id           | moves only when the program answers `select`; with no such row, none is selected                                                                                                                                                                                        |
| hover                 | kind                                 | row or scope     | gone when the pointer leaves the rows or the sheet closes                                                                                                                                                                                                               |
| `query`, caret        | program when it sets them, else kind | `String`, offset | a new `query` from the program wins, and drops the edits to take back                                                                                                                                                                                                   |
| `scope`, `tab`, chips | program                              | ids              | move only when the program answers `scope`, `tab` or `toggle`                                                                                                                                                                                                           |
| `focus`               | program when it sets it, else kind   | part             | a part that goes gives focus to the rows                                                                                                                                                                                                                                |
| an open menu          | kind                                 | its rows         | closes when a row is chosen, on Escape, when it has no rows left, and when a resize, or the sheet's height, changes them. Rows the program's data changes are brought up to date: the cursor stays on its row while that is enabled, else takes the nearest enabled one |
| the strip's key place | kind                                 | chip id or `…`   | back to a chip when the program says another `selection`, or when every chip has room                                                                                                                                                                                   |
| a question's row      | kind                                 | row id           | the row selected when it was asked; the question closes, as a `cancel`, when it is so no more                                                                                                                                                                           |
| open folders          | program when it sets them, else kind | `Bool` per row   | a person's open or close holds until the program sends another value                                                                                                                                                                                                    |
| closed                | kind                                 | `Bool`           | [a person's close holds](overlay.md#the-layer-rule) until the program shows another picker                                                                                                                                                                              |
| offsets               | kind                                 | lines            | keep the selected row in sight after a key; clamped on resize; the preview's is zero on another row                                                                                                                                                                     |

`itemsAdd`, `itemsDel` and `order` change the rows without sending them all again. The selected row stays on its line when rows come or go above it.

## Sizing

| Proposal         | Result                                                      | Rule                                                                                                                                           |
| ---------------- | ----------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------- |
| `md`             | 60 columns; its rows, from the third row down               | the height it opened with, while the query changes                                                                                             |
| `lg`             | up to 120 columns; the window less a row above and below    | scopes and preview at the sides from 96 columns                                                                                                |
| `screen`         | the window                                                  | as `lg`                                                                                                                                        |
| under 96 columns | scopes in the head, preview under the rows                  | tabs with no room go into `More 2 ˅`, chips with no room behind the strip's `…`                                                                |
| under 60 columns | the sheet is as wide as the window; no preview, no subtitle | when the bar is full Escape's action leaves it for the head, then the keys leave the buttons, then buttons go from the left, the main one last |
| a row            | label first, then facts, badges and chips, detail           | facts go by `priority`, lowest first and those without one last, until the label has 16 cells or all it needs                                  |
| a low window     | head, query and at least three rows of the list             | the preview goes first, then the bar, the strip, the tabs, the heads over the rows, and the page around the sheet                              |

What a low window takes from the bar, the strip and the tabs is in the menu of the head's control.

## Colour

| Part                                                | Role                                                                                             |
| --------------------------------------------------- | ------------------------------------------------------------------------------------------------ |
| page behind                                         | `disabled`, no fills                                                                             |
| ring, rules, guides                                 | `border`                                                                                         |
| title                                               | `primary` bold                                                                                   |
| subtitle, placeholder, count, heads, details, facts | `secondary`                                                                                      |
| selected row                                        | `▌` in `accent`, `selection.fill` to the ring; `selection.inactive` while another part has focus |
| icon, check, list thumb, the parent's guide         | `accent`                                                                                         |
| the preview's thumb                                 | `accent` with focus, else `secondary`                                                            |
| row or scope under the pointer                      | `hover`                                                                                          |
| match                                               | `accent` bold                                                                                    |
| part with focus                                     | edges in `focus` bold                                                                            |
| chosen tab                                          | `solid(accent)` with focus, else `primary` bold on `selection.inactive`                          |
| badge                                               | `solid` of its tone                                                                              |
| chip that is on                                     | `accent` on `faint(accent)` while the strip has focus, else as the chosen tab                    |
| the strip's `…`                                     | `secondary` on `surface`; with focus, as the part with focus                                     |
| action that is on                                   | `accent` on `faint(accent)`                                                                      |
| disabled row, scope, button                         | `disabled`                                                                                       |
| error                                               | `✘` in `error`                                                                                   |
| skeleton                                            | `surface`                                                                                        |

## Degradation

- ASCII and no colour: drawn above. In ASCII a row has no icon and no dot, so what a dot says must stand in its detail too; a check is `x`.
- Without colour a row of monospaced text looks like any other; the ring, details and heads are dim.
- Provider logos have no glyph. A row draws its `icon` when it has one; a card draws the initials.
- No pointer: every part has a key path.

## Open questions

- **What a press on a row does.** Proposed: the first press selects, the second activates, both on the press, so the preview can be read before choosing. (owner to weigh) The alternative activates when the first press is let go on the same row, which is what `.firstPress` asks for on a phone.
- **Tab.** Proposed: it moves between the parts, and an action may take the key. (owner to weigh) The alternative is one key for each part, which needs a legend on the sheet.
- **A press outside.** Proposed: it closes the sheet, as with every layer. (owner to weigh) The alternative is the reference's: a modal sheet ignores it, and only Escape and the bar close it.
- **What has no row.** Proposed: one control in the head opens a menu of it. (owner to weigh) The alternative gives the tabs and the strip a row as long as the rows keep one line, which leaves a low sheet showing one row of its list.
- **The preview with focus.** Proposed: a heavy accent thumb on the ring. (owner to weigh) The alternative is heavy bars around the preview, which takes two columns from what it shows.
- **Hover on tabs and chips.** Proposed: an underline, which leaves the fills to say what is chosen. (owner to weigh) The alternative is the `hover` fill of the rows.
- **The chosen tab without focus.** Proposed: a quiet fill, so the accent says where the keys are. (owner to weigh) The alternative keeps a faint accent, which reads like a chip that is on.
