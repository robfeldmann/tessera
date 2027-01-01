---
kind: view
status: implemented
wire: doc
swift: DocumentView
page: Text
group: documents
milestone: 5
cells: drawn
described: true
props:
- comment
- comments
- edit
- jump
- text
---

# DocumentView

A document that somebody reads, comments on in the margin, and may edit where it stands. Its text is Markdown, or [plain text](#plain-text). A comment belongs to the words it is about, so it stands beside them and its number is at both.

The body is drawn as [MarkdownView](md.md) draws it. The program owns the source and the comments; the document owns what the reader is doing, such as the selection, the note being written and the scroll position, and sends an event for each change it asks for.

The reference has no page for this kind. Its props and events are those of `DocumentView` in swift-tern-sdk 0.6.0; the drawing is Tessera's own.

## API direction

```swift
DocumentView(report)
  .comments(notes)
  .onComment { target, note in Action.commented(target, note) }
```

| Prop       | Value                 | Meaning                                                                                                                                                                                                                                                                                                                                             |
| ---------- | --------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `text`     | `String?`             | The source.                                                                                                                                                                                                                                                                                                                                         |
| `format`   | `DocumentFormat`      | `markdown`, the default, or `plainText`: how `text` is read, see [plain text](#plain-text). Described only when it is not Markdown.                                                                                                                                                                                                                 |
| `edit`     | `Bool`                | The reader may change the source.                                                                                                                                                                                                                                                                                                                   |
| `comment`  | `Bool`                | The reader may add a comment, change one and delete one.                                                                                                                                                                                                                                                                                            |
| `comments` | `[DocumentComment]`   | Each has an `id`, the `quote` it is about, the `note`, and `at`, where the quote starts in the source in UTF-16 units. Without `at`, the first place in the source with these words, and with it the place nearest to it; with none, it is [a comment without its words](#a-comment-without-its-words). The person's own edits [move it](#editing). |
| `jump`     | `DocumentHeadingJump` | Scrolls to a heading, counted from 0. A new `n` scrolls again.                                                                                                                                                                                                                                                                                      |

A `quote` matches the source exactly, byte for byte.

| Event       | Carries                                                             | When                                                                                                           |
| ----------- | ------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------- |
| `change`    | the whole new source                                                | a key, a paste or a cut changed the source, once for each (owner to weigh); nothing more when the editing ends |
| `comment`   | the quote, its place and the note, or a comment's `id` and new note | a note is saved                                                                                                |
| `uncomment` | the comment's `id`                                                  | a comment is deleted                                                                                           |
| `editing`   | on or off                                                           | editing starts or ends                                                                                         |

A saved note is only asked for: it shows once the program sends it back. An edited source shows at once, and stays until the program gives [another text](#editing).

The program can also hold the notes that are written and not saved, with `commentDrafts`, a binding that is not in the reference and is [offered below](#open-questions). Each has the `target` it is on, its `text`, and `isOpen`. With it a program says that there are some before the reader leaves, brings the reader back to one, and keeps them while the document is not on the screen.

- The document sets the binding with every edit of a note. Escape closes a note and leaves its text there. A note goes from the list when it is saved or deleted, and one that was emptied is not in it.
- A program that sets another list opens the note that says it is open, with that text and the caret at its end, and closes the others. A note whose comment, or for a new note whose words, are not in the document stays in the list, and is placed once they are there; it opens then when it says it is open and no other note is.
- A list the document told of changes nothing when it comes back, late or not, and neither does one that never changes: what is being written stays, and so does the caret.

A text that its reader goes on with, such as a drafted letter, can have `startsAtEnd`, a modifier that is not in the reference either and is [offered below](#open-questions). The reader who comes to it with the keyboard is then at its last word, and Enter there puts the caret after everything that is written.

## Anatomy

- **Body.** As [MarkdownView](md.md#anatomy): prose wraps at the [readable width](../primitives/readable-width.md) or at what the margin leaves, and code and tables may be wider than prose (owner decision, 2026-10-18).
- **Margin.** 26 cells after a gap of two. It starts after the 72 cells of prose, or after the widest block when a table or code is wider, and never leaves the body more than the width less 28. It is there while `comment` is on or there are comments, so the first comment does not move the text. Its size is [open](#open-questions).
- **Commented words.** Underlined in the colours they have, then the comment's number in `accent`: a circled one, which is at the comment too (owner decision, 2026-12-25). Comments are numbered in the order of their words, and one [without its words](#a-comment-without-its-words) by its place. Where two overlap, the words they share are underlined once and each number stands at the end of its own words, `①②` when they end together. In code and in a table the words are underlined where they are and the number stands at the end of the row, so no column moves. Such a block keeps room beside it for the numbers of the row with the most. The address of a link that has no words of its own cannot be commented on.
- **Comment.** A [rail](../primitives/leading-rail.md) in `accent`, the number, and the note in `secondary`. It starts on the row where its words start, or one blank row under the comment before it if that one is still going.
- **Number.** `①` to `⑳`, one cell each, then `[21]`: from `㉑` on the circled numbers are two cells wide. In ASCII every number is in brackets, `[1]`. Tessera counts `①` as one cell, as it does every character of ambiguous width; some terminals draw these two cells wide, and there the rest of the row stands a cell further right.
- **Reading position.** One word, a chip in the default foreground, while a document that can be commented on or edited has the focus. The keys act there.
- **Comment button.** While words are selected and `comment` is on, a small primary [button](button.md) in the margin, on the first row from the start of the selection where no comment stands, so it moves none (owner to weigh).
- **Scrolling.** In a height that is too small the document scrolls, margin and body together, with the scroll mark of a [scroll view](scroll.md). At its full height inside a scroll view it does not: that view moves, and the reading position is what that view keeps in sight. A picture or a rule holds no reading position, and a jump to a heading leaves the position where it was.

## States

### a marked report

Noor's report with two comments. At 100 columns the body has its full 72 cells.

```wireframe 100x14 id=report-100
# Harbour Lights

Gull Quay at high tide, drawn by my program.

## What it does

It reads the list of harbours and paints each one at night: sky, lamp,
then water. My program works for every harbour in the file.① The tide     │ ① Did you try Skerry
sets how high the water is.                                               │   Point? It stops there.

## What was hard

Making the light fade. I draw it in five steps②, and each step is a bit   │ ② Show me one step on
darker. The code is in draw.py.                                           │   its own.
```

```text
── chars ──
# Harbour Lights

Gull Quay at high tide, drawn by my program.

## What it does

It reads the list of harbours and paints each one at night: sky, lamp,
then water. My program works for every harbour in the file.① The tide     │ ① Did you try Skerry
sets how high the water is.                                               │   Point? It stops there.

## What was hard

Making the light fade. I draw it in five steps②, and each step is a bit   │ ② Show me one step on
darker. The code is in draw.py.                                           │   its own.
── style ──
AABBBBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC

AAABBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
CCCCCCCCCCCCDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDECCCCCCCCC.....E.E.AAAAAAAAAAAAAAAAAA
CCCCCCCCCCCCCCCCCCCCCCCCCCC...............................................E...AAAAAAAAAAAAAAAAAAAAAA

AAABBBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCFFFFFFFFFFECCCCCCCCCCCCCCCCCCCGGGGG...E.E.AAAAAAAAAAAAAAAAAAA
GGGGGGCCCCCCCCCCCCCCCCCHHHHHHHC...........................................E...AAAAAAAA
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
2. r7 c59         Number -- `accent`, straight after the words
3. r7-r8 c74-c99  Comment -- rail, number and note, from the row its words are on
4. r0-r13 c0-c71  Body -- as MarkdownView draws it
```

```wireframe 80x15 id=report-80
# Harbour Lights

Gull Quay at high tide, drawn by my program.

## What it does

It reads the list of harbours and paints each one at
night: sky, lamp, then water. My program works for    │ ① Did you try Skerry
every harbour in the file.① The tide sets how high    │   Point? It stops there.
the water is.

## What was hard

Making the light fade. I draw it in five steps②, and  │ ② Show me one step on
each step is a bit darker. The code is in draw.py.    │   its own.
```

```text
── chars ──
# Harbour Lights

Gull Quay at high tide, drawn by my program.

## What it does

It reads the list of harbours and paints each one at
night: sky, lamp, then water. My program works for    │ ① Did you try Skerry
every harbour in the file.① The tide sets how high    │   Point? It stops there.
the water is.

## What was hard

Making the light fade. I draw it in five steps②, and  │ ② Show me one step on
each step is a bit darker. The code is in draw.py.    │   its own.
── style ──
AABBBBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC

AAABBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCDDDDDDDDDDDDDDDDDDDD....E.E.AAAAAAAAAAAAAAAAAA
DDDDDDDDDDDDDDDDDDDDDDDDDDECCCCCCCCCCCCCCCCCCCCCCC....E...AAAAAAAAAAAAAAAAAAAAAA
CCCCCCCCCCCCC

AAABBBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCFFFFFFFFFFECCCCC..E.E.AAAAAAAAAAAAAAAAAAA
CCCCCCCCCCCCCGGGGGGGGGGGGCCCCCCCCCCCCCCCCCHHHHHHHC....E...AAAAAAAA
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
Callouts (80x15, 0-based):
1. r0-r14 c0-c51    Body -- 52 cells beside the margin
2. r7-r8 c54-c79    First comment -- starts where its words start, wraps after its number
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
harbour in the file.① The tide sets how
high the water is.
│ ① Did you try Skerry Point? It stops
│   there.

## What was hard

Making the light fade. I draw it in five
steps②, and each step is a bit darker.
The code is in draw.py.
│ ② Show me one step on its own.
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
harbour in the file.① The tide sets how
high the water is.
│ ① Did you try Skerry Point? It stops
│   there.

## What was hard

Making the light fade. I draw it in five
steps②, and each step is a bit darker.
The code is in draw.py.
│ ② Show me one step on its own.
── style ──
AABBBBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
CCCCCCCC

AAABBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
CCCCCCCDDDDDDDDDDDDDDDDDDDDDDDDDD
DDDDDDDDDDDDDDDDDDDDECCCCCCCCCCCCCCCCCC
CCCCCCCCCCCCCCCCCC
E.E.AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
E...AAAAAA

AAABBBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCFFFF
FFFFFECCCCCCCCCCCCCCCCCCCGGGGGGGGGGGGC
CCCCCCCCCCCCCCCHHHHHHHC
E.E.AAAAAAAAAAAAAAAAAAAAAAAAAAAA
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
harbour in the file.① The tide sets how
high the water is.
│ ① Did you try Skerry Point? It stops
│   there.

## What was hard

Making the light fade. I draw it in five
steps②, and each step is a bit darker.
The code is in draw.py.
│ ② Show me one step on its own.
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
harbour in the file.① The tide sets how
high the water is.
│ ① Did you try Skerry Point? It stops
│   there.

## What was hard

Making the light fade. I draw it in five
steps②, and each step is a bit darker.
The code is in draw.py.
│ ② Show me one step on its own.
── style ──
AABBBBBBBBBBBBBB




AAABBBBBBBBBBBB



.......CCCCCCCCCCCCCCCCCCCCCCCCCC
CCCCCCCCCCCCCCCCCCCCB

B.B.AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
B...AAAAAA

AAABBBBBBBBBBBBB

....................................DDDD
DDDDDB...................EEEEEEEEEEEE

B.B.AAAAAAAAAAAAAAAAAAAAAAAAAAAA
── legend ──
.  default
A  dim
B  bold
C  underline
D  bold underline
E  italic
```

### a comment without its words

When the words of a comment are not in the text, because the person or the program changed them or they never were in it, the comment stays beside its paragraph until somebody deletes it (owner decision, 2026-12-27; refused: letting it vanish, and leaving it to each program to show). A row over its note says `Words gone` after its number, in `warning`: the program's `Wording` has it as `doc.wordsGone`. Nothing in the body is underlined for it and no number stands there. Once the words are back it is a comment like any other. Here `My program works for every harbour in the file.` was corrected.

```wireframe 80x8 id=gone-80
## What it does

It reads the list of harbours and paints each one at
night: sky, lamp, then water. My program works for    │ ① Words gone
most harbours. The tide sets how high the water is②.  │   Did you try Skerry
                                                      │   Point? It stops there.

                                                      │ ② In metres?
```

```text
── chars ──
## What it does

It reads the list of harbours and paints each one at
night: sky, lamp, then water. My program works for    │ ① Words gone
most harbours. The tide sets how high the water is②.  │   Did you try Skerry
                                                      │   Point? It stops there.

                                                      │ ② In metres?
── style ──
AAABBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC....D.D.EEEEEEEEEE
CCCCCCCCCCCCCCCCCCCCCCCCCCCCCFFFFFFFFFFFFFFFFFFFFFDC..D...AAAAAAAAAAAAAAAAAA
......................................................D...AAAAAAAAAAAAAAAAAAAAAA

......................................................D.D.AAAAAAAAAA
── legend ──
.  default
A  fg=secondary
B  fg=accent bold
C  fg=primary
D  fg=accent
E  fg=warning -- what says the words are gone
F  fg=primary underline
```

```text
Callouts (80x8, 0-based):
1. r3-r5 c54-c79  Comment without its words -- beside the row their place is on
2. r3 c58-c67     What says so -- a press on it opens the note, as one on the note does
3. r4 c50         Number -- the second, for the first comment is without one in the body
```

```wireframe 40x11 id=gone-40
## What it does

It reads the list of harbours and paints
each one at night: sky, lamp, then
water. My program works for most
harbours. The tide sets how high the
water is②.
│ ① Words gone
│   Did you try Skerry Point? It stops
│   there.
│ ② In metres?
```

```text
Callouts (40x11, 0-based):
1. r7-r9  Comment without its words -- under the paragraph
2. r10    Comment with its words
```

```wireframe 40x11 id=gone-ascii-40
## What it does

It reads the list of harbours and paints
each one at night: sky, lamp, then
water. My program works for most
harbours. The tide sets how high the
water is[2].
| [1] Words gone
|     Did you try Skerry Point? It stops
|     there.
| [2] In metres?
```

```text
Callouts (40x11, 0-based):
1. r7-r9  Comment without its words -- its number in brackets
```

- **Its place.** Where the words were, which moves with the edits around it, or the `at` of words that never were there, no further than the end of the text; without an `at`, the start (owner to weigh). The word that stands there now stands in for them, or else the nearest one, on the same line of the source before another, so a comment on a paragraph that was deleted goes to the paragraph nearest to it. In a text without any words the comments stand alone. They go back to their words when the reader writes those again at their place, or when the program sets a text after one that was empty or only blanks.
- **Its number** is by its place, among the others, so the numbers in the body leave one out (owner to weigh).
- **Its keys.** Enter on the word that stands in for its words opens its note, where Ctrl-D and an emptied note delete it. When the word has a comment of its own or several stand there, Enter opens that one first; Enter after Escape opens the next, and after the last it does what it does on other words, or opens the first again when the last was closed with unsaved text. So the word can still be edited (owner to weigh).
- **Its note** stays open while its words go, and one that Escape closed with unsaved text is kept.
- **Described** as a comment labelled `Words gone:` and its note, with `isLost`.

### reading with the keys

With `comment` or `edit` on, a document that takes the focus shows where the reader is: on the first word in view, and later where they left it. The arrows move the position by a word and by a row, and the document scrolls to keep it in sight. Here it stands on the first word of the sentence after the commented one.

```wireframe 80x6 id=reading-80
## What it does

It reads the list of harbours and paints each one at
night: sky, lamp, then water. My program works for    │ ① Did you try Skerry
every harbour in the file.① The tide sets how high    │   Point? It stops there.
the water is.
```

```text
── chars ──
## What it does

It reads the list of harbours and paints each one at
night: sky, lamp, then water. My program works for    │ ① Did you try Skerry
every harbour in the file.① The tide sets how high    │   Point? It stops there.
the water is.
── style ──
AAABBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCDDDDDDDDDDDDDDDDDDDD....E.E.AAAAAAAAAAAAAAAAAA
DDDDDDDDDDDDDDDDDDDDDDDDDDECFFFCCCCCCCCCCCCCCCCCCC....E...AAAAAAAAAAAAAAAAAAAAAA
CCCCCCCCCCCCC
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
1. r4 c28-c30  Reading position -- one word; Shift with an arrow selects from here
2. r3 c56      Number -- Enter on any of the words before it opens note 1
```

```wireframe 40x9 id=reading-40
## What it does

It reads the list of harbours and paints
each one at night: sky, lamp, then
water. My program works for every
harbour in the file.① The tide sets how
high the water is.
│ ① Did you try Skerry Point? It stops
│   there.
```

Without colour the position is in reverse video, and so are selected words. The two are never on screen together: a selection takes the place of the position.

```wireframe 40x9 id=reading-mono-40
## What it does

It reads the list of harbours and paints
each one at night: sky, lamp, then
water. My program works for every
harbour in the file.① The tide sets how
high the water is.
│ ① Did you try Skerry Point? It stops
│   there.
```

```text
── chars ──
## What it does

It reads the list of harbours and paints
each one at night: sky, lamp, then
water. My program works for every
harbour in the file.① The tide sets how
high the water is.
│ ① Did you try Skerry Point? It stops
│   there.
── style ──
AAABBBBBBBBBBBB



.......CCCCCCCCCCCCCCCCCCCCCCCCCC
CCCCCCCCCCCCCCCCCCCCB.DDD

B.B.AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
B...AAAAAA
── legend ──
.  default
A  dim
B  bold
C  underline
D  bold reverse
```

A document only to be read has nothing to do at a word, so it has no position. It takes the focus when its height holds fewer rows than it has, scrolls by the keys of a [ScrollView](scroll.md#key-table), and shows the focus on its track, as [Code](code.md#a-view-of-its-own) does. Each table or block of code that is too wide takes the focus after it, as [in a MarkdownView](md.md#key-table), also when every row is in view, and shows it on its bar (owner to weigh). Here 6 of 18 rows are in view.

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

A drag, or Shift with a key that moves the position, selects words, from any word to any other. Enter always writes a new note for them, whatever comments they touch. The button stands in the margin, over no text, once the pointer is let go or the last key is 300 ms ago. Without `comment` a document that is only read selects nothing; while its source is edited a drag selects as in an editor.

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
CCCCCCCCCCCCCEEEEEEEEEEEECCCCCCCCCCCCCCCCCFFFFFFFC....GHHHHHHHIIIG
── legend ──
.  default
A  fg=secondary
B  fg=accent bold
C  fg=primary
D  fg=primary bold
E  fg=primary bg=selection.fill italic -- selected words
F  fg=warning bg=surface
G  fg=accent
H  fg=contrast bg=accent bold
I  fg=contrast bg=accent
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

A press on a comment, or Enter with the position on its words, opens the note for writing; where the words of several overlap, Enter opens the one whose words start last. A new note opens the same way, empty and without `Delete`. `Delete` shows Ctrl-D, which presses it while the person writes and is listed as `delete`: a button takes no focus, and Tab moves on to the next view (owner to weigh). In a new note, and with no note open, Ctrl-D passes on. Once the reader empties a comment's note, one `danger` button stands where Save did, saying `Delete`: Enter and a click on it delete the comment, and the last row says `delete` too. Writing anything brings Save back. A new note with nothing written has its Save disabled, and Enter closes it without sending anything, so the last row lists no key to save until the first letter. Where Enter opens a new note that was closed unsaved, the last row says `comment`, also where the words can be edited. Enter saves, so a line break is Ctrl-J, or Shift-Enter where the terminal tells it from Enter, as in an [Editor](editor.md#key-table). A press elsewhere closes a note that was not changed. It saves nothing: a note with unsaved text stays open as it is until it is saved or closed with Escape. Escape saves nothing either, and keeps the text: the note has it again when it is opened again, a new note from any of its words. On a word that is in a comment too, Enter opens the comment; the new note then opens from its other words, or when the same words are selected again. The key legend says so: Escape is `keep` while something is written and `cancel` otherwise, and Enter is `save`, as the button is. The focus goes where the press or Tab sends it, and when the document has it again the keys are the note's. While it stands, a press on another comment or on the text only gives the note the focus back, so there is never a second note. Below 64 columns the open note is under its block.

```wireframe 80x7 id=note-80
## What it does

It reads the list of harbours and paints each one at
night: sky, lamp, then water. My program works for    │ ① Did you try Skerry
every harbour in the file.① The tide sets how high    │   Point? It stops
the water is.                                         │   there.
                                                      │ ▐Save  ⏎▌ ▐Delete  ⌃ d▌
```

```text
── chars ──
## What it does

It reads the list of harbours and paints each one at
night: sky, lamp, then water. My program works for    │ ① Did you try Skerry
every harbour in the file.① The tide sets how high    │   Point? It stops
the water is.                                         │   there.
                                                      │ ▐Save  ⏎▌ ▐Delete  ⌃ d▌
── style ──
AAABBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCDDDDDDDDDDDDDDDDDDDD....E.E.FFFFFFFFFFFFFFFFFFGGGG
DDDDDDDDDDDDDDDDDDDDDDDDDDECCCCCCCCCCCCCCCCCCCCCCC....E...FFFFFFFFFFFFFFFGGGGGGG
CCCCCCCCCCCCC.........................................E...FFFFFFGGGGGGGGGGGGGGGG
......................................................E.EHHHHIIIE.JKKKKKKKKKKKJ
── legend ──
.  default
A  fg=secondary
B  fg=accent bold
C  fg=primary
D  fg=primary underline
E  fg=accent
F  fg=primary bg=surface -- the note, a field on its well
G  bg=surface
H  fg=contrast bg=accent bold
I  fg=contrast bg=accent
J  fg=faint(destructive)
K  fg=destructive bg=faint(destructive)
```

```text
Callouts (80x7, 0-based):
1. r3-r5 c58-c79  Note field -- grows as it is written; the terminal's cursor is at r5 c64
2. r6 c56-c64     Save -- a primary button
3. r6 c66-c78     Delete -- a danger button that shows Ctrl-D, its key while the note is open; with everything in the note deleted it is the one button, showing Enter
```

The three buttons say `doc.comment`, `doc.save` and `doc.delete` of the program's [`Wording`](../guide.md#words-of-the-library). Two that do not fit side by side stand on two rows, and a title longer than the note ends in `…`.

```wireframe 40x10 id=note-40
## What it does

It reads the list of harbours and paints
each one at night: sky, lamp, then
water. My program works for every
harbour in the file.① The tide sets how
high the water is.
│ ① Did you try Skerry Point? It stops
│   there.
│ ▐Save  ⏎▌ ▐Delete  ⌃ d▌
```

### editing

With `edit` on, a double-click puts the caret where it was pressed, and Enter puts it at the reading position. The document shows its source, with the Markdown marks in `secondary`, and no margin, because the places of the comments change with every key. A note that Escape closed with unsaved text goes along with its words as they move, and one for a new comment goes only when they are not there once the editing has ended. Escape, a press outside the document, the focus going elsewhere and `edit` turning off all end it, and each sends `editing`. A document that the program takes away while somebody edits it sends nothing.

In the source the keys, the presses and the edits to take back are those of an [Editor](editor.md#key-table): Tab goes to the next view, and Up on the first row and Down on the last go to the view around the document. The edits to take back are dropped when the editing ends, and when the program replaces the draft (owner to weigh).

The draft is the document's until the program says otherwise (owner to weigh). This is for a program that answers an edit later, with a `text` of its own; a `DocumentView` with a binding reads the binding back at once, so the binding must hold the new text as soon as it is set:

- A program that answers late, with a draft the person has typed on from, changes nothing: the answer to an older edit never replaces what a person is typing. The last 1,000 drafts it has not answered are known; an answer to an older one counts as its own text.
- Any other text replaces the draft. The caret stays with the letters around it, and the editing goes on. The text the program already gave is no answer, so it cannot refuse an edit by keeping that text.
- After the editing the document is drawn from the draft, and stays so when the program never answers. Once the program's text is the one drawn, every later text is its own.
- A comment moves with its words as the person edits, whatever is written, pasted or deleted beside them. The same words written before or after them do not take it. Undo and redo put every comment where it was in the text they bring back. When the person makes an earlier text again by hand, the comments whose words were whole, and which that edit did not touch, only move; the others go where they were in that text.
- A comment has no words while some of them are deleted, something is written among them, or an accent joins an end of them, since a place never ends inside a character. It has them again once they stand whole where they were; of two places that have them, the nearer one. When the editing ends without that, it stays where its words were, [without them](#a-comment-without-its-words), also when the same words stand elsewhere. Only a comment that never had its words goes to the place with the quote nearest to its `at`, or to the first without one. The program is not told when a comment loses its words: `uncomment` is sent only when a person deletes one.
- A comment sent with the `quote` and the `at` it had stays with its words, so a program does not have to follow the edits (owner to weigh). A new comment, or another `at`, is a place in the text it is sent with, also when that is a draft the person has typed on from: the comment goes along through what was edited since. Where that text does not have the quote at `at` but the draft that shows does, it is a place in that one, for a program that keeps its own text (owner to weigh).
- In a text of the program's own a new comment, another `at`, or an `at` that has the quote only now, is where the program says, and so is every comment after a text that was empty or only blanks. A quote that was once in the text and is once in the new one is the same words, wherever they are. Any other comment goes along with its line, also when that moved, or with the one written in its stead. Where that cannot be told, because lines were added or taken out right beside a line that changed, the comment is [without its words](#a-comment-without-its-words).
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
BBBBBBBBBBABBBBBBBBBBBBBBBBBABBBBBBBAB
── legend ──
.  default
A  fg=secondary -- Markdown marks
B  fg=primary
```

```wireframe 40x5 id=editing-40
## What was hard

Making the light fade. I draw it in
**five steps**, and each step is *a bit
darker*. The code is in `draw.py`.
```

### plain text

With `format` `plainText` every line of the source is a line: blank lines and leading spaces are kept, a long line wraps between words, and nothing is a mark. Headings, links and `jump` have nothing to go by. The source while editing has no colour for marks. Words, selection, comments, notes and editing are as in Markdown. A tab moves to the next fourth cell, and another control character shows as `U+FFFD`. The source that is edited shows them the same way, and breaks its lines at a line feed only, so a lone carriage return there is a `U+FFFD` in its line.

```wireframe 80x11 id=plain-80
# not a title, but the number of my room: 4

* the tide table is in ink
* the lamp is **not** bold①                           │ ① Stars stay stars here.

    four spaces stand before this line, and they
stay

Two boats ride the tide at Gull Quay, and each of
them needs a rope long enough for the highest water
of the year.
```

### Minimum

There is no least width (owner decision, 2026-10-10), as in [MarkdownView](md.md#minimum): a word longer than the row breaks between characters.

```wireframe 16x3 id=minimum-16
The code is in
labs/noor/draw.p
y.
```

### empty

A document without a source has no rows. With `edit` on it has one blank row, so there is somewhere to start; what belongs there is said by a label above it.

## State model

| State          | Owner       | Type                   | Reset or clamp rule                                                                                                                                                                                                                                                                |
| -------------- | ----------- | ---------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| props          | Binding     | as listed              | owned by the program; a comment whose quote is not in the source stands at its place without its words                                                                                                                                                                             |
| draft          | NodeState   | `String`               | kept after the editing; a `text` that is one of the drafts sent and not answered, or is the same as before, changes nothing, and any other replaces it                                                                                                                             |
| editing, caret | NodeState   | `Bool`, UTF-16 offset  | ends when `edit` turns off or the focus goes; the caret stays with its letters in a new source, and in sight unless the wheel scrolled away                                                                                                                                        |
| position       | NodeState   | a word's UTF-16 offset | starts at the first word in view, once the document has the focus, words, and `edit` or `comment` on; at full height that is the first the view around it shows (owner to weigh); with `startsAtEnd` it starts at the last word; a new source keeps the offset, clamped to its end |
| selection      | NodeState   | UTF-16 range           | emptied by a new source, by Escape, and by a key that moves without Shift                                                                                                                                                                                                          |
| open note      | NodeState   | comment or range, text | a new note moves with its words in a new source, or to the first place that has them; kept for the program in `commentDrafts` when its comment is gone, or the words of a new note, until they are there; closed when `comment` turns off                                          |
| closed notes   | NodeState   | target and text, each  | the text Escape left in a note; one goes when its note is opened again or when `comment` turns off; one whose comment is gone, or the words of a new note, waits for them, and `commentDrafts` still lists it                                                                      |
| row offset     | NodeState   | `Int`                  | clamped to the content; a new layout keeps a position in sight that was in sight before it                                                                                                                                                                                         |
| last jump      | NodeState   | `n`                    | the same `n` does not scroll again; a heading that is not there scrolls nothing until it is there; none scrolls while editing                                                                                                                                                      |
| readable width | Environment | cells                  | 72 unless the program sets it                                                                                                                                                                                                                                                      |

## Key table

A document with `edit` or `comment` on is one focus stop, and its focus shows as the position, the selection, the caret or the open note. One without both takes the focus only while [rows are out of sight](#reading-with-the-keys) in its height, and has the keys of a [ScrollView](scroll.md#key-table). In it, each table or block of code that is too wide is a focus stop of its own, with the keys it has [in a MarkdownView](md.md#key-table); with a position, the position brings the part it is on into sight.

| Key                                      | Precondition                                                        | Effect                                                                                                                                                      | Consumed |
| ---------------------------------------- | ------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| Left, Right                              | a word that way, not writing                                        | moves the position to the word before or after                                                                                                              | yes      |
| Up, Down                                 | a row that way, not writing                                         | moves the position a row, to the word nearest above or below                                                                                                | yes      |
| PgUp, PgDn                               | a row that way, not writing                                         | moves the position the rows in view less one, and the view with it; at full height these are the rows the view around it shows                              | yes      |
| Home, End                                | not there yet, not writing                                          | goes to the first word, or the last                                                                                                                         | yes      |
| any of these                             | nothing that way, not writing                                       | none; goes to the views around it                                                                                                                           | no       |
| Shift with any of these                  | `comment` on, not writing                                           | selects from the position to where the key would take it, or moves the end of the selection there                                                           | yes      |
| any of these without Shift               | words selected                                                      | the selection goes and the position moves on from its end                                                                                                   | yes      |
| Enter                                    | words selected                                                      | opens a new note for them                                                                                                                                   | yes      |
| Enter                                    | the position on a comment's words, `comment` on                     | opens that comment's note                                                                                                                                   | yes      |
| Enter                                    | the position where a comment without its words stands, `comment` on | opens its note; after Escape, that of the next comment there, and after the last what it does on other words                                                | yes      |
| Enter                                    | the position on other words, a new note closed there unsaved        | opens that note with its text                                                                                                                               | yes      |
| Enter                                    | the position on other words, `edit` on                              | starts editing at the start of the word, or after everything written when it is the last word and `startsAtEnd` is on                                       | yes      |
| Enter                                    | no words in the source, `edit` on                                   | starts editing at its start                                                                                                                                 | yes      |
| Enter                                    | the position on other words, only `comment` on                      | opens a new note for the word                                                                                                                               | yes      |
| Enter                                    | a note open                                                         | sends `comment`, or `uncomment` when the reader emptied an existing note, as its one button, `Delete`, says; a note that was empty and still is only closes | yes      |
| Ctrl-J, Shift-Enter                      | a note open                                                         | a line break                                                                                                                                                | yes      |
| Ctrl-D                                   | a saved comment's note open                                         | presses `Delete`: sends `uncomment`                                                                                                                         | yes      |
| Enter                                    | editing                                                             | a line break                                                                                                                                                | yes      |
| Escape                                   | a note open                                                         | closes it without saving; written text is back when the note is opened again                                                                                | yes      |
| Escape                                   | editing                                                             | ends editing; every `change` was sent before                                                                                                                | yes      |
| Tab, Shift-Tab                           | editing                                                             | the graph moves the focus, which ends editing                                                                                                               | yes      |
| Up, Down                                 | editing, no row that way                                            | none; goes to the views around it                                                                                                                           | no       |
| Escape                                   | words selected                                                      | the selection goes; the position is at its end                                                                                                              | yes      |
| Escape                                   | none of these                                                       | none                                                                                                                                                        | no       |
| characters and the other keys of a field | a note open, or editing                                             | as in an [Editor](editor.md#key-table)                                                                                                                      | yes      |

## Mouse table

| Event                      | Region                           | Precondition                                              | Effect                                                                                                                                                                                                                                                                          | Consumed |
| -------------------------- | -------------------------------- | --------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| drag                       | Body                             | no unsaved note                                           | selects words, or source while editing; the row under the pointer comes into sight, and no other                                                                                                                                                                                | yes      |
| double-click               | Body                             | `edit` on, no unsaved note, not editing                   | starts editing at the place of the first press, or of the second when the text changed between them, on commented words too. Where nothing of the source is there, at the nearest word; in plain text a blank row is its line, and past the end of a row is where its text ends | yes      |
| double-click, triple-click | Body                             | editing                                                   | selects the word, or the line                                                                                                                                                                                                                                                   | yes      |
| click                      | Body                             | editing                                                   | moves the caret                                                                                                                                                                                                                                                                 | yes      |
| click                      | Comment button                   | no unsaved note                                           | opens a new note                                                                                                                                                                                                                                                                | yes      |
| click                      | Comment                          | `comment` on, no unsaved note                             | opens its note                                                                                                                                                                                                                                                                  | yes      |
| click                      | Save, Delete                     | the first press of the click was on it too                | sends `comment` or `uncomment`                                                                                                                                                                                                                                                  | yes      |
| double-click, triple-click | Save, Delete, Comment button     | the first press was on something else, and the rows moved | none; the click goes on, so its next press does nothing here either                                                                                                                                                                                                             | yes      |
| click                      | Body                             | `edit` or `comment` on, not writing                       | takes the focus and puts the position on the pressed word                                                                                                                                                                                                                       | yes      |
| click                      | outside the document, or on Body | a note open                                               | closes the note if it was not changed, and saves nothing; what was pressed gets the press too                                                                                                                                                                                   | no       |
| click                      | another comment, or Body         | an unsaved note                                           | none; the note stays and has the focus                                                                                                                                                                                                                                          | yes      |
| click                      | outside the document             | editing                                                   | ends editing; what was pressed gets the press too                                                                                                                                                                                                                               | no       |
| wheel-up, wheel-down       | all                              | a row further that way                                    | scrolls one row, as a [ScrollView](scroll.md#mouse-table) does; the caret stays where it is, and the next key brings it into sight                                                                                                                                              | yes      |
| wheel-up, wheel-down       | all                              | no row further that way                                   | none; goes to the view around it                                                                                                                                                                                                                                                | no       |
| click                      | a table or code that is too wide | neither `edit` nor `comment` on                           | takes the focus                                                                                                                                                                                                                                                                 | yes      |
| wheel-left, wheel-right    | a table or code that is too wide | a column further that way                                 | moves the block a column                                                                                                                                                                                                                                                        | yes      |
| wheel-left, wheel-right    | all                              | no column further that way                                | none; goes to the view around it                                                                                                                                                                                                                                                | no       |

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
| body                               | as [MarkdownView](md.md#colour)                |
| commented words                    | their own role, underlined                     |
| number, rail                       | `accent`                                       |
| what says that the words are gone  | `warning`                                      |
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

- **When the arrows move by word** (a later pass; the owner's direction, 2026-12-27). Moving by word feels natural, but a document may not need it all the time. The idea to work out: the arrows scroll by default, and a mode for comments, which the reader enters and leaves, moves the position by word, sentence or paragraph. Until then the position is there whenever `comment` or `edit` is on.
- **Which keys move through a document** (a later pass, for all views that scroll). Beside the arrows, some readers expect `hjkl` and Ctrl with `d`, `u`, `f` and `b`; most expect neither Vim's keys nor Emacs's. The program could pick the convention. Tessera does not become Vim: only moving is meant. [ScrollView](scroll.md#key-table) takes `j` and `k` today, and Ctrl-D deletes a comment while its note is open.
- **What a program knows of a note that is not saved** (owner to weigh). Only the saved note is reported by an event, so without more a program cannot say that leaving loses one.

A, recommended and written on this page: `commentDrafts`, a binding to all of them, open and closed. A program counts them, opens one, and gives them back to a document that was off the screen.

B: `onNote`, a report of the text of the open note. A program can say that something is unsaved, but it cannot open the note again or give its text back.

- **Where the editing of a drafted text starts** (owner to weigh). Without more, Tab comes to the first word in view and Enter starts at its start, so the first letter typed stands before the draft.

A, recommended and written on this page: `startsAtEnd`, which the program sets for a text that its reader goes on with. Enter stays exact at any other word.

B: an [Editor](editor.md) for such a text, whose caret starts at its end by itself. The draft then never shows as the document its reader gets.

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
