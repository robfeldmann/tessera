---
kind: view
status: wireframed
wire: stacktrace
swift: Stacktrace
page: Work
group: work
milestone: 5
cells: fallback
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

For the output of a run use [Text](text.md) or [Ansi](ansi.md); for a file on its own use [Code](code.md).

## Prior art

- **Python.** Its [traceback](https://docs.python.org/3/library/traceback.html) prints the line of code under each call. Copy that; reject its order, which puts the failing call last, since here the list may be cut off at the bottom.
- **[Rich](https://rich.readthedocs.io/en/stable/traceback.html)** shows a few lines around each call, points at the one that failed, and can leave out the frames of named libraries. Copy the pointer and the folded libraries; reject code for every frame at once.
- **Xcode** lists the calls beside the source and shows the source of the one that is selected. Copy it for `split`.

## Anatomy

The `frames` look: why draw.py stopped at the last harbour.

```wireframe 80x11 id=anatomy
╭─ ✘ TypeError ──────────────────────────────────────────────────── ▐Copy  c▌ ─╮
│ 'NoneType' object is not subscriptable                                       │
│                                                                              │
│▌ main                                                             draw.py:23 │
│    21  def main():                                                           │
│    22      for harbour in harbours:                                          │
│  ▌ 23          colour = harbour["lamp"]["colour"]                            │
│    24          draw(harbour, colour)                                         │
│  <module>                                                         draw.py:31 │
│  ▸ 2 library frames                                                          │
╰──────────────────────────────────────────────────────────────────────────────╯
```

```text
Callouts (80x11, 0-based):
1. r0 c3-c13 Error -- the mark and the type of the error, in `error`; the type is bold
2. r0 c68-c76 Copy -- a [Button](button.md) with its key; it takes the whole trace as text
3. r1 c2-c39 Message -- `primary`; content, wraps
4. r3 c1-c6 Chosen frame -- the bar in `accent` and the row on `selection.fill`; the function in bold
5. r3 c68-c77 Place -- the file in `secondary`, the line bold, at the right edge
6. r4-r7 c5-c78 Code -- the lines the program gives for the chosen frame, with their numbers
7. r6 c3-c78 Failed line -- a bar in `error` on `faint(error)`
8. r8 c3-c10 Frame -- a call in the reader's own code
9. r9 c3-c20 Library run -- calls that are not the reader's, folded to one row
```

```text
── chars ──
╭─ ✘ TypeError ──────────────────────────────────────────────────── ▐Copy  c▌ ─╮
│ 'NoneType' object is not subscriptable                                       │
│                                                                              │
│▌ main                                                             draw.py:23 │
│    21  def main():                                                           │
│    22      for harbour in harbours:                                          │
│  ▌ 23          colour = harbour["lamp"]["colour"]                            │
│    24          draw(harbour, colour)                                         │
│  <module>                                                         draw.py:31 │
│  ▸ 2 library frames                                                          │
╰──────────────────────────────────────────────────────────────────────────────╯
── style ──
rr.e.EEEEEEEEE.rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr.cBBBBBBBc.rr
r.pppppppppp.pppppp.pp.ppp.ppppppppppppp.......................................r
r..............................................................................r
rMLLLLLlllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllmmmmmmmLLL.r
r....ss..KKK.yyyyPPP...........................................................r
r....ss......KKK.ppppppp.KK.ppppppppP..........................................r
r..zzNNZZZZZZZZZZZZZZZZZZZZZZZZZZRQQQQQQRRQQQQQQQQRZZZZZZZZZZZZZZZZZZZZZZZZZZZZr
r....ss..........yyyyPpppppppP.ppppppP.........................................r
r..pppppppp.........................................................sssssssbbb.r
r..s.s.sssssss.ssssss..........................................................r
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
── legend ──
.  default
r  fg=border -- a line or an empty track
e  fg=error -- an error
E  fg=error bold -- the type of the error
c  fg=surface -- the caps of the button
B  fg=primary bg=surface -- the label of the button
p  fg=primary -- text
M  fg=accent bg=selection.fill -- the bar of the chosen row
L  fg=primary bg=selection.fill bold -- the function and the line of the chosen frame
l  fg=primary bg=selection.fill -- the chosen row
m  fg=secondary bg=selection.fill -- the file of the chosen frame
s  fg=secondary -- a file, a line number, or a folded run
K  fg=syntax.keyword -- a keyword
y  fg=syntax.function -- a function name
P  fg=syntax.punctuation -- punctuation
z  fg=error bg=faint(error) -- the bar of the line that failed
N  fg=error bg=faint(error) bold -- the number of the line that failed
Z  fg=syntax.plain bg=faint(error) -- the line that failed
R  fg=syntax.punctuation bg=faint(error) -- punctuation on the line that failed
Q  fg=syntax.string bg=faint(error) -- a string on the line that failed
b  fg=primary bold -- the line number of a place
```

- **Order.** The call that failed is first, and each row was called by the one below it.
- **Frame.** The ring is that of a [Card](card.md), with the error as its head.
- **Colour of the code.** `lang` picks the highlighter, as in [Code](code.md); on the failed line the highlighting stays.

## Shape

| `variant`          | Looks like                                                     | For                                      |
| ------------------ | -------------------------------------------------------------- | ---------------------------------------- |
| `frames` (default) | a card: the error, the calls, and code under the chosen one    | a failed run among other results         |
| `split`            | the error over the calls at the left and the code at the right | a page about the failure                 |
| `mono`             | plain lines                                                    | a log, or a trace to be pasted elsewhere |

- **Own and library frames.** `app` is false for a call into a library; a frame without it counts as the reader's own. Neighbours of that sort fold into one row, which says how many it holds, and one alone folds too. A run that holds the chosen frame is open; a person may still fold it, and it opens again when the choice moves, the list is new or `variant` changes. `mono` never folds.
- **Place.** The last part of the path and the line. The directories stand before the file, in `secondary`, when the row has room for all of them.
- **Code.** `code` holds the lines, `start` the number of the first, 1 when it is missing, and `line` the one that failed, else the line of the frame. In `frames` a frame without code opens nothing. `split` says `There is no source to show here` in its place.
- **No name.** A frame whose `fn` is empty reads `<anonymous>`.
- **Which frame first.** That of `selected`; where it is missing, below 0 or past the list, the first of the reader's own; where all are a library's, the first of all, with its run unfolded.
- **Column.** `mono` and Copy give it. `split` has no head over its code, since the place already stands in the list.
- **Copy** gives `type: message`, `Error` without either, then every frame, the folded ones too, as four spaces and `at fn (file:line:col)` with the full path. What the program left out is left out.

## State model

| State        | Owner     | Type                        | Reset or clamp rule                                                                         |
| ------------ | --------- | --------------------------- | ------------------------------------------------------------------------------------------- |
| `error`      | program   | type and message            | redrawn with each update                                                                    |
| `frames`     | program   | list, the failed call first | a new list folds its library runs again, but for the run of the chosen frame                |
| `selected`   | program   | frame number, or none       | see Shape for one that is missing or out of range                                           |
| chosen frame | NodeState | frame number                | covers `selected` from a person's choice until the program changes that; see below          |
| run open     | NodeState | `Bool` for each run         | folded at first, but for the run of the chosen frame                                        |
| cursor       | NodeState | frame or run                | follows the chosen frame; the last row that starts no later than its own, when its own goes |

- **A new list** is one with other calls: another number of frames, or a frame that differs in function, file, line, column or whose code it is. Code that arrives for a call makes no new list.
- **An echo.** A `selected` that only answers an earlier `select` of the person's is not a change, and leaves the later choice. A program that never answers cannot be told from a late one, so a `selected` it states later with a frame the person chose may be taken for an echo.
- **The choice through a new list** stays with its number, and is dropped where the list no longer has it.

## States

### At 40 columns

```wireframe 40x15 id=frames-40
╭─ ✘ TypeError ──────────── ▐Copy  c▌ ─╮
│ 'NoneType' object is not             │
│ subscriptable                        │
│                                      │
│▌ main                     draw.py:23 │
│    21  def main():                   │
│    22      for harbour in harbours:  │
│  ▌ 23          colour =              │
│  ▌               harbour["lamp"][    │
│  ▌               "colour"]           │
│    24          draw(harbour,         │
│                colour)               │
│  <module>                 draw.py:31 │
│  ▸ 2 library frames                  │
╰──────────────────────────────────────╯
```

```text
Callouts (40x15, 0-based):
1. r1-r2 c2-c25 Message -- wraps
2. r7-r9 c3-c38 Failed line -- wraps under its own indent with the bar beside every row and the number on the first
```

### Without focus, and with a run open

The frame here comes without code, so nothing opens below it.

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
rr.e.EEEEEEEEE.rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr.cBBBBBBBc.rr
r.pppppppppp.pppppp.pp.ppp.ppppppppppppp.......................................r
r..............................................................................r
rjIIIIIiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiiijjjjjjjIII.r
r..pppppppp.........................................................sssssssbbb.r
r..s.s.sssssss.ssssss..........................................................r
r....sssssssss.................................sssssssssssssssssssssssssssssss.r
r....sssssssssssssssssss......................ssssssssssssssssssssssssssssssss.r
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
── legend ──
.  default
r  fg=border -- a line or an empty track
e  fg=error -- an error
E  fg=error bold -- the type of the error
c  fg=surface -- the caps of the button
B  fg=primary bg=surface -- the label of the button
p  fg=primary -- text
j  fg=secondary bg=selection.inactive -- the bar or the file of the chosen row without the focus
I  fg=primary bg=selection.inactive bold -- the function and the line of the chosen frame without the focus
i  fg=primary bg=selection.inactive -- the chosen row without the focus
s  fg=secondary -- a file or a library frame
b  fg=primary bold -- the line number of a place
```

### Cursor on a library run

The chosen frame keeps its code and the look it has without the focus, so the code still shows whose it is.

```wireframe 40x11 id=run-40
╭─ ✘ TypeError ──────────── ▐Copy  c▌ ─╮
│ 'NoneType' object is not             │
│ subscriptable                        │
│                                      │
│▌ main                     draw.py:23 │
│  ▌ 23          colour =              │
│  ▌               harbour["lamp"][    │
│  ▌               "colour"]           │
│  <module>                 draw.py:31 │
│▌ ▸ 2 library frames                  │
╰──────────────────────────────────────╯
```

```text
Callouts (40x11, 0-based):
1. r4 c1-c6 Chosen frame -- `selection.inactive`, the bar in `secondary`
2. r9 c1-c20 Cursor -- the bar in `accent` on `selection.fill`
```

```text
── chars ──
╭─ ✘ TypeError ──────────── ▐Copy  c▌ ─╮
│ 'NoneType' object is not             │
│ subscriptable                        │
│                                      │
│▌ main                     draw.py:23 │
│  ▌ 23          colour =              │
│  ▌               harbour["lamp"][    │
│  ▌               "colour"]           │
│  <module>                 draw.py:31 │
│▌ ▸ 2 library frames                  │
╰──────────────────────────────────────╯
── style ──
rr.e.EEEEEEEEE.rrrrrrrrrrrr.cBBBBBBBc.rr
r.pppppppppp.pppppp.pp.ppp.............r
r.ppppppppppppp........................r
r......................................r
rjIIIIIiiiiiiiiiiiiiiiiiiiiijjjjjjjIII.r
r..zzNNZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZr
r..zzZZZZZZZZZZZZZZZZZZZZZRQQQQQQRRZZZZr
r..zzZZZZZZZZZZZZZZQQQQQQQQRZZZZZZZZZZZr
r..pppppppp.................sssssssbbb.r
rMmmmmmmmmmmmmmmmmmmmllllllllllllllllllr
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
── legend ──
.  default
r  fg=border -- a line or an empty track
e  fg=error -- an error
E  fg=error bold -- the type of the error
c  fg=surface -- the caps of the button
B  fg=primary bg=surface -- the label of the button
p  fg=primary -- text
j  fg=secondary bg=selection.inactive -- the bar or the file of the chosen row without the focus
I  fg=primary bg=selection.inactive bold -- the function and the line of the chosen frame without the focus
i  fg=primary bg=selection.inactive -- the chosen row without the focus
z  fg=error bg=faint(error) -- the bar of the line that failed
N  fg=error bg=faint(error) bold -- the number of the line that failed
Z  fg=syntax.plain bg=faint(error) -- the line that failed
R  fg=syntax.punctuation bg=faint(error) -- punctuation on the line that failed
Q  fg=syntax.string bg=faint(error) -- a string on the line that failed
s  fg=secondary -- a file or a folded run
b  fg=primary bold -- the line number of a place
M  fg=accent bg=selection.fill -- the bar of the chosen row
m  fg=secondary bg=selection.fill -- the run under the cursor
l  fg=primary bg=selection.fill -- the chosen row
```

### Long error

```wireframe 40x8 id=long-40
╭─ ✘ json.decoder.JSONDe… ─ ▐Copy  c▌ ─╮
│ json.decoder.JSONDecodeError         │
│ Expecting ',' delimiter: line 14     │
│ column 5 (char 212) in               │
│ harbours.json                        │
│                                      │
│  <module>                  draw.py:9 │
╰──────────────────────────────────────╯
```

```text
Callouts (40x8, 0-based):
1. r0 c5-c24 Error -- cut in the edge
2. r1 c2-c29 Type -- repeated whole above the message when the edge has cut it
```

> Wrap exception (rule 1): the type in the edge is one row, as every card head; it is repeated in full below.

### Split at 100 and 40 columns

```wireframe 100x6 id=split-100
✘ TypeError  'NoneType' object is not subscriptable                                        ▐Copy  c▌

▌ main               draw.py:23   │ 21  def main():
  <module>           draw.py:31   │ 22      for harbour in harbours:
  ▸ 2 library frames              │▌23          colour = harbour["lamp"]["colour"]
                                  │ 24          draw(harbour, colour)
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

▌ main               draw.py:23   │ 21  def main():
  <module>           draw.py:31   │ 22      for harbour in harbours:
  ▸ 2 library frames              │▌23          colour = harbour["lamp"]["colour"]
                                  │ 24          draw(harbour, colour)
── style ──
e.EEEEEEEEE..pppppppppp.pppppp.pp.ppp.ppppppppppppp........................................cBBBBBBBc
.
MLLLLLLLLLLLLLLLLLLLLmmmmmmmLLLL..r.ss..KKK.yyyyPPP
..pppppppp...........sssssssbbb...r.ss......KKK.ppppppp.KK.ppppppppP
..s.s.sssssss.ssssss..............rzNNZZZZZZZZZZZZZZZZZZZZZZZZZZRQQQQQQRRQQQQQQQQRZZZZZZZZZZZZZZZZZZ
..................................r.ss..........yyyyPpppppppP.ppppppP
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
R  fg=syntax.punctuation bg=faint(error) -- punctuation on the line that failed
Q  fg=syntax.string bg=faint(error) -- a string on the line that failed
```

Under 60 columns the code moves below the frames:

```wireframe 40x13 id=split-40
✘ TypeError  'NoneType' object is not
  subscriptable
▐Copy  c▌

▌ main                        draw.py:23
  <module>                    draw.py:31
  ▸ 2 library frames
────────────────────────────────────────
 21  def main():
 22      for harbour in harbours:
▌23          colour = harbour["lamp"]
▌              ["colour"]
 24          draw(harbour, colour)
```

```text
Callouts (40x13, 0-based):
1. r7 c0-c39 Rule -- lies between the frames and the code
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
eeeeeeeeee.eeeeeeeeee.eeeeee.ee.eee.eeeeeeeeeeeee......................cBBBBBBBc
Mlllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllll
....pp.pppppppp.pppppppppppppp
....ss.sssssssss.sssssssssssssssssssssssssssssssssss
....ss.sssssssssssssssssss.sssssssssssssssssssssssssssssssssssss
── legend ──
.  default
e  fg=error -- an error
c  fg=surface -- the caps of the button
B  fg=primary bg=surface -- the label of the button
M  fg=accent bg=selection.fill -- the bar of the chosen row
l  fg=primary bg=selection.fill -- the chosen row
p  fg=primary -- text
s  fg=secondary -- a library frame
```

```wireframe 40x8 id=mono-40
TypeError: 'NoneType' object is not
subscriptable
▌   at main (draw.py:23:18)
    at <module> (draw.py:31:1)
    at _run_code
      (/usr/lib/python3.12/runpy.py:88:5
      )
▐Copy  c▌
```

```text
Callouts (40x8, 0-based):
1. r4-r6 c4-c39 Library frames -- the place moves below the function and then breaks where the row ends
2. r7 c0-c8 Copy -- below, where the first row has no room
```

### Empty

Without frames the card holds the error and its message. Without an error it says `Error` and draws the frames.

## Key table

The stacktrace takes the focus as one view.

| Key          | Precondition             | Effect                                                                       | Consumed |
| ------------ | ------------------------ | ---------------------------------------------------------------------------- | -------- |
| ↓, ↑         | another row there        | moves the cursor; a frame it reaches is chosen: `select`, if it was not      | yes      |
| ↓, ↑         | on the last or first row | goes on to the page                                                          | no       |
| Home, End    | always                   | first or last row, choosing as ↓ and ↑ do                                    | yes      |
| Enter        | on a frame               | sends `activate` with the frame, after `select` if it was not the chosen one | yes      |
| Enter, Space | on a library run         | unfolds or folds it                                                          | yes      |
| →, ←         | on a library run         | unfolds it, folds it                                                         | yes      |
| ←            | on a frame inside a run  | goes to the row of the run                                                   | yes      |
| c            | always                   | copies the whole trace                                                       | yes      |
| Ctrl-c       | text is selected         | the terminal's own copy; the kind does nothing                               | no       |

- **`activate`.** The kind opens no file. The program does, at the line and the column of the frame it is sent, in whatever editor it knows.
- **`c`** is bound by the button that shows it, so it works without the focus too, as for every [Button](button.md). Of several traces on a page the one with the focus answers, else the first in sight.
- **On a run** the chosen frame and its code stay as they were.

## Mouse table

Regions are the callouts of `anatomy`.

| Event                | Region      | Precondition | Effect                                                                               | Consumed |
| -------------------- | ----------- | ------------ | ------------------------------------------------------------------------------------ | -------- |
| click                | Frame       | always       | takes the focus and chooses it: `select`, for the chosen one too                     | yes      |
| double-click         | Frame       | always       | `activate` with the frame its first press chose; a third click or later does nothing | yes      |
| click                | Library run | always       | unfolds or folds it; the choice stays, and the cursor, unless its row folds away     | yes      |
| click                | Copy        | always       | copies the whole trace                                                               | yes      |
| click                | Code        | always       | nothing                                                                              | no       |
| wheel-up, wheel-down | Code        | always       | scrolls the page                                                                     | no       |

In `frames` the first press closes the code above and so moves the frame away from the pointer. The second press of a double-click therefore goes to the frame the first one chose, whatever row is under the pointer by then. It does so through a new list only where that number is still the same function, file, line and column; otherwise it is a click of its own.

## Colour

| Part                          | Role                                          |
| ----------------------------- | --------------------------------------------- |
| mark, type                    | `error`, the type bold                        |
| message, function             | `primary`                                     |
| file, library frames, numbers | `secondary`                                   |
| line of a place               | `primary` bold                                |
| chosen frame                  | bar `accent`, row `selection.fill`            |
| the same without focus        | bar `secondary`, row `selection.inactive`     |
| failed line                   | bar `error`, row `faint(error)`               |
| code                          | the [syntax roles](../tokens.md#syntax-roles) |
| ring, rule                    | `border`                                      |

## Degradation

`NO_COLOR` reverses the chosen row, and the bar and a bold number are what is left of the failed line:

```wireframe 40x12 id=plain-40
╭─ ✘ TypeError ──────────── [Copy  c] ─╮
│ 'NoneType' object is not             │
│ subscriptable                        │
│                                      │
│▌ main                     draw.py:23 │
│    22      for harbour in harbours:  │
│  ▌ 23          colour =              │
│  ▌               harbour["lamp"][    │
│  ▌               "colour"]           │
│  <module>                 draw.py:31 │
│  ▸ 2 library frames                  │
╰──────────────────────────────────────╯
```

```text
Callouts (40x12, 0-based):
1. r4 c1-c6 Chosen frame -- the row is reversed, but for the bar
2. r6-r8 c3-c25 Failed line -- the bar on each of its rows
```

ASCII:

```wireframe 40x12 id=ascii-40
+- [!!] TypeError --------- [Copy  c] -+
| 'NoneType' object is not             |
| subscriptable                        |
|                                      |
|> main                     draw.py:23 |
|    22      for harbour in harbours:  |
|  > 23          colour =              |
|  >               harbour["lamp"][    |
|  >               "colour"]           |
|  <module>                 draw.py:31 |
|  + 2 library frames                  |
+--------------------------------------+
```

```text
Callouts (40x12, 0-based):
1. r4 c1-c6 Chosen frame -- `>` for the bar
2. r6-r8 c3-c25 Failed line -- `>` as well, inside the code
3. r10 c3-c20 Library run -- `+` folded, `-` open
```

## Requirements

- `stacktrace sends one select and one activate for a double-click on the frame below the chosen one` (Mouse table)
- `stacktrace keeps a fill on the chosen frame without the focus` (States)
- `stacktrace opens nothing below a frame without code` (Shape)
- `stacktrace copies the trace on c` (Key table)

## Open questions

- **Code in the card.** Proposed: the chosen frame opens its code in place, because the failing line is what the reader came for, and a teacher sees it without another step. Its price is that the calls below the chosen one move each time another is chosen. (owner to weigh) The alternative keeps the card to one row for each call and leaves code to `split`; nothing moves, and three failures fit on a page:

```text standalone
── chars ──
╭─ ✘ TypeError ──────────────────────────────────────────────────── ▐Copy  c▌ ─╮
│ 'NoneType' object is not subscriptable                                       │
│                                                                              │
│▌ main                                                             draw.py:23 │
│  <module>                                                         draw.py:31 │
│  ▸ 2 library frames                                                          │
╰──────────────────────────────────────────────────────────────────────────────╯
── style ──
rr.e.EEEEEEEEE.rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr.cBBBBBBBc.rr
r.pppppppppp.pppppp.pp.ppp.ppppppppppppp.......................................r
r..............................................................................r
rMLLLLLlllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllmmmmmmmLLL.r
r..pppppppp.........................................................sssssssbbb.r
r..s.s.sssssss.ssssss..........................................................r
rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
── legend ──
.  default
r  fg=border -- a line or an empty track
e  fg=error -- an error
E  fg=error bold -- the type of the error
c  fg=surface -- the caps of the button
B  fg=primary bg=surface -- the label of the button
p  fg=primary -- text
M  fg=accent bg=selection.fill -- the bar of the chosen row
L  fg=primary bg=selection.fill bold -- the function and the line of the chosen frame
l  fg=primary bg=selection.fill -- the chosen row
m  fg=secondary bg=selection.fill -- the file of the chosen frame
s  fg=secondary -- quiet text
b  fg=primary bold -- the line number of a place
```
