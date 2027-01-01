---
kind: view
status: implemented
wire: list
swift: List
page: Lists
group: lists
milestone: 2
cells: drawn
described: true
props:
- empty
- filter
- max
- selected
- virtual
---

# List

A column of [`Item`](item.md) rows with one selected; it marks a filter's matches, says why it is empty, and scrolls itself when its rows do not fit.

TSP reference: `elements/lists.md#list`.

## Anatomy

A list is a focus stop while its keys do something: it has a row to select, a selected row to activate, or rows that do not all show. When the room or the rows change so that none of these holds, focus moves on. A list whose choices the program reads keeps focus while it has no rows, so a reload does not move it. A row takes a single line, holding the gutter, a blank cell, the icon and one blank cell when the row has an icon, the label, two cells, the detail, then the value and the hint at the right edge, one cell in from it. The selected row draws `▌` in the gutter and the [selection](../tokens.md#selection) fill from the next cell to the row's end. List is one focus stop: rows are not individually focusable, and Tab moves past the whole list. A list that does not show all its rows draws a [ScrollIndicator](../primitives/scroll-indicator.md) in its last column, one blank cell after the rows.

The selection is a value of any `Hashable` type. A row's value is its `id(_:)`, or else its `ForEach` key; the key of a `ForEach` that holds another one names no row. A row with no value of the selection's type, such as a heading, is shown and passed over, and so is one that a view around it disables or makes inert. A modifier on a `ForEach`, a `VStack` or an `AnyView` goes on each row in it. Rows are meant to have values of their own; the keys go past rows that share the selected one. The program owns the selection: choosing a row, by key or pointer, writes the binding and sends `select`, and the bar moves once the selection has changed. A selection that is not among the rows draws no bar. A list over a constant binding, or without a selection or an `onSelect`, chooses nothing.

So that a focused list shows where it stands, a list whose choices the program reads that gains focus with no row chosen sends `select` for its first enabled row, as the first ↓ does; it does so however focus comes, by Tab or Shift-Tab, from launch, from the program, or back from a confirm or a menu that closes. A press on a row gives focus and sends `select` for that row alone. A list with no enabled row, or with a chosen row, sends nothing as focus comes, and focus leaving sends nothing. A program that does not answer the `select` keeps the list with no bar, and hears it again each time focus arrives. The list shows where focus is by choosing a row, not by a mark of focus that chooses nothing, since a second mark would compete with the program's selection.

When the chosen row leaves the rows, whether it was deleted, filtered out or moved to another list, the list sends `select` once for the row that was after it, or the one before it when that is gone too, or else the enabled row nearest its place. It finds them by value, whether or not it has focus. A list with no rows left sends nothing and keeps the selection, and so does one whose selection it has never shown.

The row under the pointer is read from the pointer at render and never stored. The list marks the matches of `filter` in each label and hides nothing: the program passes the rows already filtered. With no items it draws its `empty` spans, and with no `empty` it draws nothing.

A list scrolls itself when it has more rows than it is given, or than `max` lets it show. In a scroll view or a pane of a split view, which offer any height, it is as tall as its rows and they scroll it. A list of more than 64 rows builds only those in sight, and a row's own state starts over when it comes back. A key that moves the selection, and a selection the program moves, scroll the rows the least distance that shows the selected row, together with the headings between it and the row before it; when the height shrinks or the rows change, the rows scroll the same way, so a resize never hides the selected row. The wheel scrolls three rows a notch and leaves the selection where it is, so the selected row can scroll out of view and nothing marks where it went; while the wheel has left it out of view, a resize or a change of rows keeps the rows where they are and does not bring it back, and the next key that moves the selection does, as does a key that has nowhere to move it. A list whose rows fit takes no wheel.

`filter`, `virtual`, `max` as a fraction, and `rowHover(_:)` are not public: they are behind `@_spi(Kinds)`.

When a row is too narrow, the detail truncates first and goes once fewer than four cells are left for it; the label truncates last, with `…`.

## States

The catalogue's states, drawn at 80 and at 40 columns in a 24-row frame with the list focused, as it is after a key moves its selection, except `virtual-step-1-unfocused`, the `virtual-step-1` frame with the list inert, so nothing has focus. Icons draw their Unicode glyphs from the [icon catalog](../tokens.md#icon-catalog): `branch` is `⎇` and `history` is `↺`, while `file` and `folder` have none and leave their cell empty.

### default

Five files filtered by `log`, capped at four rows, with `blog-feed` selected; a warning row, a disabled row, a row with a hint; under it a second list with no items and an `empty` line.

```wireframe 80x6 id=default-80
    session-log  logs/session.log                                         2.1k █
▌ ⎇ blog-feed  origin/blog-feed                                             ↑2 █
    catalog  no remote                                                         █
  ↺ release-log  tags/v2.3.1                                            ⌘   ⏎  │

  No results for “zzz”
```

```text
Callouts (80x6, 0-based):
1. r1 c0-c78  Row -- selected (`f2`) in the focused list: `▌` in the gutter in `accent`, the row on `selection.fill` from the next cell to the indicator
2. r0 c12-c14  Filter match -- `log`, the first run of the query in the label, in `accent` bold; every label but `deploy-notes` holds the run
3. r1 c2  Tone -- `warning` colours the `branch` icon `⎇`; the label keeps `primary`
4. r2 c4-c10  Disabled row -- `catalog`, all in `disabled`; the `folder` icon has no Unicode glyph, so its cell and the blank after it stay empty and the label lines up with the others
5. r3 c71-c77  Hint -- the keys `cmd enter` as [KeyCaps](kbd.md) keycaps at the row's end; they show a key the program binds
6. r0-r3 c79  Scroll indicator -- `max = {lines = 4}` caps the list at four rows of five; a 3-row `█` thumb from r0 on a `│` track
7. r5 c2-c21  Empty line -- a second list with no items draws its `empty` spans, `muted`, at the label column of a row
```

```text
── chars ──
    session-log  logs/session.log                                         2.1k █
▌ ⎇ blog-feed  origin/blog-feed                                             ↑2 █
    catalog  no remote                                                         █
  ↺ release-log  tags/v2.3.1                                            ⌘   ⏎  │

  No results for “zzz”
── style ──
............mmm..dddddddddddddddd.........................................dddd.T
BSWSSMMMSSSSSSSDDDDDDDDDDDDDDDDSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSDDST
....xxxxxxx..xxxxxxxxx.........................................................T
..i.........mmm..ddddddddddd...........................................KKK.KKK.L

..dddddddddddddddddddd
── legend ──
.  default
B  fg=accent -- the selection bar, the list focused
S  bg=selection.fill -- the selected row: the fill starts after the bar; its text keeps its own role
D  fg=secondary bg=selection.fill -- detail and value on the selected row
M  fg=accent bg=selection.fill bold -- a filter match on the selected row
W  fg=warning bg=selection.fill -- the warning tone on the selected row
d  fg=secondary -- detail, value, and the empty line
m  fg=accent bold -- a filter match
i  fg=accent -- an untoned icon, in its default role
x  fg=disabled -- a disabled row
K  fg=primary bg=surface -- a hint keycap
T  fg=accent -- the scroll thumb
L  fg=border -- the scroll track
```

At 40 columns the rows keep every part; the first detail is one cell too long and ends in `…`.

```wireframe 40x6 id=default-40
    session-log  logs/session.l…  2.1k █
▌ ⎇ blog-feed  origin/blog-feed     ↑2 █
    catalog  no remote                 █
  ↺ release-log  tags/v2.3.1    ⌘   ⏎  │

  No results for “zzz”
```

```text
Callouts (40x6, 0-based):
1. r1 c0-c38  Row -- selected (`f2`) in the focused list: `▌` in the gutter in `accent`, the row on `selection.fill` from the next cell to the indicator
2. r0 c12-c14  Filter match -- `log`, the first run of the query in the label, in `accent` bold; every label but `deploy-notes` holds the run
3. r1 c2  Tone -- `warning` colours the `branch` icon `⎇`; the label keeps `primary`
4. r2 c4-c10  Disabled row -- `catalog`, all in `disabled`; the `folder` icon has no Unicode glyph, so its cell and the blank after it stay empty and the label lines up with the others
5. r3 c31-c37  Hint -- the keys `cmd enter` as [KeyCaps](kbd.md) keycaps at the row's end; they show a key the program binds
6. r0-r3 c39  Scroll indicator -- `max = {lines = 4}` caps the list at four rows of five; a 3-row `█` thumb from r0 on a `│` track
7. r5 c2-c21  Empty line -- a second list with no items draws its `empty` spans, `muted`, at the label column of a row
```

```text
── chars ──
    session-log  logs/session.l…  2.1k █
▌ ⎇ blog-feed  origin/blog-feed     ↑2 █
    catalog  no remote                 █
  ↺ release-log  tags/v2.3.1    ⌘   ⏎  │

  No results for “zzz”
── style ──
............mmm..ddddddddddddddd..dddd.T
BSWSSMMMSSSSSSSDDDDDDDDDDDDDDDDSSSSSDDST
....xxxxxxx..xxxxxxxxx.................T
..i.........mmm..ddddddddddd...KKK.KKK.L

..dddddddddddddddddddd
── legend ──
.  default
B  fg=accent -- the selection bar, the list focused
S  bg=selection.fill -- the selected row: the fill starts after the bar; its text keeps its own role
D  fg=secondary bg=selection.fill -- detail and value on the selected row
M  fg=accent bg=selection.fill bold -- a filter match on the selected row
W  fg=warning bg=selection.fill -- the warning tone on the selected row
d  fg=secondary -- detail, value, and the empty line
m  fg=accent bold -- a filter match
i  fg=accent -- an untoned icon, in its default role
x  fg=disabled -- a disabled row
K  fg=primary bg=surface -- a hint keycap
T  fg=accent -- the scroll thumb
L  fg=border -- the scroll track
```

#### 40 columns, ASCII

The kind's glyphs take their ASCII forms; the program's text is drawn as given.

```wireframe 40x6 id=default-ascii-40
  [F] session-log  logs/session~  2.1k #
> git: blog-feed  origin/blog-feed  ↑2 #
  [D] catalog  no remote               #
    release-log  tags/~   cmd   enter  |

  No results for “zzz”
```

```text
Callouts (40x6, 0-based):
1. r1 c0-c0  Bar -- `>` in the gutter; the fill is reverse video from the next cell
2. r0 c2-c4  Icon -- `file` is `[F]` in ASCII, three cells, so the label starts four cells later and the wider row cuts the detail, ending in `~`
3. r1 c2-c5  Icon -- `branch` is `git:` in ASCII, four cells, so the label starts three cells later
4. r2 c2-c4  Icon -- `folder` is `[D]` in ASCII, three cells, where Unicode leaves one empty
5. r3 c15-c22  Detail -- `history` has no ASCII form, so its cell stays empty; the wider keycaps cut the detail, ending in `~`
6. r3 c25-c37  Hint -- keycaps spell their keys, `cmd` and `enter`
7. r0-r3 c39-c39  Scroll indicator -- `#` thumb on a `|` track
8. r1-r5  Program text -- the value `↑2` and the empty line's quotes are the program's text, drawn as given
```

```text
── chars ──
  [F] session-log  logs/session~  2.1k #
> git: blog-feed  origin/blog-feed  ↑2 #
  [D] catalog  no remote               #
    release-log  tags/~   cmd   enter  |

  No results for “zzz”
── style ──
..iii.........mmm..ddddddddddddd..dddd.T
BSWWWWSSMMMSSSSSSSDDDDDDDDDDDDDDDDSSDDST
..xxx.xxxxxxx..xxxxxxxxx...............T
............mmm..dddddd..KKKKK.KKKKKKK.L

..dddddddddddddddddddd
── legend ──
.  default
B  fg=accent -- the selection bar, the list focused
S  bg=selection.fill -- the selected row: the fill starts after the bar; its text keeps its own role
D  fg=secondary bg=selection.fill -- detail and value on the selected row
M  fg=accent bg=selection.fill bold -- a filter match on the selected row
W  fg=warning bg=selection.fill -- the warning tone on the selected row
d  fg=secondary -- detail, value, and the empty line
m  fg=accent bold -- a filter match
x  fg=disabled -- a disabled row
i  fg=accent -- an icon with no tone of its own
K  fg=primary bg=surface -- a hint keycap
T  fg=accent -- the scroll thumb
L  fg=border -- the scroll track
```

### default-step-1

After ↓ twice: the selection skips the disabled `catalog` and lands on `deploy-notes`, which was below the cap, so the list scrolls one row. The empty list is gone from this frame.

```wireframe 80x4 id=default-step-1-80
  ⎇ blog-feed  origin/blog-feed                                             ↑2 │
    catalog  no remote                                                         █
  ↺ release-log  tags/v2.3.1                                            ⌘   ⏎  █
▌   deploy-notes  docs/deploy.md                                               █
```

```text
Callouts (80x4, 0-based):
1. r3 c0-c78  Row -- selected (`f5`) in the focused list: `▌` in the gutter in `accent`, the row on `selection.fill` from the next cell to the indicator
2. r0 c0  Row -- scrolled one row: the list scrolls itself to show the selection, the least distance
3. r0-r3 c79  Scroll indicator -- `max = {lines = 4}` caps the list at four rows of five; a 3-row `█` thumb from r1 on a `│` track
```

```text
── chars ──
  ⎇ blog-feed  origin/blog-feed                                             ↑2 │
    catalog  no remote                                                         █
  ↺ release-log  tags/v2.3.1                                            ⌘   ⏎  █
▌   deploy-notes  docs/deploy.md                                               █
── style ──
..w..mmm.......dddddddddddddddd.............................................dd.L
....xxxxxxx..xxxxxxxxx.........................................................T
..i.........mmm..ddddddddddd...........................................KKK.KKK.T
BSSSSSSSSSSSSSSSSSDDDDDDDDDDDDDDSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSST
── legend ──
.  default
B  fg=accent -- the selection bar, the list focused
S  bg=selection.fill -- the selected row: the fill starts after the bar; its text keeps its own role
D  fg=secondary bg=selection.fill -- detail and value on the selected row
d  fg=secondary -- detail, value, and the empty line
m  fg=accent bold -- a filter match
i  fg=accent -- an untoned icon, in its default role
w  fg=warning -- the warning tone
x  fg=disabled -- a disabled row
K  fg=primary bg=surface -- a hint keycap
T  fg=accent -- the scroll thumb
L  fg=border -- the scroll track
```

```wireframe 40x4 id=default-step-1-40
  ⎇ blog-feed  origin/blog-feed     ↑2 │
    catalog  no remote                 █
  ↺ release-log  tags/v2.3.1    ⌘   ⏎  █
▌   deploy-notes  docs/deploy.md       █
```

```text
Callouts (40x4, 0-based):
1. r3 c0-c38  Row -- selected (`f5`) in the focused list: `▌` in the gutter in `accent`, the row on `selection.fill` from the next cell to the indicator
2. r0 c0  Row -- scrolled one row: the list scrolls itself to show the selection, the least distance
3. r0-r3 c39  Scroll indicator -- `max = {lines = 4}` caps the list at four rows of five; a 3-row `█` thumb from r1 on a `│` track
```

```text
── chars ──
  ⎇ blog-feed  origin/blog-feed     ↑2 │
    catalog  no remote                 █
  ↺ release-log  tags/v2.3.1    ⌘   ⏎  █
▌   deploy-notes  docs/deploy.md       █
── style ──
..w..mmm.......dddddddddddddddd.....dd.L
....xxxxxxx..xxxxxxxxx.................T
..i.........mmm..ddddddddddd...KKK.KKK.T
BSSSSSSSSSSSSSSSSSDDDDDDDDDDDDDDSSSSSSST
── legend ──
.  default
B  fg=accent -- the selection bar, the list focused
S  bg=selection.fill -- the selected row: the fill starts after the bar; its text keeps its own role
D  fg=secondary bg=selection.fill -- detail and value on the selected row
d  fg=secondary -- detail, value, and the empty line
m  fg=accent bold -- a filter match
i  fg=accent -- an untoned icon, in its default role
w  fg=warning -- the warning tone
x  fg=disabled -- a disabled row
K  fg=primary bg=surface -- a hint keycap
T  fg=accent -- the scroll thumb
L  fg=border -- the scroll track
```

### virtual

A build log of eight steps, `virtual`, capped at half the window, filtered by `fail`, with step 3 selected.

```wireframe 80x8 id=virtual-80
  step 1 · checkout
  step 2 · install
▌ step 3 · tests failed
  step 4 · retry tests
  step 5 · lint
  step 6 · package
  step 7 · upload
  step 8 · notify
```

```text
Callouts (80x8, 0-based):
1. r2 c0-c78  Row -- selected (`l3`) in the focused list
2. r2 c17-c20  Filter match -- `fail` in `tests failed`; no other label holds an `f`, so nothing else is marked
3. r0-r7  Rows -- `max = 0.5` caps the list at half the window: twelve rows of a 24-row frame, so all eight show and no indicator draws; a capped list builds and draws only the rows in view, all one row tall, so `virtual` names what a capped list does anyway; a row's own kind state is rebuilt when the row scrolls back into view
```

```text
── chars ──
  step 1 · checkout
  step 2 · install
▌ step 3 · tests failed
  step 4 · retry tests
  step 5 · lint
  step 6 · package
  step 7 · upload
  step 8 · notify
── style ──


BSSSSSSSSSSSSSSSSMMMMSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSS





── legend ──
.  default
B  fg=accent -- the selection bar, the list focused
S  bg=selection.fill -- the selected row: the fill starts after the bar; its text keeps its own role
M  fg=accent bg=selection.fill bold -- a filter match on the selected row
```

```wireframe 40x8 id=virtual-40
  step 1 · checkout
  step 2 · install
▌ step 3 · tests failed
  step 4 · retry tests
  step 5 · lint
  step 6 · package
  step 7 · upload
  step 8 · notify
```

```text
Callouts (40x8, 0-based):
1. r2 c0-c38  Row -- selected (`l3`) in the focused list
2. r2 c17-c20  Filter match -- `fail` in `tests failed`; no other label holds an `f`, so nothing else is marked
3. r0-r7  Rows -- `max = 0.5` caps the list at half the window: twelve rows of a 24-row frame, so all eight show and no indicator draws; a capped list builds and draws only the rows in view, all one row tall, so `virtual` names what a capped list does anyway; a row's own kind state is rebuilt when the row scrolls back into view
```

```text
── chars ──
  step 1 · checkout
  step 2 · install
▌ step 3 · tests failed
  step 4 · retry tests
  step 5 · lint
  step 6 · package
  step 7 · upload
  step 8 · notify
── style ──


BSSSSSSSSSSSSSSSSMMMMSSSSSSSSSSSSSSSSSSS





── legend ──
.  default
B  fg=accent -- the selection bar, the list focused
S  bg=selection.fill -- the selected row: the fill starts after the bar; its text keeps its own role
M  fg=accent bg=selection.fill bold -- a filter match on the selected row
```

### virtual-step-1

After ↓ four times: step 7 is selected. All eight rows are in view, so nothing scrolls.

```wireframe 80x8 id=virtual-step-1-80
  step 1 · checkout
  step 2 · install
  step 3 · tests failed
  step 4 · retry tests
  step 5 · lint
  step 6 · package
▌ step 7 · upload
  step 8 · notify
```

```text
Callouts (80x8, 0-based):
1. r6 c0-c78  Row -- selected (`l7`) in the focused list
2. r2 c17-c20  Filter match -- `fail` in `tests failed`; no other label holds an `f`, so nothing else is marked
3. r0-r7  Rows -- `max = 0.5` caps the list at half the window: twelve rows of a 24-row frame, so all eight show and no indicator draws; a capped list builds and draws only the rows in view, all one row tall, so `virtual` names what a capped list does anyway; a row's own kind state is rebuilt when the row scrolls back into view
```

```text
── chars ──
  step 1 · checkout
  step 2 · install
  step 3 · tests failed
  step 4 · retry tests
  step 5 · lint
  step 6 · package
▌ step 7 · upload
  step 8 · notify
── style ──


.................mmmm



BSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSS

── legend ──
.  default
B  fg=accent -- the selection bar, the list focused
S  bg=selection.fill -- the selected row: the fill starts after the bar; its text keeps its own role
m  fg=accent bold -- a filter match
```

```wireframe 40x8 id=virtual-step-1-40
  step 1 · checkout
  step 2 · install
  step 3 · tests failed
  step 4 · retry tests
  step 5 · lint
  step 6 · package
▌ step 7 · upload
  step 8 · notify
```

```text
Callouts (40x8, 0-based):
1. r6 c0-c38  Row -- selected (`l7`) in the focused list
2. r2 c17-c20  Filter match -- `fail` in `tests failed`; no other label holds an `f`, so nothing else is marked
3. r0-r7  Rows -- `max = 0.5` caps the list at half the window: twelve rows of a 24-row frame, so all eight show and no indicator draws; a capped list builds and draws only the rows in view, all one row tall, so `virtual` names what a capped list does anyway; a row's own kind state is rebuilt when the row scrolls back into view
```

```text
── chars ──
  step 1 · checkout
  step 2 · install
  step 3 · tests failed
  step 4 · retry tests
  step 5 · lint
  step 6 · package
▌ step 7 · upload
  step 8 · notify
── style ──


.................mmmm



BSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSS

── legend ──
.  default
B  fg=accent -- the selection bar, the list focused
S  bg=selection.fill -- the selected row: the fill starts after the bar; its text keeps its own role
m  fg=accent bold -- a filter match
```

#### Unfocused

The same frame on a list that does not have focus: the bar and the fill keep their place and turn quiet.

```wireframe 80x8 id=virtual-step-1-unfocused-80
  step 1 · checkout
  step 2 · install
  step 3 · tests failed
  step 4 · retry tests
  step 5 · lint
  step 6 · package
▌ step 7 · upload
  step 8 · notify
```

```text
Callouts (80x8, 0-based):
1. r6 c0-c79  Row -- selected (`l7`) while the list does not have focus: `▌` in `secondary`, the row on `selection.inactive`
```

```text
── chars ──
  step 1 · checkout
  step 2 · install
  step 3 · tests failed
  step 4 · retry tests
  step 5 · lint
  step 6 · package
▌ step 7 · upload
  step 8 · notify
── style ──


.................mmmm



bIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIII

── legend ──
.  default
b  fg=secondary -- the selection bar, the list unfocused
I  bg=selection.inactive -- the selected row of an unfocused list
m  fg=accent bold -- a filter match
```

```wireframe 40x8 id=virtual-step-1-unfocused-40
  step 1 · checkout
  step 2 · install
  step 3 · tests failed
  step 4 · retry tests
  step 5 · lint
  step 6 · package
▌ step 7 · upload
  step 8 · notify
```

```text
Callouts (40x8, 0-based):
1. r6 c0-c39  Row -- selected (`l7`) while the list does not have focus: `▌` in `secondary`, the row on `selection.inactive`
```

```text
── chars ──
  step 1 · checkout
  step 2 · install
  step 3 · tests failed
  step 4 · retry tests
  step 5 · lint
  step 6 · package
▌ step 7 · upload
  step 8 · notify
── style ──


.................mmmm



bIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIII

── legend ──
.  default
b  fg=secondary -- the selection bar, the list unfocused
I  bg=selection.inactive -- the selected row of an unfocused list
m  fg=accent bold -- a filter match
```

## Key table

Only a focused list hears its keys. One view has focus whenever any view on screen takes it, so a list that is the first view to take focus, or that `prefersDefaultFocus()` marks, has focus from launch ([focus and key routing](../../spec/phase-4/slice-04-focus-and-key-routing.md)). The list declares a key only for what it does: the keys that move the selection need a program that reads it, through a binding that is not constant or an `onSelect` handler, and Enter needs an `onActivate` handler. A list whose selection nobody reads scrolls by the same keys while its rows do not fit, and declares none when they do, so they go on to the program and the key legend does not list them. The key legend lists ↑ and ↓ as `move`; `j`, `k`, Home, End, `g` and `G` are not listed, since `move` stands for them; the page keys are listed as `page` while the list scrolls. The letters are the list's keys like the arrows: while the list has focus and takes them, a program's key of the same letter does not run and a button's key of the same letter loses to the list. While another view has focus the letter goes on to the program, and an `inert()` list leaves it to the program too. A move skips disabled rows and sends `select` with the row's value; the bar follows once the selection has changed, and the list scrolls the least distance that shows it.

| Key                                             | Precondition                                                                                                             | Effect                                                                                          | Consumed |
| ----------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------ | ----------------------------------------------------------------------------------------------- | -------- |
| ↓, `j`                                          | focused, selection read, an enabled row after the selection                                                              | sends `select` for the next enabled row                                                         | yes      |
| ↑, `k`                                          | focused, selection read, an enabled row before the selection                                                             | sends `select` for the previous enabled row                                                     | yes      |
| ↓, ↑, `j`, `k`, Home, End, `g`, `G`, PgDn, PgUp | focused, selection read, no enabled row further that way, or the selection already on the row asked for, and in view     | none; the key goes on to the views around the list: a scroll view scrolls, the program hears it | no       |
| ↓, ↑, `j`, `k`, Home, End, `g`, `G`, PgDn, PgUp | focused, selection read, no enabled row further that way, or the selection already on the row asked for, and out of view | the rows scroll the least distance that shows the selection                                     | yes      |
| ↓, `j`                                          | focused, selection read, nothing selected                                                                                | sends `select` for the first enabled row                                                        | yes      |
| Home, End, `g`, `G`                             | focused, selection read, an enabled row other than the selection                                                         | sends `select` for the first or the last enabled row                                            | yes      |
| PgDn, PgUp                                      | focused, selection read, the list scrolls itself                                                                         | sends `select` for the enabled row one view further down or up, clamped to the first or last    | yes      |
| ↓, ↑, `j`, `k`, Home, End, `g`, `G`, PgDn, PgUp | focused, selection not read, the list scrolls itself                                                                     | the rows scroll one row, to an end, or one view                                                 | yes      |
| Enter                                           | focused, a row selected, `onActivate` set                                                                                | sends `activate` for the selected row                                                           | yes      |
| Enter                                           | focused, nothing selected or no `onActivate`                                                                             | none                                                                                            | no       |
| Tab, Shift-Tab                                  | focused                                                                                                                  | none; focus moves to the next or the previous stop                                              | no       |
| other keys                                      | focused                                                                                                                  | none; `/`, `r`, `[` and `]` go on to the ancestors and the declared keys                        | no       |

**Acting once.** A press of Enter, or a double press, activates one row: the repeats of the key and the rest of a multiple click do nothing more, whatever row has taken the activated one's place. A held Enter can still act twice: see [Held keys and double clicks](../guide.md#held-keys-and-double-clicks).

## Mouse table

| Event        | Region           | Precondition            | Effect                                                                                                                                                                                                   | Consumed |
| ------------ | ---------------- | ----------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| click        | Row              | the row is enabled      | focuses the list and sends `select` for the row when the selection is read and is another; under [`.firstPress`](../guide.md#activating-a-row), its release on the same row then sends `activate` for it | yes      |
| double-click | Row              | the row is enabled      | sends `select`, then `activate` for the row; under `.firstPress` its second click does nothing; a third click or later does nothing                                                                      | yes      |
| click        | Disabled row     | always                  | none                                                                                                                                                                                                     | no       |
| wheel-down   | Rows             | the list scrolls itself | scrolls the list three rows down, clamped; the selection stays                                                                                                                                           | yes      |
| wheel-up     | Rows             | the list scrolls itself | scrolls the list three rows up, clamped; the selection stays                                                                                                                                             | yes      |
| move         | Row              | the row is enabled      | the `hover` fill under the pointer; sends nothing                                                                                                                                                        | no       |
| click        | Scroll indicator | always                  | none; the indicator only shows the offset                                                                                                                                                                | no       |

Pointing at the selected row does not change its fill. A key or a paste takes the hover away until the pointer next moves, presses, drags or turns its wheel ([Hover](../../spec/phase-4/slice-05-mouse-and-hit-testing.md#hover)). [`rowHover(false)`](../tokens.md#fill-roles) on the list or a view around it turns the look off, and with it the request for the pointer's movements. Where a row's layout is the program's own, the pointer lights the `Item` it is on and leaves the rest of the row as it was, though a press anywhere on the row selects it. A row that begins with a disabled `Item` is disabled, and no `Item` in it lights. Lighting the whole row would cost the bodies of both rows' other children at every crossing, so only the `Item` lights.

## Colour

| Part                      | Role                                                                             |
| ------------------------- | -------------------------------------------------------------------------------- |
| label                     | `primary`                                                                        |
| detail, value, empty line | `secondary`                                                                      |
| icon                      | its tone's role; untoned, the icon's default role                                |
| filter match              | `accent`, bold                                                                   |
| disabled row              | `disabled`                                                                       |
| hint                      | [KeyCaps](kbd.md) keycaps: `primary` on `surface`                                |
| selection bar             | `selection.bar`: `accent` while the list is focused, `secondary` while it is not |
| selected row              | `selection.fill` while the list is focused, `selection.inactive` while it is not |
| scroll thumb, track       | `accent`, `border`                                                               |

## Degradation

- `NO_COLOR`: the bar keeps its `▌`; the fill of a focused list is reverse video from the cell after the bar, and an unfocused list's is dim, so focus shows as reverse against dim. Filter matches stay bold, disabled rows dim, and a tone loses its hue: the icon or the words carry it.
- ASCII: the bar is `>`, the truncation mark `~`, keycaps spell their keys (`cmd`, `enter`), icons take their ASCII forms (`git:` for `branch`; `history` has none and leaves its cell empty), and the indicator takes [ScrollIndicator](../primitives/scroll-indicator.md)'s ASCII glyphs.

## Open questions

- **Filter match.** Drawn in `accent` bold. The alternative is an underline in the row's own colour, which reads the same under `NO_COLOR` and does not compete with a toned label. A match is looked for in the label's words only: the letters an icon draws in ASCII and the blank after an icon never match, and a match may run across an icon.
- **Hint.** Drawn as [KeyCaps](kbd.md) keycaps, as the reference says. The alternative is the menus' bare key glyphs (`⌘⏎` in `secondary`), two cells instead of seven.
- **Empty line.** Drawn at the label column of a row. The alternative centres it in the list's width, as an empty state does.
- **Scroll indicator gap.** One blank cell between the rows and the indicator. The alternative puts the indicator against the value, which gives the row one more cell.
- **Wheel step.** Three rows a notch. The alternative is one row, which is slow in a long list.
- **Activating on the release.** Under `.firstPress` a row activates on the release of the press, on the row pressed, so a drag off the row cancels it (owner to weigh). The alternative activates on the press itself, and a swipe sent as a press, a drag and a release then activates the row under the touch.
