---
kind: view
status: wireframed
wire: badge
swift: Badge
page: Data
group: text-and-marks
milestone: 1
cells: fallback
described: true
props:
- text
---

# Badge

A pill chip.

TSP reference: `elements/data.md#badge`.

## Drawing

A badge is its label between two half blocks, `▐` and `▌`, in the tone's colour, with the label drawn on that colour: the [badge primitive](../primitives/badge.md) with `caps.squared`. It is one row high and as wide as its label plus two cells, and it never wraps. Tern's badge never shrinks either (`data.md:872`); this page departs from it so that a badge in a row too narrow for it stays inside the row: the label is cut at the end with `…` inside the caps.

| Tone                                            | Fill                  | Label            | Monochrome   |
| ----------------------------------------------- | --------------------- | ---------------- | ------------ |
| none, `neutral`                                 | `primary`             | `contrast`, bold | bold reverse |
| `accent`, `info`, `success`, `warning`, `error` | the role of that name | `contrast`, bold | bold reverse |
| `pending`                                       | `faint(pending)`      | `pending`        | reverse      |
| `muted`                                         | `faint(secondary)`    | `secondary`      | reverse      |
| `user`                                          | `faint(user)`         | `user`           | reverse      |

Under `NO_COLOR` the caps keep their glyphs in the default foreground, and the fill becomes reverse video on the label, bold for solid tones, so every badge is `▐label▌` with its label reversed. The label's word carries the meaning, so a badge whose tone is its only message (an empty or one-letter label) needs words. The tinted tones draw a lighter chip than the solid ones, so `pending`, `muted` and `user` read as quieter than `success` or `error` at a glance.

Under the ASCII charset a badge is `[label]` in the tone's colour, with no fill: the brackets stand in for the caps, as [`tokens.md#caps`](../tokens.md#caps) gives.

Everything here is text with a foreground and background.

## States

### default

At 80 columns:

```wireframe 80x3 id=default-80
▐untoned▌  ▐neutral▌  ▐accent▌  ▐info▌  ▐passed▌  ▐warning▌  ▐failed▌  ▐pending▌

▐muted▌  ▐user▌
```

```text
── chars ──
▐untoned▌  ▐neutral▌  ▐accent▌  ▐info▌  ▐passed▌  ▐warning▌  ▐failed▌  ▐pending▌

▐muted▌  ▐user▌
── style ──
abbbbbbba..abbbbbbba..cddddddc..effffe..ghhhhhhg..ijjjjjjji..kllllllk..mnnnnnnnm

oqqqqqo..uvvvvu
── legend ──
.  default
a  fg=primary -- caps, neutral and untoned
b  fg=contrast bg=primary bold -- label, neutral and untoned
c  fg=accent
d  fg=contrast bg=accent bold
e  fg=info
f  fg=contrast bg=info bold
g  fg=success
h  fg=contrast bg=success bold
i  fg=warning
j  fg=contrast bg=warning bold
k  fg=error
l  fg=contrast bg=error bold
m  fg=faint(pending) -- caps, pending
n  fg=pending bg=faint(pending) -- label, pending
o  fg=faint(secondary) -- caps, muted
q  fg=secondary bg=faint(secondary) -- label, muted
u  fg=faint(user) -- caps, user; the `user` role draws as `primary`
v  fg=user bg=faint(user) -- label, user
```

The same 80 columns in monochrome (`NO_COLOR`):

```text
── chars ──
▐untoned▌  ▐neutral▌  ▐accent▌  ▐info▌  ▐passed▌  ▐warning▌  ▐failed▌  ▐pending▌

▐muted▌  ▐user▌
── style ──
.RRRRRRR....RRRRRRR....RRRRRR....RRRR....RRRRRR....RRRRRRR....RRRRRR....rrrrrrr.

.rrrrr....rrrr.
── legend ──
.  default
R  bold reverse -- label of a solid tone
r  reverse -- label of a tinted tone (`pending`, `muted`, `user`)
```

```text
Callouts (80x3, 0-based):
1. r0-r2    Badges -- a row with `gap: sm` (two cells) that wraps, one blank row between lines; each badge is its label between `caps.squared` half blocks, one row, never wrapped
```

At 40 columns:

```wireframe 40x5 id=default-40
▐untoned▌  ▐neutral▌  ▐accent▌  ▐info▌

▐passed▌  ▐warning▌  ▐failed▌  ▐pending▌

▐muted▌  ▐user▌
```

```text
── chars ──
▐untoned▌  ▐neutral▌  ▐accent▌  ▐info▌

▐passed▌  ▐warning▌  ▐failed▌  ▐pending▌

▐muted▌  ▐user▌
── style ──
abbbbbbba..abbbbbbba..cddddddc..effffe

ghhhhhhg..ijjjjjjji..kllllllk..mnnnnnnnm

oqqqqqo..uvvvvu
── legend ──
.  default
a  fg=primary -- caps, neutral and untoned
b  fg=contrast bg=primary bold -- label, neutral and untoned
c  fg=accent
d  fg=contrast bg=accent bold
e  fg=info
f  fg=contrast bg=info bold
g  fg=success
h  fg=contrast bg=success bold
i  fg=warning
j  fg=contrast bg=warning bold
k  fg=error
l  fg=contrast bg=error bold
m  fg=faint(pending) -- caps, pending
n  fg=pending bg=faint(pending) -- label, pending
o  fg=faint(secondary) -- caps, muted
q  fg=secondary bg=faint(secondary) -- label, muted
u  fg=faint(user) -- caps, user; the `user` role draws as `primary`
v  fg=user bg=faint(user) -- label, user
```

```text
Callouts (40x5, 0-based):
1. r0-r4    Badges -- a row with `gap: sm` (two cells) that wraps, one blank row between lines; each badge is its label between `caps.squared` half blocks, one row, never wrapped
```

### preview-badges-and-elapsed

At 80 columns:

```wireframe 80x1 id=preview-badges-and-elapsed-80
▐passed▌  ▐untoned▌
```

```text
── chars ──
▐passed▌  ▐untoned▌
── style ──
ghhhhhhg..abbbbbbba
── legend ──
.  default
a  fg=primary -- caps, neutral and untoned
b  fg=contrast bg=primary bold -- label, neutral and untoned
g  fg=success
h  fg=contrast bg=success bold
```

```text
Callouts (80x1, 0-based):
1. r0       Badges -- `passed` in `success` and the untoned chip in `primary`, two cells apart
```

At 40 columns:

```wireframe 40x1 id=preview-badges-and-elapsed-40
▐passed▌  ▐untoned▌
```

```text
── chars ──
▐passed▌  ▐untoned▌
── style ──
ghhhhhhg..abbbbbbba
── legend ──
.  default
a  fg=primary -- caps, neutral and untoned
b  fg=contrast bg=primary bold -- label, neutral and untoned
g  fg=success
h  fg=contrast bg=success bold
```

```text
Callouts (40x1, 0-based):
1. r0       Badges -- `passed` in `success` and the untoned chip in `primary`, two cells apart
```

## Open questions

- **Solid or tinted.** Tern draws every tone tinted: the tone's text on a faint background. This page draws five tones solid (`accent`, `info`, `success`, `warning`, `error`) and three tinted (`pending`, `muted`, `user`), as [composite styles](../tokens.md#composite-styles) gives them. The drawing is `default-80`, with the solid chips and the tinted chips on the same row. The alternative is to draw all nine tinted, as Tern does.
- **The fill for `neutral`.** The drawing fills `neutral` (and untoned) with `primary`, the role the [tone marks](../tokens.md#tone-marks) give it, so an untoned badge is a bright solid chip beside the hued ones. The alternative is a `secondary` grey chip, which reads as quieter than the five hued tones.
