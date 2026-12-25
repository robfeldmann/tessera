---
kind: view
status: wireframed
wire: doc
swift: Doc
page: Text
group: documents
milestone: 5
cells: fallback
described: true
props:
- comment
- comments
- edit
- jump
- text
---

# Doc

A Markdown document that somebody reads, comments on in the margin, and may edit where it stands. A comment belongs to the words it is about, so it stands beside them and its number is at both.

The body is drawn as [Md](md.md) draws it. The program owns the source and the comments; the document owns what the reader is doing, such as the selection, the note being written and the scroll position, and sends an event for each change it asks for.

The reference has no page for this kind. Its props and events are those of `Doc` in swift-tern-sdk 0.6.0; the drawing is Tessera's own.

## API direction

```swift
Doc(report)
  .comment()
  .comments(notes)
  .onComment { target, note in Action.commented(target, note) }
```

| Prop       | Value                | Meaning                                                                                                                                                                                                                                                          |
| ---------- | -------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `text`     | `String?`            | The Markdown source.                                                                                                                                                                                                                                             |
| `edit`     | `Bool`               | The reader may change the source.                                                                                                                                                                                                                                |
| `comment`  | `Bool`               | The reader may add a comment, change one and delete one.                                                                                                                                                                                                         |
| `comments` | `[DocMarginComment]` | Each has an `id`, the `quote` it is about, the `note`, and `at`, where the quote starts in the source in UTF-16 units. Without `at`, or when the quote is not at it, the first place in the source with these words. The person's own edits [move it](#editing). |
| `jump`     | `DocHeadingJump`     | Scrolls to a heading, counted from 0. A new `n` scrolls again.                                                                                                                                                                                                   |

| Event       | Carries                                                             | When                                                                                                           |
| ----------- | ------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------- |
| `change`    | the whole new source                                                | a key, a paste or a cut changed the source, once for each (owner to weigh); nothing more when the editing ends |
| `comment`   | the quote, its place and the note, or a comment's `id` and new note | a note is saved                                                                                                |
| `uncomment` | the comment's `id`                                                  | a comment is deleted                                                                                           |
| `editing`   | on or off                                                           | editing starts or ends                                                                                         |

A saved note is only asked for: it shows once the program sends it back. An edited source shows at once, and stays until the program gives [another text](#editing).

## Anatomy

- **Body.** As [Md](md.md#anatomy): prose wraps at the [readable width](../primitives/readable-width.md) or at what the margin leaves, and code and tables may be wider than prose (owner decision, 2026-10-18).
- **Margin.** 26 cells after a gap of two. It starts after the 72 cells of prose, or after the widest block when a table or code is wider, and never leaves the body more than the width less 28. It is there while `comment` is on or there are comments, so the first comment does not move the text. Its size is [open](#open-questions).
- **Commented words.** Underlined in the colours they have, then the comment's number in brackets in `accent`. How they are marked is [open](#open-questions). Comments are numbered in the order of their words. Where two overlap, the words they share are underlined once and each number stands at the end of its own words, `[1][2]` when they end together. In code and in a table the words are underlined where they are and the number stands at the end of the row, so no column moves.
- **Comment.** A [rail](../primitives/leading-rail.md) in `accent`, the number, and the note in `secondary`. It starts on the row where its words start, or one blank row under the comment before it if that one is still going.
- **Reading position.** One word, a chip in the default foreground, while a document that can be commented on or edited has the focus. The keys act there.
- **Comment button.** While words are selected and `comment` is on, a small primary [button](button.md) in the margin on the row where the selection starts.
- **Scrolling.** In a height that is too small the document scrolls, margin and body together, with the scroll mark of a [scroll view](scroll.md). At its full height inside a scroll view it does not: that view moves, and the reading position is what that view keeps in sight.

## States

### a marked report

Noor's report with two comments. At 100 columns the body has its full 72 cells.

```wireframe 100x14 id=report-100
# Harbour Lights

Gull Quay at high tide, drawn by my program.

## What it does

It reads the list of harbours and paints each one at night: sky, lamp,
then water. My program works for every harbour in the file.[1] The tide   │ [1] Did you try Skerry
sets how high the water is.                                               │     Point? It stops
                                                                          │     there.
## What was hard

Making the light fade. I draw it in five steps[2], and each step is a     │ [2] Show me one step on
bit darker. The code is in draw.py.                                       │     its own.
```

```text
── chars ──
# Harbour Lights

Gull Quay at high tide, drawn by my program.

## What it does

It reads the list of harbours and paints each one at night: sky, lamp,
then water. My program works for every harbour in the file.[1] The tide   │ [1] Did you try Skerry
sets how high the water is.                                               │     Point? It stops
                                                                          │     there.
## What was hard

Making the light fade. I draw it in five steps[2], and each step is a     │ [2] Show me one step on
bit darker. The code is in draw.py.                                       │     its own.
── style ──
AABBBBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC

AAABBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
CCCCCCCCCCCCDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDEEECCCCCCCCC...ECEEECAAAAAAAAAAAAAAAAAA
CCCCCCCCCCCCCCCCCCCCCCCCCCC...............................................ECCCCCAAAAAAAAAAAAAAA
..........................................................................ECCCCCAAAAAA
AAABBBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCFFFFFFFFFFEEECCCCCCCCCCCCCCCCCCCG.....ECEEECAAAAAAAAAAAAAAAAAAA
GGGGGGGGGGCCCCCCCCCCCCCCCCCHHHHHHHC.......................................ECCCCCAAAAAAAA
── legend ──
.  default
A  fg=secondary -- notes, heading marks
B  fg=accent bold
C  fg=primary
D  fg=primary underline -- commented words
E  fg=accent -- numbers, rails
F  fg=primary bold underline
G  fg=primary italic
H  fg=warning bg=surface
```

```text
Callouts (100x14, 0-based):
1. r7 c12-c58     Commented words -- underlined
2. r7 c59-c61     Number -- `accent`, straight after the words
3. r7-r9 c74-c99  Comment -- rail, number and note, from the row its words are on
4. r0-r13 c0-c71  Body -- as Md draws it
```

```wireframe 80x16 id=report-80
# Harbour Lights

Gull Quay at high tide, drawn by my program.

## What it does

It reads the list of harbours and paints each one at
night: sky, lamp, then water. My program works for    │ [1] Did you try Skerry
every harbour in the file.[1] The tide sets how high  │     Point? It stops
the water is.                                         │     there.

## What was hard

Making the light fade. I draw it in five steps[2],    │ [2] Show me one step on
and each step is a bit darker. The code is in         │     its own.
draw.py.
```

```text
── chars ──
# Harbour Lights

Gull Quay at high tide, drawn by my program.

## What it does

It reads the list of harbours and paints each one at
night: sky, lamp, then water. My program works for    │ [1] Did you try Skerry
every harbour in the file.[1] The tide sets how high  │     Point? It stops
the water is.                                         │     there.

## What was hard

Making the light fade. I draw it in five steps[2],    │ [2] Show me one step on
and each step is a bit darker. The code is in         │     its own.
draw.py.
── style ──
AABBBBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC

AAABBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCDDDDDDDDDDDDDDDDDDDD....ECEEECAAAAAAAAAAAAAAAAAA
DDDDDDDDDDDDDDDDDDDDDDDDDDEEECCCCCCCCCCCCCCCCCCCCCCC..ECCCCCAAAAAAAAAAAAAAA
CCCCCCCCCCCCC.........................................ECCCCCAAAAAA

AAABBBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCFFFFFFFFFFEEEC....ECEEECAAAAAAAAAAAAAAAAAAA
CCCCCCCCCCCCCCCCCGGGGGGGGGGGGCCCCCCCCCCCCCCCC.........ECCCCCAAAAAAAA
HHHHHHHC
── legend ──
.  default
A  fg=secondary
B  fg=accent bold
C  fg=primary
D  fg=primary underline
E  fg=accent
F  fg=primary bold underline
G  fg=primary italic
H  fg=warning bg=surface
```

```text
Callouts (80x16, 0-based):
1. r0-r15 c0-c51    Body -- 52 cells beside the margin
2. r7-r9 c54-c79    First comment -- starts where its words start, wraps after its number
3. r13-r14 c54-c79  Second comment
```

Under 64 columns there is no margin: a comment follows the block its words are in.

```wireframe 40x21 id=report-40
# Harbour Lights

Gull Quay at high tide, drawn by my
program.

## What it does

It reads the list of harbours and paints
each one at night: sky, lamp, then
water. My program works for every
harbour in the file.[1] The tide sets
how high the water is.
│ [1] Did you try Skerry Point? It stops
│     there.

## What was hard

Making the light fade. I draw it in five
steps[2], and each step is a bit darker.
The code is in draw.py.
│ [2] Show me one step on its own.
```

```text
── chars ──
# Harbour Lights

Gull Quay at high tide, drawn by my
program.

## What it does

It reads the list of harbours and paints
each one at night: sky, lamp, then
water. My program works for every
harbour in the file.[1] The tide sets
how high the water is.
│ [1] Did you try Skerry Point? It stops
│     there.

## What was hard

Making the light fade. I draw it in five
steps[2], and each step is a bit darker.
The code is in draw.py.
│ [2] Show me one step on its own.
── style ──
AABBBBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
CCCCCCCC

AAABBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
CCCCCCCDDDDDDDDDDDDDDDDDDDDDDDDDD
DDDDDDDDDDDDDDDDDDDDEEECCCCCCCCCCCCCC
CCCCCCCCCCCCCCCCCCCCCC
ECEEECAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
ECCCCCAAAAAA

AAABBBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCFFFF
FFFFFEEECCCCCCCCCCCCCCCCCCCGGGGGGGGGGGGC
CCCCCCCCCCCCCCCHHHHHHHC
ECEEECAAAAAAAAAAAAAAAAAAAAAAAAAAAA
── legend ──
A  fg=secondary
B  fg=accent bold
C  fg=primary
D  fg=primary underline
E  fg=accent
F  fg=primary bold underline
G  fg=primary italic
H  fg=warning bg=surface
```

```text
Callouts (40x21, 0-based):
1. r12-r13  First comment -- under its block, no blank row between
2. r20      Second comment
```

```wireframe 40x21 id=report-ascii-40
# Harbour Lights

Gull Quay at high tide, drawn by my
program.

## What it does

It reads the list of harbours and paints
each one at night: sky, lamp, then
water. My program works for every
harbour in the file.[1] The tide sets
how high the water is.
| [1] Did you try Skerry Point? It stops
|     there.

## What was hard

Making the light fade. I draw it in five
steps[2], and each step is a bit darker.
The code is in draw.py.
| [2] Show me one step on its own.
```

```text
Callouts (40x21, 0-based):
1. r12  ASCII rail -- `|`
```

```wireframe 40x21 id=report-mono-40
# Harbour Lights

Gull Quay at high tide, drawn by my
program.

## What it does

It reads the list of harbours and paints
each one at night: sky, lamp, then
water. My program works for every
harbour in the file.[1] The tide sets
how high the water is.
│ [1] Did you try Skerry Point? It stops
│     there.

## What was hard

Making the light fade. I draw it in five
steps[2], and each step is a bit darker.
The code is in draw.py.
│ [2] Show me one step on its own.
```

```text
── chars ──
# Harbour Lights

Gull Quay at high tide, drawn by my
program.

## What it does

It reads the list of harbours and paints
each one at night: sky, lamp, then
water. My program works for every
harbour in the file.[1] The tide sets
how high the water is.
│ [1] Did you try Skerry Point? It stops
│     there.

## What was hard

Making the light fade. I draw it in five
steps[2], and each step is a bit darker.
The code is in draw.py.
│ [2] Show me one step on its own.
── style ──
AABBBBBBBBBBBBBB




AAABBBBBBBBBBBB



.......CCCCCCCCCCCCCCCCCCCCCCCCCC
CCCCCCCCCCCCCCCCCCCC

......AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
......AAAAAA

AAABBBBBBBBBBBBB

....................................DDDD
DDDDD......................EEEEEEEEEEEE

......AAAAAAAAAAAAAAAAAAAAAAAAAAAA
── legend ──
.  default
A  dim
B  bold
C  underline
D  bold underline
E  italic
```

### reading with the keys

With `comment` or `edit` on, a document that takes the focus shows where the reader is: on the first word in view, and later where they left it. The arrows move the position by a word and by a row, and the document scrolls to keep it in sight. Here it stands on the first word of the sentence after the commented one.

```wireframe 80x6 id=reading-80
## What it does

It reads the list of harbours and paints each one at
night: sky, lamp, then water. My program works for    │ [1] Did you try Skerry
every harbour in the file.[1] The tide sets how high  │     Point? It stops
the water is.                                         │     there.
```

```text
── chars ──
## What it does

It reads the list of harbours and paints each one at
night: sky, lamp, then water. My program works for    │ [1] Did you try Skerry
every harbour in the file.[1] The tide sets how high  │     Point? It stops
the water is.                                         │     there.
── style ──
AAABBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCDDDDDDDDDDDDDDDDDDDD....ECEEECAAAAAAAAAAAAAAAAAA
DDDDDDDDDDDDDDDDDDDDDDDDDDEEECFFFCCCCCCCCCCCCCCCCCCC..ECCCCCAAAAAAAAAAAAAAA
CCCCCCCCCCCCC.........................................ECCCCCAAAAAA
── legend ──
.  default
A  fg=secondary
B  fg=accent bold
C  fg=primary
D  fg=primary underline
E  fg=accent
F  fg=contrast bg=focus bold -- the reading position
```

```text
Callouts (80x6, 0-based):
1. r4 c30-c32  Reading position -- one word; Shift with an arrow selects from here
2. r3 c56-c58  Number -- Enter on any of the words before it opens note 1
```

```wireframe 40x9 id=reading-40
## What it does

It reads the list of harbours and paints
each one at night: sky, lamp, then
water. My program works for every
harbour in the file.[1] The tide sets
how high the water is.
│ [1] Did you try Skerry Point? It stops
│     there.
```

Without colour the position is in reverse video, and so are selected words. The two are never on screen together: a selection takes the place of the position.

```wireframe 40x9 id=reading-mono-40
## What it does

It reads the list of harbours and paints
each one at night: sky, lamp, then
water. My program works for every
harbour in the file.[1] The tide sets
how high the water is.
│ [1] Did you try Skerry Point? It stops
│     there.
```

```text
── chars ──
## What it does

It reads the list of harbours and paints
each one at night: sky, lamp, then
water. My program works for every
harbour in the file.[1] The tide sets
how high the water is.
│ [1] Did you try Skerry Point? It stops
│     there.
── style ──
AAABBBBBBBBBBBB



.......CCCCCCCCCCCCCCCCCCCCCCCCCC
CCCCCCCCCCCCCCCCCCCC....DDD

......AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
......AAAAAA
── legend ──
.  default
A  dim
B  bold
C  underline
D  reverse
```

A document only to be read has nothing to do at a word, so it has no position. It takes the focus when its height holds fewer rows than it has, scrolls by the keys of a [Scroll](scroll.md#key-table), and shows the focus on its track, as [Code](code.md#a-view-of-its-own) does. Here 6 of 18 rows are in view.

```wireframe 40x6 id=height-40
# Harbour Lights                       █
                                       █
Gull Quay at high tide, drawn by my    ┃
program.                               ┃
                                       ┃
## What it does                        ┃
```

```text
── chars ──
# Harbour Lights                       █
                                       █
Gull Quay at high tide, drawn by my    ┃
program.                               ┃
                                       ┃
## What it does                        ┃
── style ──
AABBBBBBBBBBBBBB.......................C
.......................................C
DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD....E
DDDDDDDD...............................E
.......................................E
AAABBBBBBBBBBBB........................E
── legend ──
.  default
A  fg=secondary
B  fg=accent bold
C  fg=accent
D  fg=primary
E  fg=focus bold -- the track, with focus
```

### words selected

A drag, or Shift with a key that moves the position, selects words, from any word to any other. Enter always writes a new note for them, whatever comments they touch. The button stands in the margin, over no text, once the pointer is let go or the last key is 300 ms ago.

```wireframe 80x4 id=selected-80
## What was hard

Making the light fade. I draw it in five steps, and
each step is a bit darker. The code is in draw.py.    ▐Comment  ⏎▌
```

```text
── chars ──
## What was hard

Making the light fade. I draw it in five steps, and
each step is a bit darker. The code is in draw.py.    ▐Comment  ⏎▌
── style ──
AAABBBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCDDDDDDDDDDCCCCC
CCCCCCCCCCCCCEEEEEEEEEEEECCCCCCCCCCCCCCCCCFFFFFFFC....GHHHHHHHHHHG
── legend ──
.  default
A  fg=secondary
B  fg=accent bold
C  fg=primary
D  fg=primary bold
E  fg=primary italic bg=selection.fill -- selected words
F  fg=warning bg=surface
G  fg=accent
H  fg=contrast bg=accent bold
```

```text
Callouts (80x4, 0-based):
1. r3 c54-c65  Comment button -- caps and fill in `accent`; opens a note for the selected words
```

Under 64 columns it is a row under the block.

```wireframe 40x6 id=selected-40
## What was hard

Making the light fade. I draw it in five
steps, and each step is a bit darker.
The code is in draw.py.
▐Comment  ⏎▌
```

```text
Callouts (40x6, 0-based):
1. r5 c0-c11  Comment button
```

### a note open

A press on a comment, or Enter with the position on its words, opens the note for writing; where the words of several overlap, Enter opens the one whose words start last. A new note opens the same way, empty and without `Delete`. Enter saves, so a line break is Ctrl-J, or Shift-Enter where the terminal tells it from Enter, as in an [Editor](editor.md#key-table). A press elsewhere closes a note that was not changed. It saves nothing: a note with unsaved text stays open as it is until it is saved or given up with Escape. The focus goes where the press or Tab sends it, and when the document has it again the keys are the note's. While it stands, a press on another comment or on the text only gives the note the focus back, so there is never a second note. Below 64 columns the open note is under its block.

```wireframe 80x7 id=note-80
## What it does

It reads the list of harbours and paints each one at
night: sky, lamp, then water. My program works for    │ [1] Did you try Skerry
every harbour in the file.[1] The tide sets how high  │     Point? It stops
the water is.                                         │     there.
                                                      │ ▐Save  ⏎▌ ▐Delete▌
```

```text
── chars ──
## What it does

It reads the list of harbours and paints each one at
night: sky, lamp, then water. My program works for    │ [1] Did you try Skerry
every harbour in the file.[1] The tide sets how high  │     Point? It stops
the water is.                                         │     there.
                                                      │ ▐Save  ⏎▌ ▐Delete▌
── style ──
AAABBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCDDDDDDDDDDDDDDDDDDDD....ECEEECFFFFFFFFFFFFFFFFFFGG
DDDDDDDDDDDDDDDDDDDDDDDDDDEEECCCCCCCCCCCCCCCCCCCCCCC..ECCCCCFFFFFFFFFFFFFFFGGGGG
CCCCCCCCCCCCC.........................................ECCCCCFFFFFFHGGGGGGGGGGGGG
......................................................ECEIIIIIIIECJKKKKKKJ
── legend ──
.  default
A  fg=secondary
B  fg=accent bold
C  fg=primary
D  fg=primary underline
E  fg=accent
F  fg=primary bg=surface -- the note, a field on its well
G  bg=surface
H  fg=primary reverse -- caret
I  fg=contrast bg=accent bold
J  fg=faint(destructive)
K  fg=destructive bg=faint(destructive)
```

```text
Callouts (80x7, 0-based):
1. r3-r5 c60-c79  Note field -- grows as it is written
2. r6 c56-c64     Save -- a primary button
3. r6 c66-c73     Delete -- a danger button; deleting everything in the note and saving does the same
```

```wireframe 40x8 id=note-40
It reads the list of harbours and paints
each one at night: sky, lamp, then
water. My program works for every
harbour in the file.[1] The tide sets
how high the water is.
│ [1] Did you try Skerry Point? It stops
│     there.
│ ▐Save  ⏎▌ ▐Delete▌
```

### editing

With `edit` on, a double-click puts the caret where it was pressed, and Enter puts it at the reading position. The document shows its source, with the Markdown marks in `secondary`, and no margin, because the places of the comments change with every key. Escape, a press outside the document, the focus going elsewhere and `edit` turning off all end it, and each sends `editing`.

In the source the keys, the presses and the edits to take back are those of an [Editor](editor.md#key-table): Tab goes to the next view, and Up on the first row and Down on the last go to the view around the document. The edits to take back are dropped when the editing ends, and when the program replaces the draft (owner to weigh).

The draft is the document's until the program says otherwise (owner to weigh):

- A program that answers late, with a draft the person has typed on from, changes nothing. The last 1,000 drafts it has not answered are known; an answer to an older one counts as its own text.
- Any other text replaces the draft. The caret stays with the letters around it, and the editing goes on. The text the program already gave is no answer, so it cannot refuse an edit by keeping that text.
- After the editing the document is drawn from the draft, and stays so when the program never answers. Once the program's text is the one drawn, every later text is its own.
- A comment moves with its words as the person edits, whatever is written, pasted or deleted beside them. The same words written before or after them do not take it. Undo and redo put every comment where it was in the text they bring back. When the person makes an earlier text again by hand, the comments whose words were whole, and which that edit did not touch, only move; the others go where they were in that text.
- A comment has no words while some of them are deleted, something is written among them, or an accent joins an end of them, since a place never ends inside a character. It has them again once they stand whole where they were; of two places that have them, the nearer one. When the editing ends without that, it goes to its `at` if the quote is there, else to the first place with the quote, else it is not drawn (owner to weigh).
- A comment sent with the `quote` and the `at` it had stays with its words, so a program does not have to follow the edits (owner to weigh). A new comment, or another `at`, is a place in the text it is sent with, also when that is a draft the person has typed on from: the comment goes along through what was edited since. Where that text does not have the quote at `at` but the draft that shows does, it is a place in that one, for a program that keeps its own text (owner to weigh).
- A text of the program's own has its comments where the program says.
- A program that puts an old draft back while the person edits is not heard, and an answer that comes after the editing and after the drafts were forgotten shows until the next one (owner to weigh).

The word at the caret keeps its row in the view when the document turns into its source and back, as far as the rows go: near the top and the end it moves (owner to weigh). At full height the view around the document keeps the caret in sight instead. Afterwards the position is on the word the caret touches, or the next one. A `jump` that comes while the source shows waits for the end.

```wireframe 80x4 id=editing-80
## What was hard

Making the light fade. I draw it in **five steps**, and each step is *a
bit darker*. The code is in `draw.py`.
```

```text
── chars ──
## What was hard

Making the light fade. I draw it in **five steps**, and each step is *a
bit darker*. The code is in `draw.py`.
── style ──
AAABBBBBBBBBBBBB

BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBAABBBBBBBBBBAABBBBBBBBBBBBBBBBBBBAB
BBBCBBBBBBABBBBBBBBBBBBBBBBBABBBBBBBAB
── legend ──
A  fg=secondary -- Markdown marks
B  fg=primary
C  fg=primary reverse -- caret
```

```wireframe 40x5 id=editing-40
## What was hard

Making the light fade. I draw it in
**five steps**, and each step is *a bit
darker*. The code is in `draw.py`.
```

### Minimum

There is no least width (owner decision, 2026-10-10), as in [Md](md.md#minimum): a word longer than the row breaks between characters.

```wireframe 16x3 id=minimum-16
The code is in
labs/noor/draw.p
y.
```

### empty

A document without a source has no rows. With `edit` on it has one blank row, so there is somewhere to start; what belongs there is said by a label above it.

## State model

| State          | Owner       | Type                   | Reset or clamp rule                                                                                                                                                                                                                 |
| -------------- | ----------- | ---------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| props          | Binding     | as listed              | owned by the program; a comment whose quote is not in the source is not drawn                                                                                                                                                       |
| draft          | NodeState   | `String`               | kept after the editing; a `text` that is one of the drafts sent and not answered, or is the same as before, changes nothing, and any other replaces it                                                                              |
| editing, caret | NodeState   | `Bool`, UTF-16 offset  | ends when `edit` turns off or the focus goes; the caret stays with its letters in a new source, and in sight unless the wheel scrolled away                                                                                         |
| position       | NodeState   | a word's UTF-16 offset | starts at the first word in view, once the document has the focus, words, and `edit` or `comment` on; at full height that is the first the view around it shows (owner to weigh); a new source keeps the offset, clamped to its end |
| selection      | NodeState   | UTF-16 range           | emptied by a new source, by Escape, and by a key that moves without Shift                                                                                                                                                           |
| open note      | NodeState   | comment or range, text | a new note moves with its words in a new source, or to the first place that has them; closed without saving when its comment or its words are gone, or `comment` turns off                                                          |
| row offset     | NodeState   | `Int`                  | clamped to the content; a new layout keeps a position in sight that was in sight before it                                                                                                                                          |
| last jump      | NodeState   | `n`                    | the same `n` does not scroll again; a heading that is not there scrolls nothing until it is there; none scrolls while editing                                                                                                       |
| readable width | Environment | cells                  | 72 unless the program sets it                                                                                                                                                                                                       |

## Key table

A document with `edit` or `comment` on is one focus stop, and its focus shows as the position, the selection, the caret or the open note. One without both takes the focus only while [rows are out of sight](#reading-with-the-keys) in its height, and has the keys of a [Scroll](scroll.md#key-table).

| Key                                      | Precondition                                    | Effect                                                                                                                         | Consumed |
| ---------------------------------------- | ----------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------ | -------- |
| Left, Right                              | a word that way, not writing                    | moves the position to the word before or after                                                                                 | yes      |
| Up, Down                                 | a row that way, not writing                     | moves the position a row, to the word nearest above or below                                                                   | yes      |
| PgUp, PgDn                               | a row that way, not writing                     | moves the position the rows in view less one, and the view with it; at full height these are the rows the view around it shows | yes      |
| Home, End                                | not there yet, not writing                      | goes to the first word, or the last                                                                                            | yes      |
| any of these                             | nothing that way, not writing                   | none; goes to the views around it                                                                                              | no       |
| Shift with any of these                  | `comment` on, not writing                       | selects from the position to where the key would take it, or moves the end of the selection there                              | yes      |
| any of these without Shift               | words selected                                  | the selection goes and the position moves on from its end                                                                      | yes      |
| Enter                                    | words selected                                  | opens a new note for them                                                                                                      | yes      |
| Enter                                    | the position on a comment's words, `comment` on | opens that comment's note                                                                                                      | yes      |
| Enter                                    | the position on other words, `edit` on          | starts editing at the start of the word                                                                                        | yes      |
| Enter                                    | no words in the source, `edit` on               | starts editing at its start                                                                                                    | yes      |
| Enter                                    | the position on other words, only `comment` on  | opens a new note for the word                                                                                                  | yes      |
| Enter                                    | a note open                                     | sends `comment`, or `uncomment` when the reader emptied an existing note; a note that was empty and still is only closes       | yes      |
| Ctrl-J, Shift-Enter                      | a note open                                     | a line break                                                                                                                   | yes      |
| Enter                                    | editing                                         | a line break                                                                                                                   | yes      |
| Escape                                   | a note open                                     | closes it without saving                                                                                                       | yes      |
| Escape                                   | editing                                         | ends editing; every `change` was sent before                                                                                   | yes      |
| Tab, Shift-Tab                           | editing                                         | the graph moves the focus, which ends editing                                                                                  | yes      |
| Up, Down                                 | editing, no row that way                        | none; goes to the views around it                                                                                              | no       |
| Escape                                   | words selected                                  | the selection goes; the position is at its end                                                                                 | yes      |
| Escape                                   | none of these                                   | none                                                                                                                           | no       |
| characters and the other keys of a field | a note open, or editing                         | as in an [Editor](editor.md#key-table)                                                                                         | yes      |

## Mouse table

| Event                      | Region                           | Precondition                            | Effect                                                                                                                         | Consumed |
| -------------------------- | -------------------------------- | --------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------ | -------- |
| drag                       | Body                             | no unsaved note                         | selects words, or source while editing; the row under the pointer comes into sight, and no other                               | yes      |
| double-click               | Body                             | `edit` on, no unsaved note, not editing | starts editing at the pressed place, on commented words too, or at the nearest word when nothing of the source is there        | yes      |
| double-click, triple-click | Body                             | editing                                 | selects the word, or the line                                                                                                  | yes      |
| click                      | Body                             | editing                                 | moves the caret                                                                                                                | yes      |
| click                      | Comment button                   | no unsaved note                         | opens a new note                                                                                                               | yes      |
| click                      | Comment                          | `comment` on, no unsaved note           | opens its note                                                                                                                 | yes      |
| click                      | Save, Delete                     | always                                  | sends `comment` or `uncomment`                                                                                                 | yes      |
| click                      | Body                             | `edit` or `comment` on, not writing     | takes the focus and puts the position on the pressed word                                                                      | yes      |
| click                      | outside the document, or on Body | a note open                             | closes the note if it was not changed, and saves nothing; what was pressed gets the press too                                  | no       |
| click                      | another comment, or Body         | an unsaved note                         | none; the note stays and has the focus                                                                                         | yes      |
| click                      | outside the document             | editing                                 | ends editing; what was pressed gets the press too                                                                              | no       |
| wheel-up, wheel-down       | all                              | a row further that way                  | scrolls one row, as a [Scroll](scroll.md#mouse-table) does; the caret stays where it is, and the next key brings it into sight | yes      |
| wheel-up, wheel-down       | all                              | no row further that way                 | none; goes to the view around it                                                                                               | no       |

## Sizing

| Width offered | Prose                 | Code and tables         | Margin                                  |
| ------------- | --------------------- | ----------------------- | --------------------------------------- |
| 100 or more   | 72                    | up to the width less 28 | 26, two blanks after the widest of them |
| 64 to 99      | the width less 28     | the same                | 26 after two blanks                     |
| under 64      | up to the whole width | the whole width         | none, comments fold                     |

Without comments and with `comment` off, the body has the whole width, up to 72 for prose alone. The height is all its rows, or the height given, and then it scrolls.

## Colour

| Part                               | Role                                           |
| ---------------------------------- | ---------------------------------------------- |
| body                               | as [Md](md.md#colour)                          |
| commented words                    | their own role, underlined                     |
| number, rail                       | `accent`                                       |
| note                               | `secondary`; while open `primary` on `surface` |
| reading position                   | `contrast` on `focus`, bold                    |
| selection                          | `selection.fill`                               |
| Comment, Save                      | a `primary` [button](button.md#shape)          |
| Delete                             | a `danger` button                              |
| source and its marks while editing | `primary`, `secondary`                         |

## Degradation

- ASCII and `NO_COLOR`: drawn above. Selected words are in reverse video, and the buttons follow [theirs](button.md#degradation).
- A terminal that does not draw documents shows the source as plain text.

## Open questions

- **How commented words are tied to their note** (owner to weigh). Drawn on the sentence the teacher asks about.

A: the underline alone, as this page drew it before. Nothing is added to Noor's text, but a link is underlined too, and with two comments in one paragraph nothing says which is which.

```wireframe 80x4 id=question-underline-80
It reads the list of harbours and paints each one at
night: sky, lamp, then water. My program works for    │ Did you try Skerry
every harbour in the file. The tide sets how high     │ Point? It stops there.
the water is.
```

```text
── chars ──
It reads the list of harbours and paints each one at
night: sky, lamp, then water. My program works for    │ Did you try Skerry
every harbour in the file. The tide sets how high     │ Point? It stops there.
the water is.
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAABBBBBBBBBBBBBBBBBBBB....CADDDDDDDDDDDDDDDDDD
BBBBBBBBBBBBBBBBBBBBBBBBBBAAAAAAAAAAAAAAAAAAAAAAA.....CADDDDDDDDDDDDDDDDDDDDDD
AAAAAAAAAAAAA
── legend ──
.  default
A  fg=primary
B  fg=primary underline
C  fg=accent
D  fg=secondary
```

B, recommended and drawn on this page: underline and `[1]`, with the same number at the note. It is clear in every charset, without colour and when notes fold at 40 columns, and it adds three cells to the text.

```wireframe 80x4 id=question-number-80
It reads the list of harbours and paints each one at
night: sky, lamp, then water. My program works for    │ [1] Did you try Skerry
every harbour in the file.[1] The tide sets how high  │     Point? It stops
the water is.                                         │     there.
```

```text
── chars ──
It reads the list of harbours and paints each one at
night: sky, lamp, then water. My program works for    │ [1] Did you try Skerry
every harbour in the file.[1] The tide sets how high  │     Point? It stops
the water is.                                         │     there.
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAABBBBBBBBBBBBBBBBBBBB....CACCCADDDDDDDDDDDDDDDDDD
BBBBBBBBBBBBBBBBBBBBBBBBBBCCCAAAAAAAAAAAAAAAAAAAAAAA..CAAAAADDDDDDDDDDDDDDD
AAAAAAAAAAAAA.........................................CAAAAADDDDDD
── legend ──
.  default
A  fg=primary
B  fg=primary underline
C  fg=accent
D  fg=secondary
```

C: half blocks round the words and a circled number, as in the demo's picture. It is the prettiest of the three and cannot be taken for a link. It adds four cells, the half blocks look like the ends of a button, `①` is two cells wide in some terminals, and the ASCII set needs another look for both.

```wireframe 80x4 id=question-blocks-80
It reads the list of harbours and paints each one at
night: sky, lamp, then water. ▐My program works for   │ ① Did you try Skerry
every harbour in the file.▌ ① The tide sets how high  │   Point? It stops there.
the water is.
```

```text
── chars ──
It reads the list of harbours and paints each one at
night: sky, lamp, then water. ▐My program works for   │ ① Did you try Skerry
every harbour in the file.▌ ① The tide sets how high  │   Point? It stops there.
the water is.
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAABAAAAAAAAAAAAAAAAAAAA...BABACCCCCCCCCCCCCCCCCC
AAAAAAAAAAAAAAAAAAAAAAAAAABABAAAAAAAAAAAAAAAAAAAAAAA..BAAACCCCCCCCCCCCCCCCCCCCCC
AAAAAAAAAAAAA
── legend ──
.  default
A  fg=primary
B  fg=accent
C  fg=secondary
```

- **What the margin takes, and when** (owner to weigh). It is 26 cells and two blanks: room for four or five words a row beside 72 cells of prose at 100 columns. Under 64 columns the body would have less than 36, so there the comments fold into it. These numbers are Tessera's; nothing recorded gives any. Drawn is a report at 80 columns that has no comment yet.

A, recommended and drawn on this page: the margin is kept free from the start while `comment` is on. The first comment moves nothing, at the cost of an empty strip until then.

```wireframe 80x4 id=question-margin-kept-80
It reads the list of harbours and paints each one at
night: sky, lamp, then water. My program works for
every harbour in the file. The tide sets how high
the water is.
```

B: the margin comes with the first comment. The text has the whole width before that, but it wraps anew just as the reader writes about it, and the words move away from under the pointer.

```wireframe 80x3 id=question-margin-later-80
It reads the list of harbours and paints each one at night: sky, lamp,
then water. My program works for every harbour in the file. The tide
sets how high the water is.
```
