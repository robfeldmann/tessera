---
kind: app
status: wireframed
---

# Marking desk

"Second Draft" is the demo of the [work and reading kinds](../kinds.md): the desk of a teacher who marks a class's programs while the lab is still running. Noor Lindqvist's report says that her program draws every harbour. It stops at the one harbour that has no lamp. The teacher finds the claim, writes a note beside it, sees in the run why the program stopped, asks for a second try, reads what changed, and sends the work back marked.

The app has three screens. The desk opens on the report and its picture. The run shows what the program printed, drew and was given, and why it stopped. "Mark and return" has the questions, the files that go back, and the letter. It launches as `second-draft`. No program runs: both runs are recorded, and everything that arrives comes a fixed time after a key.

This page draws each screen at 100×30 and at 40×20, says who owns which state, and holds the whole text of the demo. The scenarios of the demo, `Examples/Scenarios/second-draft-*.scn`, compare every drawing with the app. The places where a kind does not fit its place are listed under [Misfits](#misfits).

## Prior art

- The deploy dashboard (`Examples/Sources/DemoSupport/DashboardPages.swift`) has the same bones: a menu bar, one page at a time, and a dock of two rows that holds the key legend or a [Confirm](../widgets/confirm.md). The [design guide](../guide.md#page-structure) wrote them down. Copy both.

## Layout

| Part     | 100 columns                                                                                            | 40 columns                                                                                                                                  |
| -------- | ------------------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------- |
| top      | [MenuBar](../kinds/menubar.md) and a hairline                                                          | one row: back, the person and how the run went, the minutes left; F10 opens the menus                                                       |
| pile     | a column of 23 cells beside the pages, on the desk only                                                | a screen of its own, in a [ScrollView](../kinds/scroll.md); the app opens past it, on Noor's report                                         |
| pages    | [TabBar](../kinds/tab-bar.md): Report, Run, Program, Data, Changes                                     | the same strip                                                                                                                              |
| run      | four parts in two rows and two columns                                                                 | the parts one under the other in a ScrollView                                                                                               |
| mark     | questions at the left; files and letter at the right                                                   | three pages: Questions, Goes back, Letter                                                                                                   |
| messages | the newest one under the report, or in the strip under the run                                         | a strip on Run while something arrives, and the field while a message goes on that was begun there or on a wider screen; `w` opens them all |
| dock     | a rule and the key legend, two rows; a Confirm takes both, and one more for what it would leave behind | the same                                                                                                                                    |

The wide layout needs 91 columns: 25 for the pile and its rule, and 66 in which the report keeps its notes beside the text. Under that width the app uses the narrow one. Between the two sizes drawn here the same parts are wider or taller: the wide run shares its width between the two columns, and a taller terminal gives its rows to the page. Whatever is being written goes on across a change of width, with its caret: a note, a message or the letter keeps the focus, and the narrow layout turns to the page that has it. A message begun under the wide report has its field under the narrow one too, until it is sent or kept.

The kinds look the same on every screen:

- The hash marks of a heading are grey. A table in a report that is too wide shortens its widest columns first, then scrolls sideways.
- A comment underlines its words and has a number in a circle, `[1]` in ASCII only.
- Code that is longer than its place has a scroll bar. A comparison colours whole lines and underlines nothing in them.
- A closed value in the data shows the start of what is inside.
- An error shows the code of the chosen call under its calls.
- One's own message is a lighter block, and the questions are a plain list.
- A finished step of the checklist is ticked and struck through; a dropped one has the sign `⊘`.
- An attachment takes one row where it fits. A picture in a terminal without colour is a box with its name.

Three pages show one kind over the whole page:

- **Program** is the newest `draw.py` that is here, in [Code](../kinds/code.md) with line numbers. Coming from a frame of the trace it shows the run that stopped, with the line of the frame marked and in view: see [Program](#program).
- **Data** is the whole of `harbours.json`, in [JSON](../kinds/json.md) with `open` at 1, so that each harbour is one line at first: see [Data](#data).
- **Changes** is the comparison of the two tries, in a [Diff](../kinds/diff.md) inside a ScrollView. The tab is there once the second run is over: see [Changes](#changes).

## The desk

The desk is where the app opens: Noor's report, with the pile beside it. Nothing is noted, answered or done yet. The pile has the focus, so ↑ and ↓ go from person to person and the page beside it follows.

```wireframe 100x30 id=desk-open-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
To mark  5             │  Report  Run ✘  Program  Data
Lab ends in 41 min     │ ━━━━━━━━───────────────────────────────────────────────────────────────────
                       │ Noor Lindqvist  ✘ stopped · 15:06
▌ ✘ Noor Lindqvist     │ # Harbour Lights
  ✔ Caleb Osei         │
  ✔ Ilse Marchetti     │ [img] The lighthouse at Gull Quay, its lamp lit
  ◷ Dev Aranda         │
  ✔ Tove Brandt        │ Gull Quay at high tide, drawn by my program.
  ▸ Returned  4        │
  Not in yet  3        │ ## What it does
                       │
Before you return it   │ It reads the list of harbours and paints each
▾ Read  0/2            │ one at night: sky, lamp, then water. My program
  ◐ Report             │ works for every harbour in the file. The tide
  ○ Margin note        │ sets how high the water is.
▾ Run  0/2             │
  ✘ Run draw.py  failed│ ## What was hard
    Stops after 3 of 5 │
  ○ Second try         │ Making the light fade. I draw it in five steps,
▾ Decide  0/2          │ and each step is a bit darker. The code is in
  ○ Four questions     │ draw.py.
  ○ Send it back       │
                       ├────────────────────────────────────────────────────────────────────────────
                       │ Noor  15:12  Is the dark one a trick?
                       │
                       │  Write to Noor…
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓ move · ⏎ open · [/] view · F10 menus · ⇥ checklist · m mark · w write · n next person · ? all
```

```text
Callouts (100x30, 0-based):
1. r0 c1-c12 Menu bar -- the first title is the app's own menu
2. r2 c0-c9 Count -- text over the pile, with the minutes left under it
3. r5 c2-c17 Pile -- a List of the people to mark; its mark says how the newest run went
4. r10 c2-c14 Returned -- the last row of the list; Enter or a click unfolds the names
5. r11 c2-c14 Not in yet -- plain text, since there is nothing to open
6. r14 c0-c10 Checklist -- what is left for this person; the program sets every step
7. r2 c26-c53 Pages -- TabBar; `Run` has the mark of the newest run
8. r4 c25-c49 Header -- what the mark in the pile means, and when that run was
9. r5 c25-c40 Report -- a DocumentView in a ScrollView; the hash marks of a heading are grey
10. r25 c25-c35 Newest message -- who, when and the words in one line; All messages, in Note, has the others
11. r27 c26-c39 Answer -- an Input
12. r29 c0-c6 Key legend -- the pile's keys, then the tabs', F10, Tab and the app's own
```

The other pages have the whole width. When somebody else is chosen, the pile keeps the focus:

```wireframe 100x30 id=desk-next-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
To mark  5             │  Report  Run ✔  Data
Lab ends in 41 min     │ ━━━━━━━━───────────────────────────────────────────────────────────────────
                       │ Caleb Osei  ✔ ran · 15:08
  ✔ Noor Lindqvist     │ # Harbour Lights
▌ ✔ Caleb Osei         │
  ✔ Ilse Marchetti     │ I began with the water, because it is the same
  ◷ Dev Aranda         │ everywhere, and put the lamp on last.
  ✔ Tove Brandt        │
  ▸ Returned  4        │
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
                       ├────────────────────────────────────────────────────────────────────────────
                       │ No messages with Caleb yet
                       │
                       │  Write to Caleb…
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓ move · ⏎ open · [/] view · F10 menus · ⇥ checklist · m mark · w write · n next person · ? all
```

```text
Callouts (100x30, 0-based):
1. r6 c2-c13 Pile -- the row that is chosen is the page that shows
2. r2 c26-c44 Pages -- no Program, since Caleb sent the report alone, and no Changes
3. r17 c0-c11 Checklist -- a phase whose steps are all finished folds by itself
4. r25 c25-c50 Newest message -- says so when there is none
```

### Writing a note

Tab goes to the report. Shift and an arrow select the words, or the pointer drags over them, and Enter or the button `Comment` in the margin opens the note beside them. With nothing selected, Enter is about the word at the reading position. Letters go into the note, so the legend loses every letter key until the note is saved or put away. Esc puts it away and keeps what was written: Enter on its words brings it back. Another page, another person or a narrower terminal leaves it open: the note is there again when the report is. Until it is saved it does not go back with the report, and [the confirm says so](#what-would-stay-behind).

```wireframe 100x30 id=desk-note-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
To mark  5             │  Report  Run ✘  Program  Data
Lab ends in 41 min     │ ━━━━━━━━───────────────────────────────────────────────────────────────────
                       │ Noor Lindqvist  ✘ stopped · 15:06
▌ ✘ Noor Lindqvist     │ # Harbour Lights
  ✔ Caleb Osei         │
  ✔ Ilse Marchetti     │ [img] The lighthouse at Gull Quay, its lamp lit
  ◷ Dev Aranda         │
  ✔ Tove Brandt        │ Gull Quay at high tide, drawn by my program.
  ▸ Returned  4        │
  Not in yet  3        │ ## What it does
                       │
Before you return it   │ It reads the list of harbours and paints each
▾ Read  0/2            │ one at night: sky, lamp, then water. My program
  ◐ Report             │ works for every harbour in the file. The tide    │ Did you try Skerry
  ○ Margin note        │ sets how high the water is.                      │ Point? It st
▾ Run  0/2             │                                                  │ ▐Save  ⏎▌
  ✘ Run draw.py  failed│ ## What was hard
    Stops after 3 of 5 │
  ○ Second try         │ Making the light fade. I draw it in five steps,
▾ Decide  0/2          │ and each step is a bit darker. The code is in
  ○ Four questions     │ draw.py.
  ○ Send it back       │
                       ├────────────────────────────────────────────────────────────────────────────
                       │ Noor  15:12  Is the dark one a trick?
                       │
                       │  Write to Noor…
────────────────────────────────────────────────────────────────────────────────────────────────────
⏎ save · ⌃j new line · esc keep · F10 menus · ⇥ message
```

```text
Callouts (100x30, 0-based):
1. r15 c35-c59 Words -- selected, in `selection.fill`; the note is about them
2. r15 c76-c93 Note field -- grows as it is written
3. r17 c76-c84 Save -- the one solid button
4. r29 c0-c7 Key legend -- the note's keys, F10 and Tab alone, since letters go into the note
```

### After the note

The words keep a line under them, and the number of the note stands after the last one: in a circle, or as `[1]` where the terminal has ASCII only. The note has the same number. Enter on the words, or a click on the note, opens it again, now with `Delete` beside `Save`. Both steps of Read are ticked, so the phase folds.

```wireframe 100x30 id=desk-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
To mark  5             │  Report  Run ✘  Program  Data
Lab ends in 41 min     │ ━━━━━━━━───────────────────────────────────────────────────────────────────
                       │ Noor Lindqvist  ✘ stopped · 15:06
▌ ✘ Noor Lindqvist     │ # Harbour Lights
  ✔ Caleb Osei         │
  ✔ Ilse Marchetti     │ [img] The lighthouse at Gull Quay, its lamp lit
  ◷ Dev Aranda         │
  ✔ Tove Brandt        │ Gull Quay at high tide, drawn by my program.
  ▸ Returned  4        │
  Not in yet  3        │ ## What it does
                       │
Before you return it   │ It reads the list of harbours and paints each
▸ Read  ✔ 2/2          │ one at night: sky, lamp, then water. My program
▾ Run  0/2             │ works for every harbour in the file①. The tide   │ ① Did you try Skerry
  ✘ Run draw.py  failed│ sets how high the water is.                      │   Point? It stops there.
    Stops after 3 of 5 │
  ○ Second try         │ ## What was hard
▾ Decide  0/2          │
  ○ Four questions     │ Making the light fade. I draw it in five steps,
  ○ Send it back       │ and each step is a bit darker. The code is in
                       │ draw.py.
                       │
                       ├────────────────────────────────────────────────────────────────────────────
                       │ Noor  15:12  Is the dark one a trick?
                       │
                       │  Write to Noor…
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓←→ move · ⇧→ select · ⏎ comment · [/] view · F10 menus · ⇥ message · m mark · w write · ? all
```

```text
Callouts (100x30, 0-based):
1. r14 c0-c12 Checklist -- the phase is finished, so it has folded
2. r15 c56-c59 Reading position -- on `file`, the last of the words; the DocumentView has the focus
3. r15 c76-c93 Note -- in the DocumentView's own margin
4. r29 c0-c8 Key legend -- the report's keys first
```

### Someone already returned

Enter on Returned unfolds the names. Choosing one shows the report and the mark, to read and nothing else. With the cursor on Returned itself, the page has the names with their marks, and over them how many are still to mark.

```wireframe 100x30 id=desk-returned-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
To mark  5             │ Amara Whitlock  returned · Merit · 15:01
Lab ends in 41 min     ├────────────────────────────────────────────────────────────────────────────
                       │
  ✔ Noor Lindqvist     │ # Harbour Lights
  ✔ Caleb Osei         │
  ✔ Ilse Marchetti     │ My water moves up one row for every half metre of tide. I checked it
  ◷ Dev Aranda         │ with a ruler on the screen. The lamp was easy, the clouds were not.
  ✔ Tove Brandt        │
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
↑↓ move · ⏎ open · F10 menus · n next person · b brief · ? all · q quit
```

```text
Callouts (100x30, 0-based):
1. r10 c2-c14 Returned -- unfolded; the names are rows of the same List
2. r11 c4-c17 Row -- chosen, and the page shows the person at once; the pile keeps the focus
3. r2 c52-c56 Header -- the mark she got, and when
4. r7 c25-c32 Report -- there are no tabs, no message and no checklist, since nothing is left to do
```

### Nobody left

```wireframe 100x30 id=desk-empty-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
To mark  0             │
Lab ends in 41 min     │
                       │
  Nobody is waiting    │
▌ ▸ Returned  9        │
  Not in yet  3        │
                       │                                     ✔
                       │
                       │                     Everything that came in is marked
                       │                    Three people have not handed in yet.
                       │
                       │                          Amara Whitlock   Merit
                       │                          Jonas Pell       Pass
                       │                          Priya Sandoval   Merit
                       │                          Bram Kessel      Not yet
                       │                          Noor Lindqvist   Pass
                       │                          Caleb Osei       Merit
                       │                          Ilse Marchetti   Merit
                       │                          Dev Aranda       Not yet
                       │                          Tove Brandt      Pass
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
3. r10 c45-c77 Page -- Empty, without a button, since there is nothing to do
4. r13 c50-c63 Names -- text, in the order they were returned, each with the mark
```

### The desk at 40

The report has the focus. The arrows move the reading position, and the page scrolls with it. The top row has the way back, the person and how the newest run went, and the minutes left; F10 opens the menus over the page.

```wireframe 40x20 id=desk-open-40
‹ To mark  esc Noor ✘ stopped     41 min
 Report  Run ✘  Program  Data
━━━━━━━━────────────────────────────────
# Harbour Lights                       █
                                       █
[img] The lighthouse at Gull Quay, its █
lamp lit                               █
                                       █
Gull Quay at high tide, drawn by my    █
program.                               █
                                       █
## What it does                        █
                                       █
It reads the list of harbours and      │
paints each one at night: sky, lamp,   │
then water. My program works for every │
harbour in the file. The tide sets how │
high the water is.                     │
────────────────────────────────────────
↑↓←→ move · ⏎ comment · [/] view · ? all
```

```text
Callouts (40x20, 0-based):
1. r0 c0-c13 Back -- to the pile, which is a screen of its own at this width
2. r0 c20-c28 Header -- what the mark means
3. r0 c34-c39 Time -- until the lab ends
4. r1 c1-c13 Pages -- the same tabs as in the wide layout
5. r19 c0-c8 Key legend -- the report's keys first; `[` and `]` turn the page
```

The header of somebody else:

```wireframe 40x20 id=desk-next-40
‹ To mark  esc Caleb ✔ ran        41 min
 Report  Run ✔  Data
━━━━━━━━────────────────────────────────
# Harbour Lights

I began with the water, because it is
the same everywhere, and put the lamp on
last.










────────────────────────────────────────
↑↓←→ move · ⏎ comment · [/] view · ? all
```

```text
Callouts (40x20, 0-based):
1. r0 c15-c25 Header -- the first name, since the words after it need the room
2. r1 c1-c19 Pages -- no Program and no Changes
```

A note stands under the paragraph that it is about:

```wireframe 40x20 id=desk-note-40
‹ To mark  esc Noor ✘ stopped     41 min
 Report  Run ✘  Program  Data
━━━━━━━━────────────────────────────────
                                       █
[img] The lighthouse at Gull Quay, its █
lamp lit                               █
                                       █
Gull Quay at high tide, drawn by my    █
program.                               █
                                       █
## What it does                        █
                                       █
It reads the list of harbours and      │
paints each one at night: sky, lamp,   │
then water. My program works for every │
harbour in the file. The tide sets how │
high the water is.                     │
│ Did you try Skerry Point? It st      │
────────────────────────────────────────
⏎ save · ⌃j new line · esc keep
```

```text
Callouts (40x20, 0-based):
1. r15 c0-c18 Words -- selected
2. r17 c2-c31 Note -- under its paragraph, since the page has less than 64 columns
```

Esc goes one step back, to the pile, which has the focus. It has the room to say in words how each run went. Here Noor's second try has run, and Caleb's report has been open:

```wireframe 40x20 id=pile-40
Second Draft          Lab ends in 41 min

To mark  5

  ✔ Noor Lindqvist  ran
▌ ✔ Caleb Osei  ran
  ✔ Ilse Marchetti  ran · 3 notes
  ◷ Dev Aranda  second try to come
  ✔ Tove Brandt  ran · not read
  ▸ Returned  4
  Not in yet  3

Before you return Caleb's
▾ Read  1/2
  ✔ Report
  ○ Margin note
▸ Run  ✔ 1/1
▸ Decide  0/2
────────────────────────────────────────
↑↓ move · ⏎ open · ⇥ checklist · ? all
```

```text
Callouts (40x20, 0-based):
1. r5 c2-c18 Pile -- the words follow the name
2. r9 c2-c14 Returned -- Enter or a click unfolds the names under it, each with the mark it got
3. r13 c0-c10 Checklist -- the same three phases
4. r16 c0-c11 Folded phases -- Enter unfolds one
```

At this width the app passes `collapsed(true)` for Run and Decide, so the pile keeps its page. A checklist left to itself keeps a phase open until its steps are finished.

```wireframe 40x20 id=desk-returned-40
‹ To mark  esc Amara Merit        41 min

# Harbour Lights

My water moves up one row for every half
metre of tide. I checked it with a ruler
on the screen. The lamp was easy, the
clouds were not.










────────────────────────────────────────
n next person · F10 menus · ? all
```

```text
Callouts (40x20, 0-based):
1. r0 c15-c25 Header -- the mark she got
2. r4 c0-c7 Report -- there are no tabs here; nothing takes the focus
```

```wireframe 40x20 id=desk-empty-40
Second Draft          Lab ends in 41 min

To mark  0

  Nobody is waiting
▌ ▸ Returned  9
  Not in yet  3

                   ✔

   Everything that came in is marked
  Three people have not handed in yet.






────────────────────────────────────────
↑↓ move · ⏎ open · F10 menus · ? all
```

```text
Callouts (40x20, 0-based):
1. r4 c2-c18 Pile -- plain text over the last row of the list
```

## The run

The trace has the focus when the page opens. The harbour that stopped the program is already in view beside it. The row of the tabs says whose run it is and how it went, as it does on Program, Data and Changes.

```wireframe 100x30 id=run-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
 Report  Run ✘  Program  Data                                      Noor Lindqvist  ✘ stopped · 15:06
────────━━━━━━━─────────────────────────────────────────────────────────────────────────────────────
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
│  <module>                            draw.py:31 │ │     tide     1.7
│ ──────────────────── main ───────────────────── │ │     boats    ["Petrel", "Fulmar"]
│  21 │     for harbour in harbours:              │ │
│  22 │         sky(harbour["weather"])           │ │
│  23 ▌         lamp(harbour["lamp"]["colour"])   │ │
│  24 │         water(harbour["tide"])            │ │
╰─────────────────────────────────────────────────╯ │
────────────────────────────────────────────────────┴───────────────────────────────────────────────
From the brief: One harbour has no lamp. Your program should still draw it.

▐Ask for a second try  a▌
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓ move · ⏎ open · [/] view · F10 menus · ⇥ given · m mark · w write · esc report · ? all
```

```text
Callouts (100x30, 0-based):
1. r4 c0-c14 Printed -- ANSIText, with the program's own colours
2. r4 c54-c65 Drew -- Image; where a picture has no colour it is a box with its name
3. r7 c84-c97 Why it ends there -- plain text beside the picture, at 100 columns and more
4. r13 c3-c13 Why it stopped -- StackTrace in its ring, which is its title; it has the focus
5. r16 c1-c6 Frame -- the chosen call; a rule under the calls names it, and its code is under the rule, with the line that failed in red
6. r13 c54-c70 Given -- JSON with the one harbour the program stopped at; the whole file is on Data
7. r25 c0-c14 Brief -- the sentence that settles who is right
8. r27 c0-c24 Ask -- the one solid button of the screen
9. r29 c42-c48 Tab -- the legend names the part that Tab goes to
```

↓ goes to the next call. The calls stay where they are, and the rule and what is under it follow; `<module>` has no code in the trace:

```wireframe 100x30 id=run-frame-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
 Report  Run ✘  Program  Data                                      Noor Lindqvist  ✘ stopped · 15:06
────────━━━━━━━─────────────────────────────────────────────────────────────────────────────────────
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
│  main                                draw.py:23 │ │     lamp     null
│▌ <module>                            draw.py:31 │ │     tide     1.7
│ ────────────────── <module> ─────────────────── │ │     boats    ["Petrel", "Fulmar"]
│  There is no source to show here                │ │
│                                                 │ │
│                                                 │ │
│                                                 │ │
╰─────────────────────────────────────────────────╯ │
────────────────────────────────────────────────────┴───────────────────────────────────────────────
From the brief: One harbour has no lamp. Your program should still draw it.

▐Ask for a second try  a▌
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓ move · ⏎ open · [/] view · F10 menus · ⇥ given · m mark · w write · esc report · ? all
```

```text
Callouts (100x30, 0-based):
1. r17 c1-c10 Frame -- Enter or a double click opens Program at this line
```

### Asking for a second try

`a` puts the drafted message in the field, with the caret at its end. `w` opens the same field with the draft that was kept, or empty. Enter sends the text and Esc keeps it for later; both give the focus back to the view that had it. The line over the field is what the teacher answers: the newest message, or the file once it is here, and before the request the sentence of the brief.

```wireframe 100x30 id=run-draft-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
 Report  Run ✘  Program  Data                                      Noor Lindqvist  ✘ stopped · 15:06
────────━━━━━━━─────────────────────────────────────────────────────────────────────────────────────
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
│  <module>                            draw.py:31 │ │     tide     1.7
│ ──────────────────── main ───────────────────── │ │     boats    ["Petrel", "Fulmar"]
│  21 │     for harbour in harbours:              │ │
│  22 │         sky(harbour["weather"])           │ │
│  23 ▌         lamp(harbour["lamp"]["colour"])   │ │
│  24 │         water(harbour["tide"])            │ │
╰─────────────────────────────────────────────────╯ │
────────────────────────────────────────────────────┴───────────────────────────────────────────────
From the brief: One harbour has no lamp. Your program should still draw it.
To Noor
▌Look at Skerry Point in harbours.json. What is its lamp? Have another go, there is time.          ▐
────────────────────────────────────────────────────────────────────────────────────────────────────
⏎ submit · ⌃j new line · F10 menus · ⇥ trace · esc keep for later
```

```text
Callouts (100x30, 0-based):
1. r26 c0-c6 Field -- in the place of the button
2. r27 c1-c20 Draft -- text like any other: the teacher can change it before sending
3. r29 c0-c7 Key legend -- the field's keys, F10 and Tab, since letters go into the field
```

For the next 4 s the strip shows the teacher's own message and, in the third row, a [Spinner](../kinds/spinner.md):

```wireframe 100x30 id=run-asked-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
 Report  Run ✘  Program  Data                                  Noor Lindqvist  ◷ asked again · 15:06
────────━━━━━━━─────────────────────────────────────────────────────────────────────────────────────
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
│  <module>                            draw.py:31 │ │     tide     1.7
│ ──────────────────── main ───────────────────── │ │     boats    ["Petrel", "Fulmar"]
│  21 │     for harbour in harbours:              │ │
│  22 │         sky(harbour["weather"])           │ │
│  23 ▌         lamp(harbour["lamp"]["colour"])   │ │
│  24 │         water(harbour["tide"])            │ │
╰─────────────────────────────────────────────────╯ │
────────────────────────────────────────────────────┴───────────────────────────────────────────────
You  15:19  Look at Skerry Point in harbours.json. What is its lamp? Have another go, there is time.

⠋ Noor is reading it
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓ move · ⏎ open · [/] view · F10 menus · ⇥ given · m mark · w write · esc report · ? all
```

```text
Callouts (100x30, 0-based):
1. r25 c0-c9 Newest message -- in the place of the brief
2. r27 c2-c19 Waiting -- the spinner turns until the answer comes
```

Then the answer takes the place of the message, and the third row is empty until the upload begins, 2 s later.

### The second try arrives

The strip changes to the answer and the file. Nothing above it moves, and the focus stays where it is.

```wireframe 100x30 id=run-arriving-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
 Report  Run ✘  Program  Data                                  Noor Lindqvist  ◷ asked again · 15:06
────────━━━━━━━─────────────────────────────────────────────────────────────────────────────────────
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
│  <module>                            draw.py:31 │ │     tide     1.7
│ ──────────────────── main ───────────────────── │ │     boats    ["Petrel", "Fulmar"]
│  21 │     for harbour in harbours:              │ │
│  22 │         sky(harbour["weather"])           │ │
│  23 ▌         lamp(harbour["lamp"]["colour"])   │ │
│  24 │         water(harbour["tide"])            │ │
╰─────────────────────────────────────────────────╯ │
────────────────────────────────────────────────────┴───────────────────────────────────────────────
Noor  15:19  It says null! So there is no colour to ask for. One moment.

 PY    draw.py  Uploading · 60%  ███████░░░░░
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓ move · ⏎ open · [/] view · F10 menus · ⇥ given · m mark · w write · esc report · ? all
```

```text
Callouts (100x30, 0-based):
1. r25 c0-c10 Reply -- in the place of the brief and the button
2. r26 c1-c22 Second try -- Attachment, one row where it fits; its bar is full 10 s after the request
```

```wireframe 100x30 id=run-here-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
 Report  Run ✘  Program  Data                                       Noor Lindqvist  ◷ to run · 15:06
────────━━━━━━━─────────────────────────────────────────────────────────────────────────────────────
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
│  <module>                            draw.py:31 │ │     tide     1.7
│ ──────────────────── main ───────────────────── │ │     boats    ["Petrel", "Fulmar"]
│  21 │     for harbour in harbours:              │ │
│  22 │         sky(harbour["weather"])           │ │
│  23 ▌         lamp(harbour["lamp"]["colour"])   │ │
│  24 │         water(harbour["tide"])            │ │
╰─────────────────────────────────────────────────╯ │
────────────────────────────────────────────────────┴───────────────────────────────────────────────
Noor  15:19  It says null! So there is no colour to ask for. One moment.

 PY    draw.py  ✔ Here  ▐Run the second try  r▌
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓ move · ⏎ open · [/] view · F10 menus · ⇥ given · m mark · w write · esc report · ? all
```

```text
Callouts (100x30, 0-based):
1. r26 c1-c22 Second try -- Attachment with `done`
2. r27 c28-c50 Next step -- the solid button of this state
```

### After the second run

`r` empties "What it printed", and the lines come in one by one, with a spinner beside the title until the last. The other parts wait, and the strip keeps the answer and the file, without the button.

```wireframe 100x30 id=run-running-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
 Report  Run ✘  Program  Data                                       Noor Lindqvist  ◷ to run · 15:06
────────━━━━━━━─────────────────────────────────────────────────────────────────────────────────────
What it printed  run 2 · 15:19  ⠋                   │ What it drew  picture 4 of 5
Reading harbours.json: 5 harbours                   │   ▄▄▄    ▄              ▄▄
✓ Gull Quay      green lamp tide 3.1 m              │   █ █             ▀    ██
✓ Old Mole       red lamp   tide 2.4 m              │   ███        ▀          ▀▀
                                                    │   ███               ▀     ▄
                                                    │ ██████▄
                                                    │ ███████▄▄
                                                    │ ██████████
────────────────────────────────────────────────────┼───────────────────────────────────────────────
╭─ ✘ TypeError ─────────────────────── ▐Copy  c▌ ─╮ │ What it was given  harbour 4 of 5
│ 'NoneType' object is not subscriptable          │ │ ▌   name     "Skerry Point"
│                                                 │ │     weather  "clear"
│▌ main                                draw.py:23 │ │     lamp     null
│  <module>                            draw.py:31 │ │     tide     1.7
│ ──────────────────── main ───────────────────── │ │     boats    ["Petrel", "Fulmar"]
│  21 │     for harbour in harbours:              │ │
│  22 │         sky(harbour["weather"])           │ │
│  23 ▌         lamp(harbour["lamp"]["colour"])   │ │
│  24 │         water(harbour["tide"])            │ │
╰─────────────────────────────────────────────────╯ │
────────────────────────────────────────────────────┴───────────────────────────────────────────────
Noor  15:19  It says null! So there is no colour to ask for. One moment.

 PY    draw.py  ✔ Here
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓ move · ⏎ open · [/] view · F10 menus · ⇥ given · m mark · w write · esc report · ? all
```

```text
Callouts (100x30, 0-based):
1. r4 c0-c21 Printed -- the lines so far
2. r13 c3-c13 Why it stopped -- the first run's trace stays until the second run is over
```

Then the new picture shows, the changes take the place of the trace, and the strip offers the next step. The changes take no focus. If the trace or the button had it, "What it was given" has it now, and Shift-J and Shift-K page the changes from anywhere on Run.

```wireframe 100x30 id=run-second-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
 Report  Run ✔  Program  Data  Changes                                 Noor Lindqvist  ✔ ran · 15:19
────────━━━━━━━─────────────────────────────────────────────────────────────────────────────────────
What it printed  run 2 · 15:19                      │ What it drew  picture 4 of 5
Reading harbours.json: 5 harbours                   │   ▄▄▄    ▄              ▄▄
✓ Gull Quay      green lamp tide 3.1 m              │   █ █             ▀    ██
✓ Old Mole       red lamp   tide 2.4 m              │   ███        ▀          ▀▀
✓ Fennick        white lamp tide 0.9 m              │   ███               ▀     ▄
✓ Skerry Point   no lamp    tide 1.7 m              │ ██████▄
✓ Tarn Landing   amber lamp tide 2.0 m              │ ███████▄▄▄  ▄▄▄▄▄▄  ▄▄▄▄▄▄
Drew 5 pictures                                     │ █████████████▄▄█▀▀███▄▄█▀▀██
────────────────────────────────────────────────────┼───────────────────────────────────────────────
What changed  first try to second try               │ What it was given  harbour 4 of 5
 8 │ def lamp(colour):                            █ │ ▌   name     "Skerry Point"
 9 -     for step in range(5):                    █ │     weather  "clear"
10 -         glow(colour, 5 - step)               █ │     lamp     null
 9 +     for step in range(8):                    █ │     tide     1.7
10 +         glow(colour, 8 - step)               █ │     boats    ["Petrel", "Fulmar"]
 …   10 unchanged lines · def main():             █ │
21 │     for harbour in harbours:                 █ │
22 │         sky(harbour["weather"])              │ │
23 -         lamp(harbour["lamp"]["colour"])      │ │
23 +         if harbour["lamp"]:                  │ │
────────────────────────────────────────────────────┴───────────────────────────────────────────────
Every harbour is drawn, and the lamps fade in eight steps.

▐Mark and return  m▌
────────────────────────────────────────────────────────────────────────────────────────────────────
↓ move · [/] view · F10 menus · J/K changes · w write · esc report · n next person · b brief · ? all
```

```text
Callouts (100x30, 0-based):
1. r2 c9-c13 Page -- the mark follows the newest run
2. r4 c54-c65 Drew -- the harbour with no lamp, dark under the moon
3. r13 c0-c11 Changes -- Diff in a ScrollView, where the trace was; a line that changed has its colour over the whole width
4. r14 c58-c80 Given -- has the focus from the trace
5. r27 c0-c19 Next step -- the solid button of this state
```

### A first run that ended

The programs of Caleb, Ilse and Tove drew everything, so there is no trace and nothing to compare.

```wireframe 100x30 id=run-ended-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
 Report  Run ✔  Data                                                       Caleb Osei  ✔ ran · 15:08
────────━━━━━━━─────────────────────────────────────────────────────────────────────────────────────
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
↓ move · [/] view · F10 menus · w write · esc report · n next person · b brief · ? all · q quit
```

```text
Callouts (100x30, 0-based):
1. r2 c1-c19 Pages -- no Program and no Changes
2. r4 c0-c14 Printed -- has the whole left side, since there is no trace
3. r14 c58-c80 Given -- has the focus
4. r27 c0-c19 Next step -- the solid button of this state
```

### The run at 40

The trace has the focus and is first, since it is the question that the page answers. What the program was given, drew and printed follow in this order. Tab goes from the trace to the data and scrolls it into view; PgUp and PgDn scroll the page. The line "no lamp and no water: it stopped here" stands beside the picture.

```wireframe 40x20 id=run-40
‹ Report  esc Noor ✘ stopped      41 min
 Report  Run ✘  Program  Data
────────━━━━━━━─────────────────────────
╭─ ✘ TypeError ─────────── ▐Copy  c▌ ─╮█
│ 'NoneType' object is not            │█
│ subscriptable                       │█
│                                     │█
│▌ main                    draw.py:23 │█
│  <module>                draw.py:31 ││
│ ────────────── main ─────────────── ││
│  21 │     for harbour in harbours:  ││
│  22 │         sky(harbour["weather" ││
│     │           ])                  ││
│  23 ▌         lamp(harbour["lamp"]  ││
│     ▌           ["colour"])         ││
│  24 │         water(harbour["tide"] ││
│     │           )                   ││
│  25 │         save(harbour["name"]) ││
────────────────────────────────────────
↑↓ move · ⏎ open · a ask again · ? all
```

```text
Callouts (40x20, 0-based):
1. r0 c0-c12 Back -- to the report
2. r3 c3-c13 Why it stopped -- the first of the four parts
3. r19 c20-c30 Next step -- in the legend, since the button of the wide screen has no room here
```

```wireframe 40x20 id=run-frame-40
‹ Report  esc Noor ✘ stopped      41 min
 Report  Run ✘  Program  Data
────────━━━━━━━─────────────────────────
╭─ ✘ TypeError ─────────── ▐Copy  c▌ ─╮█
│ 'NoneType' object is not            │█
│ subscriptable                       │█
│                                     │█
│  main                    draw.py:23 │█
│▌ <module>                draw.py:31 ││
│ ──────────── <module> ───────────── ││
│  There is no source to show here    ││
│                                     ││
│                                     ││
│                                     ││
│                                     ││
╰─────────────────────────────────────╯│
                                       │
What it was given  harbour 4 of 5      │
────────────────────────────────────────
↑↓ move · ⏎ open · a ask again · ? all
```

```text
Callouts (40x20, 0-based):
1. r8 c1-c10 Frame -- chosen, with no code to show; the trace keeps its height, so what follows does not move
2. r17 c0-c16 Given -- under the trace
```

The field comes up from the dock, and the page keeps the rows that are left:

```wireframe 40x20 id=run-draft-40
‹ Report Noor ✘ stopped           41 min
 Report  Run ✘  Program  Data
────────━━━━━━━─────────────────────────
╭─ ✘ TypeError ─────────── ▐Copy  c▌ ─╮█
│ 'NoneType' object is not            │█
│ subscriptable                       ││
│                                     ││
│▌ main                    draw.py:23 ││
│  <module>                draw.py:31 ││
│ ────────────── main ─────────────── ││
│  21 │     for harbour in harbours:  ││
│  22 │         sky(harbour["weather" ││
│     │           ])                  ││
────────────────────────────────────────
To Noor
▌Look at Skerry Point in               ▐
▌harbours.json. What is its lamp? Have ▐
▌another go, there is time.            ▐
────────────────────────────────────────
⏎ submit · ⇥ trace · esc keep for later
```

```text
Callouts (40x20, 0-based):
1. r14 c0-c6 Field -- the strip takes the rows that the draft needs, three at most
2. r15 c1-c23 Draft -- broken into rows, so that its start stays in sight; the caret is at its end
```

After that the strip has four rows, and it stays on Run until `r`:

```wireframe 40x20 id=run-asked-40
‹ Report  esc Noor ◷ asked again  41 min
 Report  Run ✘  Program  Data
────────━━━━━━━─────────────────────────
╭─ ✘ TypeError ─────────── ▐Copy  c▌ ─╮█
│ 'NoneType' object is not            │█
│ subscriptable                       ││
│                                     ││
│▌ main                    draw.py:23 ││
│  <module>                draw.py:31 ││
│ ────────────── main ─────────────── ││
│  21 │     for harbour in harbours:  ││
│  22 │         sky(harbour["weather" ││
│     │           ])                  ││
────────────────────────────────────────
You  15:19  Look at Skerry Point in
harbours.json. What is its lamp? Have
another go, there is time.
⠋ Noor is reading it
────────────────────────────────────────
↑↓ move · ⏎ open · [/] view · ? all
```

```text
Callouts (40x20, 0-based):
1. r0 c19-c31 Header -- follows the work, as the row in the pile does
2. r14 c0-c9 Newest message -- the whole of it, on as many rows as it needs
3. r17 c2-c19 Waiting -- the spinner turns until the answer comes
```

```wireframe 40x20 id=run-arriving-40
‹ Report  esc Noor ◷ asked again  41 min
 Report  Run ✘  Program  Data
────────━━━━━━━─────────────────────────
╭─ ✘ TypeError ─────────── ▐Copy  c▌ ─╮█
│ 'NoneType' object is not            │█
│ subscriptable                       ││
│                                     ││
│▌ main                    draw.py:23 ││
│  <module>                draw.py:31 ││
│ ────────────── main ─────────────── ││
│  21 │     for harbour in harbours:  ││
│  22 │         sky(harbour["weather" ││
│     │           ])                  ││
────────────────────────────────────────
Noor  15:19  It says null! So there is
no colour to ask for. One moment.
 PY    draw.py
       Uploading · 60%  ███████░░░░░
────────────────────────────────────────
↑↓ move · ⏎ open · [/] view · ? all
```

```text
Callouts (40x20, 0-based):
1. r14 c0-c10 Reply -- in the place of the teacher's message
2. r16 c1-c22 Second try -- Attachment
```

```wireframe 40x20 id=run-here-40
‹ Report  esc Noor ◷ to run       41 min
 Report  Run ✘  Program  Data
────────━━━━━━━─────────────────────────
╭─ ✘ TypeError ─────────── ▐Copy  c▌ ─╮█
│ 'NoneType' object is not            │█
│ subscriptable                       ││
│                                     ││
│▌ main                    draw.py:23 ││
│  <module>                draw.py:31 ││
│ ────────────── main ─────────────── ││
│  21 │     for harbour in harbours:  ││
│  22 │         sky(harbour["weather" ││
│     │           ])                  ││
────────────────────────────────────────
Noor  15:19  It says null! So there is
no colour to ask for. One moment.

 PY    draw.py  ✔ Here
────────────────────────────────────────
↑↓ move · ⏎ open · r run it · ? all
```

```text
Callouts (40x20, 0-based):
1. r0 c19-c26 Header -- the file is here and has not run
2. r16 c1-c22 Second try -- Attachment with `done`; it has the row to itself
3. r19 c20-c27 Next step -- in the legend, since the strip has no room for the button
```

`r` starts a page that begins with "What it printed", and the strip goes:

```wireframe 40x20 id=run-running-40
‹ Report  esc Noor ◷ to run       41 min
 Report  Run ✘  Program  Data
────────━━━━━━━─────────────────────────
What it printed  run 2 · 15:19  ⠋
Reading harbours.json: 5 harbours
✓ Gull Quay      green lamp tide 3.1 m
✓ Old Mole       red lamp   tide 2.4 m

What it drew  picture 4 of 5
  ▄▄▄    ▄              ▄▄
  █ █             ▀    ██
  ███        ▀          ▀▀
  ███               ▀     ▄
██████▄
███████▄▄
██████████


────────────────────────────────────────
[/] view · m mark · F10 menus · ? all
```

```text
Callouts (40x20, 0-based):
1. r3 c0-c21 Printed -- first, since the lines are what comes in
2. r8 c0-c11 Drew -- the first run's picture, until the new one is there
```

After the last line the page is a new ScrollView, which starts at its top. A run that ended leaves out "What it was given" at this width, since Data has it too. So nothing on the page takes the focus, and the arrows scroll:

```wireframe 40x20 id=run-second-40
‹ Report  esc Noor ✔ ran          41 min
 Report  Run ✔  Program  Data  Changes
────────━━━━━━━─────────────────────────
What it drew  picture 4 of 5           █
  ▄▄▄    ▄              ▄▄             █
  █ █             ▀    ██              █
  ███        ▀          ▀▀             █
  ███               ▀     ▄            █
██████▄                                █
███████▄▄▄  ▄▄▄▄▄▄  ▄▄▄▄▄▄             │
█████████████▄▄█▀▀███▄▄█▀▀██           │
                                       │
What changed  first try to second try  │
 8 │ def lamp(colour):                 │
 9 -     for step in range(5):         │
10 -         glow(colour, 5 - step)    │
 9 +     for step in range(8):         │
10 +         glow(colour, 8 - step)    │
────────────────────────────────────────
[/] view · m mark · F10 menus · ? all
```

```text
Callouts (40x20, 0-based):
1. r0 c19-c23 Header -- follows the newest run
2. r3 c0-c11 Drew -- first now, since the picture is what the teacher waits for
3. r12 c0-c11 Changes -- then what it printed, further down
4. r19 c11-c16 Next step -- in the legend
```

A first run that ended has the same page without the changes:

```wireframe 40x20 id=run-ended-40
‹ Report  esc Caleb ✔ ran         41 min
 Report  Run ✔  Data
────────━━━━━━━─────────────────────────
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
[/] view · m mark · F10 menus · ? all
```

```text
Callouts (40x20, 0-based):
1. r3 c0-c11 Drew -- first, as after a second run
2. r12 c0-c14 Printed -- the only other part
3. r19 c11-c16 Next step -- in the legend
```

## Program

The code has the focus, and the arrows scroll it. Coming from a frame of the trace, the line of the frame is marked and in view. A bar stands beside the code when it is longer than the page, and under it when a line is wider.

```wireframe 100x30 id=program-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
 Report  Run ✘  Program  Data                                      Noor Lindqvist  ✘ stopped · 15:06
───────────────━━━━━━━━━────────────────────────────────────────────────────────────────────────────
draw.py                                                                                    ▐Copy  c▌
 9 │     for step in range(5):                                                                     ┃
10 │         glow(colour, 5 - step)                                                                ┃
11 │                                                                                               ┃
12 │ def water(tide):                                                                              ┃
13 │     for row in range(int(tide * 2)):                                                          ┃
14 │         sea(row)                                                                              ┃
15 │                                                                                               █
16 │                                                                                               █
17 │ def main():                                                                                   █
18 │     with open("harbours.json") as file:                                                       █
19 │         harbours = json.load(file)["harbours"]                                                █
20 │     print("Reading harbours.json:", len(harbours), "harbours")                                █
21 │     for harbour in harbours:                                                                  █
22 │         sky(harbour["weather"])                                                               █
23 │         lamp(harbour["lamp"]["colour"])                                                       █
24 │         water(harbour["tide"])                                                                █
25 │         save(harbour["name"])                                                                 █
26 │         tell(harbour)                                                                         █
27 │     print("Drew", len(harbours), "pictures")                                                  █
28 │                                                                                               █
29 │                                                                                               █
30 │ if __name__ == "__main__":                                                                    █
31 ▌     main()                                                                                    █
────────────────────────────────────────────────────────────────────────────────────────────────────
⇟ scroll · [/] view · F10 menus · m mark · esc report · n next person · b brief · ? all · q quit
```

```text
Callouts (100x30, 0-based):
1. r4 c0-c6 File -- the name of the file, over the code
2. r4 c91-c99 Copy -- copies the whole file
3. r27 c0-c3 The line of the frame -- marked at its number
```

```wireframe 40x20 id=program-40
‹ Report  esc Noor ✘ stopped      41 min
 Report  Run ✘  Program  Data
───────────────━━━━━━━━━────────────────
draw.py                        ▐Copy  c▌
19 │         harbours = json.load(file ┃
20 │     print("Reading harbours.json: ┃
21 │     for harbour in harbours:      ┃
22 │         sky(harbour["weather"])   ┃
23 │         lamp(harbour["lamp"]["col ┃
24 │         water(harbour["tide"])    ┃
25 │         save(harbour["name"])     ┃
26 │         tell(harbour)             ┃
27 │     print("Drew", len(harbours),  █
28 │                                   █
29 │                                   █
30 │ if __name__ == "__main__":        █
31 ▌     main()                        █
     ━━━━━━━━━━━━━━━━━────────────────
────────────────────────────────────────
⇟/→ scroll · [/] view · m mark · ? all
```

```text
Callouts (40x20, 0-based):
1. r16 c0-c3 The line of the frame -- the page ends with it, since the file does
2. r2 c15-c18 Scroll bar -- under the code, since some lines are wider than the page
```

## Data

```wireframe 100x30 id=data-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
 Report  Run ✘  Program  Data                                      Noor Lindqvist  ✘ stopped · 15:06
────────────────────────━━━━━━──────────────────────────────────────────────────────────────────────
▌ ▾ harbours  (5)
  │ ▸ 0  {name: "Gull Quay", weather: "cloudy", lamp: {…}, tide: 3.1, boats: […]}
  │ ▸ 1  {name: "Old Mole", weather: "clear", lamp: {…}, tide: 2.4, boats: […]}
  │ ▸ 2  {name: "Fennick", weather: "rain", lamp: {…}, tide: 0.9, boats: []}
  │ ▸ 3  {name: "Skerry Point", weather: "clear", lamp: null, tide: 1.7, boats: […]}
  │ ▸ 4  {name: "Tarn Landing", weather: "cloudy", lamp: {…}, tide: 2.0, boats: […]}


















────────────────────────────────────────────────────────────────────────────────────────────────────
↓ move · →← open · [/] view · F10 menus · m mark · esc report · n next person · b brief · ? all
```

```text
Callouts (100x30, 0-based):
1. r4 c2-c16 Object -- open; the count says how much is inside
2. r8 c4-c14 A closed value -- shows the start of what is inside; `lamp: null` is in view without opening anything
```

```wireframe 40x20 id=data-40
‹ Report  esc Noor ✘ stopped      41 min
 Report  Run ✘  Program  Data
────────────────────────━━━━━━──────────
▌ ▾ harbours  (5)
  │ ▸ 0  {name: "Gull Quay", weather: "…
  │ ▸ 1  {name: "Old Mole", weather: "c…
  │ ▸ 2  {name: "Fennick", weather: "ra…
  │ ▸ 3  {name: "Skerry Point", weather…
  │ ▸ 4  {name: "Tarn Landing", weather…









────────────────────────────────────────
↓ move · →← open · [/] view · ? all
```

```text
Callouts (40x20, 0-based):
1. r7 c4-c14 A closed value -- as much of the start as the row has room for
```

## Changes

Nothing takes the focus here, so the arrows scroll the page when it is longer than the screen.

```wireframe 100x30 id=changes-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
 Report  Run ✔  Program  Data  Changes                                 Noor Lindqvist  ✔ ran · 15:19
──────────────────────────────━━━━━━━━━─────────────────────────────────────────────────────────────
 8 │ def lamp(colour):
 9 -     for step in range(5):
10 -         glow(colour, 5 - step)
 9 +     for step in range(8):
10 +         glow(colour, 8 - step)
 …   10 unchanged lines · def main():
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 -         lamp(harbour["lamp"]["colour"])
23 +         if harbour["lamp"]:
24 +             lamp(harbour["lamp"]["colour"])
25 │         water(harbour["tide"])
26 │         save(harbour["name"])
27 │         tell(harbour)










────────────────────────────────────────────────────────────────────────────────────────────────────
[/] view · F10 menus · m mark · esc report · n next person · b brief · ? all · q quit
```

```text
Callouts (100x30, 0-based):
1. r5 c1-c16 Taken out -- the whole line has the colour; the number is the one in the first try
2. r7 c1-c16 Put in -- the number is the one in the second try
3. r9 c5-c22 Left out -- how many lines are the same in both, and where the next ones are
```

```wireframe 40x20 id=changes-40
‹ Report  esc Noor ✔ ran          41 min
 Report  Run ✔  Program  Data  Changes
──────────────────────────────━━━━━━━━━─
 8 │ def lamp(colour):                 █
 9 -     for step in range(5):         █
10 -         glow(colour, 5 - step)    █
 9 +     for step in range(8):         █
10 +         glow(colour, 8 - step)    █
 …   10 unchanged lines · def main():  █
21 │     for harbour in harbours:      █
22 │         sky(harbour["weather"])   █
23 -         lamp(harbour["lamp"]      █
               ["colour"])             █
23 +         if harbour["lamp"]:       █
24 +             lamp(harbour["lamp"]  █
                   ["colour"])         █
25 │         water(harbour["tide"])    █
26 │         save(harbour["name"])     │
────────────────────────────────────────
[/] view · m mark · F10 menus · ? all
```

```text
Callouts (40x20, 0-based):
1. r12 c3-c25 A long line -- goes on in the next row, with the same colour; its sign is on the first row only
```

## Mark and return

The questions have the focus, on the first one without an answer. The answers start empty; the drawing shows them half way. Tab goes on to the files and to the letter. In the header, the time after `second try` is when its file arrived. For anybody who has no second try the header says `first try` and the time of the run, as in `Caleb Osei · first try, 15:08`. `m` on this page returns the focus to the questions, from a file's toggle or from the letter, where Enter means something else; their legends list it as `m questions`.

```wireframe 100x30 id=mark-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
Mark and return  Noor Lindqvist · second try, 15:19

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
3 of 4 answered  [Send back   ]                     │                                              █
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
↓ move · space tick · ⏎ submit · [ back · ] next · F10 menus · ⇥ files · esc run · ? all
```

```text
Callouts (100x30, 0-based):
1. r8 c2-c31 Current question -- Questions in its `list` look; it has the focus
2. r14 c2-c26 Waiting -- every question is `required`, so Enter goes to the first one without an answer, from the top
3. r16 c18-c26 Send -- the button of Questions, with `submit`; off until all four are answered
4. r4 c54-c67 What goes back -- four [Toggles](../widgets/toggle.md) in the checkbox style; the file's name is the hint
5. r14 c54-c63 Letter -- a DocumentView with `edit`; the text is a draft the teacher changes
```

```text
── chars ──
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
Mark and return  Noor Lindqvist · second try, 15:19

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
3 of 4 answered  [Send back   ]                     │                                              █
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
↓ move · space tick · ⏎ submit · [ back · ] next · F10 menus · ⇥ files · esc run · ? all
── style ──
pppppppppppppppppppppppppppppppppppppp
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
bbbbbbbbbbbbbbbssssssssssssssssssssssssssssssssssss
p
g.sss.sss.ssss.sssssss.ssss..pp.ppp.ppp.............s.bbbbbbbbbbbbbb
g.sss.ssss.ssss.sss.ssssss.sssssss.sss.ssssssss.....s.aAa.ppp.pppppp.pppp.pppp.pppp
..pp.pppp...........................................s.....sssssssss
....................................................s.aAa.pppp.ppp.p.ppppppp
s.ffff.ffffff.ffff.ffff.ff.fffff.e..................s.....sssssssss
..BBB..aaa.ppppppp.pppppp...........................s.aAa.ppp.ppppppp.pp.pppppp.ppppp
..BBB..s.s.ppppp....................................s.....ssssssssssssssss
..BBB..aaa.FFFFFFFFFFFFFFF..........................s.s.s.pppp.ppppppp.pp.ppppppp
..BBB..s.s.pppppppp.................................s.....ssssssssssss
....................................................s.p
s.ppppp.pppp.pppp.pp.pppp.e.........................s.bbbbbbbbbb
....................................................s.pppppppppp...................................a
s.ss.s.ssssssss..ddddd.dddd...d.....................s..............................................a
....................................................s.pppppppppppppppppppppppppppppppppppppppppp...a
....................................................s.ppppppppppppppppppppppppppppppppppppppppppp..a
....................................................s.ppppppppppppppp..............................a
....................................................s..............................................a
....................................................s.ppppppppppppppppppppppppppppppppppppppppppp..a
....................................................s.pppppppppppppppppppppppppppppppppppppppppppp.a
....................................................s.ppppppppppppppppppppppppppppppppppppppppp....a
....................................................s.pppppppppppppppppppppp.......................a
....................................................s..............................................a
....................................................s.ppppppppppppppppppppppppppppppppppppppppppp..r
....................................................s.pppppppppppppppp.............................r
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
OsssssrrrOOOOOsssssrrrOsssssssrrrOsssssrrrOsssssrrrOOOssssssrrrOssssssrrrOOOssssrrrOssss
── legend ──
.  default
p  fg=primary -- text
r  fg=border -- a line or an empty track
b  fg=primary bold -- a name or a title
s  fg=secondary -- quiet text
g  fg=success -- the tick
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

All four questions are required, so Enter goes to the first one without an answer, from the top. Once every question has one, Enter asks before it sends. The question names the mark, counts the ticked files and names the student. The questions keep the focus, and the confirm takes the keys. It starts on Cancel, since nothing brings the work back once it is sent: Enter pressed once too often goes back to the questions, and `y` sends.

```wireframe 100x30 id=mark-confirm-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
Mark and return  Noor Lindqvist · second try, 15:19

✔ How far does draw.py get?  To the end             │ What goes back
✔ How well does the report explain the program?     │ [✓] The report with your note
  In part                                           │     report.md
✔ What should Noor work on next?                    │ [✓] What run 2 printed
  Missing values, Trying odd data                   │     run-2.txt
                                                    │ [✓] The picture of Skerry Point
4 Which mark does it get? *                         │     skerry-point.png
   1   ○ Merit    2   ◉ Pass    3   ○ Not yet       │ [ ] What changed in draw.py
                                                    │     changes.diff
4 of 4 answered  ▐Send back  ⏎▌                     │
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
                                                    │ For next time: what should it draw when the  │
                                                    │ tide is missing?                             │
────────────────────────────────────────────────────────────────────────────────────────────────────
 ⚠ Send Pass, 3 files and the letter to Noor?    ▐Send  y▌ ❯ Cancel  esc
```

```text
Callouts (100x30, 0-based):
1. r29 c3-c44 Confirm -- in the dock, in the place of the legend; it takes the keys
2. r10 c2-c26 Questions -- keeps the focus and draws as unfocused
3. r29 c59-c66 Cancel -- where the confirm starts
```

#### What would stay behind

A note that is written and not saved, and a message that is written and not sent, do not go back with the work, and nobody can finish them once it is sent. A row over the dock says what they are, and Cancel is the way back to them. It opens the note first, where there is one, or else puts the caret in the message; both have their text as it was left. This is the dock at 100 columns:

```text
 Not sent: 1 unsaved note and a message
────────────────────────────────────────────────────────────────────────────────────────────────────
 ⚠ Send Pass, 3 files and the letter to Caleb?    ▐Send  y▌ ❯ Back to the note  esc
```

And at 40:

```text
 Not sent: 1 unsaved note and a message
 ⚠ Send Pass and 2 files to Noor?
   ▐Send  y▌ ❯ Back to the note  esc
```

`y` sends the work without them.

### Sending

The files take the place of the ticks. They go one after the other, each with its bar. The answers and the letter are text to read from here on.

```wireframe 100x30 id=mark-sending-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
Mark and return  Noor Lindqvist · second try, 15:19

✔ How far does draw.py get?  To the end             │ What goes back
✔ How well does the report explain the program?     │  MD    report.md  ✔ Sent                     █
  In part                                           │  TXT   run-2.txt                             █
✔ What should Noor work on next?                    │        Uploading · 60%  ███████░░░░░         █
  Missing values, Trying odd data                   │  PNG   skerry-point.png  Waiting             █
✔ Which mark does it get?  Pass                     │                                              █
                                                    │                                              █
                                                    │                                              █
                                                    │                                              █
                                                    │                                              █
                                                    │ The letter                                   █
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
                                                    │ For next time: what should it draw when the  │
                                                    │ tide is missing?                             │
────────────────────────────────────────────────────────────────────────────────────────────────────
F10 menus · ⇟ scroll · esc run · n next person · b brief · ? all · q quit
```

```text
Callouts (100x30, 0-based):
1. r9 c2-c24 Answers -- text in the place of the questions, since nothing changes any more
2. r14 c54-c63 Letter -- text in one ScrollView with the files, since nothing changes any more; the ScrollView has the focus while rows are out of sight, and only then the legend has `⇟ scroll`
3. r5 c61-c69 Sent -- Attachment rows in the place of the ticks
4. r7 c61-c75 On its way -- one file after the other
5. r8 c79-c85 Waiting -- Attachment with `idle` and a word
```

### A file that fails

The third file stops at 60%.

```wireframe 100x30 id=mark-failed-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
Mark and return  Noor Lindqvist · second try, 15:19

✔ How far does draw.py get?  To the end             │ What goes back
✔ How well does the report explain the program?     │  MD    report.md  ✔ Sent                     █
  In part                                           │  TXT   run-2.txt  ✔ Sent                     █
✔ What should Noor work on next?                    │  PNG   skerry-point.png                      █
  Missing values, Trying odd data                   │        ✘ The connection was lost  ▐Retry▌  × █
✔ Which mark does it get?  Pass                     │                                              █
                                                    │                                              █
                                                    │                                              █
                                                    │                                              █
                                                    │                                              █
                                                    │ The letter                                   █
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
                                                    │ For next time: what should it draw when the  │
                                                    │ tide is missing?                             │
────────────────────────────────────────────────────────────────────────────────────────────────────
→ action · ⏎ retry · ⌦ remove · F10 menus · r try again · x go without it · esc later · ? all
```

```text
Callouts (100x30, 0-based):
1. r5 c61-c69 Sent -- the two files that arrived are not sent again
2. r8 c63-c85 Failed -- the reason, `Retry` and `×` on the second row
3. r8 c89-c93 Retry -- the attachment has the focus, so `Retry` is under its cursor: `Enter` presses it, `→` moves to `×` and `Delete` removes the file; `r` and `x` do the same from anywhere on the page
4. r8 c97 Without it -- the file stays here and the work counts as sent
```

### Mark and return at 40

The questions have the focus, and `[` and `]` move between them; `]` on the last one goes on to the files and the letter, which are [drawn below](#the-other-two-pages-at-40). The legend has `esc run` where it fits, and the top row has the key in any case.

```wireframe 40x20 id=mark-40
‹ Run  esc Noor, second try       41 min
 Questions  Goes back 3  Letter
━━━━━━━━━━━─────────────────────────────
✔ How far does draw.py get?  To the end
✔ How well does the report explain the
  program?
  In part

3 What should Noor work on next? *
   1   [✓] Missing values
   2   [ ] Names
   3   [✓] Trying odd data
   4   [ ] Comments

4 Which mark does it get? *

3 of 4 answered  [Send back   ]

────────────────────────────────────────
↓ move · space tick · ⏎ submit · ? all
```

```text
Callouts (40x20, 0-based):
1. r1 c12-c22 Pages -- the three parts, one at a time; the number is of files ticked
2. r8 c2-c31 Current question
```

```text
── chars ──
‹ Run  esc Noor, second try       41 min
 Questions  Goes back 3  Letter
━━━━━━━━━━━─────────────────────────────
✔ How far does draw.py get?  To the end
✔ How well does the report explain the
  program?
  In part

3 What should Noor work on next? *
   1   [✓] Missing values
   2   [ ] Names
   3   [✓] Trying odd data
   4   [ ] Comments

4 Which mark does it get? *

3 of 4 answered  [Send back   ]

────────────────────────────────────────
↓ move · space tick · ⏎ submit · ? all
── style ──
appppssssspbbbbssssssssssss......sssssss
.bbbbbbbbb..sssssssssss..ssssss
aaaaaaaaaaarrrrrrrrrrrrrrrrrrrrrrrrrrrrr
g.sss.sss.ssss.sssssss.ssss..pp.ppp.ppp
g.sss.ssss.ssss.sss.ssssss.sssssss.sss
..ssssssss
..pp.pppp
.
s.ffff.ffffff.ffff.ffff.ff.fffff.e
..BBB..aaa.ppppppp.pppppp
..BBB..s.s.ppppp
..BBB..aaa.FFFFFFFFFFFFFFF
..BBB..s.s.pppppppp
.
s.ppppp.pppp.pppp.pp.pppp.e
.
s.ss.s.ssssssss..ddddd.dddd...d
.
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
OsssssrrrOOOOOsssssrrrOsssssssrrrOssss
── legend ──
.  default
a  fg=accent -- an accent mark
p  fg=primary -- text
s  fg=secondary -- quiet text
b  fg=primary bold -- a name or a title
r  fg=border -- a line or an empty track
g  fg=success -- the tick
f  fg=focus bold -- the prompt of the question that has the focus
e  fg=error -- an error
B  fg=primary bg=surface -- a label on the raised fill
F  fg=focus bold underline -- the label that has the focus
d  fg=disabled -- off
O  fg=secondary bold -- a key in the legend
```

### The other two pages at 40

Goes back and the letter before the sending. `m` returns from both to the questions; beside the keys of the focused control the legend has no room to say so. The top row has the way back to Run.

```wireframe 40x20 id=mark-back-40
‹ Run  esc Noor, second try       41 min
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
space toggle · [/] view · ? all
```

```text
Callouts (40x20, 0-based):
1. r3 c0-c13 Toggle -- one for each file; Space ticks and unticks it
2. r19 c0-c11 The key of the toggle with the focus -- Space
```

```wireframe 40x20 id=mark-letter-40
‹ Run  esc Noor, second try       41 min
 Questions  Goes back 3  Letter
────────────────────────━━━━━━━━────────
Dear Noor,

Your second try draws all five harbours.
I like Skerry Point best: dark, with the
moon over the water.

Your report says that the program works
for every harbour. In the first try that
was not true. Run it on the whole file
before you write such a sentence.

For next time: what should it draw when
the tide is missing?

R. Hale
────────────────────────────────────────
↑↓←→ move · ⏎ edit · [/] view · ? all
```

```text
Callouts (40x20, 0-based):
1. r3 c0-c38 Letter -- a DocumentView with `edit`; it has the focus, and Enter starts editing
```

While the letter is being edited, `[`, `]` and `m` are typed into it, so the legend has only the way out and F10. Esc ends the editing, and those keys work again.

```wireframe 40x20 id=mark-letter-editing-40
‹ Run  esc Noor, second try       41 min
 Questions  Goes back 3  Letter
────────────────────────━━━━━━━━────────
Dear Noor,

Your second try draws all five
harbours. I like Skerry Point best:
dark, with the moon over the water.

Your report says that the program works
for every harbour. In the first try
that was not true. Run it on the whole
file before you write such a sentence.

For next time: what should it draw when
the tide is missing?

R. Hale
────────────────────────────────────────
esc done · F10 menus
```

```text
Callouts (40x20, 0-based):
1. r19 c0-c7 Done -- ends the editing; the next Esc goes to Run
```

The app turns to Goes back when it asks, so that the files are in sight, and stays there while they are sent. The confirm needs both rows of the dock, and its question leaves out the letter.

```wireframe 40x20 id=mark-confirm-40
‹ Run  esc Noor, second try       41 min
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







 ⚠ Send Pass and 3 files to Noor?
   ▐Send  y▌ ❯ Cancel  esc
```

```text
Callouts (40x20, 0-based):
1. r3 c0-c13 What goes back -- the second page
2. r18 c1-c32 Confirm -- the question on one row and its buttons on the next
```

```wireframe 40x20 id=mark-sending-40
‹ Run  esc Noor, second try       41 min
 Questions  Goes back 3  Letter
───────────━━━━━━━━━━━━━────────────────
 MD    report.md  ✔ Sent
 TXT   run-2.txt
       Uploading · 60%  ███████░░░░░
 PNG   skerry-point.png  Waiting











────────────────────────────────────────
[/] view · F10 menus · ? all
```

```text
Callouts (40x20, 0-based):
1. r5 c7-c21 On its way -- the bar has a row of its own
```

```wireframe 40x20 id=mark-failed-40
‹ Run  esc Noor, second try       41 min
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
1. r6 c7-c31 Failed -- the page opens by itself when a file fails
```

## After sending

The work has gone, and the desk shows the next person still to mark. The pile has the focus. The [Toast](../kinds/toast.md) stands over the message field and its line, so that the next person's newest message can be read, and leaves after 2.2 s.

```wireframe 100x30 id=desk-sent-100
 Second Draft  File  Work  Note  View
────────────────────────────────────────────────────────────────────────────────────────────────────
To mark  4             │  Report  Run ✔  Data
Lab ends in 41 min     │ ━━━━━━━━───────────────────────────────────────────────────────────────────
                       │ Caleb Osei  ✔ ran · 15:08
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
                       │                 ╭────────────────╮
                       │                 │ ✔ Sent to Noor │
                       │                 ╰────────────────╯
                       ├────────────────────────────────────────────────────────────────────────────
                       │ No messages with Caleb yet
                       │
                       │  Write to Caleb…
────────────────────────────────────────────────────────────────────────────────────────────────────
↑↓ move · ⏎ open · [/] view · F10 menus · ⇥ checklist · m mark · w write · n next person · ? all
```

```text
Callouts (100x30, 0-based):
1. r21-r23 c41-c58 Toast -- says that the work has gone; it takes no focus
2. r5 c2-c13 Pile -- on the next person still to mark; Noor is now under Returned
3. r25 c25-c50 Newest message -- nobody has written yet
```

```wireframe 40x20 id=desk-sent-40
‹ To mark  esc Caleb ✔ ran        41 min
 Report  Run ✔  Data
━━━━━━━━────────────────────────────────
# Harbour Lights

I began with the water, because it is
the same everywhere, and put the lamp on
last.







           ╭────────────────╮
           │ ✔ Sent to Noor │
           ╰────────────────╯
────────────────────────────────────────
↑↓←→ move · ⏎ comment · [/] view · ? all
```

```text
Callouts (40x20, 0-based):
1. r15-r17 c11-c28 Toast -- the same notice, over the foot of the page
```

## States without a drawing

- The brief, All keys and All messages open over the page: see [Moving between the screens](#moving-between-the-screens).
- At the end of the lab only the words over the pile change, to `The lab is over` and `over`.

## Moving between the screens

| From                                             | To                             | Key                                                  | Click                                       | Focus after                                                                                                                                                               |
| ------------------------------------------------ | ------------------------------ | ---------------------------------------------------- | ------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| any page                                         | page beside it                 | `[` and `]`                                          | its tab                                     | Run: the trace, or "What it was given" where there is none, at 40 nothing; Program: the code; Data: the data; Report: the pile at 100, the report at 40; Changes: nothing |
| pile                                             | a person's report              | ↑ ↓ at 100; Enter at 40                              | the row                                     | stays in the pile at 100; the report at 40                                                                                                                                |
| pile, on Returned                                | the names, or folded again     | Enter                                                | the row                                     | stays in the pile                                                                                                                                                         |
| any screen                                       | next person's report           | `n`                                                  | Next person, in Work                        | the pile at 100; the report at 40                                                                                                                                         |
| Run                                              | Report                         | Esc                                                  | the Report tab; `‹ Report` at 40            | the pile at 100; the report at 40, at the place where it was left                                                                                                         |
| Program, Data, Changes                           | Report                         | Esc                                                  | the Report tab; `‹ Report` at 40            | as from Run                                                                                                                                                               |
| Report at 40                                     | pile                           | Esc                                                  | `‹ To mark`                                 | the pile, on this person                                                                                                                                                  |
| Run, on a frame                                  | Program, the line of the frame | Enter                                                | a double click on the frame                 | the code                                                                                                                                                                  |
| Run                                              | message field                  | `a`, `w`                                             | the button; Write, in Note                  | the field                                                                                                                                                                 |
| message field                                    | where it was opened            | Enter, Esc                                           |                                             | the view that had it before                                                                                                                                               |
| Run, the file is here                            | the second run                 | `r`                                                  | the button                                  | "What it was given", if the trace or the button had it; at 40 none                                                                                                        |
| any page                                         | Mark and return                | `m`                                                  | the button on Run; Mark and return, in Work | the first question without an answer, else the last                                                                                                                       |
| Mark and return                                  | Run                            | Esc                                                  | `‹ Run` at 40                               | as from a tab                                                                                                                                                             |
| Mark and return                                  | Confirm                        | Enter, all four answered                             | Send back                                   | stays in the questions                                                                                                                                                    |
| Confirm                                          | Mark and return                | Esc, or Enter on Cancel                              | Cancel                                      | stays in the questions                                                                                                                                                    |
| Confirm, with something unsent                   | Report                         | Esc, or Enter on Back to the note, or to the message | Back to the note, or to the message         | the note, or the message field; at 40 the field in the messages                                                                                                           |
| Confirm                                          | sending                        | `y`, or Enter on Send                                | Send                                        | the letter if it scrolls, else none                                                                                                                                       |
| sending                                          | a file failed                  | by itself                                            |                                             | to the failed file if nothing has it, else stays                                                                                                                          |
| any page, while files are sent or one has failed | Mark and return                | `m`                                                  | Mark and return, in Work                    | the letter if it scrolls, else none; after a failure the failed file                                                                                                      |
| sending                                          | desk, next person              | by itself, after the letter                          |                                             | as with `n`; with nobody left the pile                                                                                                                                    |

At 40 the last steps have a page of their own:

| State                                                         | Page of Mark and return                           | Focus                                    |
| ------------------------------------------------------------- | ------------------------------------------------- | ---------------------------------------- |
| Confirm                                                       | Goes back                                         | the confirm has the keys                 |
| Cancel                                                        | Questions                                         | the questions, where they were           |
| Back to the note, or to the message                           | none: the report shows                            | the note, or the message field           |
| sending                                                       | Goes back                                         | none                                     |
| a file failed                                                 | Goes back, also when Questions or Letter was open | the failed file, if nothing has it       |
| opened again with `m` while files are sent or after a failure | Goes back                                         | none, or after a failure the failed file |

Where nothing has the focus, the page's ScrollView has the keys.

Esc always closes the nearest thing first: a menu, an overlay, a note, a selection, then the page. On the report at 100, with neither of the two, it does nothing. It never quits.

| Key              | Does                                                                                          | Where                                |
| ---------------- | --------------------------------------------------------------------------------------------- | ------------------------------------ |
| `b`              | opens the brief                                                                               | everywhere                           |
| `w`              | puts the caret in the message field; at 40 opens the messages                                 | Report and Run                       |
| `a`              | puts the drafted message in the field if it is empty                                          | Run, until a second try is asked for |
| `r`              | runs the second try once it is here; sends the failed file again                              | Run; Mark and return                 |
| `m`              | opens Mark and return; on that page, returns the focus to the questions                       | any page of a person still to mark   |
| `x`              | goes without the failed file, as its `×` does                                                 | Mark and return, once a file failed  |
| `n`              | next person still to mark; after the last one the first; off when nobody else is left to mark | everywhere                           |
| Shift-J, Shift-K | page the changes on Run and the report on the desk, when they are longer than their place     | at 100                               |
| `?`              | all the keys                                                                                  | everywhere                           |
| F10              | the menus                                                                                     | everywhere                           |
| `q`              | quits at once; the next start begins at the opening screen again                              | everywhere                           |

A legend lists the keys of the view with focus, then those of the views around it, Tab with the name of the part that it goes to, and then the keys above. Where they do not all fit, the least wanted drop: first `q`, `b`, `n` and `w`, last the step that comes next and `?`. At 40, F10 and `m` drop before the keys of the view with focus, scrolling drops before them while no view has it, and `[/] view` before the keys that move in a trace, choose an answer or send, since the tabs are in sight.

A letter belongs to the text while a note, a message or the letter is being written, so none of these work there except F10. The kinds keep their own keys: `c` copies a trace, 1 to 9 tick a choice. A key that is off is missing from the legend, and its menu item is grey.

The menus hold the same commands, each with its key:

| Menu         | Items                                                                                                                                                                     |
| ------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Second Draft | All keys `?`, Quit `q`                                                                                                                                                    |
| File         | Open the brief `b`                                                                                                                                                        |
| Work         | Ask for a second try `a`, Run the second try `r`, or Send the failed file again `r` once one failed, Mark and return `m`, Go without the failed file `x`, Next person `n` |
| Note         | Write to the student `w`, All messages                                                                                                                                    |
| View         | Report, Run, Program, Data, Changes, with `✔` at the page that shows                                                                                                      |

Three things open in an [Overlay](../kinds/overlay.md) over the page. Each closes with Esc and gives the focus back:

- **The brief** has its title and its text, in a ScrollView. Nothing in it takes the focus, so the ScrollView has the keys. `b` closes it too.
- **All keys** lists the table above, one row for each key, in a ScrollView of the same kind. `?` closes it too.
- **Messages** has every message with this person, the newest at the bottom, and the field under them with the focus. Enter sends and leaves it open. `w` opens it at 40, and All messages at both widths.

## State

An `Application` has no event for time. It reads the time only as `TimelineContext.now`, the time of the last beat. So the model keeps what the teacher did and when, and the page works out the rest from those times and `now`.

Three `TimelineView`s stand round the app, one in the other. The outer one beats once a minute, for the minutes left, and every 100 ms while a key press can start something that takes time: while the message field has the focus, a second try waits to be run, a file has failed, or the confirm asks. The next beats every 100 ms while an answer, an upload or a run is under way, and the inner one every 60 ms while a sending is, since every beat evaluates the whole screen and nothing shown moves faster. The two inner ones beat once more at the end, which the model can tell from the times it keeps, so that the end shows even when it falls between two beats. A key press that starts something stores the time of the last beat, at most 100 ms old, rounded down to a multiple of 20 ms. Every other beat falls on a whole multiple of its interval, so a scenario replays exactly.

| State                                                                  | Owner           | Note                                                                                                                            |
| ---------------------------------------------------------------------- | --------------- | ------------------------------------------------------------------------------------------------------------------------------- |
| when each thing was asked, run, sent, tried again or left out with `×` | the app's model | for each person                                                                                                                 |
| notes, messages of the teacher, answers, ticks                         | the app's model | for each person; kept when the teacher leaves the screen                                                                        |
| the draft in the message field                                         | the app's model | for each person, so that `a` can fill it and Esc keeps it                                                                       |
| the letter                                                             | the app's model | only once the teacher has typed in it; until then it is the draft. Its caret starts at the end                                  |
| the person and the page last chosen, and when                          | the app's model | what shows follows from it, see below                                                                                           |
| whether Returned is unfolded                                           | the app's model | folded at the start; the names are rows of the List                                                                             |
| the confirm: whether it shows                                          | the app's model |                                                                                                                                 |
| chosen frame                                                           | the app's model | starts at the frame that failed                                                                                                 |
| how far the changes are scrolled                                       | the app's model | Shift-J, Shift-K and the wheel write it                                                                                         |
| how far Run is scrolled at 40                                          | the app's model | `r` and the ScrollView write it; the page after the run has a value of its own, which starts at 0                               |
| notes that are written and not saved                                   | the app's model | for each person; DocumentView writes them through `commentDrafts`, the confirm counts them, and its way back opens the last one |
| reading position, selected words                                       | DocumentView    | a report stays mounted once opened, so it keeps both                                                                            |
| the cursor and the open rows of the data                               | JSON            | a Data page stays mounted once opened; on Run the value is one harbour, so all rows show                                        |
| the question that is unfolded                                          | the app's model | starts at the first one without an answer                                                                                       |
| the lit button of the confirm                                          | Confirm         | starts on Cancel                                                                                                                |
| the checklist's folds and cursor                                       | Checklist       | at 40 the app sets `collapsed` for Run and Decide                                                                               |
| other scroll positions and the focus                                   | the views       | a page keeps its place while the app runs                                                                                       |

At the desk, Tab goes through the pile, the checklist, the report and the message field, in that order; at 40 the report is alone on its page. The drawings show the legend of the view each page opens on. The legend at 100 changes with the focus:

| Focus                              | Legend                                                                                               |
| ---------------------------------- | ---------------------------------------------------------------------------------------------------- |
| the checklist                      | `↓ move · ⏎/← fold · → unfold · [/] view · F10 menus · ⇥ report · m mark · w write · ? all`          |
| the report                         | `↑↓←→ move · ⇧→ select · ⏎ comment · [/] view · F10 menus · ⇥ message · m mark · w write · ? all`    |
| the report, with words selected    | `↑↓←→ move · ⇧→ select · ⏎ comment · esc cancel · [/] view · F10 menus · ⇥ message · m mark · ? all` |
| a note that is being written       | `⏎ save · ⌃j new line · esc keep · F10 menus · ⇥ message`                                            |
| a file's toggle on Mark and return | `space toggle · F10 menus · ⇥ next file · m questions · esc run · n next person · b brief · ? all`   |
| the letter                         | `↑↓←→ move · ⏎ edit · F10 menus · ⇥ questions · m questions · esc run · n next person · ? all`       |
| the letter while it is edited      | `esc done · F10 menus · ⇥ questions`                                                                 |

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

| Step           | Active `◐`             | Done `✔`                                                                                             |
| -------------- | ---------------------- | ---------------------------------------------------------------------------------------------------- |
| Report         | from the start         | with the first saved note, or on leaving the report for another tab                                  |
| Margin note    |                        | with the first saved note                                                                            |
| Run draw.py    |                        | when the newest run reached its end; until then `✘` and `failed`, with `Stops after 3 of 5` under it |
| Second try     | from the request       | when its file is here                                                                                |
| Four questions | from the first answer  | with the fourth                                                                                      |
| Send it back   | while it is being sent | with the letter                                                                                      |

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

- **The second try comes while another page or person shows.** A toast says `✔ Noor's second try is here`, and her row gets its new mark. The strip stays on Run, whatever page shows, and has the button when the teacher comes back. Her Run page needs no toast, and opening it ends one that shows.
- **The second run goes on while another page or person shows.** Its lines are there on return.
- **The sending ends while another page or person shows.** The toast comes and the counts change. Another person's page stays as it is. On a page of Noor's, her report shows as that of a returned student.
- **A file fails while another page or person shows.** The toast says `✘ Not everything reached Noor`, and her row has `⚠`.

## Asking, sending and taking back

**The request.** The first message to a student whose newest run stopped and who has not been asked yet, which in the demo is Noor alone, is the request, whether it began with `a` or `w`. After it `a` is off for this person, and more messages are only messages: they get no answer. `a` is off from the start for Dev, whose second try never comes in the demo, and for everybody whose program ran.

**The second run.** `r` works once for a file. After it the key is off, and the next step is `m`.

**A failed file.** The teacher has three ways on. `Retry` or `r` sends this file alone again, and it arrives. `×` goes without it: the work counts as sent, with the toast `✔ Sent to Noor, without skerry-point.png`. Esc, or leaving in any other way, keeps it for later: Noor stays in the pile with `⚠`, and Mark and return opens again on the same files, where the failed one still says `The connection was lost` and has `Retry` and `×`.

**Taking back.** A note can be changed or deleted as [DocumentView](../kinds/doc.md) has it, until the work is sent. A message has gone and cannot be taken back; Enter in the field is the decision. Sending the work back cannot be undone either, which is why the confirm asks first, starts on Cancel and says what would stay behind. The app has no undo key; the fields have their own. A person who was returned cannot be sent to again, and `m`, `w`, `a` and `r` are off there.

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

1. **Notes and messages share no column.** DocumentView draws its margin itself and only beside its own rows. The chosen picture had one column with the notes above and the talk with Noor below. The message is under the report here, and a note scrolls away with its words.
2. **A row of the pile is one line.** The picture had two, the name and "stopped · 1 note". [List](../kinds/list.md) has one line for each row, so at 23 cells there is room for the mark and the name. What the mark means is in the header of the open person. Rows of two lines would say it for everybody at once; they are a wish for List.
3. **The pile has no folded groups.** Returned is a row that the app folds, with the names as more rows, so ← and → do not work on it. Not in yet is a line of text. [Tree](../kinds/tree.md) folds, but has no place for a mark and a count at the right.
4. **The menu bar has no room for a title or a clock.** Its strip holds menus and nothing else. The app's name is its first menu, and the minutes are over the pile.
5. **No key for the next heading.** The report has headings, but DocumentView has no key that goes to the next one and does not say where the reader is. `]` turns the page, and the checklist goes by the first note or by leaving the report.
6. **No notes on a trace or on code.** The picture had a second note, on line 23. [StackTrace](../kinds/stacktrace.md) and Code take none, and `c` copies there. The question goes to Noor in the message instead.
7. **The keys of a failed file push out keys of the page.** [Attachment](../kinds/attachment.md) is a Tab stop once it has `Retry` and `×`, and the graph gives it the focus on this screen when nothing else has it. Its three keys come first in the legend, so `n next person`, `b brief` and `⇟ scroll` leave it at 100 columns. `PageDown` still scrolls the letter, which shares one ScrollView with the files once the work is sent.
8. **Questions cannot be read only.** Once the files are on their way the answers must not change, and Questions has no such state and no look for it. The demo shows the four answers as text instead. A wish for Questions.
9. **Two solid buttons while the confirm asks.** Questions keeps `Send back` solid under the Confirm, whose own `Send` is solid too, and the [guide](../guide.md) allows one on a screen. Questions has no way to draw its button quiet while something else has the keyboard. At 40 columns the questions are out of sight by then. Questions also shows `⏎` on `Send back` while a file or the letter has the focus, where Enter does something else. A wish: the key shows only while the questions have the focus.
10. **A key press has no time.** The app cannot ask when a key was pressed, so it beats ten times a second while a press can start something. A wish: a key handler that can read the time of the press. Then the app needs only the beat of the minute until something is under way.
11. **Two things the app asks of DocumentView are not in its reference.** `commentDrafts` gives the app the notes that are not saved, and `startsAtEnd()` puts the caret of the letter after its last word. [DocumentView](../kinds/doc.md#open-questions) offers both.
12. **No upright line.** The line between the pile and the page, and the one between the two columns of the run, have joints with the lines that cross them. The library has no upright rule and gives a program no colour for a line, so the app writes them as quiet text.
13. **The newest message is not a Message.** [Message](../kinds/message.md) takes more rows than the strip can give beside the next step. The strip writes the name, the time and the words in one line instead; All messages shows them as messages.
14. **Code has no colours of its own.** Program, the trace and the comparison show the program in the text colour, because the library ships no grammar for Python.
15. **JSON names only the arrows that move.** On its first row the legend says `↓ move`, where the pile and the trace say `↑↓ move` on every row.
