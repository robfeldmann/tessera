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

The kind is omp's and the reference has no page for it. Its props and events are those of `Doc` in swift-tern-sdk 0.6.0, and omp's plan review uses it (the recording `omp-19.4.1-screen-plan-review`). The drawing is Tessera's own.

## API direction

```swift
Doc(report)
  .comment()
  .comments(notes)
  .onComment { Action.commented($0) }
```

| Prop       | Value                | Meaning                                                                                                                                                                                                              |
| ---------- | -------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `text`     | `String?`            | The Markdown source.                                                                                                                                                                                                 |
| `edit`     | `Bool`               | The reader may change the source.                                                                                                                                                                                    |
| `comment`  | `Bool`               | The reader may add a comment, change one and delete one.                                                                                                                                                             |
| `comments` | `[DocMarginComment]` | Each has an `id`, the `quote` it is about, the `note`, and `at`, where the quote starts in the source in UTF-16 units. Without `at`, or when the quote is not at it, the first place in the source with these words. |
| `jump`     | `DocHeadingJump`     | Scrolls to a heading, counted from 0. A new `n` scrolls again.                                                                                                                                                       |

| Event       | Carries                                                             | When                                                      |
| ----------- | ------------------------------------------------------------------- | --------------------------------------------------------- |
| `change`    | the whole new source                                                | 300 ms after the last key while editing, and when it ends |
| `comment`   | the quote, its place and the note, or a comment's `id` and new note | a note is saved                                           |
| `uncomment` | the comment's `id`                                                  | a comment is deleted                                      |
| `editing`   | on or off                                                           | editing starts or ends                                    |

A saved note and an edited source are only asked for: they show for good once the program sends them back.

## Anatomy

- **Body.** As [Md](md.md#anatomy), wrapped at the [readable width](../primitives/readable-width.md) or at what the margin leaves.
- **Margin.** 26 cells after a gap of two, at the end of the body. It is there while `comment` is on or there are comments, so the first comment does not move the text.
- **Commented words.** Underlined in the colours they have, then the comment's number in brackets in `accent`. How they are marked is [open](#open-questions). Comments are numbered in the order of their words.
- **Comment.** A [rail](../primitives/leading-rail.md) in `accent`, the number, and the note in `secondary`. It starts on the row where its words start, or one blank row under the comment before it if that one is still going.
- **Comment button.** While words are selected and `comment` is on, a small primary [button](button.md) in the margin on the row where the selection starts.
- **Scrolling.** In a height that is too small the document scrolls, margin and body together, with the scroll mark of a [scroll view](scroll.md).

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

### words selected

A drag, or the keys below, selects words. The button stands in the margin, over no text, once the pointer is let go or the last key is 300 ms ago.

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

A press on a comment, or Enter while the selection touches its words, opens the note for writing. A new note opens the same way, empty and without `Delete`. Below 64 columns the open note is under its block.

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

With `edit` on, a double-click puts the caret where it was pressed, and Enter puts it at the first row in view. The document shows its source, with the Markdown marks in `secondary`, and no margin, because the places of the comments change with every key. Escape or a press outside the document ends it.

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

There is no least width, as in [Md](md.md#minimum): a word longer than the row breaks between characters.

```wireframe 16x3 id=minimum-16
The code is in
labs/noor/draw.p
y.
```

### empty

A document without a source has no rows. With `edit` on it has one blank row, so there is somewhere to start; what belongs there is said by a label above it.

## State model

| State          | Owner       | Type                   | Reset or clamp rule                                                                   |
| -------------- | ----------- | ---------------------- | ------------------------------------------------------------------------------------- |
| props          | Binding     | as listed              | owned by the program; a comment whose quote is not in the source is not drawn         |
| draft          | NodeState   | `String`               | the source while editing; a `text` equal to it changes nothing, any other replaces it |
| editing, caret | NodeState   | `Bool`, UTF-16 offset  | ends when `edit` turns off; the caret stays inside the draft                          |
| selection      | NodeState   | UTF-16 range           | emptied by a new source                                                               |
| open note      | NodeState   | comment or range, text | closed without saving when its comment or its words are gone, or `comment` turns off  |
| row offset     | NodeState   | `Int`                  | clamped to the content                                                                |
| last jump      | NodeState   | `n`                    | the same `n` does not scroll again; a heading that is not there scrolls nothing       |
| readable width | Environment | cells                  | 72 unless the program sets it                                                         |

## Key table

A document with `edit` or `comment` on is one focus stop. Its focus shows as the selection, the caret or the open note; before any of them it looks the same. Without both it takes no focus. The keys that scroll are the [scroll view](scroll.md#key-table)'s and pass through while nothing is being written.

| Key                                      | Precondition                                          | Effect                                                             | Consumed |
| ---------------------------------------- | ----------------------------------------------------- | ------------------------------------------------------------------ | -------- |
| Shift-Down, Shift-Up                     | `comment` on, not writing                             | selects the next or previous block, from the first in view         | yes      |
| Shift-Right, Shift-Left                  | words selected, not writing                           | the selection takes one more word, or one less                     | yes      |
| Enter                                    | the selection touches a comment's words, `comment` on | opens that comment's note                                          | yes      |
| Enter                                    | other words selected, `comment` on                    | opens a new note                                                   | yes      |
| Enter                                    | nothing selected, `edit` on                           | starts editing                                                     | yes      |
| Enter                                    | a note open                                           | sends `comment`, or `uncomment` when an existing note is now empty | yes      |
| Enter                                    | editing                                               | a line break                                                       | yes      |
| Escape                                   | a note open                                           | closes it without saving                                           | yes      |
| Escape                                   | editing                                               | sends the last `change`, ends editing                              | yes      |
| Escape                                   | neither                                               | none                                                               | no       |
| characters and the other keys of a field | a note open, or editing                               | as in an [Editor](editor.md#key-table)                             | yes      |

## Mouse table

| Event                | Region               | Precondition            | Effect                                            | Consumed |
| -------------------- | -------------------- | ----------------------- | ------------------------------------------------- | -------- |
| drag                 | Body                 | always                  | selects words, or source while editing            | yes      |
| double-click         | Body                 | `edit` on, not editing  | starts editing at the pressed place               | yes      |
| click                | Body                 | editing                 | moves the caret                                   | yes      |
| click                | Comment button       | always                  | opens a new note                                  | yes      |
| click                | Comment              | `comment` on            | opens its note                                    | yes      |
| click                | Save, Delete         | always                  | sends `comment` or `uncomment`                    | yes      |
| click                | outside the document | editing                 | ends editing; what was pressed gets the press too | no       |
| wheel-up, wheel-down | all                  | a row further that way  | scrolls three rows                                | yes      |
| wheel-up, wheel-down | all                  | no row further that way | none; goes to the view around it                  | no       |

## Sizing

| Width offered | Body              | Margin              |
| ------------- | ----------------- | ------------------- |
| 100 or more   | 72                | 26 after two blanks |
| 64 to 99      | the width less 28 | 26 after two blanks |
| under 64      | the whole width   | none, comments fold |

Without comments and with `comment` off, the body has the whole width, up to 72 for prose. The height is all its rows, or the height given, and then it scrolls.

## Colour

| Part                               | Role                                           |
| ---------------------------------- | ---------------------------------------------- |
| body                               | as [Md](md.md#colour)                          |
| commented words                    | their own role, underlined                     |
| number, rail                       | `accent`                                       |
| note                               | `secondary`; while open `primary` on `surface` |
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
