---
kind: view
status: wireframed
wire: effort
swift: Effort
page: Motion
group: motion
milestone: 4
cells: fallback
described: true
props:
- level
---

# Effort

How hard a model is set to think: six pips, one lit for each step.

TSP reference: `elements/motion.md#effort`.

## Anatomy

Six pips in six cells, the [step glyphs of `Meter`](meter.md#glyphs): `▮` lit and `▯` unlit. The number of lit pips is the level; the colour repeats it.

| `level`          | Lit | Unicode  | ASCII    | Lit pips      |
| ---------------- | --- | -------- | -------- | ------------- |
| `off`            | 0   | `▯▯▯▯▯▯` | `......` |               |
| `minimal`        | 1   | `▮▯▯▯▯▯` | `#.....` | `secondary`   |
| `low`            | 2   | `▮▮▯▯▯▯` | `##....` | `info`        |
| `medium`         | 3   | `▮▮▮▯▯▯` | `###...` | `accent`      |
| `high`           | 4   | `▮▮▮▮▯▯` | `####..` | `warning`     |
| `xhigh`          | 5   | `▮▮▮▮▮▯` | `#####.` | `error`       |
| `max`            | 6   | `▮▮▮▮▮▮` | `######` | `error`, bold |
| none, or another | -   | `╌╌╌╌╌╌` | `------` | none          |

- Unlit pips and the dashes are in `border`.
- The dashes say that the level is not known yet, as `auto` before it is resolved. That is not `off`, where the pips are there and none is lit.
- It has no label of its own. The program writes the level's name beside it where there is room.

## Frames

Effort does not move. A new level is drawn in one frame, `max` holds still like the rest, and it asks for no ticks. At time zero, in snapshots, with motion off and on a described surface the drawing is the same. (owner to weigh) The reference sweeps to the new level and lets `max` flicker; [the open question](#open-questions) draws that.

What changes from one level to the next is the pips that light or go out, and the lit ones when the colour changes: six cells at most.

## States

### default

No level, then every level, then `auto`.

```wireframe 80x9 id=default-80
╌╌╌╌╌╌
▯▯▯▯▯▯
▮▯▯▯▯▯
▮▮▯▯▯▯
▮▮▮▯▯▯
▮▮▮▮▯▯
▮▮▮▮▮▯
▮▮▮▮▮▮
╌╌╌╌╌╌
```

```text
Callouts (80x9, 0-based):
1. r0 c0-c5  No level -- dashes, `border`
2. r1 c0-c5  `off` -- six unlit pips
3. r2-r7     `minimal` to `max` -- one more pip lit on each row
4. r8 c0-c5  `auto` -- not a step, so dashes
```

```text
── chars ──
╌╌╌╌╌╌
▯▯▯▯▯▯
▮▯▯▯▯▯
▮▮▯▯▯▯
▮▮▮▯▯▯
▮▮▮▮▯▯
▮▮▮▮▮▯
▮▮▮▮▮▮
╌╌╌╌╌╌
── style ──
aaaaaa
aaaaaa
baaaaa
ccaaaa
dddaaa
eeeeaa
fffffa
gggggg
aaaaaa
── legend ──
.  default
a  fg=border -- an unlit pip, or a level not known
b  fg=secondary -- minimal
c  fg=info -- low
d  fg=accent -- medium
e  fg=warning -- high
f  fg=error -- xhigh
g  fg=error bold -- max
```

```wireframe 40x9 id=default-40
╌╌╌╌╌╌
▯▯▯▯▯▯
▮▯▯▯▯▯
▮▮▯▯▯▯
▮▮▮▯▯▯
▮▮▮▮▯▯
▮▮▮▮▮▯
▮▮▮▮▮▮
╌╌╌╌╌╌
```

```text
── chars ──
╌╌╌╌╌╌
▯▯▯▯▯▯
▮▯▯▯▯▯
▮▮▯▯▯▯
▮▮▮▯▯▯
▮▮▮▮▯▯
▮▮▮▮▮▯
▮▮▮▮▮▮
╌╌╌╌╌╌
── style ──
aaaaaa
aaaaaa
baaaaa
ccaaaa
dddaaa
eeeeaa
fffffa
gggggg
aaaaaa
── legend ──
.  default
a  fg=border -- an unlit pip, or a level not known
b  fg=secondary -- minimal
c  fg=info -- low
d  fg=accent -- medium
e  fg=warning -- high
f  fg=error -- xhigh
g  fg=error bold -- max
```

```wireframe 40x9 id=default-ascii-40
------
......
#.....
##....
###...
####..
#####.
######
------
```

```text
── chars ──
------
......
#.....
##....
###...
####..
#####.
######
------
── style ──
aaaaaa
aaaaaa
baaaaa
ccaaaa
dddaaa
eeeeaa
fffffa
gggggg
aaaaaa
── legend ──
.  default
a  fg=border -- an unlit pip, or a level not known
b  fg=secondary -- minimal
c  fg=info -- low
d  fg=accent -- medium
e  fg=warning -- high
f  fg=error -- xhigh
g  fg=error bold -- max
```

### Beside its name

As a program shows it in a menu or a status row:

```wireframe 40x8 id=named-40
▯▯▯▯▯▯  off
▮▯▯▯▯▯  minimal
▮▮▯▯▯▯  low
▮▮▮▯▯▯  medium
▮▮▮▮▯▯  high
▮▮▮▮▮▯  xhigh
▮▮▮▮▮▮  max
╌╌╌╌╌╌  auto
```

```text
── chars ──
▯▯▯▯▯▯  off
▮▯▯▯▯▯  minimal
▮▮▯▯▯▯  low
▮▮▮▯▯▯  medium
▮▮▮▮▯▯  high
▮▮▮▮▮▯  xhigh
▮▮▮▮▮▮  max
╌╌╌╌╌╌  auto
── style ──
aaaaaa..bbb
caaaaa..bbbbbbb
ddaaaa..bbb
eeeaaa..bbbbbb
ffffaa..bbbb
ggggga..bbbbb
hhhhhh..bbb
aaaaaa..bbbb
── legend ──
.  default
a  fg=border -- an unlit pip, or a level not known
b  fg=primary -- the name of the level, which the program writes
c  fg=secondary -- minimal
d  fg=info -- low
e  fg=accent -- medium
f  fg=warning -- high
g  fg=error -- xhigh
h  fg=error bold -- max
```

```wireframe 40x8 id=named-ascii-40
......  off
#.....  minimal
##....  low
###...  medium
####..  high
#####.  xhigh
######  max
------  auto
```

```text
── chars ──
......  off
#.....  minimal
##....  low
###...  medium
####..  high
#####.  xhigh
######  max
------  auto
── style ──
aaaaaa..bbb
caaaaa..bbbbbbb
ddaaaa..bbb
eeeaaa..bbbbbb
ffffaa..bbbb
ggggga..bbbbb
hhhhhh..bbb
aaaaaa..bbbb
── legend ──
.  default
a  fg=border -- an unlit pip, or a level not known
b  fg=primary -- the name of the level, which the program writes
c  fg=secondary -- minimal
d  fg=info -- low
e  fg=accent -- medium
f  fg=warning -- high
g  fg=error -- xhigh
h  fg=error bold -- max
```

### change, change-step-1, change-step-2

One glyph at `low`, then `max`, then `off`. Each is one frame, with nothing in between, and in the same six cells.

```wireframe 80x1 id=change-80
▮▮▯▯▯▯
```

```text
── chars ──
▮▮▯▯▯▯
── style ──
aabbbb
── legend ──
.  default
a  fg=info -- low
b  fg=border -- an unlit pip, or a level not known
```

```wireframe 80x1 id=change-step-1-80
▮▮▮▮▮▮
```

```text
── chars ──
▮▮▮▮▮▮
── style ──
aaaaaa
── legend ──
.  default
a  fg=error bold -- max
```

```wireframe 80x1 id=change-step-2-80
▯▯▯▯▯▯
```

```text
── chars ──
▯▯▯▯▯▯
── style ──
aaaaaa
── legend ──
.  default
a  fg=border -- an unlit pip, or a level not known
```

```wireframe 40x1 id=change-40
▮▮▯▯▯▯
```

```text
── chars ──
▮▮▯▯▯▯
── style ──
aabbbb
── legend ──
.  default
a  fg=info -- low
b  fg=border -- an unlit pip, or a level not known
```

```wireframe 40x1 id=change-step-1-40
▮▮▮▮▮▮
```

```text
── chars ──
▮▮▮▮▮▮
── style ──
aaaaaa
── legend ──
.  default
a  fg=error bold -- max
```

```wireframe 40x1 id=change-step-2-40
▯▯▯▯▯▯
```

```text
── chars ──
▯▯▯▯▯▯
── style ──
aaaaaa
── legend ──
.  default
a  fg=border -- an unlit pip, or a level not known
```

### Without colour

Lit pips are plain, bold at `max`, and unlit ones dim. The count tells the levels apart.

```wireframe 40x8 id=mono-40
▯▯▯▯▯▯  off
▮▯▯▯▯▯  minimal
▮▮▯▯▯▯  low
▮▮▮▯▯▯  medium
▮▮▮▮▯▯  high
▮▮▮▮▮▯  xhigh
▮▮▮▮▮▮  max
╌╌╌╌╌╌  auto
```

```text
── chars ──
▯▯▯▯▯▯  off
▮▯▯▯▯▯  minimal
▮▮▯▯▯▯  low
▮▮▮▯▯▯  medium
▮▮▮▮▯▯  high
▮▮▮▮▮▯  xhigh
▮▮▮▮▮▮  max
╌╌╌╌╌╌  auto
── style ──
aaaaaa.....
.aaaaa.........
..aaaa.....
...aaa........
....aa......
.....a.......
bbbbbb.....
aaaaaa......
── legend ──
.  default
a  dim -- unlit pips and dashes
b  bold -- max
```

### Too narrow

Under six cells the pips give way to the count, in the colour of the lit pips: `4/6` in three to five cells, `4` in one or two. A level not known is `-/6` and `-`.

```wireframe 3x8 id=narrow-3
0/6
1/6
2/6
3/6
4/6
5/6
6/6
-/6
```

```text
── chars ──
0/6
1/6
2/6
3/6
4/6
5/6
6/6
-/6
── style ──
aaa
bbb
ccc
ddd
eee
fff
ggg
aaa
── legend ──
.  default
a  fg=border -- an unlit pip, or a level not known
b  fg=secondary -- minimal
c  fg=info -- low
d  fg=accent -- medium
e  fg=warning -- high
f  fg=error -- xhigh
g  fg=error bold -- max
```

## Key table

| Key     | Precondition | Effect                      | Consumed |
| ------- | ------------ | --------------------------- | -------- |
| any key | always       | none: effort takes no focus | no       |

## Mouse table

| Event | Region | Precondition | Effect                              | Consumed |
| ----- | ------ | ------------ | ----------------------------------- | -------- |
| any   | Effort | always       | none: it goes to the view behind it | no       |

A program that lets a person choose the level uses a [`Slider`](slider.md) or a [`Select`](select.md).

## State model

| State    | Owner   | Type             | Reset or clamp rule                      |
| -------- | ------- | ---------------- | ---------------------------------------- |
| `level`  | program | a level, or none | a level that is not in the table is none |
| lit pips | derived | 0 to 6, or none  | worked out at each draw                  |

The kind stores nothing.

## Described form

`level`, when it changes. The terminal draws its own ring, with its sweep and its fire at `max`.

## Accessibility

A meter from 0 to 6 named "Thinking effort", or the name the program sets ("Reasoning effort"). Its value is the lit pips and its text the level: "high, 4 of 6"; "not set" for a level not known. A change is announced when the person is idle.

## Sizing

| Proposal  | Result | Rule               |
| --------- | ------ | ------------------ |
| nil x nil | 6x1    | always six cells   |
| 80 x nil  | 6x1    | it never stretches |
| 5 x nil   | 3x1    | the count of six   |
| 2 x nil   | 1x1    | the count          |

## Colour

| Part          | Role                         | `NO_COLOR`           |
| ------------- | ---------------------------- | -------------------- |
| lit pips      | by level, in the table above | plain; bold at `max` |
| unlit, dashes | `border`                     | dim                  |

`warning` and `error` say how much is spent here, not that something is wrong. The level's name beside the pips keeps that clear.

## Degradation

- **ASCII.** `#` and `.`, drawn above.
- **16 colours.** `error` and `warning` stay apart, and the count holds where they do not.

## Open questions

- **Pips or a ring.** Proposed: six pips, which are countable and read without colour. The alternative is one cell nearest to the reference's ring, `○ ◔ ◑ ◕ ●`. It has five fills for seven levels, so a digit stands beside it; it takes three cells instead of six:

```wireframe 40x8 id=look-ring-40
○ 0  off
○ 1  minimal
◔ 2  low
◑ 3  medium
◕ 4  high
● 5  xhigh
● 6  max
╌ ?  auto
```

```text
── chars ──
○ 0  off
○ 1  minimal
◔ 2  low
◑ 3  medium
◕ 4  high
● 5  xhigh
● 6  max
╌ ?  auto
── style ──
a.a..bbb
c.c..bbbbbbb
d.d..bbb
e.e..bbbbbb
f.f..bbbb
g.g..bbbbb
h.h..bbb
a.a..bbbb
── legend ──
.  default
a  fg=border -- an unlit pip, or a level not known
b  fg=primary -- the name of the level, which the program writes
c  fg=secondary -- minimal
d  fg=info -- low
e  fg=accent -- medium
f  fg=warning -- high
g  fg=error -- xhigh
h  fg=error bold -- max
```

- **Whether `max` moves.** Proposed: it holds still. A setting is not work in progress, and next to a spinner a second moving mark takes the eye from it. The alternative is a flicker like the reference's fire: every third pip is `warning`, one place further every 160 ms, three frames in 480 ms, with ticks asked for only at `max`. With motion off it is the proposed drawing. The frames at 0, 160 and 320 ms:

```wireframe 40x3 id=look-flicker-40
▮▮▮▮▮▮  max
▮▮▮▮▮▮  max
▮▮▮▮▮▮  max
```

```text
── chars ──
▮▮▮▮▮▮  max
▮▮▮▮▮▮  max
▮▮▮▮▮▮  max
── style ──
abbabb..ccc
bbabba..ccc
babbab..ccc
── legend ──
.  default
a  fg=warning -- the flicker
b  fg=error bold -- max
c  fg=primary -- the name of the level, which the program writes
```
