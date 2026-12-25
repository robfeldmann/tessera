---
kind: app
status: wireframed
---

# Marking desk

"Second Draft" is the demo of the [work and reading kinds](../kinds.md): the desk of a teacher who marks a class's programs while the lab is still running. Noor Lindqvist's report says that her program draws every harbour. It stops at the one harbour that has no lamp. The teacher finds the claim, writes a note beside it, sees in the run why the program stopped, asks for a second try, reads what changed, and sends the work back marked.

The app has three screens. The desk opens on the report and its picture. The run shows what the program printed, drew and was given, and why it stopped. "Mark and return" has the questions, the files that go back, and the letter. No program runs: both runs are recorded, and everything that arrives comes a fixed time after a key.

This page draws each screen at 100×30 and at 40×20, says who owns which state, and holds the whole text of the demo. The places where a kind does not fit its place are listed under [Misfits](#misfits).

## Prior art

- The deploy dashboard (`Examples/Sources/DemoSupport/DashboardPages.swift`) has the same bones: a menu bar, one page at a time, and a dock of two rows that holds the key legend or a [Confirm](../widgets/confirm.md). The [design guide](../guide.md#page-structure) wrote them down. Copy both.

## Layout

| Part     | 100 columns                                                    | 40 columns                                                       |
| -------- | -------------------------------------------------------------- | ---------------------------------------------------------------- |
| top      | [MenuBar](../kinds/menubar.md) and a hairline                  | one row: back, the person, the minutes left; F10 opens the menus |
| pile     | a column of 23 cells beside the pages, on the desk only        | a screen of its own; the app opens past it, on Noor's report     |
| pages    | [Tabs](../kinds/tabs.md): Report, Program, Run, Data, Changes  | the same strip                                                   |
| run      | four parts in two rows and two columns                         | the parts one under the other in a [Scroll](../kinds/scroll.md)  |
| mark     | questions at the left; files and letter at the right           | three pages: Questions, Goes back, Letter                        |
| messages | the newest one under the report, or in the strip under the run | a strip while something arrives; `w` opens them all              |
| dock     | a rule and the key legend, two rows; a Confirm takes both      | the same                                                         |

The wide layout needs 91 columns: 25 for the pile and its rule, and 66 in which the report keeps its notes beside the text. Under that width the app uses the narrow one.

Program, Data and Changes show one kind over the whole page: [Code](../kinds/code.md) with line numbers, [Json](../kinds/json.md), and [Diff](../kinds/diff.md) in a Scroll. Changes is off until there is a second try.

## The desk

The report has the focus when the app opens. The note was saved a moment ago.

```wireframe 100x30 id=desk-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
To mark  5             │  Report  Program  Run ✘  Data  Changes
Lab ends in 41 min     │ ━━━━━━━────────────────────────────────────────────────────────────────────
                       │ Noor Lindqvist · handed in 15:04   ▐report.md▌ ▐draw.py▌ ▐harbour.png▌
▌ ✘ Noor Lindqvist     │ # Harbour Lights                                                          █
  ✔ Caleb Osei         │                                                                           █
  ✔ Ilse Marchetti     │     ▄▄▄                                                                   █
  ◷ Dev Aranda         │     █▄█                  █▄                                               █
  ✔ Tove Brandt        │     ███     ▄█▄    ▄     ███▄                                             █
                       │    ▄███▄   █▀█▀█ ▄███▄   █▀▀▀▀                                            █
Returned    4          │    █████   █▀█▀█ █▄█▄█  ▄█▄▄▄▄▄                                           █
Not in yet  3          │ ███████████████████████  ▀▀▀▀▀                                            █
                       │ ▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀                                                   █
Before you return it   │  ▀▀▄▄▀▀▀▄▄▀▀ ▄█▀▀ ▄█▀  ██▀  ██                                            █
▾ Read  1/2            │                                                                           █
  ✔ Report             │ Gull Quay at high tide, drawn by my program.                              █
  ◐ Margin notes       │                                                                           █
▾ Run  0/2             │ ## What it does                                                           █
  ⚠ Run draw.py        │                                                                           │
    Stops after 3 of 5 │ It reads the list of harbours and paints each                             │
  ○ Second try         │ one at night: sky, lamp, then water. My        │ [1] Did you try Skerry   │
▾ Decide  0/2          │ program works for every harbour in the         │     Point? It stops      │
  ○ Four questions     │ file.[1] The tide sets how high the water is.  │     there.               │
  ○ Send it back       ├────────────────────────────────────────────────────────────────────────────
                       │ ▐NL▌ Noor Lindqvist  15:12
                       │      Is the dark one a trick?
                       │       Write to Noor…
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓←→ read · ⇧←→ select · ⏎ note · ⇥ next part · [ ] page · b brief · m mark · n next person · ? all
```

```text
Callouts (100x30, 0-based):
1. r0 c1-c12 Menu bar -- the first title is the app's own menu
2. r4 c25-c38 Pile -- a List of the people to mark; its mark says how the run went
3. r11 c0-c7 Counts -- plain text, not rows of the list
4. r15 c2-c10 Checklist -- what is left for this person; the program sets every step
5. r16 c4-c9 Pages -- Tabs; `Run` carries the mark of the run
6. r4 c61-c69 Files -- Attachment as pills
7. r23 c34-c41 Reading position -- on `The`; the Doc has the focus
8. r21 c74-c95 Note -- in the Doc's own margin
9. r26 c30-c53 Newest message -- Message
10. r27 c31-c44 Answer -- an Input
11. r29 c0-c8 Key legend
```

```text
── chars ──
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
To mark  5             │  Report  Program  Run ✘  Data  Changes
Lab ends in 41 min     │ ━━━━━━━────────────────────────────────────────────────────────────────────
                       │ Noor Lindqvist · handed in 15:04   ▐report.md▌ ▐draw.py▌ ▐harbour.png▌
▌ ✘ Noor Lindqvist     │ # Harbour Lights                                                          █
  ✔ Caleb Osei         │                                                                           █
  ✔ Ilse Marchetti     │     ▄▄▄                                                                   █
  ◷ Dev Aranda         │     █▄█                  █▄                                               █
  ✔ Tove Brandt        │     ███     ▄█▄    ▄     ███▄                                             █
                       │    ▄███▄   █▀█▀█ ▄███▄   █▀▀▀▀                                            █
Returned    4          │    █████   █▀█▀█ █▄█▄█  ▄█▄▄▄▄▄                                           █
Not in yet  3          │ ███████████████████████  ▀▀▀▀▀                                            █
                       │ ▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀                                                   █
Before you return it   │  ▀▀▄▄▀▀▀▄▄▀▀ ▄█▀▀ ▄█▀  ██▀  ██                                            █
▾ Read  1/2            │                                                                           █
  ✔ Report             │ Gull Quay at high tide, drawn by my program.                              █
  ◐ Margin notes       │                                                                           █
▾ Run  0/2             │ ## What it does                                                           █
  ⚠ Run draw.py        │                                                                           │
    Stops after 3 of 5 │ It reads the list of harbours and paints each                             │
  ○ Second try         │ one at night: sky, lamp, then water. My        │ [1] Did you try Skerry   │
▾ Decide  0/2          │ program works for every harbour in the         │     Point? It stops      │
  ○ Four questions     │ file.[1] The tide sets how high the water is.  │     there.               │
  ○ Send it back       ├────────────────────────────────────────────────────────────────────────────
                       │ ▐NL▌ Noor Lindqvist  15:12
                       │      Is the dark one a trick?
                       │       Write to Noor…
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓←→ read · ⇧←→ select · ⏎ note · ⇥ next part · [ ] page · b brief · m mark · n next person · ? all
── style ──
.ssssss.sssss..ssss..ssss..ssss..ssss
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
bb.bbbb..s.............r..bbbbbb..sssssss..sss.e..ssss..sssssss
sss.ssss.ss.ss.sss.....r.aaaaaaarrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
.......................r.ssss.sssssssss.s.ssssss.ss.sssss...cBBBBBBBBBc.cBBBBBBBc.cBBBBBBBBBBBc
ji_iiiiiiiiiiiiiiijjjjjr.s.AAAAAAA.AAAAAA..........................................................a
..g.ppppp.pppp.........r...........................................................................a
..g.pppp.ppppppppp.....r.....ppp...................................................................a
..n.ppp.pppppp.........r.....ppp..................pp...............................................a
..g.pppp.pppppp........r.....ppp.....ppp....p.....pppp.............................................a
.......................r....ppppp...ppppp.ppppp...ppppp............................................a
ssssssss....s..........r....ppppp...ppppp.ppppp..ppppppp...........................................a
sss.ss.sss..s..........r.ppppppppppppppppppppppp..ppppp............................................a
.......................r.ppppppppppppppppppppppp...................................................a
bbbbbb.bbb.bbbbbb.bb...r..ppppppppppp.pppp.ppp..ppp..pp............................................a
s.bbbb..sss............r...........................................................................a
..g.ssssss.............r.pppp.pppp.pp.pppp.ppppp.ppppp.pp.pp.pppppppp..............................a
..a.bbbbbb.bbbbb.......r...........................................................................a
s.bbb..sss.............r.ss.AAAA.AA.AAAA...........................................................a
..w.ppp.ppppppp........r...........................................................................r
....wwwww.wwwww.w.ww.w.r.pp.ppppp.ppp.pppp.pp.pppppppp.ppp.pppppp.pppp.............................r
..s.pppppp.ppp.........r.ppp.pp.pppppp.pppp.ppppp.pppp.pppppp.UU........a.aaa.sss.sss.sss.ssssss...r
s.bbbbbb..sss..........r.UUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUU.........a.....ssssss.ss.sssss......r
..s.pppp.ppppppppp.....r.UUUUUaaa.YYY.pppp.pppp.ppp.pppp.ppp.ppppp.ppp..a.....ssssss...............r
..s.pppp.pp.pppp.......rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
.......................r.VvvV.bbbb.bbbbbbbbb..sssss
.......................r......pp.ppp.pppp.ppp.p.pppppp
.......................r......kkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkk
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
OOOO.ssss.r.OOO.ssssss.r.O.ssss.r.O.ssss.ssss.r.O.s.ssss.r.O.sssss.r.O.ssss.r.O.ssss.ssssss.r.O.sss
── legend ──
.  default
s  fg=secondary -- quiet text
r  fg=border -- a line or an empty track
b  fg=primary bold -- a name or a title
e  fg=error -- an error
a  fg=accent -- an accent mark
c  fg=surface -- the caps of a raised fill
B  fg=primary bg=surface -- a label on the raised fill
j  fg=secondary bg=selection.inactive -- the bar or the file of the chosen row without the focus
i  fg=primary bg=selection.inactive -- the chosen row without the focus
_  fg=error bg=selection.inactive -- the mark in the chosen row without the focus
A  fg=accent bold -- the sign inside a filled mark
g  fg=success -- the tick
p  fg=primary -- text
n  fg=pending -- waiting
w  fg=warning -- a warning
U  fg=primary underline -- words with a note
Y  fg=contrast bg=focus bold -- the reading position
V  fg=faint(secondary) -- the caps of the avatar
v  fg=primary bg=faint(secondary) bold -- the initials
k  fg=secondary bg=surface -- the well of the input
O  fg=secondary bold -- a key in the legend
```

### Writing a note

Shift and an arrow select the words, and Enter opens the note beside them. Letters go into the note, so the legend loses every letter key until the note is saved or given up.

```wireframe 100x30 id=desk-note-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
To mark  5             │  Report  Program  Run ✘  Data  Changes
Lab ends in 41 min     │ ━━━━━━━────────────────────────────────────────────────────────────────────
                       │ Noor Lindqvist · handed in 15:04   ▐report.md▌ ▐draw.py▌ ▐harbour.png▌
▌ ✘ Noor Lindqvist     │ # Harbour Lights                                                          █
  ✔ Caleb Osei         │                                                                           █
  ✔ Ilse Marchetti     │     ▄▄▄                                                                   █
  ◷ Dev Aranda         │     █▄█                  █▄                                               █
  ✔ Tove Brandt        │     ███     ▄█▄    ▄     ███▄                                             █
                       │    ▄███▄   █▀█▀█ ▄███▄   █▀▀▀▀                                            █
Returned    4          │    █████   █▀█▀█ █▄█▄█  ▄█▄▄▄▄▄                                           █
Not in yet  3          │ ███████████████████████  ▀▀▀▀▀                                            █
                       │ ▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀                                                   █
Before you return it   │  ▀▀▄▄▀▀▀▄▄▀▀ ▄█▀▀ ▄█▀  ██▀  ██                                            █
▾ Read  1/2            │                                                                           █
  ✔ Report             │ Gull Quay at high tide, drawn by my program.                              █
  ◐ Margin notes       │                                                                           █
▾ Run  0/2             │ ## What it does                                                           █
  ⚠ Run draw.py        │                                                                           │
    Stops after 3 of 5 │ It reads the list of harbours and paints each                             │
  ○ Second try         │ one at night: sky, lamp, then water. My        │ [1] Did you try Skerry   │
▾ Decide  0/2          │ program works for every harbour in the         │     Point? It st         │
  ○ Four questions     │ file. The tide sets how high the water is.     │ ▐Save  ⏎▌                │
  ○ Send it back       ├────────────────────────────────────────────────────────────────────────────
                       │ ▐NL▌ Noor Lindqvist  15:12
                       │      Is the dark one a trick?
                       │       Write to Noor…
────────────────────────────────────────────────────────────────────────────────────────────────────
⏎ save · ⌃J new line · esc give up
```

```text
Callouts (100x30, 0-based):
1. r21 c62-c63 Words -- selected, in `selection.fill`; the note is about them
2. r22 c78-c89 Note field -- grows as it is written
3. r23 c75-c78 Save -- the one solid button
4. r29 c0-c5 Key legend -- only the note's keys, since letters go into the note
```

### Nobody left

```wireframe 100x30 id=desk-empty-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
To mark  0             │
Lab ends in 12 min     │
                       │
  Nobody is waiting    │
                       │
Returned    9          │
Not in yet  3          │
                       │
                       │
                       │
                       │
                       │                                      ✔
                       │
                       │                      Everything that came in is marked
                       │               Three people have not handed in yet. Their work
                       │                        shows up here when it comes.
                       │
                       │
                       │
                       │
                       │
                       │
                       │
                       │
                       │
                       │
────────────────────────────────────────────────────────────────────────────────────────────────────
b brief · ? all · q quit
```

```text
Callouts (100x30, 0-based):
1. r5 c2-c18 Pile -- the `empty` text of the List
2. r15 c46-c78 Page -- Empty, without a button, since there is nothing to do
```

### The desk at 40

The report has the focus. Notes stand under the paragraph they are about.

```wireframe 40x20 id=desk-40
‹ To mark  Noor Lindqvist         41 min
 Report  Program  Run ✘  Data  Changes
━━━━━━━─────────────────────────────────
# Harbour Lights                       █
                                       █
    ▄▄▄                                █
    █▄█                  █▄            █
    ███     ▄█▄    ▄     ███▄          █
   ▄███▄   █▀█▀█ ▄███▄   █▀▀▀▀         █
   █████   █▀█▀█ █▄█▄█  ▄█▄▄▄▄▄        █
███████████████████████  ▀▀▀▀▀         █
▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀                │
 ▀▀▄▄▀▀▀▄▄▀▀ ▄█▀▀ ▄█▀  ██▀  ██         │
                                       │
Gull Quay at high tide, drawn by my    │
program.                               │
                                       │
## What it does                        │
────────────────────────────────────────
⏎ note · [ ] page · m mark · ? all
```

```text
Callouts (40x20, 0-based):
1. r0 c0-c8 Back -- to the pile, which is a screen of its own at this width
2. r0 c34-c39 Time -- until the lab ends
3. r3 c2-c8 Reading position -- the first word in view
```

```text
── chars ──
‹ To mark  Noor Lindqvist         41 min
 Report  Program  Run ✘  Data  Changes
━━━━━━━─────────────────────────────────
# Harbour Lights                       █
                                       █
    ▄▄▄                                █
    █▄█                  █▄            █
    ███     ▄█▄    ▄     ███▄          █
   ▄███▄   █▀█▀█ ▄███▄   █▀▀▀▀         █
   █████   █▀█▀█ █▄█▄█  ▄█▄▄▄▄▄        █
███████████████████████  ▀▀▀▀▀         █
▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀                │
 ▀▀▄▄▀▀▀▄▄▀▀ ▄█▀▀ ▄█▀  ██▀  ██         │
                                       │
Gull Quay at high tide, drawn by my    │
program.                               │
                                       │
## What it does                        │
────────────────────────────────────────
⏎ note · [ ] page · m mark · ? all
── style ──
s.ss.ssss..bbbb.bbbbbbbbb.........ss.sss
.bbbbbb..sssssss..sss.e..ssss..sssssss
aaaaaaarrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
s.YYYYYYY.AAAAAA.......................a
.......................................a
....ppp................................a
....ppp..................pp............a
....ppp.....ppp....p.....pppp..........a
...ppppp...ppppp.ppppp...ppppp.........a
...ppppp...ppppp.ppppp..ppppppp........a
ppppppppppppppppppppppp..ppppp.........a
ppppppppppppppppppppppp................r
.ppppppppppp.pppp.ppp..ppp..pp.........r
.......................................r
pppp.pppp.pp.pppp.ppppp.ppppp.pp.pp....r
pppppppp...............................r
.......................................r
ss.AAAA.AA.AAAA........................r
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
O.ssss.r.O.s.ssss.r.O.ssss.r.O.sss
── legend ──
.  default
s  fg=secondary -- quiet text
b  fg=primary bold -- a name or a title
e  fg=error -- an error
a  fg=accent -- an accent mark
r  fg=border -- a line or an empty track
Y  fg=contrast bg=focus bold -- the reading position
A  fg=accent bold -- the sign inside a filled mark
p  fg=primary -- text
O  fg=secondary bold -- a key in the legend
```

```wireframe 40x20 id=desk-note-40
‹ To mark  Noor Lindqvist         41 min
 Report  Program  Run ✘  Data  Changes
━━━━━━━─────────────────────────────────
## What it does                        │
                                       │
It reads the list of harbours and      │
paints each one at night: sky, lamp,   │
then water. My program works for every │
harbour in the file. The tide sets     █
how high the water is.                 █
│ [1] Did you try Skerry Point? It st  █
│ ▐Save  ⏎▌                            █
                                       █
## What was hard                       █
                                       █
Making the light fade. I draw it in    █
five steps, and each step is a bit     │
darker. The code is in draw.py.        │
────────────────────────────────────────
⏎ save · ⌃J new line · esc give up
```

```text
Callouts (40x20, 0-based):
1. r7 c12-c37 Words -- selected
2. r10 c6-c30 Note -- under its paragraph, since the page has less than 64 columns
```

Esc goes one step back, to the pile, which has the focus here:

```wireframe 40x20 id=pile-40
Second Draft          Lab ends in 41 min

To mark  5

▌ ✘ Noor Lindqvist  stopped · 1 note
  ✔ Caleb Osei  ran · not read
  ✔ Ilse Marchetti  ran · 3 notes
  ◷ Dev Aranda  second try to come
  ✔ Tove Brandt  ran · not read

Returned    4
Not in yet  3

Before you return Noor's
▸ Read  1/2
▸ Run  0/2
▸ Decide  0/2

────────────────────────────────────────
↑↓ person · ⏎ open · b brief · ? all
```

```text
Callouts (40x20, 0-based):
1. r4 c4-c17 Pile -- with the room to say in words how the run went
2. r14 c2-c10 Checklist -- the same three phases, folded
```

```wireframe 40x20 id=desk-empty-40
Second Draft          Lab ends in 12 min

To mark  0

  Nobody is waiting

Returned    9
Not in yet  3



                   ✔

   Everything that came in is marked
  Three people have not handed in yet.
    Their work shows up here when it
                 comes.

────────────────────────────────────────
b brief · ? all · q quit
```

```text
Callouts (40x20, 0-based):
1. r4 c2-c18 Pile -- the `empty` text of the List
```

## The run

The trace has the focus when the page opens. The value that stopped the program is already in view beside it.

```wireframe 100x30 id=run-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
 Report  Program  Run ✘  Data  Changes
─────────────────━━━━━━─────────────────────────────────────────────────────────────────────────────
What it printed  run 1 · 15:06                      │ What it drew  picture 4 of 5, not finished
Reading harbours.json: 5 harbours                   │       ▀             ▄█▀
✓ Gull Quay      green lamp  tide 3.1 m             │    ▀         ▀      ██▄  ▄
✓ Old Mole       red lamp    tide 2.4 m             │          ▀     ▄     ▀▀▀
✓ Fennick        white lamp  tide 0.9 m             │  ██▄
✗ Skerry Point                                      │ ████
TypeError: 'NoneType' object is not subscriptable   │ ███████▄▄
Stopped after 3 of 5 pictures                       │
────────────────────────────────────────────────────┼───────────────────────────────────────────────
╭─ ✘ TypeError ─────────────────────── ▐Copy  c▌ ─╮ │ What it was given  harbours.json
│ 'NoneType' object is not subscriptable          │ │   ▾ harbours  (5)                            █
│                                                 │ │   │ ▸ 0  {name: "Gull Quay", weather: "clou… █
│▌ main                                draw.py:23 │ │   │ ▸ 1  {name: "Old Mole", weather: "clea…  █
│    21      for harbour in harbours:             │ │   │ ▸ 2  {name: "Fennick", weather: "rain"…  █
│    22          sky(harbour["weather"])          │ │   │ ▾ 3                                      █
│  ▌ 23          lamp(harbour["lamp"]["colour"])  │ │   │ │   name     "Skerry Point"              █
│    24          water(harbour["tide"])           │ │   │ │   weather  "clear"                     █
│    25          save(harbour["name"])            │ │ ▌ │ │   lamp     null                        █
│  <module>                            draw.py:31 │ │   │ │   tide     1.7                         █
╰─────────────────────────────────────────────────╯ │   │ │   boats    ["Petrel", "Fulmar"]        │
────────────────────────────────────────────────────┴───────────────────────────────────────────────
From the brief: One harbour has no lamp. Your program should still draw it.

▐Ask for a second try  a▌
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓ frame · ⏎ show the line · ⇥ next part · [ ] page · w write · b brief · esc report · ? all
```

```text
Callouts (100x30, 0-based):
1. r4 c0-c14 Printed -- Ansi, with the program's own colours
2. r4 c54-c65 Drew -- Image: a sky, and no lamp and no water, because the program stopped here
3. r13 c5-c13 Why it stopped -- StackTrace in its ring, which is its title; it has the focus
4. r21 c62-c74 Given -- Json, opened at the harbour it stopped at, on the value that stopped it
5. r25 c0-c14 Brief -- the sentence that settles who is right
6. r27 c1-c20 Ask -- the one solid button of the screen
```

```text
── chars ──
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
 Report  Program  Run ✘  Data  Changes
─────────────────━━━━━━─────────────────────────────────────────────────────────────────────────────
What it printed  run 1 · 15:06                      │ What it drew  picture 4 of 5, not finished
Reading harbours.json: 5 harbours                   │       ▀             ▄█▀
✓ Gull Quay      green lamp  tide 3.1 m             │    ▀         ▀      ██▄  ▄
✓ Old Mole       red lamp    tide 2.4 m             │          ▀     ▄     ▀▀▀
✓ Fennick        white lamp  tide 0.9 m             │  ██▄
✗ Skerry Point                                      │ ████
TypeError: 'NoneType' object is not subscriptable   │ ███████▄▄
Stopped after 3 of 5 pictures                       │
────────────────────────────────────────────────────┼───────────────────────────────────────────────
╭─ ✘ TypeError ─────────────────────── ▐Copy  c▌ ─╮ │ What it was given  harbours.json
│ 'NoneType' object is not subscriptable          │ │   ▾ harbours  (5)                            █
│                                                 │ │   │ ▸ 0  {name: "Gull Quay", weather: "clou… █
│▌ main                                draw.py:23 │ │   │ ▸ 1  {name: "Old Mole", weather: "clea…  █
│    21      for harbour in harbours:             │ │   │ ▸ 2  {name: "Fennick", weather: "rain"…  █
│    22          sky(harbour["weather"])          │ │   │ ▾ 3                                      █
│  ▌ 23          lamp(harbour["lamp"]["colour"])  │ │   │ │   name     "Skerry Point"              █
│    24          water(harbour["tide"])           │ │   │ │   weather  "clear"                     █
│    25          save(harbour["name"])            │ │ ▌ │ │   lamp     null                        █
│  <module>                            draw.py:31 │ │   │ │   tide     1.7                         █
╰─────────────────────────────────────────────────╯ │   │ │   boats    ["Petrel", "Fulmar"]        │
────────────────────────────────────────────────────┴───────────────────────────────────────────────
From the brief: One harbour has no lamp. Your program should still draw it.

▐Ask for a second try  a▌
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓ frame · ⏎ show the line · ⇥ next part · [ ] page · w write · b brief · esc report · ? all
── style ──
.ssssss.sssss..ssss..ssss..ssss..ssss
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
.ssssss..sssssss..bbb.e..ssss..sssssss
rrrrrrrrrrrrrrrrraaaaaarrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
bbbb.bb.bbbbbbb..sss.s.s.sssss......................r.bbbb.bb.bbbb..sssssss.s.ss.ss.sss.ssssssss
ppppppp.pppppppppppppp.p.pppppppp...................r.......p.............ppp
g.pppp.pppp......ggggg.pppp..pppp.ppp.p.............r....p.........p......ppp..p
g.ppp.pppp.......eee.pppp....pppp.ppp.p.............r..........p.....p.....ppp
g.ppppppp........ppppp.pppp..pppp.ppp.p.............r..ppp
e.pppppp.ppppp......................................r.pppp
eeeeeeeeee.eeeeeeeeee.eeeeee.ee.eee.eeeeeeeeeeeee...r.ppppppppp
bbbbbbb.bbbbb.b.bb.b.bbbbbbbb.......................r
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
rr.e.EEEEEEEEE.rrrrrrrrrrrrrrrrrrrrrrr.cBBBBBBBc.rr.r.bbbb.bb.bbb.bbbbb..sssssssssssss
r.pppppppppp.pppppp.pp.ppp.ppppppppppppp..........r.r...s.pppppppp..sss............................a
r.................................................r.r...r.s.s..pppppP.qqqqq.qqqqqP.pppppppP.qqqqqq.a
rMLLLLLllllllllllllllllllllllllllllllllmmmmmmmLLLLr.r...r.s.s..pppppP.qqqq.qqqqqP.pppppppP.qqqqqq..a
r....ss......KKK.ooooooo.KK.ooooooooP.............r.r...r.s.s..pppppP.qqqqqqqqqP.pppppppP.qqqqqqP..a
r....ss..........yyyPoooooooPqqqqqqqqqPP..........r.r...r.s.s......................................a
r..z.NNZZZZZZZZZZZZZZRZZZZZZZRQQQQQQRRQQQQQQQQRRZZr.r...r.r...pppp.....qqqqqqq.qqqqqq..............a
r....ss..........yyyyyPoooooooPqqqqqqPP...........r.r...r.r...ppppppp..qqqqqqq.....................a
r....ss..........yyyyPoooooooPqqqqqqPP............r.r.Ml5l5llllllllllll2222lllllllllllllllllllllll.a
r..pppppppp............................sssssssbbb.r.r...r.r...pppp.....111.........................a
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr.r...r.r...ppppp....PqqqqqqqqP.qqqqqqqqP........r
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
ssss.sss.ssssss.ppp.ppppppp.ppp.pp.ppppp.pppp.ppppppp.pppppp.ppppp.pppp.ppp
.
GSSSSSSSSSSSSSSSSSSSSSSSG
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
OO.sssss.r.O.ssss.sss.ssss.r.O.ssss.ssss.r.O.s.ssss.r.O.sssss.r.O.sssss.r.OOO.ssssss.r.O.sss
── legend ──
.  default
s  fg=secondary -- quiet text
r  fg=border -- a line or an empty track
b  fg=primary bold -- a name or a title
e  fg=error -- an error
a  fg=accent -- an accent mark
p  fg=primary -- text
g  fg=success -- the tick
E  fg=error bold -- the type of the error
c  fg=surface -- the caps of a raised fill
B  fg=primary bg=surface -- a label on the raised fill
P  fg=syntax.punctuation -- punctuation
q  fg=syntax.string -- a string
M  fg=accent bg=selection.fill -- the bar of the chosen row
L  fg=primary bg=selection.fill bold -- the name in the chosen row
l  fg=primary bg=selection.fill -- the chosen row
m  fg=secondary bg=selection.fill -- quiet text in the chosen row
K  fg=syntax.keyword -- a keyword
o  fg=syntax.plain -- code
y  fg=syntax.function -- a function name
z  fg=error bg=faint(error) -- the bar of the line that failed
N  fg=error bg=faint(error) bold -- the number of the line that failed
Z  fg=syntax.plain bg=faint(error) -- the line that failed
R  fg=syntax.punctuation bg=faint(error) -- punctuation on the line that failed
Q  fg=syntax.string bg=faint(error) -- a string on the line that failed
5  fg=border bg=selection.fill -- a guide in the chosen row
2  fg=syntax.constant bg=selection.fill -- null in the chosen row
1  fg=syntax.constant -- a number or null
G  fg=accent -- the caps of the solid button
S  fg=contrast bg=accent bold -- the label of the solid button
O  fg=secondary bold -- a key in the legend
```

### The second try arrives

The strip at the bottom changes from the brief to the message and the file. Nothing above it moves.

```wireframe 100x30 id=run-arriving-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
 Report  Program  Run ✘  Data  Changes
─────────────────━━━━━━─────────────────────────────────────────────────────────────────────────────
What it printed  run 1 · 15:06                      │ What it drew  picture 4 of 5, not finished
Reading harbours.json: 5 harbours                   │       ▀             ▄█▀
✓ Gull Quay      green lamp  tide 3.1 m             │    ▀         ▀      ██▄  ▄
✓ Old Mole       red lamp    tide 2.4 m             │          ▀     ▄     ▀▀▀
✓ Fennick        white lamp  tide 0.9 m             │  ██▄
✗ Skerry Point                                      │ ████
TypeError: 'NoneType' object is not subscriptable   │ ███████▄▄
Stopped after 3 of 5 pictures                       │
────────────────────────────────────────────────────┼───────────────────────────────────────────────
╭─ ✘ TypeError ─────────────────────── ▐Copy  c▌ ─╮ │ What it was given  harbours.json
│ 'NoneType' object is not subscriptable          │ │   ▾ harbours  (5)                            █
│                                                 │ │   │ ▸ 0  {name: "Gull Quay", weather: "clou… █
│▌ main                                draw.py:23 │ │   │ ▸ 1  {name: "Old Mole", weather: "clea…  █
│    21      for harbour in harbours:             │ │   │ ▸ 2  {name: "Fennick", weather: "rain"…  █
│    22          sky(harbour["weather"])          │ │   │ ▾ 3                                      █
│  ▌ 23          lamp(harbour["lamp"]["colour"])  │ │   │ │   name     "Skerry Point"              █
│    24          water(harbour["tide"])           │ │   │ │   weather  "clear"                     █
│    25          save(harbour["name"])            │ │ ▌ │ │   lamp     null                        █
│  <module>                            draw.py:31 │ │   │ │   tide     1.7                         █
╰─────────────────────────────────────────────────╯ │   │ │   boats    ["Petrel", "Fulmar"]        │
────────────────────────────────────────────────────┴───────────────────────────────────────────────
▐NL▌ Noor Lindqvist  15:21
     It says null! So there is no colour to ask for. One moment.
      PY   draw.py  Uploading · 62%  ███████░░░░░
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓ frame · ⏎ show the line · ⇥ next part · [ ] page · w write · b brief · esc report · ? all
```

```text
Callouts (100x30, 0-based):
1. r25 c5-c18 Reply -- Message, in the place of the brief and the button
2. r27 c20-c34 Second try -- Attachment; the bar is full 10 s after the ask
```

### After the second run

`r` runs the second try and the lines come in one by one. The changes take the place of the trace, and the strip offers the next step. The data has the focus, since Diff takes none.

```wireframe 100x30 id=run-second-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
 Report  Program  Run ✔  Data  Changes
─────────────────━━━━━━─────────────────────────────────────────────────────────────────────────────
What it printed  run 2 · 15:22                      │ What it drew  Skerry Point, picture 4 of 5
Reading harbours.json: 5 harbours                   │       ▀             ▄█▀
✓ Gull Quay      green lamp  tide 3.1 m             │    ▀         ▀      ██▄  ▄
✓ Old Mole       red lamp    tide 2.4 m             │          ▀     ▄     ▀▀▀
✓ Fennick        white lamp  tide 0.9 m             │  ██▄
✓ Skerry Point   no lamp     tide 1.7 m             │ ████
✓ Tarn Landing   amber lamp  tide 2.0 m             │ ███████▄▄▄▄         ▄▄▄▄▄
Drew 5 pictures                                     │ ▀██▀▀▀██▀▀▀▄▄▀█▀ █▄▀▀▄█▀ ▀█▄
────────────────────────────────────────────────────┼───────────────────────────────────────────────
What changed  first try to second try               │ What it was given  harbours.json
 8 │ def lamp(colour):                           █  │   ▾ harbours  (5)                            █
 9 -     for step in range(5):                   █  │   │ ▸ 0  {name: "Gull Quay", weather: "clou… █
10 -         glow(colour, 5 - step)              █  │   │ ▸ 1  {name: "Old Mole", weather: "clea…  █
 9 +     for step in range(8):                   █  │   │ ▸ 2  {name: "Fennick", weather: "rain"…  █
10 +         glow(colour, 8 - step)              █  │   │ ▾ 3                                      █
 …   10 unchanged lines · main()                 █  │   │ │   name     "Skerry Point"              █
21 │     for harbour in harbours:                █  │   │ │   weather  "clear"                     █
22 │         sky(harbour["weather"])             █  │ ▌ │ │   lamp     null                        █
23 -         lamp(harbour["lamp"]["colour"])     │  │   │ │   tide     1.7                         █
23 +         if harbour["lamp"]:                 │  │   │ │   boats    ["Petrel", "Fulmar"]        │
────────────────────────────────────────────────────┴───────────────────────────────────────────────
Every harbour is drawn, and the lamps fade in eight steps.

▐Mark and return  m▌
────────────────────────────────────────────────────────────────────────────────────────────────────
⇥ next part · ↑↓ value · [ ] page · w write · b brief · esc report · ? all
```

```text
Callouts (100x30, 0-based):
1. r2 c18-c22 Page -- the mark follows the newest run
2. r4 c68-c88 Drew -- the harbour with no lamp, dark under the moon
3. r13 c0-c11 Changes -- Diff in a Scroll, where the trace was
4. r27 c1-c15 Next step -- the solid button of this state
```

### The run at 40

The trace has the focus and is first, since it is the question that the page answers. Tab goes on to what the program was given, drew and printed, and scrolls each into view.

```wireframe 40x20 id=run-40
‹ Report  Noor Lindqvist          40 min
 Report  Program  Run ✘  Data  Changes
─────────────────━━━━━━─────────────────
╭─ ✘ TypeError ────────── ▐Copy  c▌ ─╮ █
│ 'NoneType' object is not           │ █
│ subscriptable                      │ █
│                                    │ █
│▌ main                   draw.py:23 │ █
│    21      for harbour in          │ │
│                harbours:           │ │
│    22          sky(harbour[        │ │
│                  "weather"])       │ │
│  ▌ 23          lamp(harbour[       │ │
│  ▌               "lamp"][          │ │
│  ▌               "colour"])        │ │
│    24          water(harbour[      │ │
│                  "tide"])          │ │
│  <module>               draw.py:31 │ │
────────────────────────────────────────
↑↓ frame · ⇥ part · a ask again · ? all
```

```text
Callouts (40x20, 0-based):
1. r0 c0-c7 Back -- to the report
2. r3 c5-c13 Why it stopped -- the first of the four parts; Tab brings what it was given, what it drew and what it printed
3. r19 c20-c30 Ask -- in the legend, since its button is under the four parts
```

```text
── chars ──
‹ Report  Noor Lindqvist          40 min
 Report  Program  Run ✘  Data  Changes
─────────────────━━━━━━─────────────────
╭─ ✘ TypeError ────────── ▐Copy  c▌ ─╮ █
│ 'NoneType' object is not           │ █
│ subscriptable                      │ █
│                                    │ █
│▌ main                   draw.py:23 │ █
│    21      for harbour in          │ │
│                harbours:           │ │
│    22          sky(harbour[        │ │
│                  "weather"])       │ │
│  ▌ 23          lamp(harbour[       │ │
│  ▌               "lamp"][          │ │
│  ▌               "colour"])        │ │
│    24          water(harbour[      │ │
│                  "tide"])          │ │
│  <module>               draw.py:31 │ │
────────────────────────────────────────
↑↓ frame · ⇥ part · a ask again · ? all
── style ──
s.ssssss..bbbb.bbbbbbbbb..........ss.sss
.ssssss..sssssss..bbb.e..ssss..sssssss
rrrrrrrrrrrrrrrrraaaaaarrrrrrrrrrrrrrrrr
rr.e.EEEEEEEEE.rrrrrrrrrr.cBBBBBBBc.rr.a
r.pppppppppp.pppppp.pp.ppp...........r.a
r.ppppppppppppp......................r.a
r....................................r.a
rMLLLLLlllllllllllllllllllmmmmmmmLLLLr.a
r....ss......KKK.ooooooo.KK..........r.r
r................ooooooooP...........r.r
r....ss..........yyyPoooooooP........r.r
r..................qqqqqqqqqPP.......r.r
r..z.NNZZZZZZZZZZZZZZRZZZZZZZRZZZZZZZr.r
r..zZZZZZZZZZZZZZZZQQQQQQRRZZZZZZZZZZr.r
r..zZZZZZZZZZZZZZZZQQQQQQQQRRZZZZZZZZr.r
r....ss..........yyyyyPoooooooP......r.r
r..................qqqqqqPP..........r.r
r..pppppppp...............sssssssbbb.r.r
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
OO.sssss.r.O.ssss.r.O.sss.sssss.r.O.sss
── legend ──
.  default
s  fg=secondary -- quiet text
b  fg=primary bold -- a name or a title
e  fg=error -- an error
r  fg=border -- a line or an empty track
a  fg=accent -- an accent mark
E  fg=error bold -- the type of the error
c  fg=surface -- the caps of a raised fill
B  fg=primary bg=surface -- a label on the raised fill
p  fg=primary -- text
M  fg=accent bg=selection.fill -- the bar of the chosen row
L  fg=primary bg=selection.fill bold -- the name in the chosen row
l  fg=primary bg=selection.fill -- the chosen row
m  fg=secondary bg=selection.fill -- quiet text in the chosen row
K  fg=syntax.keyword -- a keyword
o  fg=syntax.plain -- code
P  fg=syntax.punctuation -- punctuation
y  fg=syntax.function -- a function name
q  fg=syntax.string -- a string
z  fg=error bg=faint(error) -- the bar of the line that failed
N  fg=error bg=faint(error) bold -- the number of the line that failed
Z  fg=syntax.plain bg=faint(error) -- the line that failed
R  fg=syntax.punctuation bg=faint(error) -- punctuation on the line that failed
Q  fg=syntax.string bg=faint(error) -- a string on the line that failed
O  fg=secondary bold -- a key in the legend
```

```wireframe 40x20 id=run-arriving-40
‹ Report  Noor Lindqvist          39 min
 Report  Program  Run ✘  Data  Changes
─────────────────━━━━━━─────────────────
╭─ ✘ TypeError ────────── ▐Copy  c▌ ─╮ █
│ 'NoneType' object is not           │ █
│ subscriptable                      │ █
│                                    │ │
│▌ main                   draw.py:23 │ │
│    21      for harbour in          │ │
│                harbours:           │ │
│    22          sky(harbour[        │ │
│                  "weather"])       │ │
────────────────────────────────────────
▐NL▌ Noor Lindqvist  15:21
     It says null! So there is no
     colour to ask for. One moment.
 PY   draw.py
      Uploading · 62%  ███████░░░░░
────────────────────────────────────────
↑↓ frame · ⇥ part · w write · ? all
```

```text
Callouts (40x20, 0-based):
1. r13 c5-c18 Reply -- the strip comes when something arrives and goes when the page changes
2. r17 c6-c20 Second try -- the bar has a row of its own
```

## Mark and return

The questions have the focus. Tab goes on to the files and to the letter.

```wireframe 100x30 id=mark-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
Mark and return  Noor Lindqvist · second try, 15:21

✔ How far does draw.py get?  To the end             │ What goes back
✔ How well does the report explain the program?     │ [✓] The report with your note
  In part                                           │     report.md
                                                    │ [✓] What run 2 printed
3 What should Noor work on next?                    │     run-2.txt
   1   [✓] Missing values                           │ [✓] The picture of Skerry Point
   2   [ ] Names                                    │     skerry-point.png
   3   [✓] Trying odd data                          │ [ ] What changed in draw.py
   4   [ ] Comments                                 │     changes.diff
                                                    │
4 Which mark does it get? *                         │ The letter
                                                    │ Dear Noor,                                   █
3 of 4 answered  [Send back  ⏎]                     │                                              █
                                                    │ Your second try draws all five harbours. I   █
                                                    │ like Skerry Point best: dark, with only the  █
                                                    │ moon on the water.                           █
                                                    │                                              █
                                                    │ Your report says that the program works for  █
                                                    │ every harbour. In the first try that was not █
                                                    │ true. Run it on the whole file before you    █
                                                    │ write such a sentence.                       █
                                                    │                                              █
                                                    │ For next time: what should it draw when the  │
                                                    │ tide is missing?                             │
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓ choice · 1–4 tick · ⏎ next · ⇥ next part · b brief · esc run · ? all
```

```text
Callouts (100x30, 0-based):
1. r8 c2-c31 Current question -- Questions in its `list` look; it has the focus
2. r14 c2-c26 Required -- `Send back` stays off until it is answered
3. r16 c18-c26 Send -- the button of Questions, with `submit`
4. r4 c54-c67 What goes back -- four [Toggles](../widgets/toggle.md) in the checkbox style; the file's name is the hint
5. r14 c54-c63 Letter -- a Doc with `edit`; the text is a draft the teacher changes
```

```text
── chars ──
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
Mark and return  Noor Lindqvist · second try, 15:21

✔ How far does draw.py get?  To the end             │ What goes back
✔ How well does the report explain the program?     │ [✓] The report with your note
  In part                                           │     report.md
                                                    │ [✓] What run 2 printed
3 What should Noor work on next?                    │     run-2.txt
   1   [✓] Missing values                           │ [✓] The picture of Skerry Point
   2   [ ] Names                                    │     skerry-point.png
   3   [✓] Trying odd data                          │ [ ] What changed in draw.py
   4   [ ] Comments                                 │     changes.diff
                                                    │
4 Which mark does it get? *                         │ The letter
                                                    │ Dear Noor,                                   █
3 of 4 answered  [Send back  ⏎]                     │                                              █
                                                    │ Your second try draws all five harbours. I   █
                                                    │ like Skerry Point best: dark, with only the  █
                                                    │ moon on the water.                           █
                                                    │                                              █
                                                    │ Your report says that the program works for  █
                                                    │ every harbour. In the first try that was not █
                                                    │ true. Run it on the whole file before you    █
                                                    │ write such a sentence.                       █
                                                    │                                              █
                                                    │ For next time: what should it draw when the  │
                                                    │ tide is missing?                             │
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓ choice · 1–4 tick · ⏎ next · ⇥ next part · b brief · esc run · ? all
── style ──
.ssssss.sssss..ssss..ssss..ssss..ssss
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
bbbb.bbb.bbbbbb..ssss.sssssssss.s.ssssss.ssss.sssss
.
g.sss.sss.ssss.sssssss.ssss..pp.ppp.ppp.............r.bbbb.bbbb.bbbb
g.sss.ssss.ssss.sss.ssssss.sssssss.sss.ssssssss.....r.aAa.ppp.pppppp.pppp.pppp.pppp
..pp.pppp...........................................r.....sssssssss
....................................................r.aAa.pppp.ppp.p.ppppppp
s.ffff.ffffff.ffff.ffff.ff.fffff....................r.....sssssssss
..BBB..aAa.ppppppp.pppppp...........................r.aAa.ppp.ppppppp.pp.pppppp.ppppp
..BBB..s.s.ppppp....................................r.....ssssssssssssssss
..BBB..aAa.FFFFFFFFFFFFFFF..........................r.s.s.pppp.ppppppp.pp.ppppppp
..BBB..s.s.pppppppp.................................r.....ssssssssssss
....................................................r
s.ppppp.pppp.pppp.pp.pppp.e.........................r.bbb.bbbbbb
....................................................r.pppp.ppppp...................................a
s.ss.s.ssssssss..ddddd.dddd..dd.....................r..............................................a
....................................................r.pppp.pppppp.ppp.ppppp.ppp.pppp.ppppppppp.p...a
....................................................r.pppp.pppppp.ppppp.ppppp.ppppp.pppp.pppp.ppp..a
....................................................r.pppp.pp.ppp.pppppp...........................a
....................................................r..............................................a
....................................................r.pppp.pppppp.pppp.pppp.ppp.ppppppp.ppppp.ppp..a
....................................................r.ppppp.pppppppp.pp.ppp.ppppp.ppp.pppp.ppp.ppp.a
....................................................r.ppppp.ppp.pp.pp.ppp.ppppp.pppp.pppppp.ppp....a
....................................................r.ppppp.pppp.p.ppppppppp.......................a
....................................................r..............................................a
....................................................r.ppp.pppp.ppppp.pppp.pppppp.pp.pppp.pppp.ppp..r
....................................................r.pppp.pp.pppppppp.............................r
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
OO.ssssss.r.OOO.ssss.r.O.ssss.r.O.ssss.ssss.r.O.sssss.r.OOO.sss.r.O.sss
── legend ──
.  default
s  fg=secondary -- quiet text
r  fg=border -- a line or an empty track
b  fg=primary bold -- a name or a title
g  fg=success -- the tick
p  fg=primary -- text
a  fg=accent -- an accent mark
A  fg=accent bold -- the sign inside a filled mark
f  fg=focus bold -- the prompt of the question that has the focus
B  fg=primary bg=surface -- a label on the raised fill
F  fg=focus bold underline -- the label that has the focus
e  fg=error -- an error
d  fg=disabled -- off
O  fg=secondary bold -- a key in the legend
```

### Before sending

Enter on the last question asks first. The question counts the ticked files. The confirm has the focus.

```wireframe 100x30 id=mark-confirm-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
Mark and return  Noor Lindqvist · second try, 15:21

✔ How far does draw.py get?  To the end             │ What goes back
✔ How well does the report explain the program?     │ [✓] The report with your note
  In part                                           │     report.md
✔ What should Noor work on next?                    │ [✓] What run 2 printed
  Missing values, Trying odd data                   │     run-2.txt
                                                    │ [✓] The picture of Skerry Point
4 Which mark does it get? *                         │     skerry-point.png
   1   ○ Merit                                      │ [ ] What changed in draw.py
   2   ◉ Pass                                       │     changes.diff
   3   ○ Not yet                                    │
                                                    │ The letter
4 of 4 answered  ▐Send back  ⏎▌                     │ Dear Noor,                                   █
                                                    │                                              █
                                                    │ Your second try draws all five harbours. I   █
                                                    │ like Skerry Point best: dark, with only the  █
                                                    │ moon on the water.                           █
                                                    │                                              █
                                                    │ Your report says that the program works for  █
                                                    │ every harbour. In the first try that was not █
                                                    │ true. Run it on the whole file before you    █
                                                    │ write such a sentence.                       █
                                                    │                                              █
                                                    │ For next time: what should it draw when the  │
                                                    │ tide is missing?                             │
────────────────────────────────────────────────────────────────────────────────────────────────────
 ⚠ Send 3 files and the letter to Noor?  ❯ ▐Send  y▌   Cancel  esc
```

```text
Callouts (100x30, 0-based):
1. r29 c3-c14 Confirm -- in the dock, in the place of the legend; it has every key
2. r10 c2-c26 Questions -- keeps the focus and draws as unfocused
```

### A file that fails

The files take the place of the ticks when sending starts, each with its bar. The third one stops at 62%.

```wireframe 100x30 id=mark-failed-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
Mark and return  Noor Lindqvist · second try, 15:21

✔ How far does draw.py get?  To the end             │ What goes back
✔ How well does the report explain the program?     │  MD    report.md  ✔ Sent
  In part                                           │  TXT   run-2.txt  ✔ Sent
✔ What should Noor work on next?                    │  PNG   skerry-point.png
  Missing values, Trying odd data                   │        ✘ The connection was lost
                                                    │        ▐Retry▌  ×
4 Which mark does it get? *                         │
   1   ○ Merit                                      │
   2   ◉ Pass                                       │
   3   ○ Not yet                                    │
                                                    │ The letter
4 of 4 answered  [Send back  ⏎]                     │ Dear Noor,                                   █
                                                    │                                              █
                                                    │ Your second try draws all five harbours. I   █
                                                    │ like Skerry Point best: dark, with only the  █
                                                    │ moon on the water.                           █
                                                    │                                              █
                                                    │ Your report says that the program works for  █
                                                    │ every harbour. In the first try that was not █
                                                    │ true. Run it on the whole file before you    █
                                                    │ write such a sentence.                       █
                                                    │                                              █
                                                    │ For next time: what should it draw when the  │
                                                    │ tide is missing?                             │
────────────────────────────────────────────────────────────────────────────────────────────────────
r try again · esc later · b brief · ? all
```

```text
Callouts (100x30, 0-based):
1. r5 c61-c69 Sent -- Attachment rows in the place of the ticks
2. r8 c63-c85 Failed -- the other two files are not sent again
3. r9 c62-c66 Retry -- no key on it, since Attachment has no place for one; the legend has it
```

### Mark and return at 40

The questions have the focus. `[` and `]` go to the files and the letter.

```wireframe 40x20 id=mark-40
‹ Run  Noor, second try           37 min
 Questions  Goes back 3  Letter
━━━━━━━━━━──────────────────────────────
✔ How far does draw.py get?  To the end
✔ How well does the report explain the
  program?
  In part

3 What should Noor work on next?
   1   [✓] Missing values
   2   [ ] Names
   3   [✓] Trying odd data
   4   [ ] Comments

4 Which mark does it get? *

3 of 4 answered  [Send back  ⏎]

────────────────────────────────────────
1–4 tick · ⏎ next · [ ] page · ? all
```

```text
Callouts (40x20, 0-based):
1. r1 c12-c22 Pages -- the three parts, one at a time; the number is of files ticked
2. r8 c2-c31 Current question
```

```text
── chars ──
‹ Run  Noor, second try           37 min
 Questions  Goes back 3  Letter
━━━━━━━━━━──────────────────────────────
✔ How far does draw.py get?  To the end
✔ How well does the report explain the
  program?
  In part

3 What should Noor work on next?
   1   [✓] Missing values
   2   [ ] Names
   3   [✓] Trying odd data
   4   [ ] Comments

4 Which mark does it get? *

3 of 4 answered  [Send back  ⏎]

────────────────────────────────────────
1–4 tick · ⏎ next · [ ] page · ? all
── style ──
s.sss..bbbbb.bbbbbb.bbb...........ss.sss
.bbbbbbbbb..ssss.ssss.s..ssssss
aaaaaaaaaarrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
g.sss.sss.ssss.sssssss.ssss..pp.ppp.ppp
g.sss.ssss.ssss.sss.ssssss.sssssss.sss
..ssssssss
..pp.pppp
.
s.ffff.ffffff.ffff.ffff.ff.fffff
..BBB..aAa.ppppppp.pppppp
..BBB..s.s.ppppp
..BBB..aAa.FFFFFFFFFFFFFFF
..BBB..s.s.pppppppp
.
s.ppppp.pppp.pppp.pp.pppp.e
.
s.ss.s.ssssssss..ddddd.dddd..dd
.
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
OOO.ssss.r.O.ssss.r.O.s.ssss.r.O.sss
── legend ──
.  default
s  fg=secondary -- quiet text
b  fg=primary bold -- a name or a title
a  fg=accent -- an accent mark
r  fg=border -- a line or an empty track
g  fg=success -- the tick
p  fg=primary -- text
f  fg=focus bold -- the prompt of the question that has the focus
B  fg=primary bg=surface -- a label on the raised fill
A  fg=accent bold -- the sign inside a filled mark
F  fg=focus bold underline -- the label that has the focus
e  fg=error -- an error
d  fg=disabled -- off
O  fg=secondary bold -- a key in the legend
```

The app turns to Goes back when it asks, so that the files are in sight. The confirm has the focus and needs both rows of the dock.

```wireframe 40x20 id=mark-confirm-40
‹ Run  Noor, second try           37 min
 Questions  Goes back 3  Letter
───────────━━━━━━━━━━━━━────────────────
[✓] The report with your note
    report.md
[✓] What run 2 printed
    run-2.txt
[✓] The picture of Skerry Point
    skerry-point.png
[ ] What changed in draw.py
    changes.diff







 ⚠ Send 3 files and the letter?
 ❯ ▐Send  y▌   Cancel  esc
```

```text
Callouts (40x20, 0-based):
1. r3 c0-c13 What goes back -- the second page
2. r18 c3-c14 Confirm -- the question on one row and its buttons on the next
```

```wireframe 40x20 id=mark-failed-40
‹ Run  Noor, second try           36 min
 Questions  Goes back 3  Letter
───────────━━━━━━━━━━━━━────────────────
 MD    report.md  ✔ Sent
 TXT   run-2.txt  ✔ Sent
 PNG   skerry-point.png
       ✘ The connection was lost
       ▐Retry▌  ×










────────────────────────────────────────
r try again · esc later · ? all
```

```text
Callouts (40x20, 0-based):
1. r6 c9-c31 Failed -- the page opens by itself when a file fails
```

## Moving between the screens

| From            | To                 | Key                        | Click                                      |
| --------------- | ------------------ | -------------------------- | ------------------------------------------ |
| any page        | page beside it     | `[` and `]`                | its tab                                    |
| pile            | a person's report  | ↑ ↓ at 100; Enter at 40    | the row                                    |
| any page        | next person        | `n`                        | Next person, in Work                       |
| Run             | Report             | Esc                        | the Report tab; `‹ Report` at 40           |
| Report at 40    | pile               | Esc                        | `‹ To mark`                                |
| Run, on a frame | Program, line 23   | Enter                      | a double click on the frame                |
| any page        | Mark and return    | `m`                        | its button on Run; Mark and return in Work |
| Mark and return | Run                | Esc                        | `‹ Run` at 40                              |
| Mark and return | Confirm            | Enter on the last question | Send back                                  |
| Confirm         | Mark and return    | Esc                        | Cancel                                     |
| Confirm         | sending, then desk | `y`, or Enter on Send      | Send                                       |

Esc always closes the nearest thing first: a menu, an overlay, a note, a selection, then the page. It never quits.

| Key | Does                                                                | Where                         |
| --- | ------------------------------------------------------------------- | ----------------------------- |
| `b` | opens the brief in an [Overlay](../kinds/overlay.md)                | everywhere                    |
| `w` | puts the caret in the message field; at 40 opens the messages first | desk and run                  |
| `a` | puts the drafted message in the field; Enter sends it               | Run, before the second try    |
| `r` | runs the second try once it is here; sends the failed file again    | Run; Mark and return          |
| `m` | opens Mark and return                                               | desk and run                  |
| `n` | next person in the pile                                             | desk and run                  |
| `?` | all the keys, in an Overlay                                         | everywhere                    |
| F10 | the menus                                                           | everywhere                    |
| `q` | quits                                                               | everywhere, except in a field |

A letter belongs to the text while a note, the message field or the letter is being written. The kinds keep their own keys: `c` copies a trace, 1 to 9 tick a choice.

The menus hold the same commands, each with its key:

| Menu         | Items                                                                                  |
| ------------ | -------------------------------------------------------------------------------------- |
| Second Draft | All keys `?`, Quit `q`                                                                 |
| File         | Open the brief `b`                                                                     |
| Work         | Ask for a second try `a`, Run the second try `r`, Mark and return `m`, Next person `n` |
| Note         | Write to the student `w`                                                               |
| View         | Report, Program, Run, Data, Changes, with `✔` at the page that shows                   |

## State

| State                                                         | Owner                | Note                                         |
| ------------------------------------------------------------- | -------------------- | -------------------------------------------- |
| people, their status, notes, messages, runs                   | the app's model      | one value for each person                    |
| the person and the page that show                             | the app's model      | the pile, the tabs and the menus all read it |
| answers, ticks, letter                                        | the app's model      | kept when the teacher leaves the screen      |
| each file's progress and failure                              | the app's model      | written by the clock's events                |
| steps of the checklist                                        | derived in the model | nobody ticks them by hand                    |
| the confirm: whether it shows                                 | the app's model      |                                              |
| the draft in the message field                                | the app's model      | so that `a` can fill it                      |
| reading position, selected words, the text of an unsaved note | Doc                  | the app gets the note when it is saved       |
| chosen frame                                                  | the app's model      | starts at the frame that failed              |
| the cursor and the open rows of the data                      | Json                 | the app gives the row it starts on           |
| the question that has the cursor                              | Questions            |                                              |
| the lit button of the confirm                                 | Confirm              |                                              |
| scroll positions and the focus                                | the views            | a page keeps its place while the app runs    |

The checklist follows the work. `Report` is done once the reading position has moved past the first heading. `Margin notes` is active until the page changes, then done. `Run draw.py` is blocked until the newest run reaches the end. `Second try` is done when its file is here. `Four questions` is done with the fourth answer, and `Send it back` with the last file.

## The clock

The app starts at 15:19:00 and the lab ends at 16:00. Time runs as usual when a person uses the demo and by the script in a scenario; every message takes its time from this clock. An event counts from what caused it.

| After                        | Time         | Event                                                                               |
| ---------------------------- | ------------ | ----------------------------------------------------------------------------------- |
| the request for a second try | 4 s          | Noor's answer                                                                       |
|                              | 6 s          | `draw.py` begins to upload                                                          |
|                              | 6 to 10 s    | its bar, a step of 1/20 every 200 ms                                                |
|                              | 10 s         | `✔`; `r` runs it, and the strip's button is now `Run the second try  r`             |
| `r`                          | 0.3 to 2.1 s | one of the seven lines every 300 ms; the picture and the changes come with the last |
| `Send`                       | 0 to 1.2 s   | `report.md`                                                                         |
|                              | 1.2 to 2.4 s | `run-2.txt`                                                                         |
|                              | 2.4 to 3.2 s | `skerry-point.png` as far as 62%, then `The connection was lost`                    |
| `Retry`                      | 1.2 s        | the file is sent                                                                    |
|                              | 1.8 s        | the desk, with Caleb Osei; toast `✔ Sent to Noor`; To mark 4, Returned 5            |
| the end of the lab           |              | `Lab ends in 41 min` becomes `The lab is over`; nothing else changes                |

Only the third file of the first sending fails. With fewer than three files ticked nothing fails. The bars' events reach the model whichever page shows, so a person who leaves Run finds the file there.

## Content

### The brief

> **Harbour Lights**
>
> Read the harbours in `harbours.json` and draw each one at night: its sky, its lamp, and its water. The higher the tide, the more rows of water. `picture.py` has the brushes.
>
> One harbour has no lamp. Your program should still draw it.
>
> Hand in your program, one picture, and one page that says what the program does and what was hard.

### Noor's report

```markdown
# Harbour Lights

![The lighthouse at Gull Quay, with a boat](harbour.png)

Gull Quay at high tide, drawn by my program.

## What it does

It reads the list of harbours and paints each one at night: sky, lamp, then water. My program works for every harbour in the file. The tide sets how high the water is.

## What was hard

Making the light fade. I draw it in **five steps**, and each step is a bit darker. The code is in `draw.py`.
```

The teacher's note, on "My program works for every harbour in the file.": "Did you try Skerry Point? It stops there." The demo starts without it: the person who uses the demo writes it, in any words.

### Program, first try

```python
import json
from picture import glow, night, save, sea, shore, tell

def sky(weather):
    night(weather)
    shore()

def lamp(colour):
    for step in range(5):
        glow(colour, 5 - step)

def water(tide):
    for row in range(int(tide * 2)):
        sea(row)


def main():
    with open("harbours.json") as file:
        harbours = json.load(file)["harbours"]
    print("Reading harbours.json:", len(harbours), "harbours")
    for harbour in harbours:
        sky(harbour["weather"])
        lamp(harbour["lamp"]["colour"])
        water(harbour["tide"])
        save(harbour["name"])
        tell(harbour)
    print("Drew", len(harbours), "pictures")


if __name__ == "__main__":
    main()
```

`picture.py` is the class's own module and is never shown. `tell` prints the line of a harbour.

### Program, second try

```python
import json
from picture import glow, night, save, sea, shore, tell

def sky(weather):
    night(weather)
    shore()

def lamp(colour):
    for step in range(8):
        glow(colour, 8 - step)

def water(tide):
    for row in range(int(tide * 2)):
        sea(row)


def main():
    with open("harbours.json") as file:
        harbours = json.load(file)["harbours"]
    print("Reading harbours.json:", len(harbours), "harbours")
    for harbour in harbours:
        sky(harbour["weather"])
        if harbour["lamp"]:
            lamp(harbour["lamp"]["colour"])
        water(harbour["tide"])
        save(harbour["name"])
        tell(harbour)
    print("Drew", len(harbours), "pictures")


if __name__ == "__main__":
    main()
```

### The five harbours

```json
{
  "harbours": [
    {
      "name": "Gull Quay",
      "weather": "cloudy",
      "lamp": { "colour": "green" },
      "tide": 3.1,
      "boats": ["Marigold", "Tern", "Old Bess"]
    },
    {
      "name": "Old Mole",
      "weather": "clear",
      "lamp": { "colour": "red" },
      "tide": 2.4,
      "boats": ["Kittiwake"]
    },
    {
      "name": "Fennick",
      "weather": "rain",
      "lamp": { "colour": "white" },
      "tide": 0.9,
      "boats": []
    },
    {
      "name": "Skerry Point",
      "weather": "clear",
      "lamp": null,
      "tide": 1.7,
      "boats": ["Petrel", "Fulmar"]
    },
    {
      "name": "Tarn Landing",
      "weather": "cloudy",
      "lamp": { "colour": "amber" },
      "tide": 2.0,
      "boats": ["Heron"]
    }
  ]
}
```

### What the runs printed

`{g}`, `{r}` and `{y}` stand for the escapes of green, red and yellow (`ESC[32m`, `ESC[31m`, `ESC[33m`), `{b}` for bold (`ESC[1m`), and `{0}` for `ESC[0m`. Run 1, 15:06:

```text
Reading harbours.json: 5 harbours
{g}✓{0} Gull Quay      {g}green{0} lamp  tide 3.1 m
{g}✓{0} Old Mole       {r}red{0} lamp    tide 2.4 m
{g}✓{0} Fennick        white lamp  tide 0.9 m
{r}✗{0} Skerry Point
{r}TypeError: 'NoneType' object is not subscriptable{0}
{b}Stopped after 3 of 5 pictures{0}
```

Run 2, at the time `r` was pressed:

```text
Reading harbours.json: 5 harbours
{g}✓{0} Gull Quay      {g}green{0} lamp  tide 3.1 m
{g}✓{0} Old Mole       {r}red{0} lamp    tide 2.4 m
{g}✓{0} Fennick        white lamp  tide 0.9 m
{g}✓{0} Skerry Point   no lamp     tide 1.7 m
{g}✓{0} Tarn Landing   {y}amber{0} lamp  tide 2.0 m
Drew 5 pictures
```

The desk's own run script prints the lines about the failure; the program does not get that far.

### Why it stopped

The type is `TypeError`, the message `'NoneType' object is not subscriptable`. Two frames, the newest first:

| Function   | File      | Line | Source                          |
| ---------- | --------- | ---- | ------------------------------- |
| `main`     | `draw.py` | 23   | lines 21 to 25 of the first try |
| `<module>` | `draw.py` | 31   | none                            |

### The pictures

Three small PNGs, given here by their pixels. `.` is clear, so the page shows through; `s` is stone `#8A8577`, `l` the lantern `#F2C14E`, `b` the boat `#D9694A`, `w` water `#4F8FB3`, `m` moon and stars `#E9E2C0`. `harbour.png`, 32 by 16:

```text
................................
....lll.........................
....l.l..................b......
....lll..................bb.....
....sss......s...........bbb....
....sss.....sss....s.....bbbb...
....sss....sssss..sss....bbbbb..
...sssss...s.s.s.sssss...b......
...sssss...sssss.s.s.s...b......
...sssss...s.s.s.sssss..bbbbbbb.
sssssssssssssssssssssss..bbbbb..
sssssssssssssssssssssss.........
sssssssssssssssssssssss.........
................................
.ww..www..ww..www..ww..www..ww..
...ww...ww...ww...ww...ww...ww..
```

What the first run left of picture 4, 28 by 14:

```text
......m..............mm.....
....................mm......
...m.........m......mm......
....................mmm..m..
.........m...........mmm....
...............m............
.ss.........................
.sss........................
ssss........................
ssss........................
sssssss.....................
sssssssss...................
............................
............................
```

`skerry-point.png`, 28 by 14:

```text
......m..............mm.....
....................mm......
...m.........m......mm......
....................mmm..m..
.........m...........mmm....
...............m............
.ss.........................
.sss........................
ssss........................
ssss........................
sssssss.....................
wwwwwwwwwww.........wwwww...
wwwwwwwwwww..www.w.ww.ww.ww.
.ww...ww...ww.w..ww..ww...ww
```

### Messages

| Who            | When            | Text                                                                                     |
| -------------- | --------------- | ---------------------------------------------------------------------------------------- |
| Noor           | 15:12           | Is the dark one a trick?                                                                 |
| you, the draft | when it is sent | Look at Skerry Point in harbours.json. What is its lamp? Have another go, there is time. |
| Noor           | 4 s later       | It says null! So there is no colour to ask for. One moment.                              |

### The questions

| No. | Question                                      | Answers                                                   | Answer in the story             |
| --- | --------------------------------------------- | --------------------------------------------------------- | ------------------------------- |
| 1   | How far does draw.py get?                     | To the end, Part of the way, It never starts              | To the end                      |
| 2   | How well does the report explain the program? | Clearly, In part, Hardly, There is no report              | In part                         |
| 3   | What should Noor work on next?                | several: Missing values, Names, Trying odd data, Comments | Missing values, Trying odd data |
| 4   | Which mark does it get?                       | Merit, Pass, Not yet; required                            | Pass                            |

Question 3 has the student's first name. The button says `Send back`.

### What goes back

| Tick                        | File               | At the start                         |
| --------------------------- | ------------------ | ------------------------------------ |
| The report with your note   | `report.md`        | on                                   |
| What run 2 printed          | `run-2.txt`        | on; `What run 1 printed` before then |
| The picture of Skerry Point | `skerry-point.png` | on; off and disabled before run 2    |
| What changed in draw.py     | `changes.diff`     | off; disabled before run 2           |

### The letter

> Dear Noor,
>
> Your second try draws all five harbours. I like Skerry Point best: dark, with only the moon on the water.
>
> Your report says that the program works for every harbour. In the first try that was not true. Run it on the whole file before you write such a sentence.
>
> For next time: what should it draw when the tide is missing?
>
> R. Hale

### The rest of the class

The others have a Report page of one paragraph, the Run page and the Data page. Their tabs leave out Program and Changes. A run that got to the end shows what Noor's second run printed and drew; one that stopped shows her first. Their questions start empty and their letter says only "Dear Caleb," and so on.

| Person         | Status             | Report                                                                       |
| -------------- | ------------------ | ---------------------------------------------------------------------------- |
| Caleb Osei     | ran, not read      | I drew the boats too. Old Bess is the big one.                               |
| Ilse Marchetti | ran, 3 notes       | The rain in Fennick took me longer than the four other harbours together.    |
| Dev Aranda     | second try to come | It stops at the dark harbour. I know why now and I am fixing it.             |
| Tove Brandt    | ran, not read      | When there is no lamp I draw a candle in a window, so that somebody is home. |
| Amara Whitlock | returned, Merit    | My water moves up one row for every half metre of tide.                      |
| Jonas Pell     | returned, Pass     | All five are there. My moon is square.                                       |
| Priya Sandoval | returned, Merit    | I made the clouds first and the sky behind them last.                        |
| Bram Kessel    | returned, Not yet  | It draws Gull Quay five times and I cannot find out why.                     |
| Lucia Fenn     | not in yet         |                                                                              |
| Marek Dunmore  | not in yet         |                                                                              |
| Sana Oyelaran  | not in yet         |                                                                              |

Ilse's three notes: on "The rain", "I like how it slants."; on "longer", "How long, about?"; on "four other harbours", "Which one was quickest?" Noor is the twelfth.

## Misfits

What the demo asks of a kind and the kind's page does not give. The drawings use the kinds as their pages have them.

1. **Notes and messages share no column.** Doc draws its margin itself and only beside its own rows. The chosen picture had one column with the notes above and the talk with Noor below. The message is under the report here, and a note scrolls away with its words.
2. **A row of the pile is one line.** The picture had two, the name and "stopped · 1 note". [List](../kinds/list.md) has one line for each row, so at 23 cells there is room for the mark and the name, and the words come at 40. The mark is only a shape and a colour there; the Checklist says the rest for the chosen person.
3. **The pile has no folded groups.** Returned and Not in yet are lines of text and cannot be opened. [Tree](../kinds/tree.md) folds, but has no place for a mark and a count at the right.
4. **The menu bar has no room for a title or a clock.** Its strip holds menus and nothing else. The app's name is its first menu, and the minutes are over the pile.
5. **Doc does not say where the reader is.** The report has headings and no key goes to the next one; `]` turns the page.
6. **No notes on a trace or on code.** The picture had a second note, on line 23. [StackTrace](../kinds/stacktrace.md) and Code take none, and `c` copies there. The question goes to Noor in the message instead.
7. **A checklist step cannot have failed.** "Run draw.py" is `blocked`, with `⚠`, where the tab beside it says `✘`.
8. **`Retry` has no key.** [Attachment](../kinds/attachment.md) takes no focus and shows no key on its button, so the legend has `r try again` and the app handles it.
9. **Diff takes no focus.** After the second run the keys are with the data, and the changes scroll by the wheel or with their Scroll in focus.
10. **Two solid buttons while the confirm asks.** Questions keeps `Send back` solid under the Confirm, whose own `Send` is solid too, and the [guide](../guide.md) allows one on a screen. Questions has no way to draw its button quiet while something else has the keyboard. At 40 columns the questions are out of sight by then.

## Open questions

The owner's, each with what this page draws.

1. **Rows of two lines in List?** Drawn: one line. The pile reads better with the second one, and the message list of a mail program would need it too, but it changes a finished kind.
2. **The message under the report, or beside it?** Drawn: under it, over the whole width. The other way is a column of its own, which costs the report 26 cells and puts its notes under the paragraphs.
3. **Does the app open past the pile at 40?** Drawn: yes, on Noor's report, since the first thing to see should be the report and its picture.
4. **Does the menu bar go at 40?** Drawn: yes, for the row with the way back and the time.
5. **May a file fail for everybody?** Drawn: the third file of the first sending always does, so that every person who tries the demo meets Retry.
