---
kind: view
status: implemented
wire: field
swift: Field
page: Input
group: fields
milestone: 3
cells: drawn
described: true
props:
- error
- hint
- label
- labelWidth
- required
- variant
- warning
---

# Field

One row of a form: the name of a setting, the control that sets it, and beneath them a note that helps, or says what needs fixing.

TSP reference: `elements/input.md#field`.

## Anatomy

A field draws its label and its note; the control between them draws itself, at the size the field gives it.

```wireframe 44x3 id=anatomy
      Port *  │70000                       │
              ✘ Enter a port between 1 and
                65535
```

```text
Callouts (44x3, 0-based):
1. r0 c6-c9 Label -- `label`, made of the spans [Text](text.md) takes
2. r0 c11 Required mark -- `required`, `error`, one blank cell after the label
3. r0 c14-c43 Control -- the views in the field, here one [Input](input.md)
4. r1 c14 Mark -- `✘` for an error, `⚠` for a warning, from the [icon catalog](../tokens.md#icon-catalog)
5. r1-r2 c14-c43 Note -- the error, the warning or the hint; the rows after the first start under its words
```

```text
── chars ──
      Port *  │70000                       │
              ✘ Enter a port between 1 and
                65535
── style ──
......eeeeee..EpppppsssssssssssssssssssssssE
..............eeeeeeeeeeeeeeeeeeeeeeeeeeee
................eeeee
── legend ──
.  default
s  bg=surface -- the well
p  fg=primary bg=surface -- the value
E  fg=error bg=surface -- the invalid edge
e  fg=error -- the error
```

### Shape

The look is a style, set by `.fieldStyle(_:)` on one field or on every field in a view. The default, `.automatic`, is stacked and sends no `variant`; `.stacked`, `.row` and `.grid` send their own names.

| style                    | Label                                                                     | Control                                        | Note                                   |
| ------------------------ | ------------------------------------------------------------------------- | ---------------------------------------------- | -------------------------------------- |
| `.automatic`, `.stacked` | on its own row, above                                                     | the field's width                              | under the control                      |
| `.row`                   | at the start of the control's row                                         | at the end; its own width, 24 cells for a well | under both, the field's width          |
| `.grid`                  | right-aligned in `labelWidth`, 12 cells if not given, next to its control | after two blank cells, the rest of the width   | under the control, on its first column |

- **The layout of a form.** Every field is `grid` with no `labelWidth`. The label is right-aligned in 12 cells, c0-c11, then come two blank cells, and the control and its note start at c14. A well takes the rest of the width, c14 to the last column: 66 cells at 80 columns, 26 at 40. A [Date](date.md) is 24 cells at any width, and a [Toggle](../widgets/toggle.md) or an [OTP](otp.md) is as wide as its own page says. [A settings form](#a-settings-form) draws it.
- **One note.** An error or a warning stands under the control, where the hint stands, and replaces the hint: a field that starts to fail gains rows only where the message is longer than the hint was. An error replaces a warning in the same place. A field with none, or with an empty message, has no note row.
- **A flag.** `error` or `warning` with no message draws its mark after the label and leaves the hint standing.
- **Wrapping.** The label and the note are content: they wrap between words, are never cut, and the field grows. A note's later rows start under its words, not under its mark. The required mark stays on the row of the label's last word.
- **The control's width.** A well takes 24 cells in a `row` field and shrinks to 16 to leave the label 16 and two blank cells. Under 34 columns it goes under the label instead, as in `stacked`. A `grid` field stacks when its control would have fewer than 20 cells. Each field decides from its own width, so with one `labelWidth` a form stacks as a whole.
- **Lines between rows.** Two `row` fields that follow each other with no blank row between them are parted by a hairline in `border`. With spacing between them, or beside any other view, there is none. The line is drawn through a style or a hidden row around the rows, but not through `.padding` or `.frame` around the list.
- **Several controls** in one field stand side by side, one blank cell apart, and wrap between whole controls; each is a focus stop of its own.
- **`tone`** colours the label at rest. Spans keep their own tokens until the field is focused, fails or is disabled.
- **An open list** belongs to its control: a [Picker's](../widgets/picker.md) menu or a [Date's](date.md) month opens over the note and the fields below, and the field keeps its focused label.
- The least width a field is useful at is 16 cells, stacked.

## State model

| State        | Owner       | Type                 | Reset or clamp rule                                                                             |
| ------------ | ----------- | -------------------- | ----------------------------------------------------------------------------------------------- |
| error        | prop        | flag or spans        | the program's: it checks the value and says what is wrong; the field checks nothing             |
| focus within | derived     | `Bool`               | true while the control, or a view in it, has focus; read from the graph on every render         |
| arrangement  | derived     | stacked, row or grid | recomputed on every layout from the style and the width                                         |
| ruled        | Environment | `Bool`               | set by the column around it when the view before is a `row` field and there is no space between |
| enabled      | Environment | `Bool`               | false draws the label and the note in `disabled`; passed on to the control                      |
| invalid      | Environment | `Bool`               | written by the field for its control while `error` is given; the control draws it               |

A field keeps nothing and reports nothing: the control writes its own value through its binding, and the program puts back an `error`. The label is the control's accessible name, and the note its description.

## States

The states of the catalogue, then the looks a form needs and a whole form. The `default` and `preview` states draw the closed looks of a [Picker](../widgets/picker.md) menu, a [Toggle](../widgets/toggle.md) and a [Date](date.md), which those pages give.

### default

Stacked fields with a hint, an error, a warning, a bare error, a bare warning and a styled label.

At 80 columns:

```wireframe 80x21 id=default-80
App name *
 booking-api
Lowercase letters, numbers and hyphens

Port
│70000                                                                         │
✘ Enter a valid port number

Region
 eu-west-1                                                                    ▾
⚠ eu-west-1 is nearly at capacity

Token ✘
│Required                                                                │ Show│

Sync ⚠
Sync now                                                                     ▐✓▌

API key
 ••••••••••••••                                                          │ Show
Stored in ~/.config/vale
```

```text
Callouts (80x21, 0-based):
1. r0 c0-c7 Label -- `accent`, by `tone`
2. r0 c9 Required mark -- `error`
3. r2 c0-c8 Hint -- `secondary`
4. r4 c0-c3 Label -- `error`
5. r5 Control -- edges in `error`, set by the field
6. r6 c0-c6 Error -- the mark and the words in `error`
7. r10 c0-c10 Warning -- the mark and the words in `warning`; the label and the control are as at rest
8. r12 c6 Flag -- `error` with no message: the mark after the label, and no note
9. r15 c5 Flag -- `warning` with no message
10. r16 Control -- a toggle with its own label
11. r18 c0-c2 Label -- `strong` on a span of it
12. r20 c10-c23 Hint -- a `path` span draws in the hint's `secondary` throughout
```

```text
── chars ──
App name *
 booking-api
Lowercase letters, numbers and hyphens

Port
│70000                                                                         │
✘ Enter a valid port number

Region
 eu-west-1                                                                    ▾
⚠ eu-west-1 is nearly at capacity

Token ✘
│Required                                                                │ Show│

Sync ⚠
Sync now                                                                     ▐✓▌

API key
 ••••••••••••••                                                          │ Show
Stored in ~/.config/vale
── style ──
AAAAAAAAee
spppppppppppssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss
hhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhh

eeee
EpppppsssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssE
eeeeeeeeeeeeeeeeeeeeeeeeeee


spppppppppssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssds
wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww

eeeeeee
EddddddddssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssbpppppE

....ww
.............................................................................AKA

BBB
sppppppppppppppssssssssssssssssssssssssssssssssssssssssssssssssssssssssssbppppps
hhhhhhhhhhhhhhhhhhhhhhhh
── legend ──
.  default
s  bg=surface -- the well
p  fg=primary bg=surface -- the value
d  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
b  fg=border bg=surface -- a divider in the well
E  fg=error bg=surface -- the invalid edge
h  fg=secondary -- secondary text off the well
e  fg=error -- the error
w  fg=warning -- the warning
A  fg=accent -- caps, icons and marks in `accent`
B  bold -- a strong span
K  fg=contrast bg=accent bold -- the tick of a switch's box
```

At 40 columns:

```wireframe 40x21 id=default-40
App name *
 booking-api
Lowercase letters, numbers and hyphens

Port
│70000                                 │
✘ Enter a valid port number

Region
 eu-west-1                            ▾
⚠ eu-west-1 is nearly at capacity

Token ✘
│Required                        │ Show│

Sync ⚠
Sync now                             ▐✓▌

API key
 ••••••••••••••                  │ Show
Stored in ~/.config/vale
```

```text
Callouts (40x21, 0-based):
1. r0 c0-c7 Label -- `accent`, by `tone`
2. r0 c9 Required mark -- `error`
3. r2 c0-c8 Hint -- `secondary`
4. r4 c0-c3 Label -- `error`
5. r5 Control -- edges in `error`, set by the field
6. r6 c0-c6 Error -- the mark and the words in `error`
7. r10 c0-c10 Warning -- the mark and the words in `warning`; the label and the control are as at rest
8. r12 c6 Flag -- `error` with no message: the mark after the label, and no note
9. r15 c5 Flag -- `warning` with no message
10. r16 Control -- a toggle with its own label
11. r18 c0-c2 Label -- `strong` on a span of it
12. r20 c10-c23 Hint -- a `path` span draws in the hint's `secondary` throughout
```

### row

The label at the start, the control at the end, a hairline between fields.

At 80 columns:

```wireframe 80x13 id=row-80
Auto-update                                              daily                ▾
Looks each day, updates at boot
────────────────────────────────────────────────────────────────────────────────
Retries                                                  3              │ ˄ │ ˅
────────────────────────────────────────────────────────────────────────────────
Endpoint                                                 https://ci.example.com
⚠ Slow to respond, retrying
────────────────────────────────────────────────────────────────────────────────
Open at login                                                               true
Start vale-api when you sign in
────────────────────────────────────────────────────────────────────────────────
Telemetry                                                                  false
✘ Turned off by your admin
```

```text
Callouts (80x13, 0-based):
1. r0 c0-c10 Label -- on the control's row
2. r0 c56-c79 Control -- 24 cells
3. r1 c0-c4 Hint -- under both
4. r2 Hairline -- `border`
5. r6 c0-c5 Warning -- the field's width
6. r8 c76-c79 Control -- `true` in `success`, at its own width
7. r11 c75-c79 Control -- `false` in `secondary`; a toggle's word has no failing look
8. r12 c0-c7 Error -- says what the control cannot
```

```text
── chars ──
Auto-update                                              daily                ▾
Looks each day, updates at boot
────────────────────────────────────────────────────────────────────────────────
Retries                                                  3              │ ˄ │ ˅
────────────────────────────────────────────────────────────────────────────────
Endpoint                                                 https://ci.example.com
⚠ Slow to respond, retrying
────────────────────────────────────────────────────────────────────────────────
Open at login                                                               true
Start vale-api when you sign in
────────────────────────────────────────────────────────────────────────────────
Telemetry                                                                  false
✘ Turned off by your admin
── style ──
........................................................spppppssssssssssssssssds
hhhhhhhhhhhhhhhhhhhhhhhhhhhhhhh
llllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllll
........................................................spssssssssssssssbpppbpps
llllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllll
........................................................spppppppppppppppppppppps
wwwwwwwwwwwwwwwwwwwwwwwwwww
llllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllll
............................................................................tttt
hhhhhhhhhhhhhhhhhhhhhhhhhhhhhhh
llllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllll
eeeeeeeee..................................................................hhhhh
eeeeeeeeeeeeeeeeeeeeeeeeee
── legend ──
.  default
s  bg=surface -- the well
p  fg=primary bg=surface -- the value
d  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
b  fg=border bg=surface -- a divider in the well
h  fg=secondary -- secondary text off the well
e  fg=error -- the error
w  fg=warning -- the warning
l  fg=border -- a hairline or divider
t  fg=success -- `true`
```

At 40 columns:

```wireframe 40x13 id=row-40
Auto-update        daily              ▾
Looks each day, updates at boot
────────────────────────────────────────
Retries            3            │ ˄ │ ˅
────────────────────────────────────────
Endpoint           https://ci.example.…
⚠ Slow to respond, retrying
────────────────────────────────────────
Open at login                       true
Start vale-api when you sign in
────────────────────────────────────────
Telemetry                          false
✘ Turned off by your admin
```

```text
Callouts (40x13, 0-based):
1. r0 c0-c10 Label -- on the control's row
2. r0 c18-c39 Control -- 22 cells, so the label has 16
3. r1 c0-c4 Hint -- under both
4. r2 Hairline -- `border`
5. r6 c0-c5 Warning -- the field's width
6. r8 c36-c39 Control -- `true` in `success`, at its own width
7. r11 c35-c39 Control -- `false` in `secondary`; a toggle's word has no failing look
8. r12 c0-c7 Error -- says what the control cannot
```

### grid

Labels right-aligned in 14 cells, and one, `Replicas`, in three tenths of the width.

At 80 columns:

```wireframe 80x12 id=grid-80
          Name   users

        Region   eu-west-1                                                    ▾
                ⚠ Almost at its limit

                Replicas  │3                                                   │
                          ✘ This region allows at most 2 replicas

        Public  false
                Visible to anyone with the URL

                Back up daily                                                ▐✓▌
```

```text
Callouts (80x12, 0-based):
1. r0 c10-c13 Label -- right-aligned, ends at c13
2. r3 c16-c23 Warning -- on the control's first column
3. r5 c26-c79 Control -- starts after its own `labelWidth`, so it leaves the column
4. r6 c26-c31 Error -- wraps under its words when it must
5. r11 No label -- the control keeps its column
```

```text
── chars ──
          Name   users

        Region   eu-west-1                                                    ▾
                ⚠ Almost at its limit

                Replicas  │3                                                   │
                          ✘ This region allows at most 2 replicas

        Public  false
                Visible to anyone with the URL

                Back up daily                                                ▐✓▌
── style ──
................spppppssssssssssssssssssssssssssssssssssssssssssssssssssssssssss

................spppppppppssssssssssssssssssssssssssssssssssssssssssssssssssssds
................wwwwwwwwwwwwwwwwwwwww

................eeeeeeee..EpsssssssssssssssssssssssssssssssssssssssssssssssssssE
..........................eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee

................hhhhh
................hhhhhhhhhhhhhhhhhhhhhhhhhhhhhh

.............................................................................AKA
── legend ──
.  default
s  bg=surface -- the well
p  fg=primary bg=surface -- the value
d  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
E  fg=error bg=surface -- the invalid edge
h  fg=secondary -- secondary text off the well
e  fg=error -- the error
w  fg=warning -- the warning
A  fg=accent -- caps, icons and marks in `accent`
K  fg=contrast bg=accent bold -- the tick of a switch's box
```

At 40 columns:

```wireframe 40x14 id=grid-40
          Name   users

        Region   eu-west-1            ▾
                ⚠ Almost at its limit

    Replicas  │3                       │
              ✘ This region allows at
                most 2 replicas

        Public  false
                Visible to anyone with
                the URL

                Back up daily        ▐✓▌
```

```text
Callouts (40x14, 0-based):
1. r0 c10-c13 Label -- right-aligned, ends at c13
2. r3 c16-c23 Warning -- on the control's first column
3. r5 c14-c39 Control -- starts after its own `labelWidth`, so it leaves the column
4. r6 c14-c19 Error -- wraps under its words when it must
5. r13 No label -- the control keeps its column
```

### validate

A value that fails.

At 80 columns:

```wireframe 80x3 id=validate-80
Port
│70000                                                                         │
✘ Enter a valid port number
```

```text
Callouts (80x3, 0-based):
1. r0 c0-c3 Label -- `error`
2. r1 Control -- edges in `error`
3. r2 c0-c6 Error -- the program's words
```

```text
── chars ──
Port
│70000                                                                         │
✘ Enter a valid port number
── style ──
eeee
EpppppsssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssE
eeeeeeeeeeeeeeeeeeeeeeeeeee
── legend ──
.  default
s  bg=surface -- the well
p  fg=primary bg=surface -- the value
E  fg=error bg=surface -- the invalid edge
e  fg=error -- the error
```

At 40 columns:

```wireframe 40x3 id=validate-40
Port
│70000                                 │
✘ Enter a valid port number
```

```text
Callouts (40x3, 0-based):
1. r0 c0-c3 Label -- `error`
2. r1 Control -- edges in `error`
3. r2 c0-c6 Error -- the program's words
```

### validate-step-1

The value put right: the program drops the error, and the field gives back its row.

At 80 columns:

```wireframe 80x2 id=validate-step-1-80
Port
 8080
```

```text
Callouts (80x2, 0-based):
1. r0 c0-c3 Label -- `primary`
2. r1 c1-c4 Control -- at rest
```

```text
── chars ──
Port
 8080
── style ──

sppppsssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss
── legend ──
.  default
s  bg=surface -- the well
p  fg=primary bg=surface -- the value
```

At 40 columns:

```wireframe 40x2 id=validate-step-1-40
Port
 8080
```

```text
Callouts (40x2, 0-based):
1. r0 c0-c3 Label -- `primary`
2. r1 c1-c4 Control -- at rest
```

### validate-step-2

Emptied, and flagged with no message.

At 80 columns:

```wireframe 80x2 id=validate-step-2-80
Port ✘
│                                                                              │
```

```text
Callouts (80x2, 0-based):
1. r0 c5 Flag -- `error`, after the label
2. r1 Control -- empty, edges in `error`
```

```text
── chars ──
Port ✘
│                                                                              │
── style ──
eeeeee
EssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssE
── legend ──
.  default
s  bg=surface -- the well
E  fg=error bg=surface -- the invalid edge
e  fg=error -- the error
```

At 40 columns:

```wireframe 40x2 id=validate-step-2-40
Port ✘
│                                      │
```

```text
Callouts (40x2, 0-based):
1. r0 c5 Flag -- `error`, after the label
2. r1 Control -- empty, edges in `error`
```

### preview

The three arrangements in one column.

At 80 columns:

```wireframe 80x25 id=preview-80
Service name *
 booking-api
Plain small letters, numbers, dashes

Port
│70000                                                                         │
✘ Only 1 to 65535

Region
 eu-west-1                                                                    ▾
⚠ Near the limit

Auto-update                                              Daily                ▾
Look nightly, apply on close

Open at sign-in                                                             true
Start when you sign in

Telemetry                                                                  false
✘ Locked by your administrator

    Replicas  │3                                                               │
              ✘ Your plan has 2 at most

         Due   Oct 30, 2026         ▾
```

```text
Callouts (80x25, 0-based):
1. r0-r2 `stacked` -- required, with a hint
2. r4-r6 `stacked` -- failing
3. r8-r10 `stacked` -- a warning
4. r12-r13 `row` -- no hairlines, since the fields are a blank row apart
5. r21-r22 `grid` -- the label column is 12 cells
6. r24 c15-c26 Control -- a [Date](date.md), closed
```

```text
── chars ──
Service name *
 booking-api
Plain small letters, numbers, dashes

Port
│70000                                                                         │
✘ Only 1 to 65535

Region
 eu-west-1                                                                    ▾
⚠ Near the limit

Auto-update                                              Daily                ▾
Look nightly, apply on close

Open at sign-in                                                             true
Start when you sign in

Telemetry                                                                  false
✘ Locked by your administrator

    Replicas  │3                                                               │
              ✘ Your plan has 2 at most

         Due   Oct 30, 2026         ▾
── style ──
............ee
spppppppppppssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss
hhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhh

eeee
EpppppsssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssE
eeeeeeeeeeeeeeeee


spppppppppssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssds
wwwwwwwwwwwwwwww

........................................................spppppssssssssssssssssds
hhhhhhhhhhhhhhhhhhhhhhhhhhhh

............................................................................tttt
hhhhhhhhhhhhhhhhhhhhhh

eeeeeeeee..................................................................hhhhh
eeeeeeeeeeeeeeeeeeeeeeeeeeeeee

....eeeeeeee..EpsssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssE
..............eeeeeeeeeeeeeeeeeeeeeeeee

..............sppppppppppppsssssssssds
── legend ──
.  default
s  bg=surface -- the well
p  fg=primary bg=surface -- the value
d  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
E  fg=error bg=surface -- the invalid edge
h  fg=secondary -- secondary text off the well
e  fg=error -- the error
w  fg=warning -- the warning
t  fg=success -- `true`
```

At 40 columns:

```wireframe 40x25 id=preview-40
Service name *
 booking-api
Plain small letters, numbers, dashes

Port
│70000                                 │
✘ Only 1 to 65535

Region
 eu-west-1                            ▾
⚠ Near the limit

Auto-update        Daily              ▾
Look nightly, apply on close

Open at sign-in                     true
Start when you sign in

Telemetry                          false
✘ Locked by your administrator

    Replicas  │3                       │
              ✘ Your plan has 2 at most

         Due   Oct 30, 2026         ▾
```

```text
Callouts (40x25, 0-based):
1. r0-r2 `stacked` -- required, with a hint
2. r4-r6 `stacked` -- failing
3. r8-r10 `stacked` -- a warning
4. r12-r13 `row` -- no hairlines, since the fields are a blank row apart
5. r21-r22 `grid` -- the label column is 12 cells
6. r24 c15-c26 Control -- a [Date](date.md), closed
```

### Looks

At rest, focused, failing, focused and failing, and disabled.

At 80 columns:

```wireframe 80x19 id=looks-80
Service
 booking-api
Lowercase letters

Service
▌booking-api                                                                   ▐
Lowercase letters

Service
│booking-api                                                                   │
✘ Already taken

Service
▌booking-api                                                                   ▐
✘ Already taken

Service
[booking-api                                                                   ]
Set by your admin
```

```text
Callouts (80x19, 0-based):
1. r0-r2 At rest -- label `primary`, hint `secondary`
2. r4 c0-c6 Focused -- the label in `focus`, bold, while focus is anywhere in the control
3. r8 c0-c6 Failing -- the label in `error`
4. r10 c2-c14 Error -- in the hint's place, the mark and the words in `error`
5. r12 c0-c6 Focused and failing -- the label in `error`, bold, as the control's edges are
6. r16-r18 Disabled -- label, control and hint in `disabled`
```

```text
── chars ──
Service
 booking-api
Lowercase letters

Service
▌booking-api                                                                   ▐
Lowercase letters

Service
│booking-api                                                                   │
✘ Already taken

Service
▌booking-api                                                                   ▐
✘ Already taken

Service
[booking-api                                                                   ]
Set by your admin
── style ──

spppppppppppssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss
hhhhhhhhhhhhhhhhh

LLLLLLL
FpppppppppppXssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssF
hhhhhhhhhhhhhhhhh

eeeeeee
EpppppppppppsssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssE
eeeeeeeeeeeeeee

GGGGGGG
rpppppppppppXssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssr
eeeeeeeeeeeeeee

xxxxxxx
xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
xxxxxxxxxxxxxxxxx
── legend ──
.  default
s  bg=surface -- the well
p  fg=primary bg=surface -- the value
F  fg=focus bg=surface bold -- the focused edge
E  fg=error bg=surface -- the invalid edge
G  fg=error bold -- focused and invalid
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
x  fg=disabled -- everything in a disabled control
h  fg=secondary -- secondary text off the well
e  fg=error -- the error
L  fg=focus bold -- the label of the field that holds focus
r  fg=error bg=surface bold -- focused and invalid
```

At 40 columns:

```wireframe 40x19 id=looks-40
Service
 booking-api
Lowercase letters

Service
▌booking-api                           ▐
Lowercase letters

Service
│booking-api                           │
✘ Already taken

Service
▌booking-api                           ▐
✘ Already taken

Service
[booking-api                           ]
Set by your admin
```

```text
Callouts (40x19, 0-based):
1. r0-r2 At rest -- label `primary`, hint `secondary`
2. r4 c0-c6 Focused -- the label in `focus`, bold, while focus is anywhere in the control
3. r8 c0-c6 Failing -- the label in `error`
4. r10 c2-c14 Error -- in the hint's place, the mark and the words in `error`
5. r12 c0-c6 Focused and failing -- the label in `error`, bold, as the control's edges are
6. r16-r18 Disabled -- label, control and hint in `disabled`
```

```wireframe 16x22 id=looks-16
Service
 booking-api
Lowercase
letters

Service
▌booking-api   ▐
Lowercase
letters

Service
│booking-api   │
✘ Already taken

Service
▌booking-api   ▐
✘ Already taken

Service
[booking-api   ]
Set by your
admin
```

```text
Callouts (16x22, 0-based):
1. r0-r2 At rest -- a hint wraps under 17 cells
```

### Long text and wide characters

A label, an error and a hint longer than a row, and a field in Japanese, whose text breaks between any two characters.

At 80 columns:

```wireframe 80x8 id=wrap-80
Escalation address for the team on call *
│oncall@example                                                                │
✘ Enter a whole address, such as oncall@example.com, or leave it empty to page
  nobody

通知の送信先
 運用チーム
失敗したときに知らせる相手の名前を入力します
```

```text
Callouts (80x8, 0-based):
1. r0 Label -- one row
2. r2 c0 Mark -- once, on the note's first row
3. r3 c2 Note -- later rows start under the words
```

```text
── chars ──
Escalation address for the team on call *
│oncall@example                                                                │
✘ Enter a whole address, such as oncall@example.com, or leave it empty to page
  nobody

通知の送信先
 運用チーム
失敗したときに知らせる相手の名前を入力します
── style ──
eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee
EppppppppppppppssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssE
eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee
..eeeeee


sppppppppppsssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss
hhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhh
── legend ──
.  default
s  bg=surface -- the well
p  fg=primary bg=surface -- the value
E  fg=error bg=surface -- the invalid edge
h  fg=secondary -- secondary text off the well
e  fg=error -- the error
```

At 40 columns:

```wireframe 40x11 id=wrap-40
Escalation address for the team on
call *
│oncall@example                        │
✘ Enter a whole address, such as
  oncall@example.com, or leave it empty
  to page nobody

通知の送信先
 運用チーム
失敗したときに知らせる相手の名前を入力し
ます
```

```text
Callouts (40x11, 0-based):
1. r0-r1 Label -- wraps; the required mark follows its last word
2. r3 c0 Mark -- once, on the note's first row
3. r4 c2 Note -- later rows start under the words
```

```wireframe 16x17 id=wrap-16
Escalation
address for the
team on call *
│oncall@example│
✘ Enter a whole
  address, such
  as
  oncall@example
  .com, or leave
  it empty to
  page nobody

通知の送信先
 運用チーム
失敗したときに知
らせる相手の名前
を入力します
```

```text
Callouts (16x17, 0-based):
1. r0-r2 Label -- wraps, never cut
```

A long label beside its control wraps in its own column, and the control stays on the first row.

At 80 columns:

```wireframe 80x5 id=wrap-beside-80
  Escalation  │oncall@example                                                  │
   address *  ✘ Enter a whole address, such as oncall@example.com

Keep logs after a failed deploy                          30 days              ▾
Older logs are deleted at midnight and cannot be brought back
```

```text
Callouts (80x5, 0-based):
1. r0-r1 c0-c11 Label -- `grid`: right-aligned, row by row
2. r1 c14 Error -- starts under the control, beside the label's second row
3. r3 c0-c8 Label -- `row`
```

```text
── chars ──
  Escalation  │oncall@example                                                  │
   address *  ✘ Enter a whole address, such as oncall@example.com

Keep logs after a failed deploy                          30 days              ▾
Older logs are deleted at midnight and cannot be brought back
── style ──
..eeeeeeeeee..EppppppppppppppssssssssssssssssssssssssssssssssssssssssssssssssssE
...eeeeeeeee..eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee

........................................................spppppppssssssssssssssds
hhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhh
── legend ──
.  default
s  bg=surface -- the well
p  fg=primary bg=surface -- the value
d  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
E  fg=error bg=surface -- the invalid edge
h  fg=secondary -- secondary text off the well
e  fg=error -- the error
```

At 40 columns:

```wireframe 40x9 id=wrap-beside-40
  Escalation  │oncall@example          │
   address *  ✘ Enter a whole address,
                such as
                oncall@example.com

Keep logs after    30 days            ▾
a failed deploy
Older logs are deleted at midnight and
cannot be brought back
```

```text
Callouts (40x9, 0-based):
1. r0-r1 c0-c11 Label -- `grid`: right-aligned, row by row
2. r1 c14 Error -- starts under the control, beside the label's second row
3. r5 c0-c8 Label -- `row`
```

### A settings form

Seven `grid` fields a blank row apart: one that fails, one with focus, and one of each control a settings screen uses. From 34 columns up the labels stand beside their controls; the program holds the form to a [readable width](../primitives/readable-width.md) at 120.

At 80 columns:

```wireframe 80x15 id=form-80
      Name *  │vale-api                                                        │
              ✘ Enter a name

       Email  ▌rob@example.com                                                 ▐
              Where alerts go

      Region   eu-west-1                                                      ▾

     Retries   3                                                        │ ˄ │ ˅

   API token   ••••••••••••••                                            │ Show

      Alerts  true

       Notes   Page the on-call only for a failed deploy.
```

```text
Callouts (80x15, 0-based):
1. r0 c6-c11 Label -- right-aligned in 12 cells; `error` while the field fails
2. r0 c14-c79 Control -- an empty [Input](input.md) that fails: `│` edges, its placeholder kept
3. r1 c14-c27 Error -- under the control, on its first column
4. r3 c7-c11 Label -- `focus`, bold: focus is in its control
5. r4 c14-c28 Hint -- `secondary`
6. r6 c78 Control -- a [Picker](../widgets/picker.md) menu, closed
7. r12 c14-c17 Control -- a [Toggle](../widgets/toggle.md) with no label of its own draws its word
8. r14-r14 c14-c79 Control -- an [Editor](editor.md); the label stands beside its first row
```

```text
── chars ──
      Name *  │vale-api                                                        │
              ✘ Enter a name

       Email  ▌rob@example.com                                                 ▐
              Where alerts go

      Region   eu-west-1                                                      ▾

     Retries   3                                                        │ ˄ │ ˅

   API token   ••••••••••••••                                            │ Show

      Alerts  true

       Notes   Page the on-call only for a failed deploy.
── style ──
......eeeeee..EddddddddssssssssssssssssssssssssssssssssssssssssssssssssssssssssE
..............eeeeeeeeeeeeee

.......LLLLL..FpppppppppppppppXssssssssssssssssssssssssssssssssssssssssssssssssF
..............hhhhhhhhhhhhhhh

..............spppppppppssssssssssssssssssssssssssssssssssssssssssssssssssssssds

..............spssssssssssssssssssssssssssssssssssssssssssssssssssssssssbpppbpps

..............sppppppppppppppssssssssssssssssssssssssssssssssssssssssssssbppppps

..............tttt

..............sppppppppppppppppppppppppppppppppppppppppppsssssssssssssssssssssss
── legend ──
.  default
s  bg=surface -- the well
p  fg=primary bg=surface -- the value
d  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
b  fg=border bg=surface -- a divider in the well
F  fg=focus bg=surface bold -- the focused edge
E  fg=error bg=surface -- the invalid edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
h  fg=secondary -- secondary text off the well
e  fg=error -- the error
L  fg=focus bold -- the label of the field that holds focus
t  fg=success -- `true`
```

At 40 columns:

```wireframe 40x16 id=form-40
      Name *  │vale-api                │
              ✘ Enter a name

       Email  ▌rob@example.com         ▐
              Where alerts go

      Region   eu-west-1              ▾

     Retries   3                │ ˄ │ ˅

   API token   ••••••••••••••    │ Show

      Alerts  true

       Notes   Page the on-call only
               for a failed deploy.
```

```text
Callouts (40x16, 0-based):
1. r0 c6-c11 Label -- right-aligned in 12 cells; `error` while the field fails
2. r0 c14-c39 Control -- an empty [Input](input.md) that fails: `│` edges, its placeholder kept
3. r1 c14-c27 Error -- under the control, on its first column
4. r3 c7-c11 Label -- `focus`, bold: focus is in its control
5. r4 c14-c28 Hint -- `secondary`
6. r6 c38 Control -- a [Picker](../widgets/picker.md) menu, closed
7. r12 c14-c17 Control -- a [Toggle](../widgets/toggle.md) with no label of its own draws its word
8. r14-r15 c14-c39 Control -- an [Editor](editor.md); the label stands beside its first row
```

```text
── chars ──
      Name *  │vale-api                │
              ✘ Enter a name

       Email  ▌rob@example.com         ▐
              Where alerts go

      Region   eu-west-1              ▾

     Retries   3                │ ˄ │ ˅

   API token   ••••••••••••••    │ Show

      Alerts  true

       Notes   Page the on-call only
               for a failed deploy.
── style ──
......eeeeee..EddddddddssssssssssssssssE
..............eeeeeeeeeeeeee

.......LLLLL..FpppppppppppppppXssssssssF
..............hhhhhhhhhhhhhhh

..............spppppppppssssssssssssssds

..............spssssssssssssssssbpppbpps

..............sppppppppppppppssssbppppps

..............tttt

..............spppppppppppppppppppppssss
..............sppppppppppppppppppppsssss
── legend ──
.  default
s  bg=surface -- the well
p  fg=primary bg=surface -- the value
d  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
b  fg=border bg=surface -- a divider in the well
F  fg=focus bg=surface bold -- the focused edge
E  fg=error bg=surface -- the invalid edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
h  fg=secondary -- secondary text off the well
e  fg=error -- the error
L  fg=focus bold -- the label of the field that holds focus
t  fg=success -- `true`
```

```wireframe 34x17 id=form-34
      Name *  │vale-api          │
              ✘ Enter a name

       Email  ▌rob@example.com   ▐
              Where alerts go

      Region   eu-west-1        ▾

     Retries   3          │ ˄ │ ˅

   API token   •••••••••••…│ Show

      Alerts  true

       Notes   Page the on-call
               only for a failed
               deploy.
```

```text
Callouts (34x17, 0-based):
1. r0 c6-c11 Label -- right-aligned in 12 cells; `error` while the field fails
2. r0 c14-c33 Control -- an empty [Input](input.md) that fails: `│` edges, its placeholder kept
3. r1 c14-c27 Error -- under the control, on its first column
4. r3 c7-c11 Label -- `focus`, bold: focus is in its control
5. r4 c14-c28 Hint -- `secondary`
6. r6 c32 Control -- a [Picker](../widgets/picker.md) menu, closed
7. r12 c14-c17 Control -- a [Toggle](../widgets/toggle.md) with no label of its own draws its word
8. r14-r16 c14-c33 Control -- an [Editor](editor.md); the label stands beside its first row
```

Under 34 columns every field stacks.

```wireframe 24x23 id=form-24
Name *
│vale-api              │
✘ Enter a name

Email
▌rob@example.com       ▐
Where alerts go

Region
 eu-west-1            ▾

Retries
 3              │ ˄ │ ˅

API token
 ••••••••••••••  │ Show

Alerts
true

Notes
 Page the on-call only
 for a failed deploy.
```

```text
Callouts (24x23, 0-based):
1. r0 c0-c5 Label -- above its control: beside it the control would have under 20 cells
2. r2 c2-c13 Error -- under the control
3. r4 c0-c4 Label -- `focus`, bold
```

## Key table

A field is no focus stop and takes no key. Its control is the stop, gets keys first and passes on what it does not use; Tab and Shift-Tab are the graph's and go from control to control in the order the fields are written.

| Key            | Precondition                 | Effect                                                    | Consumed |
| -------------- | ---------------------------- | --------------------------------------------------------- | -------- |
| Tab, Shift-Tab | focus in the control         | the graph moves focus to the next or the previous control | yes      |
| Enter          | the control does not take it | none; goes on to the program, which can submit the form   | no       |
| Esc            | the control does not take it | none; goes on to the program, which can close the form    | no       |
| any other      | always                       | none                                                      | no       |

When focus comes to a control in a [ScrollView](scroll.md), the whole field is brought into sight, its label and note with it. A field taller than the view shows its label first.

## Mouse table

| Event      | Region                | Precondition                                    | Effect                                                                                                                | Consumed                           |
| ---------- | --------------------- | ----------------------------------------------- | --------------------------------------------------------------------------------------------------------------------- | ---------------------------------- |
| click      | Label, Required mark  | enabled, the first control acts on it           | the control acts as if pressed: a toggle without a label of its own flips; a picker's menu or a [Menu](menu.md) opens | yes                                |
| click      | Label, Required mark  | enabled, the first control only takes the focus | an input, a date, a radio group, segments or a toggle with a label of its own takes the focus and changes nothing     | the press, when it moves the focus |
| click      | Label, Required mark  | disabled or no control                          | none                                                                                                                  | no                                 |
| click      | Note                  | always                                          | none; its words are plain text                                                                                        | no                                 |
| click      | Control               | always                                          | the control's own                                                                                                     | the control's                      |
| click      | Hairline, blank cells | always                                          | none                                                                                                                  | no                                 |
| wheel-up   | Field                 | the control does not take it                    | none; the view around it scrolls                                                                                      | no                                 |
| wheel-down | Field                 | the control does not take it                    | none; the view around it scrolls                                                                                      | no                                 |

On a phone a press on the label acts on the control, so a stacked field gives a finger two rows to hit, its label and its control, where the control alone is one; the note adds none. A control where the place pressed says something, such as a text input, a one-time code, a slider, a calendar, a date, a radio group or segments, takes the focus and changes nothing. So does a toggle with a label of its own, since the field's label then names the group. A control the press acts on answers as on its own cells, so a toggle without a label of its own flips when the finger lets go. A press on text of the label never selects it, and a press on the note does nothing at all; [text selection](../primitives/text-selection.md) is the terminal's. In a layer, what a press on the label asks and the control does not take goes no further: unlike a press on the control's own cells, it does not reach the layer's owner.

`disabledContent()` disables a field, a form or one control, and everything in it. A scroll view inside it is inert too and does not scroll; `ScrollView { form.disabledContent() }` does.

A field has no hover look: nothing changes while the pointer is on the name or on what is written beneath, and the control follows its own page. (owner to weigh) The alternative underlines the label, since a press on it acts.

## Colour

| Part          | At rest                   | Focused       | Failing                            | Disabled   |
| ------------- | ------------------------- | ------------- | ---------------------------------- | ---------- |
| label         | `primary`, or `tone`      | `focus`, bold | `error`; focused, `error` and bold | `disabled` |
| required mark | `error`                   | `error`       | `error`                            | `disabled` |
| hint          | `secondary`               | `secondary`   | replaced by the message            | `disabled` |
| error         | not drawn                 | not drawn     | `error`, mark and words            | `disabled` |
| warning       | `warning`, mark and words | `warning`     | replaced by the error              | `disabled` |
| hairline      | `border`                  | `border`      | `border`                           | `border`   |

## Degradation

- **`NO_COLOR`.** The marks and the words carry an error; a focused label is bold and a disabled one dim. No column moves.

```wireframe 40x16 id=form-no-colour-40
      Name *  │vale-api                │
              ✘ Enter a name

       Email  ▌rob@example.com         ▐
              Where alerts go

      Region  │eu-west-1              ▾│

     Retries  │3                │ ˄ │ ˅│

   API token  │••••••••••••••    │ Show│

      Alerts  true

       Notes  │Page the on-call only   │
              │for a failed deploy.    │
```

```text
Callouts (40x16, 0-based):
1. r0 Control -- `│` edges at rest and failing alike; the `✘` under it tells them apart
2. r3 Control -- `▌` `▐` edges while focused, and a bold label
```

- **ASCII.** `✘` is `[!!]` and `⚠` is `[!]`, so a note's words start five or four cells in; the hairline is `-`.

```wireframe 40x21 id=default-ascii-40
App name *
 booking-api
Lowercase letters, numbers and hyphens

Port
|70000                                 |
[!!] Enter a valid port number

Region
 eu-west-1                            v
[!] eu-west-1 is nearly at capacity

Token [!!]
|Required                        | Show|

Sync [!]
Sync now                             [x]

API key
 **************                  | Show
Stored in ~/.config/vale
```

```text
Callouts (40x21, 0-based):
1. r6 c0-c3 Error -- `[!!]`
2. r10 c0-c2 Warning -- `[!]`
3. r12 c6-c9 Flag -- after the label
```

```wireframe 40x13 id=row-ascii-40
Auto-update        daily              v
Looks each day, updates at boot
----------------------------------------
Retries            3            | ^ | v
----------------------------------------
Endpoint           https://ci.exampl...
[!] Slow to respond, retrying
----------------------------------------
Open at login                       true
Start vale-api when you sign in
----------------------------------------
Telemetry                          false
[!!] Turned off by your admin
```

```text
Callouts (40x13, 0-based):
1. r2 Hairline -- `-`
2. r3 c32-c38 Control -- the stepper in ASCII
```

- **No room.** A field given fewer rows than it needs keeps its control and its label and is cut from the end; the scroll view around a form is what shows the rest.

## Open questions

- **Stacked or beside, for a form.** Proposed: a settings form uses `grid`, which is one row a field and holds down to 34 columns. (owner to weigh) The alternative is `row`, which reads as a settings list but leaves a gap between label and control on a wide screen:

```text standalone
── chars ──
Name                                 vale-api
────────────────────────────────────────────────────────────
Region                               eu-west-1            ▾
────────────────────────────────────────────────────────────
Alerts                                                  true
── style ──
....................................sppppppppsssssssssssssss
llllllllllllllllllllllllllllllllllllllllllllllllllllllllllll
....................................spppppppppssssssssssssds
llllllllllllllllllllllllllllllllllllllllllllllllllllllllllll
........................................................tttt
── legend ──
.  default
s  bg=surface -- the well
p  fg=primary bg=surface -- the value
d  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
l  fg=border -- a hairline or divider
t  fg=success -- `true`
```

- **A warning's edges.** Proposed: none; the words under the control are in `warning` and the control stays at rest, so only what must be put right marks the control. (owner to weigh) The alternative is the reference's, the edges in `warning` too:

```text standalone
── chars ──
      Region  │eu-west-1                  ▾│
              ⚠ Almost at its limit
── style ──
..............WpppppppppssssssssssssssssssdW
..............wwwwwwwwwwwwwwwwwwwww
── legend ──
.  default
s  bg=surface -- the well
p  fg=primary bg=surface -- the value
d  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
w  fg=warning -- the warning
W  fg=warning bg=surface -- the edge of a control with a warning
```

- **A disabled scroll view.** Proposed: a scroll view inside `disabledContent()` does not scroll, so an app puts the modifier on what the scroll view holds. (owner to weigh) The alternative scrolls it by the wheel and its keys while it stays disabled, which `disabledContent()` would ask of the views it makes inert; plain `.inert()` would still pass the wheel to the page.
- **Bringing the whole field into sight.** Proposed: a scroll view reveals the field and not the control alone, so an error is never left under the edge. (owner to weigh) The alternative is the control's rows only, which needs nothing from [ScrollView](scroll.md).
