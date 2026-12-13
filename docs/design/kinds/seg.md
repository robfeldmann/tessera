---
kind: view
status: implemented
wire: seg
swift: Seg
page: Chrome
group: chrome
milestone: 1
cells: drawn
described: true
props:
- actions
- icon
- priority
- side
- spans
- text
---

# Seg

One status segment: an icon, its text, and a tone. Inside a [`Status`](status.md) it is one fact in the strip; outside one, it draws as a single segment on its own.

TSP reference: `elements/chrome.md#seg`.

## Anatomy

One row: a blank cell, the icon and one blank cell when there is an icon, the text, and a blank cell. The outer cells stand in for the reference's 6 px side padding, so neighbouring segments sit two cells apart. Children, such as a small [`Meter`](meter.md), sit between the icon and the text with one blank cell after them.

The text is `secondary`, the reference's quiet status text. `tone` colours the icon in the tone's role and lifts the text to `primary`. A segment with a tone and no icon colours its text instead, because the reference's tone would otherwise draw nothing in cells. The roles are the [tone marks](../tokens.md#tone-marks): `neutral` takes `primary`, `muted` takes `secondary`, `pending` takes `pending`, and `user` takes its own role, which draws as `primary` unless an app overrides it.

`spans` win over `text`. With `actions`, the segment is a button: the pointer's hover underlines its text, as a row's hover does ([fill roles](../tokens.md#fill-roles)), and a click sends the action. `side` and `priority` are read by the strip ([fitting](status.md#fitting)); `min` lets the strip truncate the text with `…` down to that width instead of dropping the segment.

Icons are the glyphs of the [icon catalog](../tokens.md#icon-catalog); the drawings use `info` ℹ, `warn` ⚠ and `clock` ◷.

## States

The catalogue has one state, `tones`: a muted segment on its own, then a strip with one segment for each tone, all at priority 0.

### Tones

#### 80 columns

All nine segments fit (78 of 80 cells).

```wireframe 80x3 id=tones-80
 ℹ outside a status
────────────────────────────────────────────────────────────────────────────────
 neutral  accent  ℹ info  success  ⚠ warning  ⚠ error  ◷ pending  muted  user
```

```text
Callouts (80x3, 0-based):
1. r0 c0-c19  Lone segment -- outside a status: one segment with its padding; the `info` icon in the `secondary` role (the `muted` tone's), and the text lifted to `primary`
2. r1 c0-c79  Rule -- the status strip's top rule
3. r2 c0-c8  neutral -- no icon: text in `primary`
4. r2 c9-c16  accent -- no icon, so the tone colours the text
5. r2 c17-c24  info -- `info` icon in `info`, text lifted to `primary`
6. r2 c25-c33  success -- no icon, text in `success`
7. r2 c34-c44  warning -- `warn` icon in `warning`
8. r2 c45-c53  error -- `warn` icon in `error`
9. r2 c54-c64  pending -- `clock` icon in `pending`, text lifted to `primary`
10. r2 c65-c71  muted -- text in `secondary`
11. r2 c72-c77  user -- no icon, so the tone colours the text in the `user` role
```

```text
── chars ──
 ℹ outside a status
────────────────────────────────────────────────────────────────────────────────
 neutral  accent  ℹ info  success  ⚠ warning  ⚠ error  ◷ pending  muted  user
── style ──
.A.BBBBBBBBBBBBBBBB
CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
.BBBBBBB..DDDDDD..E.BBBB..FFFFFFF..G.BBBBBBB..H.BBBBB..I.BBBBBBB..AAAAA..JJJJ
── legend ──
.  default
A  fg=secondary -- untoned segment text and icons, and the lone segment's icon
B  fg=primary -- a toned segment's text, lifted
C  fg=border -- the strip's top rule
D  fg=accent -- the accent tone
E  fg=info -- the info tone
F  fg=success -- the success tone
G  fg=warning -- the warning tone
H  fg=error -- the error tone
I  fg=pending -- the pending icon
J  fg=user -- the user tone
```

#### 40 columns

The segments all have priority 0 and all sit in the left group, so the tie rule drops the innermost first: `user`, `muted`, `pending`, `error`, `warning`. Four survive in 34 cells.

```wireframe 40x3 id=tones-40
 ℹ outside a status
────────────────────────────────────────
 neutral  accent  ℹ info  success
```

```text
Callouts (40x3, 0-based):
1. r0 c0-c19  Lone segment -- outside a status: one segment with its padding; the `info` icon in the `secondary` role (the `muted` tone's), and the text lifted to `primary`
2. r1 c0-c39  Rule -- the status strip's top rule
3. r2 c0-c8  neutral -- no hue: text lifted to `primary`
4. r2 c9-c16  accent -- no icon, so the tone colours the text
5. r2 c17-c24  info -- `info` icon in `info`, text lifted to `primary`
6. r2 c25-c33  success -- no icon, text in `success`
7. dropped -- `user`, priority 0
8. dropped -- `muted`, priority 0
9. dropped -- `pending`, priority 0
10. dropped -- `error`, priority 0
11. dropped -- `warning`, priority 0
```

```text
── chars ──
 ℹ outside a status
────────────────────────────────────────
 neutral  accent  ℹ info  success
── style ──
.A.BBBBBBBBBBBBBBBB
CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
.BBBBBBB..DDDDDD..E.BBBB..FFFFFFF
── legend ──
.  default
A  fg=secondary -- untoned segment text and icons, and the lone segment's icon
B  fg=primary -- a toned segment's text, lifted
C  fg=border -- the strip's top rule
D  fg=accent -- the accent tone
E  fg=info -- the info tone
F  fg=success -- the success tone
```

## Degradation

- `NO_COLOR`: tones lose their hue. A toned segment's text is still lifted to `primary`, which in the monochrome tier draws like the default foreground, against `secondary`'s dim; the icon or the word carries the meaning.
- ASCII: icons take their ASCII forms from the [icon catalog](../tokens.md#icon-catalog) (`(i)` for info, `[!]` for warn, `[*]` for pending).

## Drawing

A segment is an `HStack` of text views with one-cell padding; nothing more is needed. A segment outside a status draws the same row with no rule.

## Open questions

- **A tone with no icon.** The reference colours only the icon and lifts the text, so `Seg("ready").tone(.success)` would look like any lifted word. This page colours the text when there is no icon; the alternative is to follow the reference and let such a tone draw as the lift alone.
- **`neutral`.** The `neutral` tone takes the `primary` role, so a neutral segment is lifted `primary` text and looks like a `user` segment. The alternative is to draw `neutral` in `secondary`, as an untoned segment is drawn, so that only the tones with a hue lift.
