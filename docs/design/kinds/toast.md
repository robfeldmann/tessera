---
kind: view
status: wireframed
wire: toast
swift: Toast
page: Chrome
group: chrome
milestone: 3
cells: fallback
described: true
props:
- action
- label
- sub
- text
- ttl
---

# Toast

A transient notice: one line in a ring near the bottom of the window, gone by itself.

TSP reference: `elements/chrome.md#toast`.

A toast says that something the person did has worked, or has not, when the effect is out of sight. It is never the only place a failure shows: a toast goes away, so a failure that needs work stays on the page ([the four states](../guide.md#the-four-states)).

## Anatomy

A rounded ring in the tone's colour around one row: the tone's mark, a blank, the message, two blanks, the detail (`sub`) in `secondary`, and two blanks and a button when there is an `action`. One blank stands inside each edge.

- **Where.** Centred, its last row on the row above the dock, or on the window's last row when there is no dock. When the view with focus is under that place, the toast goes to the window's second row, so it never covers the caret.
- **How wide.** Its content, at most 70 columns and never wider than the window. A `sub` that does not fit on the row goes under the message, one line, cut with `…`. A message that does not fit wraps to at most three rows.
- **Over the page.** [As every layer](overlay.md#over-the-page): the terminal's own background, no shadow, the page unchanged around it. It is drawn over an open menu or dialog.
- **One at a time.** A new toast takes the place of the one that shows, at once. None waits.

| Tone                   | Mark | ASCII  | Role      | Stays |
| ---------------------- | ---- | ------ | --------- | ----- |
| `success`, the default | ✔    | `[ok]` | `success` | 2.2 s |
| `info`                 | ℹ    | `(i)`  | `info`    | 5.2 s |
| `accent`               | ℹ    | `(i)`  | `accent`  | 5.2 s |
| `warning`              | ⚠    | `[!]`  | `warning` | 5.2 s |
| `error`                | ✘    | `[!!]` | `error`   | 5.2 s |

`ttl` can only shorten the stay. The reference draws `warning` as a success and `error` with the warning mark; here each has the mark it has everywhere else, because without colour the mark is all that tells them apart.

## The layer rule

Toast departs from [the layer rule](overlay.md#the-layer-rule): it takes no focus and no key, so Escape goes to the page or to the layer under it. A press beside it reaches the page. A press on it takes it down and goes no further.

## States

The page is a settings form with its buttons in the dock.

### default

`Saved`, success, 2 s.

```wireframe 80x15 id=default-80
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s

Notify      #deploys             ▾
                                  ╭─────────╮
Log level   info                 ▾│ ✔ Saved │
                                  ╰─────────╯
▐Save  ⌃s▌   Discard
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
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s

Notify      #deploys             ▾
                                  ╭─────────╮
Log level   info                 ▾│ ✔ Saved │
                                  ╰─────────╯
▐Save  ⌃s▌   Discard
── style ──
bbbbbbbb..dddddddd

...........uuuuuuuuuuuuuuuuuuuuuuuu

...........uuuuuuuuuuuuuuuuuuuuuuvu

...........uuuuuuuuuuuuuuuuuuuuuuuu

...........uuuuuuuuuuuuuuuuuuuuuuuu

...........uuuuuuuuuuuuuuuuuuuuuuvu
..................................ggggggggggg
...........uuuuuuuuuuuuuuuuuuuuuuvg.g.......g
..................................ggggggggggg
APPPPQQQQA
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
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s

Notify      #deploys             ▾
              ╭─────────╮
Log level   in│ ✔ Saved │        ▾
              ╰─────────╯
▐Save  ⌃s▌   Discard
```

```wireframe 34x15 id=default-34
Settings  acme-api

Name        acme-api

Region      eu-west-1           ▾

Owner       platform

Timeout     30 s

Notify      #deploys            ▾
           ╭─────────╮
Log level  │ ✔ Saved │          ▾
           ╰─────────╯
▐Save  ⌃s▌   Discard
```

### default-step-1

An error with a detail. At 40 columns the detail goes under the message; at 34 it is cut.

```wireframe 80x15 id=error-80
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s

Notify      #deploys             ▾
                 ╭────────────────────────────────────────────╮
Log level   info │ ✘ Sync stalled  disk full: /Users/dev/acme │
                 ╰────────────────────────────────────────────╯
▐Save  ⌃s▌   Discard
```

```text
── chars ──
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s

Notify      #deploys             ▾
                 ╭────────────────────────────────────────────╮
Log level   info │ ✘ Sync stalled  disk full: /Users/dev/acme │
                 ╰────────────────────────────────────────────╯
▐Save  ⌃s▌   Discard
── style ──
bbbbbbbb..dddddddd

...........uuuuuuuuuuuuuuuuuuuuuuuu

...........uuuuuuuuuuuuuuuuuuuuuuvu

...........uuuuuuuuuuuuuuuuuuuuuuuu

...........uuuuuuuuuuuuuuuuuuuuuuuu

...........uuuuuuuuuuuuuuuuuuuuuuvu
.................eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee
...........uuuuuue.e...............dddd.ddddd.ddddddddddddddd.e
.................eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee
APPPPQQQQA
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
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s

Noti╭──────────────────────────────╮
    │ ✘ Sync stalled               │
Log │   disk full: /Users/dev/acme │
    ╰──────────────────────────────╯
▐Save  ⌃s▌   Discard
```

```text
── chars ──
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s

Noti╭──────────────────────────────╮
    │ ✘ Sync stalled               │
Log │   disk full: /Users/dev/acme │
    ╰──────────────────────────────╯
▐Save  ⌃s▌   Discard
── style ──
bbbbbbbb..dddddddd

...........uuuuuuuuuuuuuuuuuuuuuuuu

...........uuuuuuuuuuuuuuuuuuuuuuvu

...........uuuuuuuuuuuuuuuuuuuuuuuu

...........uuuuuuuuuuuuuuuuuuuuuuuu

....eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee
....e.e............................e
....e...dddd.ddddd.ddddddddddddddd.e
....eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee
APPPPQQQQA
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
Settings  acme-api

Name        acme-api

Region      eu-west-1           ▾

Owner       platform

Timeout     30 s

╭────────────────────────────────╮
│ ✘ Sync stalled                 │
│   disk full: /Users/dev/acme/… │
╰────────────────────────────────╯
▐Save  ⌃s▌   Discard
```

### default-step-2

An info toast, 1.5 s.

```wireframe 80x15 id=info-80
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s

Notify      #deploys             ▾
                               ╭────────────────╮
Log level   info               │ ℹ Build passed │
                               ╰────────────────╯
▐Save  ⌃s▌   Discard
```

```text
── chars ──
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s

Notify      #deploys             ▾
                               ╭────────────────╮
Log level   info               │ ℹ Build passed │
                               ╰────────────────╯
▐Save  ⌃s▌   Discard
── style ──
bbbbbbbb..dddddddd

...........uuuuuuuuuuuuuuuuuuuuuuuu

...........uuuuuuuuuuuuuuuuuuuuuuvu

...........uuuuuuuuuuuuuuuuuuuuuuuu

...........uuuuuuuuuuuuuuuuuuuuuuuu

...........uuuuuuuuuuuuuuuuuuuuuuvu
...............................nnnnnnnnnnnnnnnnnn
...........uuuuuuuuuuuuuuuuuuuun.n..............n
...............................nnnnnnnnnnnnnnnnnn
APPPPQQQQA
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
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s

Notify      #deploys             ▾
           ╭────────────────╮
Log level  │ ℹ Build passed │    ▾
           ╰────────────────╯
▐Save  ⌃s▌   Discard
```

### default-step-3

The accent tone: the info toast in `accent`.

```wireframe 80x15 id=accent-80
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s

Notify      #deploys             ▾
                               ╭───────────────╮
Log level   info               │ ℹ Link copied │
                               ╰───────────────╯
▐Save  ⌃s▌   Discard
```

```text
── chars ──
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s

Notify      #deploys             ▾
                               ╭───────────────╮
Log level   info               │ ℹ Link copied │
                               ╰───────────────╯
▐Save  ⌃s▌   Discard
── style ──
bbbbbbbb..dddddddd

...........uuuuuuuuuuuuuuuuuuuuuuuu

...........uuuuuuuuuuuuuuuuuuuuuuvu

...........uuuuuuuuuuuuuuuuuuuuuuuu

...........uuuuuuuuuuuuuuuuuuuuuuuu

...........uuuuuuuuuuuuuuuuuuuuuuvu
...............................kkkkkkkkkkkkkkkkk
...........uuuuuuuuuuuuuuuuuuuuk.k.............k
...............................kkkkkkkkkkkkkkkkk
APPPPQQQQA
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
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s

Notify      #deploys             ▾
           ╭───────────────╮
Log level  │ ℹ Link copied │     ▾
           ╰───────────────╯
▐Save  ⌃s▌   Discard
```

### default-step-4

A warning with a detail.

```wireframe 80x15 id=warning-80
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s

Notify      #deploys             ▾
                          ╭─────────────────────────╮
Log level   info          │ ⚠ Sync queued  acme-api │
                          ╰─────────────────────────╯
▐Save  ⌃s▌   Discard
```

```text
── chars ──
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s

Notify      #deploys             ▾
                          ╭─────────────────────────╮
Log level   info          │ ⚠ Sync queued  acme-api │
                          ╰─────────────────────────╯
▐Save  ⌃s▌   Discard
── style ──
bbbbbbbb..dddddddd

...........uuuuuuuuuuuuuuuuuuuuuuuu

...........uuuuuuuuuuuuuuuuuuuuuuvu

...........uuuuuuuuuuuuuuuuuuuuuuuu

...........uuuuuuuuuuuuuuuuuuuuuuuu

...........uuuuuuuuuuuuuuuuuuuuuuvu
..........................wwwwwwwwwwwwwwwwwwwwwwwwwww
...........uuuuuuuuuuuuuuuw.w..............dddddddd.w
..........................wwwwwwwwwwwwwwwwwwwwwwwwwww
APPPPQQQQA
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
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s

Notify      #deploys             ▾
      ╭─────────────────────────╮
Log le│ ⚠ Sync queued  acme-api │▾
      ╰─────────────────────────╯
▐Save  ⌃s▌   Discard
```

### With an action

`label` names a button and `action` is the id it sends. The key on it is one the program binds, since a toast takes none; without a key the button is for the pointer only, so the same action must be somewhere on the page.

```wireframe 80x15 id=action-80
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s

Notify      #deploys             ▾
                        ╭──────────────────────────────╮
Log level   info        │ ✔ Region changed  ▐Undo  ⌃z▌ │
                        ╰──────────────────────────────╯
▐Save  ⌃s▌   Discard
```

```text
── chars ──
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s

Notify      #deploys             ▾
                        ╭──────────────────────────────╮
Log level   info        │ ✔ Region changed  ▐Undo  ⌃z▌ │
                        ╰──────────────────────────────╯
▐Save  ⌃s▌   Discard
── style ──
bbbbbbbb..dddddddd

...........uuuuuuuuuuuuuuuuuuuuuuuu

...........uuuuuuuuuuuuuuuuuuuuuuvu

...........uuuuuuuuuuuuuuuuuuuuuuuu

...........uuuuuuuuuuuuuuuuuuuuuuuu

...........uuuuuuuuuuuuuuuuuuuuuuvu
........................gggggggggggggggggggggggggggggggg
...........uuuuuuuuuuuuug.g.................cuuuuvvvvc.g
........................gggggggggggggggggggggggggggggggg
APPPPQQQQA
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
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s

Notify      #deploys             ▾
    ╭──────────────────────────────╮
Log │ ✔ Region changed  ▐Undo  ⌃z▌ │
    ╰──────────────────────────────╯
▐Save  ⌃s▌   Discard
```

### Several toasts

`Saved` shows, then a sync fails. The second takes the first one's place in one frame, with its own width and its own time. Nothing is kept of the first.

```wireframe 80x15 id=several-first-80
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s

Notify      #deploys             ▾
                                  ╭─────────╮
Log level   info                 ▾│ ✔ Saved │
                                  ╰─────────╯
▐Save  ⌃s▌   Discard
```

```wireframe 80x15 id=several-second-80
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s

Notify      #deploys             ▾
                         ╭───────────────────────────╮
Log level   info         │ ✘ Sync stalled  disk full │
                         ╰───────────────────────────╯
▐Save  ⌃s▌   Discard
```

```wireframe 40x15 id=several-second-40
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s

Notify      #deploys             ▾
     ╭───────────────────────────╮
Log l│ ✘ Sync stalled  disk full │
     ╰───────────────────────────╯
▐Save  ⌃s▌   Discard
```

### Over a button

This page has its buttons in the page and no dock, so the toast takes the last rows. At 80 columns it misses the buttons; at 40 it lies on `Discard`. A press on a covered cell takes the toast down and does not press the button; the next press does, and the button's key works all along. Put a form's buttons in the dock and this never happens.

```wireframe 80x11 id=over-80
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s              ╭──────────────────╮
                              │ ✔ Settings saved │
▐Save  ⌃s▌   Discard          ╰──────────────────╯
```

```text
── chars ──
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout     30 s              ╭──────────────────╮
                              │ ✔ Settings saved │
▐Save  ⌃s▌   Discard          ╰──────────────────╯
── style ──
bbbbbbbb..dddddddd

...........uuuuuuuuuuuuuuuuuuuuuuuu

...........uuuuuuuuuuuuuuuuuuuuuuvu

...........uuuuuuuuuuuuuuuuuuuuuuuu

...........uuuuuuuuuuuuuuuuuuugggggggggggggggggggg
..............................g.g................g
APPPPQQQQA....................gggggggggggggggggggg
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
Settings  acme-api

Name        acme-api

Region      eu-west-1            ▾

Owner       platform

Timeout   ╭──────────────────╮
          │ ✔ Settings saved │
▐Save  ⌃s▌╰──────────────────╯
```

### At the top

The field with focus is where the toast would lie, so the toast is at the top.

```wireframe 80x11 id=top-80
Settings  acme-api
                                  ╭─────────╮
Name        acme-api              │ ✔ Saved │
                                  ╰─────────╯
Region      eu-west-1            ▾

Owner       platform

Timeout    ┃30 s                  ┃

▐Save  ⌃s▌   Discard
```

```text
── chars ──
Settings  acme-api
                                  ╭─────────╮
Name        acme-api              │ ✔ Saved │
                                  ╰─────────╯
Region      eu-west-1            ▾

Owner       platform

Timeout    ┃30 s                  ┃

▐Save  ⌃s▌   Discard
── style ──
bbbbbbbb..dddddddd
..................................ggggggggggg
...........uuuuuuuuuuuuuuuuuuuuuuug.g.......g
..................................ggggggggggg
...........uuuuuuuuuuuuuuuuuuuuuuvu

...........uuuuuuuuuuuuuuuuuuuuuuuu

...........H......................H

APPPPQQQQA
── legend ──
.  default
H  fg=focus bold -- the heavy ring of the control that has focus
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
g  fg=success -- the success tone
```

```wireframe 40x11 id=top-40
Settings  acme-api
              ╭─────────╮
Name        ac│ ✔ Saved │
              ╰─────────╯
Region      eu-west-1            ▾

Owner       platform

Timeout    ┃30 s                  ┃

▐Save  ⌃s▌   Discard
```

## ASCII

```wireframe 80x15 id=ascii-80
Settings  acme-api

Name        acme-api

Region      eu-west-1            v

Owner       platform

Timeout     30 s

Notify      #deploys             v
               +-----------------------------------------------+
Log level   inf| [!!] Sync stalled  disk full: /Users/dev/acme |
               +-----------------------------------------------+
[Save  ctrl-s]   Discard
```

```wireframe 40x15 id=ascii-40
Settings  acme-api

Name        acme-api

Region      eu-west-1            v

Owner       platform

Timeout     30 s

No+---------------------------------+
  | [!!] Sync stalled               |
Lo|      disk full: /Users/dev/acme |
  +---------------------------------+
[Save  ctrl-s]   Discard
```

## Without colour

The ring and the mark remain. The detail is told from the message by the two blanks between them.

```wireframe 80x15 id=mono-80
Settings  acme-api

Name       │acme-api              │

Region     │eu-west-1            ▾│

Owner      │platform              │

Timeout    │30 s                  │

Notify     │#deploys             ▾│
                 ╭────────────────────────────────────────────╮
Log level  │info │ ✘ Sync stalled  disk full: /Users/dev/acme │
                 ╰────────────────────────────────────────────╯
▐Save  ⌃s▌   Discard
```

```text
── chars ──
Settings  acme-api

Name       │acme-api              │

Region     │eu-west-1            ▾│

Owner      │platform              │

Timeout    │30 s                  │

Notify     │#deploys             ▾│
                 ╭────────────────────────────────────────────╮
Log level  │info │ ✘ Sync stalled  disk full: /Users/dev/acme │
                 ╰────────────────────────────────────────────╯
▐Save  ⌃s▌   Discard
── style ──
KKKKKKKK













.ZZZZZZZZ
── legend ──
.  default
K  bold -- the title, a match, or the edges of a focused field
Z  reverse -- the current row after its bar, or a raised button
```

## Key table

| Key     | Precondition | Effect                                      | Consumed |
| ------- | ------------ | ------------------------------------------- | -------- |
| any key | always       | goes on to the view or the layer with focus | no       |

## Mouse table

Regions are the callouts of `default-80`.

| Event      | Region | Precondition           | Effect                                    | Consumed |
| ---------- | ------ | ---------------------- | ----------------------------------------- | -------- |
| click      | Toast  | not on its button      | takes the toast down                      | yes      |
| click      | Text   | on the button after it | sends `action`, then takes the toast down | yes      |
| click      | Beside | always                 | goes to the page; the toast stays         | no       |
| wheel-up   | Toast  | always                 | goes to the page                          | no       |
| wheel-down | Toast  | always                 | goes to the page                          | no       |

### Touch

A tap anywhere on the three rows takes it down. A tap on the button is a press and its release on the button's cells; a tap on a blank cell beside the button runs the button too, as on every [Button](button.md).

## What it reports

Nothing when it shows, ends or is taken down. The button sends `action` with the id in `action`. Assistive technology hears the message and the detail once, an error at once and the others when it is idle.

## State model

| State                      | Owner                       | Type                        | Reset or clamp rule                                                     |
| -------------------------- | --------------------------- | --------------------------- | ----------------------------------------------------------------------- |
| `text`, `sub`, tone, `ttl` | program                     | props                       | a change to any of them shows the toast again and starts its time again |
| showing                    | runtime, one for the window | a node's id and an end time | cleared by time, by a press, by the node leaving, or by a newer toast   |
| already shown              | kind                        | the props last shown        | reset when the node leaves: added again, it shows again                 |

Scrolling the node away and back does not show it again.

## Sizing

| Proposal        | Result                  | Rule                                                                               |
| --------------- | ----------------------- | ---------------------------------------------------------------------------------- |
| the node itself | 0 by 0                  | the notice is in the layer, so the page never moves                                |
| 80 columns      | its content, at most 70 | centred                                                                            |
| 40 columns      | its content, at most 40 | `sub` goes under the message first                                                 |
| 34 columns      | its content, at most 34 | then `sub` is cut                                                                  |
| under 5 rows    | not drawn over the dock | it takes the rows above the dock, without its ring when there are fewer than three |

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

- **One toast or a stack.** One, as the reference has it. The alternative stacks up to three upward from the dock, the newest at the bottom, each with its own time; it keeps an error on screen when a success follows, and covers up to nine rows.
- **The ring's colour.** The tone. The alternative is `border` for all, with only the mark in the tone, which is quieter and leaves an error less plain.
- **Without a ring.** Three rows for one line is a lot in a short window. The alternative is one row on `surface` between caps, `▐✔ Saved▌`, as a [Badge](badge.md) is drawn; it covers less, and looks like a button.
