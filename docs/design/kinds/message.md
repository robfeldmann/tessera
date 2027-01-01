---
kind: view
status: implemented
wire: message
swift: Message
page: Work
group: work
milestone: 5
cells: drawn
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
5. r3 c27-c79 Own bubble -- `surface` with a blank cell each side; as wide as its text and at most three quarters of the row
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
...........................BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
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
B  fg=primary bg=surface -- a bubble of your own
C  fg=faint(accent) -- the caps of a reaction that is yours
T  fg=accent bg=faint(accent) -- a reaction that is yours
```

- **Spacing.** One blank row before a message and none before a continued one. The message brings it, so a [VStack](col.md) of messages needs no gap. The wireframes on this page start below the blank row of their first message.
- **Your own words** stand on a lighter block, `surface`, which needs no extra row; without colour a thin line stands at each side of it (owner decision, 2026-12-25).
- **Order around the body.** The name above; reactions, then the status and the actions below. In your own message the actions stand before the status, as `Copy  ↳ Reply  15:21`, so that the status ends at the bubble's right edge and stays there whether they are in sight or not; where the two do not fit one row, or the status takes several, the actions have a row under it.

## Shape

| `messageStyle`         | Your own side                  | The others                   | For                                 |
| ---------------------- | ------------------------------ | ---------------------------- | ----------------------------------- |
| `.automatic` (default) | a raised block at the right    | plain, under avatar and name | a talk in which the others say more |
| `.bubble`              | a raised block at the right    | a raised block at the left   | short messages both ways            |
| `.flat`                | like everyone's, from the left | plain, under avatar and name | comments of several people          |

- **Style.** The three looks are styles, set with `messageStyle(_:)` on a message or on anything that holds one; `.automatic` draws the look the wire calls `auto`.
- **`side`** is `start` or `end` on the wire, `leading` or `trailing` in Swift; `end` is your own. A bubble at the end shows no name and no avatar, since you know who you are. `flat` ignores it.
- **`continued`** is the program's to say. It keeps the five cells of the avatar, so the text of a run lines up. The fifth cell is for the avatar's status mark. A wider one, as the ASCII `[ok]` is, stands after the tile in the header row, before a blank and the name, as `[OM][ok] Omar  14:01`, and the body stays in its column. A message with no header row, which has neither author nor time, leaves it out (owner to weigh).
- **`reactions`** are chips of the program's own words or signs. `count` includes you when `on` is set. In Swift a program gives them as a binding, and a press writes `on` and moves `count` by one; a plain array, a constant binding, or a host that hears no change leaves them counted, without caps or fill, and no press reaches them.
- **`actions`** are quiet buttons on the last row of the message: a program's own `Button`s and `copyable()`'s Copy, or the acts a host runs. An action that nothing hears is not drawn: a `copy` that no program performs needs words in the body, so a message that is only a picture has none. Their row is kept while they are hidden, so nothing moves when the pointer comes; `reveal` set to `always` (`MessageActionsVisibility.visible`) keeps them in sight. A disabled one is dimmed and passed by, a destructive one is drawn in `error` and the cursor does not start on it, and a busy one shows a spinner and takes no press.
- **`pending`** marks a message that has not been delivered yet.

## State model

| State            | Owner     | Type                                    | Reset or clamp rule                                                                                                                                                                                                        |
| ---------------- | --------- | --------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| message          | program   | author, time, body, status              | redrawn with each update                                                                                                                                                                                                   |
| `reactions`      | program   | text, `count`, `on` for each            | redrawn with each update                                                                                                                                                                                                   |
| actions in sight | NodeState | `Bool`                                  | set while the pointer is over the message or the keys are on it, and by a click on it until the next press outside it; always on with `reveal` at `always`                                                                 |
| cursor           | NodeState | the action's act or the reaction's text | starts on the first action that removes nothing, else the first such reaction, and again each time focus arrives; follows its part when parts come and go; when its part goes it stands on nothing until an arrow moves it |

The chips draw what the program says, so a program that refuses or ignores a press leaves them as they were. A reaction without a `count` stays without one when pressed, so no number flashes.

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
.............................................BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
.............................................................BBBBBBBBBBBBBBBBBBB
...........................................................................sssss
── legend ──
.  default
V  fg=faint(secondary) -- the caps of the avatar
v  fg=primary bg=faint(secondary) bold -- the initials
b  fg=primary bold -- the author
s  fg=secondary -- quiet text
B  fg=primary bg=surface -- words on the raised fill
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

A message takes focus while it has something a key can press: a button that something hears and that is not disabled, or a reaction whose press goes somewhere. With the keys it shows its actions, as under the pointer, and a cursor stands on one of them. The cursor is the solid chip of the focus, on a reaction as on an action, with or without colour. The chip covers the tint that says a reaction is yours, so a check (`*` in ASCII) then stands in its first cell; nothing moves sideways. A conversation makes its messages one Tab stop with [`focusGroup()`](https://swiftpackageindex.com/robfeldmann/tessera/documentation/tesseracore/view/focusgroup()), and Up and Down then go from message to message.

In a scroll view, Up and Down scroll a tall message as they do anywhere else. The cursor moves only to a part that is in view, a part out of view takes no press, and focus arriving shows the message's start, so that every line can be read before the actions are reached. A message wholly out of sight, as arrivals leave one, has no keys at all: neither `c` nor a button's own key acts on what the reader cannot see.

Messages above an `Input` come first in the focus order, so the first of them has the keys when the program starts and typed words are lost. Put `.prefersDefaultFocus()` on the `Input` to start there.

| Key                   | Precondition                               | Effect                                                         | Consumed |
| --------------------- | ------------------------------------------ | -------------------------------------------------------------- | -------- |
| Left, Right, `h`, `l` | focused, a part that way                   | moves the cursor over the actions, then the reactions          | yes      |
| Enter, Space          | focused, the cursor on an action           | what a click on it does: copies for `copy`, else sends its act | yes      |
| Enter, Space          | focused, the cursor on a reaction          | adds or takes back yours                                       | yes      |
| `c`                   | focused, a `copy` action and words to copy | copies the words of the body, wherever the cursor is           | yes      |
| any that moves        | focused, no part that way                  | none; goes to the view around it                               | no       |
| Up, Down              | focused                                    | none; in a focus group, goes to the message above or below     | no       |

The legend calls Left and Right `action`, apart from the `move` of a group's Up and Down. It lists Enter with the action's name, or `react` and `take back` on a reaction, only where something hears the press, and only while that part is in view. A delete or remove action answers one press at a time: the cursor leaves it, so a second press does nothing. A view in the body that has the keys keeps them: the message then answers none of them and draws no cursor.

**Acting once.** Enter and Space press an action or a reaction once: their repeats do nothing more. A held Enter can still act twice: see [Held keys and double clicks](../guide.md#held-keys-and-double-clicks).

## Mouse table

Regions are the callouts of `anatomy` and `flat-80`. A tap on a phone reaches the terminal as a click. A click on a view drawn over a message, as an overlay is, never reaches what is under it.

| Event | Region   | Precondition                                 | Effect                                                                                                                                     | Consumed |
| ----- | -------- | -------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------ | -------- |
| move  | Body     | `actions`                                    | shows the actions on the last row; hides them when the pointer leaves, or on a key or a paste                                              | no       |
| click | Body     | takes focus, without the keys                | moves the keys to the message, the cursor on a part that removes nothing, and shows the actions; the view in the body gets the click first | yes      |
| click | Body     | `actions`, has the keys or takes no focus    | shows the actions until the next press outside the message; the view in the body gets the click as well                                    | no       |
| click | Body     | no `actions`, has the keys or takes no focus | nothing; the view in the body gets the click                                                                                               | no       |
| click | Reaction | always                                       | adds or takes back yours: `change` with its text as `value`, and `on`                                                                      | yes      |
| click | Actions  | `copy`                                       | puts the words of the body on the clipboard and sends nothing; with none, `action` as `copy`                                               | yes      |
| click | Actions  | any other                                    | `action` with its name as `act`                                                                                                            | yes      |

An action or a reaction that nothing would take up is not one to click: the action is not drawn and the reaction is plain text of the body's row. No click scrolls the page.

A key or a paste hides the actions the pointer showed, so after one the next click where such an action stood only shows the actions again; it does not act.

`copy` takes the words of the body in reading order, one view to a line: text, an item's label, detail and value, a badge's label, the heads of sections and cards with what they hold, and the whole source of a code block and of a tree of JSON. A list gives every row, in view or not; a row of a capped list that draws through its own `body` is read only while it is in view. Icons, chevrons, caps and key hints are no words. When the body has no words at all, the clipboard stays as it was and the program hears `copy`, so that it can put there what it knows.

After such a copy the action reads `✔ Copied` for two seconds, which says that the words were sent to the terminal, not that the clipboard holds them, as [Button](button.md) says; it stays for those two seconds though the words change meanwhile, as those of a streaming message do. The actions after it move over for that long; in the reader's own message, whose row ends at the edge, it and those before it move to the left instead. Where the longer word would take the row past the message's width, the check mark stands alone in place of the word, as wide as the word was, so nothing is cut and nothing wraps; a `copy` label shorter than the mark stays as it is. A press lands on what is drawn under it. A `copy` the program performs itself, after it heard `copy`, leaves the action reading `Copy`. For as long, a key legend that lists `c` reads `c copied`, or `copied` in place of `c copy` where the row lacks the two cells, as [Code](code.md) does.

## Colour

| Part         | Role                                                      |
| ------------ | --------------------------------------------------------- |
| own bubble   | `primary` on `surface`                                    |
| their bubble | `primary` on `surface`                                    |
| author       | `primary` bold                                            |
| time, status | `secondary`                                               |
| reaction     | `primary` on `surface`; yours `accent` on `faint(accent)` |
| pending      | `secondary` dim, no fill; the clock `pending`             |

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
