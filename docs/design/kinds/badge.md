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

A badge is its label between two half blocks, `▐` and `▌`, in the tone's colour, with the label drawn on that colour: the [badge primitive](../primitives/badge.md) with `caps.squared`. It is one row high and as wide as its label plus two cells; it never wraps, and in a row too narrow for it the label is cut at the end with `…` inside the caps.

| Tone                                            | Fill                  | Label            | Monochrome   |
| ----------------------------------------------- | --------------------- | ---------------- | ------------ |
| none, `neutral`                                 | `secondary`           | `contrast`, bold | bold reverse |
| `accent`, `info`, `success`, `warning`, `error` | the role of that name | `contrast`, bold | bold reverse |
| `pending`                                       | `faint(accent)`       | `accent`         | reverse      |
| `muted`                                         | `faint(secondary)`    | `secondary`      | reverse      |
| `user`                                          | `faint(primary)`      | `primary`        | reverse      |

In monochrome the caps draw nothing, so every badge is its label in reverse video; the label's word carries the meaning, so a badge whose tone is its only message (an empty or one-letter label) needs words. The tinted tones draw a lighter chip than the solid ones, so `pending` and `muted` read as quieter than `success` or `error` at a glance.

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
a  fg=secondary -- caps, neutral and untoned
b  fg=contrast bg=secondary bold -- label, neutral and untoned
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
m  fg=faint(accent) -- caps, pending
n  fg=accent bg=faint(accent) -- label, pending
o  fg=faint(secondary) -- caps, muted
q  fg=secondary bg=faint(secondary) -- label, muted
u  fg=faint(primary) -- caps, user
v  fg=primary bg=faint(primary) -- label, user
```

The same 80 columns in monochrome (`NO_COLOR`):

```text
── chars ──
▐untoned▌  ▐neutral▌  ▐accent▌  ▐info▌  ▐passed▌  ▐warning▌  ▐failed▌  ▐pending▌

▐muted▌  ▐user▌
── style ──
.RRRRRRR....RRRRRRR....RRRRRR....RRRR....RRRRRR....RRRRRRR....RRRRRR....rrrrrrr

.rrrrr....rrrr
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
a  fg=secondary -- caps, neutral and untoned
b  fg=contrast bg=secondary bold -- label, neutral and untoned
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
m  fg=faint(accent) -- caps, pending
n  fg=accent bg=faint(accent) -- label, pending
o  fg=faint(secondary) -- caps, muted
q  fg=secondary bg=faint(secondary) -- label, muted
u  fg=faint(primary) -- caps, user
v  fg=primary bg=faint(primary) -- label, user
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
a  fg=secondary -- caps, neutral and untoned
b  fg=contrast bg=secondary bold -- label, neutral and untoned
g  fg=success
h  fg=contrast bg=success bold
```

```text
Callouts (80x1, 0-based):
1. r0       Badges -- `passed` in `success` and the untoned gray chip, two cells apart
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
a  fg=secondary -- caps, neutral and untoned
b  fg=contrast bg=secondary bold -- label, neutral and untoned
g  fg=success
h  fg=contrast bg=success bold
```

```text
Callouts (40x1, 0-based):
1. r0       Badges -- `passed` in `success` and the untoned gray chip, two cells apart
```
