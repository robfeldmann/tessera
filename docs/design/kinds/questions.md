---
kind: view
status: wireframed
wire: questions
swift: Questions
page: Work
group: work
milestone: 5
cells: fallback
described: true
props:
- answers
- hint
- items
- step
- submit
- variant
---

# Questions

A few questions with ready answers, one after another: how well a program does what was asked, what a visitor thought of a tour, which options an installer should use. The program writes the questions; a person picks, or writes an answer where one is allowed.

TSP reference: `elements/work.md#questions`.

For a form with fields of many sorts use [Field](field.md) and its controls. For one choice among many use a [Select](select.md).

## Prior art

- **W3C.** The [radio group pattern](https://www.w3.org/WAI/ARIA/apg/patterns/radio/) and the [checkbox pattern](https://www.w3.org/WAI/ARIA/apg/patterns/checkbox/) settle the keys: an arrow moves and chooses among radio buttons, Space flips a box. Copy both.
- **[huh](https://github.com/charmbracelet/huh)** shows a terminal form a group at a time, with keys to go on and back. Copy the steps; reject the hidden count, since a person wants to know how many are left.
- **HIG.** [Toggles](https://developer.apple.com/design/human-interface-guidelines/toggles) say to use radio buttons for a few choices that exclude each other and boxes for the rest. Copy the split.

## Anatomy

The `steps` look, on the second of four questions a teacher answers about a program:

```wireframe 80x11 id=anatomy
██████ ██████ ░░░░░░ ░░░░░░  2 of 4

How well does the report explain the program? *
Read it as if you had never seen the code.

 1   ○ Clearly      A reader could write the program from it
 2   ◉ In part      The loop is explained, the colours are not
 3   ○ Hardly       It says what the program does, not how
 4   ○ No report

▐Back▌ ▐Next▌
```

```text
Callouts (80x11, 0-based):
1. r0 c0-c26 Progress -- a segment for each question: `accent` up to this one, then `border`
2. r0 c29-c34 Count -- `secondary`
3. r2 c0-c44 Prompt -- `focus` bold while the question has the focus, else `primary` bold; content, wraps
4. r2 c46 Required -- `error`; there is no `Skip`
5. r3 c0-c41 Description -- `secondary`; content, wraps
6. r5 c0-c2 Number -- the key that picks the choice, for the first nine
7. r5 c5 Mark -- a radio button: `○` in `secondary`, chosen `◉` in `accent`
8. r6 c7-c13 Choice -- the chosen one has the focus: bold and underlined; content, wraps
9. r6 c20-c61 Detail -- `secondary`, in one column for all choices; wraps
10. r10 c0-c5 Back -- a [Button](button.md); off on the first question
11. r10 c7-c12 Next -- the solid button; on the last question it says `Send`, or the text in `submit`
```

```text
── chars ──
██████ ██████ ░░░░░░ ░░░░░░  2 of 4

How well does the report explain the program? *
Read it as if you had never seen the code.

 1   ○ Clearly      A reader could write the program from it
 2   ◉ In part      The loop is explained, the colours are not
 3   ○ Hardly       It says what the program does, not how
 4   ○ No report

▐Back▌ ▐Next▌
── style ──
aaaaaa.aaaaaa.rrrrrr.rrrrrr..s.ss.s
.
fff.ffff.ffff.fff.ffffff.fffffff.fff.ffffffff.e
ssss.ss.ss.ss.sss.sss.sssss.ssss.sss.sssss
.
BBB..s.ppppppp......s.ssssss.sssss.sssss.sss.sssssss.ssss.ss
BBB..a.FFFFFFF......sss.ssss.ss.ssssssssss.sss.sssssss.sss.sss
BBB..s.pppppp.......ss.ssss.ssss.sss.sssssss.sssss.sss.sss
BBB..s.pp.pppppp
.
cBBBBc.GSSSSG
── legend ──
.  default
a  fg=accent -- a finished segment, or the chosen mark
r  fg=border -- a segment still to come
s  fg=secondary -- quiet text
f  fg=focus bold -- the prompt of the question with the focus
e  fg=error -- the mark of a required question
B  fg=primary bg=surface -- a number, or the label of `Back`
p  fg=primary -- text
F  fg=focus bold underline -- the label that has the focus
c  fg=surface -- the caps of `Back`
G  fg=accent -- the caps of the solid button
S  fg=contrast bg=accent bold -- the label of the solid button
```

- **Marks.** They are those of the radio buttons and the checkboxes, so a choice looks alike in a form and here: `○` and `◉` for one answer, `[ ]` and `[✓]` for several.
- **No frame.** The questions take the page as it is; put them in a [Card](card.md) for a frame.

## Shape

| `variant`         | Looks like                                             | For                                        |
| ----------------- | ------------------------------------------------------ | ------------------------------------------ |
| `steps` (default) | one question at a time, with `Back`, `Skip` and `Next` | a short form that has the page to itself   |
| `inline`          | the prompt, its choices in a row and a line of help    | one quick question in the middle of a page |
| `list`            | all questions; the answered ones on one row each       | questions to be answered in any order      |

- **`multi`** allows several answers and draws boxes.
- **`other`** adds a line to write an answer on: an [Input](input.md) child under the choices, whose text belongs to the program. Writing in it takes the choice away where only one answer holds.
- **`required`** takes `Skip` away and keeps `Next` off until there is an answer.
- **`hint`** replaces the line of help of `inline`.

## State model

| State     | Owner     | Type                                 | Reset or clamp rule                                                                   |
| --------- | --------- | ------------------------------------ | ------------------------------------------------------------------------------------- |
| `answers` | program   | for each question its values or text | a pick shows at once and holds until the program sets that answer to another          |
| `step`    | program   | question number                      | moves at once with the buttons, and follows the program when it sets another; clamped |
| cursor    | NodeState | choice, or the written answer        | the chosen one, else the first; set again when the question changes                   |

## States

### At 40 columns

```wireframe 40x19 id=steps-40
██████ ██████ ░░░░░░ ░░░░░░  2 of 4

How well does the report explain the
program? *
Read it as if you had never seen the
code.

 1   ○ Clearly
       A reader could write the program
       from it
 2   ◉ In part
       The loop is explained, the
       colours are not
 3   ○ Hardly
       It says what the program does,
       not how
 4   ○ No report

▐Back▌ ▐Next▌
```

```text
Callouts (40x19, 0-based):
1. r8-r9 c7-c38 Detail -- under its choice, once one of them does not fit beside it
```

Segments shrink to one cell each, and the count alone stays when even that is too wide.

### Several answers, and one to write

```wireframe 80x12 id=multi-80
██████ ██████ ██████ ░░░░░░  3 of 4

What should Noor work on next?
Pick one to three.

 1   [✓] Missing values      A harbour without a lamp
 2   [ ] Names               What x and y stand for
 3   [✓] Trying odd data     An empty file, one harbour, a hundred
 4   [ ] Comments
          Something else

▐Back▌ ▐Skip▌ ▐Next▌
```

```text
Callouts (80x12, 0-based):
1. r5 c5-c7 Box -- ticked, `accent`
2. r6 c9-c13 Choice -- the cursor is here and has not ticked it; Space does
3. r9 c9-c48 Written answer -- the `other` input, its placeholder in `secondary`
4. r11 c7-c12 Skip -- goes on without an answer
```

```text
── chars ──
██████ ██████ ██████ ░░░░░░  3 of 4

What should Noor work on next?
Pick one to three.

 1   [✓] Missing values      A harbour without a lamp
 2   [ ] Names               What x and y stand for
 3   [✓] Trying odd data     An empty file, one harbour, a hundred
 4   [ ] Comments
          Something else

▐Back▌ ▐Skip▌ ▐Next▌
── style ──
aaaaaa.aaaaaa.aaaaaa.rrrrrr..s.ss.s
.
ffff.ffffff.ffff.ffff.ff.fffff
ssss.sss.ss.ssssss
.
BBB..aaa.ppppppp.pppppp......s.sssssss.sssssss.s.ssss
BBB..s.s.FFFFF...............ssss.s.sss.s.sssss.sss
BBB..aaa.pppppp.ppp.pppp.....ss.sssss.sssss.sss.ssssssss.s.sssssss
BBB..s.s.pppppppp
.........kkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkk
.
cBBBBc.cBBBBc.GSSSSG
── legend ──
.  default
a  fg=accent -- a finished segment, or a ticked box
r  fg=border -- a line or an empty track
s  fg=secondary -- quiet text
f  fg=focus bold -- the prompt of the question with the focus
B  fg=primary bg=surface -- a number, or the label of a button
p  fg=primary -- text
F  fg=focus bold underline -- the label that has the focus
k  fg=secondary bg=surface -- the placeholder in its well
c  fg=surface -- the caps of a button
G  fg=accent -- the caps of the solid button
S  fg=contrast bg=accent bold -- the label of the solid button
```

```wireframe 40x16 id=multi-40
██████ ██████ ██████ ░░░░░░  3 of 4

What should Noor work on next?
Pick one to three.

 1   [✓] Missing values
         A harbour without a lamp
 2   [ ] Names
         What x and y stand for
 3   [✓] Trying odd data
         An empty file, one harbour, a
         hundred
 4   [ ] Comments
          Something else

▐Back▌ ▐Skip▌ ▐Next▌
```

```text
Callouts (40x16, 0-based):
1. r13 c9-c39 Written answer -- to the right edge
```

### Last step, nothing picked

```wireframe 40x9 id=required-40
██████ ██████ ██████ ██████  4 of 4

Which mark does it get? *

 1   ○ Pass
 2   ○ Pass, with a second draft
 3   ○ Not yet

▐Back▌ ▐Send back▌
```

```text
Callouts (40x9, 0-based):
1. r4 c7-c10 Choice -- the cursor starts on the first; it is not chosen before a key or a click
2. r8 c7-c17 Next -- `submit` on the last question; off until this required one has an answer
```

```text
── chars ──
██████ ██████ ██████ ██████  4 of 4

Which mark does it get? *

 1   ○ Pass
 2   ○ Pass, with a second draft
 3   ○ Not yet

▐Back▌ ▐Send back▌
── style ──
aaaaaa.aaaaaa.aaaaaa.aaaaaa..s.ss.s
.
fffff.ffff.ffff.ff.ffff.e
.
BBB..s.FFFF
BBB..s.ppppp.pppp.p.pppppp.ppppp
BBB..s.ppp.ppp
.
cBBBBc.ddddd.ddddd
── legend ──
.  default
a  fg=accent -- a finished segment
s  fg=secondary -- quiet text
f  fg=focus bold -- the prompt of the question with the focus
e  fg=error -- an error
B  fg=primary bg=surface -- a number, or the label of `Back`
F  fg=focus bold underline -- the label that has the focus
p  fg=primary -- text
c  fg=surface -- the caps of `Back`
d  fg=disabled -- a button that is off
```

### Inline

```wireframe 80x3 id=inline-80
How far does draw.py get?  1 of 2
 1   ○ To the end    2   ◉ Part of the way    3   ○ It never starts
1 to 3 picks, Enter goes on, Escape leaves it out
```

```text
Callouts (80x3, 0-based):
1. r0 c27-c32 Count -- only with more questions than one
2. r1 c20-c41 Choices -- in a row, three cells apart; they wrap whole
3. r2 c0-c48 Help -- `hint`, else made from the question; `secondary`, wraps
```

```text
── chars ──
How far does draw.py get?  1 of 2
 1   ○ To the end    2   ◉ Part of the way    3   ○ It never starts
1 to 3 picks, Enter goes on, Escape leaves it out
── style ──
fff.fff.ffff.fffffff.ffff..s.ss.s
BBB..s.pp.ppp.ppp...BBB..a.FFFFFFFFFFFFFFF...BBB..s.pp.ppppp.pppppp
s.ss.s.ssssss.sssss.ssss.sss.ssssss.ssssss.ss.sss
── legend ──
.  default
f  fg=focus bold -- the prompt of the question with the focus
s  fg=secondary -- quiet text
B  fg=primary bg=surface -- a number
p  fg=primary -- text
a  fg=accent -- an accent mark
F  fg=focus bold underline -- the label that has the focus
```

```wireframe 40x6 id=inline-40
How far does draw.py get?  1 of 2
 1   ○ To the end
 2   ◉ Part of the way
 3   ○ It never starts
1 to 3 picks, Enter goes on, Escape
leaves it out
```

```text
Callouts (40x6, 0-based):
1. r1-r3 c0-c21 Choices -- one below the other as soon as they do not fit in one row
```

### List

```wireframe 80x9 id=list-80
✔ How far does draw.py get?  Part of the way
✔ How well does the report explain the program?  In part

3 What should Noor work on next?
   1   [✓] Missing values    2   [ ] Names    3   [ ] Trying odd data

4 Which mark does it get? *

2 of 4 answered  ▐Send back▌
```

```text
Callouts (80x9, 0-based):
1. r0 c0-c43 Answered -- a tick, the prompt in `secondary` and the answer in `primary`
2. r3 c0-c31 Current -- its number, its prompt and its choices
3. r6 c0-c26 Waiting -- its number and its prompt
4. r8 c0-c14 Count -- `secondary`
5. r8 c17-c27 Next -- `submit`; off while a required question waits
```

```text
── chars ──
✔ How far does draw.py get?  Part of the way
✔ How well does the report explain the program?  In part

3 What should Noor work on next?
   1   [✓] Missing values    2   [ ] Names    3   [ ] Trying odd data

4 Which mark does it get? *

2 of 4 answered  ▐Send back▌
── style ──
g.sss.sss.ssss.sssssss.ssss..pppp.pp.ppp.ppp
g.sss.ssss.ssss.sss.ssssss.sssssss.sss.ssssssss..pp.pppp
.
s.ffff.ffffff.ffff.ffff.ff.fffff
..BBB..aaa.FFFFFFFFFFFFFF...BBB..s.s.ppppp...BBB..s.s.pppppp.ppp.pppp
.
s.ppppp.pppp.pppp.pp.pppp.e
.
s.ss.s.ssssssss..ddddd.ddddd
── legend ──
.  default
g  fg=success -- the tick
s  fg=secondary -- quiet text
p  fg=primary -- text
f  fg=focus bold -- the prompt of the question with the focus
B  fg=primary bg=surface -- a number
a  fg=accent -- an accent mark
F  fg=focus bold underline -- the label that has the focus
e  fg=error -- an error
d  fg=disabled -- a button that is off
```

```wireframe 40x14 id=list-40
✔ How far does draw.py get?
  Part of the way
✔ How well does the report explain the
  program?
  In part

3 What should Noor work on next?
   1   [✓] Missing values
   2   [ ] Names
   3   [ ] Trying odd data

4 Which mark does it get? *

2 of 4 answered  ▐Send back▌
```

```text
Callouts (40x14, 0-based):
1. r1 c2-c16 Answer -- under its prompt where the row has no room
```

The current question counts as answered once the person goes on to another.

### Empty

Without questions the kind draws nothing. A question without choices shows its written answer alone.

## Key table

The questions take the focus as one view; the buttons take none, as every [Button](button.md).

| Key            | Precondition             | Effect                                                        | Consumed |
| -------------- | ------------------------ | ------------------------------------------------------------- | -------- |
| ↓, ↑, →, ←     | one answer               | moves to the next or previous choice and chooses it: `change` | yes      |
| ↓, ↑, →, ←     | `multi`                  | moves the cursor                                              | yes      |
| ↓              | last choice, `other`     | goes to the written answer                                    | yes      |
| Space          | on a choice              | chooses it; with `multi` ticks or clears it: `change`         | yes      |
| 1 to 9         | that choice is there     | as Space on it, and the cursor goes there                     | yes      |
| Enter          | answered or not required | next question; on the last one `submit`                       | yes      |
| Enter          | required, no answer      | nothing                                                       | yes      |
| PgUp, PgDn     | another question there   | previous or next question, the answers kept                   | yes      |
| Escape         | `inline`, not required   | goes on without an answer                                     | yes      |
| text           | in the written answer    | writes, digits and spaces too: `edit`                         | yes      |
| Tab, Shift-Tab | always                   | leaves the questions                                          | no       |

PgDn stops at a required question that has no answer. From the last choice, an arrow goes round to the first unless there is a written answer below it.

## Mouse table

Regions are the callouts of `anatomy`, `multi-80` and `list-80`.

| Event | Region         | Precondition             | Effect                                         | Consumed |
| ----- | -------------- | ------------------------ | ---------------------------------------------- | -------- |
| click | Choice         | always                   | takes the focus and does what Space does there | yes      |
| click | Written answer | `other`                  | puts the caret there                           | yes      |
| click | Back           | not the first question   | previous question: `step`                      | yes      |
| click | Skip           | not required             | next question without an answer: `step`        | yes      |
| click | Next           | answered or not required | next question: `step`; on the last `submit`    | yes      |
| click | Answered       | `list`                   | opens that question: `step`                    | yes      |
| click | Waiting        | `list`                   | opens that question: `step`                    | yes      |

The number, the mark and the detail count as the choice.

## Colour

| Part                         | Role                                        |
| ---------------------------- | ------------------------------------------- |
| segments                     | `accent`, then `border`                     |
| prompt                       | `primary` bold; with the focus `focus` bold |
| choice with the cursor       | `focus` bold underlined                     |
| empty and chosen marks       | `secondary`, `accent`                       |
| number                       | `primary` on `surface`                      |
| description, detail, help    | `secondary`                                 |
| required                     | `error`                                     |
| tick of an answered question | `success`                                   |

## Degradation

`NO_COLOR` draws the numbers without a fill; the marks say what is chosen, and bold and underline say where the cursor is:

```wireframe 40x11 id=mono-40
██████ ██████ ░░░░░░ ░░░░░░  2 of 4

How well does the report explain the
program? *

 1   ○ Clearly
 2   ◉ In part
 3   ○ Hardly
 4   ○ No report

[Back] [Next]
```

```text
Callouts (40x11, 0-based):
1. r6 c7-c13 Choice -- bold and underlined
2. r10 c7-c12 Next -- reversed, as any solid button
```

ASCII draws the marks in brackets, three cells where Unicode has one for a radio button:

```wireframe 40x10 id=ascii-40
###### ###### ###### ......  3 of 4

What should Noor work on next?

 1   [x] Missing values
 2   [ ] Names
 3   [x] Trying odd data
        |Something else                |

[Back] [Skip] [Next]
```

```text
Callouts (40x10, 0-based):
1. r4 c5-c7 Box -- ticked
2. r7 c8-c39 Written answer -- the well between its edges
```

```wireframe 40x6 id=ascii-radio-40
How far does draw.py get?  1 of 2
 1   ( ) To the end
 2   (*) Part of the way
 3   ( ) It never starts
1 to 3 picks, Enter goes on, Escape
leaves it out
```

```text
Callouts (40x6, 0-based):
1. r2 c5-c7 Mark -- the chosen radio button
```

## Open questions

- **Rows or cards.** Proposed: plain rows, because four choices take four rows and look like the radio buttons of any form. (owner to weigh) The alternative frames each choice, which makes a large target for a finger and takes three times the height:

```text standalone
── chars ──
How well does the report explain the program? *

╭──────────────────────────────────────────────────────────────────────────────╮
│ ○ Clearly                                                                 1  │
│   A reader could write the program from it                                   │
╰──────────────────────────────────────────────────────────────────────────────╯
╭──────────────────────────────────────────────────────────────────────────────╮
│ ◉ In part                                                                 2  │
│   The loop is explained, the colours are not                                 │
╰──────────────────────────────────────────────────────────────────────────────╯
── style ──
fff.ffff.ffff.fff.ffffff.fffffff.fff.ffffffff.e
.
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
r.s.ppppppp................................................................BBB.r
r...s.ssssss.sssss.sssss.sss.sssssss.ssss.ss...................................r
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
a.a.FFFFFFF................................................................BBB.a
a...sss.ssss.ss.ssssssssss.sss.sssssss.sss.sss.................................a
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
── legend ──
.  default
f  fg=focus bold -- the prompt
e  fg=error -- the mark of a required question
r  fg=border -- a line or an empty track
s  fg=secondary -- quiet text
p  fg=primary -- text
B  fg=primary bg=surface -- the number
a  fg=accent -- the ring and the mark of the chosen card
F  fg=focus bold underline -- the label that has the focus
```
