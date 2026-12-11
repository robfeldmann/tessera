---
kind: view
status: wireframed
wire: text
swift: Text
page: Text
group: text-and-marks
milestone: 1
cells: fallback
described: true
props:
- actions
- cite
- hidden
- lines
- measure
- sources
- spans
- spend
- text
- truncate
- wrap
---

# Text

Styled spans, wrapped or truncated, optionally citing their sources.

TSP reference: `elements/text.md#text`.

## Drawing

A `text` is a run of spans drawn in the cells of its width. Every other kind that shows words holds one, so the rules below are the ones a `card` head, a `kv` value or a `badge` label inherit.

Each span token draws as one role or attribute. Tokens combine: a span `strong error` is bold `error`, and when two tokens set the colour the tone wins (`ins num` is `success`).

| Token                                 | Colour tiers                                                               | Monochrome                 |
| ------------------------------------- | -------------------------------------------------------------------------- | -------------------------- |
| `muted`                               | `secondary`                                                                | dim                        |
| `dim`                                 | `disabled`                                                                 | dim                        |
| `strong`                              | `primary`, bold                                                            | bold                       |
| `em`                                  | italic                                                                     | italic                     |
| `accent`                              | `accent`                                                                   | bold                       |
| `link`                                | `accent`, underlined                                                       | bold, underlined           |
| `mark`                                | `faint(accent)` fill                                                       | reverse                    |
| `typo`                                | underlined                                                                 | underlined                 |
| `success`, `warning`, `error`, `info` | the role of that name                                                      | none: the word says it     |
| `pending`                             | `secondary` (Tessera has no pending role)                                  | dim                        |
| `title`                               | `primary`, bold                                                            | bold                       |
| `code`                                | `warning` on `surface`, as Markdown inline code                            | none                       |
| `mono`                                | plain: every cell is mono                                                  | none                       |
| `num`                                 | `syntax.constant`                                                          | none                       |
| `path`                                | directories through the last `/` in `secondary`, the name plain            | directories dim            |
| `key`                                 | a keycap: `primary` on `surface`, one padding cell each side               | no fill; the padding stays |
| `ins`                                 | `success`                                                                  | none                       |
| `del`                                 | `error`, struck through                                                    | struck through             |
| `icon`                                | a Nerd Font glyph and one blank cell, in the text's role                   | as in colour               |
| `hide`                                | nothing: no cells                                                          | nothing                    |
| a program token                       | the semantic token it maps to in the reference; a fill token draws nothing | as that token              |
| an unknown token                      | plain                                                                      | plain                      |

- **Wrapping.** `wrap: word` (the default) breaks at spaces and breaks a word wider than the line by character; trailing spaces are dropped at each break. `wrap: char` fills each row to the edge and breaks anywhere, dropping a space that would open a row. `wrap: none` keeps each `\n`-separated line on one row and cuts it at the end. A `key` span never breaks inside its keycap.
- **Truncation.** `truncation.mark` `…` (`~` in ASCII) takes the style of the span the cut falls in. `end` keeps the start, `start` keeps the end, `middle` keeps both ends around one mark. A `path` span cut in the middle first drops whole leading directories behind `…/`, then cuts the middle of the whole text if that was not enough. With wrapping, `lines: N` keeps N rows and ends the last with `…`, a full last row giving up its last cell for the mark; `lines: 0` is no clamp.
- **Measure.** `measure: prose` caps the line at 80 cells; the view is never wider than its container.
- **Keys.** A `key` span whose text is a `+`-joined id with no spaces draws its keycap glyphs (the [kbd](kbd.md) table): `ctrl+r` is `⌃R`, `shift+enter` is `⇧⏎`. Any other text draws as written.
- **Icons.** An `icon` span is one glyph cell and one blank cell; the blank is the gap to the next span, and when that span starts with a space the space is the gap instead. Without a Nerd Font, an icon span whose codepoint is a name in the [icon](icon.md) table draws that name's Unicode glyph; any other private-use codepoint draws nothing.

Every state below is drawable from a vertical stack of text rows; nothing needs more than text with a foreground, a background and attributes. Two tokens need terminal features the wireframes cannot show: `typo` draws a curly underline in the `error` colour where the terminal supports one, a plain underline elsewhere, and a real link (`href`) needs OSC 8 hyperlinks.

The catalogue's states `linked`, `citations`, `effects` and `preview-cost` are gaps: a span cannot carry `href`, `cite` or `fx` yet, and the view has no `spend`. They get their wireframes when the kind can show them.

## States

### default

At 80 columns:

```wireframe 80x12 id=default-80
Plain text: one unstyled span, used when spans is absent.
Word wrap breaks between words, and a word longer than the line breaks by
character: abcdefghijklmnopqrstuvwxyz0123456789.
Character wrap breaks anywhere, even inside abcdefghijklmnopqrstuvwxyz0123456789
and paths like src/routes/users.ts.
First line, kept on one line.
Second line, also kept whole.
A paragraph of prose is easier to read when its lines stop at a comfortable
length, so this one is set with the prose measure and wraps well before the edge
of a wide pane.
Edited app/src/routes/users.ts +12 -3 in two files.
Double-click to open
```

```text
── chars ──
Plain text: one unstyled span, used when spans is absent.
Word wrap breaks between words, and a word longer than the line breaks by
character: abcdefghijklmnopqrstuvwxyz0123456789.
Character wrap breaks anywhere, even inside abcdefghijklmnopqrstuvwxyz0123456789
and paths like src/routes/users.ts.
First line, kept on one line.
Second line, also kept whole.
A paragraph of prose is easier to read when its lines stop at a comfortable
length, so this one is set with the prose measure and wraps well before the edge
of a wide pane.
Edited app/src/routes/users.ts +12 -3 in two files.
Double-click to open
── style ──










.......DDDDDDDDDDDDDDD.........III.XX....sssssssss
aaaaaaaaaaaaaaaaaaaa
── legend ──
.  default
s  fg=primary bold -- strong
a  fg=accent -- accent
D  fg=secondary -- a path's directories
I  fg=success -- ins
X  fg=error strikethrough -- del
```

```text
Callouts (80x12, 0-based):
1. r0       Plain text -- one unstyled span in `primary`; wraps by word, the default
2. r1-r2    Word wrap -- breaks at spaces; a word wider than the line breaks by character
3. r3-r4    Character wrap -- fills each line to the edge and breaks anywhere; a space that would open a line is dropped
4. r5-r6    No wrap -- each `\n`-separated line stays on one row, cut at the end with `truncation.mark` when wider than the view
5. r7-r9    Prose measure -- `measure: prose` caps the line at 80 cells, so it matches the view at 80 columns and changes nothing at 40; the `help` tooltip is not drawn
6. r10      Styled spans -- `path` splits at its last `/`: directories `secondary`, file name `primary`; `ins num` in `success` (the tone wins over `num`); `del num` in `error`, struck through; `strong` bold `primary`
7. r11      Action text -- one `accent` span; the action itself draws nothing
```

At 40 columns:

```wireframe 40x19 id=default-40
Plain text: one unstyled span, used when
spans is absent.
Word wrap breaks between words, and a
word longer than the line breaks by
character:
abcdefghijklmnopqrstuvwxyz0123456789.
Character wrap breaks anywhere, even ins
ide abcdefghijklmnopqrstuvwxyz0123456789
and paths like src/routes/users.ts.
First line, kept on one line.
Second line, also kept whole.
A paragraph of prose is easier to read
when its lines stop at a comfortable
length, so this one is set with the
prose measure and wraps well before the
edge of a wide pane.
Edited app/src/routes/users.ts +12 -3 in
two files.
Double-click to open
```

```text
── chars ──
Plain text: one unstyled span, used when
spans is absent.
Word wrap breaks between words, and a
word longer than the line breaks by
character:
abcdefghijklmnopqrstuvwxyz0123456789.
Character wrap breaks anywhere, even ins
ide abcdefghijklmnopqrstuvwxyz0123456789
and paths like src/routes/users.ts.
First line, kept on one line.
Second line, also kept whole.
A paragraph of prose is easier to read
when its lines stop at a comfortable
length, so this one is set with the
prose measure and wraps well before the
edge of a wide pane.
Edited app/src/routes/users.ts +12 -3 in
two files.
Double-click to open
── style ──
















.......DDDDDDDDDDDDDDD.........III.XX
sssssssss
aaaaaaaaaaaaaaaaaaaa
── legend ──
.  default
s  fg=primary bold -- strong
a  fg=accent -- accent
D  fg=secondary -- a path's directories
I  fg=success -- ins
X  fg=error strikethrough -- del
```

```text
Callouts (40x19, 0-based):
1. r0-r1    Plain text -- one unstyled span in `primary`; wraps by word, the default
2. r2-r5    Word wrap -- breaks at spaces; a word wider than the line breaks by character
3. r6-r8    Character wrap -- fills each line to the edge and breaks anywhere; a space that would open a line is dropped
4. r9-r10   No wrap -- each `\n`-separated line stays on one row, cut at the end with `truncation.mark` when wider than the view
5. r11-r15  Prose measure -- `measure: prose` caps the line at 80 cells, so it matches the view at 80 columns and changes nothing at 40; the `help` tooltip is not drawn
6. r16-r17  Styled spans -- `path` splits at its last `/`: directories `secondary`, file name `primary`; `ins num` in `success` (the tone wins over `num`); `del num` in `error`, struck through; `strong` bold `primary`
7. r18      Action text -- one `accent` span; the action itself draws nothing
```

### fit

At 80 columns:

```wireframe 80x10 id=fit-80
end    Scanning the project for symbols and imports
start  Scanning the project for symbols and imports
middle Scanning the project for symbols and imports
path   Edited app/server/src/routes/users.ts +12
lines=2 Scanning the project for symbols and imports, then rebuilding the type
cache for each open file.
lines=0 is no clamp: this sentence keeps every word it has, however far it wraps
across the line.
wrap none, cut at the end: Scanning the project for symbols and imports
…keeps one line, cut at the start: Scanning the project for symbols and imports
```

```text
── chars ──
end    Scanning the project for symbols and imports
start  Scanning the project for symbols and imports
middle Scanning the project for symbols and imports
path   Edited app/server/src/routes/users.ts +12
lines=2 Scanning the project for symbols and imports, then rebuilding the type
cache for each open file.
lines=0 is no clamp: this sentence keeps every word it has, however far it wraps
across the line.
wrap none, cut at the end: Scanning the project for symbols and imports
…keeps one line, cut at the start: Scanning the project for symbols and imports
── style ──
ddddddd
ddddddd
ddddddd
dddddddmmmmmmmDDDDDDDDDDDDDDDDDDDDDD........IIII
dddddddd





── legend ──
.  default
m  fg=secondary -- muted
d  fg=disabled -- dim
D  fg=secondary -- a path's directories
I  fg=success -- ins
```

```text
Callouts (80x10, 0-based):
1. r0       `truncate: end` -- one row, no wrap; the cut is `truncation.mark` `…` and takes the style of the span it falls in; the `dim` label is part of the text, so `start` cuts it too
2. r1       `truncate: start` -- one row, no wrap; the cut is `truncation.mark` `…` and takes the style of the span it falls in; the `dim` label is part of the text, so `start` cuts it too
3. r2       `truncate: middle` -- one row, no wrap; the cut is `truncation.mark` `…` and takes the style of the span it falls in; the `dim` label is part of the text, so `start` cuts it too
4. r3       Path, `truncate: middle` -- whole leading directories go first, replaced by `…/`, before the middle of the whole text is cut
5. r4-r5    `lines: 2` -- wraps, keeps two rows, and ends the second with `…`; a full last row gives up its last cell for the mark
6. r6-r7    `lines: 0` -- no clamp: every row the words need
7. r8       `wrap: none`, `truncate: end` -- one row, cut at the end
8. r9       `lines: 1`, `truncate: start` -- one row, cut at the start
```

At 40 columns:

```wireframe 40x11 id=fit-40
end    Scanning the project for symbols…
…ing the project for symbols and imports
middle Scanning the…symbols and imports
path   Edited …/src/routes/users.ts +12
lines=2 Scanning the project for symbols
and imports, then rebuilding the type…
lines=0 is no clamp: this sentence keeps
every word it has, however far it wraps
across the line.
wrap none, cut at the end: Scanning the…
…ing the project for symbols and imports
```

```text
── chars ──
end    Scanning the project for symbols…
…ing the project for symbols and imports
middle Scanning the…symbols and imports
path   Edited …/src/routes/users.ts +12
lines=2 Scanning the project for symbols
and imports, then rebuilding the type…
lines=0 is no clamp: this sentence keeps
every word it has, however far it wraps
across the line.
wrap none, cut at the end: Scanning the…
…ing the project for symbols and imports
── style ──
ddddddd

ddddddd
dddddddmmmmmmmDDDDDDDDDDDDD........IIII
dddddddd






── legend ──
.  default
m  fg=secondary -- muted
d  fg=disabled -- dim
D  fg=secondary -- a path's directories
I  fg=success -- ins
```

```text
Callouts (40x11, 0-based):
1. r0       `truncate: end` -- one row, no wrap; the cut is `truncation.mark` `…` and takes the style of the span it falls in; the `dim` label is part of the text, so `start` cuts it too
2. r1       `truncate: start` -- one row, no wrap; the cut is `truncation.mark` `…` and takes the style of the span it falls in; the `dim` label is part of the text, so `start` cuts it too
3. r2       `truncate: middle` -- one row, no wrap; the cut is `truncation.mark` `…` and takes the style of the span it falls in; the `dim` label is part of the text, so `start` cuts it too
4. r3       Path, `truncate: middle` -- whole leading directories go first, replaced by `…/`, before the middle of the whole text is cut
5. r4-r5    `lines: 2` -- wraps, keeps two rows, and ends the second with `…`; a full last row gives up its last cell for the mark
6. r6-r8    `lines: 0` -- no clamp: every row the words need
7. r9       `wrap: none`, `truncate: end` -- one row, cut at the end
8. r10      `lines: 1`, `truncate: start` -- one row, cut at the start
```

### tokens

The sample's icons are Nerd Font codepoints, so this state is drawn with a Nerd Font.

At 80 columns:

```wireframe 80x6 id=tokens-80
muted dim strong em accent link mark typo
success warning error info pending bold alert faint trail
title code mono 1,024 num 42 path +added -removed visible
 folder  build  done
syntaxKeyword mdLink toolDiffAdded thinkingXhigh statusLinePath mdCodeBlock
bashMode myTone
```

```text
── chars ──
muted dim strong em accent link mark typo
success warning error info pending bold alert faint trail
title code mono 1,024 num 42 path +added -removed visible
 folder  build  done
syntaxKeyword mdLink toolDiffAdded thinkingXhigh statusLinePath mdCodeBlock
bashMode myTone
── style ──
mmmmm.ddd.ssssss.ee.aaaaaa.llll.kkkk.tttt
ggggggg.wwwwwww.rrrrr.iiii.ppppppp.BBBBBBBBBB.mmmmmmmmmmm
TTTTT.cccc............nnnnnn......IIIIII.XXXXXXXX
.................g
iiiiiiiiiiiii.llllll.IIIIIIIIIIIII.rrrrrrrrrrrrr
wwwwwwww
── legend ──
.  default
m  fg=secondary -- muted
d  fg=disabled -- dim
s  fg=primary bold -- strong
e  italic -- em
a  fg=accent -- accent
l  fg=accent underline -- link
k  bg=faint(accent) -- mark
t  underline -- typo
g  fg=success -- success
w  fg=warning -- warning
r  fg=error -- error
i  fg=info -- info
p  fg=secondary -- pending
B  fg=error bold -- strong and error
T  fg=primary bold -- title
c  fg=warning bg=surface -- code
n  fg=syntax.constant -- num
I  fg=success -- ins
X  fg=error strikethrough -- del
```

The same 80 columns in monochrome (`NO_COLOR`):

```text
── chars ──
muted dim strong em accent link mark typo
success warning error info pending bold alert faint trail
title code mono 1,024 num 42 path +added -removed visible
 folder  build  done
syntaxKeyword mdLink toolDiffAdded thinkingXhigh statusLinePath mdCodeBlock
bashMode myTone
── style ──
mmmmm.ddd.ssssss.ee.aaaaaa.llll.kkkk.tttt
...........................ppppppp.BBBBBBBBBB.mmmmmmmmmmm
TTTTT....................................XXXXXXXX

..............llllll

── legend ──
.  default
m  dim -- muted
d  dim -- dim
s  bold -- strong
e  italic -- em
a  bold -- accent
l  bold underline -- link
k  reverse -- mark
t  underline -- typo
p  dim -- pending
B  bold -- strong and error
T  bold -- title
X  strikethrough -- del
```

```text
Callouts (80x6, 0-based):
1. r0       Tone tokens -- `muted` and `dim` recede; `strong` bold; `em` italic; `accent`; `link` is `accent` underlined; `mark` a tinted fill; `typo` an underline
2. r1       State tokens -- each tone's colour; `pending` is `secondary`, as Tessera has no pending role; tokens combine (`strong error`, `muted path`)
3. r2       Code tokens -- `title` bold; `code` `warning` on `surface` (Markdown inline code); `mono` and a slash-less `path` plain; `num` in `syntax.constant`; `ins`; `del` struck through; `hide` takes no cells, so `visible` follows the space
4. r3-r2    Key tokens -- a keycap: `primary` on `surface` with one padding cell each side; a `+`-joined id draws its keycap glyphs (`ctrl+r` is `⌃R`), and text with spaces draws as written
5. r3       Icon tokens -- a Nerd Font glyph in one cell plus the blank cell that is its gap (the blank is the following space when the next span starts with one); an `icon` span takes the text's role, so the check is `success` only because the span says so
6. r4-r5    Program tokens -- omp theme names draw as the semantic token they map to: `syntaxKeyword` `info`, `mdLink` `link`, `toolDiffAdded` `ins`, `thinkingXhigh` `error`, `bashMode` `warning`; `statusLinePath` is `path`, `mdCodeBlock` `mono`, and the unknown `myTone` is plain
```

At 40 columns:

```wireframe 40x10 id=tokens-40
muted dim strong em accent link mark
typo
success warning error info pending bold
alert faint trail
title code mono 1,024 num 42 path +added
-removed visible
 folder  build  done
syntaxKeyword mdLink toolDiffAdded
thinkingXhigh statusLinePath mdCodeBlock
bashMode myTone
```

```text
── chars ──
muted dim strong em accent link mark
typo
success warning error info pending bold
alert faint trail
title code mono 1,024 num 42 path +added
-removed visible
 folder  build  done
syntaxKeyword mdLink toolDiffAdded
thinkingXhigh statusLinePath mdCodeBlock
bashMode myTone
── style ──
mmmmm.ddd.ssssss.ee.aaaaaa.llll.kkkk
tttt
ggggggg.wwwwwww.rrrrr.iiii.ppppppp.BBBB
BBBBB.mmmmmmmmmmm
TTTTT.cccc............nnnnnn......IIIIII
XXXXXXXX
.................g
iiiiiiiiiiiii.llllll.IIIIIIIIIIIII
rrrrrrrrrrrrr
wwwwwwww
── legend ──
.  default
m  fg=secondary -- muted
d  fg=disabled -- dim
s  fg=primary bold -- strong
e  italic -- em
a  fg=accent -- accent
l  fg=accent underline -- link
k  bg=faint(accent) -- mark
t  underline -- typo
g  fg=success -- success
w  fg=warning -- warning
r  fg=error -- error
i  fg=info -- info
p  fg=secondary -- pending
B  fg=error bold -- strong and error
T  fg=primary bold -- title
c  fg=warning bg=surface -- code
n  fg=syntax.constant -- num
I  fg=success -- ins
X  fg=error strikethrough -- del
```

```text
Callouts (40x10, 0-based):
1. r0-r1    Tone tokens -- `muted` and `dim` recede; `strong` bold; `em` italic; `accent`; `link` is `accent` underlined; `mark` a tinted fill; `typo` an underline
2. r2-r3    State tokens -- each tone's colour; `pending` is `secondary`, as Tessera has no pending role; tokens combine (`strong error`, `muted path`)
3. r4-r5    Code tokens -- `title` bold; `code` `warning` on `surface` (Markdown inline code); `mono` and a slash-less `path` plain; `num` in `syntax.constant`; `ins`; `del` struck through; `hide` takes no cells, so `visible` follows the space
4. r6-r5    Key tokens -- a keycap: `primary` on `surface` with one padding cell each side; a `+`-joined id draws its keycap glyphs (`ctrl+r` is `⌃R`), and text with spaces draws as written
5. r6       Icon tokens -- a Nerd Font glyph in one cell plus the blank cell that is its gap (the blank is the following space when the next span starts with one); an `icon` span takes the text's role, so the check is `success` only because the span says so
6. r7-r9    Program tokens -- omp theme names draw as the semantic token they map to: `syntaxKeyword` `info`, `mdLink` `link`, `toolDiffAdded` `ins`, `thinkingXhigh` `error`, `bashMode` `warning`; `statusLinePath` is `path`, `mdCodeBlock` `mono`, and the unknown `myTone` is plain
```

### streamed

At 80 columns:

```wireframe 80x1 id=streamed-80
Scanning the project
```

```text
Callouts (80x1, 0-based):
1. r0       Streamed text -- the text as it has grown so far; each update re-wraps the whole text, and nothing marks the end of the stream
```

At 40 columns:

```wireframe 40x1 id=streamed-40
Scanning the project
```

```text
Callouts (40x1, 0-based):
1. r0       Streamed text -- the text as it has grown so far; each update re-wraps the whole text, and nothing marks the end of the stream
```

### streamed-step-1

At 80 columns:

```wireframe 80x1 id=streamed-step-1-80
Scanning the project for symbols
```

```text
Callouts (80x1, 0-based):
1. r0       Streamed text -- the text as it has grown so far; each update re-wraps the whole text, and nothing marks the end of the stream
```

At 40 columns:

```wireframe 40x1 id=streamed-step-1-40
Scanning the project for symbols
```

```text
Callouts (40x1, 0-based):
1. r0       Streamed text -- the text as it has grown so far; each update re-wraps the whole text, and nothing marks the end of the stream
```

### streamed-step-2

At 80 columns:

```wireframe 80x1 id=streamed-step-2-80
Scanning the project for symbols and imports: done.
```

```text
Callouts (80x1, 0-based):
1. r0       Streamed text -- the text as it has grown so far; each update re-wraps the whole text, and nothing marks the end of the stream
```

At 40 columns:

```wireframe 40x2 id=streamed-step-2-40
Scanning the project for symbols and
imports: done.
```

```text
Callouts (40x2, 0-based):
1. r0-r1    Streamed text -- the text as it has grown so far; each update re-wraps the whole text, and nothing marks the end of the stream
```

### preview

At 80 columns:

```wireframe 80x5 id=preview-80
strong em muted dim accent success warning error code del mark
src/views/Text.swift toolTitle
A line of text that is far too long to fit, cut at its middle
Text clamped to two lines. More words follow. More words follow. More words
follow. More words follow. More words follow. More words follow. More words…
```

```text
── chars ──
strong em muted dim accent success warning error code del mark
src/views/Text.swift toolTitle
A line of text that is far too long to fit, cut at its middle
Text clamped to two lines. More words follow. More words follow. More words
follow. More words follow. More words follow. More words follow. More words…
── style ──
ssssssseeemmmmmmddddaaaaaaaggggggggwwwwwwwwrrrrrrcccc.XXX.kkkk
DDDDDDDDDD..........ssssssssss



── legend ──
.  default
m  fg=secondary -- muted
d  fg=disabled -- dim
s  fg=primary bold -- strong
e  italic -- em
a  fg=accent -- accent
k  bg=faint(accent) -- mark
g  fg=success -- success
w  fg=warning -- warning
r  fg=error -- error
c  fg=warning bg=surface -- code
D  fg=secondary -- a path's directories
X  fg=error strikethrough -- del
```

```text
Callouts (80x5, 0-based):
1. r0-r1    Span tokens -- one run per token, wrapped by word; `toolTitle` maps to `strong`
2. r2       `wrap: none`, `truncate: middle` -- both ends kept around `…`
3. r3-r4    `lines: 2` -- clamped, the second row ending in `…`
```

At 40 columns:

```wireframe 40x6 id=preview-40
strong em muted dim accent success
warning error code del mark
src/views/Text.swift toolTitle
A line of text that…, cut at its middle
Text clamped to two lines. More words
follow. More words follow. More words…
```

```text
── chars ──
strong em muted dim accent success
warning error code del mark
src/views/Text.swift toolTitle
A line of text that…, cut at its middle
Text clamped to two lines. More words
follow. More words follow. More words…
── style ──
ssssssseeemmmmmmddddaaaaaaaggggggg
wwwwwwwwrrrrrrcccc.XXX.kkkk
DDDDDDDDDD..........ssssssssss



── legend ──
.  default
m  fg=secondary -- muted
d  fg=disabled -- dim
s  fg=primary bold -- strong
e  italic -- em
a  fg=accent -- accent
k  bg=faint(accent) -- mark
g  fg=success -- success
w  fg=warning -- warning
r  fg=error -- error
c  fg=warning bg=surface -- code
D  fg=secondary -- a path's directories
X  fg=error strikethrough -- del
```

```text
Callouts (40x6, 0-based):
1. r0-r2    Span tokens -- one run per token, wrapped by word; `toolTitle` maps to `strong`
2. r3       `wrap: none`, `truncate: middle` -- both ends kept around `…`
3. r4-r5    `lines: 2` -- clamped, the second row ending in `…`
```
