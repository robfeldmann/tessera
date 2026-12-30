---
kind: view
status: implemented
wire: text
swift: Text
page: Text
group: text-and-marks
milestone: 1
cells: drawn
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

Text in runs that each carry their own style, wrapped or cut to fit, with an optional record of where it came from.

TSP reference: `elements/text.md#text`.

## Drawing

A `text` is a run of spans drawn in the cells of its width. Every other kind that shows words holds one, so the rules below are the ones a `card` head, a `kv` value or a `badge` label inherit.

Each span token draws as one role or attribute. Tokens combine: a span `strong error` is bold `error`, and when two tokens set the colour the tone wins (`ins num` is `success`).

| Token                                 | Colour tiers                                                                          | Monochrome                 |
| ------------------------------------- | ------------------------------------------------------------------------------------- | -------------------------- |
| `muted`                               | `secondary`                                                                           | dim                        |
| `dim`                                 | `disabled`                                                                            | dim                        |
| `strong`                              | `primary`, bold                                                                       | bold                       |
| `em`                                  | italic                                                                                | italic                     |
| `accent`                              | `accent`                                                                              | bold                       |
| `link`                                | `accent`, underlined                                                                  | bold, underlined           |
| `mark`                                | `faint(accent)` fill                                                                  | reverse                    |
| `typo`                                | underlined                                                                            | underlined                 |
| `success`, `warning`, `error`, `info` | the role of that name                                                                 | none: the word says it     |
| `pending`                             | `pending`, magenta (ANSI 5/13)                                                        | none: the word says it     |
| `title`                               | `primary`, bold                                                                       | bold                       |
| `code`                                | `warning` on `surface`, as Markdown inline code                                       | none                       |
| `mono`                                | plain: every cell is mono                                                             | none                       |
| `num`                                 | `syntax.constant`                                                                     | none                       |
| `path`                                | directories through the last `/` in `secondary`, the name plain                       | directories dim            |
| `key`                                 | a keycap: `primary` on `surface`, one padding cell each side, one keycap for the span | no fill; the padding stays |
| `ins`                                 | `success`                                                                             | none                       |
| `del`                                 | `error`, struck through                                                               | struck through             |
| `icon`                                | a Nerd Font glyph and one blank cell, in the text's role                              | as in colour               |
| `hide`                                | nothing: no cells                                                                     | nothing                    |
| a program token                       | its counterpart among the reference's semantic tokens; a fill token draws nothing     | as that token              |
| an unknown token                      | plain                                                                                 | plain                      |

- **Wrapping.** `wrap: word` (the default) ends rows at spaces, splitting inside a word only when the word is too wide for a row by itself; trailing spaces are dropped at each break. `wrap: char` fills each row to the edge and breaks anywhere, dropping a space that would open a row. `wrap: none` gives each of the lines that `\n` divides the text into one row, and cuts what does not fit off its end. A `key` span never breaks inside its keycap. An `icon` span keeps with the word after it when the icon, its gap and that word fit one row, breaking before the icon rather than between the two; when they fit no row the icon ends its row and the word starts the next, whole if it fits and broken by the rule above if not. An icon's own cells stay whole unless the column is narrower than the icon, and the gap is dropped when the icon ends its row, ends the text or comes before a newline.
- **Truncation.** `truncation.mark` `…` (`~` in ASCII) takes the style of the span the cut falls in. `end` keeps the start, `start` keeps the end, `middle` keeps both ends around one mark. These are the wire names; [tokens](../tokens.md#truncation) writes `end` as `tail` and `start` as `head`. In a middle cut a `path` span first gives up directories from its front, whole ones, with `…/` standing for them; only a line still too wide after that loses characters from its middle. With wrapping, `lines: N` keeps N rows and ends the last with `…`, a full last row giving up its last cell for the mark; `lines: 0` is no clamp.
- **Measure.** `measure: prose` caps the line at 80 cells; the view is never wider than its container.
- **Keys.** A `key` span whose text is a `+`-joined id with no spaces draws its keycap glyphs in one keycap: `ctrl+r` is `⌃R`, `shift+enter` is `⇧⏎`. Any other text draws as written inside its keycap. The [kbd](kbd.md) page draws a chord as one keycap per key, as Tern does; a text span keeps Tern's single keycap, so a chord stays one unit that a wrapping line never breaks inside.
- **Icons.** An `icon` span is a Nerd Font glyph and one blank cell, two cells in all: the blank is the gap to the next span, and when that span starts with a space the space is the gap instead ([Nerd Font cells](../tokens.md#nerd-font-cells)). A Unicode or ASCII icon takes its own width, and one space after it is the gap. An icon keeps with the word after it when the two fit a row (the Wrapping rule), and a one-line cut never leaves part of an icon: an icon the cut would split is left out whole. Without a Nerd Font, an icon span whose codepoint is a name in the [icon catalog](../tokens.md#icon-catalog) draws that name's Unicode glyph; any other private-use codepoint draws nothing.
- **Signs with an ASCII form.** `TextSpan(_:ascii:tokens:)` is a sign, such as a status `●`, with the form an ASCII terminal draws in its place, here `*`. Both forms take the same width, so a row lines up alike in both. `Text` and every kind that reads spans draw the ASCII form; a described page, which an app's view is lowered to, keeps none. Like an icon, it is no part of a name.
- **Icons and signs in a name.** The name a kind gives its row, tab, card or table head for a reader and for a script, the label of its described part, is its text without the `icon` spans and the signs with an ASCII form, in every terminal: a row of `● booking-api` whose `●` is such a sign is named `booking-api`. The blanks on both sides of a left-out span become one, or none when there were none, and the name is trimmed at both ends, so a row written as an `icon` span, a space and `checkout-7d9f-8mzp` is named `checkout-7d9f-8mzp`, and `a `, an icon, `b` is `a b`. Blanks elsewhere in a label stay. A label that is only icons and signs has no name: a tab, a table head and a tree row are then named by their ids, and an item or a card has none.
- **Token names.** The names above are the wire's. In Swift `del`, `em`, `ins`, `mono` and `num` are `SpanToken.deleted`, `emphasis`, `inserted`, `monospaced` and `number`, and `wrap: char` is `.wrap(.character)`.
- **A cut alone.** On the wire, `truncate` without `wrap` or `lines` keeps one row. In Swift `truncationMode(_:)` leaves wrapping alone, so that state is `.wrap(.none).truncationMode(_:)`.
- **Program tokens.** The library draws a token it does not know plain. The catalogue draws a program token of the reference as the semantic token that Tern's span map gives it, not the code role of the same name in [tokens](../tokens.md#syntax-roles): `syntaxKeyword` is `info` here, where `syntax.keyword` is `accent`.

Every state below is drawable from a vertical stack of text rows; nothing needs more than text with a foreground, a background and attributes. Two tokens need terminal features the wireframes cannot show: `typo` draws a curly underline in the `error` colour where the terminal supports one, a plain underline elsewhere, and a real link (`href`) needs OSC 8 hyperlinks.

The catalogue's states `linked`, `citations`, `effects` and `preview-cost` have no drawing on this page: a span carries no `href`, `cite` or `fx`, and the view has no `spend`, so the kind cannot show them.

## States

### default

At 80 columns:

```wireframe 80x12 id=default-80
Plain text: one unstyled span, used when spans is absent.
Soft wrap splits at spaces first, but a name bigger than one row is split
cell-wise: abcdefghijklmnopqrstuvwxyz0123456789.
Cell-wise wrap splits anywhere, also inside abcdefghijklmnopqrstuvwxyz0123456789
and paths like src/routes/seeds.ts.
First line, kept on one line.
Second line, also kept whole.
A paragraph of prose is easier to read when its lines stop at a comfortable
length, so this one is set with the prose measure and wraps well before the edge
of a wide pane.
Edited app/src/routes/seeds.ts +12 -3 in two files.
Double-click to open
```

```text
── chars ──
Plain text: one unstyled span, used when spans is absent.
Soft wrap splits at spaces first, but a name bigger than one row is split
cell-wise: abcdefghijklmnopqrstuvwxyz0123456789.
Cell-wise wrap splits anywhere, also inside abcdefghijklmnopqrstuvwxyz0123456789
and paths like src/routes/seeds.ts.
First line, kept on one line.
Second line, also kept whole.
A paragraph of prose is easier to read when its lines stop at a comfortable
length, so this one is set with the prose measure and wraps well before the edge
of a wide pane.
Edited app/src/routes/seeds.ts +12 -3 in two files.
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
1. r0 Unstyled -- a single span in `primary`; word wrap, which is the default
2. r1-r2 Word wrap -- rows end at spaces; a word too wide for any row is split inside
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
Soft wrap splits at spaces first, but a
name bigger than one row is split
cell-wise:
abcdefghijklmnopqrstuvwxyz0123456789.
Cell-wise wrap splits anywhere, also ins
ide abcdefghijklmnopqrstuvwxyz0123456789
and paths like src/routes/seeds.ts.
First line, kept on one line.
Second line, also kept whole.
A paragraph of prose is easier to read
when its lines stop at a comfortable
length, so this one is set with the
prose measure and wraps well before the
edge of a wide pane.
Edited app/src/routes/seeds.ts +12 -3 in
two files.
Double-click to open
```

```text
── chars ──
Plain text: one unstyled span, used when
spans is absent.
Soft wrap splits at spaces first, but a
name bigger than one row is split
cell-wise:
abcdefghijklmnopqrstuvwxyz0123456789.
Cell-wise wrap splits anywhere, also ins
ide abcdefghijklmnopqrstuvwxyz0123456789
and paths like src/routes/seeds.ts.
First line, kept on one line.
Second line, also kept whole.
A paragraph of prose is easier to read
when its lines stop at a comfortable
length, so this one is set with the
prose measure and wraps well before the
edge of a wide pane.
Edited app/src/routes/seeds.ts +12 -3 in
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
1. r0-r1 Unstyled -- a single span in `primary`; word wrap, which is the default
2. r2-r5 Word wrap -- rows end at spaces; a word too wide for any row is split inside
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
path   Edited app/server/src/routes/seeds.ts +12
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
path   Edited app/server/src/routes/seeds.ts +12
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
4. r3       Path, `truncate: middle` -- front directories give way to `…/` first; the middle of the line is cut only if it is still too wide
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
path   Edited …/src/routes/seeds.ts +12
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
path   Edited …/src/routes/seeds.ts +12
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
4. r3       Path, `truncate: middle` -- front directories give way to `…/` first; the middle of the line is cut only if it is still too wide
5. r4-r5    `lines: 2` -- wraps, keeps two rows, and ends the second with `…`; a full last row gives up its last cell for the mark
6. r6-r8    `lines: 0` -- no clamp: every row the words need
7. r9       `wrap: none`, `truncate: end` -- one row, cut at the end
8. r10      `lines: 1`, `truncate: start` -- one row, cut at the start
```

### tokens

The sample's icons are Nerd Font codepoints, so this state is drawn with a Nerd Font.

At 80 columns:

```wireframe 80x7 id=tokens-80
muted dim strong em accent link mark typo
success warning error info pending bold alert faint trail
title code mono 1,024 num 42 path +added -removed visible
 ⌃R   ⇧⏎   F5   Tab to accept
 folder  build  done
syntaxKeyword mdLink toolDiffAdded thinkingXhigh statusLinePath mdCodeBlock
bashMode myTone
```

```text
── chars ──
muted dim strong em accent link mark typo
success warning error info pending bold alert faint trail
title code mono 1,024 num 42 path +added -removed visible
 ⌃R   ⇧⏎   F5   Tab to accept
 folder  build  done
syntaxKeyword mdLink toolDiffAdded thinkingXhigh statusLinePath mdCodeBlock
bashMode myTone
── style ──
mmmmm.ddd.ssssss.ee.aaaaaa.llll.kkkk.tttt
ggggggg.wwwwwww.rrrrr.iiii.ppppppp.BBBBBBBBBB.mmmmmmmmmmm
TTTTT.cccc............nnnnnn......IIIIII.XXXXXXXX........
KKKK.KKKK.KKKK.KKKKKKKKKKKKKKK
.................g.....
iiiiiiiiiiiii.llllll.IIIIIIIIIIIII.rrrrrrrrrrrrr...........................
wwwwwwww.......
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
p  fg=pending -- pending
B  fg=error bold -- strong and error
T  fg=primary bold -- title
c  fg=warning bg=surface -- code
n  fg=syntax.constant -- num
I  fg=success -- ins
X  fg=error strikethrough -- del
K  fg=primary bg=surface -- key
```

The same 80 columns in monochrome (`NO_COLOR`):

```text
── chars ──
muted dim strong em accent link mark typo
success warning error info pending bold alert faint trail
title code mono 1,024 num 42 path +added -removed visible
 ⌃R   ⇧⏎   F5   Tab to accept
 folder  build  done
syntaxKeyword mdLink toolDiffAdded thinkingXhigh statusLinePath mdCodeBlock
bashMode myTone
── style ──
mmmmm.ddd.ssssss.ee.aaaaaa.llll.kkkk.tttt
...................................BBBBBBBBBB.mmmmmmmmmmm
TTTTT....................................XXXXXXXX........
.............................
.......................
..............llllll.......................................................
...............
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
B  bold -- strong and error
T  bold -- title
X  strikethrough -- del
```

```text
Callouts (80x7, 0-based):
1. r0       Tone tokens -- `muted` and `dim` recede; `strong` bold; `em` italic; `accent`; `link` is `accent` underlined; `mark` a tinted fill; `typo` an underline
2. r1       State tokens -- each tone's colour; `pending` is the `pending` role, magenta; tokens combine (`strong error`, `muted path`)
3. r2       Code tokens -- `title` bold; `code` `warning` on `surface` (Markdown inline code); `mono` and a slash-less `path` plain; `num` in `syntax.constant`; `ins`; `del` struck through; `hide` takes no cells, so `visible` follows the space
4. r3       Key tokens -- one keycap for each key span: `primary` on `surface` with one padding cell each side; a `+`-joined id draws its keycap glyphs (`ctrl+r` is `⌃R`, `shift+enter` is `⇧⏎`), and other text draws as written inside its cap
5. r4       Icon tokens -- a Nerd Font glyph and the blank cell that is its gap, two cells in all (the blank is the following space when the next span starts with one); an `icon` span takes the text's role, so the check is `success` only because the span says so
6. r5-r6    Program tokens -- omp theme names draw as the semantic token they map to: `syntaxKeyword` `info` (Tern's span map; `syntax.keyword` is `accent`), `mdLink` `link`, `toolDiffAdded` `ins`, `thinkingXhigh` `error`, `bashMode` `warning`; `statusLinePath` is `path`, `mdCodeBlock` `mono`, and the unknown `myTone` is plain
```

At 40 columns:

```wireframe 40x11 id=tokens-40
muted dim strong em accent link mark
typo
success warning error info pending bold
alert faint trail
title code mono 1,024 num 42 path +added
-removed visible
 ⌃R   ⇧⏎   F5   Tab to accept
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
 ⌃R   ⇧⏎   F5   Tab to accept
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
XXXXXXXX........
KKKK.KKKK.KKKK.KKKKKKKKKKKKKKK
.................g.....
iiiiiiiiiiiii.llllll.IIIIIIIIIIIII
rrrrrrrrrrrrr...........................
wwwwwwww.......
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
p  fg=pending -- pending
B  fg=error bold -- strong and error
T  fg=primary bold -- title
c  fg=warning bg=surface -- code
n  fg=syntax.constant -- num
I  fg=success -- ins
X  fg=error strikethrough -- del
K  fg=primary bg=surface -- key
```

The same 40 columns in monochrome (`NO_COLOR`):

```text
── chars ──
muted dim strong em accent link mark
typo
success warning error info pending bold
alert faint trail
title code mono 1,024 num 42 path +added
-removed visible
 ⌃R   ⇧⏎   F5   Tab to accept
 folder  build  done
syntaxKeyword mdLink toolDiffAdded
thinkingXhigh statusLinePath mdCodeBlock
bashMode myTone
── style ──
mmmmm.ddd.ssssss.ee.aaaaaa.llll.kkkk
tttt
...................................BBBB
BBBBB.mmmmmmmmmmm
TTTTT...................................
XXXXXXXX........
.............................
.......................
..............llllll..............
........................................
...............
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
B  bold -- strong and error
T  bold -- title
X  strikethrough -- del
```

```text
Callouts (40x11, 0-based):
1. r0-r1    Tone tokens -- `muted` and `dim` recede; `strong` bold; `em` italic; `accent`; `link` is `accent` underlined; `mark` a tinted fill; `typo` an underline
2. r2-r3    State tokens -- each tone's colour; `pending` is the `pending` role, magenta; tokens combine (`strong error`, `muted path`)
3. r4-r5    Code tokens -- `title` bold; `code` `warning` on `surface` (Markdown inline code); `mono` and a slash-less `path` plain; `num` in `syntax.constant`; `ins`; `del` struck through; `hide` takes no cells, so `visible` follows the space
4. r6       Key tokens -- one keycap for each key span: `primary` on `surface` with one padding cell each side; a `+`-joined id draws its keycap glyphs (`ctrl+r` is `⌃R`, `shift+enter` is `⇧⏎`), and other text draws as written inside its cap
5. r7       Icon tokens -- a Nerd Font glyph and the blank cell that is its gap, two cells in all; an `icon` span takes the text's role, so the check is `success` only because the span says so
6. r8-r10   Program tokens -- omp theme names draw as the semantic token they map to: `syntaxKeyword` `info` (Tern's span map; `syntax.keyword` is `accent`), `mdLink` `link`, `toolDiffAdded` `ins`, `thinkingXhigh` `error`, `bashMode` `warning`; `statusLinePath` is `path`, `mdCodeBlock` `mono`, and the unknown `myTone` is plain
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
ssssssseeemmmmmmddddaaaaaaaggggggggwwwwwwwwrrrrrrccccXXXXkkkkk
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
A line of text that…t, cut at its middle
Text clamped to two lines. More words
follow. More words follow. More words…
```

```text
── chars ──
strong em muted dim accent success
warning error code del mark
src/views/Text.swift toolTitle
A line of text that…t, cut at its middle
Text clamped to two lines. More words
follow. More words follow. More words…
── style ──
ssssssseeemmmmmmddddaaaaaaaggggggg
wwwwwwwwrrrrrrccccXXXXkkkkk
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
