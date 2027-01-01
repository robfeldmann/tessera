---
kind: view
status: implemented
wire: stacktrace
swift: Stacktrace
page: Work
group: work
milestone: 5
cells: drawn
described: true
props:
- error
- frames
- lang
- selected
- variant
---

# Stacktrace

What stopped a program, and where: the error, the calls that led to it, and the lines of code around the one that failed. It puts the reader's own code first and keeps the libraries out of the way.

TSP reference: `elements/work.md#stacktrace`.

For the output of a run use [Text](text.md) or [ANSIText](ansi.md); for a file on its own use [Code](code.md).

## Prior art

- **Python.** Its [traceback](https://docs.python.org/3/library/traceback.html) prints the line of code under each call. Copy that; reject its order, which puts the failing call last, since here it is the end of a long list that is out of sight.
- **[Rich](https://rich.readthedocs.io/en/stable/traceback.html)** shows a few lines around each call, points at the one that failed, and can leave out the frames of named libraries. Copy the pointer and the folded libraries; reject code for every frame at once.
- **Xcode** lists the calls beside the source and shows the source of the one that is selected. Copy it: the calls stay put, and one place shows the source of the selected call, beside them in `split` and under them in `frames`.

## Anatomy

The `frames` look: why draw.py stopped at the last harbour.

```wireframe 80x12 id=anatomy
╭─ ✘ TypeError ──────────────────────────────────────────────────── ▐Copy  c▌ ─╮
│ 'NoneType' object is not subscriptable                                       │
│                                                                              │
│▌ main                                                             draw.py:23 │
│  <module>                                                         draw.py:31 │
│  ▸ 2 library frames                                                          │
│ ─────────────────────────────────── main ─────────────────────────────────── │
│  21 │ def main():                                                            │
│  22 │     for harbour in harbours:                                           │
│  23 ▌         colour = harbour["lamp"]["colour"]                             │
│  24 │         draw(harbour, colour)                                          │
╰──────────────────────────────────────────────────────────────────────────────╯
```

```text
Callouts (80x11, 0-based):
1. r0 c3-c13 Error -- the mark and the type of the error, in `error`; the type is bold
2. r0 c68-c76 Copy -- a [Button](button.md) with its key; it takes the whole trace as text
3. r1 c2-c39 Message -- `primary`; content, wraps
4. r3 c1-c6 Chosen frame -- the bar in `accent` and the row on `selection.fill`; the function in bold
5. r3 c68-c77 Place -- the file in `secondary`, the line bold, at the right edge
6. r4 c3-c10 Frame -- a call in the reader's own code
7. r5 c3-c20 Library run -- calls that are not the reader's, folded to one row
8. r6 c2-c77 Rule -- a thin line in `border` that names the chosen call's function
9. r7-r10 c5-c78 Code -- the lines the program gives for the chosen frame, with their numbers
10. r9 c3-c78 Failed line -- a bar in `error` on `faint(error)`
```

```text
── chars ──
╭─ ✘ TypeError ──────────────────────────────────────────────────── ▐Copy  c▌ ─╮
│ 'NoneType' object is not subscriptable                                       │
│                                                                              │
│▌ main                                                             draw.py:23 │
│  <module>                                                         draw.py:31 │
│  ▸ 2 library frames                                                          │
│ ─────────────────────────────────── main ─────────────────────────────────── │
│  21 │ def main():                                                            │
│  22 │     for harbour in harbours:                                           │
│  23 ▌         colour = harbour["lamp"]["colour"]                             │
│  24 │         draw(harbour, colour)                                          │
╰──────────────────────────────────────────────────────────────────────────────╯
── style ──
rr.EEEEEEEEEEEprrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrpcBBBBkkkc.rr
r.pppppppppppppppppppppppppppppppppppppp.......................................r
r..............................................................................r
rMFLLLLFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFmmmmmmmLLLFr
r..pppppppp.........................................................sssssssbbb.r
r..ssssssssssssssssss..........................................................r
r.rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr.ssss.rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr.r
r..ss.r.KKK.yyyyPPP............................................................r
r..ss.r.....KKK.qqqqqqq.KK.qqqqqqqqP...........................................r
r..NNzzzWWWWWWWWZZZZZZWRWZZZZZZZRQQQQQQRRQQQQQQQQRZZZZZZZZZZZZZZZZZZZZZZZZZZZZZr
r..ss.r.........yyyyPqqqqqqqP.qqqqqqP..........................................r
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
── legend ──
.  default
r  fg=border -- a line or an empty track
E  fg=error bold -- the type of the error
p  fg=primary -- text
c  fg=surface -- the caps of the button
B  fg=primary bg=surface -- the label of the button
k  fg=secondary bg=surface -- the key on the button
M  fg=accent bg=selection.fill -- the bar of the chosen row
F  bg=selection.fill -- the rest of the chosen row
L  fg=primary bg=selection.fill bold -- the function and the line of the chosen frame
m  fg=secondary bg=selection.fill -- the file of the chosen frame
s  fg=secondary -- a file, a line number, a folded run, or the name on the rule
b  fg=primary bold -- the line number of a place
K  fg=syntax.keyword -- a keyword
y  fg=syntax.function -- a function name
P  fg=syntax.punctuation -- punctuation
q  fg=syntax.plain -- a name in the code
N  fg=error bg=faint(error) bold -- the number of the line that failed
z  fg=error bg=faint(error) -- the bar of the line that failed
W  bg=faint(error) -- its blank cells
Z  fg=syntax.plain bg=faint(error) -- the line that failed
R  fg=syntax.punctuation bg=faint(error) -- punctuation on the line that failed
Q  fg=syntax.string bg=faint(error) -- a string on the line that failed
```

- **Order.** The call that failed is first, and each row was called by the one below it.
- **Frame.** The ring is that of a [Card](card.md), with the error as its head.
- **Colour of the code.** `lang` picks the highlighter, as in [Code](code.md); on the failed line the highlighting stays.

## Shape

| Style (`stacktraceStyle(_:)`) | Looks like                                                     | For                                      |
| ----------------------------- | -------------------------------------------------------------- | ---------------------------------------- |
| `.frames` (default)           | a card: the error, the calls, and under them the chosen code   | a failed run among other results         |
| `.split`                      | the error over the calls at the left and the code at the right | a page about the failure                 |
| `.mono`                       | plain lines                                                    | a log, or a trace to be pasted elsewhere |

The program picks the style in code; a program on the wire says `variant` with `frames`, `split`, or `mono`.

- **Code under the calls.** In `frames` the calls stand one after another, and under them a thin rule in `border` carries the chosen call's function, cut at its end where it is long, over the source of that call. Choosing another call, with no press but the cursor's keys, changes the highlight, the name on the rule and the code, and no call moves (owner decision, 2026-12-27). With the cursor on a library run the name and the code stay those of the chosen call; opening a run lengthens the list and moves the code down. [Code](code.md)'s line drawing draws it, numbers, marks and highlighting alike. The rows under the rule are as many as the longest source among the frames has lines, so the trace keeps its height from one call to the next; a line that wraps may take it past that.
- **Code beside the calls.** `split` sets the source level with the chosen call, or as near above it as keeps the source among the rows in view, so a long list never leaves it behind. Under 60 columns the trace is drawn as in `frames`.
- **Less height than rows.** A trace is as tall as its rows, and a long one goes in a [ScrollView](scroll.md) or a page that scrolls, which then moves it. Given less height than that, it [scrolls its calls itself](#in-less-height) (owner to weigh: the alternative is that a trace needs a `ScrollView`). The bare look draws no scroll mark when the trace scrolls its calls itself.
- **Own and library frames.** `app` is false for a call into a library; a frame without it counts as the reader's own. Neighbours of that sort fold into one row, which says how many it holds, and one alone folds too. A run that holds the chosen frame is open; a person may still fold it, and it opens again when the choice moves, the list is new or the style changes. `mono` never folds.
- **Place.** The last part of the path and the line. The directories stand before the file, in `secondary`, when the row has room for all of them. The line is never cut: where the file and the function do not fit beside it, the function keeps up to half of the room and the file's name is cut at its start.
- **Code.** `code` holds the lines, `start` the number of the first, 1 when it is missing, and `line` the one that failed, else the line of the frame. A frame without code has `There is no source to show here` in its place. In `frames`, and in `split` under 60 columns, a trace in which no frame has code has neither rule nor code.
- **No name.** A frame whose `fn` is empty reads `<anonymous>`.
- **Which frame first.** That of `selected`; where it is missing, below 0 or past the list, the first of the reader's own; where all are a library's, the first of all, with its run unfolded.
- **Column.** `mono` and Copy give it. `split` has no head over its code, since the place already stands in the list.
- **Copy** gives `type: message`, `Error` without either, then every frame, the folded ones too, as four spaces and `at fn (file:line:col)` with the full path. What the program left out is left out. After a copy the button reads `Copied` with a check mark for two seconds, which says that the text was sent to the terminal, not that the clipboard holds it, as [Button](button.md) says. The longer word grows over the edge or the blank beside it. Where that would cut the card's title, cover the first row or cut the button, the button shows the check mark alone, as wide as it was: the longer word moves nothing and costs nothing at rest. Should the trace change before the two seconds are up, the button reads `Copy` again. While the button says so, a key legend that lists `c` reads `c copied`, as [Code](code.md) does.

## State model

| State        | Owner     | Type                        | Reset or clamp rule                                                                         |
| ------------ | --------- | --------------------------- | ------------------------------------------------------------------------------------------- |
| `error`      | program   | type and message            | redrawn with each update                                                                    |
| `frames`     | program   | list, the failed call first | a new list folds its library runs again, but for the run of the chosen frame                |
| `selected`   | program   | frame number, or none       | see Shape for one that is missing or out of range                                           |
| chosen frame | NodeState | frame number                | covers `selected` from a person's choice until the program changes that; see below          |
| run open     | NodeState | `Bool` for each run         | folded at first, but for the run of the chosen frame                                        |
| cursor       | NodeState | frame or run                | follows the chosen frame; the last row that starts no later than its own, when its own goes |
| first row    | NodeState | rows scrolled past          | keeps the cursor in sight after a key or a click on a row; the wheel moves it away          |

- **A new list** is one with other calls: another number of frames, or a frame that differs in function, file, line, column or whose code it is. Code that arrives for a call makes no new list.
- **An echo.** A `selected` that only answers an earlier `select` of the person's is not a change, and leaves the later choice. Once the program states the latest choice nothing is unanswered. A choice is held against a late answer only while the program states a `selected` and hears `select`. A program that never answers cannot be told from a late one, so a `selected` it states later with a frame the person chose may be taken for an echo.
- **The choice through a new list** stays with its number, and is dropped where the list no longer has it.

## States

### At 40 columns

```wireframe 40x15 id=frames-40
╭─ ✘ TypeError ──────────── ▐Copy  c▌ ─╮
│ 'NoneType' object is not             │
│ subscriptable                        │
│                                      │
│▌ main                     draw.py:23 │
│  <module>                 draw.py:31 │
│  ▸ 2 library frames                  │
│ ─────────────── main ─────────────── │
│  21 │ def main():                    │
│  22 │     for harbour in harbours:   │
│  23 ▌         colour =               │
│     ▌           harbour["lamp"]      │
│     ▌           ["colour"]           │
│  24 │         draw(harbour, colour)  │
╰──────────────────────────────────────╯
```

```text
Callouts (40x14, 0-based):
1. r1-r2 c2-c25 Message -- wraps
2. r7 c2-c37 Rule -- the chosen call's function
3. r10-r12 c3-c38 Failed line -- wraps under its own indent with the bar beside every row and the number on the first
```

### Without focus, and with a run open

These frames come without code, so there is no rule and nothing below the calls.

```wireframe 80x9 id=open-80
╭─ ✘ TypeError ──────────────────────────────────────────────────── ▐Copy  c▌ ─╮
│ 'NoneType' object is not subscriptable                                       │
│                                                                              │
│▌ main                                                             draw.py:23 │
│  <module>                                                         draw.py:31 │
│  ▾ 2 library frames                                                          │
│    _run_code                                 /usr/lib/python3.12/runpy.py:88 │
│    _run_module_as_main                      /usr/lib/python3.12/runpy.py:198 │
╰──────────────────────────────────────────────────────────────────────────────╯
```

```text
Callouts (80x9, 0-based):
1. r3 c1-c6 Chosen frame -- the bar in `secondary` and `selection.inactive` across the row
2. r5 c3-c20 Library run -- opened; its frames are two cells further in and `secondary`
```

```text
── chars ──
╭─ ✘ TypeError ──────────────────────────────────────────────────── ▐Copy  c▌ ─╮
│ 'NoneType' object is not subscriptable                                       │
│                                                                              │
│▌ main                                                             draw.py:23 │
│  <module>                                                         draw.py:31 │
│  ▾ 2 library frames                                                          │
│    _run_code                                 /usr/lib/python3.12/runpy.py:88 │
│    _run_module_as_main                      /usr/lib/python3.12/runpy.py:198 │
╰──────────────────────────────────────────────────────────────────────────────╯
── style ──
rr.EEEEEEEEEEEprrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrpcBBBBkkkc.rr
r.pppppppppppppppppppppppppppppppppppppp.......................................r
r..............................................................................r
rjGIIIIGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGjjjjjjjIIIGr
r..pppppppp.........................................................sssssssbbb.r
r..ssssssssssssssssss..........................................................r
r....sssssssss.................................sssssssssssssssssssssssssssssss.r
r....sssssssssssssssssss......................ssssssssssssssssssssssssssssssss.r
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
── legend ──
.  default
r  fg=border -- a line or an empty track
E  fg=error bold -- the type of the error
c  fg=surface -- the caps of the button
B  fg=primary bg=surface -- the label of the button
p  fg=primary -- text
j  fg=secondary bg=selection.inactive -- the bar or the file of the chosen row without the focus
I  fg=primary bg=selection.inactive bold -- the function and the line of the chosen frame without the focus
s  fg=secondary -- a file or a library frame
b  fg=primary bold -- the line number of a place
k  fg=secondary bg=surface -- the key on the button
G  bg=selection.inactive -- the rest of the chosen row without the focus
```

### Cursor on a library run

The chosen frame keeps the look it has without the focus, and the rule and the code under the calls stay its own.

```wireframe 40x15 id=run-40
╭─ ✘ TypeError ──────────── ▐Copy  c▌ ─╮
│ 'NoneType' object is not             │
│ subscriptable                        │
│                                      │
│▌ main                     draw.py:23 │
│  <module>                 draw.py:31 │
│▌ ▸ 2 library frames                  │
│ ─────────────── main ─────────────── │
│  21 │ def main():                    │
│  22 │     for harbour in harbours:   │
│  23 ▌         colour =               │
│     ▌           harbour["lamp"]      │
│     ▌           ["colour"]           │
│  24 │         draw(harbour, colour)  │
╰──────────────────────────────────────╯
```

```text
Callouts (40x14, 0-based):
1. r4 c1-c6 Chosen frame -- `selection.inactive`, the bar in `secondary`
2. r6 c1-c20 Cursor -- the bar in `accent` on `selection.fill`
3. r7 c2-c37 Rule -- still names the chosen call
```

```text
── chars ──
╭─ ✘ TypeError ──────────── ▐Copy  c▌ ─╮
│ 'NoneType' object is not             │
│ subscriptable                        │
│                                      │
│▌ main                     draw.py:23 │
│  <module>                 draw.py:31 │
│▌ ▸ 2 library frames                  │
│ ─────────────── main ─────────────── │
│  21 │ def main():                    │
│  22 │     for harbour in harbours:   │
│  23 ▌         colour =               │
│     ▌           harbour["lamp"]      │
│     ▌           ["colour"]           │
│  24 │         draw(harbour, colour)  │
╰──────────────────────────────────────╯
── style ──
rr.EEEEEEEEEEEprrrrrrrrrrrrpcBBBBkkkc.rr
r.pppppppppppppppppppppppp.............r
r.ppppppppppppp........................r
r......................................r
rjGIIIIGGGGGGGGGGGGGGGGGGGGGjjjjjjjIIIGr
r..pppppppp.................sssssssbbb.r
rMFmmmmmmmmmmmmmmmmmmFFFFFFFFFFFFFFFFFFr
r.rrrrrrrrrrrrrrr.ssss.rrrrrrrrrrrrrrr.r
r..ss.r.KKK.yyyyPPP....................r
r..ss.r.....KKK.qqqqqqq.KK.qqqqqqqqP...r
r..NNzzzWWWWWWWWZZZZZZWRWZZZZZZZZZZZZZZr
r..zzzzzWWWWWWWWWWZZZZZZZRQQQQQQRZZZZZZr
r..zzzzzWWWWWWWWWWRQQQQQQQQRZZZZZZZZZZZr
r..ss.r.........yyyyPqqqqqqqP.qqqqqqP..r
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
── legend ──
.  default
r  fg=border -- a line or an empty track
E  fg=error bold -- the type of the error
p  fg=primary -- text
c  fg=surface -- the caps of the button
B  fg=primary bg=surface -- the label of the button
k  fg=secondary bg=surface -- the key on the button
j  fg=secondary bg=selection.inactive -- the bar or the file of the chosen row without the focus
G  bg=selection.inactive -- the rest of the chosen row without the focus
I  fg=primary bg=selection.inactive bold -- the function and the line of the chosen frame without the focus
s  fg=secondary -- a file or a folded run
b  fg=primary bold -- the line number of a place
M  fg=accent bg=selection.fill -- the bar of the chosen row
F  bg=selection.fill -- the rest of the chosen row
m  fg=secondary bg=selection.fill -- the run under the cursor
K  fg=syntax.keyword -- a keyword
y  fg=syntax.function -- a function name
P  fg=syntax.punctuation -- punctuation
q  fg=syntax.plain -- a name in the code
N  fg=error bg=faint(error) bold -- the number of the line that failed
z  fg=error bg=faint(error) -- the bar of the line that failed
W  bg=faint(error) -- its blank cells
Z  fg=syntax.plain bg=faint(error) -- the line that failed
R  fg=syntax.punctuation bg=faint(error) -- punctuation on the line that failed
Q  fg=syntax.string bg=faint(error) -- a string on the line that failed
```

### Long error

```wireframe 40x7 id=long-40
╭─ ✘ json.decoder.JSONDe… ─ ▐Copy  c▌ ─╮
│ json.decoder.JSONDecodeError         │
│ Expecting ',' delimiter: line 14     │
│ column 5 (char 212) in harbours.json │
│                                      │
│▌ <module>                  draw.py:9 │
╰──────────────────────────────────────╯
```

```text
Callouts (40x7, 0-based):
1. r0 c5-c24 Error -- cut in the edge
2. r1 c2-c29 Type -- repeated whole above the message when the edge has cut it; an edge with no room for Copy drops it, and gives the type its cells
```

> Wrap exception (rule 1): the type in the edge is one row, as every card head; it is repeated in full below.

### Split at 100 and 40 columns

```wireframe 100x6 id=split-100
✘ TypeError  'NoneType' object is not subscriptable                                        ▐Copy  c▌

▌ main                    draw.py:23   │ 21 │ def main():
  <module>                draw.py:31   │ 22 │     for harbour in harbours:
  ▸ 2 library frames                   │ 23 ▌         colour = harbour["lamp"]["colour"]
                                       │ 24 │         draw(harbour, colour)
```

```text
Callouts (100x6, 0-based):
1. r0 c0-c50 Error -- type and message on one line; wraps
2. r2-r4 c0-c31 Frames -- as wide as the longest row, at most two fifths of the width
3. r2-r5 c34 Rule -- one line in `border`
4. r2-r5 c35-c99 Code -- of the chosen frame; it changes as the choice moves
```

```text
── chars ──
✘ TypeError  'NoneType' object is not subscriptable                                        ▐Copy  c▌

▌ main                    draw.py:23   │ 21 │ def main():
  <module>                draw.py:31   │ 22 │     for harbour in harbours:
  ▸ 2 library frames                   │ 23 ▌         colour = harbour["lamp"]["colour"]
                                       │ 24 │         draw(harbour, colour)
── style ──
eeEEEEEEEEE..pppppppppppppppppppppppppppppppppppppp........................................cBBBBkkkc

MFLLLLFFFFFFFFFFFFFFFFFFFFmmmmmmmLLLF..r.ss.r.KKK.yyyyPPP
..pppppppp................sssssssbbb...r.ss.r.....KKK.qqqqqqq.KK.qqqqqqqqP
..ssssssssssssssssss...................r.NNzzzWWWWWWWWZZZZZZWRWZZZZZZZRQQQQQQRRQQQQQQQQRZZZZZZZZZZZZ
.......................................r.ss.r.........yyyyPqqqqqqqP.qqqqqqP
── legend ──
.  default
e  fg=error -- an error
E  fg=error bold -- the type of the error
p  fg=primary -- text
c  fg=surface -- the caps of the button
B  fg=primary bg=surface -- the label of the button
M  fg=accent bg=selection.fill -- the bar of the chosen row
L  fg=primary bg=selection.fill bold -- the function and the line of the chosen frame
m  fg=secondary bg=selection.fill -- the file of the chosen frame
r  fg=border -- a line or an empty track
s  fg=secondary -- a file, a line number, or a folded run
K  fg=syntax.keyword -- a keyword
y  fg=syntax.function -- a function name
P  fg=syntax.punctuation -- punctuation
b  fg=primary bold -- the line number of a place
z  fg=error bg=faint(error) -- the bar of the line that failed
N  fg=error bg=faint(error) bold -- the number of the line that failed
Z  fg=syntax.plain bg=faint(error) -- the line that failed
W  bg=faint(error) -- its blank cells
R  fg=syntax.punctuation bg=faint(error) -- punctuation on the line that failed
Q  fg=syntax.string bg=faint(error) -- a string on the line that failed
k  fg=secondary bg=surface -- the key on the button
F  bg=selection.fill -- the rest of the chosen row
q  fg=syntax.plain -- a name in the code
```

Under 60 columns the code stands under the calls, after a rule with the chosen call's name:

```wireframe 40x13 id=split-40
✘ TypeError  'NoneType' object is not
  subscriptable
▐Copy  c▌

▌ main                       draw.py:23
  <module>                   draw.py:31
  ▸ 2 library frames
───────────────── main ─────────────────
  21 │ def main():
  22 │     for harbour in harbours:
  23 ▌         colour = harbour["lamp"]
     ▌           ["colour"]
  24 │         draw(harbour, colour)
```

```text
Callouts (40x12, 0-based):
1. r7 c0-c39 Rule -- names the chosen call
2. r8-r12 c2-c39 Code -- under the calls, as in `frames`
```

### Plain lines

```wireframe 80x5 id=mono-80
TypeError: 'NoneType' object is not subscriptable                      ▐Copy  c▌
▌   at main (draw.py:23:18)
    at <module> (draw.py:31:1)
    at _run_code (/usr/lib/python3.12/runpy.py:88:5)
    at _run_module_as_main (/usr/lib/python3.12/runpy.py:198:12)
```

```text
Callouts (80x5, 0-based):
1. r0 c0-c48 Error -- all in `error`; wraps
2. r1 c0-c79 Chosen frame -- bar and fill, as in the other looks
3. r3-r4 c4-c63 Library frames -- never folded here; `secondary`
```

```text
── chars ──
TypeError: 'NoneType' object is not subscriptable                      ▐Copy  c▌
▌   at main (draw.py:23:18)
    at <module> (draw.py:31:1)
    at _run_code (/usr/lib/python3.12/runpy.py:88:5)
    at _run_module_as_main (/usr/lib/python3.12/runpy.py:198:12)
── style ──
eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee......................cBBBBkkkc
MFFFlllllllllllllllllllllllFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF
....pppppppppppppppppppppppppp
....ssssssssssssssssssssssssssssssssssssssssssssssss
....ssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss
── legend ──
.  default
e  fg=error -- an error
c  fg=surface -- the caps of the button
B  fg=primary bg=surface -- the label of the button
M  fg=accent bg=selection.fill -- the bar of the chosen row
l  fg=primary bg=selection.fill -- the chosen row
p  fg=primary -- text
s  fg=secondary -- a library frame
k  fg=secondary bg=surface -- the key on the button
F  bg=selection.fill -- the rest of the chosen row
```

```wireframe 40x11 id=mono-40
TypeError: 'NoneType' object is not
subscriptable
▌   at main (draw.py:23:18)
    at <module> (draw.py:31:1)
    at _run_code
      (/usr/lib/python3.12/runpy.py:88:5
      )
    at _run_module_as_main
      (/usr/lib/python3.12/runpy.py:198:
      12)
▐Copy  c▌
```

```text
Callouts (40x11, 0-based):
1. r4-r6 c4-c39 Library frames -- the place moves below the function and then breaks where the row ends
2. r7 c0-c8 Copy -- below, where the first row has no room
```

### In less height

With fewer rows than the trace has, the head stays and the calls scroll under it, so the row under the cursor stays in sight. `frames`, and `split` under 60 columns, keep the source under the calls in sight as well. The list keeps at least half of the rows under the head and never fewer than three, or all it has if it has fewer, and takes more than that only where the longest source leaves them. The source has the rest, cut so that the failed line stays in view, and goes with its rule where no row is left for it. In a [ScrollView](scroll.md), revealing the cursor reveals its call. In `split` at 60 columns or more the source stands level with the chosen call, and where the two do not fit, the call does. Both draw a [scroll mark](../primitives/scroll-indicator.md) in the last column of the calls. `mono` draws none, since its lines use that column (owner to weigh). Here the cursor is on the last of thirty calls in `split`.

```wireframe 80x10 id=short-80
✘ RecursionError  maximum recursion depth exceeded                     ▐Copy  c▌

  ring_22 lamps.py:7┃  │
  ring_23 lamps.py:7┃  │
  ring_24 lamps.py:7┃  │
  ring_25 lamps.py:7┃  │
  ring_26 lamps.py:7┃  │
  ring_27 lamps.py:7┃  │
  ring_28 lamps.py:7█  │
▌ ring_29 lamps.py:7█  │ 7 ▌ ring_30(harbour)
```

```text
Callouts (80x10, 0-based):
1. r2-r9 c18 Mark -- where the calls in sight lie among them all
2. r9 c23-c48 Code -- level with the chosen call
```

### Empty

With neither an error nor a frame the kind draws nothing and takes no room.

Without frames the card holds the error and its message. Without an error it says `Error` and draws the frames.

## Key table

The stacktrace takes the focus as one view.

| Key                 | Precondition                         | Effect                                                                       | Consumed |
| ------------------- | ------------------------------------ | ---------------------------------------------------------------------------- | -------- |
| ↓, ↑, `j`, `k`      | another row there                    | moves the cursor; a frame it reaches is chosen: `select`, if it was not      | yes      |
| ↓, ↑, `j`, `k`      | on the last or first row             | goes on to the page                                                          | no       |
| Home, End, `g`, `G` | always                               | first or last row, choosing as ↓ and ↑ do                                    | yes      |
| Enter               | on a frame, `activate` is heard      | sends `activate` with the frame, after `select` if it was not the chosen one | yes      |
| Enter               | on a frame, nothing hears `activate` | goes on to the page                                                          | no       |
| Enter, Space        | on a library run                     | unfolds or folds it                                                          | yes      |
| →, ←, `l`, `h`      | on a library run                     | unfolds it, folds it                                                         | yes      |
| ←, `h`              | on a frame inside a run              | goes to the row of the run                                                   | yes      |
| c                   | always                               | copies the whole trace                                                       | yes      |
| Ctrl-c              | text is selected                     | the terminal's own copy; the kind does nothing                               | no       |

- **The hint for Enter** names what it does on the row under the cursor: `unfold` or `fold` on a library run, and on a frame the program's word for `open`, which it sets for what `activate` does. A program that does not hear `activate` gets no hint there, and the key goes on to the page.
- **`activate`.** The kind opens no file. The program does, at the line and the column of the frame it is sent, in whatever editor it knows.
- **`c`** is bound by the button that shows it, so it works without the focus too, as for every [Button](button.md). Of several traces on a page, and code blocks that can be copied, the one with the focus answers, else the first in sight. The legend lists `c` once the button is scrolled out of sight, and leaves it to the button until then.
- **On a run** the chosen frame and its code stay as they were.

## Mouse table

Regions are the callouts of `anatomy`. A click on the message, the rule or a blank cell counts as one on the code.

| Event                | Region      | Precondition                      | Effect                                                                               | Consumed |
| -------------------- | ----------- | --------------------------------- | ------------------------------------------------------------------------------------ | -------- |
| click                | Frame       | always                            | takes the focus and chooses it: `select`, for the chosen one too                     | yes      |
| double-click         | Frame       | always                            | `activate` with the frame its first press chose; a third click or later does nothing | yes      |
| click                | Library run | always                            | unfolds or folds it; the choice stays, and the cursor, unless its row folds away     | yes      |
| click                | Copy        | always                            | copies the whole trace                                                               | yes      |
| click                | Code        | without the focus                 | takes the focus; the choice and the page stay                                        | yes      |
| click                | Code        | has the focus, all its rows show  | nothing                                                                              | no       |
| click                | Code        | has the focus, it has less height | nothing                                                                              | yes      |
| wheel-up, wheel-down | any         | all its rows show                 | scrolls the page                                                                     | no       |
| wheel-up, wheel-down | any         | it has less height                | scrolls its rows and leaves the choice; at either end the page scrolls               | yes      |

A trace can move under the pointer between the two presses of a double-click: folding a run shortens it, so does choosing a call whose wrapped code takes fewer rows, and a page that scrolls the trace then moves the calls. The second press therefore goes to the frame the first one chose, whatever row of the trace is under the pointer by then. Where another view covers the trace at that cell by then, such as a sheet the first press opened, it goes to no frame. Neither does it where the trace got shorter and a view that came since the first press is under the pointer. A view that was there before and only moved up to the pointer does not keep it from the frame. It does so through a new list only where that number is still the same function, file, line and column; otherwise it is a click of its own. On a library run the second press folds or unfolds the run the first one did, and after a first press on the code, the rule, the message or a blank cell it does nothing. It takes that press too where the trace got so short that the pointer is now past its end, and the frame is activated (owner to weigh: the alternative is that a trace keeps its height until the double-click is over).

## Colour

| Part                          | Role                                          |
| ----------------------------- | --------------------------------------------- |
| mark, type                    | `error`, the type bold                        |
| message, function             | `primary`                                     |
| file, library frames, numbers | `secondary`                                   |
| line of a place               | `primary` bold                                |
| chosen frame                  | bar `accent`, row `selection.fill`            |
| the same without focus        | bar `secondary`, row `selection.inactive`     |
| failed line                   | bar `error`, row `faint(error)` where mixed   |
| code                          | the [syntax roles](../tokens.md#syntax-roles) |
| ring, rule                    | `border`                                      |

The failed line's row is filled only where `faint(error)` is mixed from the terminal's colours. Where they are unknown, or there are 16 or none, a fill would hide the colours of the code, so the bar and the bold number mark the line alone.

## Degradation

`NO_COLOR` reverses the chosen row, and the bar and a bold number are what is left of the failed line:

```wireframe 40x15 id=plain-40
╭─ ✘ TypeError ──────────── [Copy  c] ─╮
│ 'NoneType' object is not             │
│ subscriptable                        │
│                                      │
│▌ main                     draw.py:23 │
│  <module>                 draw.py:31 │
│  ▸ 2 library frames                  │
│ ─────────────── main ─────────────── │
│  21 │ def main():                    │
│  22 │     for harbour in harbours:   │
│  23 ▌         colour =               │
│     ▌           harbour["lamp"]      │
│     ▌           ["colour"]           │
│  24 │         draw(harbour, colour)  │
╰──────────────────────────────────────╯
```

```text
Callouts (40x14, 0-based):
1. r4 c1-c6 Chosen frame -- the row is reversed, but for the bar
2. r10-r12 c3-c25 Failed line -- the bar on each of its rows
```

ASCII:

```wireframe 40x15 id=ascii-40
+- [!!] TypeError --------- [Copy  c] -+
| 'NoneType' object is not             |
| subscriptable                        |
|                                      |
|> main                     draw.py:23 |
|  <module>                 draw.py:31 |
|  + 2 library frames                  |
| --------------- main --------------- |
|  21 | def main():                    |
|  22 |     for harbour in harbours:   |
|  23 >         colour =               |
|     >           harbour["lamp"]      |
|     >           ["colour"]           |
|  24 |         draw(harbour, colour)  |
+--------------------------------------+
```

```text
Callouts (40x14, 0-based):
1. r4 c1-c6 Chosen frame -- `>` for the bar
2. r10-r12 c3-c25 Failed line -- `>` as well, inside the code
3. r6 c3-c20 Library run -- `+` folded, `-` open
```

## Requirements

- `stacktrace sends one select and one activate for a double-click on the frame below the chosen one` (Mouse table)
- `stacktrace keeps a fill on the chosen frame without the focus` (States)
- `a call without code keeps the rule and says there is no source` (Shape)
- `the calls hold still and the rule names the chosen one` (Shape)
- `stacktrace copies the trace on c` (Key table)
- `stacktrace keeps the colours of the source on the failed line` (Colour)
- `stacktrace keeps the cursor in sight in a view with fewer rows than it likes` (In less height)
- `stacktrace keeps the line number and some of the function beside a long file` (Shape)
- `stacktrace marks the failed line of source that keeps its line breaks` (Shape)
- `split puts the source level with the chosen call` (Shape)
