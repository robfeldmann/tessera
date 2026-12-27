---
kind: view
status: implemented
wire: checklist
swift: Checklist
page: Work
group: work
milestone: 5
cells: drawn
described: true
props:
- mode
- note
- phases
---

# Checklist

The steps of a piece of work and how far each has come: what a teacher does before marked work goes back, the jobs of a release, the stages of a move. A person reads it; the program ticks the steps off as they happen.

TSP reference: `elements/work.md#checklist`.

For boxes a person ticks, use [Toggles](../widgets/toggle.md) with the checkbox style in a [Field](field.md). For one amount, use [Progress](progress.md).

## Prior art

- **HIG.** [Disclosure controls](https://developer.apple.com/design/human-interface-guidelines/disclosure-controls) hide detail until it is asked for and keep the heading in sight. Copy: a finished stage folds to its heading, which still says how much it held.
- **Things and Reminders** count the open tasks of a list beside its name. Copy the count beside the title.
- **[Taskwarrior](https://taskwarrior.org/docs/)** keeps waiting and blocked tasks apart from the ones that can be started. Copy the split, each with a mark of its own.

## Anatomy

```wireframe 80x10 id=anatomy
▸ Read the work  ✔ 3/3
▾ Mark it  1/4
  ✔ Run draw.py on all five harbours
  ◐ Comment on the report
  ⚠ Choose a mark
    Question 4 has no answer yet
  ○ Write the note to Noor
▾ Send it back  1/2
  ○ Attach the marked report
  ⊘ Print a copy for the folder  dropped
```

```text
Callouts (80x10, 0-based):
1. r0 c0-c21 Finished phase -- folded to its row; the tick says that all of it is done
2. r1 c0-c8 Phase -- the disclosure in `secondary`, the title `primary` bold; content, wraps
3. r1 c11-c13 Count -- steps done and dropped, of all; `secondary`
4. r2 c2-c35 Done -- `success` tick, and struck text in `secondary`
5. r3 c2-c24 Active -- `accent` mark, `primary` bold; it holds still
6. r4 c2-c16 Blocked -- `warning` mark, the text `primary`
7. r5 c4-c31 Note -- under its step; `warning` when blocked, else `secondary`
8. r6 c2-c25 Pending -- `secondary` ring, the text `primary`
9. r9 c2-c39 Dropped -- `⊘`, struck text in `secondary`, two blanks and the word `dropped`, not struck, in `secondary`
```

```text
── chars ──
▸ Read the work  ✔ 3/3
▾ Mark it  1/4
  ✔ Run draw.py on all five harbours
  ◐ Comment on the report
  ⚠ Choose a mark
    Question 4 has no answer yet
  ○ Write the note to Noor
▾ Send it back  1/2
  ○ Attach the marked report
  ⊘ Print a copy for the folder  dropped
── style ──
s.bbbb.bbb.bbbb..g.sss
s.bbbb.bb..sss
..g.xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
..a.bbbbbbb.bb.bbb.bbbbbb
..w.pppppp.p.pppp
....wwwwwwww.w.www.ww.wwwwww.www
..s.ppppp.ppp.pppp.pp.pppp
s.bbbb.bb.bbbb..sss
..s.pppppp.ppp.pppppp.pppppp
..s.xxxxxxxxxxxxxxxxxxxxxxxxxxx..sssssss
── legend ──
.  default
s  fg=secondary -- a disclosure, a count, a ring, or the `⊘` and the word of a dropped step
b  fg=primary bold -- the title of a phase, or the active step
g  fg=success -- the tick
a  fg=accent -- an accent mark
w  fg=warning -- a blocked step's mark and note
p  fg=primary -- text
x  fg=secondary strikethrough -- the text of a finished or a dropped step
```

- **Order.** Steps stay where the program puts them; a finished one does not sink.
- **What stands out.** The active step is the one bold line among the steps, so it is found first.
- **A finished step** has its green tick and struck text in `secondary`, as on a paper list (owner decision, 2026-12-25). A dropped step is struck too; its mark and its word tell the two apart.
- **A dropped step** has `⊘` (`[-]` in ASCII), struck text, then two blanks and the word `dropped`, not struck, in `secondary`, in every charset and without colour (owner decision, 2026-12-25). The word follows the last word of the text, and moves whole to the row below, under the text, when it and its blanks do not fit; a note comes after it. The popover does the same at its own width. Nothing cuts a step to one row, and the capsule and a reminder, which show only unfinished steps, never name a dropped one. A tool reads the step as its text, a comma and `dropped`.
- **Count.** Dropped steps count as finished, since nobody is waiting for them.

## Shape

| `mode`           | Looks like                                         | For                                  |
| ---------------- | -------------------------------------------------- | ------------------------------------ |
| `full` (default) | phases with their steps                            | a page or a card about the work      |
| `hud`            | one capsule: the current step and the count of all | a bar that is always in sight        |
| `reminder`       | one row: how many steps are open, then those steps | a last look before something is sent |

- **One phase without a title** has no row of its own, and its steps start at the left edge.
- **Folding.** A phase is folded while all its steps are finished and unfolded otherwise, unless its `collapsed` says so. It folds as its last step is finished on the screen. Once a person has folded or unfolded it, their choice holds as long as the list is there.
- **An unknown status** reads as pending.
- **Current step** in the capsule: the first active one, else the first pending one, else the first blocked one, else `All done`.

## State model

| State         | Owner     | Type                                              | Reset or clamp rule                                                                                                               |
| ------------- | --------- | ------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------- |
| step status   | program   | `pending`, `active`, `done`, `dropped`, `blocked` | redrawn with each update                                                                                                          |
| fold          | NodeState | `Bool` for each phase, by its `id`                | unset, so the rule under Shape decides, until a person folds; dropped when the phase goes                                         |
| cursor        | NodeState | phase `id`                                        | the first phase, in the popover that of the current step; the nearest one left when its phase goes: the closest above, else below |
| capsule open  | NodeState | `Bool`                                            | closed at first and when the mode changes                                                                                         |
| reminder open | NodeState | `Bool`                                            | closed at first                                                                                                                   |
| popover rows  | NodeState | how many rows stand above the first in sight      | the fewest that show the current step when the popover opens; clamped to the rows there are                                       |

## States

### At 40 columns, with long steps

```wireframe 40x9 id=long-40
▾ Mark it  1/3
  ✔ Run draw.py on all five harbours and
    once with an empty file
  ◐ Comment on the report: what a reader
    would still want to know
  ⚠ Choose a mark
    Question 4 has no answer yet
▾ Send it back  0/1
  ○ Attach the marked report
```

```text
Callouts (40x9, 0-based):
1. r1-r2 c4-c39 Step -- wraps under its first letter, never under its mark
```

### A dropped step that wraps, or has a note

```wireframe 40x6 id=dropped-40
▾ Send it back  2/3
  ○ Attach the marked report
  ⊘ Print a second copy for the folder
    dropped
  ⊘ Scan the old chart  dropped
    Noor has a clean one
```

```text
Callouts (40x6, 0-based):
1. r3 c4-c10 Word -- whole on a row of its own, under the text
2. r4 c24-c30 Word -- after the text, two blanks on
3. r5 c4-c23 Note -- under the step and its word
```

```text
── chars ──
▾ Send it back  2/3
  ○ Attach the marked report
  ⊘ Print a second copy for the folder
    dropped
  ⊘ Scan the old chart  dropped
    Noor has a clean one
── style ──
s.bbbb.bb.bbbb..sss
..s.pppppp.ppp.pppppp.pppppp
..s.xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
....sssssss
..s.xxxxxxxxxxxxxxxxxx..sssssss
....ssss.sss.s.sssss.sss
── legend ──
.  default
s  fg=secondary -- quiet text
b  fg=primary bold -- the title of a phase
p  fg=primary -- text
x  fg=secondary strikethrough -- the text of a dropped step
```

### Focused

```wireframe 40x4 id=focused-40
▸ Read the work  ✔ 3/3
▾ Mark it  1/2
  ✔ Run draw.py
  ○ Write the note to Noor
```

```text
Callouts (40x4, 0-based):
1. r1 c2-c8 Title -- the phase with the focus: `focus`, bold and underlined
```

```text
── chars ──
▸ Read the work  ✔ 3/3
▾ Mark it  1/2
  ✔ Run draw.py
  ○ Write the note to Noor
── style ──
s.bbbb.bbb.bbbb..g.sss
s.FFFFFFF..sss
..g.xxxxxxxxxxx
..s.ppppp.ppp.pppp.pp.pppp
── legend ──
.  default
s  fg=secondary -- quiet text
b  fg=primary bold -- the title of a phase
g  fg=success -- the tick
F  fg=focus bold underline -- the label that has the focus
p  fg=primary -- text
x  fg=secondary strikethrough -- the text of a finished step
```

Only phases take the cursor. A list whose single phase has no title takes no focus, since there is nothing to fold.

### One phase, no title

```wireframe 40x3 id=plain-40
✔ Run draw.py
◐ Comment on the report
○ Attach the marked report
```

```text
Callouts (40x3, 0-based):
1. r0-r2 c0-c25 Steps -- no row above them and no indent
```

### Capsule

The capsule is as wide as its text, cut to its place, and stands at the right end of the row it is given. At rest, with the focus, and with its popover:

```wireframe 80x1 id=hud-80
                                                  ▐◐ Comment on the report  4/9▌
```

```text
Callouts (80x1, 0-based):
1. r0 c51 Mark -- that of the current step
2. r0 c53-c73 Step -- one row, cut with `…`
3. r0 c76-c78 Count -- all phases together
```

```text
── chars ──
                                                  ▐◐ Comment on the report  4/9▌
── style ──
..................................................ctBBBBBBBBBBBBBBBBBBBBBBBBkkkc
── legend ──
.  default
c  fg=surface -- the caps of a raised fill
t  fg=accent bg=surface -- the mark or the spinner on the raised fill
B  fg=primary bg=surface -- the current step on the raised fill
k  fg=secondary bg=surface -- quiet text on the raised fill
```

```wireframe 40x1 id=hud-focused-40
          ▐◐ Comment on the report  4/9▌
```

```text
Callouts (40x1, 0-based):
1. r0 c13-c33 Step -- with the focus: `focus`, bold and underlined, as the title of a phase
```

```text
── chars ──
          ▐◐ Comment on the report  4/9▌
── style ──
..........ctBJJJJJJJJJJJJJJJJJJJJJBBkkkc
── legend ──
.  default
c  fg=surface -- the caps of a raised fill
t  fg=accent bg=surface -- the mark or the spinner on the raised fill
B  fg=primary bg=surface -- the raised fill
J  fg=focus bg=surface bold underline -- the step with the focus
k  fg=secondary bg=surface -- quiet text on the raised fill
```

```wireframe 40x11 id=hud-open-40
╭──────────────────────────────────────╮
│ ▸ Read the work  ✔ 3/3               │
│ ▾ Mark it  1/4                       │
│   ✔ Run draw.py                      │
│   ◐ Comment on the report            │
│   ⚠ Choose a mark                    │
│     Question 4 has no answer yet     │
│   ○ Write the note to Noor           │
│ ▸ Send it back  0/2                  │
╰──────────────────────────────────────╯
          ▐◐ Comment on the report  4/9▌
```

```text
Callouts (40x11, 0-based):
1. r0-r9 c0-c39 Popover -- the `full` list in an [Overlay](overlay.md), above the capsule and level with its right edge
2. r2 c4-c10 Cursor -- the popover has the keys while it is there; it starts on the phase of the current step
3. r8 c2-c20 Phase -- folded by a person
4. r10 c11-c38 Capsule -- stays where it was
```

```text
── chars ──
╭──────────────────────────────────────╮
│ ▸ Read the work  ✔ 3/3               │
│ ▾ Mark it  1/4                       │
│   ✔ Run draw.py                      │
│   ◐ Comment on the report            │
│   ⚠ Choose a mark                    │
│     Question 4 has no answer yet     │
│   ○ Write the note to Noor           │
│ ▸ Send it back  0/2                  │
╰──────────────────────────────────────╯
          ▐◐ Comment on the report  4/9▌
── style ──
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
r.s.bbbb.bbb.bbbb..g.sss...............r
r.s.FFFFFFF..sss.......................r
r...g.xxxxxxxxxxx......................r
r...a.bbbbbbb.bb.bbb.bbbbbb............r
r...w.pppppp.p.pppp....................r
r.....wwwwwwww.w.www.ww.wwwwww.www.....r
r...s.ppppp.ppp.pppp.pp.pppp...........r
r.s.bbbb.bb.bbbb..sss..................r
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
..........ctBBBBBBBBBBBBBBBBBBBBBBBBkkkc
── legend ──
.  default
r  fg=border -- a line or an empty track
s  fg=secondary -- quiet text
b  fg=primary bold -- the title of a phase, or the active step
g  fg=success -- the tick
F  fg=focus bold underline -- the label that has the focus
a  fg=accent -- an accent mark
w  fg=warning -- a warning
p  fg=primary -- text
c  fg=surface -- the caps of a raised fill
t  fg=accent bg=surface -- the mark or the spinner on the raised fill
B  fg=primary bg=surface -- the current step on the raised fill
k  fg=secondary bg=surface -- quiet text on the raised fill
x  fg=secondary strikethrough -- the text of a finished step
```

A popover with more rows than there are above the capsule scrolls. It opens with the current step in sight. A key that moves to a phase, folds it or unfolds it brings that phase into sight by the fewest rows that show it; the wheel, PgDn and PgUp scroll and leave the cursor where it is. ↓ and ↑ scroll a row where there is no phase that way, or where moving to the next one would pass over rows unseen, so that the keys alone reach every step.

> Wrap exception (rule 1): the capsule is one row, because it stands in a bar; the popover shows the step whole.

When all is done it reads `✔ All done  9/9`.

### Reminder

```wireframe 80x1 id=reminder-80
▸ ⚠ 4 steps still open  The work goes back to Noor today
```

```text
Callouts (80x1, 0-based):
1. r0 c0 Disclosure -- shows and hides the open steps
2. r0 c4-c21 Count of open steps -- pending, active and blocked ones
3. r0 c24-c55 Note -- the list's own `note`, `secondary`; content, wraps
```

```text
── chars ──
▸ ⚠ 4 steps still open  The work goes back to Noor today
── style ──
s.w.b.bbbbb.bbbbb.bbbb..sss.ssss.ssss.ssss.ss.ssss.sssss
── legend ──
.  default
s  fg=secondary -- quiet text
w  fg=warning -- a warning
b  fg=primary bold -- a name or a title
```

```wireframe 40x2 id=reminder-focused-40
▸ ⚠ 4 steps still open
    The work goes back to Noor today
```

```text
Callouts (40x2, 0-based):
1. r0 c4-c21 Count -- with the focus: `focus`, bold and underlined
```

```text
── chars ──
▸ ⚠ 4 steps still open
    The work goes back to Noor today
── style ──
s.w.FFFFFFFFFFFFFFFFFF
....sss.ssss.ssss.ssss.ss.ssss.sssss
── legend ──
.  default
s  fg=secondary -- quiet text
w  fg=warning -- a warning
F  fg=focus bold underline -- the label that has the focus
```

```wireframe 40x7 id=reminder-40
▾ ⚠ 4 steps still open
    The work goes back to Noor today
    ◐ Comment on the report
    ⚠ Choose a mark
      Question 4 has no answer yet
    ○ Write the note to Noor
    ○ Attach the marked report
```

```text
Callouts (40x7, 0-based):
1. r1 c4-c35 Note -- below the count where the row has no room
2. r2-r6 c4-c33 Open steps -- no phase rows and no finished steps
```

With nothing open, a reminder draws nothing.

### Empty

A list with no steps draws nothing in `full`, and `No steps` in the capsule. A phase with no steps keeps its row and has no count.

## Key table

| Key                            | Precondition                              | Effect                                              | Consumed |
| ------------------------------ | ----------------------------------------- | --------------------------------------------------- | -------- |
| ↓, ↑, `j`, `k`                 | `full`, another phase there               | moves the cursor to it                              | yes      |
| ↓, ↑, `j`, `k`                 | `full`, at the last or first phase        | goes on to the page                                 | no       |
| ↓, ↑                           | the popover, rows unseen on the way       | scrolls a row                                       | yes      |
| ↓, ↑                           | the popover, another phase within reach   | moves the cursor to it and brings it into sight     | yes      |
| ↓, ↑                           | the popover, no phase and no row that way | nothing                                             | yes      |
| PgDn, PgUp                     | the popover, more rows than fit           | scrolls by the rows in sight                        | yes      |
| PgDn, PgUp                     | the popover, every row in sight           | goes on to the page                                 | no       |
| Enter, Space                   | `full`, the popover or `reminder`         | folds or unfolds                                    | yes      |
| →, ← (in `full` also `l`, `h`) | `full`, the popover or `reminder`         | unfolds, folds; nothing when it is so already       | yes      |
| Enter, Space                   | `hud` at rest                             | shows the popover and gives it the keys: `activate` | yes      |
| Esc                            | `hud` with its popover                    | closes it; the focus stays on the capsule           | yes      |
| Esc                            | any other case                            | goes on to the program                              | no       |
| Tab                            | `hud` with its popover                    | closes it and leaves the capsule                    | no       |

In `full`, `j`, `k`, `l` and `h` are ↓, ↑, → and ←. The popover and `reminder` take no letters, and the popover has no Home or End either. The popover stands beside the capsule, which keeps the focus, and takes the keys such a popover is sent: letters stay with what has the focus.

## Mouse table

Regions are the callouts of `anatomy`, `hud-80`, `hud-open-40` and `reminder-80`.

| Event | Region         | Precondition      | Effect                                                   | Consumed |
| ----- | -------------- | ----------------- | -------------------------------------------------------- | -------- |
| click | Phase          | always            | takes the focus, folds or unfolds; in the popover too    | yes      |
| click | Finished phase | always            | takes the focus, folds or unfolds; in the popover too    | yes      |
| click | Pending        | always            | nothing: a step reports work and is no button            | no       |
| click | Step           | `hud`             | takes the focus, shows or closes the popover: `activate` | yes      |
| click | outside both   | the popover is up | closes it, and does no more                              | yes      |
| click | Disclosure     | `reminder`        | takes the focus, shows or hides the unfinished steps     | yes      |
| wheel | Popover        | the popover is up | scrolls its rows, and never what is behind it            | yes      |

The whole row of a phase or a reminder counts, and so does the whole capsule. Folding reports nothing; `activate` comes with `hud` as its item.

## Colour

| Part                                | Role                                        |
| ----------------------------------- | ------------------------------------------- |
| title, active step                  | `primary` bold                              |
| pending and blocked steps           | `primary`                                   |
| counts                              | `secondary`                                 |
| finished and dropped steps          | `secondary`, struck                         |
| the word `dropped`                  | `secondary`, not struck                     |
| marks                               | `success`, `accent`, `warning`, `secondary` |
| title, step or count with the focus | `focus` bold underlined                     |
| capsule                             | `primary` on `surface`                      |

## Degradation

`NO_COLOR` keeps every mark, bold for the active step and dim struck text for finished and dropped ones, with the word `dropped` unstruck; brackets take the capsule's caps:

```wireframe 40x9 id=mono-40
▸ Read the work  ✔ 3/3
▾ Mark it  2/5
  ✔ Run draw.py
  ◐ Comment on the report
  ⚠ Choose a mark
    Question 4 has no answer yet
  ○ Write the note to Noor
  ⊘ Print a copy for the folder  dropped
          [◐ Comment on the report  5/8]
```

```text
Callouts (40x9, 0-based):
1. r3 c4-c24 Active -- bold
2. r7 c4-c39 Dropped -- its `⊘`, the text dim and struck, the word not struck
```

In ASCII each mark stands in square brackets, so the marks stay in one column:

```wireframe 40x10 id=ascii-40
+ Read the work  [x] 3/3
- Mark it  2/5
  [x] Run draw.py
  [>] Comment on the report
  [!] Choose a mark
      Question 4 has no answer yet
  [ ] Write the note to Noor
  [-] Print a copy for the folder
      dropped
        [[>] Comment on the report  5/8]
```

```text
Callouts (40x10, 0-based):
1. r2 c2-c4 Done -- not `[ok]`, which is four cells and would shift the column
2. r3 c2-c4 Active -- the step being worked on
3. r7 c2-c4 Dropped -- a dash in the box
4. r8 c6-c12 Word -- the row is full, so it stands below, under the text
```
