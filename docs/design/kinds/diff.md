---
kind: view
status: implemented
wire: diff
swift: Diff
page: Text
group: documents
milestone: 5
cells: drawn
described: true
props:
- hunks
- lang
- mode
- path
- text
---

# Diff

What changed between two versions of a file: the lines that went, the lines that came, and a few around them. A changed line is filled from edge to edge, so a change is seen from across the page, and the words that differ are filled more strongly (owner decision, 2026-12-25).

The program owns both versions and what it shows of them. `Diff` sends no events. It takes the focus while its lines are too long for it and do not wrap, and whenever it is `copyable`; it remembers only how far they are moved. It draws no file name: a [card](card.md) or a [section](section.md) round it does.

TSP reference: `elements/text.md#diff`.

## API direction

```swift
Diff(patch)
  .path("draw.py")
  .longLines(.scroll)
  .copyable()
  .diffStyle(.split)
```

| Prop              | Value                        | Meaning                                                                                                                                                                                                                                                                                                                                                                                          |
| ----------------- | ---------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `text`            | `String`                     | A unified diff, or lines that each start with `+`, `-` or a blank. Without a hunk head they count from 1.                                                                                                                                                                                                                                                                                        |
| `hunks`           | list of hunks                | The same, already split: where each hunk starts in both files, and its lines. Used instead of `text`.                                                                                                                                                                                                                                                                                            |
| `path`            | `String`                     | Names the language by its extension.                                                                                                                                                                                                                                                                                                                                                             |
| `lang`            | `String`                     | The language, over the one from `path`.                                                                                                                                                                                                                                                                                                                                                          |
| `mode`            | `unified`, `split` or `auto` | One column, two, or the choice by width, which is the default; in Swift, `diffStyle(_:)` sets it. `unified` is one column and `split` two, at any width; `auto` is two in 112 cells or more. A description without a mode is one column on the wire, so this one states `auto`. The reference asks a setting of the reader's, which starts at one column; `auto` by default is Tessera's choice. |
| `wrap`            | `Bool`                       | Long lines break onto the rows below, which they do unless this is off.                                                                                                                                                                                                                                                                                                                          |
| `scrollsSideways` | `Bool`                       | With `wrap` off, whether a reader can move the long lines; on by default. Off, a long line is cut at the edge and the diff takes neither keys nor a row for the bar.                                                                                                                                                                                                                             |
| `copyable`        | `Bool`                       | A button over the diff puts it on the clipboard as a unified diff: the `text` as given, or one written from the `hunks`. It is off unless the program asks for it (owner decision, 2026-12-25).                                                                                                                                                                                                  |

`wrap`, `scrollsSideways` and `copyable` are Tessera's, as on [Code](code.md): the reference's diff has none of them.

## Anatomy

- **Gutter.** As in [Code](code.md#anatomy), with one number for each line: the old one on a line that went, the new one on any other. The sign takes the separator's cell: `-` in `error`, `+` in `success`, and `│` in `border` on a line that did not change. The number of a changed line has its sign's colour.
- **Line.** The text without its sign, in the `syntax.*` roles of the installed [highlighter](code.md#syntax-highlighter-hook).
- **Changed line.** A line that went is filled with `faint(error)`, one that came with `faint(success)` (in [fewer colours](#degradation), otherwise), from its number to the end of its column, on every row it wraps to, however short or empty it is and however far it is moved.
- **Changed words.** In a line that went and the line that took its place, the words that differ are filled with the solid `error` or `success`, under a bold label in the contrasting colour. A pair that shares less than half is taken as rewritten, and no word is filled. The share is counted in words and single punctuation marks, blanks left out: those both lines have in the same order, against all of the longer line. In [two tries](#two-tries) the old and new line 9 share 7 of 8, and are filled; the old and new line 23 share 6 of 14, and are not. A pair with a line of more than 1,000 bytes has no word filled, and where two long lines differ in many places, all from the first difference to the last is filled.
- **Pairs.** Where lines went and others came in their place, the first is paired with the first, the second with the second, and so on. Those left over on the longer side have no partner, and none of their words are filled.
- **Gap.** Between two hunks, one row in `secondary`: `…`, how many lines are not shown, and the function the next hunk is in, when the diff names it. The lines are not in the diff, so the row does not open. When the diff does not say how many there are, the row is `…` and the function. A name too long for the row ends in `…`. Nothing stands above the first hunk: its numbers say where it starts, and the function it names is not drawn.
- **Other lines of a patch.** The header lines, from `diff --git` to `+++`, are not drawn; where they begin a second file, a gap row says its path. Where a file was renamed or copied, a gap row says so, `… Renamed draw.py → map.py`, in place of its path and above its lines, if it has any. A file that differs but has no lines to show is a row that says `Binary files differ`. `\ No newline at end of file` is a row in `secondary` under the line it speaks of, without the backslash. In the diff of a merge, where a line has a sign for each parent, a line that any parent lacks is one that came, and a line that is gone from any parent is one that went; the old numbers are those of the first parent, and a line that went from another parent only has none.
- **Two columns.** The old file on the left, the new one on the right, each with its own gutter, and `│` in `border` between them, with a blank cell after it. The two lines of a pair stand beside each other; a line with no partner has blank cells beside it, and the shorter of a wrapped pair keeps its fill under the longer one's further rows. A gap or a file row runs across both, unfilled. A patch whose lines all came, or all went, is one column. Under `split` a column narrower than its gutter is cut at its edge.
- **Long lines** wrap in their column, as [Code](code.md#wrapped)'s do with `wrap` on, with the sign on the first row only and the fill on every row. Nothing is cut, since the end of a line may be all that changed. With `wrap` off each line is one row, and a bar under the rows moves them sideways, as [Code](code.md#anatomy) does; in two columns both move together, to the end of the longest line of either.

> Wrap exception (rule 1): lines break after a blank, a comma or a closing bracket, not only at words, so a wrapped line of code keeps its parts together.
>
> An exception to the guide, which tints [the mark and leaves its row alone](../guide.md#colour-only-for-meaning): a changed line is filled whole, so where the changes are is seen before they are read (owner decision, 2026-12-25).

## States

### two tries

Noor's first `draw.py` against her second. The lamp now fades in 8 steps, and a harbour with no lamp no longer stops it. The old line 23 and the `if` that took its place share too little, so none of their words are filled.

```wireframe 80x12 id=tries-80
 8 │ def lamp(colour):
 9 -     for step in range(5):
10 -         glow(colour, 5 - step)
 9 +     for step in range(8):
10 +         glow(colour, 8 - step)
 …   10 unchanged lines · main()
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 -         lamp(harbour["lamp"]["colour"])
23 +         if harbour["lamp"]:
24 +             lamp(harbour["lamp"]["colour"])
25 │         water(harbour["tide"])
```

```text
── chars ──
 8 │ def lamp(colour):
 9 -     for step in range(5):
10 -         glow(colour, 5 - step)
 9 +     for step in range(8):
10 +         glow(colour, 8 - step)
 …   10 unchanged lines · main()
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 -         lamp(harbour["lamp"]["colour"])
23 +         if harbour["lamp"]:
24 +             lamp(harbour["lamp"]["colour"])
25 │         water(harbour["tide"])
── style ──
AAAB.CCC.DDDDEFFFFFFEE
GGGGHHHHHIIIHJJJJHIIHKKKKKLMLLHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHH
GGGGHHHHHHHHHKKKKLJJJJJJLHMHLHJJJJLHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHH
NNNNOOOOOPPPOQQQQOPPORRRRRSTSSOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOO
NNNNOOOOOOOOORRRRSQQQQQQSOTOSOQQQQSOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOO
.A...AAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAB.....CCC.FFFFFFF.CC.FFFFFFFFE
AAAB.........DDDEFFFFFFFEUUUUUUUUUEE
GGGGHHHHHHHHHKKKKLJJJJJJJLVVVVVVLLVVVVVVVVLLHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHH
NNNNOOOOOOOOOPPOQQQQQQQSWWWWWWSSOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOO
NNNNOOOOOOOOOOOOORRRRSQQQQQQQSWWWWWWSSWWWWWWWWSSOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOO
AAAB.........DDDDDEFFFFFFFEUUUUUUEE
── legend ──
.  default
A  fg=secondary
B  fg=border
C  fg=syntax.keyword
D  fg=syntax.function
E  fg=syntax.punctuation
F  fg=syntax.plain
G  fg=error bg=faint(error)
H  bg=faint(error)
I  fg=syntax.keyword bg=faint(error)
J  fg=syntax.plain bg=faint(error)
K  fg=syntax.function bg=faint(error)
L  fg=primary bg=faint(error)
M  fg=contrast bg=error bold
N  fg=success bg=faint(success)
O  bg=faint(success)
P  fg=syntax.keyword bg=faint(success)
Q  fg=syntax.plain bg=faint(success)
R  fg=syntax.function bg=faint(success)
S  fg=primary bg=faint(success)
T  fg=contrast bg=success bold
U  fg=syntax.string
V  fg=syntax.string bg=faint(error)
W  fg=syntax.string bg=faint(success)
```

```text
Callouts (80x12, 0-based):
1. r0-r11 c0-c1                    Numbers -- old on `-` lines, new on all others
2. r1-r4 c3                        Signs -- `-` in `error`, `+` in `success`, where other lines have `│`
3. r1 c27, r2 c26, r3 c27, r4 c26  Changed words -- the step count, filled more strongly in both lines
4. r1-r4, r8-r10                   Changed lines -- filled to the edge
5. r5                              Gap -- 10 lines the diff leaves out, before the hunk in `main()`
6. r11 c0-c1                       Number 25 -- line 24 of the old file; an unchanged line shows its new number
```

```wireframe 40x14 id=tries-40
 8 │ def lamp(colour):
 9 -     for step in range(5):
10 -         glow(colour, 5 - step)
 9 +     for step in range(8):
10 +         glow(colour, 8 - step)
 …   10 unchanged lines · main()
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 -         lamp(harbour["lamp"]
               ["colour"])
23 +         if harbour["lamp"]:
24 +             lamp(harbour["lamp"]
                   ["colour"])
25 │         water(harbour["tide"])
```

```text
── chars ──
 8 │ def lamp(colour):
 9 -     for step in range(5):
10 -         glow(colour, 5 - step)
 9 +     for step in range(8):
10 +         glow(colour, 8 - step)
 …   10 unchanged lines · main()
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 -         lamp(harbour["lamp"]
               ["colour"])
23 +         if harbour["lamp"]:
24 +             lamp(harbour["lamp"]
                   ["colour"])
25 │         water(harbour["tide"])
── style ──
AAAB.CCC.DDDDEFFFFFFEE
GGGGHHHHHIIIHJJJJHIIHKKKKKLMLLHHHHHHHHHH
GGGGHHHHHHHHHKKKKLJJJJJJLHMHLHJJJJLHHHHH
NNNNOOOOOPPPOQQQQOPPORRRRRSTSSOOOOOOOOOO
NNNNOOOOOOOOORRRRSQQQQQQSOTOSOQQQQSOOOOO
.A...AAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAB.....CCC.FFFFFFF.CC.FFFFFFFFE
AAAB.........DDDEFFFFFFFEUUUUUUUUUEE
GGGGHHHHHHHHHKKKKLJJJJJJJLVVVVVVLHHHHHHH
GGGHHHHHHHHHHHHLVVVVVVVVLLHHHHHHHHHHHHHH
NNNNOOOOOOOOOPPOQQQQQQQSWWWWWWSSOOOOOOOO
NNNNOOOOOOOOOOOOORRRRSQQQQQQQSWWWWWWSOOO
NNNOOOOOOOOOOOOOOOOSWWWWWWWWSSOOOOOOOOOO
AAAB.........DDDDDEFFFFFFFEUUUUUUEE
── legend ──
.  default
A  fg=secondary
B  fg=border
C  fg=syntax.keyword
D  fg=syntax.function
E  fg=syntax.punctuation
F  fg=syntax.plain
G  fg=error bg=faint(error)
H  bg=faint(error)
I  fg=syntax.keyword bg=faint(error)
J  fg=syntax.plain bg=faint(error)
K  fg=syntax.function bg=faint(error)
L  fg=primary bg=faint(error)
M  fg=contrast bg=error bold
N  fg=success bg=faint(success)
O  bg=faint(success)
P  fg=syntax.keyword bg=faint(success)
Q  fg=syntax.plain bg=faint(success)
R  fg=syntax.function bg=faint(success)
S  fg=primary bg=faint(success)
T  fg=contrast bg=success bold
U  fg=syntax.string
V  fg=syntax.string bg=faint(error)
W  fg=syntax.string bg=faint(success)
```

```text
Callouts (40x14, 0-based):
1. r8-r9    Wrapped line -- the fill on both rows, the number and the sign on the first
2. r11-r12  Wrapped line -- its second row starts two cells in from its own start
```

```wireframe 40x14 id=tries-ascii-40
 8 | def lamp(colour):
 9 -     for step in range(5):
10 -         glow(colour, 5 - step)
 9 +     for step in range(8):
10 +         glow(colour, 8 - step)
 ~   10 unchanged lines - main()
21 |     for harbour in harbours:
22 |         sky(harbour["weather"])
23 -         lamp(harbour["lamp"]
               ["colour"])
23 +         if harbour["lamp"]:
24 +             lamp(harbour["lamp"]
                   ["colour"])
25 |         water(harbour["tide"])
```

```text
── chars ──
 8 | def lamp(colour):
 9 -     for step in range(5):
10 -         glow(colour, 5 - step)
 9 +     for step in range(8):
10 +         glow(colour, 8 - step)
 ~   10 unchanged lines - main()
21 |     for harbour in harbours:
22 |         sky(harbour["weather"])
23 -         lamp(harbour["lamp"]
               ["colour"])
23 +         if harbour["lamp"]:
24 +             lamp(harbour["lamp"]
                   ["colour"])
25 |         water(harbour["tide"])
── style ──
AAAB.CCC.DDDDEFFFFFFEE
GGGGHHHHHIIIHJJJJHIIHKKKKKLMLLHHHHHHHHHH
GGGGHHHHHHHHHKKKKLJJJJJJLHMHLHJJJJLHHHHH
NNNNOOOOOPPPOQQQQOPPORRRRRSTSSOOOOOOOOOO
NNNNOOOOOOOOORRRRSQQQQQQSOTOSOQQQQSOOOOO
.A...AAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAB.....CCC.FFFFFFF.CC.FFFFFFFFE
AAAB.........DDDEFFFFFFFEUUUUUUUUUEE
GGGGHHHHHHHHHKKKKLJJJJJJJLVVVVVVLHHHHHHH
GGGHHHHHHHHHHHHLVVVVVVVVLLHHHHHHHHHHHHHH
NNNNOOOOOOOOOPPOQQQQQQQSWWWWWWSSOOOOOOOO
NNNNOOOOOOOOOOOOORRRRSQQQQQQQSWWWWWWSOOO
NNNOOOOOOOOOOOOOOOOSWWWWWWWWSSOOOOOOOOOO
AAAB.........DDDDDEFFFFFFFEUUUUUUEE
── legend ──
.  default
A  fg=secondary
B  fg=border
C  fg=syntax.keyword
D  fg=syntax.function
E  fg=syntax.punctuation
F  fg=syntax.plain
G  fg=error bg=faint(error)
H  bg=faint(error)
I  fg=syntax.keyword bg=faint(error)
J  fg=syntax.plain bg=faint(error)
K  fg=syntax.function bg=faint(error)
L  fg=primary bg=faint(error)
M  fg=contrast bg=error bold
N  fg=success bg=faint(success)
O  bg=faint(success)
P  fg=syntax.keyword bg=faint(success)
Q  fg=syntax.plain bg=faint(success)
R  fg=syntax.function bg=faint(success)
S  fg=primary bg=faint(success)
T  fg=contrast bg=success bold
U  fg=syntax.string
V  fg=syntax.string bg=faint(error)
W  fg=syntax.string bg=faint(success)
```

```text
Callouts (40x14, 0-based):
1. r0  ASCII separator -- `|`
2. r5  ASCII gap -- `~`, and `-` before the function
```

Without colour the signs say what each line is; signs and numbers of changed lines are bold, and changed words are bold and in reverse video.

```wireframe 40x14 id=tries-mono-40
 8 │ def lamp(colour):
 9 -     for step in range(5):
10 -         glow(colour, 5 - step)
 9 +     for step in range(8):
10 +         glow(colour, 8 - step)
 …   10 unchanged lines · main()
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 -         lamp(harbour["lamp"]
               ["colour"])
23 +         if harbour["lamp"]:
24 +             lamp(harbour["lamp"]
                   ["colour"])
25 │         water(harbour["tide"])
```

```text
── chars ──
 8 │ def lamp(colour):
 9 -     for step in range(5):
10 -         glow(colour, 5 - step)
 9 +     for step in range(8):
10 +         glow(colour, 8 - step)
 …   10 unchanged lines · main()
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 -         lamp(harbour["lamp"]
               ["colour"])
23 +         if harbour["lamp"]:
24 +             lamp(harbour["lamp"]
                   ["colour"])
25 │         water(harbour["tide"])
── style ──
AAAA.........A......AA
BBBB......................ACAA
BBBB.............A......A.C.A.....A
BBBB......................ACAA
BBBB.............A......A.C.A.....A
.A...AAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAA............................A
AAAA............A.......A.........AA
BBBB.............A.......A......A
BBB............A........AA
BBBB...................A......AA
BBBB.................A.......A......A
BBB................A........AA
AAAA..............A.......A......AA
── legend ──
.  default
A  dim
B  bold
C  bold reverse
```

### two columns

The same change with `mode` at `split`, at 80 and at 100 columns. Narrower blocks have two columns too, with longer lines wrapped further. The width of the numbers is the same on both sides, that of the widest.

```wireframe 80x11 id=split-80
 8 │ def lamp(colour):                 │  8 │ def lamp(colour):
 9 -     for step in range(5):         │  9 +     for step in range(8):
10 -         glow(colour, 5 - step)    │ 10 +         glow(colour, 8 - step)
 …   10 unchanged lines · main()
21 │     for harbour in harbours:      │ 21 │     for harbour in harbours:
22 │         sky(harbour["weather"])   │ 22 │         sky(harbour["weather"])
23 -         lamp(harbour["lamp"]      │ 23 +         if harbour["lamp"]:
               ["colour"])             │
                                       │ 24 +             lamp(harbour["lamp"]
                                       │                    ["colour"])
24 │         water(harbour["tide"])    │ 25 │         water(harbour["tide"])
```

```text
── chars ──
 8 │ def lamp(colour):                 │  8 │ def lamp(colour):
 9 -     for step in range(5):         │  9 +     for step in range(8):
10 -         glow(colour, 5 - step)    │ 10 +         glow(colour, 8 - step)
 …   10 unchanged lines · main()
21 │     for harbour in harbours:      │ 21 │     for harbour in harbours:
22 │         sky(harbour["weather"])   │ 22 │         sky(harbour["weather"])
23 -         lamp(harbour["lamp"]      │ 23 +         if harbour["lamp"]:
               ["colour"])             │
                                       │ 24 +             lamp(harbour["lamp"]
                                       │                    ["colour"])
24 │         water(harbour["tide"])    │ 25 │         water(harbour["tide"])
── style ──
AAAB.CCC.DDDDEFFFFFFEE.................B.AAAB.CCC.DDDDEFFFFFFEE
GGGGHHHHHIIIHJJJJHIIHKKKKKLMLLHHHHHHHHHBNOOOONNNNNPPPNQQQQNPPNRRRRRSTSSNNNNNNNNN
GGGGHHHHHHHHHKKKKLJJJJJJLHMHLHJJJJLHHHHBNOOOONNNNNNNNNRRRRSQQQQQQSNTNSNQQQQSNNNN
.A...AAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAB.....CCC.FFFFFFF.CC.FFFFFFFFE......B.AAAB.....CCC.FFFFFFF.CC.FFFFFFFFE
AAAB.........DDDEFFFFFFFEUUUUUUUUUEE...B.AAAB.........DDDEFFFFFFFEUUUUUUUUUEE
GGGGHHHHHHHHHKKKKLJJJJJJJLVVVVVVLHHHHHHBNOOOONNNNNNNNNPPNQQQQQQQSWWWWWWSSNNNNNNN
GGGHHHHHHHHHHHHLVVVVVVVVLLHHHHHHHHHHHHHBNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNNN
.......................................BNOOOONNNNNNNNNNNNNRRRRSQQQQQQQSWWWWWWSNN
.......................................BNOOONNNNNNNNNNNNNNNNSWWWWWWWWSSNNNNNNNNN
AAAB.........DDDDDEFFFFFFFEUUUUUUEE....B.AAAB.........DDDDDEFFFFFFFEUUUUUUEE
── legend ──
.  default
A  fg=secondary
B  fg=border
C  fg=syntax.keyword
D  fg=syntax.function
E  fg=syntax.punctuation
F  fg=syntax.plain
G  fg=error bg=faint(error)
H  bg=faint(error)
I  fg=syntax.keyword bg=faint(error)
J  fg=syntax.plain bg=faint(error)
K  fg=syntax.function bg=faint(error)
L  fg=primary bg=faint(error)
M  fg=contrast bg=error bold
N  bg=faint(success)
O  fg=success bg=faint(success)
P  fg=syntax.keyword bg=faint(success)
Q  fg=syntax.plain bg=faint(success)
R  fg=syntax.function bg=faint(success)
S  fg=primary bg=faint(success)
T  fg=contrast bg=success bold
U  fg=syntax.string
V  fg=syntax.string bg=faint(error)
W  fg=syntax.string bg=faint(success)
```

```wireframe 100x9 id=split-100
 8 │ def lamp(colour):                           │  8 │ def lamp(colour):
 9 -     for step in range(5):                   │  9 +     for step in range(8):
10 -         glow(colour, 5 - step)              │ 10 +         glow(colour, 8 - step)
 …   10 unchanged lines · main()
21 │     for harbour in harbours:                │ 21 │     for harbour in harbours:
22 │         sky(harbour["weather"])             │ 22 │         sky(harbour["weather"])
23 -         lamp(harbour["lamp"]["colour"])     │ 23 +         if harbour["lamp"]:
                                                 │ 24 +             lamp(harbour["lamp"]["colour"])
24 │         water(harbour["tide"])              │ 25 │         water(harbour["tide"])
```

```text
── chars ──
 8 │ def lamp(colour):                           │  8 │ def lamp(colour):
 9 -     for step in range(5):                   │  9 +     for step in range(8):
10 -         glow(colour, 5 - step)              │ 10 +         glow(colour, 8 - step)
 …   10 unchanged lines · main()
21 │     for harbour in harbours:                │ 21 │     for harbour in harbours:
22 │         sky(harbour["weather"])             │ 22 │         sky(harbour["weather"])
23 -         lamp(harbour["lamp"]["colour"])     │ 23 +         if harbour["lamp"]:
                                                 │ 24 +             lamp(harbour["lamp"]["colour"])
24 │         water(harbour["tide"])              │ 25 │         water(harbour["tide"])
── style ──
AAAB.CCC.DDDDEFFFFFFEE...........................B.AAAB.CCC.DDDDEFFFFFFEE
GGGGHHHHHIIIHJJJJHIIHKKKKKLMLLHHHHHHHHHHHHHHHHHHHBNOOOONNNNNPPPNQQQQNPPNRRRRRSTSSNNNNNNNNNNNNNNNNNNN
GGGGHHHHHHHHHKKKKLJJJJJJLHMHLHJJJJLHHHHHHHHHHHHHHBNOOOONNNNNNNNNRRRRSQQQQQQSNTNSNQQQQSNNNNNNNNNNNNNN
.A...AAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAB.....CCC.FFFFFFF.CC.FFFFFFFFE................B.AAAB.....CCC.FFFFFFF.CC.FFFFFFFFE
AAAB.........DDDEFFFFFFFEUUUUUUUUUEE.............B.AAAB.........DDDEFFFFFFFEUUUUUUUUUEE
GGGGHHHHHHHHHKKKKLJJJJJJJLVVVVVVLLVVVVVVVVLLHHHHHBNOOOONNNNNNNNNPPNQQQQQQQSWWWWWWSSNNNNNNNNNNNNNNNNN
.................................................BNOOOONNNNNNNNNNNNNRRRRSQQQQQQQSWWWWWWSSWWWWWWWWSSN
AAAB.........DDDDDEFFFFFFFEUUUUUUEE..............B.AAAB.........DDDDDEFFFFFFFEUUUUUUEE
── legend ──
.  default
A  fg=secondary
B  fg=border
C  fg=syntax.keyword
D  fg=syntax.function
E  fg=syntax.punctuation
F  fg=syntax.plain
G  fg=error bg=faint(error)
H  bg=faint(error)
I  fg=syntax.keyword bg=faint(error)
J  fg=syntax.plain bg=faint(error)
K  fg=syntax.function bg=faint(error)
L  fg=primary bg=faint(error)
M  fg=contrast bg=error bold
N  bg=faint(success)
O  fg=success bg=faint(success)
P  fg=syntax.keyword bg=faint(success)
Q  fg=syntax.plain bg=faint(success)
R  fg=syntax.function bg=faint(success)
S  fg=primary bg=faint(success)
T  fg=contrast bg=success bold
U  fg=syntax.string
V  fg=syntax.string bg=faint(error)
W  fg=syntax.string bg=faint(success)
```

```text
Callouts (100x9, 0-based):
1. r0-r8 c0-c48  Old file -- its own numbers, its fill to the divider
2. r0-r8 c49     Divider -- `│` in `border`; the gap row runs across
3. r7 c0-c48     No partner -- the line that came has blank cells beside it
```

### lines that do not wrap

With `wrap` off each line is one row. The diff takes the focus while a line is too long for it, and the bar under the rows says where the columns in view stand. The fill runs to the edge of what is in view, wherever the lines are moved.

```wireframe 40x8 id=unwrapped-40
1 │ import json
2 - SKY = "grey"
2 + SKY = "clear"
3 +
4 │ def sky(weather):
4 -     print("The sky over the harbour
5 +     print("The sky over the harbour
    🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋───────────────────
```

```text
── chars ──
1 │ import json
2 - SKY = "grey"
2 + SKY = "clear"
3 +
4 │ def sky(weather):
4 -     print("The sky over the harbour
5 +     print("The sky over the harbour
    🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋───────────────────
── style ──
AAB.CCCCCC.DDDD
EEEFGGGFHFIJJJJIFFFFFFFFFFFFFFFFFFFFFFFF
KKKLMMMLNLOPPPPPOLLLLLLLLLLLLLLLLLLLLLLL
KKKLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
AAB.CCC.QQQRDDDDDDDRR
EEEFFFFFSSSSSHIIIIIIIIIIIIIIIIIIIIIIIIII
KKKLLLLLTTTTTNOOOOOOOOOOOOOOOOOOOOOOOOOO
....UUUUUUUUUUUUUUUUUVVVVVVVVVVVVVVVVVVV
── legend ──
.  default
A  fg=secondary
B  fg=border
C  fg=syntax.keyword
D  fg=syntax.plain
E  fg=error bg=faint(error)
F  bg=faint(error)
G  fg=syntax.plain bg=faint(error)
H  fg=primary bg=faint(error)
I  fg=syntax.string bg=faint(error)
J  fg=contrast bg=error bold
K  fg=success bg=faint(success)
L  bg=faint(success)
M  fg=syntax.plain bg=faint(success)
N  fg=primary bg=faint(success)
O  fg=syntax.string bg=faint(success)
P  fg=contrast bg=success bold
Q  fg=syntax.function
R  fg=syntax.punctuation
S  fg=syntax.function bg=faint(error)
T  fg=syntax.function bg=faint(success)
U  fg=accent
V  fg=focus bold
```

Moved 12 columns:

```wireframe 40x8 id=scrolled-40
1 │
2 -
2 + "
3 +
4 │ her):
4 - he sky over the harbour is", weather
5 + he sky over the harbour is", weather
    ──────🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋─────────────
```

```text
── chars ──
1 │
2 -
2 + "
3 +
4 │ her):
4 - he sky over the harbour is", weather
5 + he sky over the harbour is", weather
    ──────🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋─────────────
── style ──
AAB
CCCDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
EEEFGFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF
EEEFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF
AAB.HHHII
CCCDJJJJJJJJJJJJJJJJJJJJJJJJJJJKDLLLLLLL
EEEFGGGGGGGGGGGGGGGGGGGGGGGGGGGMFNNNNNNN
....OOOOOOPPPPPPPPPPPPPPPPPOOOOOOOOOOOOO
── legend ──
.  default
A  fg=secondary
B  fg=border
C  fg=error bg=faint(error)
D  bg=faint(error)
E  fg=success bg=faint(success)
F  bg=faint(success)
G  fg=syntax.string bg=faint(success)
H  fg=syntax.plain
I  fg=syntax.punctuation
J  fg=syntax.string bg=faint(error)
K  fg=primary bg=faint(error)
L  fg=syntax.plain bg=faint(error)
M  fg=primary bg=faint(success)
N  fg=syntax.plain bg=faint(success)
O  fg=focus bold
P  fg=accent
```

In two columns both sides move together:

```wireframe 80x6 id=split-unwrapped-80
1 │ import json                        │ 1 │ import json
2 - SKY = "grey"                       │ 2 + SKY = "clear"
                                       │ 3 +
3 │ def sky(weather):                  │ 4 │ def sky(weather):
4 -     print("The sky over the harbou │ 5 +     print("The sky over the harbou
    🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋─────────────────── │     🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋───────────────────
```

```text
── chars ──
1 │ import json                        │ 1 │ import json
2 - SKY = "grey"                       │ 2 + SKY = "clear"
                                       │ 3 +
3 │ def sky(weather):                  │ 4 │ def sky(weather):
4 -     print("The sky over the harbou │ 5 +     print("The sky over the harbou
    🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋─────────────────── │     🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋───────────────────
── style ──
AAB.CCCCCC.DDDD........................B.AAB.CCCCCC.DDDD
EEEFGGGFHFIJJJJIFFFFFFFFFFFFFFFFFFFFFFFBKLLLKMMMKNKOPPPPPOKKKKKKKKKKKKKKKKKKKKKK
.......................................BKLLLKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKK
AAB.CCC.QQQRDDDDDDDRR..................B.AAB.CCC.QQQRDDDDDDDRR
EEEFFFFFSSSSSHIIIIIIIIIIIIIIIIIIIIIIIIFBKLLLKKKKKTTTTTNOOOOOOOOOOOOOOOOOOOOOOOOK
....UUUUUUUUUUUUUUUVVVVVVVVVVVVVVVVVVV.B.....UUUUUUUUUUUUUUUVVVVVVVVVVVVVVVVVVV
── legend ──
.  default
A  fg=secondary
B  fg=border
C  fg=syntax.keyword
D  fg=syntax.plain
E  fg=error bg=faint(error)
F  bg=faint(error)
G  fg=syntax.plain bg=faint(error)
H  fg=primary bg=faint(error)
I  fg=syntax.string bg=faint(error)
J  fg=contrast bg=error bold
K  bg=faint(success)
L  fg=success bg=faint(success)
M  fg=syntax.plain bg=faint(success)
N  fg=primary bg=faint(success)
O  fg=syntax.string bg=faint(success)
P  fg=contrast bg=success bold
Q  fg=syntax.function
R  fg=syntax.punctuation
S  fg=syntax.function bg=faint(error)
T  fg=syntax.function bg=faint(success)
U  fg=accent
V  fg=focus bold
```

```wireframe 80x6 id=split-scrolled-80
1 │                                    │ 1 │
2 -                                    │ 2 + "
                                       │ 3 +
3 │ her):                              │ 4 │ her):
4 - he sky over the harbour is", weath │ 5 + he sky over the harbour is", weath
    ─────🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋────────────── │     ─────🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋──────────────
```

```text
── chars ──
1 │                                    │ 1 │
2 -                                    │ 2 + "
                                       │ 3 +
3 │ her):                              │ 4 │ her):
4 - he sky over the harbour is", weath │ 5 + he sky over the harbour is", weath
    ─────🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋────────────── │     ─────🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋──────────────
── style ──
AAB....................................B.AAB
CCCDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDBEFFFEGEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEE
.......................................BEFFFEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEE
AAB.HHHII..............................B.AAB.HHHII
CCCDJJJJJJJJJJJJJJJJJJJJJJJJJJJKDLLLLLDBEFFFEGGGGGGGGGGGGGGGGGGGGGGGGGGGMENNNNNE
....OOOOOPPPPPPPPPPPPPPPOOOOOOOOOOOOOO.B.....OOOOOPPPPPPPPPPPPPPPOOOOOOOOOOOOOO
── legend ──
.  default
A  fg=secondary
B  fg=border
C  fg=error bg=faint(error)
D  bg=faint(error)
E  bg=faint(success)
F  fg=success bg=faint(success)
G  fg=syntax.string bg=faint(success)
H  fg=syntax.plain
I  fg=syntax.punctuation
J  fg=syntax.string bg=faint(error)
K  fg=primary bg=faint(error)
L  fg=syntax.plain bg=faint(error)
M  fg=primary bg=faint(success)
N  fg=syntax.plain bg=faint(success)
O  fg=focus bold
P  fg=accent
```

### all new

A file that was not there before is all `+`, in one column whatever the mode; one that was deleted is all `-`. Four lines need one digit, so the gutter is a cell narrower than above.

```wireframe 80x4 id=new-80
1 + import json
2 +
3 + def sky(weather):
4 +     clear() if weather == "clear" else clouds()
```

```text
── chars ──
1 + import json
2 +
3 + def sky(weather):
4 +     clear() if weather == "clear" else clouds()
── style ──
AAABCCCCCCBDDDDBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
AAABBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
AAABCCCBEEEFDDDDDDDFFBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
AAABBBBBEEEEEFFBCCBDDDDDDDBFFBGGGGGGGBDDDDBEEEEEEFFBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
── legend ──
.  default
A  fg=success bg=faint(success)
B  bg=faint(success)
C  fg=syntax.keyword bg=faint(success)
D  fg=syntax.plain bg=faint(success)
E  fg=syntax.function bg=faint(success)
F  fg=primary bg=faint(success)
G  fg=syntax.string bg=faint(success)
```

### renamed

A file given another name says so in a row above its lines.

```wireframe 80x4 id=renamed-80
 …   Renamed tide.py → water.py
10 │ def water(tide):
11 -     print("~" * tide)
11 +     print("-" * tide)
```

```text
── chars ──
 …   Renamed tide.py → water.py
10 │ def water(tide):
11 -     print("~" * tide)
11 +     print("-" * tide)
── style ──
.A...AAAAAAAAAAAAAAAAAAAAAAAAAA
AAAB.CCC.DDDDDEFFFFEE
GGGGHHHHHIIIIIJKLKHJHMMMMJHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHH
NNNNOOOOOPPPPPQRSROQOTTTTQOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOO
── legend ──
.  default
A  fg=secondary
B  fg=border
C  fg=syntax.keyword
D  fg=syntax.function
E  fg=syntax.punctuation
F  fg=syntax.plain
G  fg=error bg=faint(error)
H  bg=faint(error)
I  fg=syntax.function bg=faint(error)
J  fg=primary bg=faint(error)
K  fg=syntax.string bg=faint(error)
L  fg=contrast bg=error bold
M  fg=syntax.plain bg=faint(error)
N  fg=success bg=faint(success)
O  bg=faint(success)
P  fg=syntax.function bg=faint(success)
Q  fg=primary bg=faint(success)
R  fg=syntax.string bg=faint(success)
S  fg=contrast bg=success bold
T  fg=syntax.plain bg=faint(success)
```

### a copy button

With `copyable` a reader can take the whole patch, without numbers, fills or wrapping. `Copy` is a small [button](button.md) with its key, `c`, and answers a press or the key wherever the focus is. After a copy it reads `▐✔ Copied  c▌` for two seconds, which says that the text was sent to the terminal, not that the clipboard holds it, as [Button](button.md) says. In a diff too narrow for the word, the button shows the check mark alone, as wide as it was, so at rest the longer word costs nothing. Should the patch change before the two seconds are up, the button reads `Copy` again. While it does, a key legend that lists `c` reads `c copied`; in a row without the two cells that takes, `copied` stands where `c copy` did, so that no other entry moves, and a row that does not list `c` stays as it is. The word ends with the button's, also while the diff is scrolled out of sight.

A `copyable` diff is a focus stop, so `c` copies the diff that has the focus. The button of the diff that has the focus is drawn as the focus, a `solid(focus)` chip. Enter and Space press it only as a last resort: every `keyBinding` and every other view that uses them come first, so a default `Apply` button beside the diff keeps Enter. A held key copies only when its press did, where the terminal [tells a repeat from a press](../../spec/phase-4/slice-04-focus-and-key-routing.md#event-routing-normative). A program that reads them in `apply` gets them only while no such diff has the focus. The key legend lists `c` on the diff only while its button is scrolled out of sight.

While the button is scrolled out of sight, the first column of the rows in sight takes the fill of the focus, in place of the line's own, and Enter and Space do nothing there; `c` still copies. A diff without the button takes the focus only where its lines can be moved, and marks the same column once its bar is out of sight. A bar in sight shows the focus itself, so the column is left alone.

A press on a line gives the diff the focus and leaves scroll views where they are, though the diff shows only in part: it would otherwise go to its first row and take the pressed line from under the pointer. Tab brings it into view.

```wireframe 80x4 id=copy-80
                                                                       ▐Copy  c▌
10 │ def water(tide):
11 -     print("~" * tide)
11 +     print("-" * tide)
```

```text
── chars ──
                                                                       ▐Copy  c▌
10 │ def water(tide):
11 -     print("~" * tide)
11 +     print("-" * tide)
── style ──
.......................................................................ABBBBCCCA
DDDE.FFF.GGGGGHIIIIHH
JJJJKKKKKLLLLLMNONKMKPPPPMKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKK
QQQQRRRRRSSSSSTUVURTRWWWWTRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR
── legend ──
.  default
A  fg=surface
B  fg=primary bg=surface
C  fg=secondary bg=surface
D  fg=secondary
E  fg=border
F  fg=syntax.keyword
G  fg=syntax.function
H  fg=syntax.punctuation
I  fg=syntax.plain
J  fg=error bg=faint(error)
K  bg=faint(error)
L  fg=syntax.function bg=faint(error)
M  fg=primary bg=faint(error)
N  fg=syntax.string bg=faint(error)
O  fg=contrast bg=error bold
P  fg=syntax.plain bg=faint(error)
Q  fg=success bg=faint(success)
R  bg=faint(success)
S  fg=syntax.function bg=faint(success)
T  fg=primary bg=faint(success)
U  fg=syntax.string bg=faint(success)
V  fg=contrast bg=success bold
W  fg=syntax.plain bg=faint(success)
```

```wireframe 40x4 id=copy-40
                               ▐Copy  c▌
10 │ def water(tide):
11 -     print("~" * tide)
11 +     print("-" * tide)
```

```text
── chars ──
                               ▐Copy  c▌
10 │ def water(tide):
11 -     print("~" * tide)
11 +     print("-" * tide)
── style ──
...............................ABBBBCCCA
DDDE.FFF.GGGGGHIIIIHH
JJJJKKKKKLLLLLMNONKMKPPPPMKKKKKKKKKKKKKK
QQQQRRRRRSSSSSTUVURTRWWWWTRRRRRRRRRRRRRR
── legend ──
.  default
A  fg=surface
B  fg=primary bg=surface
C  fg=secondary bg=surface
D  fg=secondary
E  fg=border
F  fg=syntax.keyword
G  fg=syntax.function
H  fg=syntax.punctuation
I  fg=syntax.plain
J  fg=error bg=faint(error)
K  bg=faint(error)
L  fg=syntax.function bg=faint(error)
M  fg=primary bg=faint(error)
N  fg=syntax.string bg=faint(error)
O  fg=contrast bg=error bold
P  fg=syntax.plain bg=faint(error)
Q  fg=success bg=faint(success)
R  bg=faint(success)
S  fg=syntax.function bg=faint(success)
T  fg=primary bg=faint(success)
U  fg=syntax.string bg=faint(success)
V  fg=contrast bg=success bold
W  fg=syntax.plain bg=faint(success)
```

### empty

No text and no hunks, or two versions that are the same.

```wireframe 40x1 id=empty-40
No changes
```

```text
── chars ──
No changes
── style ──
AAAAAAAAAA
── legend ──
.  default
A  fg=secondary
```

## Key table

`Diff` takes the focus while it has a line too long for it that does not wrap, or is `copyable`. The key legend lists Right while there is a column further that way, and Left once there is none; `c` is on the button.

| Key                   | Precondition                                                | Effect                           | Consumed |
| --------------------- | ----------------------------------------------------------- | -------------------------------- | -------- |
| Left, Right, `h`, `l` | focused, a line too long, a column further                  | moves the lines one column       | yes      |
| `c`                   | `copyable`, focused or wherever the focus is                | puts the patch on the clipboard  | yes      |
| Enter, Space          | `copyable`, focused, button in sight, nothing else takes it | puts the patch on the clipboard  | yes      |
| Left, Right, `h`, `l` | focused, nothing further that way                           | none; goes to the view around it | no       |

A [ScrollView](scroll.md) round it moves a long one up and down.

## Mouse table

| Event                   | Region      | Precondition                               | Effect                           | Consumed |
| ----------------------- | ----------- | ------------------------------------------ | -------------------------------- | -------- |
| click                   | Copy button | `copyable`                                 | puts the patch on the clipboard  | yes      |
| wheel-left, wheel-right | Line, bar   | a line too long, a column further that way | moves the lines one column       | yes      |
| wheel-left, wheel-right | Line, bar   | no column further that way                 | none; goes to the view around it | no       |

## State

| State           | Owner     | Type  | Notes                                                                                                                     |
| --------------- | --------- | ----- | ------------------------------------------------------------------------------------------------------------------------- |
| sideways offset | NodeState | cells | 0 to the longest line of either column less the width; clamped on every layout; 0 with `wrap` or `scrollsSideways(false)` |

A new patch, width or mode keeps it, as far as the new lines go.

## Sizing

As wide as it is offered, and as tall as its wrapped rows, plus one for the bar where lines that do not wrap are too long, plus the header row of `copyable`. With no width given, it is as wide as its longest line and its gutter, in one column, or under `split` as wide as two such columns and the divider. Its rows are those it has at that width, so under `auto` a diff 112 cells wide or more has the rows of two columns. With less height than rows the rest is cut off; a [ScrollView](scroll.md) round it moves a long one.

| Width       | `unified`  | `split`     | `auto`      |
| ----------- | ---------- | ----------- | ----------- |
| 112 or more | one column | two columns | two columns |
| under 112   | one column | two columns | one column  |

## Colour

| Part                             | Role                                          |
| -------------------------------- | --------------------------------------------- |
| line                             | the [syntax roles](../tokens.md#syntax-roles) |
| sign and number, went            | `error`                                       |
| sign and number, came            | `success`                                     |
| changed line                     | `faint(error)`, `faint(success)`              |
| changed words                    | `solid(error)`, `solid(success)`              |
| other numbers, gap, `No changes` | `secondary`                                   |
| separator, divider               | `border`                                      |
| bar                              | as [Code](code.md#colour)'s                   |

On a filled line, what cannot be read on the fill is drawn in `primary`: comments, punctuation and other greys, and any syntax colour below 4.5:1 on it that `primary` reads better than.

## Degradation

- ASCII and `NO_COLOR`: drawn above.
- 16 colours, dark and light: no line fill, since the only one there is a grey that `-` and `+` can vanish on. The sign and number are bold, and a changed word is bold in reverse video in its `error` or `success`. A colour the program names by an entry from 16 to 255 of the palette is not checked against a fill.
- 256 colours: `faint(error)` and `faint(success)` would both round to a grey, so the line fills are the red and green entries of the palette instead: 52 and 22 on a dark background, 224 and 194 on a light one. The solid fill behind a changed word rounds as it is, and stays apart from them. Contrast is measured on the rounded colours, and a sign or a `primary` that falls under 4.5:1 on the fill is taken a step toward white, or black on a light background, until it does not. (owner to weigh)
