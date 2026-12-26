---
kind: view
status: wireframed
wire: message
swift: Message
page: Work
group: work
milestone: 5
cells: fallback
described: true
props:
- actions
- author
- continued
- pending
- reactions
- reveal
- side
- status
- time
- variant
---

# Message

One turn of a conversation between people: who said it, when, the words, and what has become of them since. A teacher's note and the student's answer are two messages; so are the comments under a document.

TSP reference: `elements/work.md#message`.

The body is made of other views: [Text](text.md), [Markdown](md.md), [Code](code.md), an [Attachment](attachment.md). The message draws only what stands around it.

## Prior art

- **Messages** on the Mac puts your own words at the right in a filled shape and everyone else's at the left. Copy the two sides; reject the tails, which cells cannot draw.
- **[weechat](https://weechat.org/files/doc/stable/weechat_user.en.html#screen_layout)** and other IRC clients set names in a column of their own beside the text. Copy the steady left edge for the text; reject the column as wide as the longest name.
- **HIG.** Its [collaboration](https://developer.apple.com/design/human-interface-guidelines/collaboration-and-sharing) page keeps talk beside the work it is about. Copy: a message is quiet enough to stand under a program or a report.

## Anatomy

The `auto` look, between Noor and her teacher, whose own side is `end`:

```wireframe 80x10 id=anatomy
▐NL▌ Noor Lindqvist  15:04
     The first four harbours draw. Then it stops, and I can't see why.

                            Look at Skerry Point in the file. What is its lamp?
                                                                      Read 15:21

▐NL▌ Noor Lindqvist  15:23
     It says null! So there is no colour to ask for.
     I'll draw a grey dot there instead.
     ▐Good idea 1▌
```

```text
Callouts (80x10, 0-based):
1. r0 c0-c3 Avatar -- an [Avatar](avatar.md) child at `sm`, four cells
2. r0 c5-c18 Author -- `primary` bold; content, wraps
3. r0 c21-c25 Time -- `secondary`
4. r1 c5-c33 Body -- plain, five cells in, under the name; wraps
5. r3 c27-c79 Own bubble -- `faint(accent)` with a blank cell each side; as wide as its text and at most three quarters of the row
6. r4 c70-c79 Status -- `secondary`, below the bubble at its right edge; the time stands here without one
7. r8 c5-c39 Continued -- the next message of the same author: no avatar, no name and no blank row
8. r9 c5-c17 Reaction -- a chip with its count; tinted when it is yours too
```

```text
── chars ──
▐NL▌ Noor Lindqvist  15:04
     The first four harbours draw. Then it stops, and I can't see why.

                            Look at Skerry Point in the file. What is its lamp?
                                                                      Read 15:21

▐NL▌ Noor Lindqvist  15:23
     It says null! So there is no colour to ask for.
     I'll draw a grey dot there instead.
     ▐Good idea 1▌
── style ──
VvvV.bbbb.bbbbbbbbb..sssss
.....ppp.ppppp.pppp.pppppppp.ppppp.pppp.pp.pppppp.ppp.p.ppppp.ppp.pppp
.
...........................HHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHH
......................................................................ssss.sssss
.
VvvV.bbbb.bbbbbbbbb..sssss
.....pp.pppp.ppppp.pp.ppppp.pp.pp.pppppp.pp.ppp.pppp
.....pppp.pppp.p.pppp.ppp.ppppp.pppppppp
.....CTTTTTTTTTTTC
── legend ──
.  default
V  fg=faint(secondary) -- the caps of the avatar
v  fg=primary bg=faint(secondary) bold -- the initials
b  fg=primary bold -- the author
s  fg=secondary -- quiet text
p  fg=primary -- text
H  fg=primary bg=faint(accent) -- a bubble of your own
C  fg=faint(accent) -- the caps of a reaction that is yours
T  fg=accent bg=faint(accent) -- a reaction that is yours
```

- **Spacing.** One blank row before a message and none before a continued one. The message brings it, so a [Col](col.md) of messages needs no gap.
- **Order around the body.** The name above; reactions, then the status and the actions below.

## Shape

| `variant`        | Your own side                  | The others                   | For                                 |
| ---------------- | ------------------------------ | ---------------------------- | ----------------------------------- |
| `auto` (default) | a tinted bubble at the right   | plain, under avatar and name | a talk in which the others say more |
| `bubble`         | a tinted bubble at the right   | a grey bubble at the left    | short messages both ways            |
| `flat`           | like everyone's, from the left | plain, under avatar and name | comments of several people          |

- **`side`** is `start` or `end`; `end` is your own. A bubble at the end shows no name and no avatar, since you know who you are. `flat` ignores it.
- **`continued`** is the program's to say. It keeps the five cells of the avatar, so the text of a run lines up.
- **`reactions`** are chips of the program's own words or signs. `count` includes you when `on` is set.
- **`actions`** are quiet buttons on the last row of the message. Their row is kept while they are hidden, so nothing moves when the pointer comes; `reveal` set to `always` keeps them in sight.
- **`pending`** marks a message that has not been delivered yet.

## State model

| State            | Owner     | Type                                  | Reset or clamp rule                                                                                                                  |
| ---------------- | --------- | ------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------ |
| message          | program   | author, time, body, status            | redrawn with each update                                                                                                             |
| `reactions`      | program   | text, `count`, `on` for each          | redrawn with each update                                                                                                             |
| own flip         | NodeState | `Bool` for each reaction, by its text | set by a click, and moves the drawn count by one; dropped once the program's `on` equals it                                          |
| actions in sight | NodeState | `Bool`                                | set while the pointer is over the message, and by a click on it until the next press outside it; always on with `reveal` at `always` |

The flip goes as soon as the program's `on` equals it, so after quick clicks a late answer to an earlier one can show for a moment, until the next answer corrects it (owner to weigh).

A program cannot visibly refuse a click by leaving `on` as it was, so the flip stays drawn. A reaction without a `count` stays without one when clicked, so no number flashes.

## States

### At 40 columns

```wireframe 40x7 id=auto-40
▐NL▌ Noor Lindqvist  15:04
     The first four harbours draw. Then
     it stops, and I can't see why.

            Look at Skerry Point in the
            file. What is its lamp?
                              Read 15:21
```

```text
Callouts (40x7, 0-based):
1. r1-r2 c5-c38 Body -- wraps at the right edge of the message
2. r4-r5 c11-c39 Own bubble -- at most thirty cells, three quarters of the row
```

### Bubbles on both sides

```wireframe 80x8 id=bubble-80
▐NL▌ Noor Lindqvist  15:04
      The first four harbours draw. Then it stops, and I can't
      see why.
      I ran it twice.

                                              Look at Skerry Point in the file.
                                                              What is its lamp?
                                                                           15:21
```

```text
Callouts (80x8, 0-based):
1. r1-r3 c5-c62 Their bubble -- `primary` on `surface`, beside the avatar's column; at most three quarters of the row
2. r5-r6 c45-c79 Own bubbles -- a run ends at one edge; each time stands under its message, and the program gives one to the last of a run only
```

```text
── chars ──
▐NL▌ Noor Lindqvist  15:04
      The first four harbours draw. Then it stops, and I can't
      see why.
      I ran it twice.

                                              Look at Skerry Point in the file.
                                                              What is its lamp?
                                                                           15:21
── style ──
VvvV.bbbb.bbbbbbbbb..sssss
.....BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
.....BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
.....BBBBBBBBBBBBBBBBB
.
.............................................HHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHH
.............................................................HHHHHHHHHHHHHHHHHHH
...........................................................................sssss
── legend ──
.  default
V  fg=faint(secondary) -- the caps of the avatar
v  fg=primary bg=faint(secondary) bold -- the initials
b  fg=primary bold -- the author
s  fg=secondary -- quiet text
B  fg=primary bg=surface -- their words on the raised fill
H  fg=primary bg=faint(accent) -- a bubble of your own
```

```wireframe 40x8 id=bubble-40
▐NL▌ Noor Lindqvist  15:04
      The first four harbours
      draw. Then it stops, and I
      can't see why.

            Look at Skerry Point in the
            file.
                                   15:21
```

```text
Callouts (40x8, 0-based):
1. r1-r3 c5-c32 Their bubble -- wraps at three quarters of the row
```

### Flat, for several people

```wireframe 80x10 id=flat-80
▐NL▌ Noor Lindqvist  15:04
     I added a scale to the plot, but the labels sit on top of each other.
     ▐Same here 2▌

▐IB▌ Ida Berg  15:21
     Turn them by forty-five degrees and leave out every second one.
     Edited  Copy  Reply

▐TO▌ Tomas Okoye  15:30
     That worked for mine.
```

```text
Callouts (80x10, 0-based):
1. r2 c5-c17 Reaction -- one that is not yours: `primary` on `surface`
2. r4 c5-c12 Own name -- in `flat` your own messages carry one
3. r6 c5-c10 Status -- first on the last row
4. r6 c13-c23 Actions -- [quiet buttons](button.md), here with `reveal` at `always`
```

```text
── chars ──
▐NL▌ Noor Lindqvist  15:04
     I added a scale to the plot, but the labels sit on top of each other.
     ▐Same here 2▌

▐IB▌ Ida Berg  15:21
     Turn them by forty-five degrees and leave out every second one.
     Edited  Copy  Reply

▐TO▌ Tomas Okoye  15:30
     That worked for mine.
── style ──
VvvV.bbbb.bbbbbbbbb..sssss
.....p.ppppp.p.ppppp.pp.ppp.ppppp.ppp.ppp.pppppp.ppp.pp.ppp.pp.pppp.pppppp
.....cBBBBBBBBBBBc
.
VvvV.bbb.bbbb..sssss
.....pppp.pppp.pp.pppppppppp.ppppppp.ppp.ppppp.ppp.ppppp.pppppp.pppp
.....ssssss..pppp..ppppp
.
VvvV.bbbbb.bbbbb..sssss
.....pppp.pppppp.ppp.ppppp
── legend ──
.  default
V  fg=faint(secondary) -- the caps of the avatar
v  fg=primary bg=faint(secondary) bold -- the initials
b  fg=primary bold -- the author
s  fg=secondary -- quiet text
p  fg=primary -- text
c  fg=surface -- the caps of a reaction
B  fg=primary bg=surface -- a reaction that is not yours
```

```wireframe 40x4 id=flat-40
▐IB▌ Ida Berg  15:21
     Turn them by forty-five degrees and
     leave out every second one.
     Edited  Copy  Reply
```

```text
Callouts (40x4, 0-based):
1. r3 c13-c23 Actions -- they wrap to a row of their own when the status is long
```

### On its way

```wireframe 40x2 id=pending-40
                  Look at Skerry Point.
                               ◷ Sending
```

```text
Callouts (40x2, 0-based):
1. r0 c18-c38 Own bubble -- `pending`: the words are dim and the fill is gone until the message has arrived
2. r1 c31-c39 Status -- the clock mark in `pending`, then `status`, or `Sending` without one
```

```text
── chars ──
                  Look at Skerry Point.
                               ◷ Sending
── style ──
..................DDDD.DD.DDDDDD.DDDDDD
...............................n.sssssss
── legend ──
.  default
D  fg=secondary dim -- the words of a message that has not arrived
n  fg=pending -- waiting
s  fg=secondary -- quiet text
```

A message that could not be sent is the program's to describe: a `status` such as `Not sent`, and an action `Retry` with `reveal` at `always`.

### With something other than text

```wireframe 40x4 id=body-40
▐NL▌ Noor Lindqvist  15:40
     Here is the new one.
      PY    draw.py  1.3 kB
      PNG   harbour.png  24 kB
```

```text
Callouts (40x4, 0-based):
1. r2-r3 c5-c30 Children -- each keeps its own look; a message adds no space between them
```

### Empty

Without children the message draws its name, time and status, and no bubble. Without an author and a time there is no top row, and the avatar stands beside the first row of the body.

## Key table

None. A message takes no focus, so its reactions and its hidden actions have no key of their own. A program that lets a person walk through messages puts them in a [List](list.md), sets `reveal` to `always` on the one under the cursor, and binds the keys for what it offers there.

## Mouse table

Regions are the callouts of `anatomy` and `flat-80`. A tap on a phone reaches the terminal as a click.

| Event | Region   | Precondition | Effect                                                                                                  | Consumed |
| ----- | -------- | ------------ | ------------------------------------------------------------------------------------------------------- | -------- |
| move  | Body     | `actions`    | shows the actions on the last row; hides them when the pointer leaves                                   | no       |
| click | Body     | `actions`    | shows the actions until the next press outside the message; the view in the body gets the click as well | no       |
| click | Body     | no `actions` | nothing; the view in the body gets the click                                                            | no       |
| click | Reaction | always       | adds or takes back yours: `change` with its text as `value`, and `on`                                   | yes      |
| click | Actions  | `copy`       | puts the text of the body on the clipboard and sends nothing                                            | yes      |
| click | Actions  | any other    | `action` with its name as `act`                                                                         | yes      |

## Colour

| Part         | Role                                               |
| ------------ | -------------------------------------------------- |
| own bubble   | `primary` on `faint(accent)`                       |
| their bubble | `primary` on `surface`                             |
| author       | `primary` bold                                     |
| time, status | `secondary`                                        |
| reaction     | as their bubble; yours `accent` on `faint(accent)` |
| pending      | `secondary` dim, no fill; the clock `pending`      |

## Degradation

Where a fill paints nothing, the blank cell at each side of a bubble becomes an edge, so the bubble keeps its place and its width. A message still on its way has no fill, so it gets no edges either. `NO_COLOR`:

```wireframe 40x8 id=mono-40
▐NL▌ Noor Lindqvist  15:04
     The first four harbours draw. Then
     it stops, and I can't see why.
     [Same here 2] ▐Good question 1▌

           │Look at Skerry Point in the│
           │file. What is its lamp?    │
                              Read 15:21
```

```text
Callouts (40x8, 0-based):
1. r0 c0-c3 Avatar -- its caps stay and the initials are reversed
2. r3 c5-c17 Reaction -- brackets, as a plain [Button](button.md)
3. r3 c19-c35 Your own reaction -- reversed between its caps, as a button that is on
4. r5-r6 c11-c39 Own bubble -- an edge at each side in `border`, and no top or bottom
```

ASCII:

```wireframe 40x9 id=ascii-40
[NL] Noor Lindqvist  15:04
     The first four harbours draw. Then
     it stops, and I can't see why.
     [Same here 2] [Good question 1]

           |Look at Skerry Point in the|
           |file.                      |
                      What is its lamp?
                             [*] Sending
```

```text
Callouts (40x9, 0-based):
1. r3 c19-c35 Your own reaction -- reversed between brackets
2. r5-r6 c11-c39 Own bubble -- the same edges as `|`
3. r7 c22-c38 Own bubble on its way -- dim and without edges
4. r8 c29-c31 Pending -- the clock mark in ASCII
```

## Open questions

- **How your own words stand apart.** Proposed: the tinted fill above, because it needs no extra rows and reads at a glance; without colour it is the pair of edges in `mono-40`. (owner to weigh) Two alternatives, a ring and a rail:

```text standalone
── chars ──
                                           ╭───────────────────────────────────╮
                                           │ Look at Skerry Point in the file. │
                                           │ What is its lamp?                 │
                                           ╰───────────────────────────────────╯

                                             Look at Skerry Point in the file. ▐
                                                             What is its lamp? ▐
                                                                      Read 15:21
── style ──
...........................................rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
...........................................r.pppp.pp.pppppp.ppppp.pp.ppp.ppppp.r
...........................................r.pppp.pp.ppp.ppppp.................r
...........................................rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr
.
.............................................pppp.pp.pppppp.ppppp.pp.ppp.ppppp.a
.............................................................pppp.pp.ppp.ppppp.a
......................................................................ssss.sssss
── legend ──
.  default
r  fg=border -- the ring: two more rows for each message
p  fg=primary -- text
a  fg=accent -- the rail: quiet, and the text has a ragged left edge
s  fg=secondary -- quiet text
```
