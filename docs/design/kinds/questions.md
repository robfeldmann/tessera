---
kind: view
status: implemented
wire: questions
swift: Questions
page: Work
group: work
milestone: 5
cells: drawn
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

For a form with fields of many sorts use [Field](field.md) and its controls. For one choice among many use a [Picker](../widgets/picker.md).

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

▐Back  [▌ ▐Next  ⏎▌
```

```text
Callouts (80x11, 0-based):
1. r0 c0-c26 Progress -- a segment for each question: `accent` up to this one, then `border`
2. r0 c29-c34 Count -- `secondary`
3. r2 c0-c44 Prompt -- `focus` bold while the question has the focus, else `primary` bold; content, wraps
4. r2 c46 Required -- `error`; there is no `Skip`
5. r3 c0-c41 Description -- `secondary`; content, wraps
6. r5 c0-c2 Number -- the key that picks the choice, for the first nine
7. r5 c5 Mark -- a radio button: `○` in `secondary`, chosen `◉` bold in `accent`
8. r6 c7-c13 Choice -- the chosen one has the focus: bold and underlined; content, wraps
9. r6 c20-c61 Detail -- `secondary`, in one column for all choices; wraps
10. r10 c0-c8 Back -- a [Button](button.md); off on the first question, and not drawn where there is only one
11. r10 c10-c18 Next -- the solid button; on the last question it says `Submit`, or the text the program gives as `submit`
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

▐Back  [▌ ▐Next  ⏎▌
── style ──
aaaaaa.aaaaaa.rrrrrr.rrrrrr..s.ss.s
.
fff.ffff.ffff.fff.ffffff.fffffff.fff.ffffffff.e
ssss.ss.ss.ss.sss.sss.sssss.ssss.sss.sssss
.
BBB..s.ppppppp......s.ssssss.sssss.sssss.sss.sssssss.ssss.ss
BBB..A.FFFFFFF......sss.ssss.ss.ssssssssss.sss.sssssss.sss.sss
BBB..s.pppppp.......ss.ssss.ssss.sss.sssssss.sssss.sss.sss
BBB..s.pp.pppppp
.
cBBBBkkkc.GSSSSQQQG
── legend ──
.  default
a  fg=accent -- a finished segment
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
A  fg=accent bold -- the chosen mark
k  fg=secondary bg=surface -- a key on a button
Q  fg=contrast bg=accent -- the key on the solid button
```

- **Marks.** They are those of the radio buttons and the checkboxes, so a choice looks alike in a form and here: `○` and `◉` for one answer, `[ ]` and `[✓]` for several.
- **A plain list.** The choices are rows with no frame round each, like the radio buttons of any form (owner decision, 2026-12-25). The questions take the page as it is; put them in a [Card](card.md) for a frame.

## Shape

The look is a style, set by `.questionsStyle(_:)` on a questionnaire or on anything that holds one (owner decision, 2026-12-25).

| Style              | Looks like                                             | For                                        |
| ------------------ | ------------------------------------------------------ | ------------------------------------------ |
| `.steps` (default) | one question at a time, with `Back`, `Skip` and `Next` | a short form that has the page to itself   |
| `.inline`          | the prompt, its choices in a row and a line of help    | one quick question in the middle of a page |
| `.list`            | all questions; the answered ones on one row each       | questions to be answered in any order      |

`.automatic` is the style until one is set: it draws `steps`. A described surface is sent the look as `variant`, and `.automatic` leaves the prop out.

- **`multi`** allows several answers and draws boxes.
- **`other`** adds a line to write an answer on: an [Input](input.md) child under the choices with the id `<question id>.other`, whose text belongs to the program. The line is drawn with the number after the last choice's, and that digit moves the cursor there; past nine choices it has none, and a question without choices draws none. Any text that is more than blanks is an answer.
- **Its mark.** The written answer has the mark of the choices, a box or a radio button, filled while its text is part of the answer. A question without choices draws no mark.
- **Text and choices.** With `multi` both hold: the answer is the ticked choices and then the text. Where one answer holds, the last thing done counts. Writing takes the choice away; choosing sets the text aside, which stays in its line and is not part of the answer. Erasing the text leaves a choice as it is.
- **`Skip`** goes on without an answer, and is there while the question has none. The event says `skip` alone. The last question has no `Skip`: there is nowhere to go on to, and `Submit` sends without its answer.
- **An answer is kept.** Once an optional question has one, `Skip` leaves the row, its cells staying, and `]` and PgDn go on as `Next` does: the answer stays, and the legend and the help say `next`.
- **Taking a pick back.** Where one answer holds and the question is not `required`, Space on the picked choice takes it back, and a written answer then counts again. Only Space does: a digit, a click or Enter on that choice leaves it picked, and a held Space does nothing more. A `required` question keeps its pick.
- **Values and ids** differ: no two choices of a question have the same value, and no two questions the same id. Choices of one value are ticked as one, and of two answers or questions with one id the last is sent.
- **`required`** takes `Skip` away and draws `Next` as switched off until there is an answer.
- **Sending.** `Submit` stands on the last question, and below a `list`. It is switched off as long as any `required` question lacks an answer: a click on it then does nothing, and Enter goes to the first question that lacks one. A submitted answer to a question the view does not have is left out, and the other answers reach `onSubmit`.
- **A button that cannot be pressed** names no key, and keeps the cells of one, so nothing moves when it can be pressed: `Back` on the first of several questions, the button that a `required` question holds off, and all of them on disabled questions.
- **Its ends are blank** in the `steps` look of an enabled questionnaire, not the `[` and `]` that a disabled [Button](button.md) draws elsewhere. The brackets are keys there, so beside `Skip  ]` they would read as one more. The ends are blank only where `surface` has a fill, which still shows a button. Where it has none, as without colour or on a light terminal of sixteen colours, dim alone would not say that it is a button, so the brackets stay. They stay in ASCII too, where every button is bracketed and the keys are words. No bracket key stands beside a button of a `list`, and disabled questions draw no key, so there the brackets stay.
- **The keys that leave a question** are `[` for back and `]` to skip or go on, as PgUp and PgDn, which work everywhere. `[` on the first question, and `]` on the last where it would do nothing, are left to the program, whose tabs may use them. Elsewhere `]` stays with the questions, on a required one that is not answered yet too, where the legend leaves it and PgDn out. In the written answer the brackets are text, so there the buttons show PgUp and PgDn. A button takes the cells of the wider of its two keys, so nothing in the row moves as the cursor comes and goes.
- **`hint`** replaces the line of help of `inline`.

## State model

| State          | Owner     | Type                                 | Reset or clamp rule                                                                                                                                                                |
| -------------- | --------- | ------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `answers`      | program   | for each question its values or text | changed by the program alone                                                                                                                                                       |
| picks          | NodeState | choices for each question            | cover `answers` until the program sends an answer the person never sent; a late echo of an earlier pick leaves a later one, in any order and with or without blanks around a text  |
| `step`         | program   | question number                      | clamped to the questions there are; a number the person went to that comes back late moves nothing. A number already passed, sent by a program that never answers, is ignored once |
| shown question | NodeState | question id, else its number         | moves at once with a key or a button; a `step` of the program's own replaces it; when `items` change it stays with its question, and with its number when that is gone             |
| cursor         | NodeState | choice, or the written answer        | the chosen one, else the first, until a key, a click or writing puts it somewhere; set again when the question changes                                                             |
| written text   | program   | `String`, in the `Input` child       | as [Input](input.md); without the child, the value in `answers` that names no choice; only the child's `edit` is writing, so a text the program changes leaves the picks           |
| caret          | NodeState | position in the text                 | as [Input](input.md); at the end when the cursor comes in                                                                                                                          |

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

▐Back  [▌ ▐Next  ⏎▌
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

 1   [✓] Missing values     A harbour without a lamp
 2   [ ] Names              What x and y stand for
 3   [✓] Trying odd data    An empty file, one harbour, a hundred
 4   [ ] Comments
 5   [ ]  Something else

▐Back  [▌           ▐Next  ⏎▌
```

```text
Callouts (80x12, 0-based):
1. r5 c5-c7 Box -- ticked, `accent`
2. r6 c9-c13 Choice -- the cursor is here and has not ticked it; Space does
3. r9 c9-c48 Written answer -- the `other` input, its placeholder in `secondary`; the box before it is ticked once its text is part of the answer
4. r11 c10-c18 Skip -- blank, as the question is answered; while it is not, `Skip` stands here
5. r9 c0-c2 Number -- the digit that moves the cursor to the written answer
```

```text
── chars ──
██████ ██████ ██████ ░░░░░░  3 of 4

What should Noor work on next?
Pick one to three.

 1   [✓] Missing values     A harbour without a lamp
 2   [ ] Names              What x and y stand for
 3   [✓] Trying odd data    An empty file, one harbour, a hundred
 4   [ ] Comments
 5   [ ]  Something else

▐Back  [▌           ▐Next  ⏎▌
── style ──
aaaaaa.aaaaaa.aaaaaa.rrrrrr..s.ss.s
.
ffff.ffffff.ffff.ffff.ff.fffff
ssss.sss.ss.ssssss
.
BBB..aaa.ppppppp.pppppp.....s.sssssss.sssssss.s.ssss
BBB..s.s.FFFFF..............ssss.s.sss.s.sssss.sss
BBB..aaa.pppppp.ppp.pppp....ss.sssss.sssss.sss.ssssssss.s.sssssss
BBB..s.s.pppppppp
BBB..s.s.wkkkkkkkkkkkkkkwwwwwwwwwwwwwwwwwwwwwwwww
.
cBBBBkkkc...........GSSSSQQQG
── legend ──
.  default
a  fg=accent -- a finished segment, or a ticked box
r  fg=border -- a line or an empty track
s  fg=secondary -- quiet text
f  fg=focus bold -- the prompt of the question with the focus
B  fg=primary bg=surface -- a number, or the label of a button
p  fg=primary -- text
F  fg=focus bold underline -- the label that has the focus
k  fg=secondary bg=surface -- the placeholder in its well, or a key on a button
c  fg=surface -- the caps of a button
G  fg=accent -- the caps of the solid button
S  fg=contrast bg=accent bold -- the label of the solid button
Q  fg=contrast bg=accent -- the key on the solid button
w  bg=surface -- the well beside its text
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
 5   [ ]  Something else

▐Back  [▌           ▐Next  ⏎▌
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

▐Back  [▌  Send back
```

```text
Callouts (40x9, 0-based):
1. r4 c7-c10 Choice -- the cursor starts on the first; it is not chosen before a key or a click
2. r8 c10-c23 Next -- `submit` on the last question; off until this required one has an answer
```

```text
── chars ──
██████ ██████ ██████ ██████  4 of 4

Which mark does it get? *

 1   ○ Pass
 2   ○ Pass, with a second draft
 3   ○ Not yet

▐Back  [▌  Send back
── style ──
aaaaaa.aaaaaa.aaaaaa.aaaaaa..s.ss.s
.
fffff.ffff.ffff.ff.ffff.e
.
BBB..s.FFFF
BBB..s.ppppp.pppp.p.pppppp.ppppp
BBB..s.ppp.ppp
.
cBBBBkkkc..dddd.dddd....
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
k  fg=secondary bg=surface -- a key on a button
```

### Inline

```wireframe 80x3 id=inline-80
How far does draw.py get?  1 of 2
 1   ○ To the end    2   ◉ Part of the way    3   ○ It never starts
▐Next  ⏎▌  1 to 3 picks one, ] next
```

```text
Callouts (80x3, 0-based):
1. r0 c27-c32 Count -- only with more questions than one
2. r1 c20-c41 Choices -- in a row, three cells apart; they wrap whole
3. r2 c0-c8 Next -- the one button of this look, so that a finger can go on too
4. r2 c11-c35 Help -- `hint`, else made from the question; `secondary`, wraps
```

```text
── chars ──
How far does draw.py get?  1 of 2
 1   ○ To the end    2   ◉ Part of the way    3   ○ It never starts
▐Next  ⏎▌  1 to 3 picks one, ] next
── style ──
fff.fff.ffff.fffffff.ffff..s.ss.s
BBB..s.pp.ppp.ppp...BBB..A.FFFFFFFFFFFFFFF...BBB..s.pp.ppppp.pppppp
GSSSSQQQG..s.ss.s.sssss.ssss.s.ssss
── legend ──
.  default
f  fg=focus bold -- the prompt of the question with the focus
s  fg=secondary -- quiet text
B  fg=primary bg=surface -- a number
p  fg=primary -- text
F  fg=focus bold underline -- the label that has the focus
G  fg=accent -- the caps of the solid button
S  fg=contrast bg=accent bold -- the label of the solid button
A  fg=accent bold -- the chosen mark
Q  fg=contrast bg=accent -- the key on the solid button
```

```wireframe 40x5 id=inline-40
How far does draw.py get?  1 of 2
 1   ○ To the end
 2   ◉ Part of the way
 3   ○ It never starts
▐Next  ⏎▌  1 to 3 picks one, ] next
```

```text
Callouts (40x5, 0-based):
1. r1-r3 c0-c21 Choices -- one below the other as soon as they do not fit in one row
```

The help is put together from what the question allows. An empty `hint` leaves it out.

| Part     | When                                   | Words                                                                                            |
| -------- | -------------------------------------- | ------------------------------------------------------------------------------------------------ |
| numbers  | always                                 | `1 to 3 picks one`; with `multi` `1 to 3 ticks`                                                  |
| writing  | `other`                                | `, 4 to write your own`, the digit of the written answer; past nine choices `↓`, `Down` in ASCII |
| skipping | not `required`, no answer, not last    | `, ] skips`; `, PgDn skips` in the written answer                                                |
| going on | not `required`, answered, not the last | `, ] next`; `, PgDn next` in the written answer                                                  |

### List

```wireframe 80x9 id=list-80
✔ How far does draw.py get?  Part of the way
✔ How well does the report explain the program?  In part

3 What should Noor work on next?
   1   [✓] Missing values    2   [ ] Names    3   [ ] Trying odd data

4 Which mark does it get? *

3 of 4 answered  [Send back   ]
```

```text
Callouts (80x9, 0-based):
1. r0 c0-c43 Answered -- a tick, the prompt in `secondary` and the answer in `primary`
2. r3 c0-c31 Current -- its number, its prompt and its choices
3. r6 c0-c26 Waiting -- its number and its prompt
4. r8 c0-c14 Count -- `secondary`
5. r8 c17-c30 Next -- `submit`; off while a required question waits
```

```text
── chars ──
✔ How far does draw.py get?  Part of the way
✔ How well does the report explain the program?  In part

3 What should Noor work on next?
   1   [✓] Missing values    2   [ ] Names    3   [ ] Trying odd data

4 Which mark does it get? *

3 of 4 answered  [Send back   ]
── style ──
g.sss.sss.ssss.sssssss.ssss..pppp.pp.ppp.ppp
g.sss.ssss.ssss.sss.ssssss.sssssss.sss.ssssssss..pp.pppp
.
s.ffff.ffffff.ffff.ffff.ff.fffff
..BBB..aaa.FFFFFFFFFFFFFF...BBB..s.s.ppppp...BBB..s.s.pppppp.ppp.pppp
.
s.ppppp.pppp.pppp.pp.pppp.e
.
s.ss.s.ssssssss..ddddd.dddd...d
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

3 of 4 answered  [Send back   ]
```

```text
Callouts (40x14, 0-based):
1. r1 c2-c16 Answer -- under its prompt where the row has no room
```

The current question counts as soon as it has an answer. It folds to its row when the person goes on to another.

### Empty

Without questions the kind draws nothing. A question without choices shows its written answer alone.

## Key table

The questions are one stop for Tab, and the written answer is part of it: while the cursor is there, the questions hand its keys on to the `Input`. A key drawn on a button belongs to the questions and works while they have the focus.

On a choice:

| Key                                   | Precondition                                                   | Effect                                                                              | Consumed |
| ------------------------------------- | -------------------------------------------------------------- | ----------------------------------------------------------------------------------- | -------- |
| ↓, →, j, l                            | one answer, another choice below                               | moves the cursor there and chooses it: `change`                                     | yes      |
| ↑, ←, h, k                            | one answer                                                     | the same upward; from the first choice to the last                                  | yes      |
| ↓, →, ↑, ←, h, j, k, l                | `multi`                                                        | moves the cursor and ticks nothing                                                  | yes      |
| ↓, →, j, l                            | on the last choice, `other`                                    | moves the cursor to the written answer                                              | yes      |
| ↓, →, j, l                            | on the last choice, no `other`                                 | goes round to the first choice, as above                                            | yes      |
| Space                                 | always                                                         | chooses it; with `multi` ticks it or takes the tick away: `change`                  | yes      |
| Space                                 | on the picked choice, one answer, not `required`; not a repeat | takes it back: `change`                                                             | yes      |
| 1 to 9                                | that choice is there                                           | moves the cursor there and chooses it; with `multi` ticks it or takes the tick away | yes      |
| the digit after the last choice, to 9 | `other`                                                        | moves the cursor to the written answer and picks nothing                            | yes      |
| [                                     | PgUp would do something                                        | as PgUp, below                                                                      | yes      |
| [                                     | PgUp would do nothing                                          | left to the program                                                                 | no       |
| ]                                     | PgDn would, or not the last                                    | as PgDn, below                                                                      | yes      |
| ]                                     | on the last, PgDn would do nothing                             | left to the program                                                                 | no       |
| Enter                                 | one answer, this choice not chosen                             | chooses it and stays: `change`                                                      | yes      |
| Enter                                 | any other case                                                 | goes on, as below                                                                   | yes      |

In the written answer:

| Key        | Precondition            | Effect                                                                                         | Consumed |
| ---------- | ----------------------- | ---------------------------------------------------------------------------------------------- | -------- |
| text, ←, → | always                  | as in an [Input](input.md), digits, brackets, `h`, `j`, `k`, `l` and blanks too: `edit`        | yes      |
| ↑          | caret on the first line | moves the cursor to the last choice; chooses it only if the text is blank and one answer holds | yes      |
| ↓          | caret on the last line  | nothing                                                                                        | yes      |
| Enter      | always                  | goes on, as below                                                                              | yes      |

In both:

| Key               | Precondition                                              | Effect                                                        | Consumed |
| ----------------- | --------------------------------------------------------- | ------------------------------------------------------------- | -------- |
| PgUp              | not on the first question                                 | previous question: `action` with `back`                       | yes      |
| PgDn              | not `required`, no answer, not in a `list`; not the last  | leaves the question out, as `Skip` does: `action` with `skip` | yes      |
| PgDn              | answered, or in a `list` and not `required`; not the last | next question: `action` with `next`                           | yes      |
| PgUp, PgDn        | any other case                                            | nothing                                                       | yes      |
| Enter             | held, so a repeat of the key                              | nothing; only a press acts                                    | yes      |
| j, l or the digit | held, having moved the cursor into the written answer     | nothing; a new press types as usual                           | yes      |
| Esc               | always                                                    | goes on to the program, which may close the questions         | no       |
| Tab, Shift-Tab    | always                                                    | leaves the questions                                          | no       |

`inline` draws no `Skip`, and `]` and PgDn skip or go on there too, as its help says. The legend lists `↑ choices` in the written answer of a question that has choices, and nowhere else. There it drops `back`, whose button names the key, before the other entries. Enter is listed as `choose` while it would pick the choice under the cursor and stay, and by where it goes otherwise; it is left out before the last question while a `required` answer is missing and Enter would do nothing. With `multi` the arrows are listed as `move`, since they pick nothing. A narrow legend keeps how to choose: Space with `multi`, else the arrows.

A key in none of these tables goes on to the program, or in the written answer to the `Input`.

**Going on**, by Enter, or by a click on the button while it is not switched off:

| Where                                    | Precondition                            | Effect                                                                    |
| ---------------------------------------- | --------------------------------------- | ------------------------------------------------------------------------- |
| `steps` or `inline`, before the last one | answered, or not `required`             | next question: `action` with `next`                                       |
| `steps` or `inline`, before the last one | `required`, no answer                   | nothing                                                                   |
| the last one, or `list`                  | every `required` question has an answer | `action` with `submit`, without text that is set aside                    |
| the last one, or `list`                  | one of them has none                    | Enter alone: shows the first of those and puts the cursor on it: `select` |

In a `list` Enter does what the button below it does, whichever question is unfolded; `]` and PgDn go to the next one.

## Events

| Event    | Carries                                                                                      | When                                                                   |
| -------- | -------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------- |
| `change` | `item`, the question; `value`, its answer, if it has one; a `Questions` sends its ticks only | a choice was picked, its tick changed, or the only pick was taken back |
| `action` | `act`: `next`, `back` or `skip`; `item`, the question left                                   | the shown question changed by a button or its key, or one was skipped  |
| `action` | `act`: `submit`; `value`, the answers to all questions                                       | the questions were sent                                                |
| `select` | `item`, the question                                                                         | a row of a `list` was opened, or Enter went to a missing answer        |

With `multi` a `value` is a list. A `change` that leaves no answer has no `value`. Writing is told by the `Input` child's own `edit`.

## Mouse table

Regions are the callouts of `anatomy`, `multi-80` and `list-80`. A click on a button that is switched off does nothing, as for every [Button](button.md).

| Event | Region         | Precondition           | Effect                                                                       | Consumed |
| ----- | -------------- | ---------------------- | ---------------------------------------------------------------------------- | -------- |
| click | Choice         | always                 | takes the focus and chooses it; with `multi` ticks it or takes the tick away | yes      |
| click | Written answer | `other`                | takes the focus and puts the caret there                                     | yes      |
| click | Back           | not the first question | as PgUp                                                                      | yes      |
| click | Skip           | drawn before the last  | leaves the question out: `action` with `skip`                                | yes      |
| click | Next           | not switched off       | goes on, as in the table above                                               | yes      |
| click | Next           | switched off           | nothing                                                                      | no       |
| click | Answered       | `list`                 | opens that question: `select`                                                | yes      |
| click | Waiting        | `list`                 | opens that question: `select`                                                | yes      |

The number, the mark and the detail count as the choice. The written answer's number counts as the written answer.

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

`NO_COLOR` draws the numbers without a fill; the marks say what is chosen, and bold and underline say where the cursor is. A button that is off stays in brackets, dim:

```wireframe 40x11 id=mono-40
██████ ██████ ░░░░░░ ░░░░░░  2 of 4

How well does the report explain the
program? *

 1   ○ Clearly
 2   ◉ In part
 3   ○ Hardly
 4   ○ No report

[Back  [] ▐Next  ⏎▌
```

```text
Callouts (40x11, 0-based):
1. r6 c7-c13 Choice -- bold and underlined
2. r10 c10-c18 Next -- reversed, as any solid button
```

ASCII draws the marks in brackets, three cells where Unicode has one for a radio button. A bracket key would read as part of a button's frame, so there the buttons always show PgUp and PgDn, and the brackets still work:

```wireframe 40x10 id=ascii-40
###### ###### ###### ......  3 of 4

What should Noor work on next?

 1   [x] Missing values
 2   [ ] Names
 3   [x] Trying odd data
 4   [ ] |Something else               |

[Back  pgup]              [Next  enter]
```

```text
Callouts (40x10, 0-based):
1. r4 c5-c7 Box -- ticked
2. r7 c9-c39 Written answer -- the well between its edges
```

```wireframe 40x5 id=ascii-radio-40
How far does draw.py get?  1 of 2
 1   ( ) To the end
 2   (*) Part of the way
 3   ( ) It never starts
[Next  enter]  1 to 3 picks one, ] next
```

```text
Callouts (40x5, 0-based):
1. r2 c5-c7 Mark -- the chosen radio button
```

## Requirements

- `questions in a list submit nothing on Enter while a required question has no answer, and show that question` (Going on)
- `questions in a list submit on Enter from a question that is not the last` (Going on)
- `questions skip what is not required on PgDn, except in a list` (Key table)
- `questions ignore a click on Submit while it is switched off` (Mouse table)
- `questions choose the choice under the cursor on Enter before they go on` (Key table)
- `questions let Esc through` (Key table)
- `questions send a pick and then no written text where one answer holds` (Shape)
- `questions send the ticked choices and then the text with multi` (Shape)
- `going on from an answered optional question keeps the answer` (Key table)
- `Space takes back the only pick of an optional question` (Key table)
- `a held Space does not take a pick back` (Key table)
- `a held Enter acts once` (Key table)
- `a step that comes back late does not move the person` (State model)
- `a question added before the shown one leaves it shown` (State model)
- `text the program changes is not writing` (State model)
- `a button that is off has blank ends only beside bracket keys and over a fill` (Shape)
- `a list and disabled questions keep the brackets of a button that is off` (Shape)
- `the written answer has no digit past nine` (Shape)
- `the closing bracket leaves no required question out` (Key table)
- `in the written answer the keys of a choice are text` (Key table)
- `a bracket with nowhere to go is left to the program` (Key table)
- `the closing bracket turns no tab while a required question waits` (Key table)
- `a key held into the written answer types nothing until pressed again` (Key table)
