---
kind: view
status: implemented
wire: item
swift: Item
page: Lists
group: lists
milestone: 2
cells: drawn
described: true
props:
- actions
- detail
- disabled
- hint
- icon
- label
- value
---

# Item

One row of a [`List`](list.md): an icon, a label, a detail, a value, and the keys of its action.

TSP reference: `elements/lists.md#item`.

## Anatomy

The row is the one [List](list.md#anatomy) draws: the gutter, a blank cell, the icon and one blank cell when the icon has a glyph, the label, two cells and the detail, then the value and the hint at the right edge, one cell in from it. `label`, `detail` and `value` are spans and keep their styles. The detail and the value are `secondary`. `hint` draws the keys as [KeyCaps](kbd.md) keycaps, two cells after the value; a key shown as a hint is the program's, which binds it, and the item only shows it. The catalogue's `⌘` samples assume a terminal that reports it, under the kitty keyboard protocol. `tone` colours the icon; when the icon has no glyph in the charset, or there is no icon, it colours the label, as [StatusItem](seg.md) does. `disabled` draws the whole row in `disabled` and takes no pointer event.

An item does not take focus. In a list, the list's keys and clicks select it; outside a list it is a row that sends `select` when clicked. The action of `Item.onSelect` takes no argument, because the program knows which row it wrote.

## States

### tones

A list with a row in each tone and a row of styled spans, then three items outside a list: an `accent` action with a hint, a disabled one, and one with a value. Drawn in Unicode; the views are one row apart.

```wireframe 80x16 id=tones-80
  neutral
  accent
  info
  success
  warning
  error
  pending
  muted
  user
  deploy staging  3 hosts                                                    ↓5

  ▶ Deploy  production                                                   ⌘   ⏎

  ⌫ Stop                                                                 ⌘   .

  Roll back                                                 v2.2.0   ⌘   ⇧   r
```

```text
Callouts (80x16, 0-based):
1. r0-r8 c2-c8  Row -- one row a tone: the `file` icon has no Unicode glyph, so the tone colours the label, as a [StatusItem](seg.md) with no icon does
2. r9 c2-c78  Row -- spans as given: `staging` strong, the detail `muted`, the value `↓5` in `warning`
3. r11 c2  Icon -- `accent` colours the `run` icon `▶`
4. r13 c2-c78  Disabled row -- all in `disabled`, the keycaps too
5. r11-r15  Row -- an item outside a list: the same row with an empty gutter; it is never selected
```

```text
── chars ──
  neutral
  accent
  info
  success
  warning
  error
  pending
  muted
  user
  deploy staging  3 hosts                                                    ↓5

  ▶ Deploy  production                                                   ⌘   ⏎

  ⌫ Stop                                                                 ⌘   .

  Roll back                                                 v2.2.0   ⌘   ⇧   r
── style ──
..nnnnnnn
..aaaaaa
..ffff
..sssssss
..wwwwwww
..eeeee
..ppppppp
..ddddd
..uuuu
.........bbbbbbb..ddddddd....................................................ww

..a.........dddddddddd..................................................KKK.KKK

..x.xxxx................................................................xxxxxxx

............................................................dddddd..KKK.KKK.KKK
── legend ──
.  default
d  fg=secondary -- detail, value, and the empty line
n  fg=primary -- the neutral tone
a  fg=accent -- the accent tone
f  fg=info -- the info tone
s  fg=success -- the success tone
w  fg=warning -- the warning tone
e  fg=error -- the error tone
p  fg=pending -- the pending tone
u  fg=user -- the user tone
b  bold -- a strong span
x  fg=disabled -- a disabled row
K  fg=primary bg=surface -- a hint keycap
```

At 40 columns the details still fit, so every row keeps every part.

```wireframe 40x16 id=tones-40
  neutral
  accent
  info
  success
  warning
  error
  pending
  muted
  user
  deploy staging  3 hosts            ↓5

  ▶ Deploy  production           ⌘   ⏎

  ⌫ Stop                         ⌘   .

  Roll back         v2.2.0   ⌘   ⇧   r
```

```text
Callouts (40x16, 0-based):
1. r0-r8 c2-c8  Row -- one row a tone: the `file` icon has no Unicode glyph, so the tone colours the label, as a [StatusItem](seg.md) with no icon does
2. r9 c2-c38  Row -- spans as given: `staging` strong, the detail `muted`, the value `↓5` in `warning`
3. r11 c2  Icon -- `accent` colours the `run` icon `▶`
4. r13 c2-c38  Disabled row -- all in `disabled`, the keycaps too
5. r11-r15  Row -- an item outside a list: the same row with an empty gutter; it is never selected
```

```text
── chars ──
  neutral
  accent
  info
  success
  warning
  error
  pending
  muted
  user
  deploy staging  3 hosts            ↓5

  ▶ Deploy  production           ⌘   ⏎

  ⌫ Stop                         ⌘   .

  Roll back         v2.2.0   ⌘   ⇧   r
── style ──
..nnnnnnn
..aaaaaa
..ffff
..sssssss
..wwwwwww
..eeeee
..ppppppp
..ddddd
..uuuu
.........bbbbbbb..ddddddd............ww

..a.........dddddddddd..........KKK.KKK

..x.xxxx........................xxxxxxx

....................dddddd..KKK.KKK.KKK
── legend ──
.  default
d  fg=secondary -- detail, value, and the empty line
n  fg=primary -- the neutral tone
a  fg=accent -- the accent tone
f  fg=info -- the info tone
s  fg=success -- the success tone
w  fg=warning -- the warning tone
e  fg=error -- the error tone
p  fg=pending -- the pending tone
u  fg=user -- the user tone
b  bold -- a strong span
x  fg=disabled -- a disabled row
K  fg=primary bg=surface -- a hint keycap
```

#### 40 columns, ASCII

Icons and keycaps take their ASCII forms; the program's text is drawn as given.

```wireframe 40x16 id=tones-ascii-40
  [F] neutral
  [F] accent
  [F] info
  [F] success
  [F] warning
  [F] error
  [F] pending
  [F] muted
  [F] user
  deploy staging  3 hosts            ↓5

  > Deploy  production     cmd   enter

  Stop                         cmd   .

  Roll back   v2.2.0   cmd   shift   r
```

```text
Callouts (40x16, 0-based):
1. r0-r8 c2-c4  Icon -- `file` is `[F]` in ASCII, so the tone colours the icon and the label stays `primary`
2. r11 c2-c2  Icon -- `run` is `>`
3. r11 c26-c38  Hint -- keycaps spell their keys, `cmd` and `enter`
4. r13 c2-c5  Disabled row -- `trash` has no ASCII form and takes no cell
5. r15 c22-c38  Hint -- `shift` spelled out; the letter key lower case
6. r9 c37-c38  Program text -- the value `↓5` is the program's text, drawn as given
```

```text
── chars ──
  [F] neutral
  [F] accent
  [F] info
  [F] success
  [F] warning
  [F] error
  [F] pending
  [F] muted
  [F] user
  deploy staging  3 hosts            ↓5

  > Deploy  production     cmd   enter

  Stop                         cmd   .

  Roll back   v2.2.0   cmd   shift   r
── style ──
..nnn
..aaa
..fff
..sss
..www
..eee
..ppp
..ddd
..uuu
.........bbbbbbb..ddddddd............ww

..a.........dddddddddd....KKKKK.KKKKKKK

..xxxx........................xxxxx.xxx

..............dddddd..KKKKK.KKKKKKK.KKK
── legend ──
.  default
d  fg=secondary -- detail, value, and the empty line
n  fg=primary -- the neutral tone
a  fg=accent -- the accent tone
f  fg=info -- the info tone
s  fg=success -- the success tone
w  fg=warning -- the warning tone
e  fg=error -- the error tone
p  fg=pending -- the pending tone
u  fg=user -- the user tone
b  bold -- a strong span
x  fg=disabled -- a disabled row
K  fg=primary bg=surface -- a hint keycap
```

## Key table

An item handles no keys and is no focus stop. Its hint shows a key; the program binds it. In a list the [list's keys](list.md#key-table) move the selection over it.

## Mouse table

| Event        | Region       | Precondition            | Effect                                                                                                                                         | Consumed |
| ------------ | ------------ | ----------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| click        | Row          | enabled, in a list      | the list sends `select` with the item's id; under [`.firstPress`](../guide.md#activating-a-row), its release on the item then sends `activate` | yes      |
| double-click | Row          | enabled, in a list      | the list sends `select`, then `activate`; under `.firstPress` the list activates on the first click alone                                      | yes      |
| click        | Row          | enabled, outside a list | sends `select`                                                                                                                                 | yes      |
| click        | Disabled row | always                  | none                                                                                                                                           | no       |
| move         | Row          | enabled                 | the `hover` fill under the pointer; sends nothing                                                                                              | no       |

## Colour

| Part          | Role                                                      |
| ------------- | --------------------------------------------------------- |
| label         | `primary`; with a tone and no icon glyph, the tone's role |
| icon          | the tone's role; untoned, the icon's default role         |
| detail, value | `secondary`, unless their spans say otherwise             |
| hint          | KeyCaps keycaps: `primary` on `surface`                   |
| disabled      | `disabled` for every part                                 |

The tones map to roles as the [tone marks](../tokens.md#tone-marks) say: `neutral` to `primary`, `muted` to `secondary`, `user` to `user`. An item draws no tone mark: its icon is its own.

## Degradation

- `NO_COLOR`: tones lose their hue; `accent` turns bold and `muted` dim, as the tone marks say, and the label's words carry the rest. Disabled rows are dim.
- ASCII: icons take their ASCII forms (`>` for `run`; `trash` has none), keycaps spell their keys (`cmd`, `shift`); a letter key draws lower case, by the [key rule](../tokens.md#keys); truncation ends in `~`.

## Open questions

- **Tone on a row with no icon glyph.** The tone colours the label, after StatusItem. The alternative colours nothing, as the reference does when an icon name is unknown, which leaves the tone invisible under the Unicode charset for `file` and `folder` rows.
- **Item outside a list.** Drawn with the list's empty gutter, so it lines up with a list above it. The alternative starts the icon at column 0.
