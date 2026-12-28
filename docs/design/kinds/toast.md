---
kind: view
status: implemented
wire: toast
swift: Toast
page: Chrome
group: chrome
milestone: 3
cells: drawn
described: true
props:
- action
- label
- sub
- text
- ttl
---

# Toast

A transient notice: one line in a ring low on the screen, which leaves without being dismissed.

TSP reference: `elements/chrome.md#toast`.

A toast says that something the person did has worked, or has not, where nothing on screen would otherwise show it. It is never the only place a failure shows: a toast goes away, so a failure that needs work stays on the page ([the four states](../guide.md#the-four-states)).

## Anatomy

A rounded ring in the tone's colour around one row: the tone's mark, a blank, the message, two blanks, the detail (`sub`) in `secondary`, and two blanks and a button when there is an `action`. One blank stands inside each edge.

- **Where.** Centred, its last row on the row above the dock, and where there is no dock, on the bottom row of the window. When the view with focus is under that place, the toast goes to the window's second row, so it does not cover the caret when it moves; at the top it stays, even if focus follows. A toast that shows moves there at once when focus moves under it, so it moves at most once and its time does not start again. A short window takes its ring before the row it keeps clear above itself, so it stands without the ring directly above the dock.
- **How wide.** Its content, at most 70 columns and never wider than the window. A `sub` that does not fit on the row goes under the message, one line, cut with `…`. A message that does not fit wraps to at most three rows. A button that would leave the message less than 16 columns, or less than all of a shorter one, goes under the message and its detail, at the right, so a label is cut only when the button is wider than the whole notice. (owner to weigh) The alternative keeps the button on the row and cuts its label.
- **Over the page.** [As every layer](overlay.md#over-the-page): the terminal's own background, no shadow, the page unchanged around it. It is drawn over an open menu or dialog.
- **One at a time.** A new toast takes the place of the one that shows, at once. None waits. A success can so be lost behind the toast that follows it.

| Tone                   | Mark | ASCII  | Role      | Stays |
| ---------------------- | ---- | ------ | --------- | ----- |
| `success`, the default | ✔    | `[ok]` | `success` | 2.2 s |
| `info`                 | ℹ    | `(i)`  | `info`    | 5.2 s |
| `accent`               | ℹ    | `(i)`  | `accent`  | 5.2 s |
| `warning`              | ⚠    | `[!]`  | `warning` | 5.2 s |
| `error`                | ✘    | `[!!]` | `error`   | 5.2 s |

A `ttl` may make a toast leave sooner, never later. The reference draws `warning` as a success and `error` with the warning mark; here each has the mark it has everywhere else, because without colour the mark is all that tells them apart.

## The layer rule

Toast departs from [the layer rule](overlay.md#the-layer-rule): it takes no focus and no key, so Escape goes to the page or to the layer under it. A press beside it reaches the page. A press on it takes it down and goes no further.

## States

The page is a settings form with its buttons in the dock.

### default

`Saved`, success, 2 s.

```wireframe 80x15 id=default-80
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys                                                       ▾
                                  ╭─────────╮
   Log level   info               │ ✔ Saved │                                 ▾
                                  ╰─────────╯
▐Save  ⌃ s▌   Discard
```

```text
Callouts (80x15, 0-based):
1. r11-r13 c34-c44  Toast -- a ring in the tone's colour over the terminal's own background; no shadow
2. r12 c36          Mark -- the tone's mark, so the tone never rests on colour
3. r12 c38-c42      Text -- the message in `primary`; `sub` follows in `secondary`
4. r14 c0-c79       Dock -- never covered
5. r0-r10 c0-c79    Beside -- the page: live, with its colours, and it keeps focus
```

```text
── chars ──
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys                                                       ▾
                                  ╭─────────╮
   Log level   info               │ ✔ Saved │                                 ▾
                                  ╰─────────╯
▐Save  ⌃ s▌   Discard
── style ──
bbbbbbbb..dddddddd

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu
..................................ggggggggggg
..............uuuuuuuuuuuuuuuuuuuug.g.......guuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu
..................................ggggggggggg
APPPPQQQQQA
── legend ──
.  default
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
g  fg=success -- the success tone
```

```wireframe 40x15 id=default-40
Settings  vale-api

        Name   vale-api

      Region   eu-west-1              ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys               ▾
              ╭─────────╮
   Log level  │ ✔ Saved │             ▾
              ╰─────────╯
▐Save  ⌃ s▌   Discard
```

```wireframe 34x15 id=default-34
Settings  vale-api

        Name   vale-api

      Region   eu-west-1        ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys         ▾
           ╭─────────╮
   Log leve│ ✔ Saved │          ▾
           ╰─────────╯
▐Save  ⌃ s▌   Discard
```

### default-step-1

An error with a detail. At 40 columns the detail goes under the message; at 34 a longer one is cut.

```wireframe 80x15 id=error-80
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys                                                       ▾
                 ╭────────────────────────────────────────────╮
   Log level   in│ ✘ Sync stalled  disk full: /Users/dev/vale │               ▾
                 ╰────────────────────────────────────────────╯
▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys                                                       ▾
                 ╭────────────────────────────────────────────╮
   Log level   in│ ✘ Sync stalled  disk full: /Users/dev/vale │               ▾
                 ╰────────────────────────────────────────────╯
▐Save  ⌃ s▌   Discard
── style ──
bbbbbbbb..dddddddd

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu
.................eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee
..............uuue.e...............dddd.ddddd.ddddddddddddddd.euuuuuuuuuuuuuuuvu
.................eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee
APPPPQQQQQA
── legend ──
.  default
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
e  fg=error -- the error tone
```

```wireframe 40x15 id=error-40
Settings  vale-api

        Name   vale-api

      Region   eu-west-1              ▾

       Owner   platform

     Timeout   30 s

    ╭──────────────────────────────╮  ▾
    │ ✘ Sync stalled               │
   L│   disk full: /Users/dev/vale │  ▾
    ╰──────────────────────────────╯
▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  vale-api

        Name   vale-api

      Region   eu-west-1              ▾

       Owner   platform

     Timeout   30 s

    ╭──────────────────────────────╮  ▾
    │ ✘ Sync stalled               │
   L│   disk full: /Users/dev/vale │  ▾
    ╰──────────────────────────────╯
▐Save  ⌃ s▌   Discard
── style ──
bbbbbbbb..dddddddd

..............uuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuvu

..............uuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuu

....eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeuuvu
....e.e............................e
....e...dddd.ddddd.ddddddddddddddd.euuvu
....eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee
APPPPQQQQQA
── legend ──
.  default
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
e  fg=error -- the error tone
```

```wireframe 34x15 id=error-34
Settings  vale-api

        Name   vale-api

      Region   eu-west-1        ▾

       Owner   platform

     Timeout   30 s

╭────────────────────────────────╮
│ ✘ Sync stalled                 │
│   disk full: /Users/dev/vale/… │
╰────────────────────────────────╯
▐Save  ⌃ s▌   Discard
```

### default-step-2

An info toast, 1.5 s.

```wireframe 80x15 id=info-80
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys                                                       ▾
                               ╭────────────────╮
   Log level   info            │ ℹ Build passed │                             ▾
                               ╰────────────────╯
▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys                                                       ▾
                               ╭────────────────╮
   Log level   info            │ ℹ Build passed │                             ▾
                               ╰────────────────╯
▐Save  ⌃ s▌   Discard
── style ──
bbbbbbbb..dddddddd

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu
...............................nnnnnnnnnnnnnnnnnn
..............uuuuuuuuuuuuuuuuun.n..............nuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu
...............................nnnnnnnnnnnnnnnnnn
APPPPQQQQQA
── legend ──
.  default
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
n  fg=info -- the info tone
```

```wireframe 40x15 id=info-40
Settings  vale-api

        Name   vale-api

      Region   eu-west-1              ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys               ▾
           ╭────────────────╮
   Log leve│ ℹ Build passed │         ▾
           ╰────────────────╯
▐Save  ⌃ s▌   Discard
```

### default-step-3

The accent tone: the info toast in `accent`.

```wireframe 80x15 id=accent-80
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys                                                       ▾
                               ╭───────────────╮
   Log level   info            │ ℹ Link copied │                              ▾
                               ╰───────────────╯
▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys                                                       ▾
                               ╭───────────────╮
   Log level   info            │ ℹ Link copied │                              ▾
                               ╰───────────────╯
▐Save  ⌃ s▌   Discard
── style ──
bbbbbbbb..dddddddd

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu
...............................kkkkkkkkkkkkkkkkk
..............uuuuuuuuuuuuuuuuuk.k.............kuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu
...............................kkkkkkkkkkkkkkkkk
APPPPQQQQQA
── legend ──
.  default
k  fg=accent -- icons, checks and scroll thumbs
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
```

```wireframe 40x15 id=accent-40
Settings  vale-api

        Name   vale-api

      Region   eu-west-1              ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys               ▾
           ╭───────────────╮
   Log leve│ ℹ Link copied │          ▾
           ╰───────────────╯
▐Save  ⌃ s▌   Discard
```

### default-step-4

A warning with a detail.

```wireframe 80x15 id=warning-80
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys                                                       ▾
                          ╭─────────────────────────╮
   Log level   info       │ ⚠ Sync queued  vale-api │                         ▾
                          ╰─────────────────────────╯
▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys                                                       ▾
                          ╭─────────────────────────╮
   Log level   info       │ ⚠ Sync queued  vale-api │                         ▾
                          ╰─────────────────────────╯
▐Save  ⌃ s▌   Discard
── style ──
bbbbbbbb..dddddddd

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu
..........................wwwwwwwwwwwwwwwwwwwwwwwwwww
..............uuuuuuuuuuuuw.w..............dddddddd.wuuuuuuuuuuuuuuuuuuuuuuuuuvu
..........................wwwwwwwwwwwwwwwwwwwwwwwwwww
APPPPQQQQQA
── legend ──
.  default
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
w  fg=warning -- the warning tone
```

```wireframe 40x15 id=warning-40
Settings  vale-api

        Name   vale-api

      Region   eu-west-1              ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys               ▾
      ╭─────────────────────────╮
   Log│ ⚠ Sync queued  vale-api │     ▾
      ╰─────────────────────────╯
▐Save  ⌃ s▌   Discard
```

### With an action

`label` names a button and `action` is the id it sends. The key on it is one the program binds, since a toast takes none; without a key the button is for the pointer only, so the same action must be somewhere on the page.

```wireframe 80x15 id=action-80
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys                                                       ▾
                      ╭─────────────────────────────────╮
   Log level   info   │ ✔ Region changed  ▐Undo  ⌃ ⇧ z▌ │                     ▾
                      ╰─────────────────────────────────╯
▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys                                                       ▾
                      ╭─────────────────────────────────╮
   Log level   info   │ ✔ Region changed  ▐Undo  ⌃ ⇧ z▌ │                     ▾
                      ╰─────────────────────────────────╯
▐Save  ⌃ s▌   Discard
── style ──
bbbbbbbb..dddddddd

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu
......................ggggggggggggggggggggggggggggggggggg
..............uuuuuuuug.g.................cuuuuvvvvvvvc.guuuuuuuuuuuuuuuuuuuuuvu
......................ggggggggggggggggggggggggggggggggggg
APPPPQQQQQA
── legend ──
.  default
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
c  fg=surface -- the caps of a raised control, in its fill
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
g  fg=success -- the success tone
```

```wireframe 40x15 id=action-40
Settings  vale-api

        Name   vale-api

      Region   eu-west-1              ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys               ▾
  ╭─────────────────────────────────╮
  │ ✔ Region changed  ▐Undo  ⌃ ⇧ z▌ │ ▾
  ╰─────────────────────────────────╯
▐Save  ⌃ s▌   Discard
```

A label too long to leave the message its 16 columns puts the button on a row of its own.

```wireframe 40x15 id=action-long-40
Settings  vale-api

        Name   vale-api

      Region   eu-west-1              ▾

       Owner   platform

     Timeout   30 s

  ╭──────────────────────────────────╮▾
  │ ✔ Region changed                 │
  │ ▐Restore previous region  ⌃ ⇧ z▌ │▾
  ╰──────────────────────────────────╯
▐Save  ⌃ s▌   Discard
```

### Several toasts

`Saved` shows, then a sync fails. The second takes the first one's place in one frame, with its own width and its own time. Nothing is kept of the first.

```wireframe 80x15 id=several-first-80
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys                                                       ▾
                                  ╭─────────╮
   Log level   info               │ ✔ Saved │                                 ▾
                                  ╰─────────╯
▐Save  ⌃ s▌   Discard
```

```wireframe 80x15 id=several-second-80
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys                                                       ▾
                         ╭───────────────────────────╮
   Log level   info      │ ✘ Sync stalled  disk full │                        ▾
                         ╰───────────────────────────╯
▐Save  ⌃ s▌   Discard
```

```wireframe 40x15 id=several-second-40
Settings  vale-api

        Name   vale-api

      Region   eu-west-1              ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys               ▾
     ╭───────────────────────────╮
   Lo│ ✘ Sync stalled  disk full │    ▾
     ╰───────────────────────────╯
▐Save  ⌃ s▌   Discard
```

### Over a button

This page has its buttons in the page and no dock, so the toast takes the last rows. At 80 columns it misses the buttons; at 40 it lies on `Discard`. A press on a covered cell takes the toast down and does not press the button; the next press does, and the button's key works all along. Put a form's buttons in the dock and this never happens.

```wireframe 80x11 id=over-80
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout   30 s           ╭──────────────────╮
                              │ ✔ Settings saved │
▐Save  ⌃ s▌   Discard         ╰──────────────────╯
```

```text
── chars ──
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout   30 s           ╭──────────────────╮
                              │ ✔ Settings saved │
▐Save  ⌃ s▌   Discard         ╰──────────────────╯
── style ──
bbbbbbbb..dddddddd

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuugggggggggggggggggggguuuuuuuuuuuuuuuuuuuuuuuuuuuuuu
..............................g.g................g
APPPPQQQQQA...................gggggggggggggggggggg
── legend ──
.  default
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
g  fg=success -- the success tone
```

```wireframe 40x11 id=over-40
Settings  vale-api

        Name   vale-api

      Region   eu-west-1              ▾

       Owner   platform

     Timeo╭──────────────────╮
          │ ✔ Settings saved │
▐Save  ⌃ s╰──────────────────╯
```

### At the top

The field with focus is where the toast would lie, so the toast is at the top.

```wireframe 80x11 id=top-80
Settings  vale-api
                                  ╭─────────╮
        Name   vale-api           │ ✔ Saved │
                                  ╰─────────╯
      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout  ▌30 s                                                            ▐

▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  vale-api
                                  ╭─────────╮
        Name   vale-api           │ ✔ Saved │
                                  ╰─────────╯
      Region   eu-west-1                                                      ▾

       Owner   platform

     Timeout  ▌30 s                                                            ▐

▐Save  ⌃ s▌   Discard
── style ──
bbbbbbbb..dddddddd
..................................ggggggggggg
..............uuuuuuuuuuuuuuuuuuuug.g.......guuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu
..................................ggggggggggg
..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

.....HHHHHHH..FuuuussssssssssssssssssssssssssssssssssssssssssssssssssssssssssssF

APPPPQQQQQA
── legend ──
.  default
H  fg=focus bold -- the control that has focus: its edges, and the label of its field
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
g  fg=success -- the success tone
F  fg=focus bg=surface bold -- the focused edge
s  bg=surface -- the well
```

```wireframe 40x11 id=top-40
Settings  vale-api
              ╭─────────╮
        Name  │ ✔ Saved │
              ╰─────────╯
      Region   eu-west-1              ▾

       Owner   platform

     Timeout  ▌30 s                    ▐

▐Save  ⌃ s▌   Discard
```

## ASCII

```wireframe 80x15 id=ascii-80
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      v

       Owner   platform

     Timeout   30 s

      Notify   #deploys                                                       v
               +-----------------------------------------------+
   Log level   | [!!] Sync stalled  disk full: /Users/dev/vale |              v
               +-----------------------------------------------+
[Save  ctrl-s]   Discard
```

```wireframe 40x15 id=ascii-40
Settings  vale-api

        Name   vale-api

      Region   eu-west-1              v

       Owner   platform

     Timeout   30 s

  +---------------------------------+ v
  | [!!] Sync stalled               |
  |      disk full: /Users/dev/vale | v
  +---------------------------------+
[Save  ctrl-s]   Discard
```

## Without colour

The ring and the mark remain. The detail is told from the message by the two blanks between them.

```wireframe 80x15 id=mono-80
Settings  vale-api

        Name  │vale-api                                                        │

      Region  │eu-west-1                                                      ▾│

       Owner  │platform                                                        │

     Timeout  │30 s                                                            │

      Notify  │#deploys                                                       ▾│
                 ╭────────────────────────────────────────────╮
   Log level  │in│ ✘ Sync stalled  disk full: /Users/dev/vale │               ▾│
                 ╰────────────────────────────────────────────╯
▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  vale-api

        Name  │vale-api                                                        │

      Region  │eu-west-1                                                      ▾│

       Owner  │platform                                                        │

     Timeout  │30 s                                                            │

      Notify  │#deploys                                                       ▾│
                 ╭────────────────────────────────────────────╮
   Log level  │in│ ✘ Sync stalled  disk full: /Users/dev/vale │               ▾│
                 ╰────────────────────────────────────────────╯
▐Save  ⌃ s▌   Discard
── style ──
KKKKKKKK..dddddddd



..............................................................................d





..............................................................................d
.................dddddddddddddddddddddddddddddddddddddddddddddd
.................d.................dddd.ddddd.ddddddddddddddd.d...............d
.................dddddddddddddddddddddddddddddddddddddddddddddd
.ZZZZZZZZZ
── legend ──
.  default
K  bold -- the title
d  dim -- `secondary` and the tone: keys, markers, the detail and the ring
Z  bold reverse -- the raised button
```

## Key table

| Key     | Precondition | Effect                                      | Consumed |
| ------- | ------------ | ------------------------------------------- | -------- |
| any key | always       | goes on to the view or the layer with focus | no       |

## Mouse table

Regions are the callouts of `default-80`.

| Event      | Region | Precondition             | Effect                                         | Consumed |
| ---------- | ------ | ------------------------ | ---------------------------------------------- | -------- |
| click      | Toast  | not on its button        | takes the toast down                           | yes      |
| click      | Text   | on the button after it   | sends `action`, then takes the toast down      | yes      |
| click      | Beside | always                   | goes to the page; the toast stays              | no       |
| click      | Toast  | it leaves before release | nothing: no `action`, and nothing for the page | yes      |
| wheel-up   | Toast  | always                   | goes to the page                               | no       |
| wheel-down | Toast  | always                   | goes to the page                               | no       |

The toast has no hover look; its button underlines as a [Button](button.md#mouse-table) does. (owner to weigh) The alternative holds the toast's clock for a pointer resting on it, so a long message can be read.

### Touch

A tap on the toast takes it down, and a tap on the button's own cells runs the button; [`buttonPressArea(_:)`](../guide.md#pressing-a-button-from-the-row-beside-it) applies as on any button, and the ring above and below is not blank, so a press there still takes the toast down.

## What it reports

Nothing when it shows, ends or is taken down. The button sends `action` with the id in `action`. Assistive technology hears the message and the detail once, an error at once and the others when it is idle.

## State model

| State                      | Owner                       | Type                        | Reset or clamp rule                                                   |
| -------------------------- | --------------------------- | --------------------------- | --------------------------------------------------------------------- |
| `text`, `sub`, tone, `ttl` | program                     | props                       | a change to any of them shows the toast again, with its own time      |
| `action`, `label`, key     | program                     | props                       | the same: a change to any of them makes it a new toast                |
| showing                    | runtime, one for the window | a node's id and an end time | cleared by time, by a press, by the node leaving, or by a newer toast |
| already shown              | kind                        | the props last shown        | reset when the node leaves: added again, it shows again               |

Scrolling the node away and back does not show it again. A toast's time counts from when it is first in sight, not from when the node is added, and once started it runs on whether or not the toast is in sight. So a toast the layout hides, as in a `ViewThatFits` choice that does not fit, shows when it comes into sight, and one that was in sight and is hidden past its time does not come back. A change to what it shows starts its own time the same way. A surface that draws the toast itself counts that time, so the program asks for no tick there, and a toast whose time is up is left out of the page the next time the page is sent; with motion off a toast still leaves at its time.

A described surface keeps a toast with a button for 6 s, whatever its tone: the TSP SDK says a toast with an action "then stays 6 s" (`Kinds/Chrome.swift` of swift-tern-sdk). So there the page holds such a toast for 6 s, or its shorter `ttl`; on cells the times are those of the table. The surface draws the button and sends the act as the toast's own event, which runs the action once and takes the toast down.

## Sizing

| Proposal                   | Result                      | Rule                                                                                |
| -------------------------- | --------------------------- | ----------------------------------------------------------------------------------- |
| the node itself            | 0 by 0                      | the notice is in the layer, so the page never moves                                 |
| 80 columns                 | its content, at most 70     | centred                                                                             |
| 40 columns                 | its content, at most 40     | `sub` goes under the message first                                                  |
| 34 columns                 | its content, at most 34     | then `sub` is cut                                                                   |
| the ring                   | needs rows free             | free: the rows less the dock and the one kept clear; a ring takes its lines and two |
| fewer free                 | no ring                     | its lines end on the row above the dock, or on the last; the first row stays clear  |
| fewer free than lines      | its first lines             | a detail or a button on a line below them is not drawn                              |
| no row free                | on the first row            | over the page; in a window of one row, over the dock                                |
| the smallest ringed window | covers the focused last row | from the second row the ring reaches it                                             |

## Colour

| Part       | Role                                              |
| ---------- | ------------------------------------------------- |
| ring, mark | `success`, `info`, `accent`, `warning` or `error` |
| message    | `primary`                                         |
| detail     | `secondary`                                       |
| button     | as [Button](button.md), `default`                 |
| inside     | the terminal's background                         |

## Degradation

- ASCII and no colour: drawn above.
- No motion: it appears and goes in one frame in every mode; the reference's fade has no cell form.
- Inline, with no window to float in, the toast lies over the last rows the program draws.

## Open questions

- **One toast or a stack.** Proposed: one, as the reference has it. (owner to weigh) The alternative stacks up to three upward from the dock, the newest at the bottom, each with its own time; it keeps an error on screen when a success follows, and covers up to nine rows.
- **Focus moving under a toast.** Proposed: the toast moves to the second row at once. (owner to weigh) The alternative leaves it where it is, which moves nothing under a reader's eye but can hide the caret until it goes.
- **Too few rows for every line.** A detail or a button under the message is then not drawn, so the action is out of reach. Proposed: leave it, since only a window of a few rows does that. (owner to weigh) The alternative cuts the message to keep the button.
