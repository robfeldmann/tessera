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

> The kind is `doc` (`Doc`), omp's document kind. The reference has no element page for it, so the props, the events and the sample on this page are taken from the swift-tern-sdk builder at 0.5.1 (`Sources/TernSDK/Kinds/Text+Doc.swift`) and from omp's recording `omp-19.4.1-screen-plan-review`. The page is `Text` and the group `documents`, where its nearest siblings, [Md](md.md) and [Rows](rows.md), sit, because the SDK files the builder with the text kinds and the kind draws a document. Its wireframes and tables are a design for Tessera's drawing; the SDK and the recording fix what the kind takes and sends, not how it looks.

`Doc` is a rich Markdown document the user reads, selects, edits in place and comments on. The source is omp's dialect of Markdown, as [Md](md.md) draws it, and comments are drawn in a margin beside the text they quote. The program owns the source: an edit the user makes arrives as a `change` event with the whole new source, and a program that wants the edit kept sends it back as the `text`. A document ignores a `text` that equals its own current source, so the echo of an edit costs nothing. It has no children and no slots. A terminal that does not draw documents draws the node as the plain text of its source, which is what the fallback box carries until the kind draws.

This kind follows the controlled-widget rule in [Slice 7](../../spec/phase-4/slice-07-catalog-integration.md). The application owns the source, the comments, the two switches and the heading to jump to. The document owns the caret, the selection, the scroll position and the note being written.

## Prior art

- swift-tern-sdk 0.5.1, `Sources/TernSDK/Kinds/Text+Doc.swift`: the `Doc` builder with `init(_:)`, `edit(_:)`, `comment(_:)`, `comments(_:)`, `jump(_:)`, `onChange(_:)`, `onComment(_:)`, `onUncomment(_:)` and `onEditing(_:)`, and the values `DocMarginComment`, `DocHeadingJump` and `DocCommentRequest`. It states that the kind is omp's and the wire's, outside the reference's pages, and that it is a text kind.
- omp 19.4.1's plan review, swift-tsp's fixture `omp-19.4.1-screen-plan-review` (the [Samples](#samples) below): the plan as a `doc` in the body of an `overlay`, beside a `list` of its headings, with `edit` and `comment` set and no comments yet.
- [Md](md.md): the body is drawn as Md draws Markdown, including the readable width, so a document and a rendered message read alike. `Doc` adds the margin, the selection and the editing, and takes no `stream` or `marks`.
- [Editor](editor.md): the other kind in which the user edits text the program owns, and the `text`, `change` and caret vocabulary `Doc` shares with it. A document edits in place, inside the rendered text, where an editor is a field.

## API direction

```swift
Doc(plan)
  .edit()
  .comment()
  .comments(comments)
  .jump(DocHeadingJump(heading: 1, n: 3))
  .onChange { Action.planEdited($0) }
  .onComment { Action.commented($0) }
  .onUncomment { Action.uncommented($0) }
  .onEditing { Action.editing($0) }
```

Every prop and modifier the SDK's builder writes, under its wire name:

| Prop       | Modifier       | Value                | Meaning                                                                                                                                 |
| ---------- | -------------- | -------------------- | --------------------------------------------------------------------------------------------------------------------------------------- |
| `text`     | `init(_:)`     | `String?`            | The Markdown source; a document with none is empty.                                                                                     |
| `edit`     | `edit(_:)`     | `Bool`               | Whether a double click enters the document for editing in place; Esc or a press outside leaves it.                                      |
| `comment`  | `comment(_:)`  | `Bool`               | Whether holding a still, non-empty selection offers a Comment bubble.                                                                   |
| `comments` | `comments(_:)` | `[DocMarginComment]` | The comments drawn in the margin, each with its `id`, its `quote`, the UTF-16 offset `at` of the quote (or none) and its `note`.        |
| `jump`     | `jump(_:)`     | `DocHeadingJump`     | Scrolls so the heading numbered `heading` sits at the top: 0-based, in document order, every level counted. Each new `n` scrolls again. |

`DocMarginComment` is a record of four fields. Where `at` is nil or the quote is not at that offset, the comment is on the quote's first occurrence in the source. A document takes the props every kind takes, such as `role`, and the common props, like any other kind; they are not part of this table.

The events a document answers are in [Events](#events). A program that sends none of them gets a document that can only be read and scrolled.

Wrap rules ([README](../../design.md#wrap-and-truncation)): paragraph, heading, list item and quote text is content and word-wraps at the body's width; a word wider than the body breaks between grapheme clusters. The rules of [Md](md.md#api-direction) for the readable width, fenced code and pipe tables hold for the body.

## Samples

The one recording of the kind is omp 19.4.1's plan review (`omp-19.4.1-screen-plan-review`), whose node is:

```json
{
  "id": "layer/0/0/split/body/doc",
  "k": "doc",
  "p": {
    "role": "omp.plan.doc",
    "text": "\n## Add greet\n\nWrite `greet(name)` in greet.py.\n\n## Test it\n\nAdd test_greet.py.\n",
    "edit": true,
    "comment": true,
    "comments": []
  }
}
```

The document sits in a column that grows (`omp.plan.body`), beside a `list` of its headings that the program keeps in step with a `jump`. The wireframes below draw this source, and the anatomy adds the two comments the program would send after a review.

## Anatomy

A document with two comments at 72 columns. The body is 46 cells wide and draws the source the way [Md](md.md#anatomy) draws it: a level 2 heading in `accent` bold, then a paragraph, a blank row between blocks. The margin is the 26 cells at the trailing edge, and it exists only while the document has comments. Each comment starts on the row where its quote starts and runs down from there: a rail in `accent`, then the note in `secondary`.

```wireframe 72x7 id=anatomy
Add greet

Write greet(name) in greet.py.                ▎ Rename it hello(name);
                                              ▎ the spec says hello.
Test it

Add test_greet.py.                            ▎ Cover an empty name.
```

```text
Callouts (72x7, 0-based):
1. r0 c0-c8, r4 c0-c6  Heading level 2 -- Text, `accent` bold; content, wraps
2. r2 c6-c16           Commented quote "greet(name)" -- Text, `warning` on `surface` as inline code, underlined; content, wraps
3. r6 c4-c16           Commented quote "test_greet.py" -- Text, `primary`, underlined; content, wraps
4. r2-r3 c46-c69       Margin comment, the first -- rail and note, Text, rail `accent`, note `secondary`; content, wraps at 24 cells
5. r6 c46-c67          Margin comment, the second -- rail and note, Text, rail `accent`, note `secondary`; content, wraps at 24 cells
6. r0-r6 c46-c71       Margin -- 26 cells at the trailing edge, held only while the document has comments; chrome
7. r0-r6 c0-c45        Body text -- Text blocks, `primary`, leading-aligned; content, wraps at 46 cells
8. r1, r3, r5          Block spacing -- one blank row between blocks
```

Styled grid for the same document. A commented quote keeps the roles it has, and its underline is the only mark the margin adds to the body: the first quote keeps the inline code roles, the second is plain text.

```text
── chars ──
Add greet

Write greet(name) in greet.py.                ▎ Rename it hello(name);
                                              ▎ the spec says hello.
Test it

Add test_greet.py.                            ▎ Cover an empty name.
── style ──
AAAAAAAAA

BBBBBBCCCCCCCCCCCBBBBBBBBBBBBB................D.EEEEEEEEEEEEEEEEEEEEEE
..............................................D.EEEEEEEEEEEEEEEEEEEE
AAAAAAA

BBBBFFFFFFFFFFFFFB............................D.EEEEEEEEEEEEEEEEEEEE
── legend ──
.  default
A  fg=accent bold
B  fg=primary
C  fg=warning bg=surface underline
D  fg=accent
E  fg=secondary
F  fg=primary underline
```

## States

### Mobile

The same document at 40 columns. A margin of 26 cells would leave the body 14, so below 64 columns the margin is not held: each comment draws under the block that holds its quote, the rail and note running the width of the body. Run roles and block spacing are unchanged.

```wireframe 40x10 id=mobile
Add greet

Write greet(name) in greet.py.
▎ Rename it hello(name); the spec says
▎ hello.

Test it

Add test_greet.py.
▎ Cover an empty name.
```

```text
Callouts (40x10, 0-based):
1. r0 c0-c8, r6 c0-c6   Heading level 2 -- Text, `accent` bold; content, wraps
2. r2 c6-c16            Commented quote "greet(name)" -- Text, `warning` on `surface`, underlined; content, wraps
3. r8 c4-c16            Commented quote "test_greet.py" -- Text, `primary`, underlined; content, wraps
4. r3-r4 c0-c37         Margin comment, folded under its block -- rail and note, Text, rail `accent`, note `secondary`; content, wraps
5. r9 c0-c21            Margin comment, folded under its block -- rail and note, Text, rail `accent`, note `secondary`; content, wraps
6. r2, r8               Body text -- Text, `primary`; content, wraps at 40 cells
```

### Minimum

Owner decision, 2026-10-10, for [Md](md.md#minimum): text has no minimum width. A document renders in whatever width it is given, a word wider than the width breaks between grapheme clusters, and nothing is clipped. The state is drawn at 12 columns without comments, so the long file name shows the break.

```wireframe 12x11 id=minimum
Add greet

Write
greet(name)
in greet.py.

Test it

Add
test_greet.p
y.
```

```text
Callouts (12x11, 0-based):
1. r0 c0-c8, r6 c0-c6    Heading level 2 -- Text, `accent` bold; content, wraps
2. r2-r4                 Paragraph re-wrapped at 12 cells -- Text, `primary`; content, wraps
3. r8-r10                Paragraph whose last word breaks between graphemes (r9 fills 12 cells, r10 is 2) -- Text, `primary`; content, wraps
```

### Selection

The user drags across `greet.py.` while `comment` is set. The selection is a fill in `selection.fill`. Once it has held still, the Comment bubble appears on the blank row under its first cell; it is drawn over that row and moves no block. Clicking it opens a note for the selected quote.

```wireframe 72x5 id=selection
Add greet

Write greet(name) in greet.py.
                     ▐ Comment ▌
Test it
```

```text
Callouts (72x5, 0-based):
1. r2 c21-c29   Selection "greet.py." -- Text, `primary` on `selection.fill`; content, wraps
2. r3 c21-c31   Comment bubble -- half-block caps in `accent`, the label in `contrast` on `accent` bold; chrome, one row
3. r0 c0-c8     Heading level 2 -- Text, `accent` bold; content, wraps
```

```text
── chars ──
Add greet

Write greet(name) in greet.py.
                     ▐ Comment ▌
Test it
── style ──
AAAAAAAAA

BBBBBBCCCCCCCCCCCBBBBFFFFFFFFF
.....................GHHHHHHHHHG
AAAAAAA
── legend ──
.  default
A  fg=accent bold
B  fg=primary
C  fg=warning bg=surface
F  fg=primary bg=selection.fill
G  fg=accent
H  fg=contrast bg=accent bold
```

### Editing

A double click on the body, while `edit` is set, enters the document for editing in place. The document draws its source, Markdown markers included, with a caret, and the margin is not held: the offsets a comment's `at` names are those of the source the user saw, and an edit moves them. Esc or a press outside leaves editing.

```wireframe 72x7 id=editing
## Add greet

Write `greet(name)` in greet.py.

## Test it

Add test_greet.py.
```

```text
Callouts (72x7, 0-based):
1. r0-r6    Source rows -- Text, `primary` throughout, the Markdown markers (`##` and the backticks) in `secondary`; headings and inline code take no role of their own while editing; content, wraps at the readable width
2. r6 c18   Caret -- one cell, reverse video, at the end of the draft source, where editing starts
```

```text
── chars ──
## Add greet

Write `greet(name)` in greet.py.

## Test it

Add test_greet.py.
── style ──
II.BBBBBBBBB

BBBBBBIBBBBBBBBBBBIBBBBBBBBBBBBB

II.BBBBBBB

BBBBBBBBBBBBBBBBBBK
── legend ──
.  default
B  fg=primary
I  fg=secondary
K  reverse
```

### Empty

A document with no source is empty. Without `edit` it measures no rows and draws nothing. With `edit` it is one row high, so a double click has a row to land on; the row is blank, and editing starts with a caret in it.

## State model

Schema: [README](../../design.md#state-model-table).

| State           | Owner     | Type                  | Reset or clamp rule                                                                                                                               |
| --------------- | --------- | --------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------- |
| source          | Binding   | `String?`             | app-owned display data; a source equal to the current one changes nothing, any other replaces it and ends the edit in flight                      |
| edit            | Binding   | `Bool`                | app-owned; turning it off while editing is set ends editing                                                                                       |
| comment         | Binding   | `Bool`                | app-owned; turning it off closes the bubble and any note that is open                                                                             |
| comments        | Binding   | `[DocMarginComment]`  | app-owned; a comment whose quote is nowhere in the source is not drawn, and the document never invents a comment                                  |
| jump            | Binding   | `DocHeadingJump?`     | app-owned; a new `n` scrolls to the heading, the `n` already handled does not; a heading number outside the document scrolls nothing              |
| editing         | NodeState | `Bool`                | set by a double click when `edit` is set, cleared by Esc, a press outside or `edit` off; losing it loses no data, the app has the last `change`   |
| caret           | NodeState | `Int` (UTF-16)        | an offset into the draft source, clamped to its length on every update; set to the end of the draft source when editing starts                    |
| draft source    | NodeState | `String`              | the source as edited; starts as source and is sent as `change`; losing it loses at most the typing since the last `change`                        |
| selection       | NodeState | `Range<Int>` (UTF-16) | clamps to the source's length on every update; emptied by a new source                                                                            |
| note            | NodeState | `String?`             | the note being written for a quote or an existing comment; closed when `comment` turns off or the source changes                                  |
| scroll offset   | NodeState | `Int`                 | clamps to content bounds on every update                                                                                                          |
| last jump       | NodeState | `Int?`                | the `n` of the last `jump` scrolled to; not reset by an update                                                                                    |
| comment bubble  | derived   | visible or hidden     | visible while `comment` is set, editing is clear, and the selection is non-empty and has held still; recomputed each pass                         |
| margin          | derived   | 26 or 0 cells         | 26 while `comments` holds a comment the source quotes, the proposal is 64 cells or more or nil, and editing is clear; recomputed each layout pass |
| rendered layout | derived   | blocks, rows, offsets | recomputed each layout pass from the source and the width; never stored                                                                           |

## Events

A document answers four events, each with the handler its modifier sets; the later of two handlers for one event wins. The document sends nothing else, and its pointer actions arrive with the common props.

| Event       | Modifier          | Carries                                                                            | When                                                               |
| ----------- | ----------------- | ---------------------------------------------------------------------------------- | ------------------------------------------------------------------ |
| `change`    | `onChange(_:)`    | `text`: the whole new source                                                       | about 300 ms after typing pauses, and when editing ends            |
| `comment`   | `onComment(_:)`   | a new comment's `quote`, `at` and `note`, or an existing comment's `id` and `note` | the user makes a comment on a selection, or edits a comment's note |
| `uncomment` | `onUncomment(_:)` | `comment`: the `id` of the comment                                                 | the user deletes a comment                                         |
| `editing`   | `onEditing(_:)`   | `on`: whether editing started or ended                                             | a double click enters editing, or editing ends                     |

## Key table

Schema: [README](../../design.md#key-table). A document takes no keys until it is being edited or a note is open; it scrolls by wheel alone.

| Key                  | Precondition                        | Effect                                                                                                                     | Consumed |
| -------------------- | ----------------------------------- | -------------------------------------------------------------------------------------------------------------------------- | -------- |
| Esc                  | editing and note is closed          | clears editing via NodeState; sends `change` with the draft source and `editing` off                                       | yes      |
| printable characters | editing and note is closed          | inserts into the draft source at the caret and moves the caret after it via NodeState; `change` follows once typing pauses | yes      |
| Enter                | editing and note is closed          | inserts a line break into the draft source at the caret and moves the caret past it via NodeState                          | yes      |
| Backspace            | editing and note is closed          | deletes the character before the caret from the draft source and moves the caret back one via NodeState                    | yes      |
| Delete               | editing and note is closed          | deletes the character after the caret from the draft source via NodeState; the caret stays                                 | yes      |
| Left, Right          | editing and note is closed          | moves the caret one character via NodeState                                                                                | yes      |
| Up, Down             | editing and note is closed          | moves the caret one row via NodeState                                                                                      | yes      |
| Home, End            | editing and note is closed          | moves the caret to the start or end of its row via NodeState                                                               | yes      |
| printable characters | note is open                        | inserts into the note                                                                                                      | yes      |
| Enter                | note is open                        | sends `comment` with the note and closes the note via NodeState                                                            | yes      |
| Esc                  | note is open                        | closes the note via NodeState without sending                                                                              | yes      |
| any other key        | editing is clear and note is closed | none                                                                                                                       | no       |

## Mouse table

Schema: [README](../../design.md#mouse-table). Regions are named in the callouts of Anatomy and States.

| Event        | Region         | Precondition                                  | Effect                                                                                 | Consumed |
| ------------ | -------------- | --------------------------------------------- | -------------------------------------------------------------------------------------- | -------- |
| double-click | body text      | `edit` is set and editing is clear            | sets editing and caret (the end of the draft source) via NodeState; sends `editing` on | yes      |
| drag         | body text      | editing is clear                              | sets selection via NodeState                                                           | yes      |
| click        | comment bubble | `comment` is set and selection is non-empty   | opens a note for the selection via NodeState                                           | yes      |
| click        | margin comment | `comment` is set                              | opens that comment's note via NodeState                                                | yes      |
| click        | source rows    | editing                                       | sets caret via NodeState                                                               | yes      |
| drag         | source rows    | editing                                       | sets selection via NodeState                                                           | yes      |
| click        | anywhere       | editing and the press is outside the document | clears editing via NodeState; sends `change` with the draft source and `editing` off   | no       |
| wheel-up     | body text      | scroll offset above 0                         | decrements scroll offset                                                               | yes      |
| wheel-down   | body text      | scroll offset below max                       | increments scroll offset                                                               | yes      |

## Sizing

Schema: [README](../../design.md#sizing-table). Prose blocks sit under the `.readableWidth()` maximum of [Md](md.md#sizing), 72 cells by default, and the margin sits beside the body, outside the cap. The body is the proposal less the 26-cell margin, when there is one. A document is a scrolling viewport: a fixed height shows that many rows and scrolls the rest, and a nil height proposes every row.

| Proposal                           | Result | Rule                                                                                                                                                          |
| ---------------------------------- | ------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| nil x nil                          | 30x7   | A nil width proposes the 72-cell readable width to prose, as Md does: nothing wraps, the widest row is 30 and the height every row; no comments, so no margin |
| nil x nil (comments)               | 56x7   | The widest row, 30, plus the 26-cell margin                                                                                                                   |
| 30 x 7 (tight)                     | 30x7   | Nothing wraps and nothing scrolls                                                                                                                             |
| 72 x nil (comments)                | 72x7   | The body is 46 cells and the margin 26 (Anatomy)                                                                                                              |
| 100 x nil (over-maximum, comments) | 98x7   | The body is capped at the 72-cell readable width and does not fill the proposal; the margin is added to it                                                    |
| 40 x nil (comments, Mobile)        | 40x10  | Below 64 columns no margin is held; each comment adds the rows its note wraps to under its block                                                              |
| 12 x nil (under-minimum)           | 12x11  | Width is the proposal; the paragraphs re-wrap and the last word breaks between graphemes (Minimum)                                                            |
| 72 x 3 (fixed height)              | 72x3   | Three rows are shown and the rest scroll; the height is the proposal                                                                                          |

## Environment

Tokens consumed, each defined in [tokens.md](../tokens.md):

- `primary`: body text, the selection's text.
- `accent`: headings, link text, the comment rail, the comment bubble.
- `secondary`: margin notes, and the Markdown markers while editing.
- `warning` on `surface`: inline code, and the commented quote with an underline.
- `selection.fill`: the selection.
- `contrast`: the comment bubble's label.
- `info`, `border` and `syntax.*`: list markers, quote rails and fenced code, as [Md](md.md#environment) draws them.
- `readableWidth` (environment): the body's maximum width, default 72; see [Readable width](../primitives/readable-width.md).

## Primitive dependencies

- [Md](md.md): the body is drawn as Md draws omp's dialect of Markdown, with its blocks, spacing and wrap rules.
- [Text](../primitives/text.md): the rows of the body, the margin notes and the editing source.
- [Readable width](../primitives/readable-width.md): the body's maximum width.
- [Leading rail](../primitives/leading-rail.md): the rail of a margin comment, one per comment.
- [Scroll](scroll.md): the viewport the document scrolls in, and the offset it keeps.
- [Editor](editor.md): the caret, selection and typing the document's editing shares with an editor.

## Requirements

Schema: [README](../../design.md#requirements-list). The plain list holds the requirements no capability owns.

- `doc draws its source as md draws it, with the margin at the trailing edge` (Anatomy callouts 1, 2, 3, 6, 7)
- `doc draws each margin comment as a rail and a note starting on the row of its quote` (Anatomy callouts 4, 5)
- `doc holds a margin of 26 cells only while it has a comment its source quotes and editing is clear` (state model: margin)
- `doc folds its margin comments under their blocks below 64 columns` (Mobile; sizing 40 x nil)
- `doc breaks a word wider than its width between grapheme clusters` (Minimum; sizing 12 x nil)
- `doc reports the widest row and every row for a nil proposal` (sizing nil x nil)
- `doc caps its body at the readable width and adds the margin outside the cap` (sizing 100 x nil)
- `doc shows as many rows as a fixed height gives it` (sizing 72 x 3)
- `doc places a comment whose offset is missing on the first occurrence of its quote` (state model: comments)
- `doc does not draw a comment whose quote is not in its source` (state model: comments)
- `doc ignores a text that equals its own source` (state model: source)
- `doc ends editing when edit turns off` (state model: edit)
- `doc draws its comment bubble over the row under the selection and moves no block` (Selection)
- `an empty doc with edit set is one row high, and one without it has no rows` (Empty)
- `doc sends change, comment, uncomment and editing and no other event` (Events)

### Focus

- `escape leaves editing and sends the draft source and editing off` (key table: Esc)
- `printable characters insert into the draft source while editing` (key table: printable characters)
- `enter inserts a line break while editing and sends the note while a note is open` (key table: Enter)
- `escape closes an open note without sending it` (key table: Esc, note is open)
- `doc takes no keys unless it is being edited or a note is open` (key table: any other key)

### Pointer

- `a double click enters editing when edit is set and does nothing when it is clear` (mouse table: double-click)
- `a drag across the body selects text` (mouse table: drag)
- `a click on the comment bubble opens a note for the selection` (mouse table: click, comment bubble)
- `a click on a margin comment opens its note` (mouse table: click, margin comment)
- `a press outside the document ends editing and is not consumed` (mouse table: click, anywhere)

### Scroll

- `the wheel scrolls a document taller than its height` (mouse table: wheel-up, wheel-down)
- `a new jump scrolls its heading to the top, and the same n does not scroll again` (state model: jump, last jump)
- `a jump to a heading the document does not have scrolls nothing` (state model: jump)

### Clock

- `doc sends change about 300 ms after typing pauses` (Events: change)
- `the comment bubble appears once the selection has held still` (state model: comment bubble)

## Degradation

Follows the [degradation ladder](../tokens.md#degradation-ladder). Under `NO_COLOR` the roles become attributes: headings keep their bold, the commented quote its underline, the selection reverse video, and the bubble its caps and a bold label; the rail keeps its glyph. In the ASCII set the rail is `|` and the bubble's caps are `[` and `]`. A terminal that does not draw documents draws the plain text of the source, with no margin and no comments.

## Open questions

- The margin's 26 cells and the 64-column fold are this design's, not omp's: no recording shows how omp draws a document, only what it sends. Unblocked by the owner's review of the wireframes, or by a capture of omp's own drawing.
- Whether the margin stays while editing. The design hides it because an edit moves the offsets a comment's `at` names; keeping it needs a rule for the quotes an edit changes.
- How the user deletes a comment. The SDK names the `uncomment` event and not the gesture, so the mouse and key tables have no row for it.
- Whether a document takes focus and scrolls by keys when it is not being edited. The design gives it the wheel only.
- How long a selection holds still before the bubble appears.
- Whether a press that ends editing is also delivered to what it hit; the design does not consume it.
- What a jump to a heading number the document lacks does; the design scrolls nothing.
- Whether an empty editable document is one blank row or draws a placeholder.

## Inspiration

None yet.
