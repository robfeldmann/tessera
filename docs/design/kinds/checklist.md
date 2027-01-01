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

## API direction

A checklist takes a collection the program owns, as `List` and `Table` do, and a closure that says what each element reads as.

```swift
Checklist(release.phases, steps: \.steps) { phase in
  ChecklistPhase(phase.name)
} step: { step in
  ChecklistItem(step.title).status(step.status).note(step.detail)
}
.expanded($open)
.checklistStyle(.capsule)
```

Without phases it takes the steps alone. A step's status is a `WorkStatus`, and one without a status reads as pending. `expanded(_:)` hands the folds to the program, which is written what a person opens or closes; `ChecklistPhase.expanded(_:)` only says how a phase first shows when the checklist keeps its folds. `checklistStyle(_:)` picks the shape: `list`, `capsule` or `reminder`, sent as the modes `full`, `hud` and `reminder`, and `note(_:)` on the checklist is the line of a reminder.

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
  ⊘ Print a copy for the folder  cancelled
```

```text
Callouts (80x10, 0-based):
1. r0 c0-c21 Finished phase -- folded to its row; the tick says that all of it is done
2. r1 c0-c8 Phase -- the disclosure in `secondary`, the title `primary` bold; content, wraps
3. r1 c11-c13 Count -- steps done and cancelled, of all; `secondary`
4. r2 c2-c35 Done -- `success` tick, and struck text in `secondary`
5. r3 c2-c24 Running -- `accent` mark, `primary` bold; it holds still
6. r4 c2-c16 Asking -- `warning` mark, the text `primary`
7. r5 c4-c31 Note -- under its step; `warning` when it asks, else `secondary`
8. r6 c2-c25 Pending -- `secondary` ring, the text `primary`
9. r9 c2-c39 Cancelled -- `⊘`, struck text in `secondary`, two blanks and the word `cancelled`, not struck, in `secondary`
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
  ⊘ Print a copy for the folder  cancelled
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
..s.xxxxxxxxxxxxxxxxxxxxxxxxxxx..sssssssss
── legend ──
.  default
s  fg=secondary -- a disclosure, a count, a ring, or the `⊘` and the word of a cancelled step
b  fg=primary bold -- the title of a phase, or the running step
g  fg=success -- the tick
a  fg=accent -- an accent mark
w  fg=warning -- a waiting step's mark and note
p  fg=primary -- text
x  fg=secondary strikethrough -- the text of a finished or a cancelled step
```

- **Order.** Steps stay where the program puts them; a finished one does not sink.
- **What stands out.** The running step is the one bold line among the steps, so it is found first.
- **A finished step** has its green tick and struck text in `secondary`, as on a paper list (owner decision, 2026-12-25). A cancelled step is struck too; its mark and its word tell the two apart.
- **A cancelled step** has `⊘` (`[-]` in ASCII), struck text, then two blanks and the word `cancelled`, not struck, in `secondary`, in every charset and without colour (owner decision, 2026-12-25). The word follows the last word of the text, and moves whole to the row below, under the text, when it and its blanks do not fit; a note comes after it. The popover does the same at its own width. Nothing cuts a step to one row, and the capsule and a reminder, which show only unfinished steps, never name a cancelled one. A tool reads the step as its text, a comma and `cancelled`.
- **Count.** Cancelled steps count as finished, since nobody is waiting for them.

## Shape

| `mode`           | Looks like                                         | For                                  |
| ---------------- | -------------------------------------------------- | ------------------------------------ |
| `full` (default) | phases with their steps                            | a page or a card about the work      |
| `hud`            | one capsule: the current step and the count of all | a bar that is always in sight        |
| `reminder`       | one row: how many steps are open, then those steps | a last look before something is sent |

- **One phase without a title** has no row of its own, and its steps start at the left edge.
- **Folding.** A phase is folded while all its steps are finished and unfolded otherwise, and so it folds as its last step is finished on the screen. Its `collapsed` counts when the phase first appears and then stands like a choice a person made there. A fold that stands, theirs or that one, holds as long as the phase is there.
- **An unknown status** reads as pending.
- **Current step** in the capsule: the first running one, else the first that failed, else the first pending one, else the first that waits for an answer, else `All done`.

## State model

| State         | Owner     | Type                                                       | Reset or clamp rule                                                                                                               |
| ------------- | --------- | ---------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------- |
| step status   | program   | `pending`, `running`, `ask`, `done`, `failed`, `cancelled` | redrawn with each update                                                                                                          |
| fold          | NodeState | `Bool` for each phase, by its `id`                         | unset, so the rule under Shape decides, until a person folds; dropped when the phase goes                                         |
| cursor        | NodeState | phase `id`                                                 | the first phase, in the popover that of the current step; the nearest one left when its phase goes: the closest above, else below |
| capsule open  | NodeState | `Bool`                                                     | closed at first and when the mode changes                                                                                         |
| reminder open | NodeState | `Bool`                                                     | closed at first                                                                                                                   |
| popover rows  | NodeState | how many rows stand above the first in sight               | the fewest that show the current step when the popover opens; clamped to the rows there are                                       |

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

### A cancelled step that wraps, or has a note

```wireframe 40x6 id=cancelled-40
▾ Send it back  2/3
  ○ Attach the marked report
  ⊘ Print a second copy for the folder
    cancelled
  ⊘ Scan the old chart  cancelled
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
    cancelled
  ⊘ Scan the old chart  cancelled
    Noor has a clean one
── style ──
s.bbbb.bb.bbbb..sss
..s.pppppp.ppp.pppppp.pppppp
..s.xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
....sssssssss
..s.xxxxxxxxxxxxxxxxxx..sssssssss
....ssss.sss.s.sssss.sss
── legend ──
.  default
s  fg=secondary -- quiet text
b  fg=primary bold -- the title of a phase
p  fg=primary -- text
x  fg=secondary strikethrough -- the text of a cancelled step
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
1. r1 c0-c39 Phase -- the one with the focus: its whole row on `selection.fill`
```

```text
── chars ──
▸ Read the work  ✔ 3/3
▾ Mark it  1/2
  ✔ Run draw.py
  ○ Write the note to Noor
── style ──
A.BBBB.BBB.BBBB..C.AAA
DEFFFFFFFEEDDDEEEEEEEEEEEEEEEEEEEEEEEEEE
..C.GGGGGGGGGGG
..A.HHHHH.HHH.HHHH.HH.HHHH
── legend ──
.  default
A  fg=secondary -- quiet text
B  fg=primary bold -- the title of a phase
C  fg=success -- the tick
D  fg=secondary bg=selection.fill -- a disclosure or a count on the filled row
E  bg=selection.fill -- the rest of the filled row
F  fg=primary bg=selection.fill bold -- the title on the filled row
G  fg=secondary strikethrough -- the text of a finished step
H  fg=primary -- text
```

The fill is the whole of the focus: the title keeps its own look, a phase that wraps is filled on each of its rows, and no cell is kept for `selection.bar`, so no text moves as the focus arrives. A list without the focus fills nothing.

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

The capsule is as wide as its text, cut to its place, and stands at the right end of the row it is given. At rest it is a raised fill. With the focus, its popover open or not, it is one `solid(focus)` chip, its mark and its count in the label's look. At rest, with the focus, and with its popover:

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
1. r0 c10-c39 Capsule -- with the focus: a chip in the default foreground, caps and all
```

```text
── chars ──
          ▐◐ Comment on the report  4/9▌
── style ──
..........ABBBBBBBBBBBBBBBBBBBBBBBBBBBBA
── legend ──
.  default
A  fg=focus -- the caps of the chip
B  fg=contrast bg=focus bold -- the chip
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
╰────────────────────────── esc close ─╯
          ▐◐ Comment on the report  4/9▌
```

```text
Callouts (40x11, 0-based):
1. r0-r9 c0-c39 Popover -- the `full` list in an [Overlay](overlay.md), above the capsule and level with its right edge
2. r2 c2-c37 Cursor -- the popover has the keys while it is there; it starts on the phase of the current step
3. r8 c2-c20 Phase -- folded by a person
4. r9 c27-c37 Hint -- the key that closes the popover, in its border
5. r10 c10-c39 Capsule -- stays where it was, and keeps the focus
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
╰────────────────────────── esc close ─╯
          ▐◐ Comment on the report  4/9▌
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
A.B.CCCC.CCC.CCCC..D.BBB...............A
A.EFGGGGGGGFFEEEFFFFFFFFFFFFFFFFFFFFFF.A
A...D.HHHHHHHHHHH......................A
A...I.CCCCCCC.CC.CCC.CCCCCC............A
A...J.KKKKKK.K.KKKK....................A
A.....JJJJJJJJ.J.JJJ.JJ.JJJJJJ.JJJ.....A
A...B.KKKKK.KKK.KKKK.KK.KKKK...........A
A.B.CCCC.CC.CCCC..BBB..................A
AAAAAAAAAAAAAAAAAAAAAAAAAAABBBBBBBBBBBAA
..........LMMMMMMMMMMMMMMMMMMMMMMMMMMMML
── legend ──
.  default
A  fg=border -- a line or an empty track
B  fg=secondary -- quiet text
C  fg=primary bold -- the title of a phase
D  fg=success -- the tick
E  fg=secondary bg=selection.fill -- a disclosure or a count on the filled row
F  bg=selection.fill -- the rest of the filled row
G  fg=primary bg=selection.fill bold -- the title on the filled row
H  fg=secondary strikethrough -- the text of a finished step
I  fg=accent -- an accent mark
J  fg=warning -- a warning
K  fg=primary -- text
L  fg=focus -- the caps of the chip
M  fg=contrast bg=focus bold -- the chip
```

The popover says `esc close` at the right of its bottom border, so the hint costs no row. A popover too narrow to keep a cell of border on each side of it leaves it out.

A popover with more rows than there are above the capsule scrolls. It opens with the current step in sight. A key that moves to a phase, folds it or unfolds it brings that phase into sight by the fewest rows that show it; the wheel, PgDn and PgUp scroll and leave the cursor where it is. ↓ and ↑, and `j` and `k` with them, scroll a row where there is no phase that way, or where moving to the next one would pass over rows unseen, so that the keys alone reach every step.

> Wrap exception (rule 1): the capsule is one row, because it stands in a bar; the popover shows the step whole.

When all is done it reads `✔ All done  9/9`.

### Reminder

```wireframe 80x1 id=reminder-80
▸ ⚠ 4 steps still open  The work goes back to Noor today
```

```text
Callouts (80x1, 0-based):
1. r0 c0 Disclosure -- shows and hides the open steps
2. r0 c4-c21 Count of open steps -- pending, running and asking ones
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
1. r0-r1 c0-c39 Reminder -- with the focus: the count and its note on `selection.fill`; the open steps below it are not filled
```

```text
── chars ──
▸ ⚠ 4 steps still open
    The work goes back to Noor today
── style ──
ABCBDDDDDDDDDDDDDDDDDDBBBBBBBBBBBBBBBBBB
BBBBAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABBBB
── legend ──
.  default
A  fg=secondary bg=selection.fill -- a disclosure and the note on the filled rows
B  bg=selection.fill -- the rest of the filled rows
C  fg=warning bg=selection.fill -- the warning mark
D  fg=primary bg=selection.fill bold -- the count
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

A list with no steps draws nothing, in every mode. In `full`, a phase with no steps beside one that has them keeps its row and has no count.

## Key table

| Key            | Precondition                              | Effect                                              | Consumed |
| -------------- | ----------------------------------------- | --------------------------------------------------- | -------- |
| ↓, ↑, `j`, `k` | `full`, another phase there               | moves the cursor to it                              | yes      |
| ↓, ↑, `j`, `k` | `full`, at the last or first phase        | goes on to the page                                 | no       |
| ↓, ↑, `j`, `k` | the popover, rows unseen on the way       | scrolls a row                                       | yes      |
| ↓, ↑, `j`, `k` | the popover, another phase within reach   | moves the cursor to it and brings it into sight     | yes      |
| ↓, ↑, `j`, `k` | the popover, no phase and no row that way | nothing                                             | yes      |
| PgDn, PgUp     | the popover, more rows than fit           | scrolls by the rows in sight                        | yes      |
| PgDn, PgUp     | the popover, every row in sight           | goes on to the page                                 | no       |
| Enter, Space   | `full`, the popover or `reminder`         | folds or unfolds                                    | yes      |
| →, ←, `l`, `h` | `full`, the popover or `reminder`         | unfolds, folds; nothing when it is so already       | yes      |
| Enter, Space   | `hud` at rest                             | shows the popover and gives it the keys: `activate` | yes      |
| Esc            | `hud` with its popover                    | closes it; the focus stays on the capsule           | yes      |
| Esc            | any other case                            | goes on to the program                              | no       |
| Tab            | `hud` with its popover                    | closes it and leaves the capsule                    | no       |

`j`, `k`, `l` and `h` are ↓, ↑, → and ← wherever those do something. The popover has no Home or End. It stands beside the capsule, which keeps the focus, and takes the keys such a popover is sent, and `j` and `k` while the capsule has the focus; `h` and `l` reach the capsule as ← and → do. A field that keeps the focus beside an open popover keeps all of its letters.

**Acting once.** Enter and Space act once, so a held key does not fold and unfold a phase over and over. A held Enter can still act twice: see [Held keys and double clicks](../guide.md#held-keys-and-double-clicks).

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

| Part                             | Role                                        |
| -------------------------------- | ------------------------------------------- |
| title, running step              | `primary` bold                              |
| pending, asking and failed steps | `primary`                                   |
| counts                           | `secondary`                                 |
| finished and cancelled steps     | `secondary`, struck                         |
| the word `cancelled`             | `secondary`, not struck                     |
| marks                            | `success`, `accent`, `warning`, `secondary` |
| phase or reminder with the focus | `selection.fill` under its own looks        |
| capsule                          | `primary` on `surface`                      |
| capsule with the focus           | `solid(focus)`                              |
| `esc close` of the popover       | `secondary`                                 |

## Degradation

`NO_COLOR` keeps every mark, bold for the running step and dim struck text for finished and cancelled ones, with the word `cancelled` unstruck; brackets take the capsule's caps. The focused capsule is reverse video between half blocks, so it is not told apart by colour, and the focused row is reverse video:

```wireframe 40x10 id=mono-40
▸ Read the work  ✔ 3/3
▾ Mark it  2/5
  ✔ Run draw.py
  ◐ Comment on the report
  ⚠ Choose a mark
    Question 4 has no answer yet
  ○ Write the note to Noor
  ⊘ Print a copy for the folder
    cancelled
          [◐ Comment on the report  5/8]
```

```text
Callouts (40x10, 0-based):
1. r3 c4-c24 Running -- bold
2. r7-r8 c4-c30 Cancelled -- its `⊘`, the text dim and struck, the word below it not struck
```

In ASCII each mark stands in square brackets, so the marks stay in one column:

```wireframe 40x10 id=ascii-40
+ Read the work  [x] 3/3
- Mark it  2/5
  [x] Run draw.py
  [>] Comment on the report
  [?] Choose a mark
      Question 4 has no answer yet
  [ ] Write the note to Noor
  [-] Print a copy for the folder
      cancelled
        [[>] Comment on the report  5/8]
```

```text
Callouts (40x10, 0-based):
1. r2 c2-c4 Done -- not `[ok]`, which is four cells and would shift the column
2. r3 c2-c4 Running -- the step being worked on
3. r7 c2-c4 Cancelled -- a dash in the box
4. r8 c6-c12 Word -- the row is full, so it stands below, under the text
```
