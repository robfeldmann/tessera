---
kind: view
status: implemented
wire: picker
swift: Picker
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

# Picker

A sheet that finds one row among many: a query over rows with facts in columns, scopes, tabs, a preview and a bar of actions.

TSP reference: `elements/lists.md#picker`.

Use it for hundreds of options, or for options a person compares before choosing. For one value out of a few dozen, use [Select](select.md).

## Anatomy

- **Sheet**: the ring of [Overlay](overlay.md), over a page drawn in `disabled`. `md` is 60 columns, its top on the third row; `lg` is up to 120 columns and leaves a row free above and below; `screen` fills the window. The sheet keeps its height while the query narrows its rows.
- **Head**: icon, title and subtitle in the ring's top edge. `esc` stands at its right end when no button of the bar that works has that key, drawn as [Overlay](overlay.md) draws its own: underlined under the pointer, and in the tree as a button named `Close`.
- **Query line**: under the head, with the caret whenever the rows have focus, on the first letter of the hint while the query is empty, and the count at the right: what is listed, `of` the `total` when that is more.
- **Row**: the bar's cell, a blank, the lead column, the label, its badges and chips, the detail, and the facts in their columns. The lead column is there when a row has an icon that shows, a dot or a check, by the rule of [Menu](menu.md)'s mark column: an icon that would not leave its gap is left out. A row in use (`current`) has `✔` in place of its icon.
- **Badges and chips**: at most three badges, then the chips; those with no room are counted, `▐+2▌`. A chip that is on draws no dot, since its look already says so.
- **Group header**: in `secondary` with its count. The first one also carries the heads of the columns; with no groups the heads have a row of their own. The line with the heads stays while the rows scroll, and names the group of the first line in sight: the group before, when that line is another group's header. Facts leave the header's text its room before they take their own.
- **Scopes**: a column of 21 at the left from 96 columns; below that, one control in the head, `This week ▾`, that opens them as a [Menu](menu.md).
- **Tabs, strip, preview, action bar**: rows of their own over and under the rows, each drawn only when it is given. The preview is beside the rows from 96 columns, under them from 60, and left out below that. The main button is the last of the bar.

Four layouts draw the rows: `rows`; `cards`, two lines with an avatar; `timeline`, a mark for who acted; and `tree`, with guides and `▾` `▸`.

## Focus

The sheet has every key while it is open. Inside it one part has focus at a time: the rows first, then in this order the scopes, the tabs, the strip and the preview, those that are there. The part with focus has the heavy edges `┃ ┃` of a focused field, the preview a heavy rule; a scope in the column has the full selection fill. While another part has focus the selected row keeps its bar on `selection.inactive`.

A letter goes to the query from any part and brings focus back to the rows, so a person never looks for the query first.

## The layer rule

[The rule for every layer](overlay.md#the-layer-rule), with no departure: Escape and a press outside close it, a second layer over it first; Ctrl-C passes; focus goes back to the view that had it.

## States

The page behind is a settings form.

### models

```wireframe 80x18 id=models-80
Settings  acme-api

        Na╭─ ✦ Model  Used for this session ─────────────────────────╮
          │ cl▏                                             4 of 140 │
      Regi├──────────────────────────────────────────────────────────┤        ▾
          │  Anthropic 3                             Context     $/M │
       Own│▌   anthropic/claude-sonnet ▐new▌            200k      $3 │
          │  ✔ anthropic/claude-opus ▐current▌          200k     $15 │
     Timeo│  ✦ anthropic/claude-haiku ●  Not on th…     200k      $1 │
          │  Local 1                                                 │
      Noti│  ● ollama/llama3  ollama is not running     8.2k    free │        ▾
          ├──────────────────────────────────────────────────────────┤
   Log lev│                                    Cancel  esc  ▐Use  ⏎▌ │        ▾
          ╰──────────────────────────────────────────────────────────╯
    Replicas   3


▐Save  ⌃ s▌   Discard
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
Settings  acme-api

        Na╭─ ✦ Model  Used for this session ─────────────────────────╮
          │ cl▏                                             4 of 140 │
      Regi├──────────────────────────────────────────────────────────┤        ▾
          │  Anthropic 3                             Context     $/M │
       Own│▌   anthropic/claude-sonnet ▐new▌            200k      $3 │
          │  ✔ anthropic/claude-opus ▐current▌          200k     $15 │
     Timeo│  ✦ anthropic/claude-haiku ●  Not on th…     200k      $1 │
          │  Local 1                                                 │
      Noti│  ● ollama/llama3  ollama is not running     8.2k    free │        ▾
          ├──────────────────────────────────────────────────────────┤
   Log lev│                                    Cancel  esc  ▐Use  ⏎▌ │        ▾
          ╰──────────────────────────────────────────────────────────╯
    Replicas   3


▐Save  ⌃ s▌   Discard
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
Settings  acme-api

╭─ ✦ Model ────────────────────────────╮
│ cl▏                         4 of 140 │
├──────────────────────────────────────┤
│  Anthropic 3         Context     $/M │
│▌   a…/claude-sonnet     200k      $3 │
│  ✔ ant…/claude-opus     200k     $15 │
│  ✦ an…/claude-haiku     200k      $1 │
│  Local 1                             │
│  ● ollama/llama3        8.2k    free │
├──────────────────────────────────────┤
│                Cancel  esc  ▐Use  ⏎▌ │
╰──────────────────────────────────────╯
    Replicas   3


▐Save  ⌃ s▌   Discard
```

At 40 columns the subtitle and the details go, and a label with a `/` is cut before it, since what follows tells the rows apart. At 34 the fact with the lowest `priority` goes too.

```wireframe 34x18 id=models-34
Settings  acme-api

╭─ ✦ Model ──────────────────────╮
│ cl▏                   4 of 140 │
├────────────────────────────────┤
│  Anthropic 3           Context │
│▌   ant…/claude-sonnet     200k │
│  ✔ anthr…/claude-opus     200k │
│  ✦ anth…/claude-haiku     200k │
│  Local 1                       │
│  ● ollama/llama3          8.2k │
├────────────────────────────────┤
│          Cancel  esc  ▐Use  ⏎▌ │
╰────────────────────────────────╯
    Replicas   3


▐Save  ⌃ s▌   Discard
```

The cursor on a disabled row: it can be selected, so its reason can be read, and the button Enter would take is disabled. The reason moves to the bar when the row has no room for it.

```wireframe 80x18 id=models-disabled-80
Settings  acme-api

        Na╭─ ✦ Model  Used for this session ─────────────────────────╮
          │ cl▏                                             4 of 140 │
      Regi├──────────────────────────────────────────────────────────┤        ▾
          │  Anthropic 3                             Context     $/M │
       Own│    anthropic/claude-sonnet ▐new▌            200k      $3 │
          │  ✔ anthropic/claude-opus ▐current▌          200k     $15 │
     Timeo│▌ ✦ anthropic/claude-haiku ●  Not on th…     200k      $1 │
          │  Local 1                                                 │
      Noti│  ● ollama/llama3  ollama is not running     8.2k    free │        ▾
          ├──────────────────────────────────────────────────────────┤
   Log lev│ Not on this plan                   Cancel  esc  [Use  ⏎] │        ▾
          ╰──────────────────────────────────────────────────────────╯
    Replicas   3


▐Save  ⌃ s▌   Discard
```

```wireframe 40x18 id=models-disabled-40
Settings  acme-api

╭─ ✦ Model ─────────────────────── esc ╮
│ cl▏                         4 of 140 │
├──────────────────────────────────────┤
│  Anthropic 3         Context     $/M │
│    a…/claude-sonnet     200k      $3 │
│  ✔ ant…/claude-opus     200k     $15 │
│▌ ✦ an…/claude-haiku     200k      $1 │
│  Local 1                             │
│  ● ollama/llama3        8.2k    free │
├──────────────────────────────────────┤
│ Not on this plan            [Use  ⏎] │
╰──────────────────────────────────────╯
    Replicas   3


▐Save  ⌃ s▌   Discard
```

No matches. `Clear search` empties the query, as Ctrl-u does.

```wireframe 80x18 id=models-none-80
Settings  acme-api

        Na╭─ ✦ Model  Used for this session ─────────────────────────╮
          │ mistral▏                                        0 of 140 │
      Regi├──────────────────────────────────────────────────────────┤        ▾
          │ No models match mistral                                  │
       Own│ ▐Clear search▌                                           │
          │                                                          │
     Timeo│                                                          │
          │                                                          │
      Noti│                                                          │        ▾
          ├──────────────────────────────────────────────────────────┤
   Log lev│                                    Cancel  esc  [Use  ⏎] │        ▾
          ╰──────────────────────────────────────────────────────────╯
    Replicas   3


▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  acme-api

        Na╭─ ✦ Model  Used for this session ─────────────────────────╮
          │ mistral▏                                        0 of 140 │
      Regi├──────────────────────────────────────────────────────────┤        ▾
          │ No models match mistral                                  │
       Own│ ▐Clear search▌                                           │
          │                                                          │
     Timeo│                                                          │
          │                                                          │
      Noti│                                                          │        ▾
          ├──────────────────────────────────────────────────────────┤
   Log lev│                                    Cancel  esc  [Use  ⏎] │        ▾
          ╰──────────────────────────────────────────────────────────╯
    Replicas   3


▐Save  ⌃ s▌   Discard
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
Settings  acme-api

╭─ ✦ Model ────────────────────────────╮
│ mistral▏                    0 of 140 │
├──────────────────────────────────────┤
│ No models match mistral              │
│ ▐Clear search▌                       │
│                                      │
│                                      │
│                                      │
│                                      │
├──────────────────────────────────────┤
│                Cancel  esc  [Use  ⏎] │
╰──────────────────────────────────────╯
    Replicas   3


▐Save  ⌃ s▌   Discard
```

### models-step-1

The program has added `openai/gpt-4o`, dropped `ollama/llama3` and moved the selection. The sheet keeps its place and height.

```wireframe 80x18 id=models-step-1-80
Settings  acme-api

        Na╭─ ✦ Model  Used for this session ─────────────────────────╮
          │ cl▏                                             4 of 141 │
      Regi├──────────────────────────────────────────────────────────┤        ▾
          │  Anthropic 3                             Context     $/M │
       Own│    anthropic/claude-sonnet ▐new▌            200k      $3 │
          │  ✔ anthropic/claude-opus ▐current▌          200k     $15 │
     Timeo│  ✦ anthropic/claude-haiku ●  Not on th…     200k      $1 │
          │  OpenAI 1                                                │
      Noti│▌   openai/gpt-4o                            128k      $5 │        ▾
          ├──────────────────────────────────────────────────────────┤
   Log lev│                                    Cancel  esc  ▐Use  ⏎▌ │        ▾
          ╰──────────────────────────────────────────────────────────╯
    Replicas   3


▐Save  ⌃ s▌   Discard
```

```wireframe 40x18 id=models-step-1-40
Settings  acme-api

╭─ ✦ Model ────────────────────────────╮
│ cl▏                         4 of 141 │
├──────────────────────────────────────┤
│  Anthropic 3         Context     $/M │
│    a…/claude-sonnet     200k      $3 │
│  ✔ ant…/claude-opus     200k     $15 │
│  ✦ an…/claude-haiku     200k      $1 │
│  OpenAI 1                            │
│▌   openai/gpt-4o        128k      $5 │
├──────────────────────────────────────┤
│                Cancel  esc  ▐Use  ⏎▌ │
╰──────────────────────────────────────╯
    Replicas   3


▐Save  ⌃ s▌   Discard
```

### sessions

The scopes have focus. `⚿` marks a scope that is locked.

```wireframe 120x22 id=sessions-120
Settings  acme-api
╭───────────────────────────────────────────────────────────────────────────────────────────────────────────────── esc ╮
│ Search sessions…                                                                                            5 of 140 │
├─────────────────────┬────────────────────────────────────────────────┬───────────────────────────────────────────────┤
│  Time               │ ▐Recent 12▌ Starred  Failed 2  More 2 ˅        │ Select a session to see its turns.            │
│    Today          4 │                                  Turns     Age │                                               │
│▌ ● This week     12 │  ▶ Release review  acme-api · …     14  12m34s │                                               │
│                     │▌ ⎇ fix-login  acme-web               6   5m20s │                                               │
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
▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  acme-api
╭───────────────────────────────────────────────────────────────────────────────────────────────────────────────── esc ╮
│ Search sessions…                                                                                            5 of 140 │
├─────────────────────┬────────────────────────────────────────────────┬───────────────────────────────────────────────┤
│  Time               │ ▐Recent 12▌ Starred  Failed 2  More 2 ˅        │ Select a session to see its turns.            │
│    Today          4 │                                  Turns     Age │                                               │
│▌ ● This week     12 │  ▶ Release review  acme-api · …     14  12m34s │                                               │
│                     │▌ ⎇ fix-login  acme-web               6   5m20s │                                               │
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
▐Save  ⌃ s▌   Discard
── style ──
xxxxxxxx..xxxxxxxx
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL.ddd.L
L.dddddd.ddddddddd............................................................................................d.dd.ddd.L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L..dddd...............L.kPPPPPPPPPkvvvvvvvvvvvvvvvvvvvvvvvvvvvvv.......L.tttttt.t.ttttttt.tt.ttt.ttt.tttttt............L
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
L.ddddddd..oOOOOOOOOo.hlsssssh.........................................................................................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
xxxxx..x.xx...xxxxxxx
── legend ──
.  default
x  fg=disabled -- the page behind a modal layer, or a disabled row or control
L  fg=border -- rings and rules
d  fg=secondary -- keys, details, headers and captions
k  fg=accent -- icons, checks, scroll thumbs, and the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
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
```

```wireframe 80x22 id=sessions-80
Settings  acme-api
╭─ ┃This week ▾┃ ───────────────────────────────────────────────────────── esc ╮
│ Search sessions…                                                    5 of 140 │
├──────────────────────────────────────────────────────────────────────────────┤
│ ▐Recent 12▌ Starred  Failed 2  All 140  Archive                              │
│                                                                Turns     Age │
│  ▶ Release review  acme-api · 14 turns                            14  12m34s │
│▌ ⎇ fix-login  acme-web                                             6   5m20s │
│  ≡ retry-queue ▐slow▌ ▐error▌ ▐beta▌ ▐+1▌  acme-worker            31   1h30m │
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
▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  acme-api
╭─ ┃This week ▾┃ ───────────────────────────────────────────────────────── esc ╮
│ Search sessions…                                                    5 of 140 │
├──────────────────────────────────────────────────────────────────────────────┤
│ ▐Recent 12▌ Starred  Failed 2  All 140  Archive                              │
│                                                                Turns     Age │
│  ▶ Release review  acme-api · 14 turns                            14  12m34s │
│▌ ⎇ fix-login  acme-web                                             6   5m20s │
│  ≡ retry-queue ▐slow▌ ▐error▌ ▐beta▌ ▐+1▌  acme-worker            31   1h30m │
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
▐Save  ⌃ s▌   Discard
── style ──
xxxxxxxx..xxxxxxxx
LL.HsssssssssssH.LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL.ddd.L
L.dddddd.ddddddddd....................................................d.dd.ddd.L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.kPPPPPPPPPkvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvv.............................L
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
L.ddddddd..oOOOOOOOOo.hlsssssh.................................................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
xxxxx..x.xx...xxxxxxx
── legend ──
.  default
x  fg=disabled -- the page behind a modal layer, or a disabled row or control
L  fg=border -- rings and rules
H  fg=focus bold -- the control that has focus: its heavy edges, and the label of its field
s  bg=surface -- the label of a raised control
d  fg=secondary -- keys, details, headers and captions
k  fg=accent -- icons, checks, scroll thumbs, and the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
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
```

```wireframe 40x22 id=sessions-40
Settings  acme-api
╭─ ┃This week ▾┃ ───────────────── esc ╮
│ Search sessions…            5 of 140 │
├──────────────────────────────────────┤
│ ▐Recent 12▌ Starred  More 3 ˅        │
│                        Turns     Age │
│  ▶ Release review         14  12m34s │
│▌ ⎇ fix-login  acme-w…      6   5m20s │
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
▐Save  ⌃ s▌   Discard
```

### sessions-step-1

The preview has focus: the arrows scroll it. At 40 columns there is no preview, so the rows have it.

```wireframe 80x22 id=sessions-step-1-80
Settings  acme-api
╭─  This week ▾  ───────────────────────────────────────────────────────── esc ╮
│ Search sessions…                                                    5 of 140 │
├──────────────────────────────────────────────────────────────────────────────┤
│ ▐Recent 12▌ Starred  Failed 2  All 140  Archive                              │
│                                                                Turns     Age │
│  ▶ Release review  acme-api · 14 turns                            14  12m34s │
│▌ ⎇ fix-login  acme-web                                             6   5m20s │
│  ≡ retry-queue ▐slow▌ ▐error▌ ▐beta▌ ▐+1▌  acme-worker            31   1h30m │
│    docs/preview  Preview is still building                         2   1m30s │
│    scratch ▐local▌ ▐● auto▌  no repo                                         │
│                                                                              │
│                                                                              │
│                                                                              │
├━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┤
│ fix-login: 6 turns, last one ran the tests.                                  │
│                                                                              │
│                                                                              │
├──────────────────────────────────────────────────────────────────────────────┤
│ Filters  ▐✔ Errors▌ ▐● Slow▌                                                 │
╰──────────────────────────────────────────────────────────────────────────────╯
▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  acme-api
╭─  This week ▾  ───────────────────────────────────────────────────────── esc ╮
│ Search sessions…                                                    5 of 140 │
├──────────────────────────────────────────────────────────────────────────────┤
│ ▐Recent 12▌ Starred  Failed 2  All 140  Archive                              │
│                                                                Turns     Age │
│  ▶ Release review  acme-api · 14 turns                            14  12m34s │
│▌ ⎇ fix-login  acme-web                                             6   5m20s │
│  ≡ retry-queue ▐slow▌ ▐error▌ ▐beta▌ ▐+1▌  acme-worker            31   1h30m │
│    docs/preview  Preview is still building                         2   1m30s │
│    scratch ▐local▌ ▐● auto▌  no repo                                         │
│                                                                              │
│                                                                              │
│                                                                              │
├━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┤
│ fix-login: 6 turns, last one ran the tests.                                  │
│                                                                              │
│                                                                              │
├──────────────────────────────────────────────────────────────────────────────┤
│ Filters  ▐✔ Errors▌ ▐● Slow▌                                                 │
╰──────────────────────────────────────────────────────────────────────────────╯
▐Save  ⌃ s▌   Discard
── style ──
xxxxxxxx..xxxxxxxx
LL.sssssssssssss.LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL.ddd.L
L.dddddd.ddddddddd....................................................d.dd.ddd.L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.kPPPPPPPPPkvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvvv.............................L
L................................................................ddddd.....ddd.L
L..k.................dddddddd.d.dd.ddddd............................dd..dddddd.L
LIiIiccciiiiiiiiIIIIIIIIiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiIiiiIIIIIiL
L..w.............wzzzzw.efffffe.nttttn.aNNa..ddddddddddd............dd...ddddd.L
L....xxxxxxxxxxxx..yyyyyyy.yy.yyyyy.yyyyyyyy.........................x...xxxxx.L
L............oOOOOOo.apNNNNNa..dd.dddd.........................................L
L..............................................................................L
L..............................................................................L
L..............................................................................L
LHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHL
L.RRRRRRRRRR.R.RRRRRR.RRRR.RRR.RRR.RRR.RRRRRR..................................L
L..............................................................................L
L..............................................................................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.ddddddd..oOOOOOOOOo.hlsssssh.................................................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
xxxxx..x.xx...xxxxxxx
── legend ──
.  default
x  fg=disabled -- the page behind a modal layer, or a disabled row or control
L  fg=border -- rings and rules
s  bg=surface -- the label of a raised control
d  fg=secondary -- keys, details, headers and captions
k  fg=accent -- icons, checks, scroll thumbs, and the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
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
H  fg=focus bold -- the control that has focus: its heavy edges, and the label of its field
R  fg=primary -- a quiet button, a message that needs reading, or a preview
h  fg=surface -- a skeleton bar, or the caps of a raised control
l  fg=warning bg=surface -- a dot on a chip
```

```wireframe 40x22 id=sessions-step-1-40
Settings  acme-api
╭─  This week ▾  ───────────────── esc ╮
│ ▏earch sessions…            5 of 140 │
├──────────────────────────────────────┤
│ ▐Recent 12▌ Starred  More 3 ˅        │
│                        Turns     Age │
│  ▶ Release review         14  12m34s │
│▌ ⎇ fix-login  acme-w…      6   5m20s │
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
▐Save  ⌃ s▌   Discard
```

### screen

Cards on the whole window, with the preview below.

```wireframe 80x18 id=screen-80
╭─ ✦ Providers  Logins and keys ───────────────────────────────────────────────╮
│ o▏                                                                    3 of 6 │
├──────────────────────────────────────────────────────────────────────────────┤
│▌ ▐An▌ Anthropic                                                              │
│▌      ● API key set, 3 models                                                │
│  ▐Op▌ OpenAI                                                                 │
│       ● No key yet                                                           │
│  ▐Ol▌ Ollama                                                                 │
│       ● ollama is not running                                                │
│                                                                              │
│                                                                              │
├──────────────────────────────────────────────────────────────────────────────┤
│ Anthropic: 3 models, key kept in the keychain.                               │
│                                                                              │
│                                                                              │
├──────────────────────────────────────────────────────────────────────────────┤
│                                                                   Close  esc │
╰──────────────────────────────────────────────────────────────────────────────╯
```

```text
── chars ──
╭─ ✦ Providers  Logins and keys ───────────────────────────────────────────────╮
│ o▏                                                                    3 of 6 │
├──────────────────────────────────────────────────────────────────────────────┤
│▌ ▐An▌ Anthropic                                                              │
│▌      ● API key set, 3 models                                                │
│  ▐Op▌ OpenAI                                                                 │
│       ● No key yet                                                           │
│  ▐Ol▌ Ollama                                                                 │
│       ● ollama is not running                                                │
│                                                                              │
│                                                                              │
├──────────────────────────────────────────────────────────────────────────────┤
│ Anthropic: 3 models, key kept in the keychain.                               │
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
│ o▏                            3 of 6 │
├──────────────────────────────────────┤
│▌ ▐An▌ Anthropic                      │
│▌      ● API key set, 3 models        │
│  ▐Op▌ OpenAI                         │
│       ● No key yet                   │
│  ▐Ol▌ Ollama                         │
│       ● ollama is not running        │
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
Settings  acme-api
╭─ Turns ───────────────────────────────────────────────────────────────── esc ╮
│ ▏earch turns…                                                         4 of 9 │
├──────────────────────────────────────────────────────────────────────────────┤
│  ● Fix the login redirect  09:12                                             │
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
▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  acme-api
╭─ Turns ───────────────────────────────────────────────────────────────── esc ╮
│ ▏earch turns…                                                         4 of 9 │
├──────────────────────────────────────────────────────────────────────────────┤
│  ● Fix the login redirect  09:12                                             │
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
▐Save  ⌃ s▌   Discard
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
Settings  acme-api
╭─ Turns ───────────────────────── esc ╮
│ ▏earch turns…                 4 of 9 │
├──────────────────────────────────────┤
│  ● Fix the login redirect  09:12     │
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
▐Save  ⌃ s▌   Discard
```

### tree

The tabs have focus. The guide of the selected row's parent is in `accent`.

```wireframe 80x16 id=tree-80
Settings  acme-api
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
▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  acme-api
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
▐Save  ⌃ s▌   Discard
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
Settings  acme-api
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
▐Save  ⌃ s▌   Discard
```

### states

Loading: eight skeleton rows, and `…` after the title.

```wireframe 80x14 id=states-80
Settings  acme-api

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

▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  acme-api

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

▐Save  ⌃ s▌   Discard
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
Settings  acme-api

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

▐Save  ⌃ s▌   Discard
```

### states-step-1

The load failed: the message in place of the rows, and no query line, since there is nothing to search.

```wireframe 80x12 id=states-step-1-80
Settings  acme-api

        Na╭─ Services ───────────────────────────────────────────────╮
          │ ✘ Could not load services: timeout                       │
      Regi│                                                          │        ▾
          │                                                          │
       Own├──────────────────────────────────────────────────────────┤
          │                                   Close  esc  ▐Retry  ⏎▌ │
     Timeo╰──────────────────────────────────────────────────────────╯


▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  acme-api

        Na╭─ Services ───────────────────────────────────────────────╮
          │ ✘ Could not load services: timeout                       │
      Regi│                                                          │        ▾
          │                                                          │
       Own├──────────────────────────────────────────────────────────┤
          │                                   Close  esc  ▐Retry  ⏎▌ │
     Timeo╰──────────────────────────────────────────────────────────╯


▐Save  ⌃ s▌   Discard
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
Settings  acme-api

╭─ Services ───────────────────────────╮
│ ✘ Could not load services: timeout   │
│                                      │
│                                      │
├──────────────────────────────────────┤
│               Close  esc  ▐Retry  ⏎▌ │
╰──────────────────────────────────────╯


▐Save  ⌃ s▌   Discard
```

### states-step-2

Loaded, with nothing in it.

```wireframe 80x12 id=states-step-2-80
Settings  acme-api

        Na╭─ Services ───────────────────────────────────────────────╮
          │ ▏earch services…                                       0 │
      Regi├──────────────────────────────────────────────────────────┤        ▾
          │ No services yet                                          │
       Own│                                                          │
          ├──────────────────────────────────────────────────────────┤
     Timeo│                                Close  esc  ▐New host  ⇥▌ │
          ╰──────────────────────────────────────────────────────────╯

▐Save  ⌃ s▌   Discard
```

```wireframe 40x12 id=states-step-2-40
Settings  acme-api

╭─ Services ───────────────────────────╮
│ ▏earch services…                   0 │
├──────────────────────────────────────┤
│ No services yet                      │
│                                      │
├──────────────────────────────────────┤
│            Close  esc  ▐New host  ⇥▌ │
╰──────────────────────────────────────╯

▐Save  ⌃ s▌   Discard
```

### columns

Each format of a fact: text at the left of its column, everything else at the right, a share of one as a bar of six cells.

```wireframe 80x18 id=columns-80
Settings  acme-api
╭─ Fleet ───────────────────────────────────────────────────────────────── esc ╮
│ ▏earch services…                                                           3 │
├──────────────────────────────────────────────────────────────────────────────┤
│  Running 1,234      Owner          Runs  $/day  Health   Seen  Uptime  Share │
│▌ api  acme-api      Ada            272k    $12  █████░  09:14    2h6m    46% │
│  web  acme-web      Grace         14.5k     $3  ██░░░░  09:02      2m    24% │
│  Stopped 2                                                                   │
│  cron  acme-jobs    Ada               3     $0  ██████  08:45    1d1h     3% │
│                                                                              │
│                                                                              │
│                                                                              │
├──────────────────────────────────────────────────────────────────────────────┤
│ api: 272k runs today, health 82%.                                            │
│                                                                              │
│                                                                              │
╰──────────────────────────────────────────────────────────────────────────────╯
▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  acme-api
╭─ Fleet ───────────────────────────────────────────────────────────────── esc ╮
│ ▏earch services…                                                           3 │
├──────────────────────────────────────────────────────────────────────────────┤
│  Running 1,234      Owner          Runs  $/day  Health   Seen  Uptime  Share │
│▌ api  acme-api      Ada            272k    $12  █████░  09:14    2h6m    46% │
│  web  acme-web      Grace         14.5k     $3  ██░░░░  09:02      2m    24% │
│  Stopped 2                                                                   │
│  cron  acme-jobs    Ada               3     $0  ██████  08:45    1d1h     3% │
│                                                                              │
│                                                                              │
│                                                                              │
├──────────────────────────────────────────────────────────────────────────────┤
│ api: 272k runs today, health 82%.                                            │
│                                                                              │
│                                                                              │
╰──────────────────────────────────────────────────────────────────────────────╯
▐Save  ⌃ s▌   Discard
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
Settings  acme-api
╭─ Fleet ───────────────────────── esc ╮
│ ▏earch services…                   3 │
├──────────────────────────────────────┤
│  Running 1,234          Runs  Health │
│▌ api  acme-api          272k  █████░ │
│  web  acme-web         14.5k  ██░░░░ │
│  Stopped 2                           │
│  cron  acme-jobs           3  ██████ │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
│                                      │
╰──────────────────────────────────────╯
▐Save  ⌃ s▌   Discard
```

### actions

The bar with every look of a button, and a question that stands in the row it is about. While it stands Escape keeps and Enter removes.

```wireframe 80x16 id=actions-80
Settings  acme-api
╭─ ▶ Jobs  acme-api ───────────────────────────────────────────────────────────╮
│ job                                                                  3 of 14 │
├──────────────────────────────────────────────────────────────────────────────┤
│  ▶ build  12s                                                                │
│▌ Delete 2 jobs?                                       Keep  esc  ▐Remove  ⏎▌ │
│  ▶ migrate  locked                                                           │
│                                                                              │
│                                                                              │
│                                                                              │
├──────────────────────────────────────────────────────────────────────────────┤
│ Show  ▐✔ All▌ ┃● Failed┃                                                     │
├──────────────────────────────────────────────────────────────────────────────┤
│                        Close  esc  ▐Pause  ⇧ p▌  [Retry]  ▐Delete▌  ▐Run  ⏎▌ │
╰──────────────────────────────────────────────────────────────────────────────╯
▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  acme-api
╭─ ▶ Jobs  acme-api ───────────────────────────────────────────────────────────╮
│ job                                                                  3 of 14 │
├──────────────────────────────────────────────────────────────────────────────┤
│  ▶ build  12s                                                                │
│▌ Delete 2 jobs?                                       Keep  esc  ▐Remove  ⏎▌ │
│  ▶ migrate  locked                                                           │
│                                                                              │
│                                                                              │
│                                                                              │
├──────────────────────────────────────────────────────────────────────────────┤
│ Show  ▐✔ All▌ ┃● Failed┃                                                     │
├──────────────────────────────────────────────────────────────────────────────┤
│                        Close  esc  ▐Pause  ⇧ p▌  [Retry]  ▐Delete▌  ▐Run  ⏎▌ │
╰──────────────────────────────────────────────────────────────────────────────╯
▐Save  ⌃ s▌   Discard
── style ──
xxxxxxxx..xxxxxxxx
LL.k.bbbb..dddddddd.LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.ttt..................................................................d.dd.dd.L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L..g........ddd................................................................L
Lr.bbbbbb.b.bbbbb.......................................tttt..ddd..jJJJJJJJJJj.L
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
Settings  acme-api
╭─ ▶ Jobs ──────────────────────── esc ╮
│ job                          3 of 14 │
├──────────────────────────────────────┤
│  ▶ build  12s                        │
│▌ Delete 2 jobs?       Keep  ▐Remove▌ │
│  ▶ migrate  locked                   │
│                                      │
│                                      │
│                                      │
├──────────────────────────────────────┤
│ Show  ▐✔ All▌ ┃● Failed┃             │
├──────────────────────────────────────┤
│    ▐Pause▌  [Retry]  ▐Delete▌  ▐Run▌ │
╰──────────────────────────────────────╯
▐Save  ⌃ s▌   Discard
```

### preview-cards

```wireframe 80x17 id=preview-cards-80
Settings  acme-api

        Na╭─ ⚷ Sign in to your providers  You can connect mor… ─ esc ╮
          │ ▏earch providers…                                3 of 96 │
      Regi├──────────────────────────────────────────────────────────┤        ▾
          │  ▐CP▌ ChatGPT Plus/Pro                                   │
       Own│       ● Not configured                                   │
          │▌ ▐AC▌ Anthropic (Claude Pro/Max)                         │
     Timeo│▌      ● Signed in                                        │
          │  ▐ZA▌ Z.AI (GLM Coding Plan)                             │
      Noti│       ● Not configured                                   │        ▾
          ├──────────────────────────────────────────────────────────┤
   Log lev│                                                ▐Sign in▌ │        ▾
          ╰──────────────────────────────────────────────────────────╯


▐Save  ⌃ s▌   Discard
```

```wireframe 40x17 id=preview-cards-40
Settings  acme-api

╭─ ⚷ Sign in to your providers ─── esc ╮
│ ▏earch providers…            3 of 96 │
├──────────────────────────────────────┤
│  ▐CP▌ ChatGPT Plus/Pro               │
│       ● Not configured               │
│▌ ▐AC▌ Anthropic (Claude Pro/Max)     │
│▌      ● Signed in                    │
│  ▐ZA▌ Z.AI (GLM Coding Plan)         │
│       ● Not configured               │
├──────────────────────────────────────┤
│                            ▐Sign in▌ │
╰──────────────────────────────────────╯


▐Save  ⌃ s▌   Discard
```

### preview-rows-with-a-preview

```wireframe 80x17 id=preview-rows-with-a-preview-80
Settings  acme-api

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

▐Save  ⌃ s▌   Discard
```

```wireframe 40x17 id=preview-rows-with-a-preview-40
Settings  acme-api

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



▐Save  ⌃ s▌   Discard
```

### preview-crowded-chips

More rows than lines: the thumb stands in the sheet's right edge, from the first line that scrolls.

```wireframe 80x22 id=preview-crowded-chips-80
Settings  acme-api
╭─ ▣ Select model ──────────────────────────────────────────────────────── esc ╮
│ ▏earch, @ for roles…                                                20 of 21 │
├──────────────────────────────────────────────────────────────────────────────┤
│  Recent 12                                         Int  t/s   Ctx        $/M │
│▌ ✔ claude-opus-5-5 ▐default▌ ▐slow▌ ▐plan▌ ▐+2▌     59   53    1M      $4·20 █
│    claude-haiku-5-5 ▐smol▌ ▐● commit▌ ▐+8▌          37  194    1M   $0.1·0.5 █
│    claude-sonnet-5-5 ▐medium▌                       55   75    1M      $2·10 █
│    claude-fable-5-2 ▐x-large▌                       65   88    1M      $8·40 █
│    claude-fable-5-1                                 49   71    1M     $10·50 █
│    claude-opus-5                                    44   63    1M      $5·25 █
│    claude-sonnet-5 ▐new▌ ▐beta▌ ▐ctx>200k▌               87    1M      $2·10 █
│    claude-haiku-4-5                                      51  200k       $1·5 █
│    claude-sonnet-4-5                                41   69  200k      $3·15 █
│    claude-opus-4-1                                  38   30  200k     $15·75 █
│    claude-opus-4                                    36   28  200k     $15·75 │
│    claude-sonnet-4                                  35   65  200k      $3·15 │
│  All 8                                                                       │
│    claude-3-7-sonnet                                33   60  200k      $3·15 │
│    claude-3-5-haiku                                     110  200k     $0.8·4 │
╰──────────────────────────────────────────────────────────────────────────────╯
▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  acme-api
╭─ ▣ Select model ──────────────────────────────────────────────────────── esc ╮
│ ▏earch, @ for roles…                                                20 of 21 │
├──────────────────────────────────────────────────────────────────────────────┤
│  Recent 12                                         Int  t/s   Ctx        $/M │
│▌ ✔ claude-opus-5-5 ▐default▌ ▐slow▌ ▐plan▌ ▐+2▌     59   53    1M      $4·20 █
│    claude-haiku-5-5 ▐smol▌ ▐● commit▌ ▐+8▌          37  194    1M   $0.1·0.5 █
│    claude-sonnet-5-5 ▐medium▌                       55   75    1M      $2·10 █
│    claude-fable-5-2 ▐x-large▌                       65   88    1M      $8·40 █
│    claude-fable-5-1                                 49   71    1M     $10·50 █
│    claude-opus-5                                    44   63    1M      $5·25 █
│    claude-sonnet-5 ▐new▌ ▐beta▌ ▐ctx>200k▌               87    1M      $2·10 █
│    claude-haiku-4-5                                      51  200k       $1·5 █
│    claude-sonnet-4-5                                41   69  200k      $3·15 █
│    claude-opus-4-1                                  38   30  200k     $15·75 █
│    claude-opus-4                                    36   28  200k     $15·75 │
│    claude-sonnet-4                                  35   65  200k      $3·15 │
│  All 8                                                                       │
│    claude-3-7-sonnet                                33   60  200k      $3·15 │
│    claude-3-5-haiku                                     110  200k     $0.8·4 │
╰──────────────────────────────────────────────────────────────────────────────╯
▐Save  ⌃ s▌   Discard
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
Settings  acme-api
╭─ ▣ Select model ──────────────── esc ╮
│ ▏earch, @ for roles…        20 of 21 │
├──────────────────────────────────────┤
│  Recent 12                  Int  t/s │
│▌ ✔ claude-opus-5-5 ▐+5▌      59   53 █
│    claude-haiku-5-5 ▐+10▌    37  194 █
│    claude-sonnet-5-5 ▐+1▌    55   75 █
│    claude-fable-5-2 ▐+1▌     65   88 █
│    claude-fable-5-1          49   71 █
│    claude-opus-5             44   63 █
│    claude-sonnet-5 ▐+3▌           87 █
│    claude-haiku-4-5               51 █
│    claude-sonnet-4-5         41   69 █
│    claude-opus-4-1           38   30 █
│    claude-opus-4             36   28 │
│    claude-sonnet-4           35   65 │
│  All 8                               │
│    claude-3-7-sonnet         33   60 │
│    claude-3-5-haiku              110 │
╰──────────────────────────────────────╯
▐Save  ⌃ s▌   Discard
```

### preview-mention-palette

Not modal: a small ring over the line being typed, with no head and no query of its own. The editor keeps the caret and every key but ↑, ↓, Enter, Tab and Escape, and PgUp and PgDn while the list pages. It opens upward, so the best match is the row nearest the caret.

```wireframe 80x15 id=preview-mention-palette-80
Settings  acme-api

        Name   acme-api

      Region   eu-west-1                                                      ▾

       Owner   platform

╭──────────────────────────────────────╮
│  src/fields.rs  4 KB                 │
│  docs/fieldwork.md  2 KB             │                                      ▾
│▌ docs/field.md  9 KB                 │
╰──────────────────────────────────────╯                                      ▾
────────────────────────────────────────────────────────────────────────────────
> Review @fie▏
```

```text
── chars ──
Settings  acme-api

        Name   acme-api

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

```wireframe 40x15 id=preview-mention-palette-40
Settings  acme-api

        Name   acme-api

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
Settings  acme-api

        Na+- Model  Used for this session ---------------------------+
          | cl|                                             4 of 140 |
      Regi+----------------------------------------------------------+        v
          |  Anthropic 3                             Context     $/M |
       Own|>   anthropic/claude-sonnet [new]            200k      $3 |
          |  x anthropic/claude-opus [current]          200k     $15 |
     Timeo|    anthropic/claude-haiku  Not on this~     200k      $1 |
          |  Local 1                                                 |
      Noti|    ollama/llama3  ollama is not running     8.2k    free |        v
          +----------------------------------------------------------+
   Log lev|                                Cancel  esc  [Use  enter] |        v
          +----------------------------------------------------------+
    Replicas   3


[Save  ctrl-s]   Discard
```

```wireframe 40x18 id=ascii-40
Settings  acme-api

+- Model ------------------------------+
| cl|                         4 of 140 |
+--------------------------------------+
|  Anthropic 3         Context     $/M |
|>   a~/claude-sonnet     200k      $3 |
|  x ant~/claude-opus     200k     $15 |
|    an~/claude-haiku     200k      $1 |
|  Local 1                             |
|    ollama/llama3        8.2k    free |
+--------------------------------------+
|            Cancel  esc  [Use  enter] |
+--------------------------------------+
    Replicas   3


[Save  ctrl-s]   Discard
```

## Without colour

The page behind is `dim`, the selected row is reverse video after its `▌`, a match is bold, and a disabled row is `dim`. The part with focus keeps its heavy edges.

```wireframe 40x18 id=mono-40
Settings  acme-api

╭─ ✦ Model ────────────────────────────╮
│ cl▏                         4 of 140 │
├──────────────────────────────────────┤
│  Anthropic 3         Context     $/M │
│▌   a…/claude-sonnet     200k      $3 │
│  ✔ ant…/claude-opus     200k     $15 │
│  ✦ an…/claude-haiku     200k      $1 │
│  Local 1                             │
│  ● ollama/llama3        8.2k    free │
├──────────────────────────────────────┤
│                Cancel  esc  ▐Use  ⏎▌ │
╰──────────────────────────────────────╯
    Replicas  │3                       │


▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  acme-api

╭─ ✦ Model ────────────────────────────╮
│ cl▏                         4 of 140 │
├──────────────────────────────────────┤
│  Anthropic 3         Context     $/M │
│▌   a…/claude-sonnet     200k      $3 │
│  ✔ ant…/claude-opus     200k     $15 │
│  ✦ an…/claude-haiku     200k      $1 │
│  Local 1                             │
│  ● ollama/llama3        8.2k    free │
├──────────────────────────────────────┤
│                Cancel  esc  ▐Use  ⏎▌ │
╰──────────────────────────────────────╯
    Replicas  │3                       │


▐Save  ⌃ s▌   Discard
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

| Key                           | Precondition                                                                                    | Effect                                                                            | Consumed |
| ----------------------------- | ----------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------- | -------- |
| text, Backspace, ←, →, Ctrl-u | rows have focus, a query line                                                                   | edits the query, with the keys of an [Input](input.md)                            | yes      |
| a letter or a digit           | another part has focus                                                                          | an action's own key; else into the query, and focus goes to the rows              | yes      |
| ↑, ↓                          | rows have focus                                                                                 | previous or next row, disabled ones too, headers skipped; stops at the ends       | yes      |
| PgUp, PgDn                    | rows have focus                                                                                 | a page                                                                            | yes      |
| Ctrl-Home, Ctrl-End           | rows have focus                                                                                 | first or last row; Home and End alone when there is no query line                 | yes      |
| →, ←                          | `tree`, the query empty                                                                         | opens the folder, or goes into it; closes it, or goes to its parent               | yes      |
| Enter                         | rows have focus, an enabled row                                                                 | `activate`, and the bar's Enter action                                            | yes      |
| Enter                         | rows have focus, a disabled row or none, or the rows load                                       | nothing                                                                           | yes      |
| Enter                         | rows have focus, an error stands in place of them                                               | the bar's Enter action, such as `Retry`                                           | yes      |
| Tab, Shift-Tab                | no action has the key                                                                           | next or previous part, round from the last to the first                           | yes      |
| ↑, ↓                          | scopes have focus                                                                               | previous or next enabled scope                                                    | yes      |
| ←, →                          | tabs or strip have focus                                                                        | previous or next tab; previous or next chip                                       | yes      |
| Space, Enter                  | strip has focus                                                                                 | turns the chip on or off                                                          | yes      |
| Enter, ↓                      | the scope control in the head has focus                                                         | opens the scopes as a menu                                                        | yes      |
| ↑, ↓, PgUp, PgDn, Home, End   | preview has focus                                                                               | scrolls it                                                                        | yes      |
| an action's key               | the action enabled; a single letter only while the rows have no focus or there is no query line | that action                                                                       | yes      |
| Enter                         | a question stands in a row in sight                                                             | does it; until it is answered every key but Enter, Escape and Ctrl-C does nothing | yes      |
| Escape                        | a question stands in a row                                                                      | keeps the row; the sheet stays                                                    | yes      |
| Escape                        | else                                                                                            | closes the sheet                                                                  | yes      |
| Ctrl-C                        | always                                                                                          | passes to the program                                                             | no       |
| any other key                 | always                                                                                          | nothing                                                                           | yes      |

## Mouse table

Regions are the callouts of `models-80` and the parts of `sessions-120`. A press gives its part focus.

| Event      | Region                                | Precondition                           | Effect                                                                                                                                                              | Consumed |
| ---------- | ------------------------------------- | -------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| click      | Row                                   | no question stands in one              | selects it on the press; the second press of a click activates it, and under [`.firstPress`](../guide.md#activating-a-row) its release on the same row activates it | yes      |
| click      | Disabled row                          | no question stands in one              | selects it; never activates                                                                                                                                         | yes      |
| click      | Group                                 | always                                 | nothing                                                                                                                                                             | yes      |
| click      | a folder's `▾` `▸`                    | `tree`                                 | opens or closes the folder; the selection stays                                                                                                                     | yes      |
| click      | Query                                 | always                                 | puts the caret there                                                                                                                                                | yes      |
| click      | a scope, a tab, a chip                | enabled                                | chooses it; the chip turns on or off                                                                                                                                | yes      |
| click      | `More 2 ˅` of the tabs                | always                                 | opens the tabs with no room as a menu                                                                                                                               | yes      |
| click      | the scope control in the head         | always                                 | opens the scopes as a menu                                                                                                                                          | yes      |
| click      | a button of the bar, or of a question | let go on the button it was pressed on | that action                                                                                                                                                         | yes      |
| click      | `esc`                                 | always                                 | closes the sheet                                                                                                                                                    | yes      |
| click      | Outside                               | always                                 | closes the sheet; the press goes no further                                                                                                                         | yes      |
| move       | Row                                   | enabled                                | draws it hovered; the selection stays, since it drives the preview                                                                                                  | yes      |
| wheel-up   | the rows, the scopes or the preview   | it scrolls                             | scrolls what is under the pointer, not the selection                                                                                                                | yes      |
| wheel-down | the rows, the scopes or the preview   | it scrolls                             | scrolls what is under the pointer, not the selection                                                                                                                | yes      |
| wheel-down | Outside                               | always                                 | nothing                                                                                                                                                             | yes      |

Rows and scopes under the pointer take the `hover` fill, without colour an underline on the label; the selected one keeps its selection fill, and a disabled one shows nothing. The buttons of the bar and of a question, and `esc` in the head, underline as a [Button](button.md#mouse-table) does. The query, tabs and chips have no hover look. (owner to weigh) The alternative gives the hover look to the rows only.

### Touch

A swipe scrolls the rows, which the terminal sends as wheel events, and activates nothing. On a phone the program sets `.firstPress`, so one tap chooses, and `esc` or `Cancel` is the way out by tap; a press outside is not there when the sheet is as wide as the window. The query has the terminal's cursor, so the keyboard stays up; the sheet then takes the rows that are left, and gives up its parts in the order [Sizing](#sizing) says.

## What it reports

- `edit` with the query's text and its caret, a character offset into that text, for each change a person makes to the query.
- `select` with the row's id, when a person moves the selection. When rows change under a new query, or the selected row goes, another takes its place: the first match; or the row a person had just moved to, the next row, else the one before. A row that comes back is selected again if the program still says so. The answer to a query that has the same rows and hits, or only adds rows after them, leaves the selection. A sheet that matches by itself sends it right after `edit`. Where the program sent the rows, the sheet draws the new row as selected at once and sends `select` before the next event a person causes, since a view reports nothing between events (owner to weigh). A program that draws a preview selects a listed row itself when it changes the rows, or the preview stays the old row's until that event.
- `activate` with the row's id, for Enter and a press that activates. An action bound to Enter sends its `action` in place of it. A second press on a row does exactly what Enter does, so with such an action it sends that `action` (owner to weigh).
- `action` with the action's id, or a question's `ok` and `cancel`, or `clear` for `Clear search`, which sends an empty `edit` too. A question is about the row that is selected when it is asked, to which the sheet scrolls: `ok` comes once, right after a `select` of that row, so a program that is late still has it selected (owner to weigh). That `select` must leave the question up, or the `ok` finds none to answer. When the row goes or the program selects another, the question closes and the sheet sends `cancel` before the next event a person causes.
- `scope`, `tab` and `toggle` with the id a person chose; `toggle` for a chip and for a folder.
- `action` with the id of the action bound to Escape, else `close`, when a person closes the sheet. The sheet closes at once.

The selection, the scope, the tab and the chips show what the program says and nothing else: each moves when the program answers its event with a new value.

## Filtering

When the program sends `total` or `hits` it does the matching: the sheet lists the rows it is given, in the order given, and marks the `hits`. When it sends neither, the sheet matches each label itself, letter case ignored.

## State model

| State                 | Owner                                | Type             | Reset or clamp rule                                                                                 |
| --------------------- | ------------------------------------ | ---------------- | --------------------------------------------------------------------------------------------------- |
| `selected`            | program                              | row id           | moves only when the program answers `select`; with no such row, none is selected                    |
| hover                 | kind                                 | row or scope     | gone when the pointer leaves the rows or the sheet closes                                           |
| `query`, caret        | program when it sets them, else kind | `String`, offset | a new `query` from the program wins                                                                 |
| `scope`, `tab`, chips | program                              | ids              | move only when the program answers `scope`, `tab` or `toggle`                                       |
| `focus`               | program when it sets it, else kind   | part             | a part that goes gives focus to the rows                                                            |
| a question's row      | kind                                 | row id           | the row selected when it was asked; the question closes, as a `cancel`, when it is so no more       |
| open folders          | program when it sets them, else kind | `Bool` per row   | a person's open or close holds until the program sends another value                                |
| closed                | kind                                 | `Bool`           | [a person's close holds](overlay.md#the-layer-rule) until the program shows another picker          |
| offsets               | kind                                 | lines            | keep the selected row in sight after a key; clamped on resize; the preview's is zero on another row |

`itemsAdd`, `itemsDel` and `order` change the rows without sending them all again. The selected row stays on its line when rows come or go above it.

## Sizing

| Proposal         | Result                                                      | Rule                                                                                                                                           |
| ---------------- | ----------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------- |
| `md`             | 60 columns; its rows, from the third row down               | the height it opened with, while the query changes                                                                                             |
| `lg`             | up to 120 columns; the window less a row above and below    | scopes and preview at the sides from 96 columns                                                                                                |
| `screen`         | the window                                                  | as `lg`                                                                                                                                        |
| under 96 columns | scopes in the head, preview under the rows                  | tabs with no room go into `More 2 ˅`                                                                                                           |
| under 60 columns | the sheet is as wide as the window; no preview, no subtitle | when the bar is full Escape's action leaves it for the head, then the keys leave the buttons, then buttons go from the left, the main one last |
| a row            | label first, then facts, badges and chips, detail           | facts go by `priority`, lowest first and those without one last, until the label has 16 cells or all it needs                                  |
| a low window     | head, query and at least three rows of the list             | the preview goes first, then the bar, the strip, the tabs, the heads over the rows, and the page around the sheet                              |

## Colour

| Part                                                | Role                                                                                             |
| --------------------------------------------------- | ------------------------------------------------------------------------------------------------ |
| page behind                                         | `disabled`, no fills                                                                             |
| ring, rules, guides                                 | `border`                                                                                         |
| title                                               | `primary` bold                                                                                   |
| subtitle, placeholder, count, heads, details, facts | `secondary`                                                                                      |
| selected row                                        | `▌` in `accent`, `selection.fill` to the ring; `selection.inactive` while another part has focus |
| icon, check, thumb, the parent's guide              | `accent`                                                                                         |
| row or scope under the pointer                      | `hover`                                                                                          |
| match                                               | `accent` bold                                                                                    |
| part with focus                                     | edges in `focus` bold                                                                            |
| active tab                                          | `solid(accent)`                                                                                  |
| badge                                               | `solid` of its tone                                                                              |
| chip that is on, action that is on                  | `accent` on `faint(accent)`                                                                      |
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
- **The check in place of the icon.** Proposed: one lead column, as in [Menu](menu.md). (owner to weigh) The alternative keeps the icon and adds a column of its own for the check, two cells wider. In `looks`, the page `looks/picker-check`.
- **The preview under 60 columns.** Proposed: left out. (owner to weigh) The alternative shows it in place of the rows after Tab, which hides the row it belongs to. In `looks`, the page `looks/picker-preview`.

## The Picker widget

The rest of this page is the contract of the `Picker` widget in `TesseraWidgets`, a control over a `Binding<Selection>` that draws its options in place. It shares the kind's name and none of its look: the inline row, the radio group, the segmented control and the menu below are the widget's, and other pages link to them here.

`Picker` is Tessera's controlled selection control over an app-supplied finite option set. The application owns both that set and the selected value through `Binding<Selection>`; Picker only derives which supplied option is selected and renders it. It retains no business data and never invents a selection. This is a widget-layer design following the controlled-widget rule in [Slice 7](../../spec/phase-4/slice-07-catalog-integration.md), with explicit focus supplied by [Slice 4](../../spec/phase-4/slice-04-focus-and-key-routing.md) and pointer delivery supplied by [Slice 5](../../spec/phase-4/slice-05-mouse-and-hit-testing.md).

The 1.0 presentations are the default inline cycling row, a radio group, a segmented control, and a menu. Each presentation is chosen through `pickerStyle` and shares the same binding, focus, and enabled rules. Picker holds one value; selecting several is the separate [MultiPicker](../widgets/multi-picker.md) type (owner decision, 2026-10-18).

Text in Picker follows the [wrap and truncation rules](../../design.md#wrap-and-truncation) (owner decision, 2026-10-18). The title, menu option labels, descriptions, and the collapsed value in a host row are content: they wrap and scroll in rows, and apps opt out with `.lineLimit(1)`. The standalone inline row's value slot, radio chips, segments, and markers are chrome, one row, and pin their own single-row values. Radio chips and segments keep their drop and truncate rules.

## Prior art

- Ratatui tabs: `~/Developer/ratatui/ratatui/main/ratatui-widgets/src/tabs.rs` -- copy its label measurement and constrained rendering of a selected item. Reject its stateful-index API and direct event model: Tessera derives the selected index from the app-owned binding and routes only focused responder input.
- Ratatui list state: `~/Developer/ratatui/ratatui/main/ratatui-widgets/src/list/state.rs` -- copy the discipline of clamping a visual index when the item collection changes. Reject retaining a selected item or offset in Picker state; an absent bound value remains absent until the user intentionally cycles it.
- Apple SwiftUI [Picker](https://developer.apple.com/documentation/swiftui/picker) -- copy the controlled selection binding, finite choices, label-builder vocabulary, and the style values `.menu`, `.radioGroup`, and `.segmented`. Reject wheel and popover presentations in 1.0; the menu style is an in-place list.
- Textual [Select](https://textual.textualize.io/widgets/select/) -- copy its compact presentation of the current choice. Reject its transient expanded list and widget-retained choice state. The menu style keeps its option list in place (owner decision, omp2 review, 2026-10).
- omp2 radio chip row, `Radio` ([`radio.rs`](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/radio.rs#L22-L209)) -- copy the chip vocabulary, the pill-capped active chip (L128-138; key K10), the Left and Right wraparound (L167-180), and the chip click (L190-197). Adjust: a chip row that does not fit wraps onto more rows instead of clipping, so every option stays visible (owner decision, omp2 review, 2026-10).
- omp2 segmented control, `Segmented` ([`segmented.rs`](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/segmented.rs#L26-L222)) -- copy the icon-and-label segments, the one-cell padding on both sides of each segment (L151-166), the active and focused treatment (L140-150), and the Left and Right wraparound (L180-193). Adjust: segments are chrome, one row, so labels tail-truncate, and a row too narrow for labels falls back to icons only (owner decision, omp2 review, 2026-10).
- omp2 select menu, `Select` ([`select.rs`](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/select.rs#L192-L1238)) -- copy the in-place option list, the cursor glyph separate from the chosen glyph, the custom "Other (type your own)" row with its editing keys, and the Up, Down, Enter, and Space behaviour (`dispatch` L540-678; owner decision, omp2 review, 2026-10). Its digit quick-select (L514-534) is in Picker 1.0 (owner decision, 2026-10-11); its multi-select is the separate [MultiPicker](../widgets/multi-picker.md) (owner decision, 2026-10-18); its description layout is the own-row form when descriptions do not fit an aligned column (owner decision, 2026-10-18); its fuzzy filter (L161-181) and `Filtered` event (L464-486) are not in 1.0 (keys C7, M2; see Out of scope).
- All three keep the choice and cursor inside themselves; Picker translates them by the [translation key](../translation-key.md). The choice is the app's `Binding<Selection>` (key D1), written on a commit where omp2 emits `Changed` (select.rs L695-714; key C6), and `value()` harvesting (select.rs L1215-1237) has no counterpart (key A10). Option records are the `options:` collection and the `content` closure (key A7), and the presentation is `.pickerStyle(_:)` (key B12). Select's `cursor`, `editing`, `custom_text`, and `scroll` (L136-154) are NodeState (keys D3, D7, D8, D4), and its direction-aware `enter(forward)` (L1125-1148) becomes a fixed cursor start (key D9). Its `Highlighted` event as the cursor moves (L453-458) has no counterpart (key C5). All three fill or underline the option under the pointer (radio.rs L109-147, segmented.rs L132-143, select.rs L931-935); Picker draws no hover (key F4; see Mouse table).

## API direction

The public API takes SwiftUI's shape: a title string or a `label` view, a required selection binding, an app-supplied finite option collection, and a value-label builder (owner decision, 2026-10-18):

```swift
public struct Picker<Label: View, Selection: Hashable, Value: View>: View {
    public init(
        selection: Binding<Selection>,
        options: [Selection],
        @ViewBuilder content: @escaping (Selection) -> Value,
        @ViewBuilder label: () -> Label
    )
}

extension Picker where Label == Text {
    public init(
        _ title: String,
        selection: Binding<Selection>,
        options: [Selection],
        @ViewBuilder content: @escaping (Selection) -> Value
    )
}
```

The title, or the `label` view, names the Picker (owner decision, 2026-10-18). It is the menu's title row, the row label when a host such as a [Form](../widgets/form.md) places the Picker, and the accessible name. The inline cycling row and the segmented control draw it before themselves, as [LabeledContent](kv.md) draws its label, and the radio group does the same. `.labelsHidden()` hides the drawn title in every presentation and keeps it as the accessible name (see [Title](#title)). The title is content and wraps.

The `selection` binding is the sole source of a selected value. The title, `options`, and `content` are immutable widget configuration supplied by the application; changing them on reconciliation is authoritative. Callers compose focus explicitly:

```swift
Picker("Size", selection: selection, options: options) { option in Text(option) }
    .focusable(pickerFocusID)
    .focused(focused, equals: pickerFocusID)
```

A `label` view takes the place of the title string:

```swift
Picker(selection: selectedRegion, options: regions) { region in
    Text(region)
} label: {
    Label("Region", icon: "home")
}
```

The presentation is chosen with the 1.0 style values of `.pickerStyle(_:)`, a style modifier (key B12). The default is the inline cycling row.

```swift
// `selectedView` is a Binding from the app's model.
Picker("View", selection: selectedView, options: views) { view in
    Label(view.title, icon: view.icon)
}
.pickerStyle(.segmented)
.labelStyle(.iconOnly)
```

- `.pickerStyle(.radioGroup)` -- a horizontal chip row that wraps onto more rows. Chips are chrome, one row each.
- `.pickerStyle(.segmented)` -- a horizontal segment control with tail-truncated labels and an icon-only fallback. Segments are chrome, one row. Segment icons are [Label](../primitives/label.md) catalog names (key K2); every catalog row has an ASCII form, and an unknown name draws its raw text.
- `.pickerStyle(.menu)` -- an in-place option list with a cursor and, when the initializer supplies `customOption`, a custom row. Option rows are content: they wrap, and the list scrolls in rows (owner decision, 2026-10-18).

The inline cycling row is a single-row control: its value slot is chrome, one row, and tail-truncates; an inherited `lineLimit` never reaches it. In a host row such as a Form row, the inline value follows the host-row content rule: it is content, wraps under the value column, and the host decides its row count (owner decision, 2026-10-18). A standalone inline row stays chrome.

The custom "Other" row is an initializer parameter, not a modifier (owner decision, 2026-10-18):

```swift
public init(
    selection: Binding<Selection>,
    options: [Selection],
    customOption: @escaping (String) -> Selection?,
    customOptionLabel: String = "Other (type your own)",
    @ViewBuilder content: @escaping (Selection) -> Value,
    @ViewBuilder label: () -> Label
)

// Where Label == Text:
public init(
    _ title: String,
    selection: Binding<Selection>,
    options: [Selection],
    customOption: @escaping (String) -> Selection?,
    customOptionLabel: String = "Other (type your own)",
    @ViewBuilder content: @escaping (Selection) -> Value
)
```

`customOption` turns the typed draft into a `Selection`, or returns `nil` to reject it: the draft stays and editing continues. No closure, no row. `Selection` is no longer constrained to `String`. The row appears only in the `.menu` style; the other styles ignore the closure. A bound value that matches no option is shown on the custom row through `content`. A typed value that equals an option marks that option and adds no row.

```swift
// `environment` is a Binding<String> from the app's model.
Picker(
    "Environment",
    selection: environment,
    options: ["Production", "Staging"],
    customOption: { draft in draft.isEmpty ? nil : draft }
) { name in Text(name) }
.pickerStyle(.menu)
```

Multi-select is the separate [MultiPicker](../widgets/multi-picker.md) type, with its own `.multiPickerStyle(_:)` (owner decision, 2026-10-18). Picker has one initializer family and holds exactly one value.

Option descriptions attach with `.optionDescription(_:)`, which takes a closure returning `String?`. A `nil` result draws no description for that option. The menu lays descriptions out in an aligned column when every one fits whole, and otherwise on their own rows under the labels (see [Menu with descriptions](#menu-with-descriptions)).

```swift
Picker("Deploy region", selection: selectedRegion, options: regions) { region in
    Text(region)
}
.optionDescription { region in regionNotes[region] }
```

Picker renders from `EnvironmentValues.isFocused` and handles keys only when `ResponderContext.isFocused` is true.

> Deferred: custom `PickerStyle` conformance, custom chrome, and style configuration wait on the [Slice 7](../../spec/phase-4/slice-07-catalog-integration.md) style contract, as Button's and Toggle's custom styles do. They must preserve the implemented selection, keyboard, pointer, enabled, and focus behavior.

## Presentations

| Presentation       | Swift value                             | Shape                                                            | Height                                             |
| ------------------ | --------------------------------------- | ---------------------------------------------------------------- | -------------------------------------------------- |
| Inline cycling row | default                                 | one row, chevrons, value slot                                    | 1, plus the title's rows when it stacks            |
| Radio group        | `.pickerStyle(.radioGroup)`             | horizontal chips, wrapped onto more rows                         | wrapped rows, plus the title's rows when it stacks |
| Segmented control  | `.pickerStyle(.segmented)`              | one row of segments, icon-only fallback                          | 1, plus the title's rows when it stacks            |
| Menu               | `.pickerStyle(.menu)`                   | in-place option list with cursor; custom row when supplied       | title row plus option rows                         |
| Menu in a host row | `.pickerStyle(.menu)` inside a host row | the value and `▾` when closed; the open list draws below the row | the value's rows when closed (1 while it fits)     |

Multi-select presentations are [MultiPicker's](../widgets/multi-picker.md#presentations).

## Widget anatomy

The default inline cycling row is one row, and it is a single-row control: the value slot is chrome (`.lineLimit(1)` applied by the component), so it tail-truncates and never wraps, whatever height or `lineLimit` the app offers (owner decision, 2026-10-18). This holds for a standalone row; in a host row such as a Form row the inline value is content, wraps under the value column, and the host decides its row count (owner decision, 2026-10-18). `Medium` is the currently selected option's label. Both chevrons stay visible at an endpoint so the control keeps a stable, recognizable shape; unavailable directions are inert rather than cycling.

```wireframe 10x1
‹ Medium ›
```

```text
Callouts (10x1, 0-based):
1. r0 c0-c9 Picker hit target -- complete allocated one-row Picker frame; its value slot
            is the only activating mouse region.
2. r0 c0    previous chevron -- U+2039; it inherits the Picker row's resolved Style and
            signals the previous direction but is not independently clickable in 1.0.
3. r0 c2-c7 value slot -- selected option label; primary click focuses before attempting
            the next selection; chrome, one row.
4. r0 c9    next chevron -- U+203A; it inherits the Picker row's resolved Style and
            signals the next direction but is not independently clickable in 1.0.
```

The other three presentations are specified under States, with their own wireframes. The inline row, radio group, and segmented control wireframes show the control alone, as under `.labelsHidden()`; [Title](#title) shows the title drawn before them.

## Widget states

### Mobile

`mobile` is 40 columns wide at natural height. Picker keeps its one-row, label-hugging geometry and is not padded to a 40x16 frame (owner decision, 2026-10-10).

```wireframe 40x1
‹ Medium ›
```

```text
Callouts (40x1, 0-based):
1. r0 c0-c9 Picker hit target -- the inline row stays label-hugging at the mobile viewport.
2. r0 c0    previous chevron -- visible navigation affordance.
3. r0 c2-c7 value slot -- selected option label, not stretched to viewport width; chrome,
            one row.
4. r0 c9    next chevron -- visible navigation affordance.
```

### Minimum

The declared normal-rendering floor is `5x1`: the two chevrons, two separating spaces, and one value-label cell. The value slot is chrome, one row, so at this floor a longer selected label tail-truncates with `truncation.mark` rather than wrapping. The floor is unchanged by the 2026-10-18 wrap rules: a single-row control keeps its own drop and truncate rules.

```wireframe 5x1
‹ M ›
```

```text
Callouts (5x1, 0-based):
1. r0 c0-c4 Picker hit target -- minimum inline frame that retains both directions and one
            label cell.
2. r0 c0    previous chevron -- previous-direction affordance.
3. r0 c2    value slot -- one-cell, grapheme-safe tail-truncated selected label; chrome, one
            row.
4. r0 c4    next chevron -- next-direction affordance.
```

### Single option

A supplied one-option set keeps both chevrons to preserve stable geometry. Its selected index is both endpoints, so every cycle attempt is inert and bubbles.

```wireframe 8x1
‹ Only ›
```

```text
Callouts (8x1, 0-based):
1. r0 c0-c7 Picker hit target -- stable one-row frame for a one-option set.
2. r0 c0    previous chevron -- visible but inert first-endpoint affordance.
3. r0 c2-c5 value slot -- the sole supplied option's label; chrome, one row.
4. r0 c7    next chevron -- visible but inert last-endpoint affordance.
```

### Absent bound value

If the bound value is absent from the current option set, Picker displays an em dash. It does not repair or write the binding. The first enabled cycle with a nonempty option set selects that set's first option and writes the binding.

```wireframe 5x1
‹ — ›
```

```text
Callouts (5x1, 0-based):
1. r0 c0-c4 Picker hit target -- stable frame while no supplied option matches the binding.
2. r0 c0    previous chevron -- visible direction affordance.
3. r0 c2    value slot -- absent-value placeholder, not a selection; chrome, one row.
4. r0 c4    next chevron -- visible direction affordance.
```

### Focused

Focus is never inferred from position. An app-installed `FocusID` match gives the inline row `focus`; its cells and geometry do not change.

```wireframe 10x1
‹ Medium ›
```

```text
Callouts (10x1, 0-based):
1. r0 c0-c9 Picker hit target -- full row uses the focused resolved Style.
2. r0 c0    previous chevron -- focused previous-direction affordance.
3. r0 c2-c7 value slot -- focused selected label and keyboard target; chrome, one row.
4. r0 c9    next chevron -- focused next-direction affordance.
```

### Disabled

A disabled Picker renders all visible cells in `disabled`, is absent from the focusable list, never changes its binding, and leaves keys and clicks unconsumed so an ancestor may handle them.

```wireframe 10x1
‹ Medium ›
```

```text
Callouts (10x1, 0-based):
1. r0 c0-c9 Picker hit target -- disabled complete row; it is not an interactive target.
2. r0 c0    previous chevron -- disabled directional chrome.
3. r0 c2-c7 value slot -- disabled selected label; chrome, one row.
4. r0 c9    next chevron -- disabled directional chrome.
```

### ASCII degraded

At the ASCII-only rung, the inline presentation replaces the Unicode chevrons with their one-cell ASCII fallbacks. Focus remains an attribute treatment rather than new geometry.

```wireframe 10x1
< Medium >
```

```text
Callouts (10x1, 0-based):
1. r0 c0-c9 Picker hit target -- same one-row geometry at the ASCII-only rung.
2. r0 c0    previous chevron -- ASCII `<` fallback for U+2039.
3. r0 c2-c7 value slot -- selected label; `—` would fall back to `-` when absent; chrome, one row.
4. r0 c9    next chevron -- ASCII `>` fallback for U+203A.
```

### Title

The inline cycling row and the segmented control draw the title before themselves, as [LabeledContent](kv.md) draws its label (owner decision, 2026-10-18): the title in `secondary`, one gap cell, then the control. `ViewThatFits` keeps them side by side when the control's natural width fits after the title; otherwise the title stacks above the control, which then takes the full width. The title is content and wraps; the control keeps its own one-row rules. The radio group, the other style that is not a list, draws its title the same way. The title is not a hit target, so a click on it bubbles. Inside a host row the host draws the title as its row label, and the Picker draws none.

`.labelsHidden()` on the Picker or an ancestor hides the drawn title in every presentation, the menu's title row included. The title stays the accessible name:

```swift
Picker("View", selection: selectedView, options: views) { view in
    Label(view.title, icon: view.icon)
}
.pickerStyle(.segmented)
.labelsHidden()
```

#### Title beside the inline row

```wireframe 15x1
Size ‹ Medium ›
```

```text
Callouts (15x1, 0-based):
1. r0 c0-c3  title -- "Size" in `secondary`; content, wraps; not a hit target.
2. r0 c4     gap -- one default cell.
3. r0 c5-c14 inline cycling row -- the Anatomy row, unchanged: chevrons and value slot;
             chrome, one row.
```

Styled grid for the title beside the inline row:

```text
── chars ──
Size ‹ Medium ›
── style ──
AAAA.BBBBBBBBBB
── legend ──
.  default
A  fg=secondary
B  fg=primary
```

#### Title stacked above the segmented control

At 24 columns the segmented fixture's natural width (28 cells) does not fit after the title "View" and its gap, so the title stacks above the segments. The segments take the full row and tail-truncate as in [Tail-truncated labels at 24 columns](#tail-truncated-labels-at-24-columns).

```wireframe 24x2
View
 ▦ Grid  ≡ List  ⚙ Set…
```

```text
Callouts (24x2, 0-based):
1. r0 c0-c3  title -- "View" in `secondary`, stacked above the control; content, wraps.
2. r1 c0-c23 segmented control -- the full row; "Settings" tail-truncates to "Set…";
             chrome, one row.
```

### Radio group

The radio group is a horizontal row of chips, one per option. The selected chip is a pill with accent background, contrast bold label, and pill caps on both sides. Unselected chips are `secondary`. A chip's width is its label plus two pill-cap cells and one gap cell. Each chip is chrome, one row (owner decision, 2026-10-18): the group is the component's own flow layout of chrome items, so a chip that does not fit on the current row wraps onto the next row, indented under the first chip, and every option stays visible and reachable. A chip wider than the row tail-truncates with `truncation.mark`; the chip pins `.lineLimit(1)`, so an inherited `lineLimit` never reaches it. Left and Right move through the options in order and wrap across rows. The `❯` cursor prefix appears only while the group is focused. Owner decision, omp2 review, 2026-10. `.radioGroup` is the wrapping chip row; the vertical list is `.menu`, so there is no third layout (owner decision, 2026-10-10). The group's floor is the gutter plus the widest chip, `9x4` for this fixture (see Sizing).

#### Wrapped to two rows

```wireframe 20x2
❯  sol   terra
   kimi  ▐fable▌
```

```text
Callouts (20x2, 0-based):
1. r0-r1 c0-c19 Radio group hit target -- each chip is one Chip hit; the group is the
            allocated frame.
2. r0 c0-c1  focus cursor -- `❯` plus a space in `focus` while focused; blank when unfocused.
3. r0 c3-c5  chip "sol" -- inactive chip; `secondary` label with padding; chrome, one row.
4. r0 c9-c13 chip "terra" -- inactive chip; starts the first row's second column stop;
            chrome, one row.
5. r1 c3-c6  chip "kimi" -- inactive chip on the wrapped row, indented under the first chip;
            chrome, one row.
6. r1 c9-c15 chip "fable" -- active pill: accent background, contrast bold label, and
            pill caps ▐ and ▌ outside the label; chrome, one row.
```

Styled grid for the wrapped radio group (owner-accepted review grid, roles renamed per [tokens.md](../tokens.md#roles)):

```text
── chars ──
❯  sol   terra
   kimi  ▐fable▌
── style ──
EEBCCCBBBCCCCC
..BCCCCBBADDDDDA
── legend ──
.  default
A  fg=accent -- pill caps
B  fg=primary
C  fg=secondary
D  fg=contrast bg=accent bold underline
E  fg=focus bold
```

#### Wrapped to one chip per row

At 14 columns no two chips share a row. Each chip takes its own row, which reads as a vertical list. It is still the chip row; the vertical list is the menu presentation. Every option is still visible.

```wireframe 14x4
❯  sol
   terra
   kimi
  ▐fable▌
```

```text
Callouts (14x4, 0-based):
1. r0-r3 c0-c13 Radio group hit target -- four rows; the group grows to the wrapped height.
2. r0 c0-c1  focus cursor -- `❯` plus a space while focused.
3. r0 c3-c5  chip "sol" -- inactive chip on the first row; chrome, one row.
4. r1 c3-c7  chip "terra" -- inactive chip on its own wrapped row; chrome, one row.
5. r2 c3-c6  chip "kimi" -- inactive chip on its own wrapped row; chrome, one row.
6. r3 c2-c8  chip "fable" -- active pill; the left cap hangs one cell left of the label
            column, so the label aligns with the other chips; chrome, one row.
```

Styled grid for the one-chip-per-row radio group:

```text
── chars ──
❯  sol
   terra
   kimi
  ▐fable▌
── style ──
EEBCCC
..BCCCCC
..BCCCC
..ADDDDDA
── legend ──
.  default
A  fg=accent -- pill caps
B  fg=primary
C  fg=secondary
D  fg=contrast bg=accent bold underline
E  fg=focus bold
```

The active chip's underline appears only while the group is focused; there is no hover treatment in 1.0 (owner decision, 2026-10-10). The grids above show the focused state.

#### Radio group floor

At the `9x4` floor each chip takes its own row, and the widest chips, "terra" and "fable", fill the row after the two-cell gutter: five label cells plus two pill caps. Every chip stays whole (owner decision, 2026-10-18; see Sizing).

```wireframe 9x4
❯  sol
   terra
   kimi
  ▐fable▌
```

```text
Callouts (9x4, 0-based):
1. r0-r3 c0-c8 Radio group hit target -- four rows at the floor width.
2. r0 c0-c1  focus cursor -- `❯` plus a space while focused.
3. r1 c2-c8  chip "terra" -- inactive; a widest chip with its two padding cells, whole;
             chrome, one row.
4. r3 c2-c8  chip "fable" -- active pill with caps ▐ and ▌, whole; chrome, one row.
```

### Segmented control

The segmented control is one row of segments. Each segment shows an icon, a label, or both, with one cell of padding on each side. Segments are chrome, one row (owner decision, 2026-10-18): each pins `.lineLimit(1)`, so an inherited `lineLimit` never reaches it and a segment label never wraps; every segment callout below is chrome, one row. The active segment is `solid(accent)`: a contrast bold label on an accent fill, with no underline in colour tiers; under `NO_COLOR` it is reverse video, bold, and underlined while the picker is focused (owner decision, 2026-10-19; [composite styles](../tokens.md#composite-styles)). Inactive segments are `secondary` on a `surface` band, and draw `primary` while the picker is focused (owner decision, 2026-10-19; [fill roles](../tokens.md#fill-roles)). Icons are monochrome, never colour emoji. When the row is too narrow for the full labels, the longest label gives up space first and tail-truncates with `truncation.mark`, keeping two characters before the mark. Below that floor, every segment shows its icon only. A segment without an icon and without room for its label keeps `truncation.mark` rather than disappearing, so no option is dropped. Owner decision, omp2 review, 2026-10. Segment icons are [Label](../primitives/label.md) catalog names: every catalog row has an ASCII form, and an unknown name draws its raw text.

#### Icons only at 40 columns

The app uses `.labelStyle(.iconOnly)`. Path, Tree, and Diff are icons only, with Tree selected. This grid draws the Nerd Font charset: each icon is two cells, the glyph and a real space, so an icon-only segment is `pad + icon(2) + pad`, four cells ([Nerd Font cells](../tokens.md#nerd-font-cells)). Under the Unicode charset Path and Tree have no icon and keep `truncation.mark`; Diff draws `▤`.

```wireframe 40x1
       
```

```text
Callouts (40x1, 0-based):
1. r0 c0-c11 Segmented group hit target -- one row; each segment is one Chip hit spanning its
            cells.
2. r0 c0-c3  Path segment -- icon-only (U+F15B), inactive; chrome, one row.
3. r0 c4-c7  Tree segment -- icon-only (U+F07B), active: `solid(accent)`; chrome, one row.
4. r0 c8-c11 Diff segment -- icon-only (U+EAE9), inactive; chrome, one row.
```

Styled grid for icons only at 40 columns (review grid, roles renamed):

```text
── chars ──
       
── style ──
AAAABBBBAAAA
── legend ──
.  default
A  fg=secondary bg=surface
B  fg=contrast bg=accent bold
```

#### Tail-truncated labels at 24 columns

"Settings" is the longest label, so it gives up space first and becomes "Set…". "Grid" and "List" keep their full labels because the row still has room for them. The grid draws the Unicode charset, so `list` is the one-cell `≡` (owner decision, 2026-10-19).

```wireframe 24x1
 ▦ Grid  ≡ List  ⚙ Set…
```

```text
Callouts (24x1, 0-based):
1. r0 c0-c23  Segmented group hit target -- one row; three segments.
2. r0 c0-c7   Grid segment -- active: `▦ Grid` with one cell of padding on each side.
3. r0 c8-c15  List segment -- inactive; full label fits.
4. r0 c16-c23 Settings segment -- inactive; label tail-truncated to `Set…` with its ⚙
            icon at c17.
```

Styled grid for tail-truncated labels at 24 columns:

```text
── chars ──
 ▦ Grid  ≡ List  ⚙ Set…
── style ──
BBBBBBBBAAAAAAAAAAAAAAAA
── legend ──
.  default
A  fg=secondary bg=surface
B  fg=contrast bg=accent bold
```

#### Icons only at 20 columns

Labels are too narrow for any useful text, so all three segments show their icons only.

```wireframe 20x1
 ▦  ≡  ⚙
```

```text
Callouts (20x1, 0-based):
1. r0 c0-c8  Segmented group hit target -- one row; the labels are dropped below the floor.
2. r0 c0-c2  Grid segment -- icon-only (▦), active.
3. r0 c3-c5  List segment -- icon-only (≡), inactive.
4. r0 c6-c8  Settings segment -- icon-only (⚙), inactive.
```

Styled grid for icons only at 20 columns:

```text
── chars ──
 ▦  ≡  ⚙
── style ──
BBBAAAAA
── legend ──
.  default
A  fg=secondary bg=surface
B  fg=contrast bg=accent bold
```

### Menu

The menu is an in-place list: the title row draws the Picker's title (owner decision, 2026-10-18), and each option takes one or more rows below it. No overlay opens. The cursor row carries a `❯` and a bold label in the `focus` role. The cursor and the chosen option are separate: `◉` in `accent` (one selection-mark colour with Toggle and Form; owner decision, 2026-10-10) marks the chosen option, and `○` in `secondary` marks every other option. The cursor starts on the chosen option, or on the first option when the bound value is absent; it clamps when the option set changes, and the `❯` appears only while the Picker is focused (owner decision, 2026-10-10). Enter or Space on an option chooses it. Under `.labelsHidden()` the menu draws no title row.

The title row and option labels are content: they word-wrap at the menu's width, a wrapped option's continuation rows indent under its label, and the cursor and selection cover every row of the option. The option list scrolls in rows when the height is fixed (see Menu scrolling in rows). `.lineLimit(1)` on an option or on the Picker, through the environment, opts out: the label then tail-truncates on its row (owner decision, 2026-10-18). The markers, cursor, and caret are chrome, one row.

The custom row exists only when the initializer receives `customOption: (String) -> Selection?`; no closure, no row (owner decision, 2026-10-18). Its label is `customOptionLabel`, defaulting to "Other (type your own)". The row starts text editing on Enter or Space, and the typed text follows a colon in `info` with a beam caret. Enter hands the draft to the closure: a non-nil value is committed and stays chosen after the caret goes away; `nil` rejects the draft and editing continues. Owner decision, omp2 review, 2026-10. In 1.0 the menu also takes digit quick-select and option descriptions (owner decision, 2026-10-11; see Menu with descriptions). Multi-select is the separate [MultiPicker](../widgets/multi-picker.md) type.

The wireframes below draw the menu at 40 columns as omp2's Select draws it, with legend roles renamed to Tessera names and a `customOption` closure. None of their labels needs a second row at this width; Wrapped option label shows one that does.

#### Cursor on an unchosen option

```wireframe 40x4
Environment
❯ ○ Production
  ○ Staging
  ○ Other (type your own)
```

```text
Callouts (40x4, 0-based):
1. r0 c0-c10  Picker title -- the title row; not a selection target; content, wraps.
2. r1 c0      cursor -- `❯` in `focus` on the cursor row; blank when unfocused.
3. r1 c2      unchosen marker -- `○` in `secondary`; chosen rows show `◉` in `accent`; chrome,
            one row.
4. r1 c4-c13  cursor label -- "Production" in the `focus` role; content, wraps.
5. r2 c4-c10  option label -- "Staging" in primary; content, wraps.
6. r3 c4-c24  custom row -- "Other (type your own)"; Enter or Space starts editing; present
            only because the Picker was given `customOption`; content, wraps.
```

Styled grid for the cursor on an unchosen option:

```text
── chars ──
Environment
❯ ○ Production
  ○ Staging
  ○ Other (type your own)
── style ──
AAAAAAAAAAA
BBCDEEEEEEEEEE
BBCDDDDDDDD
BBCDDDDDDDDDDDDDDDDDDDDDD
── legend ──
.  default
A  fg=primary bold
B  fg=focus
C  fg=secondary
D  fg=primary
E  fg=focus bold
```

#### Custom row while typing

The custom row is chosen and editing. Its typed draft follows the colon in `info`, and a beam caret follows the draft. The chosen marker is `◉` in `accent`. A click on another option while editing ends editing, discards the draft, and commits that option; a click on the custom row keeps editing (owner decision, 2026-10-10).

```wireframe 40x4
Environment
  ○ Production
  ○ Staging
❯ ◉ Other (type your own): staging-eu▏
```

```text
Callouts (40x4, 0-based):
1. r0 c0-c10  Picker title -- the title row; content, wraps.
2. r3 c0      cursor -- `❯` in `focus`; the custom row is the cursor row.
3. r3 c2      chosen marker -- `◉` in `accent`: the custom row is the chosen value; chrome, one
            row.
4. r3 c4-c24 custom label -- "Other (type your own)" in `focus`; content, wraps.
5. r3 c25-c26 separator -- ": " in `secondary`; chrome, one row.
6. r3 c27-c36 draft text -- "staging-eu" in `info`; the shared text-editing core edits it;
            chrome, one row (see the exception below).
7. r3 c37     beam caret -- `▏` in accent; shown only while editing; chrome, one row.
```

> Wrap exception (rule 1): the draft line stays on one row and scrolls horizontally around the caret, with no wrap and no tail mark. Wrapping would move text under the caret as the user types, as in [TextField](input.md). The custom label and the committed value are content and wrap (owner decision, 2026-10-18).

Styled grid for the custom row while typing:

```text
── chars ──
Environment
  ○ Production
  ○ Staging
❯ ◉ Other (type your own): staging-eu▏
── style ──
AAAAAAAAAAA
BBCDDDDDDDDDDD
BBCDDDDDDDD
HHEDHHHHHHHHHHHHHHHHHHHHHCCGGGGGGGGGGB
── legend ──
.  default
A  fg=primary bold
B  fg=accent -- caret
C  fg=secondary
D  fg=primary
E  fg=accent
G  fg=info
H  fg=focus
```

#### Custom row after commit

`customOption` accepted the draft and Enter committed it. The row stays chosen and shows the committed value through `content`; the caret goes away. A `nil` result from the closure would have rejected the draft and kept editing. An empty draft on Enter ends editing and leaves the bound value unchanged. Escape after a commit clears the draft, and the committed value stays (owner decision, 2026-10-10).

```wireframe 40x4
Environment
  ○ Production
  ○ Staging
❯ ◉ Other (type your own): staging-eu
```

```text
Callouts (40x4, 0-based):
1. r0 c0-c10  Picker title -- the title row; content, wraps.
2. r3 c2      chosen marker -- `◉` in `accent`; the custom value is committed; chrome, one row.
3. r3 c4-c24 custom label -- `customOptionLabel`, "Other (type your own)" in `focus`;
            content, wraps.
4. r3 c27-c36 committed value -- "staging-eu" drawn through `content` in `info`; no caret, no
            editing; content, wraps.
```

Styled grid for the custom row after commit:

```text
── chars ──
Environment
  ○ Production
  ○ Staging
❯ ◉ Other (type your own): staging-eu
── style ──
AAAAAAAAAAA
BBCDDDDDDDDDDD
BBCDDDDDDDD
HHEDHHHHHHHHHHHHHHHHHHHHHCCGGGGGGGGGG
── legend ──
.  default
A  fg=primary bold
B  fg=accent
C  fg=secondary
D  fg=primary
E  fg=accent
G  fg=info
H  fg=focus
```

#### No selection

With no bound option, no row shows `◉`, and the cursor starts on the first option (Vim in this capture; owner decision, 2026-10-10). The title row stays primary bold.

```wireframe 40x5
Editor
❯ ○ Vim
  ○ Emacs
  ○ Nano
  ○ Helix
```

```text
Callouts (40x5, 0-based):
1. r0 c0-c5 Picker title -- the title row; content, wraps.
2. r1-r4    option rows -- every option is unchosen; `○` in `secondary`; labels are content, wraps.
3. r1 c0    cursor -- `❯` in `focus` on "Vim"; the cursor does not select it.
```

Styled grid for no selection:

```text
── chars ──
Editor
❯ ○ Vim
  ○ Emacs
  ○ Nano
  ○ Helix
── style ──
AAAAAA
HHCDHHH
BBCDDDDDD
BBCDDDDD
BBCDDDDDD
── legend ──
.  default
A  fg=primary bold
B  fg=accent
C  fg=secondary
D  fg=primary
H  fg=focus
```

#### Wrapped option label

An option label wider than the row wraps at word boundaries. The marker and cursor belong to the option's first row; continuation rows indent under the label, past the four prefix cells. The cursor and selection cover every row of the option, so both label rows take the cursor treatment (owner decision, 2026-10-18).

```wireframe 24x4
Theme
❯ ◉ Solarized light with
    high contrast
  ○ Nord
```

```text
Callouts (24x4, 0-based):
1. r0 c0-c4   Picker title -- the title row; content, wraps.
2. r1 c0      cursor -- `❯` in `focus` on the option's first row.
3. r1 c2      chosen marker -- `◉` in `accent`, on the first row only; chrome, one row.
4. r1 c4-c23  label, first row -- "Solarized light with" in `focus` bold; content, wraps.
5. r2 c4-c16  label, continuation row -- "high contrast", indented under the label and part of
              the same cursor option; content, wraps.
6. r3 c2      unchosen marker -- `○` in `secondary`.
7. r3 c4-c7   option label -- "Nord" in primary; content, wraps.
```

With `.lineLimit(1)` on the option or the Picker, the first label would instead tail-truncate on one row: "Solarized light wit…". <!-- codespell:ignore wit -->

#### Menu floor

The menu's floor is `14x6` for the `Environment` fixture: the four prefix cells plus the widest label word, "Production" (ten cells); the title "Environment" (eleven cells) is narrower. Every word stays whole, and "Other (type your own)" wraps to three rows in the ten cells after the prefix (owner decision, 2026-10-18; see Sizing).

```wireframe 14x6
Environment
❯ ○ Production
  ○ Staging
  ○ Other
    (type your
    own)
```

```text
Callouts (14x6, 0-based):
1. r0 c0-c10    Picker title -- the title row; content, wraps.
2. r1 c0        cursor -- `❯` in `focus` on the cursor row.
3. r1 c4-c13    label "Production" -- the widest word, whole in the ten cells after the
                prefix; content, wraps.
4. r3-r5 c4-c13 custom row label -- "Other (type your own)" on three rows, continuation
                rows indented under the label; content, wraps.
```

#### Menu with descriptions

Each option may carry a description, drawn in `secondary` and content (owner decision, 2026-10-11). The layout is chosen per menu with `ViewThatFits`, never per option (owner decision, 2026-10-18):

- **Aligned column.** When every description fits whole in the cells after the column, the descriptions align in a `secondary` column that starts two cells after the widest label, past the four prefix cells. Each option stays one row.
- **Own rows.** Otherwise every description goes on its own row under its label, indented to the label column (omp2's layout). On its own row a description wraps and never tail-truncates, and a description is never dropped.

The cursor and selection cover an option's description row. The same rule applies to the open list of a menu in a host row, measured from its four-cell indent.

##### Aligned column

```wireframe 40x5
Deploy region
❯ ◉ eu-west   Ireland, lowest latency
  ○ us-east   Virginia, most capacity
  ○ ap-south  Mumbai, for APAC users
  ○ sa-east   Sao Paulo, lowest cost
```

```text
Callouts (40x5, 0-based):
1. r0 c0-c12   Picker title -- the title row; content, wraps.
2. r1 c0       cursor -- `❯` in `focus`, drawn while focused.
3. r1 c2       chosen mark -- `◉` in `accent`; the other rows show `○` in `secondary`.
4. r1 c4-10    label "eu-west" -- `focus` bold on the cursor row; content, wraps.
5. r1-r4 c14   description column -- starts at cell 14: four prefix cells, the widest label
               "ap-south" (eight cells), and two cells.
6. r1 c14-36   description "Ireland, lowest latency" -- `secondary`; fits whole in the 26 cells
               that remain; content, wraps.
7. r3 c14-35   description "Mumbai, for APAC users" -- `secondary`; fits whole; content, wraps.
```

##### Own rows

The ap-south description is 57 cells and does not fit whole in the 26 cells after the column, so the whole menu switches layout: every description sits under its label. The ap-south description wraps in the 36 cells after the indent.

```wireframe 40x10
Deploy region
❯ ◉ eu-west
    Ireland, lowest latency
  ○ us-east
    Virginia, most capacity
  ○ ap-south
    Mumbai, for APAC users, best for
    India and Southeast Asia
  ○ sa-east
    Sao Paulo, lowest cost
```

```text
Callouts (40x10, 0-based):
1. r0 c0-c12   Picker title -- the title row; content, wraps.
2. r1 c0       cursor -- `❯` in `focus` on the first option's label row.
3. r1 c2       chosen mark -- `◉` in `accent`; the other label rows show `○` in `secondary`.
4. r1 c4-10    label "eu-west" -- `focus` bold; content, wraps.
5. r2 c4-26    description "Ireland, lowest latency" -- `secondary`, indented to the label column;
               content, wraps.
6. r6-r7 c4-35 description "Mumbai, for APAC users, best for India and Southeast Asia" --
               `secondary`, wrapped to two rows in the 36 cells after the indent; never
               tail-truncated; content, wraps.
```

#### Menu scrolling in rows

When the menu's height is fixed, the title row stays pinned and the option rows scroll in a viewport beneath it, following the [ScrollView contract](scroll.md#rows-and-variable-height-content) (owner decision, 2026-10-18). The offset, the thumb, and paging count rows, not options. PgUp and PgDn page the offset by `V` rows and move the cursor by the same rows, so the cursor keeps its screen row; near the end the offset stops at its maximum and the cursor moves the rest of the way to the last option (owner decision, 2026-10-23). Here the own-rows fixture sits in a `40x6` menu: the viewport is `V = 5` rows and the options take `C = 2 + 2 + 3 + 2 = 9` rows. The offset is 3 rows, so us-east shows only its description row and sa-east only its label row. The indicator takes the last column, so content wraps at 39. The thumb is `max(1, floor(5 * 5 / 9)) = 2` rows starting at `floor(3 * (5 - 2) / (9 - 5)) = 2`. The cursor is on ap-south, which is wholly in view.

```wireframe 40x6
Deploy region
    Virginia, most capacity           │
❯ ○ ap-south                          │
    Mumbai, for APAC users, best for  █
    India and Southeast Asia          █
  ○ sa-east                           │
```

```text
Callouts (40x6, 0-based):
1. r0 c0-c12   Picker title -- the title row, outside the scrolling region; content, wraps.
2. r1 c4-c26   partial item, top -- the description row of us-east; its label row is above
               the viewport. The partial item draws its visible row with no mark.
3. r2 c0       cursor -- `❯` in `focus` on ap-south, a whole item in view.
4. r3-r4 c4-c35 description of ap-south -- two wrapped rows; content, wraps.
5. r5 c2-c10   partial item, bottom -- the label row of sa-east; its description row is below
               the viewport.
6. r1-r5 c39   scroll indicator -- track `│` and a two-row thumb `█` on r3-r4.
```

## Widget state model

Each presentation owns its own state. Picker retains no business data in any presentation; the only widget-retained values are the UI states named below.

### Inline cycling row

| State                              | Owner       | Type                                                   | Reset or clamp rule                                                                                                                                                                                                                                                                                                                                           |
| ---------------------------------- | ----------- | ------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| selection                          | Binding     | `Binding<Selection>`                                   | App-owned source of truth. Picker writes only a supplied option after an enabled interior cycle or a first cycle from an absent value; an external replacement is authoritative.                                                                                                                                                                              |
| is enabled                         | Environment | `Bool`                                                 | Read on every reconciliation. `false` removes Picker from the focusable list and prevents activation without changing `selection`.                                                                                                                                                                                                                            |
| semantic Styles                    | Environment | `primary`, `focus`, and `disabled` full `Style` values | Read on every render; the resolved row Style is primary when enabled and unfocused, focus when focused, and disabled when disabled.                                                                                                                                                                                                                           |
| option count                       | derived     | `Int`                                                  | Recomputed from the current app-supplied option set on every reconciliation; clamps to `0...Int.max` and never changes the set.                                                                                                                                                                                                                               |
| selected option index              | derived     | `Int?`                                                 | Recompute by searching the current option set on every reconciliation. It is `nil` when the set is empty or `selection` is absent; Picker shows the placeholder and does not write the binding. Otherwise it is in `0...(option count - 1)`.                                                                                                                  |
| is focused                         | Environment | `Bool`                                                 | Injected below the explicit `.focusable` modifier from the FocusManager's live identity; Picker reads it during rendering and checks `ResponderContext.isFocused` for events.                                                                                                                                                                                 |
| value slot geometry and truncation | derived     | `TerminalSize` and rendered grapheme range             | Recomputed from the final one-row allocation on every layout; clamp to the value slot, tail-truncate at grapheme boundaries with `truncation.mark`, and never increase height.                                                                                                                                                                                |
| title layout                       | derived     | beside or stacked                                      | Recomputed on every layout by [`ViewThatFits`](../primitives/view-that-fits.md) (key G10): the title sits before the row, in `secondary` with one gap cell, when the row's natural width fits after it; otherwise it stacks above the row. Never stored. The radio group and segmented control lay out their title the same way (owner decision, 2026-10-18). |
| labels hidden                      | Environment | `Bool`                                                 | Set by `.labelsHidden()` on the Picker or an ancestor; read on every layout. `true` draws no title in any presentation; the title stays the accessible name.                                                                                                                                                                                                  |

The title, option set, and label builder are immutable widget configuration, not retained business state. The inline cycling row has no expanded presentation, so it needs no open or reveal `NodeState`.

### Radio group

| State                 | Owner       | Type                 | Reset or clamp rule                                                                                                                                                                                                                                                                                               |
| --------------------- | ----------- | -------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| selection             | Binding     | `Binding<Selection>` | App-owned. Picker writes only a supplied option after a Left, Right, or chip click. From an absent value, Left or Right selects the first option.                                                                                                                                                                 |
| selected option index | derived     | `Int?`               | Recomputed from `selection` on every reconciliation; `nil` when the value is absent, and the group shows no pill.                                                                                                                                                                                                 |
| cursor index          | NodeState   | `Int`                | Position, not data (key D3). Keyboard position of the `❯` prefix while focused. Starts on the chosen option, or on 0 when the value is absent, without choosing it (owner decision, 2026-10-10); that start is its reset rule (key D9). Clamped on every reconciliation; not written to `selection`.              |
| wrapped layout        | derived     | rows of chip indices | Recomputed from the final allocated width on every layout by [wrapped Flex](../primitives/flex.md) (key G6). A chip starts a new row when it would exceed the width; wrapped rows indent three cells under the first chip. Chips are chrome, one row each; a chip wider than the row tail-truncates. Never clips. |
| is focused            | Environment | `Bool`               | Controls the `❯` cursor prefix and the active underline, which are drawn only while focused; there is no hover treatment in 1.0 (key F4). Events are checked through `ResponderContext.isFocused`.                                                                                                                |

### Menu

| State              | Owner       | Type                 | Reset or clamp rule                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| ------------------ | ----------- | -------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| selection          | Binding     | `Binding<Selection>` | App-owned (key D1); a commit writes it (key C6). Picker writes only on Enter, Space, a digit, or a click that commits an option, or on Enter that ends custom editing with a value `customOption` accepts.                                                                                                                                                                                                                                                                                                                                                  |
| chosen option      | derived     | `Int?`               | Recomputed from `selection`; the matching row shows `◉` in `accent`. `nil` when the value is absent; no row is marked. With `customOption`, a value that matches no option is a custom value: the custom row is marked and shows it through `content`. A custom value equal to an option marks that option and adds no row.                                                                                                                                                                                                                                 |
| cursor index       | NodeState   | `Int`                | Keyboard position within the list, not business data and not written to `selection` (key D3). Clamped to `0...(option count - 1)` on every reconciliation. Starts on the chosen option, or on the first option when the value is absent (owner decision, 2026-10-10); that start is its reset rule (key D9).                                                                                                                                                                                                                                                |
| editing            | NodeState   | `Bool`               | Interaction in flight (key D7). `true` after Enter or Space chooses the custom row. Ends on Enter with an accepted value or on Escape; a draft `customOption` rejects (`nil`) leaves it `true`. Reset to `false` when the custom row is removed. The custom row exists only when the initializer received `customOption`; without it `editing` is always `false` (owner decision, 2026-10-18).                                                                                                                                                              |
| draft text         | NodeState   | `String`             | An uncommitted draft (key D8): losing it loses unfinished input, never a committed value. Accepts typed text only while editing. Enter passes a nonempty draft to `customOption`; an accepted value is written to `selection`, a `nil` result keeps the draft and editing, and an empty draft ends editing and leaves `selection` unchanged. Escape clears the draft; a committed value stays (owner decision, 2026-10-10). The row shows the committed value through `content` when it is chosen.                                                          |
| scroll offset      | NodeState   | `Int`                | Rows above the viewport (owner decision, 2026-10-18); no binding owns it (key D4). Clamped to `0...max(0, content rows - visible rows)` on every reconciliation and after a width change re-wraps the options; then reveal re-applies to the cursor option, changing the offset by the fewest rows that show every row of it (an option taller than the viewport aligns its first row with the top). PgUp and PgDn move it by `V` rows (the visible rows) and the cursor by the same rows, so the cursor keeps its screen row (owner decision, 2026-10-23). |
| option heights     | derived     | `[Int]`              | A layout cache, never stored (key D10). Each option is measured at the content width with a nil height and re-measured on every width change; content extent is their sum. The title row is outside the scrolling region.                                                                                                                                                                                                                                                                                                                                   |
| description layout | derived     | aligned or own rows  | Recomputed per menu on every layout by [`ViewThatFits`](../primitives/view-that-fits.md) (key G10): aligned when every description fits whole in the cells after the column, otherwise own rows for every description (owner decision, 2026-10-18). Never stored.                                                                                                                                                                                                                                                                                           |
| is focused         | Environment | `Bool`               | Gates every key in the key table; the cursor prefix is drawn while focused.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                 |

### Segmented control

| State                 | Owner       | Type                             | Reset or clamp rule                                                                                                                                                                                                                                                                                                      |
| --------------------- | ----------- | -------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| selection             | Binding     | `Binding<Selection>`             | App-owned. Picker writes only after Left, Right, or a segment click.                                                                                                                                                                                                                                                     |
| selected option index | derived     | `Int?`                           | Recomputed from `selection`; `nil` when the value is absent, and no segment is active.                                                                                                                                                                                                                                   |
| label presentation    | derived     | per-segment icon, label, or both | Recomputed from the final width on every layout: first the longest label tail-truncates to two characters plus `truncation.mark`; below that floor every segment is icon-only. Never changes `selection`.                                                                                                                |
| segment widths        | derived     | cells per segment                | Recomputed on every layout as icon width, one padding cell on each side, and label width (when shown). A Nerd Font icon is two cells, the glyph and its gap; a Unicode icon is one cell plus one gap cell ([Nerd Font cells](../tokens.md#nerd-font-cells)). A segment with no icon and no room keeps `truncation.mark`. |
| is focused            | Environment | `Bool`                           | While focused, unselected labels brighten from `secondary` to `primary`; under `NO_COLOR` the same brightening shows as dim to default, and the selected segment, reverse and bold, also underlines (owner decision, 2026-10-19). Events are checked through `ResponderContext.isFocused`.                               |

### Menu in a host row

| State        | Owner       | Type     | Reset or clamp rule                                                                                                                                                                                                                                            |
| ------------ | ----------- | -------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| open         | NodeState   | `Bool`   | Interaction in flight (key D7). Set by Enter, Space, or a click on the closed row. Cleared without committing by Escape, focus loss, or a click outside; cleared by Enter that commits and by a click on the row while open.                                   |
| cursor index | NodeState   | `Int`    | Position, not data (key D3). Starts on the chosen option when opened, or on the first option when none is chosen (key D9). Clamped on every reconciliation.                                                                                                    |
| summary      | derived     | `String` | The chosen label, or `—` when absent. Content (owner decision, 2026-10-18): it wraps at word boundaries under the value column, and `▾` follows its last word. The host decides the row count; a host that fixes one row gets a marked cut, `…` with `▾` kept. |
| is focused   | Environment | `Bool`   | Focus loss closes an open list. A disabled row is absent from focus and cannot open.                                                                                                                                                                           |

The multi-select host row state is in [MultiPicker](../widgets/multi-picker.md#state-model).

## Widget key table

### Inline cycling row

| Key   | Precondition                                                                            | Effect                                                        | Consumed |
| ----- | --------------------------------------------------------------------------------------- | ------------------------------------------------------------- | -------- |
| Right | focused and is enabled and option count is positive and selected option index is absent | sets `selection` to the first supplied option via binding     | yes      |
| Down  | focused and is enabled and option count is positive and selected option index is absent | sets `selection` to the first supplied option via binding     | yes      |
| Left  | focused and is enabled and option count is positive and selected option index is absent | sets `selection` to the first supplied option via binding     | yes      |
| Up    | focused and is enabled and option count is positive and selected option index is absent | sets `selection` to the first supplied option via binding     | yes      |
| Right | focused and is enabled and selected option index is below option count minus one        | advances `selection` to the next supplied option via binding  | yes      |
| Down  | focused and is enabled and selected option index is below option count minus one        | advances `selection` to the next supplied option via binding  | yes      |
| Left  | focused and is enabled and selected option index is above zero                          | moves `selection` to the previous supplied option via binding | yes      |
| Up    | focused and is enabled and selected option index is above zero                          | moves `selection` to the previous supplied option via binding | yes      |
| Right | focused and is enabled and selected option index equals option count minus one          | leaves `selection` unchanged at the last option               | no       |
| Down  | focused and is enabled and selected option index equals option count minus one          | leaves `selection` unchanged at the last option               | no       |
| Left  | focused and is enabled and selected option index equals zero                            | leaves `selection` unchanged at the first option              | no       |
| Up    | focused and is enabled and selected option index equals zero                            | leaves `selection` unchanged at the first option              | no       |

No key handler exists when `option count` is zero, when Picker is disabled, or for keys not listed above. Those events bubble unchanged. Endpoint bubbling deliberately mirrors the boundary behavior of [ScrollView](scroll.md). The inline row does not cycle past its endpoints; the radio group and segmented control wrap around (see below).

### Radio group

| Key         | Precondition                                                                            | Effect                                                                                             | Consumed |
| ----------- | --------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------- | -------- |
| Right       | focused and is enabled and option count is positive                                     | advances `selection` to the next supplied option; the last option wraps to the first, across rows  | yes      |
| Left        | focused and is enabled and option count is positive                                     | moves `selection` to the previous supplied option; the first option wraps to the last, across rows | yes      |
| Right       | focused and is enabled and option count is positive and selected option index is absent | sets `selection` to the first supplied option via binding                                          | yes      |
| Left        | focused and is enabled and option count is positive and selected option index is absent | sets `selection` to the first supplied option via binding                                          | yes      |
| Right, Left | focused and is enabled and option count is zero                                         | no handler                                                                                         | no       |
| Up, Down    | any                                                                                     | no handler; bubbles                                                                                | no       |

Left and Right wrap modularly, as in omp2 radio (owner decision, 2026-10-10: wraparound is kept). A single-option group consumes Left and Right and leaves `selection` unchanged. An unfocused or disabled group returns Skip.

### Menu

| Key                                            | Precondition                                                                                             | Effect                                                                                                                                                                                                                                                             | Consumed |
| ---------------------------------------------- | -------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | -------- |
| Up                                             | focused and is enabled and option count is positive and not editing and cursor is below the first option | moves cursor to the previous option; `selection` unchanged                                                                                                                                                                                                         | yes      |
| Up                                             | focused and is enabled and option count is positive and not editing and cursor is on the first option    | cursor unchanged; clamps without wrapping                                                                                                                                                                                                                          | no       |
| Down                                           | focused and is enabled and option count is positive and not editing and cursor is above the last option  | moves cursor to the next option; `selection` unchanged                                                                                                                                                                                                             | yes      |
| Down                                           | focused and is enabled and option count is positive and not editing and cursor is on the last option     | cursor unchanged; clamps without wrapping                                                                                                                                                                                                                          | no       |
| PgUp                                           | focused and is enabled and option count is positive and not editing                                      | moves scroll offset up `V` rows, clamped to 0, and moves cursor up the same rows, to the option containing that row, clamped to the first option (the rest of the way to the first option when the offset stops at 0); `selection` unchanged                       | yes      |
| PgDn                                           | focused and is enabled and option count is positive and not editing                                      | moves scroll offset down `V` rows, clamped to the maximum, and moves cursor down the same rows, to the option containing that row, clamped to the last option (the rest of the way to the last option when the offset stops at its maximum); `selection` unchanged | yes      |
| Home                                           | focused and is enabled and option count is positive and not editing                                      | moves cursor to the first option; consumed even when the cursor is already there                                                                                                                                                                                   | yes      |
| End                                            | focused and is enabled and option count is positive and not editing                                      | moves cursor to the last option; consumed even when the cursor is already there                                                                                                                                                                                    | yes      |
| Enter                                          | focused and is enabled and not editing and cursor is on an option other than the custom row              | commits the cursor option via binding                                                                                                                                                                                                                              | yes      |
| Enter                                          | focused and is enabled and not editing and cursor is on the custom row                                   | chooses the custom row and starts editing; `selection` written on commit                                                                                                                                                                                           | yes      |
| Space                                          | focused and is enabled and not editing and cursor is on an option other than the custom row              | commits the cursor option via binding, as Enter does                                                                                                                                                                                                               | yes      |
| Space                                          | focused and is enabled and not editing and cursor is on the custom row                                   | chooses the custom row and starts editing                                                                                                                                                                                                                          | yes      |
| Enter                                          | editing                                                                                                  | ends editing when `customOption` accepts the nonempty draft: the value is committed via binding. A `nil` result rejects the draft: editing continues and `selection` is unchanged. An empty draft ends editing and leaves `selection` unchanged                    | yes      |
| Esc                                            | editing                                                                                                  | ends editing and clears the draft text; `selection` unchanged by this key                                                                                                                                                                                          | yes      |
| Esc                                            | focused and enabled and not editing and custom row is chosen                                             | clears the draft text if any; the committed `selection` stays                                                                                                                                                                                                      | yes      |
| Backspace, Ctrl-U, Ctrl-W, printable character | editing                                                                                                  | edited by the shared text-editing core                                                                                                                                                                                                                             | yes      |
| any other key                                  | editing                                                                                                  | no effect; swallowed so the draft is not disturbed                                                                                                                                                                                                                 | yes      |
| any key                                        | not focused, disabled, or option count is zero                                                           | no handler; bubbles                                                                                                                                                                                                                                                | no       |
| Left, Right, other keys                        | focused and enabled and not editing                                                                      | no handler; bubbles                                                                                                                                                                                                                                                | no       |
| Esc                                            | focused and enabled and not editing and custom row is not chosen                                         | no handler; bubbles                                                                                                                                                                                                                                                | no       |
| 1 to 9                                         | focused and is enabled and not editing and option count is at least N                                    | commits the Nth option via binding, as Enter does; the custom row, if Nth, starts editing                                                                                                                                                                          | yes      |
| 1 to 9                                         | focused and is enabled and not editing and option count is below N                                       | no handler; bubbles                                                                                                                                                                                                                                                | no       |

Digits 1 to 9 pick the Nth option in display order (owner decision, 2026-10-11). Options past the ninth have no digit and are reached with the arrow or page keys. Digit labels are not drawn on rows, and [KeyLegend](../widgets/key-legend.md) shows `1–9 choose` (owner decision, 2026-10-18). The custom row, when `customOption` is supplied, is the last option and counts toward the digits.

Moving the cursor writes nothing and calls nothing: the cursor is position, not data, so Picker has no highlight callback (key C5). Paste is routed to the focused Picker like a key (key E7): while editing, the shared text-editing core inserts it into `draft text` as [TextField's paste-input contract](input.md#paste-input-contract) inserts into its text, each line break becoming a space, and consumes it; otherwise paste bubbles.

Multi-select keys live in [MultiPicker](../widgets/multi-picker.md#key-table): there Space toggles, Enter never toggles, and a standalone menu or radio group lets Enter bubble (owner decision, 2026-10-18). Single-select Picker is unchanged: Enter chooses.

### Segmented control

| Key         | Precondition                                                                            | Effect                                                                                | Consumed |
| ----------- | --------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------- | -------- |
| Right       | focused and is enabled and option count is positive                                     | advances `selection` to the next supplied option; the last option wraps to the first  | yes      |
| Left        | focused and is enabled and option count is positive                                     | moves `selection` to the previous supplied option; the first option wraps to the last | yes      |
| Right       | focused and is enabled and option count is positive and selected option index is absent | sets `selection` to the first supplied option via binding                             | yes      |
| Left        | focused and is enabled and option count is positive and selected option index is absent | sets `selection` to the first supplied option via binding                             | yes      |
| Right, Left | focused and is enabled and option count is zero                                         | no handler                                                                            | no       |
| Up, Down    | any                                                                                     | no handler; bubbles                                                                   | no       |

These rows match the radio group's. From an absent value, Left or Right writes the first option, the rule [Open questions](#widget-open-questions) resolves for every presentation.

## Widget mouse table

`click` means a primary click. Pointer delivery uses Slice 5 hit testing. Where a click selects, it installs this Picker's explicit focus before attempting selection, in every presentation, as the inline value-slot click does (owner decision, 2026-10-10). No presentation has a `move` row: Picker draws no hover and requests no pointer motion (key F4). That is an owner decision for the radio group (2026-10-10); the segmented control and the menu define no hover either.

### Inline cycling row

`click` on the value slot follows the same non-wrapping rules as the keys below.

| Event | Region           | Precondition                                                                | Effect                                                                                                    | Consumed |
| ----- | ---------------- | --------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------- | -------- |
| click | value slot       | is enabled and option count is positive and selected option index is absent | installs this Picker's focus, then sets `selection` to the first supplied option via binding              | yes      |
| click | value slot       | is enabled and selected option index is below option count minus one        | installs this Picker's focus, then advances `selection` to the next supplied option via binding           | yes      |
| click | value slot       | is enabled and selected option index equals option count minus one          | installs this Picker's focus, leaves `selection` unchanged because the next option is unavailable         | no       |
| click | value slot       | not is enabled                                                              | leaves focus and `selection` unchanged                                                                    | no       |
| click | previous chevron | always                                                                      | does not install focus or change `selection`; the visual affordance is not independently clickable in 1.0 | no       |
| click | next chevron     | always                                                                      | does not install focus or change `selection`; the visual affordance is not independently clickable in 1.0 | no       |

An enabled value-slot click deliberately follows the same non-wrapping next-direction rule as Right and Down. Pointer events outside the value slot have no Picker handler and bubble.

### Radio group

| Event                | Region                 | Precondition                                                               | Effect                                                                        | Consumed |
| -------------------- | ---------------------- | -------------------------------------------------------------------------- | ----------------------------------------------------------------------------- | -------- |
| click                | chip `i`               | is enabled and `i` is below option count and `i` is not the selected index | installs this Picker's focus, then sets `selection` to option `i` via binding | yes      |
| click                | chip `i`               | is enabled and `i` is the selected index                                   | installs this Picker's focus; leaves `selection` unchanged                    | yes      |
| click                | chip `i`               | `i` is at or above option count                                            | no handler                                                                    | no       |
| click                | gutter, gaps, row ends | always                                                                     | no handler; bubbles                                                           | no       |
| click                | any                    | not is enabled                                                             | leaves focus and `selection` unchanged                                        | no       |
| wheel-*, other mouse | any                    | always                                                                     | no handler; bubbles                                                           | no       |

### Menu

| Event                | Region                       | Precondition                                                                     | Effect                                                                                                     | Consumed |
| -------------------- | ---------------------------- | -------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------- | -------- |
| click                | option row                   | is enabled, option count is positive, row is not the custom row, and not editing | installs this Picker's focus, moves cursor to that row, then commits it via binding                        | yes      |
| click                | option row                   | is enabled, option count is positive, row is not the custom row, and editing     | ends editing and discards the draft; installs focus, moves cursor to that row, then commits it via binding | yes      |
| click                | custom row                   | is enabled, option count is positive, and not editing                            | installs focus, moves cursor to the custom row, then chooses it and starts editing (same as Enter)         | yes      |
| click                | custom row                   | is enabled, option count is positive, and editing                                | installs focus and moves cursor to the custom row; editing and the draft continue                          | yes      |
| click                | title row, below last option | always                                                                           | no handler; bubbles                                                                                        | no       |
| wheel-up, wheel-down | any                          | is enabled and option count is positive                                          | moves cursor one option up or down; consumed even when already at the first or last option                 | yes      |
| wheel-up, wheel-down | any                          | option count is zero                                                             | no handler; bubbles                                                                                        | no       |
| click                | any                          | not is enabled                                                                   | leaves focus, cursor, and `selection` unchanged                                                            | no       |
| other mouse          | any                          | always                                                                           | no handler; bubbles                                                                                        | no       |

The wheel moves the menu's cursor, not a viewport offset, and reveal then scrolls the list (key F7).

### Segmented control

| Event       | Region                                           | Precondition                                                               | Effect                                                                        | Consumed |
| ----------- | ------------------------------------------------ | -------------------------------------------------------------------------- | ----------------------------------------------------------------------------- | -------- |
| click       | segment `i`                                      | is enabled and `i` is below option count and `i` is not the selected index | installs this Picker's focus, then sets `selection` to option `i` via binding | yes      |
| click       | segment `i`                                      | is enabled and `i` is the selected index                                   | installs this Picker's focus; leaves `selection` unchanged                    | yes      |
| click       | outside segments or `i` at or above option count | always                                                                     | no handler; bubbles                                                           | no       |
| click       | any                                              | not is enabled                                                             | leaves focus and `selection` unchanged                                        | no       |
| other mouse | any                                              | always                                                                     | no handler; bubbles                                                           | no       |

## Menu collapsed in a host row

A Picker `.menu` can sit inside a host row, such as a Form row. The host supplies the label column and draws the Picker's title there as the row label (owner decision, 2026-10-18). The Picker takes the value column after it, up to the row's right edge. Collapsed, the row shows the chosen option's label and an open marker `▾` in `secondary` ([Marks](../tokens.md#marks), `dropdown`).

The collapsed value is content (owner decision, 2026-10-18). It wraps at word boundaries under the value column, and `▾` follows its last word after one space, moving to the next row like a word when the last row has no room. The host decides how many rows the value gets: Form stacks its label above the value before the value wraps (see [Form](../widgets/form.md#narrow-17-columns)), and a host that fixes one row gets a marked cut, the value tail-truncated with `…` and `▾` kept after it. An inherited `lineLimit` reaches the value as it reaches any content.

Enter or Space opens the option list in place, below the row; the list takes rows in flow and is not a layer (key H3). The open list draws no title row: the host row above it is its heading. Its option rows are the menu's rows, indented four cells; they wrap in the width after the indent and scroll in rows like the standalone menu. Esc or focus loss closes the list without committing. Enter commits a choice and closes the list. While the row is closed, its keys bubble to the host.

The option rows keep the menu's marks, cursor, and digit rules (see the Menu states). Descriptions draw in the open list with the same layout rule, measured from the four-cell indent. Form links to this section instead of restating its dropdown keys. A multi-select host is a [MultiPicker](../widgets/multi-picker.md#menu-in-a-host-row); it keeps the list open while Space toggles and closes it on Enter (owner decision, 2026-10-18).

### Closed row

```wireframe 40x1
Region      eu ▾
```

```text
Callouts (40x1, 0-based):
1. r0 c0-c11  host label -- "Region", the Picker's title, drawn by the host as its row
              label; not drawn by Picker.
2. r0 c12-c13 value -- "eu", the chosen option's label, in `info`, as Form's select value;
              content, wraps.
3. r0 c15     open marker -- `▾` in `secondary`; drawn while closed and while open.
```

### Closed row, wrapped value

A host that keeps its label column at 24 columns leaves a 12-cell value column. The value "Europe West (Ireland)" does not fit one row, so it wraps there, and `▾` follows the last word. Form would first stack its label above the value (see [Form](../widgets/form.md)).

```wireframe 24x2
Region      Europe West
            (Ireland) ▾
```

```text
Callouts (24x2, 0-based):
1. r0 c0-c5   host label -- "Region", the Picker's title, drawn by the host.
2. r0 c12-c22 value, first row -- "Europe West" in `info`; content, wraps.
3. r1 c12-c20 value, continuation -- "(Ireland)", under the value column; content, wraps.
4. r1 c22     open marker -- `▾` in `secondary`, one space after the last word.
```

### Open list, single-select

```wireframe 40x4
Region      eu ▾
    ❯ ◉ eu
      ○ us
      ○ ap
```

```text
Callouts (40x4, 0-based):
1. r0 c0-c11  host label -- "Region", supplied by the host.
2. r0 c12-c13 value -- "eu"; `info`; content, wraps.
3. r0 c15     open marker -- `▾` in `secondary`.
4. r1-r3 c4-c39 option rows -- indented four cells below the host row, with the menu's marks;
              content, wraps.
5. r1 c4      cursor -- `❯` in `focus` on the cursor row, drawn while focused.
6. r1-r3 c6   markers -- `◉` in `accent` on the chosen option, `○` in `secondary` otherwise.
7. r1 c8-9    label "eu" -- the cursor label, `focus` bold.
```

The multi-select open list, with its Space toggles and Enter-closes keys, is [MultiPicker's](../widgets/multi-picker.md#open-list).

### Mouse

| Event                | Region                        | Precondition                    | Effect                                                                                | Consumed |
| -------------------- | ----------------------------- | ------------------------------- | ------------------------------------------------------------------------------------- | -------- |
| click                | host row                      | is enabled and closed           | installs this Picker's focus, then opens the list as Enter does                       | yes      |
| click                | host row                      | is enabled and open             | installs focus and closes the list without committing                                 | yes      |
| click                | option row                    | is enabled and open             | installs focus, moves cursor to that row, commits it via binding, and closes the list | yes      |
| click                | outside the host row and list | open                            | closes the list without committing, as focus loss does; the click bubbles             | no       |
| click                | host row                      | not is enabled                  | leaves focus and the list unchanged                                                   | no       |
| wheel-up, wheel-down | list                          | is enabled and open             | moves cursor one option up or down, clamped; consumed                                 | yes      |
| wheel-up, wheel-down | host row                      | closed, or option count is zero | no handler; bubbles                                                                   | no       |
| other mouse          | any                           | always                          | no handler; bubbles                                                                   | no       |

### Keys

#### Closed

| Key                                       | Precondition                      | Effect                                                                                                                 | Consumed |
| ----------------------------------------- | --------------------------------- | ---------------------------------------------------------------------------------------------------------------------- | -------- |
| Enter, Space                              | focused and is enabled and closed | opens the list below the row; the cursor starts on the first chosen option, or on the first option when none is chosen | yes      |
| Up, Down, Left, Right, digits, other keys | focused and is enabled and closed | no handler; bubbles                                                                                                    | no       |
| any key                                   | not focused or disabled           | no handler; bubbles                                                                                                    | no       |

#### Open list

| Key                     | Precondition                                  | Effect                                                                                                                                     | Consumed |
| ----------------------- | --------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------ | -------- |
| Up, Down                | open and is enabled                           | moves cursor to the previous or next option; clamps without wrapping; `selection` unchanged                                                | yes      |
| PgUp, PgDn, Home, End   | open and is enabled                           | move cursor and scroll offset as the Menu keys do                                                                                          | yes      |
| Enter                   | open, not editing, cursor on an option        | commits the cursor option via binding and closes the list; focus stays on the host row                                                     | yes      |
| Space                   | open, not editing, cursor on an option        | commits the cursor option, as Enter does                                                                                                   | yes      |
| Enter, Space            | open, not editing, cursor on the custom row   | starts editing, as in the Menu; the list stays open                                                                                        | yes      |
| Enter                   | open, editing                                 | as the Menu's editing Enter: an accepted draft is committed via binding and closes the list; a rejected or empty draft keeps the list open | yes      |
| 1 to 9                  | open, not editing, option count is at least N | commits the Nth option and closes the list                                                                                                 | yes      |
| 1 to 9                  | open, option count is below N                 | no handler; bubbles                                                                                                                        | no       |
| Esc                     | open, editing                                 | ends editing and clears the draft; the list stays open                                                                                     | yes      |
| Esc                     | open, not editing                             | closes the list without committing                                                                                                         | yes      |
| Left, Right, other keys | open, not editing                             | no handler; consumed so the row's value does not change behind the list                                                                    | yes      |
| Tab, Shift-Tab          | open                                          | no handler; bubbles, and the resulting focus loss closes the list without committing                                                       | no       |

## Widget sizing

Results use the `Medium` fixture label for the inline row, with the title hidden unless a row names one. Picker's height follows its presentation: the inline row and segmented control are one row high, the radio group is as many rows as its wrapped chips need, and the menu is its title row plus the rows its options need (labels and descriptions wrap, so an option may take several rows). A title stacked above a control adds its own rows. Picker measures its natural width and does not opportunistically grow into surplus space.

### Inline cycling row

| Proposal                | Result | Rule                                                                                                                  |
| ----------------------- | ------ | --------------------------------------------------------------------------------------------------------------------- |
| nil x nil               | 10x1   | Natural inline result: six `Medium` label cells, two spaces, and two one-cell chevrons.                               |
| nil x nil, title "Size" | 15x1   | The title (four cells), one gap cell, and the 10x1 row side by side.                                                  |
| 12 x nil, title "Size"  | 10x2   | The row does not fit beside the title, so the title stacks above it; the row keeps its natural width.                 |
| 10x1                    | 10x1   | Tight fit retains the full natural presentation.                                                                      |
| 4x1                     | 4x1    | Below the `5x1` floor, omit the value slot and retain the two directional affordances without drawing partial glyphs. |
| 80x24                   | 10x1   | Extra width and height do not enlarge a label-hugging inline Picker.                                                  |

### Radio group

| Proposal  | Result  | Rule                                                                                                                                                                                                                                       |
| --------- | ------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| nil x nil | one row | Every chip on one row at its natural width; a nil width does not wrap. The group measures width as the cursor slot plus each chip's label width, two pill-cap cells, and one gap cell between chips. Chip width is label + 2 caps + 1 gap. |
| 20x2      | 2 rows  | The four-option set wraps to two rows; wrapped rows indent three cells under the first chip (wrap-20).                                                                                                                                     |
| 14x4      | 4 rows  | Each chip takes its own row when no two fit (wrap-14).                                                                                                                                                                                     |
| 9x4       | 4 rows  | The floor: the cursor gutter (two cells) plus the widest chip, "terra" or "fable" (five label cells and two pill caps). Re-derived under the wrap default (owner decision, 2026-10-18).                                                    |
| 8x4       | 4 rows  | Below the floor the widest chips tail-truncate with `truncation.mark`; chips are chrome, one row each.                                                                                                                                     |

### Menu

Menu fixtures: `Environment` (Production, Staging, and the custom row "Other (type your own)"), `Deploy region` (four options with descriptions), and `Channels` in [MultiPicker](../widgets/multi-picker.md#sizing). A nil width never wraps; a finite width wraps content at word boundaries; a nil height reports every row (owner decision, 2026-10-18).

| Proposal              | Result | Rule                                                                                                                                                                                                                                             |
| --------------------- | ------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| nil x nil             | 25x4   | `Environment`: four prefix cells plus "Other (type your own)" (21 cells); the title row plus every option row; the custom row is one of the rows and adds none.                                                                                  |
| 40x4                  | 40x4   | Title row plus three options, each on one row.                                                                                                                                                                                                   |
| 20x5                  | 20x5   | The custom row's label wraps in the 16 cells after the prefix ("Other (type your" and "own)"), so the menu is one row taller than the option count; continuation rows indent under the label.                                                    |
| 20x4, `.lineLimit(1)` | 20x4   | The app opts out of wrapping: each option keeps one row and "Other (type your own)" tail-truncates to "Other (type you…".                                                                                                                        |
| 14x6                  | 14x6   | The floor: four prefix cells plus the widest label word, "Production" (ten cells); the title "Environment" (eleven cells) is narrower. "Other (type your own)" takes three rows. Re-derived under the wrap default (owner decision, 2026-10-18). |
| 13x7                  | 13x7   | Below the floor "Production" breaks between grapheme clusters ("Productio" and "n") and the menu grows by one row; nothing clips.                                                                                                                |
| 40x3                  | 40x3   | A fixed height shows the title row and two viewport rows; the option rows scroll in rows, an indicator column is reserved, and a partly visible option draws its visible rows (menu scrolling in rows).                                          |
| 40x5, aligned         | 40x5   | Descriptions fixture, short descriptions: every description fits whole in the 26 cells after the column at cell 14, so the aligned layout is chosen and each option is one row.                                                                  |
| 40x10, own rows       | 40x10  | Descriptions fixture, long ap-south description: it does not fit whole, so every description moves to its own row under its label; ap-south's wraps to two rows in the 36 cells after the indent.                                                |
| 20x15, own rows       | 20x15  | In the 16 cells after the indent the descriptions take 2, 2, 4, and 2 rows; the title and four label rows make 15. Descriptions wrap and never tail-truncate.                                                                                    |

### Segmented control

| Proposal  | Result | Rule                                                                                                                                                                                                                                                                    |
| --------- | ------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| nil x nil | 1 row  | Natural width: each segment is one padding cell, its icon, one cell between icon and label, its label, and one padding cell. A Nerd Font icon counts two cells, the glyph and its gap, so it needs no extra gap cell ([Nerd Font cells](../tokens.md#nerd-font-cells)). |
| 24x1      | 1 row  | The longest label tail-truncates first, down to two characters plus `truncation.mark` (narrow-24).                                                                                                                                                                      |
| 20x1      | 1 row  | Below the label floor every segment is icon-only (narrow-20).                                                                                                                                                                                                           |

### Collapsed host row

| Proposal                     | Result                   | Rule                                                                                                                                                                                                                                                        |
| ---------------------------- | ------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| nil x nil, closed            | 1 row                    | The host row: the title as the host's label, the collapsed value, and `▾`. The host supplies the label column; the Picker takes the value column and the width after it. A nil width does not wrap.                                                         |
| open                         | value rows + option rows | The host row plus the rows the options need, drawn below the host row and indented four cells; option rows wrap in the width after the indent and scroll like the menu.                                                                                     |
| 24 x nil, closed, long value | 2 rows                   | The value is content (owner decision, 2026-10-18): "Europe West (Ireland)" wraps in the 12-cell value column to "Europe West" and "(Ireland) ▾"; `▾` follows the last word and moves to the next row like a word when it has no room. The row never widens. |
| 24x1, closed, long value     | 1 row                    | A host that fixes one row gets a marked cut: the value tail-truncates so that `▾` still fits after it, "Europe We… ▾".                                                                                                                                      |

## Environment

Picker consumes `isEnabled` and applies one resolved Style to its implemented inline row: `primary` when enabled and unfocused, `focus` when focused, and `disabled` when disabled. `truncation.mark` defines grapheme-safe value-slot overflow; its chevron and placeholder substitutions are specified in [Degradation](#widget-degradation).

`lineLimit` and `truncationMode` flow through the environment to the title, menu option labels, descriptions, and the collapsed host-row value (content). The standalone inline row's value slot, chips, segments, and markers are chrome and pin their own single-row values, so an inherited `lineLimit` never reaches them (owner decision, 2026-10-18). `labelsHidden` (environment, set by `.labelsHidden()`) hides the drawn title in every presentation.

The radio group, segmented control, and menu use the same enabled and focused rules. Their sub-element roles are:

- `primary` -- labels and unchosen option text.
- `secondary` -- the title drawn before the inline row, radio group, and segmented control, as LabeledContent draws its label.
- `focus` -- the focused group's cursor glyph and label, and the active chip underline.
- `accent` -- the active segment and active chip background; the chosen marker `◉` in the menu, the same selection-mark colour as Toggle and Form.
- `secondary` -- inactive chips and segments, the unchosen marker `○`, and each option description (owner decision, 2026-10-11). Unselected segment labels draw `primary` instead while the picker is focused (owner decision, 2026-10-19).
- `disabled` -- every visible cell of a disabled Picker.
- `contrast` -- the label on an active chip or segment.
- `info` -- the typed custom text in the menu.
- `surface` -- the inactive segment band.

Roles: `secondary` (was `muted`), `info`, `contrast` (`on(R)` inside `solid(R)`), and `surface` are defined in [tokens.md](../tokens.md#roles); `primary`, `accent`, `focus`, and `disabled` are too.

> Deferred: endpoint-specific affordance styling, custom `PickerStyle`, and custom-style environment inputs wait on the Slice 7 style contract (see [API direction](#api-direction)). Focus follows [tokens.md](../tokens.md#focus).

## Primitive dependencies

- [`Text`](../primitives/text.md) -- ready; renders selected labels and the absent-value placeholder, measures display cells, and provides grapheme-safe tail truncation.
- [`Label`](../primitives/label.md) -- supplies the icon-and-title pair for segments and menu rows, and the `.iconOnly` [label style](../primitives/label.md#label-styles).
- [`Button`](button.md) -- the active chip uses the filled emphasis and the capped ends of the button's [shapes](button.md#shape).
- [`List`](list.md) -- supplies the row chrome for the menu's option list.
- [`Style modifiers`](../primitives/style-modifiers.md) -- ready; resolve and apply the inherited complete semantic Styles without giving Picker its own mutable visual state.
- [Focus manager and responder context](../../spec/phase-4/slice-04-focus-and-key-routing.md) -- supplies app-installed `FocusID` routing and focusable-list participation.
- [Mouse hit testing](../../spec/phase-4/slice-05-mouse-and-hit-testing.md) -- supplies chip, segment, and value-slot hit testing and click-to-focus ordering.
- [`ScrollView`](scroll.md) -- supplies the row-based scrolling contract the menu's option list follows (cross-axis proposal, partial items, paging, reveal).
- [`ViewThatFits`](../primitives/view-that-fits.md) -- chooses the title layout and the menu's description layout (key G10).
- [wrapped Flex](../primitives/flex.md) -- wraps the radio group's chips onto more rows (key G6).

Picker composes no [LabeledContent](kv.md). It copies LabeledContent's title look, `secondary` and one gap cell (owner decision, 2026-10-18), while its stacking test is its own `title layout` rule ([state model](#inline-cycling-row)), a `ViewThatFits` choice that LabeledContent's open inline rule does not change.

## Requirements

Schema: [README](../../design.md#requirements-list). Multi-select requirements live in [MultiPicker](../widgets/multi-picker.md#requirements).

Inline cycling row:

- `picker renders its selected option between stable inline chevrons` (anatomy wireframe: inline cycling row).
- `picker retains both chevrons for a single supplied option` (state wireframe: single option).
- `picker displays a secondary placeholder without repairing an absent binding` (state wireframe: absent bound value; state model: selected option index).
- `picker tail-truncates a constrained selected label at a grapheme boundary and keeps one row` (state model: value slot geometry and truncation; sizing table: 5x1 floor).
- `picker standalone inline row pins one row against an inherited lineLimit` (anatomy: value slot, chrome, one row; a host row treats the inline value as content).
- `picker substitutes ASCII chevrons and placeholder when capability requires it` (state wireframe: ASCII degraded; degradation: ASCII-only).
- `picker radio group draws the active chip's caps as rectangle cells under ASCII-only` (degradation: radio group; chip width unchanged).
- `picker menu draws (*) and ( ) markers and > cursor under ASCII-only` (degradation: menu).

Title:

- `picker title and label initializers name the picker and set its accessible name` (API direction).
- `picker draws its title before the inline row in the secondary role` (state: title beside the inline row; sizing: inline nil x nil with title).
- `picker stacks its title above a control that does not fit beside it` (state: title stacked above the segmented control; sizing: inline 12 x nil with title).
- `picker labelsHidden hides the drawn title and keeps it as the accessible name` (state: title; state model: labels hidden).
- `picker menu draws its title as the title row and none under labelsHidden` (state: menu; state model: labels hidden).

Radio group:

- `picker radio group wraps chips onto more rows instead of clipping` (states: wrap-20 and wrap-14).
- `picker radio group keeps every option visible at 14 columns` (state: one chip per row).
- `picker radio group indents wrapped rows three cells under the first chip` (state: wrap-20).
- `picker radio group chips stay one row each and tail-truncate when wider than the row` (state: radio group; sizing: radio 8x4).
- `picker radio group floor is the gutter plus the widest chip` (state: radio group floor; sizing: radio 9x4).
- `picker radio group renders the selected chip as a pill with accent background` (state: wrap-20; styled grid).

Menu:

- `picker menu shows no chosen marker when the binding is absent` (state: no selection).
- `picker menu wraps a long option label and indents continuation rows under the label` (state: wrapped option label; sizing: 20x5).
- `picker menu selection and cursor cover every row of a wrapped option` (state: wrapped option label).
- `picker menu lineLimit one tail-truncates an option label on its row` (sizing: 20x4 lineLimit one).
- `picker menu floor is the prefix plus the widest label word` (state: menu floor; sizing: 14x6).
- `picker menu grapheme-breaks a word wider than the row below the floor` (sizing: 13x7).

Custom option:

- `picker draws no Other row without a customOption closure` (API direction; state model: editing).
- `picker customOption label defaults to Other type your own` (API direction).
- `picker custom value equal to an option marks that option and adds no duplicate` (state model: chosen option).

Segmented control:

- `picker segmented renders icon-only segments under labelStyle iconOnly` (state: icons only at 40 columns).
- `picker segmented tail-truncates the longest label first at two characters and the mark` (state: tail-truncated labels at 24 columns).
- `picker segmented falls back to icon-only below the label floor` (state: icons only at 20 columns).
- `picker segmented segments are one row and pin lineLimit one` (state: segmented control; chrome, one row).
- `picker segmented keeps one padding cell on each side of every segment` (styled grids at 24 and 20 columns).
- `picker segmented keeps a segment with no icon and no room as the truncation mark` (state model: segment widths).
- `picker segmented draws an unknown icon name as its raw text` (degradation: segmented control).
- `picker segmented icon-only segment is four cells with Nerd Font icons, pad + icon(2) + pad` (sizing; [Nerd Font cells](../tokens.md#nerd-font-cells)).
- `picker segmented file and folder icons draw no icon under the Unicode charset and the segment keeps its truncation mark` (icon catalog; [icon catalog](../tokens.md#icon-catalog)).

Menu digits and descriptions:

- `picker menu draws no digit labels on rows` (state: cursor on an unchosen option).
- `picker menu aligns descriptions in a secondary column when every description fits whole` (state: menu with descriptions, aligned column; sizing: 40x5).
- `picker menu puts every description on its own row when any would not fit whole` (state: menu with descriptions, own rows; sizing: 40x10).
- `picker menu wraps a description on its own row and never tail-truncates it` (state: menu with descriptions, own rows; sizing: 20x15).
- `picker menu chooses the description layout per menu` (state model: description layout).
- `picker menu descriptions use the secondary role` (environment: sub-element roles).

Menu collapsed in a host row:

- `picker host row shows the collapsed value with an open marker` (state: host row closed).
- `picker host row closed value wraps under the value column with the open marker after its last word` (state: closed row, wrapped value; sizing: collapsed host row 24 x nil).
- `picker host row closed value under a fixed one-row host ends in the mark and keeps the open marker` (sizing: collapsed host row 24x1).

### Focus

- `picker first enabled cycle from an absent value selects the first supplied option` (key table: Right with selected option index absent).
- `picker advances on focused right and down keys` (key table: Right and Down below option count minus one).
- `picker moves backward on focused left and up keys` (key table: Left and Up above zero).
- `picker bubbles an unavailable endpoint cycle without changing selection` (key table: Right and Down at last option; Left and Up at first option).
- `picker with no options or without focus leaves arrow keys unconsumed` (key table: inline)
- `picker radio group and segmented control write the first option from an absent value` (key table: radio; segmented)
- `picker radio group and segmented control with one option consume left and right and leave the selection unchanged` (key table: radio; segmented)
- `picker inline row draws its focus in the focus role` (state model: is focused; focus presentation)

Radio group:

- `picker radio group Right and Left advance in order and wrap across rows` (key table: radio Right and Left).
- `picker radio group leaves Up and Down unconsumed` (key table: radio Up and Down).
- `picker radio group shows the cursor prefix only while focused` (state model: is focused).

Menu:

- `picker menu lists options in place with a cursor separate from the chosen marker` (state: cursor on an unchosen option).
- `picker menu clamps Up and Down at the list edges without wrapping` (key table: menu Up and Down).
- `picker menu Enter commits the cursor option through the binding` (key table: menu Enter).
- `picker menu paste while editing inserts into the draft with line breaks as spaces` (key table: menu, paste)
- `picker menu home and end are consumed even when the cursor is already there` (key table: menu Home and End)
- `picker menu space commits the cursor option through the binding` (key table: menu Enter and Space)
- `picker menu escape outside editing bubbles unless the custom row is chosen` (key table: menu Esc)
- `picker cursor starts on the chosen or first option and never writes the selection` (state model: cursor index)

Custom option:

- `picker menu Enter on the custom row starts editing` (key table: menu Enter on custom row; state: custom row while typing).
- `picker menu editing keys edit the draft and Enter commits it through customOption` (key table: editing rows).
- `picker menu keeps editing when customOption rejects the draft` (key table: menu Enter, editing).
- `picker menu Escape ends editing and clears the draft while a committed value stays` (key table: menu Escape; state: custom row after commit).
- `picker menu keeps the custom row chosen with its committed value after Enter` (state: custom row after commit).
- `picker menu draft line stays one row and scrolls around the caret` (state: custom row while typing; wrap exception).
- `picker menu empty draft Enter ends editing` (key table: editing rows)

Segmented control:

- `picker segmented active segment draws solid(accent) with no underline in colour tiers and underlines only under NO_COLOR while focused` (anatomy: segmented control; [composite styles](../tokens.md#composite-styles); owner decision, 2026-10-19).
- `picker segmented unselected segment labels brighten from secondary to primary while the picker is focused` (state model: segment widths; owner decision, 2026-10-19).
- `picker segmented Right and Left wrap and are consumed` (key table: segmented Right and Left).

Menu digits and descriptions:

- `picker menu digit key commits the Nth option` (key table: menu digits).
- `picker menu digit beyond the option count bubbles` (key table: menu digits).
- `picker menu digit is typed text while editing the custom row` (key table: editing rows).
- `key legend shows 1-9 choose for a picker menu` (key table: menu digits; KeyLegend)

Menu collapsed in a host row:

- `picker host row Enter and Space open the list below the row` (key table: host row closed).
- `picker host row Up, Down, Left, and Right bubble while closed` (key table: host row closed).
- `picker host row Enter and Space commit the cursor option and close` (key table: host open list).
- `picker host row Escape closes the list without committing` (key table: host open list).
- `picker host row focus loss closes the list without committing` (state model: open flag).
- `picker host row digit key commits the Nth option and closes` (key table: host open list).
- `picker host row draws the title as the host's row label and no title row in the open list` (state: closed row; menu collapsed in a host row).
- `picker open host row clamps up and down, consumes left, right and unlisted keys, and bubbles tab and shift-tab` (key table: host open list)
- `disabled picker host row is absent from focus and cannot open` (Menu collapsed in a host row; state model)

### Pointer

- `picker focuses before a value-slot click advances selection` (mouse table: value slot below option count minus one).
- `picker leaves a last-option value-slot click unconsumed` (mouse table: value slot at last option).
- `disabled picker is unfocusable and leaves input unconsumed` (state wireframe: disabled; mouse table: value slot not is enabled).
- `picker draws no hover and requests no pointer motion in any presentation` (mouse table: no move row)
- `a picker click that selects installs the picker's focus first in every presentation` (mouse table; host mouse)
- `picker inline chevrons are not independently clickable` (mouse table: inline row)
- `picker radio group and segmented control clicks outside chips and radio wheel input bubble` (mouse table: radio; segmented)

Radio group:

- `picker radio group click on a chip sets selection and consumes the click` (mouse table: radio chip `i`).

Menu:

- `picker menu wheel moves the cursor and is consumed at list edges` (mouse table: menu wheel).
- `picker menu click on an option row moves the cursor then commits it` (mouse table: menu option row).
- `picker menu click on the custom row starts or continues editing` (mouse table: menu custom row)
- `picker menu click while editing ends editing and discards the draft before it commits` (mouse table: menu option row)
- `picker menu click on the title row or below the last option bubbles` (mouse table: menu)
- `picker menu wheel with zero options bubbles` (mouse table: menu wheel)

Segmented control:

- `picker segmented click on a segment sets selection and consumes the click` (mouse table: segment `i`).

Menu collapsed in a host row:

- `picker host row click opens a closed list and closes an open one without committing` (host mouse)
- `picker host row click on an option row moves the cursor, commits and closes` (host mouse)
- `picker host row click outside closes the list without committing and bubbles` (host mouse)
- `picker host row wheel clamps in an open list and bubbles on a closed row` (host mouse)

### Scroll

- `picker menu scrolls in rows and shows partial items at both edges` (state: menu scrolling in rows; state model: scroll offset).
- `picker menu reveals the whole cursor item by the fewest rows` (state model: scroll offset).
- `picker menu PgDn moves the offset one page and the cursor the same rows so the cursor keeps its screen row` (key table: menu PgDn; state model: scroll offset).
- `picker menu PgUp moves the offset one page up and the cursor the same rows so the cursor keeps its screen row` (key table: menu PgUp; state model: scroll offset).
- `picker menu PgDn near the end stops the offset at its maximum and moves the cursor the rest of the way to the last option` (key table: menu PgDn; state model: scroll offset).
- `picker menu PgUp near the top stops the offset at 0 and moves the cursor the rest of the way to the first option` (key table: menu PgUp; state model: scroll offset).
- `picker open host list page and home and end keys move the cursor and the offset like the standalone menu` (key table: host open list)
- `picker menu scroll offset clamps to zero through the last content row and after a width re-wrap` (state model: menu scroll offset)
- `picker option taller than the viewport aligns its first row with the top` (state model: menu scroll offset)
- `picker title row stays outside the scrolling region` (Menu scrolling in rows)
- `picker open host list scrolls in rows like the standalone menu` (Host row; Menu scrolling in rows)

## Widget degradation

Picker follows the [degradation ladder](../tokens.md#degradation-ladder). In `NO_COLOR`, [roles](../tokens.md#roles) reduce to their attributes and focused Picker remains bold; in 16-color, `accent` resolves to ANSI 14 on dark schemes and ANSI 6 on light, with no bold in colour tiers ([hue roles](../tokens.md#hue-roles)). At the ASCII-only rung, U+2039 `‹` becomes `<`, U+203A `›` becomes `>`, and the absent-value em dash `—` becomes `-`; every replacement is one display cell and preserves the inline geometry. `truncation.mark` becomes `~` at that same rung.

Per presentation:

- Radio group: at the ASCII-only rung the cursor prefix becomes `>` plus a space. The selected chip's pill caps become `.rectangle` caps, one full accent-filled cell on each side of the chip, as Button's `.rectangle` draws them. Chip width is unchanged under ASCII, so the wrap rule measures the same width at every rung (owner decision, 2026-10-10).
- Segmented control: segment icons are [Label](../primitives/label.md) catalog names, so they resolve through the active charset; every catalog row has an ASCII form, and an unknown name draws its raw text. Unicode: Path and Tree have no icon and keep `truncation.mark`; Diff draws `▤` ([icon catalog](../tokens.md#icon-catalog)). The label floor and icon-only fallback are unchanged at every rung.
- Menu: at the ASCII-only rung the chosen marker `◉` becomes `(*)` and the unchosen marker `○` becomes `( )`, the ASCII forms of Toggle's `.circle`. These markers are three cells instead of one, so the option label is measured within the remaining width. The cursor `❯` becomes `>`, and the beam caret `▏` becomes `|` (owner decision, 2026-10-10).
- Multi-select: the check marks, their ASCII forms, and the multi radio group's degradation live in [MultiPicker](../widgets/multi-picker.md#degradation).
- Option descriptions: a description is plain text at every rung, on its own row or in the aligned column. The ASCII-only rung changes no description glyph, and `NO_COLOR` removes only its `secondary` colour (owner decision, 2026-10-11).
- Collapsed host row: the open marker `▾` becomes `v` (owner decision, 2026-10-11), and a fixed one-row cut ends in `~`.

Below the declared `5x1` floor, Picker reduces feature use rather than drawing partial glyphs: at `4x1` it omits the value slot and retains the two directional affordances; with fewer than two cells it emits no partial Picker chrome and has no input handler. This is layout degradation only: it never manufactures a selection or writes the binding. The title, menu option labels, descriptions, and the collapsed host-row value are content: below their floor they wrap and break between grapheme clusters, and a fixed height cuts only the last visible row with `truncation.mark` (`~` at the ASCII-only rung).

## Widget open questions

- **Deferred beyond 1.0:** an overlay or popover presentation of the menu. Overlay layers are rejected for 1.0 (key H1), and the Spec's [1.0 surface](../../spec/phase-4/prerequisites-and-scheduling.md#the-10-surface) records catalog deferrals. The menu and its collapsed host row draw their option list in place, so an overlay would need a transient open bit, placement, dismissal, and option-hit semantics without changing the `Binding<Selection>` ownership rule.
- **Deferred:** per-option disabled state. 1.0 treats every supplied option as selectable; disabled-option visibility, traversal, and placeholder policy are deferred to [Slice 7](../../spec/phase-4/slice-07-catalog-integration.md).
- **Resolved:** `contrast` is `on(R)`, the label colour inside `solid(R)` ([composite styles](../tokens.md#composite-styles)), not a free-standing role. The active segment and chip are `solid(accent)` (owner decision, 2026-10-19).
- **Resolved:** an absent bound value displays `—` and does not write the binding. The first enabled cycle with a nonempty option set writes the first option, in every presentation, the segmented control's Left and Right included.

Reviewed against the [Phase 4 theses](../../spec/phase-4.md): a Picker is a value whose title, options, and row closure are configuration; the choice is the app's `Binding<Selection>`, written only on a commit; its retained state is the cursor, editing, draft, scroll, and open NodeState of its own node, each with a reset rule, while its layouts are derived; and its pointer needs reach the session as `TerminalRequirements`, never as mode changes.

## Out of scope

- Fuzzy filtering of menu options is outside Picker 1.0 (owner decision, 2026-10-11; keys C7, M2). It is recorded as a feature idea in [docs/design/inbox.md](../inbox.md).

## Inspiration

A Picker should make the current app-owned choice legible in one terminal row and make the next choice predictable, not hide selection policy in private widget state.
