---
kind: view
status: wireframed
wire: rate
swift: Rate
page: Motion
group: motion
milestone: 4
cells: fallback
described: true
props:
- unit
- value
---

# Rate

A number that glides to each new value, for throughput such as tokens a second.

TSP reference: `elements/motion.md#rate`.

## Anatomy

- **Number.** In `primary`, right-aligned in four cells. One decimal below 100 and none from 100 up: `7.5`, `42.3`, `104`, `1234`. It is rounded to the nearest, so 99.96 is `100`. There are no thousands marks and no `k`; a program that wants `1.2M` divides and says so in the unit.
- **Unit.** One blank after the number, in `secondary`. Without one the number stands alone.
- **No value.** `–` in `primary`, at the right of the four cells, with the unit after it. A value that is not a number draws the same. (owner to weigh) The reference draws `0.0`, which says that nothing arrives, not that nothing is known.

A number longer than four cells, `12345` or `-12.5`, takes the cells it needs.

## Frames

When `value` changes, the number goes from what it shows to the new value in 420 ms, fast at first and slow at the end. It is drawn on the 80 ms beats of [the clock every moving kind shares](../tokens.md#motion): `start` is the beat the change arrived on, `t = floor(now / 80) * 80 - start`, `p = min(1, t / 420)`, and the number is `from + (to - from) * (1 - (1 - p)^3)`. The sixth frame after the change is the value itself.

From 42.26 to 88.5, and from 88.5 to 1234, in milliseconds after the change:

```text
    ms    to 88.5
     0    42.3
    80    64.0
   160    77.5
   240    84.9
   320    87.9
   400    88.5
   480    88.5

    ms    to 1234
     0    88.5
    80     626
   160     962
   240    1144
   320    1219
   400    1234
   480    1234
```

A value that arrives while the number still moves takes over from the number shown. Here 20 arrives at 160 ms, when the first change has come to 77.5:

```text
    ms    to 20
     0    77.5
    80    50.5
   160    33.6
   240    24.5
   320    20.8
   400    20.0
   480    20.0
```

- **The first value** shows at once, with no glide from zero, and so does a value after none. A value that goes away draws `–` at once.
- **At time zero**, and in snapshots of a page just built, the number is its value.
- **In step.** All rates change on the same beats, so two that get their values in one update move and stop together.
- **What changes.** The digits that differ, at most four cells in most rates, in six frames for each new value.
- **Ticks.** While it glides and is in view it asks for a frame every 80 ms. At rest, still, out of view, or on a described surface it asks for none.

## States

### default

A rate with a unit, one of four digits, and one with no value and no unit.

```wireframe 80x3 id=default-80
42.3 tok/s
1234 req/s
   –
```

```text
Callouts (80x3, 0-based):
1. r0 c0-c3  Number -- `primary`, the last digit always in column 3
2. r0 c5-c9  Unit -- `secondary`; it never moves
3. r1 c0-c3  Number of 100 or more -- no decimal
4. r2 c3     No value -- a dash where the last digit would stand
```

```text
── chars ──
42.3 tok/s
1234 req/s
   –
── style ──
aaaa.bbbbb
aaaa.bbbbb
...a
── legend ──
.  default
a  fg=primary -- the number
b  fg=secondary -- the unit
```

```wireframe 40x3 id=default-40
42.3 tok/s
1234 req/s
   –
```

```text
── chars ──
42.3 tok/s
1234 req/s
   –
── style ──
aaaa.bbbbb
aaaa.bbbbb
...a
── legend ──
.  default
a  fg=primary -- the number
b  fg=secondary -- the unit
```

```wireframe 40x3 id=default-ascii-40
42.3 tok/s
1234 req/s
   -
```

```text
── chars ──
42.3 tok/s
1234 req/s
   -
── style ──
aaaa.bbbbb
aaaa.bbbbb
...a
── legend ──
.  default
a  fg=primary -- the number
b  fg=secondary -- the unit
```

### default-step-1

New values, 88.5 for the first and 7.5 for the last. 80 ms after they arrive the first is on its way, and the last, which had no value, is there:

```wireframe 80x3 id=default-step-1-moving-80
64.0 tok/s
1234 req/s
 7.5
```

```text
── chars ──
64.0 tok/s
1234 req/s
 7.5
── style ──
aaaa.bbbbb
aaaa.bbbbb
.aaa
── legend ──
.  default
a  fg=primary -- the number
b  fg=secondary -- the unit
```

At rest, from 480 ms on, and at once on a page built with these values:

```wireframe 80x3 id=default-step-1-80
88.5 tok/s
1234 req/s
 7.5
```

```text
── chars ──
88.5 tok/s
1234 req/s
 7.5
── style ──
aaaa.bbbbb
aaaa.bbbbb
.aaa
── legend ──
.  default
a  fg=primary -- the number
b  fg=secondary -- the unit
```

```wireframe 40x3 id=default-step-1-40
88.5 tok/s
1234 req/s
 7.5
```

```text
── chars ──
88.5 tok/s
1234 req/s
 7.5
── style ──
aaaa.bbbbb
aaaa.bbbbb
.aaa
── legend ──
.  default
a  fg=primary -- the number
b  fg=secondary -- the unit
```

### Fresh, stale, nothing, unknown

A rate does not know when its number is old; the program does. It sets the tone `muted`, which draws the number in `secondary` too, and it sets 0 only when nothing moves.

```wireframe 40x4 id=stale-40
42.3 tok/s
42.3 tok/s
 0.0 tok/s
   – tok/s
```

```text
Callouts (40x4, 0-based):
1. r0  Fresh
2. r1  Stale -- tone `muted`: the last known number, all in `secondary`
3. r2  Nothing arrives -- the value is 0
4. r3  Not known -- no value
```

```text
── chars ──
42.3 tok/s
42.3 tok/s
 0.0 tok/s
   – tok/s
── style ──
aaaa.bbbbb
bbbb.bbbbb
.aaa.bbbbb
...a.bbbbb
── legend ──
.  default
a  fg=primary -- the number
b  fg=secondary -- the unit
```

### Without colour

`secondary` is dim, so a stale number is told from a fresh one by its weight. The same four rows:

```wireframe 40x4 id=mono-40
42.3 tok/s
42.3 tok/s
 0.0 tok/s
   – tok/s
```

```text
── chars ──
42.3 tok/s
42.3 tok/s
 0.0 tok/s
   – tok/s
── style ──
.....aaaaa
aaaa.aaaaa
.....aaaaa
.....aaaaa
── legend ──
.  default
a  dim -- the unit, and a stale number
```

### Still

With motion off the number goes to its new value in one frame. (owner to weigh) The reference keeps the glide; here a moving number is motion like any other.

### Too narrow

1. The blanks before the number go: `7.5 tok/s`.
2. The unit goes with its blank: `7.5`.
3. A number that does not fit draws `…`, or `~` in ASCII. It is never cut, since `12` for `1234` is another number.

## Key table

| Key     | Precondition | Effect                      | Consumed |
| ------- | ------------ | --------------------------- | -------- |
| any key | always       | none: a rate takes no focus | no       |

## Mouse table

| Event | Region | Precondition | Effect                              | Consumed |
| ----- | ------ | ------------ | ----------------------------------- | -------- |
| any   | Rate   | always       | none: it goes to the view behind it | no       |

## State model

| State                 | Owner       | Type                   | Reset or clamp rule                                                                       |
| --------------------- | ----------- | ---------------------- | ----------------------------------------------------------------------------------------- |
| `value`, `unit`, tone | program     | props                  | a value that is not finite counts as none                                                 |
| from, start           | kind        | a number, milliseconds | set when `value` becomes another number; dropped when the glide ends or there is no value |
| now                   | environment | milliseconds           | the shared clock; zero when the program starts                                            |
| motion off            | environment | `Bool`                 | `false` unless the program sets it; then there is no glide                                |
| number shown          | derived     | a number               | worked out at each draw                                                                   |
| tick requirement      | derived     | an interval, or none   | 80 ms while it glides in view; else none                                                  |

A rate that leaves the page and comes back starts at its value.

## Described form

`value` when there is one, and `unit`. The terminal does the glide, so only each new value is sent and the program asks for no ticks. With no value the node sends the text `–` and the unit in its place, since the reference would draw 0.

## Accessibility

Text whose value is the program's value and unit, "88.5 tok/s", never a number on the way; "no value" for the dash. It is not announced when it changes.

## Sizing

| Proposal                  | Result | Rule                                |
| ------------------------- | ------ | ----------------------------------- |
| nil x nil, 42.26, `tok/s` | 10x1   | four cells, a blank, the unit       |
| nil x nil, 7.5            | 4x1    | a blank before the number           |
| nil x nil, 12345, `req/s` | 11x1   | a longer number takes what it needs |
| 80 x nil, 42.26, `tok/s`  | 10x1   | it never stretches                  |
| 9 x nil, 7.5, `tok/s`     | 9x1    | no blank before the number          |
| 8 x nil, 7.5, `tok/s`     | 3x1    | no unit                             |

During a glide the size is that of the wider of the number shown and the value, so a row moves once at most.

## Colour

| Part   | Role                     | `NO_COLOR`             |
| ------ | ------------------------ | ---------------------- |
| number | `primary`, or the tone's | plain; dim for `muted` |
| unit   | `secondary`              | dim                    |

## Degradation

- **ASCII.** The dash is `-`.
- **Terminal under load.** Missed frames are skipped, and the glide still ends 420 ms after it began.

## Open questions

- **Four cells, or the number's own width.** Proposed: four cells with the digits at the right. A rate changes its length often, and a glide can do it within half a second. The same rate at 8.4, 42.3, 104 and 1234:

```wireframe 40x4 id=look-four-40
in  8.4 tok/s  gpt-5
in 42.3 tok/s  gpt-5
in  104 tok/s  gpt-5
in 1234 tok/s  gpt-5
```

```text
── chars ──
in  8.4 tok/s  gpt-5
in 42.3 tok/s  gpt-5
in  104 tok/s  gpt-5
in 1234 tok/s  gpt-5
── style ──
aa..bbb.aaaaa..aaaaa
aa.bbbb.aaaaa..aaaaa
aa..bbb.aaaaa..aaaaa
aa.bbbb.aaaaa..aaaaa
── legend ──
.  default
a  fg=secondary -- the unit
b  fg=primary -- the number
```

The alternative is the number's own width: no blank before a short number, and everything after it moves:

```wireframe 40x4 id=look-natural-40
in 8.4 tok/s  gpt-5
in 42.3 tok/s  gpt-5
in 104 tok/s  gpt-5
in 1234 tok/s  gpt-5
```

```text
── chars ──
in 8.4 tok/s  gpt-5
in 42.3 tok/s  gpt-5
in 104 tok/s  gpt-5
in 1234 tok/s  gpt-5
── style ──
aa.bbb.aaaaa..aaaaa
aa.bbbb.aaaaa..aaaaa
aa.bbb.aaaaa..aaaaa
aa.bbbb.aaaaa..aaaaa
── legend ──
.  default
a  fg=secondary -- the unit
b  fg=primary -- the number
```
