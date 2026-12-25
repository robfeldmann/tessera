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

| Part     | 100 columns                                                    | 40 columns                                                                                      |
| -------- | -------------------------------------------------------------- | ----------------------------------------------------------------------------------------------- |
| top      | [MenuBar](../kinds/menubar.md) and a hairline                  | one row: back, the person and how the run went, the minutes left; F10 opens the menus           |
| pile     | a column of 23 cells beside the pages, on the desk only        | a screen of its own, in a [Scroll](../kinds/scroll.md); the app opens past it, on Noor's report |
| pages    | [Tabs](../kinds/tabs.md): Report, Run, Program, Data, Changes  | the same strip                                                                                  |
| run      | four parts in two rows and two columns                         | the parts one under the other in a Scroll                                                       |
| mark     | questions at the left; files and letter at the right           | three pages: Questions, Goes back, Letter                                                       |
| messages | the newest one under the report, or in the strip under the run | a strip on Run while something arrives; `w` opens them all                                      |
| dock     | a rule and the key legend, two rows; a Confirm takes both      | the same                                                                                        |

The wide layout needs 91 columns: 25 for the pile and its rule, and 66 in which the report keeps its notes beside the text. Under that width the app uses the narrow one.

Three pages show one kind over the whole page:

- **Program** is the newest `draw.py` that is here, in [Code](../kinds/code.md) with line numbers. Coming from a frame of the trace it shows the run that stopped, with the line of the frame marked and in view.
- **Data** is the whole of `harbours.json`, in [JSON](../kinds/json.md) with `open` at 1, so that each harbour is one line at first.
- **Changes** is the comparison of the two tries, in a [Diff](../kinds/diff.md) inside a Scroll. The tab is there once the second run is over.

## The desk

The report has the focus when the app opens, and the reading position is on its first word. Nothing is noted, answered or done yet.

```wireframe 100x30 id=desk-open-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
To mark  5             │  Report  Run ✘  Program  Data
Lab ends in 41 min     │ ━━━━━━━────────────────────────────────────────────────────────────────────
                       │ Noor Lindqvist  ✘ stopped · 15:06   ▐report.md▌ ▐draw.py▌ ▐harbour.png▌
▌ ✘ Noor Lindqvist     │ # Harbour Lights                                                          █
  ✔ Caleb Osei         │                                                                           █
  ✔ Ilse Marchetti     │   ▄▄▄       ▄ ▄      ▄▄███▄▄                                              █
  ◷ Dev Aranda         │   ███ █ █ █ █ █                                                           █
  ✔ Tove Brandt        │   ███       ▀ ▀       ▄▄██▄▄                                              █
  ▸ Returned  4        │   ███                                                                     █
  Not in yet  3        │ █████████▄▄█▀▀███▄▄█▀▀███▄▄█                                              █
                       │ ███████▄▄█▀▀███▄▄█▀▀███▄▄█▀▀                                              █
Before you return it   │ █████████████▄▄█▀▀███▄▄█▀▀██                                              █
▾ Read  0/2            │                                                                           █
  ◐ Report             │ Gull Quay at high tide, drawn by my program.                              █
  ○ Margin note        │                                                                           █
▾ Run  0/2             │ ## What it does                                                           █
  ⚠ Run draw.py        │                                                                           █
    Stops after 3 of 5 │ It reads the list of harbours and paints each                             │
  ○ Second try         │ one at night: sky, lamp, then water. My                                   │
▾ Decide  0/2          │ program works for every harbour in the                                    │
  ○ Four questions     │ file. The tide sets how high the water is.                                │
  ○ Send it back       │                                                                           │
                       ├────────────────────────────────────────────────────────────────────────────
                       │ ▐NL▌ Noor Lindqvist  15:12
                       │      Is the dark one a trick?
                       │       Write to Noor…
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓←→ move · ⇧←/⇧→ select · ⏎ note · F10 menus · [/] view · ⇥ next part · m mark · ? all
```

```text
Callouts (100x30, 0-based):
1. r4 c43-c49 Header -- what the mark in the pile means, and when that run was
2. r14 c2-c10 Checklist -- nothing is done yet
3. r5 c27-c33 Reading position -- the first word; the Doc has the focus
4. r29 c0-c86 Key legend -- the report's keys, then F10, the tabs' and the app's own; `[/] view` turns to Run, where the newest run stopped
```

### Writing a note

Shift and an arrow select the words, and Enter opens the note beside them. Letters go into the note, so the legend loses every letter key until the note is saved or given up.

```wireframe 100x30 id=desk-note-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
To mark  5             │  Report  Run ✘  Program  Data
Lab ends in 41 min     │ ━━━━━━━────────────────────────────────────────────────────────────────────
                       │ Noor Lindqvist  ✘ stopped · 15:06   ▐report.md▌ ▐draw.py▌ ▐harbour.png▌
▌ ✘ Noor Lindqvist     │ # Harbour Lights                                                          █
  ✔ Caleb Osei         │                                                                           █
  ✔ Ilse Marchetti     │   ▄▄▄       ▄ ▄      ▄▄███▄▄                                              █
  ◷ Dev Aranda         │   ███ █ █ █ █ █                                                           █
  ✔ Tove Brandt        │   ███       ▀ ▀       ▄▄██▄▄                                              █
  ▸ Returned  4        │   ███                                                                     █
  Not in yet  3        │ █████████▄▄█▀▀███▄▄█▀▀███▄▄█                                              █
                       │ ███████▄▄█▀▀███▄▄█▀▀███▄▄█▀▀                                              █
Before you return it   │ █████████████▄▄█▀▀███▄▄█▀▀██                                              █
▾ Read  0/2            │                                                                           █
  ◐ Report             │ Gull Quay at high tide, drawn by my program.                              █
  ○ Margin note        │                                                                           █
▾ Run  0/2             │ ## What it does                                                           █
  ⚠ Run draw.py        │                                                                           █
    Stops after 3 of 5 │ It reads the list of harbours and paints each                             │
  ○ Second try         │ one at night: sky, lamp, then water. My        │ [1] Did you try Skerry   │
▾ Decide  0/2          │ program works for every harbour in the         │     Point? It st         │
  ○ Four questions     │ file. The tide sets how high the water is.     │ ▐Save  ⏎▌                │
  ○ Send it back       │                                                                           │
                       ├────────────────────────────────────────────────────────────────────────────
                       │ ▐NL▌ Noor Lindqvist  15:12
                       │      Is the dark one a trick?
                       │       Write to Noor…
────────────────────────────────────────────────────────────────────────────────────────────────────
⏎ save · ⌃j new line · esc give up · F10 menus
```

```text
Callouts (100x30, 0-based):
1. r20 c62-c63 Words -- selected, in `selection.fill`; the note is about them
2. r21 c78-c89 Note field -- grows as it is written
3. r22 c75-c78 Save -- the one solid button
4. r29 c0-c45 Key legend -- the note's keys and F10 alone, since letters go into the note
```

### After the note

The words keep a line under them, and both steps of Read are ticked.

```wireframe 100x30 id=desk-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
To mark  5             │  Report  Run ✘  Program  Data
Lab ends in 41 min     │ ━━━━━━━────────────────────────────────────────────────────────────────────
                       │ Noor Lindqvist  ✘ stopped · 15:06   ▐report.md▌ ▐draw.py▌ ▐harbour.png▌
▌ ✘ Noor Lindqvist     │ # Harbour Lights                                                          █
  ✔ Caleb Osei         │                                                                           █
  ✔ Ilse Marchetti     │   ▄▄▄       ▄ ▄      ▄▄███▄▄                                              █
  ◷ Dev Aranda         │   ███ █ █ █ █ █                                                           █
  ✔ Tove Brandt        │   ███       ▀ ▀       ▄▄██▄▄                                              █
  ▸ Returned  4        │   ███                                                                     █
  Not in yet  3        │ █████████▄▄█▀▀███▄▄█▀▀███▄▄█                                              █
                       │ ███████▄▄█▀▀███▄▄█▀▀███▄▄█▀▀                                              █
Before you return it   │ █████████████▄▄█▀▀███▄▄█▀▀██                                              █
▸ Read  ✔ 2/2          │                                                                           █
▾ Run  0/2             │ Gull Quay at high tide, drawn by my program.                              █
  ⚠ Run draw.py        │                                                                           █
    Stops after 3 of 5 │ ## What it does                                                           █
  ○ Second try         │                                                                           █
▾ Decide  0/2          │ It reads the list of harbours and paints each                             │
  ○ Four questions     │ one at night: sky, lamp, then water. My        │ [1] Did you try Skerry   │
  ○ Send it back       │ program works for every harbour in the         │     Point? It stops      │
                       │ file.[1] The tide sets how high the water is.  │     there.               │
                       │                                                                           │
                       ├────────────────────────────────────────────────────────────────────────────
                       │ ▐NL▌ Noor Lindqvist  15:12
                       │      Is the dark one a trick?
                       │       Write to Noor…
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓←→ move · ⇧←/⇧→ select · ⏎ note · F10 menus · [/] view · ⇥ next part · m mark · ? all
```

```text
Callouts (100x30, 0-based):
1. r0 c1-c12 Menu bar -- the first title is the app's own menu
2. r4 c25-c38 Pile -- a List of the people to mark; its mark says how the run went
3. r10 c4-c11 Returned -- the last row of the list; Enter or a click unfolds the names
4. r11 c2-c11 Not in yet -- plain text, since there is nothing to open
5. r14 c2-c12 Checklist -- what is left for this person; the program sets every step
6. r2 c26-c31 Pages -- Tabs; `Run` carries the mark of the newest run
7. r4 c62-c70 Files -- Attachment as pills
8. r22 c34-c41 Reading position -- on `The`; the Doc has the focus
9. r20 c74-c95 Note -- in the Doc's own margin
10. r26 c30-c53 Newest message -- Message
11. r27 c31-c44 Answer -- an Input
12. r29 c0-c4 Key legend
```

```text
── chars ──
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
To mark  5             │  Report  Run ✘  Program  Data
Lab ends in 41 min     │ ━━━━━━━────────────────────────────────────────────────────────────────────
                       │ Noor Lindqvist  ✘ stopped · 15:06   ▐report.md▌ ▐draw.py▌ ▐harbour.png▌
▌ ✘ Noor Lindqvist     │ # Harbour Lights                                                          █
  ✔ Caleb Osei         │                                                                           █
  ✔ Ilse Marchetti     │   ▄▄▄       ▄ ▄      ▄▄███▄▄                                              █
  ◷ Dev Aranda         │   ███ █ █ █ █ █                                                           █
  ✔ Tove Brandt        │   ███       ▀ ▀       ▄▄██▄▄                                              █
  ▸ Returned  4        │   ███                                                                     █
  Not in yet  3        │ █████████▄▄█▀▀███▄▄█▀▀███▄▄█                                              █
                       │ ███████▄▄█▀▀███▄▄█▀▀███▄▄█▀▀                                              █
Before you return it   │ █████████████▄▄█▀▀███▄▄█▀▀██                                              █
▸ Read  ✔ 2/2          │                                                                           █
▾ Run  0/2             │ Gull Quay at high tide, drawn by my program.                              █
  ⚠ Run draw.py        │                                                                           █
    Stops after 3 of 5 │ ## What it does                                                           █
  ○ Second try         │                                                                           █
▾ Decide  0/2          │ It reads the list of harbours and paints each                             │
  ○ Four questions     │ one at night: sky, lamp, then water. My        │ [1] Did you try Skerry   │
  ○ Send it back       │ program works for every harbour in the         │     Point? It stops      │
                       │ file.[1] The tide sets how high the water is.  │     there.               │
                       │                                                                           │
                       ├────────────────────────────────────────────────────────────────────────────
                       │ ▐NL▌ Noor Lindqvist  15:12
                       │      Is the dark one a trick?
                       │       Write to Noor…
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓←→ move · ⇧←/⇧→ select · ⏎ note · F10 menus · [/] view · ⇥ next part · m mark · ? all
── style ──
.ssssss.sssss..ssss..ssss..ssss..ssss
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
bb.bbbb..s.............r..bbbbbb..sss.e..sssssss..ssss
sss.ssss.ss.ss.sss.....r.aaaaaaarrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
.......................r.bbbb.bbbbbbbbb..e.sssssss.s.sssss...cBBBBBBBBBc.cBBBBBBBc.cBBBBBBBBBBBc
ji__iiiiiiiiiiiiiijjjjjr.s.AAAAAAA.AAAAAA..........................................................a
..g.ppppp.pppp.........r...........................................................................a
..g.pppp.ppppppppp.....r...ppp.......p.p......ppppppp..............................................a
..n.ppp.pppppp.........r...ppp.p.p.p.p.p...........................................................a
..g.pppp.pppppp........r...ppp.......p.p.......pppppp..............................................a
..s.pppppppp..s........r...ppp.....................................................................a
..sss.ss.sss..s........r.pppppppppppppppppppppppppppp..............................................a
.......................r.pppppppppppppppppppppppppppp..............................................a
bbbbbb.bbb.bbbbbb.bb...r.pppppppppppppppppppppppppppp..............................................a
s.bbbb..g.sss..........r...........................................................................a
s.bbb..sss.............r.pppp.pppp.pp.pppp.ppppp.ppppp.pp.pp.pppppppp..............................a
..w.ppp.ppppppp........r...........................................................................a
....wwwww.wwwww.w.ww.w.r.ss.AAAA.AA.AAAA...........................................................a
..s.pppppp.ppp.........r...........................................................................a
s.bbbbbb..sss..........r.pp.ppppp.ppp.pppp.pp.pppppppp.ppp.pppppp.pppp.............................r
..s.pppp.ppppppppp.....r.ppp.pp.pppppp.pppp.ppppp.pppp.pppppp.UU........a.aaa.sss.sss.sss.ssssss...r
..s.pppp.pp.pppp.......r.UUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUU.........a.....ssssss.ss.sssss......r
.......................r.UUUUUaaa.YYY.pppp.pppp.ppp.pppp.ppp.ppppp.ppp..a.....ssssss...............r
.......................r...........................................................................r
.......................rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
.......................r.VvvV.bbbb.bbbbbbbbb..sssss
.......................r......pp.ppp.pppp.ppp.p.pppppp
.......................r......kkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkk
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
OOOO.ssss.r.OOOOO.ssssss.r.O.ssss.r.OOO.sssss.r.OOO.ssss.r.O.ssss.ssss.r.O.ssss.r.O.sss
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

### Someone already returned

Enter on Returned unfolds the names. Choosing one shows the report and the mark, to read and nothing else. The pile has the focus here. With the cursor on Returned itself the page has the names and their marks, as under [Nobody left](#nobody-left), below `5 still to mark` in the place of the tick and the two lines.

```wireframe 100x30 id=desk-returned-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
To mark  5             │ Amara Whitlock  returned · Merit · 15:01
Lab ends in 41 min     │ ───────────────────────────────────────────────────────────────────────────
                       │
  ✘ Noor Lindqvist     │ # Harbour Lights
  ✔ Caleb Osei         │
  ✔ Ilse Marchetti     │ My water moves up one row for every half metre of tide. I checked
  ◷ Dev Aranda         │ it with a ruler on the screen. The lamp was easy, the clouds were
  ✔ Tove Brandt        │ not.
  ▾ Returned  4        │
▌   Amara Whitlock     │
    Jonas Pell         │
    Priya Sandoval     │
    Bram Kessel        │
  Not in yet  3        │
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
                       │
                       │
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓ move · ⏎ open · F10 menus · n next to mark · b brief · ? all · q quit
```

```text
Callouts (100x30, 0-based):
1. r10 c4-c11 Returned -- unfolded; the names are rows of the same List
2. r2 c25-c38 Row -- chosen, and the page shows the person at once
3. r2 c41-c56 Header -- the mark she got
4. r5 c25-c40 Report -- a Doc without `comment`: it takes no focus, so the pile keeps it; there are no tabs, no message and no checklist
```

### Nobody left

```wireframe 100x30 id=desk-empty-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
To mark  0             │
Lab ends in 12 min     │
                       │
  Nobody is waiting    │
▌ ▸ Returned  9        │
  Not in yet  3        │
                       │                                      ✔
                       │
                       │                      Everything that came in is marked
                       │                    Three people have not handed in yet.
                       │
                       │                          Amara Whitlock   Merit
                       │                          Jonas Pell       Pass
                       │                          Priya Sandoval   Merit
                       │                          Bram Kessel      Not yet
                       │                          Noor Lindqvist   Pass
                       │                          Caleb Osei       Merit
                       │                          Ilse Marchetti   Merit
                       │                          Tove Brandt      Pass
                       │                          Dev Aranda       Not yet
                       │
                       │
                       │
                       │
                       │
                       │
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓ move · ⏎ open · F10 menus · b brief · ? all · q quit
```

```text
Callouts (100x30, 0-based):
1. r5 c2-c18 Pile -- plain text over the last row of the list
2. r6 c4-c11 Returned -- the only row of the list; it has the focus
3. r10 c46-c78 Page -- Empty, without a button, since there is nothing to do
4. r13 c50-c63 Names -- text, in the order they were returned, each with the mark
```

### The desk at 40

The report has the focus. Notes stand under the paragraph they are about.

```wireframe 40x20 id=desk-40
‹ To mark esc Noor · ✘ stopped    41 min
 Report  Run ✘  Program  Data
━━━━━━━─────────────────────────────────
# Harbour Lights                       █
                                       █
  ▄▄▄       ▄ ▄      ▄▄███▄▄           █
  ███ █ █ █ █ █                        █
  ███       ▀ ▀       ▄▄██▄▄           █
  ███                                  █
█████████▄▄█▀▀███▄▄█▀▀███▄▄█           █
███████▄▄█▀▀███▄▄█▀▀███▄▄█▀▀           █
█████████████▄▄█▀▀███▄▄█▀▀██           │
                                       │
Gull Quay at high tide, drawn by my    │
program.                               │
                                       │
## What it does                        │
                                       │
────────────────────────────────────────
↑↓←→ move · [/] view · m mark · ? all
```

```text
Callouts (40x20, 0-based):
1. r0 c0-c12 Back -- to the pile, which is a screen of its own at this width
2. r0 c23-c29 Header -- what the mark means
3. r0 c34-c39 Time -- until the lab ends
4. r3 c2-c8 Reading position -- the first word in view
```

```text
── chars ──
‹ To mark esc Noor · ✘ stopped    41 min
 Report  Run ✘  Program  Data
━━━━━━━─────────────────────────────────
# Harbour Lights                       █
                                       █
  ▄▄▄       ▄ ▄      ▄▄███▄▄           █
  ███ █ █ █ █ █                        █
  ███       ▀ ▀       ▄▄██▄▄           █
  ███                                  █
█████████▄▄█▀▀███▄▄█▀▀███▄▄█           █
███████▄▄█▀▀███▄▄█▀▀███▄▄█▀▀           █
█████████████▄▄█▀▀███▄▄█▀▀██           │
                                       │
Gull Quay at high tide, drawn by my    │
program.                               │
                                       │
## What it does                        │
                                       │
────────────────────────────────────────
↑↓←→ move · [/] view · m mark · ? all
── style ──
s.ss.ssss.sss.bbbb.s.e.sssssss....ss.sss
.bbbbbb..sss.e..sssssss..ssss
aaaaaaarrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
s.YYYYYYY.AAAAAA.......................a
.......................................a
..ppp.......p.p......ppppppp...........a
..ppp.p.p.p.p.p........................a
..ppp.......p.p.......pppppp...........a
..ppp..................................a
pppppppppppppppppppppppppppp...........a
pppppppppppppppppppppppppppp...........a
pppppppppppppppppppppppppppp...........r
.......................................r
pppp.pppp.pp.pppp.ppppp.ppppp.pp.pp....r
pppppppp...............................r
.......................................r
ss.AAAA.AA.AAAA........................r
.......................................r
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
OOOO.ssss.r.OOO.ssss.r.O.ssss.r.O.sss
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
‹ To mark esc Noor · ✘ stopped    41 min
 Report  Run ✘  Program  Data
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
⏎ save · ⌃j new line · esc give up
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
  ▸ Returned  4
  Not in yet  3

Before you return Noor's
▸ Read  ✔ 2/2
▸ Run  0/2
▸ Decide  0/2


────────────────────────────────────────
↑↓ move · ⏎ open · b brief · ? all
```

```text
Callouts (40x20, 0-based):
1. r4 c4-c17 Pile -- with the room to say in words how the run went
2. r9 c4-c11 Returned -- Enter unfolds the names under it, each with the mark it got
3. r13 c2-c12 Checklist -- the same three phases, folded
```

At this width the app passes `collapsed(true)` for Run and Decide, so the pile keeps its page. A checklist left to itself keeps a phase open until its steps are finished.

```wireframe 40x20 id=desk-returned-40
‹ To mark esc Amara · Merit       41 min


# Harbour Lights

My water moves up one row for every half
metre of tide. I checked it with a ruler
on the screen. The lamp was easy, the
clouds were not.









────────────────────────────────────────
b brief · esc to mark · ? all
```

```text
Callouts (40x20, 0-based):
1. r0 c22-c26 Header -- the mark she got
2. r5 c0-c7 Report -- a Doc without `comment`; nothing here takes the focus
```

```wireframe 40x20 id=desk-empty-40
Second Draft          Lab ends in 12 min

To mark  0

  Nobody is waiting
▌ ▸ Returned  9
  Not in yet  3



                   ✔

   Everything that came in is marked
  Three people have not handed in yet.




────────────────────────────────────────
↑↓ move · ⏎ open · b brief · ? all
```

```text
Callouts (40x20, 0-based):
1. r4 c2-c18 Pile -- plain text over the last row of the list
```

## The run

The trace has the focus when the page opens. The harbour that stopped the program is already in view beside it.

```wireframe 100x30 id=run-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
 Report  Run ✘  Program  Data
────────━━━━━━──────────────────────────────────────────────────────────────────────────────────────
What it printed  run 1 · 15:06                      │ What it drew  picture 4 of 5
Reading harbours.json: 5 harbours                   │   ▄▄▄    ▄              ▄▄
✓ Gull Quay      green lamp tide 3.1 m              │   █ █             ▀    ██
✓ Old Mole       red lamp   tide 2.4 m              │   ███        ▀          ▀▀    no lamp and no
✓ Fennick        white lamp tide 0.9 m              │   ███               ▀     ▄   water: it
✗ Skerry Point                                      │ ██████▄                       stopped here
TypeError: 'NoneType' object is not subscriptable   │ ███████▄▄
Stopped after 3 of 5 pictures                       │ ██████████
────────────────────────────────────────────────────┼───────────────────────────────────────────────
╭─ ✘ TypeError ─────────────────────── ▐Copy  c▌ ─╮ │ What it was given  harbour 4 of 5
│ 'NoneType' object is not subscriptable          │ │ ▌   name     "Skerry Point"
│                                                 │ │     weather  "clear"
│▌ main                                draw.py:23 │ │     lamp     null
│      21  for harbour in harbours:               │ │     tide     1.7
│      22      sky(harbour["weather"])            │ │     boats    ["Petrel", "Fulmar"]
│    ▌ 23      lamp(harbour["lamp"]["colour"])    │ │
│      24      water(harbour["tide"])             │ │
│      25      save(harbour["name"])              │ │
│  <module>                            draw.py:31 │ │
╰─────────────────────────────────────────────────╯ │
────────────────────────────────────────────────────┴───────────────────────────────────────────────
From the brief: One harbour has no lamp. Your program should still draw it.

▐Ask for a second try  a▌
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓ move · ⏎ open · F10 menus · [/] view · ⇥ next part · w write · b brief · esc report · ? all
```

```text
Callouts (100x30, 0-based):
1. r4 c0-c14 Printed -- Ansi, with the program's own colours
2. r4 c54-c65 Drew -- Image: the sky, the rock and the empty lantern
3. r9 c84-c95 Why it ends there -- plain text beside the picture
4. r13 c5-c13 Why it stopped -- StackTrace in its ring, which is its title; it has the focus
5. r13 c54-c70 Given -- JSON with the one harbour the program stopped at; the whole file is on Data
6. r25 c0-c14 Brief -- the sentence that settles who is right
7. r27 c1-c20 Ask -- the one solid button of the screen
```

```text
── chars ──
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
 Report  Run ✘  Program  Data
────────━━━━━━──────────────────────────────────────────────────────────────────────────────────────
What it printed  run 1 · 15:06                      │ What it drew  picture 4 of 5
Reading harbours.json: 5 harbours                   │   ▄▄▄    ▄              ▄▄
✓ Gull Quay      green lamp tide 3.1 m              │   █ █             ▀    ██
✓ Old Mole       red lamp   tide 2.4 m              │   ███        ▀          ▀▀    no lamp and no
✓ Fennick        white lamp tide 0.9 m              │   ███               ▀     ▄   water: it
✗ Skerry Point                                      │ ██████▄                       stopped here
TypeError: 'NoneType' object is not subscriptable   │ ███████▄▄
Stopped after 3 of 5 pictures                       │ ██████████
────────────────────────────────────────────────────┼───────────────────────────────────────────────
╭─ ✘ TypeError ─────────────────────── ▐Copy  c▌ ─╮ │ What it was given  harbour 4 of 5
│ 'NoneType' object is not subscriptable          │ │ ▌   name     "Skerry Point"
│                                                 │ │     weather  "clear"
│▌ main                                draw.py:23 │ │     lamp     null
│      21  for harbour in harbours:               │ │     tide     1.7
│      22      sky(harbour["weather"])            │ │     boats    ["Petrel", "Fulmar"]
│    ▌ 23      lamp(harbour["lamp"]["colour"])    │ │
│      24      water(harbour["tide"])             │ │
│      25      save(harbour["name"])              │ │
│  <module>                            draw.py:31 │ │
╰─────────────────────────────────────────────────╯ │
────────────────────────────────────────────────────┴───────────────────────────────────────────────
From the brief: One harbour has no lamp. Your program should still draw it.

▐Ask for a second try  a▌
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓ move · ⏎ open · F10 menus · [/] view · ⇥ next part · w write · b brief · esc report · ? all
── style ──
.ssssss.sssss..ssss..ssss..ssss..ssss
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
.ssssss..bbb.e..sssssss..ssss
rrrrrrrraaaaaarrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
bbbb.bb.bbbbbbb..sss.s.s.sssss......................r.bbbb.bb.bbbb..sssssss.s.ss.s
ppppppp.pppppppppppppp.p.pppppppp...................r...ppp....p..............pp
g.pppp.pppp......ggggg.pppp.pppp.ppp.p..............r...p.p.............p....pp
g.ppp.pppp.......eee.pppp...pppp.ppp.p..............r...ppp........p..........pp....ss.ssss.sss.ss
g.ppppppp........ppppp.pppp.pppp.ppp.p..............r...ppp...............p.....p...ssssss.ss
e.pppppp.ppppp......................................r.ppppppp.......................sssssss.ssss
eeeeeeeeee.eeeeeeeeee.eeeeee.ee.eee.eeeeeeeeeeeee...r.ppppppppp
bbbbbbb.bbbbb.b.bb.b.bbbbbbbb.......................r.pppppppppp
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
rr.e.EEEEEEEEE.rrrrrrrrrrrrrrrrrrrrrrr.cBBBBBBBc.rr.r.bbbb.bb.bbb.bbbbb..sssssss.s.ss.s
r.pppppppppp.pppppp.pp.ppp.ppppppppppppp..........r.r.jiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiii
r.................................................r.r.....ppppppp..qqqqqqq
rMLLLLLllllllllllllllllllllllllllllllllmmmmmmmLLLLr.r.....pppp.....1111
r......ss..KKK.ooooooo.KK.ooooooooP...............r.r.....pppp.....111
r......ss......yyyPoooooooPqqqqqqqqqPP............r.r.....ppppp....PqqqqqqqqP.qqqqqqqqP
r....z.NNZZZZZZZZZZRZZZZZZZRQQQQQQRRQQQQQQQQRRZZZZr.r
r......ss......yyyyyPoooooooPqqqqqqPP.............r.r
r......ss......yyyyPoooooooPqqqqqqPP..............r.r
r..pppppppp............................sssssssbbb.r.r
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr.r
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
ssss.sss.ssssss.ppp.ppppppp.ppp.pp.ppppp.pppp.ppppppp.pppppp.ppppp.pppp.ppp
.
GSSSSSSSSSSSSSSSSSSSSSSSG
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
OO.ssss.r.O.ssss.r.OOO.sssss.r.OOO.ssss.r.O.ssss.ssss.r.O.sssss.r.O.sssss.r.OOO.ssssss.r.O.sss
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
j  fg=secondary bg=selection.inactive -- the bar or the file of the chosen row without the focus
i  fg=primary bg=selection.inactive -- the chosen row without the focus
q  fg=syntax.string -- a string
M  fg=accent bg=selection.fill -- the bar of the chosen row
L  fg=primary bg=selection.fill bold -- the name in the chosen row
l  fg=primary bg=selection.fill -- the chosen row
m  fg=secondary bg=selection.fill -- quiet text in the chosen row
1  fg=syntax.constant -- a number or null
K  fg=syntax.keyword -- a keyword
o  fg=syntax.plain -- code
P  fg=syntax.punctuation -- punctuation
y  fg=syntax.function -- a function name
z  fg=error bg=faint(error) -- the bar of the line that failed
N  fg=error bg=faint(error) bold -- the number of the line that failed
Z  fg=syntax.plain bg=faint(error) -- the line that failed
R  fg=syntax.punctuation bg=faint(error) -- punctuation on the line that failed
Q  fg=syntax.string bg=faint(error) -- a string on the line that failed
G  fg=accent -- the caps of the solid button
S  fg=contrast bg=accent bold -- the label of the solid button
O  fg=secondary bold -- a key in the legend
```

### Asking for a second try

`a` puts the drafted message in the field, with the caret at its end. `w` opens the same field with the draft that was kept, or empty. Enter sends the text and Esc keeps it for later; both give the focus back to the view that had it.

```wireframe 100x30 id=run-draft-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
 Report  Run ✘  Program  Data
────────━━━━━━──────────────────────────────────────────────────────────────────────────────────────
What it printed  run 1 · 15:06                      │ What it drew  picture 4 of 5
Reading harbours.json: 5 harbours                   │   ▄▄▄    ▄              ▄▄
✓ Gull Quay      green lamp tide 3.1 m              │   █ █             ▀    ██
✓ Old Mole       red lamp   tide 2.4 m              │   ███        ▀          ▀▀    no lamp and no
✓ Fennick        white lamp tide 0.9 m              │   ███               ▀     ▄   water: it
✗ Skerry Point                                      │ ██████▄                       stopped here
TypeError: 'NoneType' object is not subscriptable   │ ███████▄▄
Stopped after 3 of 5 pictures                       │ ██████████
────────────────────────────────────────────────────┼───────────────────────────────────────────────
╭─ ✘ TypeError ─────────────────────── ▐Copy  c▌ ─╮ │ What it was given  harbour 4 of 5
│ 'NoneType' object is not subscriptable          │ │ ▌   name     "Skerry Point"
│                                                 │ │     weather  "clear"
│▌ main                                draw.py:23 │ │     lamp     null
│      21  for harbour in harbours:               │ │     tide     1.7
│      22      sky(harbour["weather"])            │ │     boats    ["Petrel", "Fulmar"]
│    ▌ 23      lamp(harbour["lamp"]["colour"])    │ │
│      24      water(harbour["tide"])             │ │
│      25      save(harbour["name"])              │ │
│  <module>                            draw.py:31 │ │
╰─────────────────────────────────────────────────╯ │
────────────────────────────────────────────────────┴───────────────────────────────────────────────
From the brief: One harbour has no lamp. Your program should still draw it.
To Noor
▌Look at Skerry Point in harbours.json. What is its lamp? Have another go, there is time.          ▐
────────────────────────────────────────────────────────────────────────────────────────────────────
⏎ submit · F10 menus · [/] view · esc keep for later
```

```text
Callouts (100x30, 0-based):
1. r26 c0-c6 Field -- in the place of the button, with the drafted message in it
2. r27 c1-c20 Draft -- text like any other: the teacher can change it before sending; the caret is at its end
3. r29 c0-c51 Key legend -- the field's keys, F10 and the tabs', since letters go into the field
```

For the next 4 s the strip shows the teacher's own message and, in the third row, the [Spinner](../kinds/spinner.md) with `Noor is reading it`. Then the answer takes the place of the message, and the third row is empty until the upload begins, 2 s later.

### The second try arrives

The strip changes to the answer and the file. Nothing above it moves, and the focus stays where it is.

```wireframe 100x30 id=run-arriving-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
 Report  Run ✘  Program  Data
────────━━━━━━──────────────────────────────────────────────────────────────────────────────────────
What it printed  run 1 · 15:06                      │ What it drew  picture 4 of 5
Reading harbours.json: 5 harbours                   │   ▄▄▄    ▄              ▄▄
✓ Gull Quay      green lamp tide 3.1 m              │   █ █             ▀    ██
✓ Old Mole       red lamp   tide 2.4 m              │   ███        ▀          ▀▀    no lamp and no
✓ Fennick        white lamp tide 0.9 m              │   ███               ▀     ▄   water: it
✗ Skerry Point                                      │ ██████▄                       stopped here
TypeError: 'NoneType' object is not subscriptable   │ ███████▄▄
Stopped after 3 of 5 pictures                       │ ██████████
────────────────────────────────────────────────────┼───────────────────────────────────────────────
╭─ ✘ TypeError ─────────────────────── ▐Copy  c▌ ─╮ │ What it was given  harbour 4 of 5
│ 'NoneType' object is not subscriptable          │ │ ▌   name     "Skerry Point"
│                                                 │ │     weather  "clear"
│▌ main                                draw.py:23 │ │     lamp     null
│      21  for harbour in harbours:               │ │     tide     1.7
│      22      sky(harbour["weather"])            │ │     boats    ["Petrel", "Fulmar"]
│    ▌ 23      lamp(harbour["lamp"]["colour"])    │ │
│      24      water(harbour["tide"])             │ │
│      25      save(harbour["name"])              │ │
│  <module>                            draw.py:31 │ │
╰─────────────────────────────────────────────────╯ │
────────────────────────────────────────────────────┴───────────────────────────────────────────────
▐NL▌ Noor Lindqvist  15:21
     It says null! So there is no colour to ask for. One moment.
 PY    draw.py  Uploading · 60%  ███████░░░░░
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓ move · ⏎ open · F10 menus · [/] view · ⇥ next part · w write · b brief · esc report · ? all
```

```text
Callouts (100x30, 0-based):
1. r25 c5-c18 Reply -- Message, in the place of the brief and the button
2. r27 c16-c30 Second try -- Attachment; the bar is full 10 s after the request
```

```wireframe 100x30 id=run-here-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
 Report  Run ✘  Program  Data
────────━━━━━━──────────────────────────────────────────────────────────────────────────────────────
What it printed  run 1 · 15:06                      │ What it drew  picture 4 of 5
Reading harbours.json: 5 harbours                   │   ▄▄▄    ▄              ▄▄
✓ Gull Quay      green lamp tide 3.1 m              │   █ █             ▀    ██
✓ Old Mole       red lamp   tide 2.4 m              │   ███        ▀          ▀▀    no lamp and no
✓ Fennick        white lamp tide 0.9 m              │   ███               ▀     ▄   water: it
✗ Skerry Point                                      │ ██████▄                       stopped here
TypeError: 'NoneType' object is not subscriptable   │ ███████▄▄
Stopped after 3 of 5 pictures                       │ ██████████
────────────────────────────────────────────────────┼───────────────────────────────────────────────
╭─ ✘ TypeError ─────────────────────── ▐Copy  c▌ ─╮ │ What it was given  harbour 4 of 5
│ 'NoneType' object is not subscriptable          │ │ ▌   name     "Skerry Point"
│                                                 │ │     weather  "clear"
│▌ main                                draw.py:23 │ │     lamp     null
│      21  for harbour in harbours:               │ │     tide     1.7
│      22      sky(harbour["weather"])            │ │     boats    ["Petrel", "Fulmar"]
│    ▌ 23      lamp(harbour["lamp"]["colour"])    │ │
│      24      water(harbour["tide"])             │ │
│      25      save(harbour["name"])              │ │
│  <module>                            draw.py:31 │ │
╰─────────────────────────────────────────────────╯ │
────────────────────────────────────────────────────┴───────────────────────────────────────────────
▐NL▌ Noor Lindqvist  15:21
     It says null! So there is no colour to ask for. One moment.
 PY    draw.py  ✔ Here   ▐Run the second try  r▌
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓ move · ⏎ open · F10 menus · [/] view · ⇥ next part · w write · b brief · esc report · ? all
```

```text
Callouts (100x30, 0-based):
1. r27 c7-c16 Second try -- Attachment with `done`
2. r27 c26-c43 Next step -- the solid button of this state
```

### After the second run

`r` empties "What it printed", and the lines come in one by one, with a spinner beside the title until the last. The other parts wait, and the strip keeps the answer and the file, without the button. Then the new picture shows, the changes take the place of the trace, and the strip offers the next step.

The changes take no focus. If the trace or the button had it, "What it was given" has it now, and Shift-J and Shift-K page the changes from anywhere on Run.

```wireframe 100x30 id=run-second-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
 Report  Run ✔  Program  Data  Changes
────────━━━━━━──────────────────────────────────────────────────────────────────────────────────────
What it printed  run 2 · 15:22                      │ What it drew  picture 4 of 5
Reading harbours.json: 5 harbours                   │   ▄▄▄    ▄              ▄▄
✓ Gull Quay      green lamp tide 3.1 m              │   █ █             ▀    ██
✓ Old Mole       red lamp   tide 2.4 m              │   ███        ▀          ▀▀
✓ Fennick        white lamp tide 0.9 m              │   ███               ▀     ▄
✓ Skerry Point   no lamp    tide 1.7 m              │ ██████▄
✓ Tarn Landing   amber lamp tide 2.0 m              │ ███████▄▄▄  ▄▄▄▄▄▄  ▄▄▄▄▄▄
Drew 5 pictures                                     │ █████████████▄▄█▀▀███▄▄█▀▀██
────────────────────────────────────────────────────┼───────────────────────────────────────────────
What changed  first try to second try               │ What it was given  harbour 4 of 5
 8 │  def lamp(colour):                          █  │ ▌   name     "Skerry Point"
 9 -      for step in range(5):                  █  │     weather  "clear"
10 -          glow(colour, 5 - step)             █  │     lamp     null
 9 +      for step in range(8):                  █  │     tide     1.7
10 +          glow(colour, 8 - step)             █  │     boats    ["Petrel", "Fulmar"]
   … 10 unchanged lines · main()                 █  │
21 │      for harbour in harbours:               █  │
22 │          sky(harbour["weather"])            █  │
23 -          lamp(harbour["lamp"]["colour"])    │  │
23 +          if harbour["lamp"]:                │  │
────────────────────────────────────────────────────┴───────────────────────────────────────────────
Every harbour is drawn, and the lamps fade in eight steps.

▐Mark and return  m▌
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓ move · ←→ open · F10 menus · [/] view · J changes ↓ · K changes ↑ · esc report · ? all
```

```text
Callouts (100x30, 0-based):
1. r2 c9-c13 Page -- the mark follows the newest run
2. r4 c54-c65 Drew -- the harbour with no lamp, dark under the moon
3. r13 c0-c11 Changes -- Diff in a Scroll, where the trace was; it takes no focus, and Shift-J and Shift-K page it
4. r14 c58-c61 Given -- has the focus from the trace
5. r27 c1-c15 Next step -- the solid button of this state
```

### A first run that ended

The programs of Caleb, Ilse and Tove drew everything, so there is no trace and nothing to compare.

```wireframe 100x30 id=run-ended-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
 Report  Run ✔  Data
────────━━━━━━──────────────────────────────────────────────────────────────────────────────────────
What it printed  run 1 · 15:08                      │ What it drew  picture 4 of 5
Reading harbours.json: 5 harbours                   │   ▄▄▄    ▄              ▄▄
✓ Gull Quay      green lamp tide 3.1 m              │   █ █             ▀    ██
✓ Old Mole       red lamp   tide 2.4 m              │   ███        ▀          ▀▀
✓ Fennick        white lamp tide 0.9 m              │   ███               ▀     ▄
✓ Skerry Point   no lamp    tide 1.7 m              │ ██████▄
✓ Tarn Landing   amber lamp tide 2.0 m              │ ███████▄▄▄  ▄▄▄▄▄▄  ▄▄▄▄▄▄
Drew 5 pictures                                     │ █████████████▄▄█▀▀███▄▄█▀▀██
                                                    ├───────────────────────────────────────────────
                                                    │ What it was given  harbour 4 of 5
                                                    │ ▌   name     "Skerry Point"
                                                    │     weather  "clear"
                                                    │     lamp     null
                                                    │     tide     1.7
                                                    │     boats    ["Petrel", "Fulmar"]
                                                    │
                                                    │
                                                    │
                                                    │
                                                    │
────────────────────────────────────────────────────┴───────────────────────────────────────────────
Every harbour is drawn.

▐Mark and return  m▌
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓ move · ←→ open · F10 menus · [/] view · ⇥ next part · w write · b brief · esc report · ? all
```

```text
Callouts (100x30, 0-based):
1. r2 c9-c13 Pages -- no Program and no Changes
2. r4 c0-c14 Printed -- has the whole left side, since there is no trace
3. r14 c58-c61 Given -- has the focus
4. r27 c1-c15 Next step -- the solid button of this state
```

### The run at 40

The trace has the focus and is first, since it is the question that the page answers. What the program was given, drew and printed follow in this order. Tab goes from the trace to the data and scrolls it into view; PgUp and PgDn scroll the page. The line "no lamp and no water: it stopped here" stands under the picture here.

```wireframe 40x20 id=run-40
‹ Report esc Noor · ✘ stopped     40 min
 Report  Run ✘  Program  Data
────────━━━━━━──────────────────────────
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
↑↓ move · [/] view · a ask again · ? all
```

```text
Callouts (40x20, 0-based):
1. r0 c0-c11 Back -- to the report
2. r3 c5-c13 Why it stopped -- the first of the four parts; under it come what it was given, what it drew and what it printed
3. r19 c21-c31 Next step -- in the legend, since the button of the wide screen has no room here
```

```text
── chars ──
‹ Report esc Noor · ✘ stopped     40 min
 Report  Run ✘  Program  Data
────────━━━━━━──────────────────────────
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
↑↓ move · [/] view · a ask again · ? all
── style ──
s.ssssss.sss.bbbb.s.e.sssssss.....ss.sss
.ssssss..bbb.e..sssssss..ssss
rrrrrrrraaaaaarrrrrrrrrrrrrrrrrrrrrrrrrr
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
OO.ssss.r.OOO.ssss.r.O.sss.sssss.r.O.sss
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

```wireframe 40x20 id=run-draft-40
‹ Report esc Noor · ✘ stopped     40 min
 Report  Run ✘  Program  Data
────────━━━━━━──────────────────────────
╭─ ✘ TypeError ────────── ▐Copy  c▌ ─╮ █
│ 'NoneType' object is not           │ █
│ subscriptable                      │ █
│                                    │ █
│▌ main                   draw.py:23 │ │
│    21      for harbour in          │ │
│                harbours:           │ │
│    22          sky(harbour[        │ │
│                  "weather"])       │ │
│  ▌ 23          lamp(harbour[       │ │
│  ▌               "lamp"][          │ │
│  ▌               "colour"])        │ │
────────────────────────────────────────
To Noor
▌lamp? Have another go, there is time. ▐
────────────────────────────────────────
⏎ submit · [/] view · esc keep for later
```

```text
Callouts (40x20, 0-based):
1. r16 c0-c6 Field -- the strip comes up from the dock
2. r17 c24-c37 Draft -- one line that scrolls sideways; the caret is at its end
```

```wireframe 40x20 id=run-arriving-40
‹ Report esc Noor · ◷ asked again 39 min
 Report  Run ✘  Program  Data
────────━━━━━━──────────────────────────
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
 PY    draw.py
       Uploading · 60%  ███████░░░░░
────────────────────────────────────────
↑↓ move · [/] view · esc report · ? all
```

```text
Callouts (40x20, 0-based):
1. r0 c20-c32 Header -- follows the work, as the row in the pile does
2. r13 c5-c18 Reply -- the strip comes when something arrives and stays on Run until `r`
3. r17 c7-c21 Second try -- the bar has a row of its own
```

```wireframe 40x20 id=run-here-40
‹ Report esc Noor · ◷ to run      39 min
 Report  Run ✘  Program  Data
────────━━━━━━──────────────────────────
╭─ ✘ TypeError ────────── ▐Copy  c▌ ─╮ █
│ 'NoneType' object is not           │ █
│ subscriptable                      │ █
│                                    │ │
│▌ main                   draw.py:23 │ │
│    21      for harbour in          │ │
│                harbours:           │ │
│    22          sky(harbour[        │ │
│                  "weather"])       │ │
│  ▌ 23          lamp(harbour[       │ │
────────────────────────────────────────
▐NL▌ Noor Lindqvist  15:21
     It says null! So there is no
     colour to ask for. One moment.
 PY    draw.py  ✔ Here
────────────────────────────────────────
↑↓ move · [/] view · r run it · ? all
```

```text
Callouts (40x20, 0-based):
1. r0 c20-c27 Header -- the file is here and has not run
2. r17 c7-c16 Second try -- Attachment with `done`
3. r19 c21-c28 Next step -- in the legend
```

`r` scrolls to "What it printed", and the strip goes. After the last line the page is a new Scroll, which starts at its top. A run that ended leaves out "What it was given" at this width, since Data has it too. So nothing on the page takes the focus, and the arrows scroll:

```wireframe 40x20 id=run-second-40
‹ Report esc Noor · ✔ ran         38 min
 Report  Run ✔  Program  Data  Changes
────────━━━━━━──────────────────────────
What it drew  picture 4 of 5           █
  ▄▄▄    ▄              ▄▄             █
  █ █             ▀    ██              █
  ███        ▀          ▀▀             █
  ███               ▀     ▄            █
██████▄                                █
███████▄▄▄  ▄▄▄▄▄▄  ▄▄▄▄▄▄             █
█████████████▄▄█▀▀███▄▄█▀▀██           │
                                       │
What changed  first try to second try  │
 8 │  def lamp(colour):                │
 9 -      for step in range(5):        │
10 -          glow(colour, 5 - step)   │
 9 +      for step in range(8):        │
10 +          glow(colour, 8 - step)   │
────────────────────────────────────────
[/] view · m mark · esc report · ? all
```

```text
Callouts (40x20, 0-based):
1. r0 c20-c24 Header -- follows the newest run
2. r3 c0-c11 Drew -- first now, since the picture is what the teacher waits for; what changed and what it printed follow
3. r19 c11-c16 Next step -- in the legend
```

A first run that ended has the same page without the changes:

```wireframe 40x20 id=run-ended-40
‹ Report esc Caleb · ✔ ran        41 min
 Report  Run ✔  Data
────────━━━━━━──────────────────────────
What it drew  picture 4 of 5           █
  ▄▄▄    ▄              ▄▄             █
  █ █             ▀    ██              █
  ███        ▀          ▀▀             █
  ███               ▀     ▄            █
██████▄                                █
███████▄▄▄  ▄▄▄▄▄▄  ▄▄▄▄▄▄             █
█████████████▄▄█▀▀███▄▄█▀▀██           █
                                       █
What it printed  run 1 · 15:08         █
Reading harbours.json: 5 harbours      █
✓ Gull Quay      green lamp tide 3.1 m █
✓ Old Mole       red lamp   tide 2.4 m █
✓ Fennick        white lamp tide 0.9 m │
✓ Skerry Point   no lamp    tide 1.7 m │
────────────────────────────────────────
[/] view · m mark · esc report · ? all
```

```text
Callouts (40x20, 0-based):
1. r3 c0-c11 Drew -- first, as after a second run; nothing on the page takes the focus
2. r12 c0-c14 Printed -- the only other part
3. r19 c11-c16 Next step -- in the legend
```

## Mark and return

The questions have the focus, on the first one without an answer. The answers start empty; the drawing shows them half way. Tab goes on to the files and to the letter. In the header, the time after `second try` is when its file arrived. For anybody who has no second try the header says `first try` and the time of the run, as in `Caleb Osei · first try, 15:08`. `m` on this page returns the focus to the questions, from a file's toggle or from the letter, where Enter means something else; their legends list it as `m questions`.

```wireframe 100x30 id=mark-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
Mark and return  Noor Lindqvist · second try, 15:21

✔ How far does draw.py get?  To the end             │ What goes back
✔ How well does the report explain the program?     │ [✓] The report with your note
  In part                                           │     report.md
                                                    │ [✓] What run 2 printed
3 What should Noor work on next? *                  │     run-2.txt
   1   [✓] Missing values                           │ [✓] The picture of Skerry Point
   2   [ ] Names                                    │     skerry-point.png
   3   [✓] Trying odd data                          │ [ ] What changed in draw.py
   4   [ ] Comments                                 │     changes.diff
                                                    │
4 Which mark does it get? *                         │ The letter
                                                    │ Dear Noor,                                   █
3 of 4 answered  [Send back  ⏎]                     │                                              █
                                                    │ Your second try draws all five harbours. I   █
                                                    │ like Skerry Point best: dark, with the moon  █
                                                    │ over the water.                              █
                                                    │                                              █
                                                    │ Your report says that the program works for  █
                                                    │ every harbour. In the first try that was not █
                                                    │ true. Run it on the whole file before you    █
                                                    │ write such a sentence.                       █
                                                    │                                              █
                                                    │ For next time: what should it draw when the  │
                                                    │ tide is missing?                             │
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓ move · 1/2/3/4 tick · ⏎ next · F10 menus · ⇥ next part · b brief · esc run · ? all
```

```text
Callouts (100x30, 0-based):
1. r8 c2-c31 Current question -- Questions in its `list` look; it has the focus
2. r14 c2-c26 Waiting -- every question is `required`, so Enter goes to the first one without an answer, from the top
3. r16 c18-c26 Send -- the button of Questions, with `submit`; off until all four are answered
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
3 What should Noor work on next? *                  │     run-2.txt
   1   [✓] Missing values                           │ [✓] The picture of Skerry Point
   2   [ ] Names                                    │     skerry-point.png
   3   [✓] Trying odd data                          │ [ ] What changed in draw.py
   4   [ ] Comments                                 │     changes.diff
                                                    │
4 Which mark does it get? *                         │ The letter
                                                    │ Dear Noor,                                   █
3 of 4 answered  [Send back  ⏎]                     │                                              █
                                                    │ Your second try draws all five harbours. I   █
                                                    │ like Skerry Point best: dark, with the moon  █
                                                    │ over the water.                              █
                                                    │                                              █
                                                    │ Your report says that the program works for  █
                                                    │ every harbour. In the first try that was not █
                                                    │ true. Run it on the whole file before you    █
                                                    │ write such a sentence.                       █
                                                    │                                              █
                                                    │ For next time: what should it draw when the  │
                                                    │ tide is missing?                             │
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓ move · 1/2/3/4 tick · ⏎ next · F10 menus · ⇥ next part · b brief · esc run · ? all
── style ──
.ssssss.sssss..ssss..ssss..ssss..ssss
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
bbbb.bbb.bbbbbb..ssss.sssssssss.s.ssssss.ssss.sssss
.
g.sss.sss.ssss.sssssss.ssss..pp.ppp.ppp.............r.bbbb.bbbb.bbbb
g.sss.ssss.ssss.sss.ssssss.sssssss.sss.ssssssss.....r.aAa.ppp.pppppp.pppp.pppp.pppp
..pp.pppp...........................................r.....sssssssss
....................................................r.aAa.pppp.ppp.p.ppppppp
s.ffff.ffffff.ffff.ffff.ff.fffff.e..................r.....sssssssss
..BBB..aAa.FFFFFFFFFFFFFF...........................r.aAa.ppp.ppppppp.pp.pppppp.ppppp
..BBB..s.s.ppppp....................................r.....ssssssssssssssss
..BBB..aAa.pppppp.ppp.pppp..........................r.s.s.pppp.ppppppp.pp.ppppppp
..BBB..s.s.pppppppp.................................r.....ssssssssssss
....................................................r
s.ppppp.pppp.pppp.pp.pppp.e.........................r.bbb.bbbbbb
....................................................r.pppp.ppppp...................................a
s.ss.s.ssssssss..ddddd.dddd..dd.....................r..............................................a
....................................................r.pppp.pppppp.ppp.ppppp.ppp.pppp.ppppppppp.p...a
....................................................r.pppp.pppppp.ppppp.ppppp.ppppp.pppp.ppp.pppp..a
....................................................r.pppp.ppp.pppppp..............................a
....................................................r..............................................a
....................................................r.pppp.pppppp.pppp.pppp.ppp.ppppppp.ppppp.ppp..a
....................................................r.ppppp.pppppppp.pp.ppp.ppppp.ppp.pppp.ppp.ppp.a
....................................................r.ppppp.ppp.pp.pp.ppp.ppppp.pppp.pppppp.ppp....a
....................................................r.ppppp.pppp.p.ppppppppp.......................a
....................................................r..............................................a
....................................................r.ppp.pppp.ppppp.pppp.pppppp.pp.pppp.pppp.ppp..r
....................................................r.pppp.pp.pppppppp.............................r
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
OO.ssss.r.OOOOOOO.ssss.r.O.ssss.r.OOO.sssss.r.O.ssss.ssss.r.O.sssss.r.OOO.sss.r.O.sss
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
e  fg=error -- an error
B  fg=primary bg=surface -- a label on the raised fill
F  fg=focus bold underline -- the label that has the focus
d  fg=disabled -- off
O  fg=secondary bold -- a key in the legend
```

### Before sending

All four questions are required, so Enter goes to the first one without an answer, from the top. Once every question has one, Enter asks before it sends. The question counts the ticked files. The questions keep the focus, and the confirm takes the keys.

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
                                                    │ like Skerry Point best: dark, with the moon  █
                                                    │ over the water.                              █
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
1. r29 c3-c14 Confirm -- in the dock, in the place of the legend; it takes the keys
2. r10 c2-c26 Questions -- keeps the focus and draws as unfocused
```

### Sending

The files take the place of the ticks. They go one after the other, each with its bar. The answers and the letter are text to read from here on.

```wireframe 100x30 id=mark-sending-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
Mark and return  Noor Lindqvist · second try, 15:21

✔ How far does draw.py get?  To the end             │ What goes back
✔ How well does the report explain the program?     │  MD    report.md  ✔ Sent
  In part                                           │  TXT   run-2.txt
✔ What should Noor work on next?                    │        Uploading · 60%  ███████░░░░░
  Missing values, Trying odd data                   │  PNG   skerry-point.png  Waiting
✔ Which mark does it get?  Pass                     │
                                                    │
                                                    │
                                                    │
                                                    │
                                                    │ The letter
                                                    │ Dear Noor,                                   █
                                                    │                                              █
                                                    │ Your second try draws all five harbours. I   █
                                                    │ like Skerry Point best: dark, with the moon  █
                                                    │ over the water.                              █
                                                    │                                              █
                                                    │ Your report says that the program works for  █
                                                    │ every harbour. In the first try that was not █
                                                    │ true. Run it on the whole file before you    █
                                                    │ write such a sentence.                       █
                                                    │                                              █
                                                    │ For next time: what should it draw when the  ┃
                                                    │ tide is missing?                             ┃
────────────────────────────────────────────────────────────────────────────────────────────────────
F10 menus · b brief · n next person · esc run · ? all · q quit · ⇟ scroll
```

```text
Callouts (100x30, 0-based):
1. r9 c2-c24 Answers -- text in the place of the questions, since nothing changes any more
2. r14 c54-c63 Letter -- a Doc without `edit`; it has the focus while rows are out of sight, and only then the legend has `⇟ scroll`
3. r5 c61-c69 Sent -- Attachment rows in the place of the ticks
4. r7 c61-c75 On its way -- one file after the other
5. r8 c79-c85 Waiting -- Attachment with `idle` and a word
```

### A file that fails

The third file stops at 60%.

```wireframe 100x30 id=mark-failed-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
Mark and return  Noor Lindqvist · second try, 15:21

✔ How far does draw.py get?  To the end             │ What goes back
✔ How well does the report explain the program?     │  MD    report.md  ✔ Sent
  In part                                           │  TXT   run-2.txt  ✔ Sent
✔ What should Noor work on next?                    │  PNG   skerry-point.png
  Missing values, Trying odd data                   │        ✘ The connection was lost  ▐Retry▌  ×
✔ Which mark does it get?  Pass                     │
                                                    │
                                                    │
                                                    │
                                                    │
                                                    │ The letter
                                                    │ Dear Noor,                                   █
                                                    │                                              █
                                                    │ Your second try draws all five harbours. I   █
                                                    │ like Skerry Point best: dark, with the moon  █
                                                    │ over the water.                              █
                                                    │                                              █
                                                    │ Your report says that the program works for  █
                                                    │ every harbour. In the first try that was not █
                                                    │ true. Run it on the whole file before you    █
                                                    │ write such a sentence.                       █
                                                    │                                              █
                                                    │ For next time: what should it draw when the  ┃
                                                    │ tide is missing?                             ┃
────────────────────────────────────────────────────────────────────────────────────────────────────
F10 menus · r try again · x go without it · b brief · n next person · esc later · ? all
```

```text
Callouts (100x30, 0-based):
1. r5 c61-c69 Sent -- the two files that arrived are not sent again
2. r8 c63-c85 Failed -- the reason, `Retry` and `×` on the second row
3. r8 c89-c93 Retry -- no key on it or on `×`, since Attachment has no place for one; the legend has `r` and `x`
4. r8 c97 Without it -- the file stays here and the work counts as sent
```

### Mark and return at 40

The questions have the focus. `[` and `]` go to the files and the letter, which are [drawn below](#the-other-two-pages-at-40). The legend has `esc run` where it fits, and the top row has the key in any case.

```wireframe 40x20 id=mark-40
‹ Run esc Noor, second try        37 min
 Questions  Goes back 3  Letter
━━━━━━━━━━━─────────────────────────────
✔ How far does draw.py get?
  To the end
✔ How well does the report explain the
  program?
  In part

3 What should Noor work on next? *
   1   [✓] Missing values
   2   [ ] Names
   3   [✓] Trying odd data
   4   [ ] Comments

4 Which mark does it get? *

3 of 4 answered  [Send back  ⏎]
────────────────────────────────────────
↑↓ move · [/] view · esc run · ? all
```

```text
Callouts (40x20, 0-based):
1. r1 c12-c22 Pages -- the three parts, one at a time; the number is of files ticked
2. r9 c2-c31 Current question
```

```text
── chars ──
‹ Run esc Noor, second try        37 min
 Questions  Goes back 3  Letter
━━━━━━━━━━━─────────────────────────────
✔ How far does draw.py get?
  To the end
✔ How well does the report explain the
  program?
  In part

3 What should Noor work on next? *
   1   [✓] Missing values
   2   [ ] Names
   3   [✓] Trying odd data
   4   [ ] Comments

4 Which mark does it get? *

3 of 4 answered  [Send back  ⏎]
────────────────────────────────────────
↑↓ move · [/] view · esc run · ? all
── style ──
s.sss.sss.bbbbs.ssssss.sss........ss.sss
.bbbbbbbbb..ssss.ssss.s..ssssss
aaaaaaaaaaarrrrrrrrrrrrrrrrrrrrrrrrrrrrr
g.sss.sss.ssss.sssssss.ssss
..pp.ppp.ppp
g.sss.ssss.ssss.sss.ssssss.sssssss.sss
..ssssssss
..pp.pppp
.
s.ffff.ffffff.ffff.ffff.ff.fffff.e
..BBB..aAa.FFFFFFFFFFFFFF
..BBB..s.s.ppppp
..BBB..aAa.pppppp.ppp.pppp
..BBB..s.s.pppppppp
.
s.ppppp.pppp.pppp.pp.pppp.e
.
s.ss.s.ssssssss..ddddd.dddd..dd
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
OO.ssss.r.OOO.ssss.r.OOO.sss.r.O.sss
── legend ──
.  default
s  fg=secondary -- quiet text
b  fg=primary bold -- a name or a title
a  fg=accent -- an accent mark
r  fg=border -- a line or an empty track
g  fg=success -- the tick
p  fg=primary -- text
f  fg=focus bold -- the prompt of the question that has the focus
e  fg=error -- an error
B  fg=primary bg=surface -- a label on the raised fill
A  fg=accent bold -- the sign inside a filled mark
F  fg=focus bold underline -- the label that has the focus
d  fg=disabled -- off
O  fg=secondary bold -- a key in the legend
```

### The other two pages at 40

Goes back and the letter before the sending. On both the legend has `m questions`, which returns to the questions, and the top row has the way back to Run.

```wireframe 40x20 id=mark-back-40
‹ Run esc Noor, second try        37 min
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







────────────────────────────────────────
[/] view · m questions · esc run · ? all
```

```text
Callouts (40x20, 0-based):
1. r3 c0-c28 Toggle -- one for each file; Space ticks and unticks it
2. r19 c11-c21 Back to the questions -- `m`, from a file or from the letter
```

```wireframe 40x20 id=mark-letter-40
‹ Run esc Noor, second try        37 min
 Questions  Goes back 3  Letter
────────────────────────━━━━━━━━────────
Dear Noor,                             █
                                       █
Your second try draws all five         █
harbours. I like Skerry Point best:    █
dark, with the moon over the water.    █
                                       █
Your report says that the program      █
works for every harbour. In the first  █
try that was not true. Run it on the   █
whole file before you write such a     █
sentence.                              █
                                       █
For next time: what should it draw     █
when the tide is missing?              █
                                       │
────────────────────────────────────────
↑↓←→ move · m questions · ? all
```

```text
Callouts (40x20, 0-based):
1. r3 c0-c38 Letter -- a Doc with `edit`; it has the focus, and Enter starts editing
```

While the letter is being edited, `[`, `]` and `m` are typed into it, so the legend has only the way out. Esc ends the editing, and those keys work again.

```wireframe 40x20 id=mark-letter-editing-40
‹ Run esc Noor, second try        37 min
 Questions  Goes back 3  Letter
────────────────────────━━━━━━━━────────
Dear Noor,                             █
                                       █
Your second try draws all five         █
harbours. I like Skerry Point best:    █
dark, with the moon over the water.    █
                                       █
Your report says that the program      █
works for every harbour. In the first  █
try that was not true. Run it on the   █
whole file before you write such a     █
sentence.                              █
                                       █
For next time: what should it draw     █
when the tide is missing?              █
                                       │
────────────────────────────────────────
esc done
```

```text
Callouts (40x20, 0-based):
1. r19 c0-c7 Done -- ends the editing; the next Esc goes to Run
```

The app turns to Goes back when it asks, so that the files are in sight, and stays there while they are sent. The confirm needs both rows of the dock.

```wireframe 40x20 id=mark-confirm-40
‹ Run esc Noor, second try        37 min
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

```wireframe 40x20 id=mark-sending-40
‹ Run esc Noor, second try        36 min
 Questions  Goes back 3  Letter
───────────━━━━━━━━━━━━━────────────────
 MD    report.md  ✔ Sent
 TXT   run-2.txt
       Uploading · 60%  ███████░░░░░
 PNG   skerry-point.png  Waiting











────────────────────────────────────────
[/] view · b brief · esc run · ? all
```

```text
Callouts (40x20, 0-based):
1. r5 c7-c21 On its way -- the bar has a row of its own
```

```wireframe 40x20 id=mark-failed-40
‹ Run esc Noor, second try        36 min
 Questions  Goes back 3  Letter
───────────━━━━━━━━━━━━━────────────────
 MD    report.md  ✔ Sent
 TXT   run-2.txt  ✔ Sent
 PNG   skerry-point.png
       ✘ The connection was lost
       ▐Retry▌  ×










────────────────────────────────────────
r try again · x go without it · ? all
```

```text
Callouts (40x20, 0-based):
1. r6 c9-c31 Failed -- the page opens by itself when a file fails
```

## After sending

The work has gone, and the desk shows the next person still to mark. The focus is on the report, which reaches under the toast's place at the foot of the page, so the toast takes the second row, as [Toast](../kinds/toast.md) has it, and leaves after 2.2 s.

```wireframe 100x30 id=desk-sent-100
 Second Draft  File  Work  Note  View
─────────────────────────────────────────╭────────────────╮─────────────────────────────────────────
To mark  4             │  Report  Run ✔  │ ✔ Sent to Noor │
Lab ends in 41 min     │ ━━━━━━━─────────╰────────────────╯─────────────────────────────────────────
                       │ Caleb Osei  ✔ ran · 15:08   ▐report.md▌ ▐draw.py▌
▌ ✔ Caleb Osei         │ # Harbour Lights
  ✔ Ilse Marchetti     │
  ◷ Dev Aranda         │ I began with the water, because it is the same
  ✔ Tove Brandt        │ everywhere, and put the lamp on last.
  ▸ Returned  5        │
  Not in yet  3        │
                       │
Before you return it   │
▾ Read  0/2            │
  ◐ Report             │
  ○ Margin note        │
▸ Run  ✔ 1/1           │
▾ Decide  0/2          │
  ○ Four questions     │
  ○ Send it back       │
                       │
                       │
                       │
                       │
                       │
                       │
                       ├────────────────────────────────────────────────────────────────────────────
                       │       Write to Caleb…
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓←→ move · ⇧←/⇧→ select · ⏎ note · F10 menus · [/] view · ⇥ next part · m mark · ? all
```

```text
Callouts (100x30, 0-based):
1. r1-r3 c41-c58 Toast -- says that the work has gone; it takes no focus
2. r5 c0-c15 Pile -- on the next person still to mark; Noor is now under Returned
3. r27 c31-c45 Message field -- nobody has written yet, so there is no thread above it
```

```wireframe 40x20 id=desk-sent-40
‹ To mark esc Caleb · ✔ ran       41 min
 Report  Ru╭────────────────╮
━━━━━━━────│ ✔ Sent to Noor │───────────
# Harbour L╰────────────────╯

I began with the water, because it is
the same everywhere, and put the lamp
on last.










────────────────────────────────────────
↑↓←→ move · [/] view · m mark · ? all
```

```text
Callouts (40x20, 0-based):
1. r1-r3 c11-c28 Toast -- the same notice, over the tabs
```

## States without a drawing

- While Noor is reading, the strip on Run has the teacher's message and, in its third row, the [Spinner](../kinds/spinner.md) with `Noor is reading it`.
- While the second run prints, Run shows the lines so far, with a spinner beside the title, and the strip has no button.
- The brief is its title and text in a Scroll, over the page.
- All keys is the key table in a Scroll, over the page.
- Messages is the thread and its field, over the page.
- At the end of the lab only the words over the pile change, to `The lab is over` and `over`.

## Moving between the screens

| From                                             | To                             | Key                         | Click                                       | Focus after                                                                                                          |
| ------------------------------------------------ | ------------------------------ | --------------------------- | ------------------------------------------- | -------------------------------------------------------------------------------------------------------------------- |
| any page                                         | page beside it                 | `[` and `]`                 | its tab                                     | the report, the trace, the code or the data; on Run without a trace "What it was given", at 40 none; on Changes none |
| pile                                             | a person's report              | ↑ ↓ at 100; Enter at 40     | the row                                     | stays in the pile at 100; the report at 40, or none if it was returned                                               |
| pile, on Returned                                | the names, or folded again     | Enter                       | the row                                     | stays in the pile                                                                                                    |
| pile at 100, on a person still to mark           | the page beside it             | Tab, Esc                    | the page                                    | the report                                                                                                           |
| any screen                                       | next person's report           | `n`                         | Next person, in Work                        | the report                                                                                                           |
| Run                                              | Report                         | Esc                         | the Report tab; `‹ Report` at 40            | the report, at the place it was left                                                                                 |
| Program, Data, Changes                           | Report                         | Esc                         | the Report tab                              | the report, as above                                                                                                 |
| Report at 40                                     | pile                           | Esc                         | `‹ To mark`                                 | the pile, on this person                                                                                             |
| Run, on a frame                                  | Program, the line of the frame | Enter                       | a double click on the frame                 | the code                                                                                                             |
| Run                                              | message field                  | `a`, `w`                    | the button; Write, in Note                  | the field                                                                                                            |
| message field                                    | where it was opened            | Enter, Esc                  |                                             | the view that had it before                                                                                          |
| Run, the file is here                            | the second run                 | `r`                         | the button                                  | "What it was given", if the trace or the button had it; at 40 none                                                   |
| any page                                         | Mark and return                | `m`                         | the button on Run; Mark and return, in Work | the first question without an answer, else the last                                                                  |
| Mark and return                                  | Run                            | Esc                         | `‹ Run` at 40                               | as from a tab                                                                                                        |
| Mark and return                                  | Confirm                        | Enter, all four answered    | Send back                                   | stays in the questions                                                                                               |
| Confirm                                          | Mark and return                | Esc                         | Cancel                                      | stays in the questions                                                                                               |
| Confirm                                          | sending                        | `y`, or Enter on Send       | Send                                        | the letter if it scrolls, else none                                                                                  |
| sending                                          | a file failed                  | by itself                   |                                             | stays where it is                                                                                                    |
| any page, while files are sent or one has failed | Mark and return                | `m`                         | Mark and return, in Work                    | the letter if it scrolls, else none                                                                                  |
| sending                                          | desk, next person              | by itself, after the letter |                                             | the report; with nobody left the pile                                                                                |

At 40 the last steps have a page of their own:

| State                                                         | Page of Mark and return                           | Focus                          |
| ------------------------------------------------------------- | ------------------------------------------------- | ------------------------------ |
| Confirm                                                       | Goes back                                         | the confirm has the keys       |
| Cancel                                                        | Questions                                         | the questions, where they were |
| sending                                                       | Goes back                                         | none                           |
| a file failed                                                 | Goes back, also when Questions or Letter was open | none                           |
| opened again with `m` while files are sent or after a failure | Goes back                                         | none                           |

Where a page has no focus, its Scroll has the keys.

Esc always closes the nearest thing first: a menu, an overlay, a note, a selection, then the page. On the report at 100 it does nothing. It never quits.

| Key              | Does                                                                                          | Where                                |
| ---------------- | --------------------------------------------------------------------------------------------- | ------------------------------------ |
| `b`              | opens the brief                                                                               | everywhere                           |
| `w`              | puts the caret in the message field; at 40 opens the messages                                 | desk and run                         |
| `a`              | puts the drafted message in the field if it is empty                                          | Run, until a second try is asked for |
| `r`              | runs the second try once it is here; sends the failed file again                              | Run; Mark and return                 |
| `m`              | opens Mark and return; on that page, returns the focus to the questions                       | any page of a person still to mark   |
| `x`              | goes without the failed file, as its `×` does                                                 | Mark and return, once a file failed  |
| `n`              | next person still to mark; after the last one the first; off when nobody else is left to mark | everywhere                           |
| Shift-J, Shift-K | page the changes                                                                              | Run at 100, after the second run     |
| `?`              | all the keys                                                                                  | everywhere                           |
| F10              | the menus                                                                                     | everywhere                           |
| `q`              | quits at once; the next start begins at the opening screen again                              | everywhere                           |

A legend lists the keys of the view with focus, then F10, the keys of the views around it, Tab, and then the keys above; where they do not all fit, the least wanted drop.

A letter belongs to the text while a note, a message or the letter is being written, so none of these work there except F10. The kinds keep their own keys: `c` copies a trace, 1 to 9 tick a choice. A key that is off is missing from the legend, and its menu item is grey.

The menus hold the same commands, each with its key:

| Menu         | Items                                                                                                                  |
| ------------ | ---------------------------------------------------------------------------------------------------------------------- |
| Second Draft | All keys `?`, Quit `q`                                                                                                 |
| File         | Open the brief `b`                                                                                                     |
| Work         | Ask for a second try `a`, Run the second try `r`, Mark and return `m`, Go without the failed file `x`, Next person `n` |
| Note         | Write to the student `w`, All messages                                                                                 |
| View         | Report, Run, Program, Data, Changes, with `✔` at the page that shows                                                   |

Three things open in an [Overlay](../kinds/overlay.md) over the page. Each closes with Esc and gives the focus back:

- **The brief** has its title and its text, in a Scroll. Nothing in it takes the focus, so the Scroll has the keys. `b` closes it too.
- **All keys** lists the table above, one row for each key, in a Scroll of the same kind. `?` closes it too.
- **Messages** has every message with this person, the newest at the bottom, and the field under them with the focus. Enter sends and leaves it open. `w` opens it at 40, and All messages at both widths.

## State

An `Application` has no event for time. It reads the time only as `TimelineContext.now`, the time of the last beat. So the model keeps what the teacher did and when, and the page works out the rest from those times and `now`.

Two `TimelineView`s stand round the app, one in the other. The outer one is `.every(.milliseconds(100))` and never stops. The inner one is `.every(.milliseconds(20), until: end)`, where `end` is the time at which everything now running is over; the model can tell it from the times it keeps. A key press stores the time of the last beat, at most 100 ms old, rounded down to a multiple of 20 ms. Beats fall on whole multiples of their interval, so a scenario replays exactly.

| State                                                                  | Owner           | Note                                                                                          |
| ---------------------------------------------------------------------- | --------------- | --------------------------------------------------------------------------------------------- |
| when each thing was asked, run, sent, tried again or left out with `×` | the app's model | for each person                                                                               |
| notes, messages of the teacher, answers, ticks                         | the app's model | for each person; kept when the teacher leaves the screen                                      |
| the draft in the message field                                         | the app's model | for each person, so that `a` can fill it and Esc keeps it                                     |
| the letter                                                             | the app's model | only once the teacher has typed in it; until then it is the draft                             |
| the person and the page last chosen, and when                          | the app's model | what shows follows from it, see below                                                         |
| whether Returned is unfolded                                           | the app's model | folded at the start; the names are rows of the List                                           |
| the confirm: whether it shows                                          | the app's model |                                                                                               |
| chosen frame                                                           | the app's model | starts at the frame that failed                                                               |
| how far the changes are scrolled                                       | the app's model | Shift-J and Shift-K write it                                                                  |
| how far Run is scrolled at 40                                          | the app's model | `r` and the Scroll write it; the page after the run has a value of its own, which starts at 0 |
| reading position, selected words, the text of an unsaved note          | Doc             | the app gets the note when it is saved                                                        |
| the cursor and the open rows of the data                               | JSON            | on Run the value is the one harbour, so all five rows show                                    |
| the question that has the cursor                                       | Questions       |                                                                                               |
| the lit button of the confirm                                          | Confirm         |                                                                                               |
| the checklist's folds and cursor                                       | Checklist       | at 40 the app sets `collapsed` for Run and Decide                                             |
| other scroll positions and the focus                                   | the views       | a page keeps its place while the app runs                                                     |

At the desk, Tab goes through the pile, the checklist, the report and the message field, in that order. The drawings show the legend of the view each page opens on. The legend at 100 changes with the focus:

| Focus                              | Legend                                                                                             |
| ---------------------------------- | -------------------------------------------------------------------------------------------------- |
| the checklist                      | `↑↓ move · ⏎ fold · F10 menus · [/] view · ⇥ next part · m mark · ? all`                           |
| a file's toggle on Mark and return | `space toggle · F10 menus · ⇥ next part · m questions · b brief · n next person · esc run · ? all` |
| the letter                         | `↑↓←→ move · ⏎ edit · F10 menus · ⇥ next part · m questions · b brief · esc run · ? all`           |
| the letter while it is edited      | `esc done · F10 menus`                                                                             |

### What follows from the times

- Noor's answer, the upload and its bar, and what the strip shows
- the printed lines, the picture, the changes, the Changes tab, and which draft the letter has
- each file's progress and failure, the letter, and the end of the sending
- every status and mark, the counts, the steps of the checklist, and the minutes left
- the toasts, each from its event for as long as [Toast](../kinds/toast.md) shows it
- the person and the page that show

The page that shows is the one last chosen, with two exceptions. If it is Mark and return and the sending has ended since, the next person's report shows. If it is Run, Program, Data or Changes of somebody returned since, that person's report shows. At 40, Mark and return is on Goes back if the sending or the failure is newer than the choice. A key press is always the newest choice: whoever chooses Dev after the sending gets Dev, not Caleb.

### What the marks say

The pile has room for the mark alone at 100. The words stand in the header of the open person and, at 40, in the pile. There the pile adds to `stopped` and `ran` the number of notes on the report, or, with none, `not read` until a note has been saved or the report left for another tab.

| Mark | Words                  | When                                                   |
| ---- | ---------------------- | ------------------------------------------------------ |
| `✘`  | stopped                | the newest run did not reach its end                   |
| `✔`  | ran                    | the newest run did                                     |
| `◷`  | asked again            | a second try was asked for and is not here             |
| `◷`  | second try to come     | the same for Dev, who was asked before the demo starts |
| `◷`  | to run                 | the second try is here and its run is not over         |
| `⚠`  | not all sent           | the teacher left while a file had failed               |
| none | returned, and the mark | everything was sent                                    |

The tab of Run has `✘` or `✔` for the newest run that is over and nothing else. The legend of the report lists the report's own keys first and `[/] view` after them, so the mark on the tab and the checklist are what point to Run.

### The checklist

| Step           | Active `◐`             | Done `✔`                                                                                |
| -------------- | ---------------------- | --------------------------------------------------------------------------------------- |
| Report         | from the start         | with the first saved note, or on leaving the report for another tab                     |
| Margin note    |                        | with the first saved note                                                               |
| Run draw.py    |                        | when the newest run reached its end; until then `⚠`, with `Stops after 3 of 5` under it |
| Second try     | from the request       | when its file is here                                                                   |
| Four questions | from the first answer  | with the fourth                                                                         |
| Send it back   | while it is being sent | with the letter                                                                         |

A person whose first run reached its end has no step for a second try. Deleting the last note opens Margin note again. Going to another person ticks nothing.

## Time

The app starts at 15:19:00 and the lab ends at 16:00. Time runs as usual when a person uses the demo and by the script in a scenario; every message takes its time from this clock. An event counts from what caused it. The minutes left are 60 less the minute of the clock; the seconds do not count.

| After                        | Time                | Event                                                                                             |
| ---------------------------- | ------------------- | ------------------------------------------------------------------------------------------------- |
| the request for a second try | 0 to 4 s            | the teacher's message, and `Noor is reading it`                                                   |
|                              | 4 s                 | Noor's answer; no file yet                                                                        |
|                              | 6 s                 | `draw.py` begins to upload                                                                        |
|                              | 6 to 10 s           | its bar, a step of 1/20 every 200 ms                                                              |
|                              | 10 s                | `✔ Here`, and the button `Run the second try  r`                                                  |
| `r`                          | 0.3 to 2.1 s        | one of the seven lines every 300 ms; the picture, the changes and `✔` come with the last          |
| `Send`                       | 1.2 s for each file | one after the other, each by a step of 1/20 every 60 ms                                           |
|                              | 3.12 s              | the third file stops at 60% with `The connection was lost`; a fourth goes on from here to 4.32 s  |
| `Retry`                      | 1.2 s               | the file again, from the beginning; it waits for the fourth                                       |
| no file left                 | 0.6 s               | the letter; then the desk with Caleb Osei, toast `✔ Sent to Noor`, To mark 4, Returned 5          |
| the end of the lab           |                     | `Lab ends in 41 min` becomes `The lab is over`, and `41 min` becomes `over`; nothing else changes |

The third file fails of the first sending in the demo that has three or more, whoever it goes to, so that everyone who tries the demo meets Retry. A sending with fewer files has nothing that fails and does not count as that first one. With none, the confirm asks `Send the letter to Noor?`, at 40 `Send the letter?`, and only the 0.6 s of the letter pass.

The clock never stops. It goes on under a menu, an overlay and the confirm, on every page, and for a person the teacher has left. What happens out of sight only shows there afterwards:

- **The second try comes while another page or person shows.** A toast says `✔ Noor's second try is here`, and her row gets its new mark. The strip stays on Run, whatever page shows, and has the button when the teacher comes back.
- **The second run goes on while another page or person shows.** Its lines are there on return.
- **The sending ends while another page or person shows.** The toast comes and the counts change. Another person's page stays as it is. On a page of Noor's, her report shows as that of a returned student.
- **A file fails while another page or person shows.** The toast says `✘ Not everything reached Noor`, and her row has `⚠`.

## Asking, sending and taking back

**The request.** The first message to a student whose newest run stopped and who has not been asked yet, which in the demo is Noor alone, is the request, whether it began with `a` or `w`. After it `a` is off for this person, and more messages are only messages: they get no answer. `a` is off from the start for Dev, whose second try never comes in the demo, and for everybody whose program ran.

**The second run.** `r` works once for a file. After it the key is off, and the next step is `m`.

**A failed file.** The teacher has three ways on. `Retry` or `r` sends this file alone again, and it arrives. `×` goes without it: the work counts as sent, with the toast `✔ Sent to Noor, without skerry-point.png`. Esc, or leaving in any other way, keeps it for later: Noor stays in the pile with `⚠`, and Mark and return opens again on the same files, where the failed one still says `The connection was lost` and has `Retry` and `×`.

**Taking back.** A note can be changed or deleted as [Doc](../kinds/doc.md) has it, until the work is sent. A message has gone and cannot be taken back; Enter in the field is the decision. Sending the work back cannot be undone either, which is why the confirm asks first. The app has no undo key; the fields have their own. A person who was returned cannot be sent to again, and `m`, `w`, `a` and `r` are off there.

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

![The lighthouse at Gull Quay, its lamp lit](harbour.png)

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

### What changed

`changes.diff`, and the text of the [Diff](../kinds/diff.md) on Run and on Changes: the second try against the first, with the context the drawings show.

```diff
--- draw.py
+++ draw.py
@@ -8,3 +8,3 @@
 def lamp(colour):
-    for step in range(5):
-        glow(colour, 5 - step)
+    for step in range(8):
+        glow(colour, 8 - step)
@@ -21,6 +21,7 @@ def main():
     for harbour in harbours:
         sky(harbour["weather"])
-        lamp(harbour["lamp"]["colour"])
+        if harbour["lamp"]:
+            lamp(harbour["lamp"]["colour"])
         water(harbour["tide"])
         save(harbour["name"])
         tell(harbour)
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

### The class's own files

`picture.py` has the brushes. The app never shows it; it is here so that the programs can be run and their pictures made again.

```python
"""Brushes for Harbour Lights. A picture has 28 by 14 pixels; an empty one is clear."""
import struct
import zlib

WIDE, HIGH = 28, 14
STONE, WATER, SKY = (138, 133, 119), (79, 143, 179), (233, 226, 192)
LAMPS = {"green": (87, 171, 90), "red": (216, 88, 74), "white": (240, 240, 232), "amber": (242, 176, 78)}
CODES = {"green": 32, "red": 31, "amber": 33}

pixels = {}  # (x, y): colour
saved = []  # the names of the pictures so far
steps = []  # the strengths of this lamp's steps


def paint(rows, colour, x=0, y=0):
    for down, row in enumerate(rows):
        for right, mark in enumerate(row):
            if mark == "#":
                pixels[x + right, y + down] = colour


def night(weather):
    """Clears the picture and paints the sky: "clear", "cloudy" or "rain"."""
    pixels.clear()
    steps.clear()
    if weather == "clear":
        paint([" ##", "##", "##", " ##"], SKY, 23, 1)
        for star in [(9, 1), (13, 4), (18, 2), (20, 6), (26, 7)]:
            pixels[star] = SKY
    elif weather == "cloudy":
        paint(["  ###", "#######"], SKY, 21, 0)
        paint(["  ##", "######"], SKY, 22, 4)
    else:
        for x in range(7, WIDE):
            for y in range(HIGH):
                if (x + y) % 5 == 0 and y % 4 < 2:
                    pixels[x, y] = SKY


def shore():
    """Paints the rock and the tower. The lantern at its top is empty."""
    paint(["###", "# #", "# #", "###", "###", "###", "###"], STONE, 2, 1)
    for down, wide in enumerate([6, 7, 7, 9, 10, 10]):
        paint(["#" * wide], STONE, 0, 8 + down)


def glow(colour, strength):
    """Paints one step of the light, to the right of the step before it."""
    steps.append(strength)
    shade = tuple(part * strength // steps[0] for part in LAMPS[colour])
    far = len(steps) - 1
    if far == 0:
        paint(["#", "#"], shade, 3, 2)
    for y in range(2 - far // 3, 4 + far // 3):
        pixels[6 + 2 * far, y] = shade


def sea(row):
    """Paints one row of water, counted from the bottom, up to the rock."""
    y = HIGH - 1 - row
    for x in range(WIDE):
        if pixels.get((x, y)) != STONE and (x + 3 * row) % 8 > 1:
            pixels[x, y] = WATER


def save(name):
    """Writes the picture as a PNG: "Gull Quay" becomes gull-quay.png."""
    lines = b""
    for y in range(HIGH):
        lines += b"\0"
        for x in range(WIDE):
            lines += bytes((*pixels[x, y], 255)) if (x, y) in pixels else bytes(4)
    with open(name.lower().replace(" ", "-") + ".png", "wb") as file:
        file.write(b"\x89PNG\r\n\x1a\n")
        head = struct.pack(">IIBBBBB", WIDE, HIGH, 8, 6, 0, 0, 0)
        for kind, data in (b"IHDR", head), (b"IDAT", zlib.compress(lines)), (b"IEND", b""):
            file.write(struct.pack(">I", len(data)) + kind + data)
            file.write(struct.pack(">I", zlib.crc32(kind + data)))
    saved.append(name)


def tell(harbour):
    """Prints the line of a finished harbour."""
    word = harbour["lamp"]["colour"] if harbour["lamp"] else "no"
    lamp = f"\033[{CODES[word]}m{word}\033[0m" if word in CODES else word
    gap = " " * (6 - len(word))
    print(f"\033[32m✓\033[0m {harbour['name']:<14} {lamp} lamp{gap}tide {harbour['tide']} m")
```

`run.py` starts a student's program for the desk and prints the lines about a failure, which the program itself does not get to.

```python
"""Runs draw.py for the desk and says where it stopped."""
import json
import runpy

import picture

try:
    runpy.run_path("draw.py", run_name="__main__")
except Exception as error:
    with open("harbours.json") as file:
        names = [harbour["name"] for harbour in json.load(file)["harbours"]]
    done = len(picture.saved)
    print(f"\033[31m✗\033[0m {names[done]}")
    print(f"\033[31m{type(error).__name__}: {error}\033[0m")
    print(f"\033[1mStopped after {done} of {len(names)} pictures\033[0m")
    picture.save("unfinished")
```

### What the runs printed

This is what the two programs printed when they were run with the files above. `{g}`, `{r}` and `{y}` stand for the escapes of green, red and yellow (`ESC[32m`, `ESC[31m`, `ESC[33m`), `{b}` for bold (`ESC[1m`), and `{0}` for `ESC[0m`. Run 1, 15:06:

```text
Reading harbours.json: 5 harbours
{g}✓{0} Gull Quay      {g}green{0} lamp tide 3.1 m
{g}✓{0} Old Mole       {r}red{0} lamp   tide 2.4 m
{g}✓{0} Fennick        white lamp tide 0.9 m
{r}✗{0} Skerry Point
{r}TypeError: 'NoneType' object is not subscriptable{0}
{b}Stopped after 3 of 5 pictures{0}
```

Run 2, at the time `r` was pressed:

```text
Reading harbours.json: 5 harbours
{g}✓{0} Gull Quay      {g}green{0} lamp tide 3.1 m
{g}✓{0} Old Mole       {r}red{0} lamp   tide 2.4 m
{g}✓{0} Fennick        white lamp tide 0.9 m
{g}✓{0} Skerry Point   no lamp    tide 1.7 m
{g}✓{0} Tarn Landing   {y}amber{0} lamp tide 2.0 m
Drew 5 pictures
```

### Why it stopped

The type is `TypeError`, the message `'NoneType' object is not subscriptable`. Two frames, the newest first:

| Function   | File      | Line | Source                          |
| ---------- | --------- | ---- | ------------------------------- |
| `main`     | `draw.py` | 23   | lines 21 to 25 of the first try |
| `<module>` | `draw.py` | 31   | none                            |

### The pictures

Three PNGs of 28 by 14 pixels, as the programs made them. `.` is clear, so the page shows through; `s` is stone, `w` water, `m` moon, stars and clouds, and `1` to `5` are the steps of the green light, from bright to dark. `picture.py` has the colours.

`harbour.png`, which Noor handed in, is Gull Quay by her first program:

```text
.......................mmm..
..sss.......4.5......mmmmmmm
..s1s.1.2.3.4.5.............
..s1s.1.2.3.4.5.............
..sss.......4.5.........mm..
..sss.................mmmmmm
..sss.......................
..sss.......................
sssssswww..wwwwww..wwwwww..w
ssssssswwwww..wwwwww..wwwwww
sssssss..wwwwww..wwwwww..www
sssssssssw..wwwwww..wwwwww..
sssssssssswww..wwwwww..wwwww
sssssssssswwwwww..wwwwww..ww
```

What the first run left of picture 4 (`run.py` calls it `unfinished.png`):

```text
............................
..sss....m..............mm..
..s.s.............m....mm...
..s.s..................mm...
..sss........m..........mm..
..sss.......................
..sss...............m.......
..sss.....................m.
ssssss......................
sssssss.....................
sssssss.....................
sssssssss...................
ssssssssss..................
ssssssssss..................
```

`skerry-point.png`, from the second run:

```text
............................
..sss....m..............mm..
..s.s.............m....mm...
..s.s..................mm...
..sss........m..........mm..
..sss.......................
..sss...............m.......
..sss.....................m.
ssssss......................
sssssss.....................
sssssss.....................
sssssssssw..wwwwww..wwwwww..
sssssssssswww..wwwwww..wwwww
sssssssssswwwwww..wwwwww..ww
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
| 4   | Which mark does it get?                       | Merit, Pass, Not yet                                      | Pass                            |

All four are required. Question 3 has the student's first name. The button says `Send back`.

### What goes back

| Tick                        | File               | At the start                                            |
| --------------------------- | ------------------ | ------------------------------------------------------- |
| The report with your note   | `report.md`        | on; `The report` as long as there is no note            |
| What run 2 printed          | `run-2.txt`        | on; `What run 1 printed` and `run-1.txt` with one run   |
| The picture of Skerry Point | `skerry-point.png` | on if a run reached its end; otherwise off and disabled |
| What changed in draw.py     | `changes.diff`     | off; disabled with one run                              |

### The letter

Until the second run is over it says "Dear Noor," and no more. Then this draft takes its place, unless the teacher has typed in it:

> Dear Noor,
>
> Your second try draws all five harbours. I like Skerry Point best: dark, with the moon over the water.
>
> Your report says that the program works for every harbour. In the first try that was not true. Run it on the whole file before you write such a sentence.
>
> For next time: what should it draw when the tide is missing?
>
> R. Hale

### The rest of the class

Those still to mark have a Report page of one paragraph, the Run page and the Data page. Dev has Program too, with Noor's first try, since the frames of his trace lead there. A run that reached its end shows what Noor's second run printed and drew, with one harbour, Skerry Point, as what it was given; the strip has a line and the button `Mark and return  m`. One that stopped shows her first, and Dev's strip says `Dev was asked for a second try at 15:16.` over the same button. Their questions start empty and their letter says only "Dear Caleb," and so on. The times in their headers: Caleb 15:08, Ilse 15:09, Dev 15:11, Tove 15:14, Amara 15:01, Jonas 15:02, Priya 15:03, Bram 15:05. The time in the header of someone returned is when the work went back: for Jonas, Amara, Priya and Bram the times above, and for someone returned in the demo the time the letter arrived.

Those who were returned have a report to read and nothing else.

| Person         | Status             | Report                                                                                                                                   |
| -------------- | ------------------ | ---------------------------------------------------------------------------------------------------------------------------------------- |
| Caleb Osei     | ran, not read      | I began with the water, because it is the same everywhere, and put the lamp on last.                                                     |
| Ilse Marchetti | ran, 3 notes       | The rain in Fennick took me longer than the four other harbours together.                                                                |
| Dev Aranda     | second try to come | It stops at the dark harbour. I know why now and I am fixing it.                                                                         |
| Tove Brandt    | ran, not read      | When there is no lamp I leave the tower dark, so you see the stars better.                                                               |
| Amara Whitlock | returned, Merit    | My water moves up one row for every half metre of tide. I checked it with a ruler on the screen. The lamp was easy, the clouds were not. |
| Jonas Pell     | returned, Pass     | All five are there. My moon is square, because I counted the pixels wrong. Now I like it that way.                                       |
| Priya Sandoval | returned, Merit    | I made the clouds first and the sky behind them last. That was the wrong way round, so I turned it. Now the clouds stay in front.        |
| Bram Kessel    | returned, Not yet  | My program draws three harbours and stops. I ran out of time to find out why. The rain in Fennick is the best of the three.              |
| Lucia Fenn     | not in yet         |                                                                                                                                          |
| Marek Dunmore  | not in yet         |                                                                                                                                          |
| Sana Oyelaran  | not in yet         |                                                                                                                                          |

Ilse's three notes: on "The rain", "I like how it slants."; on "longer", "How long, about?"; on "four other harbours", "Which one was quickest?" Noor is the twelfth.

## Misfits

What the demo asks of a kind and the kind's page does not give. The drawings use the kinds as their pages have them.

1. **Notes and messages share no column.** Doc draws its margin itself and only beside its own rows. The chosen picture had one column with the notes above and the talk with Noor below. The message is under the report here, and a note scrolls away with its words.
2. **A row of the pile is one line.** The picture had two, the name and "stopped · 1 note". [List](../kinds/list.md) has one line for each row, so at 23 cells there is room for the mark and the name. What the mark means is in the header of the open person. Rows of two lines would say it for everybody at once; they are a wish for List.
3. **The pile has no folded groups.** Returned is a row that the app folds, with the names as more rows, so ← and → do not work on it. Not in yet is a line of text. [Tree](../kinds/tree.md) folds, but has no place for a mark and a count at the right.
4. **The menu bar has no room for a title or a clock.** Its strip holds menus and nothing else. The app's name is its first menu, and the minutes are over the pile.
5. **No key for the next heading.** The report has headings, but Doc has no key that goes to the next one and does not say where the reader is. `]` turns the page, and the checklist goes by the first note or by leaving the report.
6. **No notes on a trace or on code.** The picture had a second note, on line 23. [StackTrace](../kinds/stacktrace.md) and Code take none, and `c` copies there. The question goes to Noor in the message instead.
7. **A checklist step cannot have failed.** "Run draw.py" is `blocked`, with `⚠`, where the tab beside it says `✘`.
8. **`Retry` and `×` have no key.** [Attachment](../kinds/attachment.md) takes no focus and shows no key on its buttons, so the legend has `r try again` and `x go without it` and the app handles both.
9. **Questions cannot be read only.** Once the files are on their way the answers must not change, and Questions has no such state and no look for it. The demo shows the four answers as text instead. A wish for Questions.
10. **Two solid buttons while the confirm asks.** Questions keeps `Send back` solid under the Confirm, whose own `Send` is solid too, and the [guide](../guide.md) allows one on a screen. Questions has no way to draw its button quiet while something else has the keyboard. At 40 columns the questions are out of sight by then. Questions also shows `⏎` on `Send back` while a file or the letter has the focus, where Enter does something else. A wish: the key shows only while the questions have the focus.
11. **A key press has no time.** The app cannot ask when a key was pressed, so it beats ten times a second while nothing happens. A wish: a key handler that can read the time of the press. Then an idle page needs only one beat a minute, for the minutes left.
12. **No menus at 40.** The narrow screens have no row for a menu bar, and a [Menubar](../kinds/menubar.md) of no size offers no key, so F10 does nothing there. Every command has its own key, and `?` lists them.
13. **A field's legend lists keys that it types.** While the message field has the focus the legend has `[/] view`, though `[` and `]` go into the field.
14. **The toast covers tabs.** After a sending the focused report reaches under the toast's place, so the toast takes the second row, over part of the tab strip.
15. **Much of this is not built.** Ansi, Attachment, Checklist, Code, Diff, Doc, Image, JSON, Md, Message, Questions and Stacktrace draw as a box, and none of them reports anything to the app, so a saved note, an answer, `Retry`, `×` and a chosen frame cannot be heard yet. `JSON` takes no text, so an object's keys come out in alphabetical order. How an Image gets its data is open on [Image](../kinds/image.md). The legend labels of these kinds are what their pages say.
