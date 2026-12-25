---
kind: view
status: wireframed
wire: diff
swift: Diff
page: Text
group: documents
milestone: 5
cells: fallback
described: true
props:
- hunks
- lang
- mode
- path
- text
---

# Diff

What changed between two versions of a file: the lines that went, the lines that came, and a few around them. A reader takes in the signs first and the words that differ next, so those two carry the colour.

The program owns both versions and what it shows of them. `Diff` takes no focus, keeps no state and sends no events. It draws no file name: a [card](card.md) or a [section](section.md) round it does.

TSP reference: `elements/text.md#diff`.

## API direction

```swift
Diff(patch)
  .path("draw.py")
  .mode(.split)
```

| Prop    | Value                        | Meaning                                                                                                                                                                             |
| ------- | ---------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `text`  | `String`                     | A unified diff, or lines that each start with `+`, `-` or a blank. Without a hunk head they count from 1.                                                                           |
| `hunks` | list of hunks                | The same, already split: where each hunk starts in both files, and its lines. Used instead of `text`.                                                                               |
| `path`  | `String`                     | Names the language by its extension.                                                                                                                                                |
| `lang`  | `String`                     | The language, over the one from `path`.                                                                                                                                             |
| `mode`  | `unified`, `split` or `auto` | One column or two. `auto`, the default, is two from 112 cells on. Going by the width is Tessera's choice: the reference asks a setting of the reader's, which starts at one column. |

## Anatomy

- **Gutter.** As in [Code](code.md#anatomy), with one number for each line: the old one on a line that went, the new one on any other. The sign takes the separator's cell: `-` in `error`, `+` in `success`, and `│` in `border` on a line that did not change. The number of a changed line has its sign's colour.
- **Line.** The text without its sign, in the `syntax.*` roles of the installed [highlighter](code.md#syntax-highlighter-hook).
- **Changed words.** In a line that went and the line that took its place, the words that differ are filled: `faint(error)` in the old one, `faint(success)` in the new. A pair that shares less than half is taken as rewritten, and no word is filled. The share is counted in words and single punctuation marks, blanks left out: those both lines have in the same order, against all of the longer line. In [two tries](#two-tries) the old and new line 9 share 7 of 8, and are filled; the old and new line 23 share 6 of 14, and are not. A pair with a line of more than 1,000 bytes has no word filled, and where two long lines differ in many places, all from the first difference to the last is filled.
- **Pairs.** Where lines went and others came in their place, the first is paired with the first, the second with the second, and so on. Those left over on the longer side have no partner, and none of their words are filled.
- **Gap.** Between two hunks, one row in `secondary`: `…`, how many lines are not shown, and the function the next hunk is in, when the diff names it. The lines are not in the diff, so the row does not open. When the diff does not say how many there are, the row is `…` and the function. A name too long for the row ends in `…`. Nothing stands above the first hunk: its numbers say where it starts, and the function it names is not drawn.
- **Other lines of a patch.** The header lines, from `diff --git` to `+++`, are not drawn; where they begin a second file, a gap row says its path. `\ No newline at end of file` is a row in `secondary` under the line it speaks of, without the backslash. In the diff of a merge, where a line has a sign for each parent, a line that any parent lacks is one that came, and a line that is gone from any parent is one that went; the old numbers are those of the first parent, and a line that went from another parent only has none.
- **Two columns.** The old file on the left, the new one on the right, each with its own gutter, and `│` in `border` between them. The two lines of a pair stand beside each other; a line with no partner has blank cells beside it.
- **Long lines** wrap in their column, as [Code](code.md#wrapped)'s do with `wrap` on, with the sign on every row. Nothing is cut, since the end of a line may be all that changed.

> Wrap exception (rule 1): lines break after a blank, a comma or a closing bracket, not only at words, so a wrapped line of code keeps its parts together.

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
AA.B.CCC.DDDDEFFFFFFEE
GG.G.....CCC.FFFF.CC.DDDDDEHEE
GG.G.........DDDDEFFFFFFE.H.E.FFFFE
II.I.....CCC.FFFF.CC.DDDDDEJEE
II.I.........DDDDEFFFFFFE.J.E.FFFFE
AAKKKAAAAAAAAAAAAAAAAAAAAAAAAAAA
AA.B.....CCC.FFFFFFF.CC.FFFFFFFFE
AA.B.........DDDEFFFFFFFELLLLLLLLLEE
GG.G.........DDDDEFFFFFFFELLLLLLEELLLLLLLLEE
II.I.........CC.FFFFFFFELLLLLLEE
II.I.............DDDDEFFFFFFFELLLLLLEELLLLLLLLEE
AA.B.........DDDDDEFFFFFFFELLLLLLEE
── legend ──
.  default
A  fg=secondary -- numbers, the gap
B  fg=border
C  fg=syntax.keyword
D  fg=syntax.function
E  fg=syntax.punctuation
F  fg=syntax.plain
G  fg=error
H  fg=error bg=faint(error) -- words that went
I  fg=success
J  fg=success bg=faint(success) -- words that came
K  fg=primary
L  fg=syntax.string
```

```text
Callouts (80x12, 0-based):
1. r0-r11 c0-c1                    Numbers -- old on `-` lines, new on all others
2. r1-r4 c3                        Signs -- `-` in `error`, `+` in `success`, where other lines have `│`
3. r1 c27, r2 c26, r3 c27, r4 c26  Changed words -- the step count, filled in both lines
4. r5                              Gap -- 10 lines the diff leaves out, before the hunk in `main()`
5. r11 c0-c1                       Number 25 -- line 24 of the old file; an unchanged line shows its new number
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
   -           ["colour"])
23 +         if harbour["lamp"]:
24 +             lamp(harbour["lamp"]
   +               ["colour"])
25 │         water(harbour["tide"])
```

```text
Callouts (40x14, 0-based):
1. r8-r9    Wrapped line -- the sign on both rows, the number on the first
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
   -           ["colour"])
23 +         if harbour["lamp"]:
24 +             lamp(harbour["lamp"]
   +               ["colour"])
25 |         water(harbour["tide"])
```

```text
Callouts (40x14, 0-based):
1. r0  ASCII separator -- `|`
2. r5  ASCII gap -- `~`, and `-` before the function
```

Without colour the signs say what each line is; signs and numbers of changed lines are bold, and changed words are in reverse video.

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
   -           ["colour"])
23 +         if harbour["lamp"]:
24 +             lamp(harbour["lamp"]
   +               ["colour"])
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
   -           ["colour"])
23 +         if harbour["lamp"]:
24 +             lamp(harbour["lamp"]
   +               ["colour"])
25 │         water(harbour["tide"])
── style ──
AA.A.........A......AA
BB.B......................ACAA
BB.B.............A......A.C.A.....A
BB.B......................ACAA
BB.B.............A......A.C.A.....A
AA...AAAAAAAAAAAAAAAAAAAAAAAAAAA
AA.A............................A
AA.A............A.......A.........AA
BB.B.............A.......A......A
BB.B...........A........AA
BB.B...................A......AA
BB.B.................A.......A......A
BB.B...............A........AA
AA.A..............A.......A......AA
── legend ──
.  default
A  dim
B  bold
C  reverse
```

### two columns

The same change with `mode` at `split`, at 100 columns. Below 80 columns there is no room for two, and `split` draws one. The width of the numbers is the same on both sides, that of the widest.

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
AA.B.CCC.DDDDEFFFFFFEE..........................GBGAA.B.CCC.DDDDEFFFFFFEE
HH.H.....CCC.FFFF.CC.DDDDDEIEE..................GBGJJ.J.....CCC.FFFF.CC.DDDDDEKEE
HH.H.........DDDDEFFFFFFE.I.E.FFFFE.............GBGJJ.J.........DDDDEFFFFFFE.K.E.FFFFE
AAGGGAAAAAAAAAAAAAAAAAAAAAAAAAAA
AA.B.....CCC.FFFFFFF.CC.FFFFFFFFE...............GBGAA.B.....CCC.FFFFFFF.CC.FFFFFFFFE
AA.B.........DDDEFFFFFFFELLLLLLLLLEE............GBGAA.B.........DDDEFFFFFFFELLLLLLLLLEE
HH.H.........DDDDEFFFFFFFELLLLLLEELLLLLLLLEE....GBGJJ.J.........CC.FFFFFFFELLLLLLEE
................................................GBGJJ.J.............DDDDEFFFFFFFELLLLLLEELLLLLLLLEE
AA.B.........DDDDDEFFFFFFFELLLLLLEE.............GBGAA.B.........DDDDDEFFFFFFFELLLLLLEE
── legend ──
.  default
A  fg=secondary
B  fg=border
C  fg=syntax.keyword
D  fg=syntax.function
E  fg=syntax.punctuation
F  fg=syntax.plain
G  fg=primary
H  fg=error
I  fg=error bg=faint(error)
J  fg=success
K  fg=success bg=faint(success)
L  fg=syntax.string
```

```text
Callouts (100x9, 0-based):
1. r0-r8 c0-c47  Old file -- its own numbers
2. r0-r8 c49     Divider -- `│` in `border`; the gap row runs across
3. r7 c0-c47     No partner -- the line that came has blank cells beside it
```

### all new

A file that was not there before is all `+`, in one column whatever the mode; one that was deleted is all `-`. Four lines need one digit, so the gutter is a cell narrower than above.

```wireframe 80x4 id=new-80
1 + import json
2 +
3 + def sky(weather):
4 +     clear() if weather == "clear" else clouds()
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
A  fg=secondary
```

## Key table

None: `Diff` takes no focus. A [Scroll](scroll.md) round it moves a long one.

## Mouse table

None.

## Sizing

As wide as it is offered, and as tall as its wrapped rows. With no width given, it is as wide as its longest line and its gutter, in one column.

| Width       | `unified`  | `split`     | `auto`      |
| ----------- | ---------- | ----------- | ----------- |
| 112 or more | one column | two columns | two columns |
| 80 to 111   | one column | two columns | one column  |
| under 80    | one column | one column  | one column  |

## Colour

| Part                             | Role                                                     |
| -------------------------------- | -------------------------------------------------------- |
| line                             | the [syntax roles](../tokens.md#syntax-roles)            |
| sign and number, went            | `error`                                                  |
| sign and number, came            | `success`                                                |
| changed words                    | `error` on `faint(error)`, `success` on `faint(success)` |
| other numbers, gap, `No changes` | `secondary`                                              |
| separator, divider               | `border`                                                 |

## Degradation

- ASCII and `NO_COLOR`: drawn above.
- 16 colours: both fills are the same grey on a dark terminal and none on a light one; the words keep `error` and `success` as their text colour.

## Open questions

- **Where the colour of a change goes** (owner to weigh). Both looks have the same signs and numbers.

A, recommended and drawn on this page: signs, numbers and changed words. The code keeps its own colours on a plain ground, the eye lands on what differs, and it follows the guide's rule to colour [the word, not the row](../guide.md#colour-only-for-meaning). In a light terminal of 16 colours it loses only the fill under the words.

```wireframe 80x5 id=question-words-80
 8 │ def lamp(colour):
 9 -     for step in range(5):
10 -         glow(colour, 5 - step)
 9 +     for step in range(8):
10 +         glow(colour, 8 - step)
```

```text
── chars ──
 8 │ def lamp(colour):
 9 -     for step in range(5):
10 -         glow(colour, 5 - step)
 9 +     for step in range(8):
10 +         glow(colour, 8 - step)
── style ──
AA.B.CCC.DDDDEFFFFFFEE
GG.G.....CCC.FFFF.CC.DDDDDEHEE
GG.G.........DDDDEFFFFFFE.H.E.FFFFE
II.I.....CCC.FFFF.CC.DDDDDEJEE
II.I.........DDDDEFFFFFFE.J.E.FFFFE
── legend ──
.  default
A  fg=secondary
B  fg=border
C  fg=syntax.keyword
D  fg=syntax.function
E  fg=syntax.punctuation
F  fg=syntax.plain
G  fg=error
H  fg=error bg=faint(error)
I  fg=success
J  fg=success bg=faint(success)
```

B: whole rows filled, with the changed words bold and underlined in them. Most people know this look from the web, and a change can be seen from further away. A long diff becomes blocks of red and green, code colours lie on a tint, and with 16 colours both tints are the same grey or are gone.

```wireframe 80x5 id=question-rows-80
 8 │ def lamp(colour):
 9 -     for step in range(5):
10 -         glow(colour, 5 - step)
 9 +     for step in range(8):
10 +         glow(colour, 8 - step)
```

```text
── chars ──
 8 │ def lamp(colour):
 9 -     for step in range(5):
10 -         glow(colour, 5 - step)
 9 +     for step in range(8):
10 +         glow(colour, 8 - step)
── style ──
AA.B.CCC.DDDDEFFFFFFEE
GGHGHHHHHIIIHJJJJHIIHKKKKKLMLLHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHH
GGHGHHHHHHHHHKKKKLJJJJJJLHMHLHJJJJLHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHH
NNONOOOOOPPPOQQQQOPPORRRRRSTSSOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOO
NNONOOOOOOOOORRRRSQQQQQQSOTOSOQQQQSOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOOO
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
L  fg=syntax.punctuation bg=faint(error)
M  fg=error bg=faint(error) bold underline
N  fg=success bg=faint(success)
O  bg=faint(success)
P  fg=syntax.keyword bg=faint(success)
Q  fg=syntax.plain bg=faint(success)
R  fg=syntax.function bg=faint(success)
S  fg=syntax.punctuation bg=faint(success)
T  fg=success bg=faint(success) bold underline
```
