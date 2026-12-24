---
kind: reference
---

# Designing views

How to compose a screen from [kinds](kinds.md) so that it reads as one application: a page of a few quiet parts, colour only where it means something, one thing to press, every state drawn, and every key shown. The kinds draw the look; this page says how to put them together. Each rule is a rule about structure and props, so a view that follows it needs no styling of its own.

The role names are those of [the design tokens](tokens.md). The wireframes in a kind's page show how that kind draws; the wireframes here show how kinds sit on a page.

## The rules

1. **A page, not a pile of cards.** A head row, a short strip of numbers, tabs between views, and in each view its table at the full width beside the selected item's card. A card holds one object; never a table, a strip of stats, or another card. ([Page structure](#page-structure))
2. **Reach for a kind before building one.** Each kind is drawn, sized, themed, and described to the emitter once, for every program that uses it. ([What to reach for](#what-to-reach-for))
3. **Colour carries meaning only.** Tones and roles, never a colour of your own. ([Colour only for meaning](#colour-only-for-meaning))
4. **One primary action.** It acts on the selection: in the selected item's card, or on the selected row when there is no card. ([Buttons](#buttons))
5. **Four states for every view:** loading, empty, error, and success. ([The four states](#the-four-states))
6. **Keys are the app's, and visible.** The program handles every key, and the screen shows each one next to the action it runs. ([Keyboard](#keyboard))

## Page structure

A screen is one page read from the top: what it is and how it is doing, where you can go, then the one thing you are looking at.

```text
head row     Deploys  prod · eu-west-1 · updated 2 min ago     [Canary running] [Refresh r]
stats strip  Services 6 │ Error rate 0.42% │ p95 latency 182 ms │ Awaiting promotion 2
tabs         Services 6   Deploys 41   Alerts 2   Config
view         description ········ [All | Needs attention]   ┌ search 3.2.0-rc.1 [Promote p] ┐
             table, full width, one grow column             │ facts and actions             │
dock         key legend, or a confirm while one is open
```

- **The head row** is a [`Row`](kinds/row.md) directly on the page, not a card. On the left, the page's name and quiet meta text after it (the address it watches, when it last updated); on the right, status [`Badge`](kinds/badge.md)s and the page's global controls.
- **The stats strip** holds the few numbers the page is about, at most four, right under the head row. A [`Stats`](kinds/stats.md) strip has no box of its own, so it never sits in a card. A page with nothing to sum up leaves it out.
- **Tabs** serve more than two panels: one [`Tabs`](kinds/tabs.md) strip under the head and the stats, a tab per view, each labelled with the view's name and, where it helps, a quiet count. One view shows at a time, at the full width. Two panels can simply stack.
- **A view** is its data, directly on the page: a full-width [`Table`](kinds/table.md) with no card around it, optionally a toolbar row above it (a quiet description on the left, a segmented `Tabs` or buttons on the right), and the selected item's card beside it. Master and detail share a row; two unrelated panels never do.
- **Cards are objects**: the selected item's detail, an error, one entity among siblings. A [`Card`](kinds/card.md) is never the frame around a table, a stats strip, or another card.
- **The dock** holds what stays at the bottom: the key legend or a status bar, and in their place a [`Confirm`](widgets/confirm.md) while one is open. The confirm fills its question's and its buttons' rows in its tone, puts a question that does not fit beside its buttons on a row above them, and takes the keyboard until it is answered.

A terminal can be narrow. A page that reads at 40 columns, the `mobile` width of [the viewports](tokens.md#viewports), reads everywhere, so a master and its detail card stack when the width cannot hold both, and the table drops its least important columns first.

## What to reach for

| You want                                          | Use                                                                               | Not                                               |
| ------------------------------------------------- | --------------------------------------------------------------------------------- | ------------------------------------------------- |
| A few headline numbers                            | [`Stats`](kinds/stats.md) under the head row                                      | Stats in a card; a row of text and badges         |
| Several panels                                    | [`Tabs`](kinds/tabs.md) under the head, one view at a time                        | Every panel at once; a grid of cards              |
| Rows that share columns, one picked               | [`Table`](kinds/table.md), selectable, at the full width                          | A table in a card; a column of text built by hand |
| The selected row's facts and actions              | A detail [`Card`](kinds/card.md) beside the table, holding a [`KV`](kinds/kv.md)  | A button on every row                             |
| One object among siblings, a confirm, an error    | A `Card` with a head, a tone when the whole panel means it                        | A card around a table, stats, or cards            |
| A handful of labelled facts                       | [`KV`](kinds/kv.md)                                                               | Text rows aligned by spaces                       |
| A column of things to pick from                   | [`List`](kinds/list.md) of [`Item`](kinds/item.md)s                               | A table of one column                             |
| A long list, log, or transcript in a fixed height | [`Scroll`](kinds/scroll.md)                                                       | Cutting a stack at a height                       |
| An action                                         | [`Button`](kinds/button.md)                                                       | Styled text that looks pressable                  |
| One value out of a set                            | [`Picker`](kinds/picker.md)                                                       | A row of buttons                                  |
| A setting that is on or off                       | [`Switch`](kinds/switch.md)                                                       | A button that changes its own label               |
| A status word                                     | A [`Badge`](kinds/badge.md) with a tone, or the word in its tone's colour         | A colour of your own                              |
| A key hint                                        | The key on the [`Button`](kinds/button.md); the page's others in the legend       | `[r] refresh` typed into text                     |
| Prose, logs, code                                 | [`Md`](kinds/md.md), [`Ansi`](kinds/ansi.md), [`Code`](kinds/code.md)             | Text wrapped by hand                              |
| A document to read, edit and comment on           | [`Doc`](kinds/doc.md)                                                             | An `Md` and an `Editor` side by side              |
| Work in progress                                  | [`Spinner`](kinds/spinner.md) naming the work                                     | "Loading…"                                        |
| A view whose data is on its way                   | [`Skeleton`](kinds/skeleton.md) in the view's place                               | A bare spinner in an empty pane                   |
| A view with nothing in it yet                     | [`Empty`](kinds/empty.md): what is missing, why, and the one button that fixes it | An empty frame, a lone "No data"                  |
| A dialog or a sheet                               | [`Overlay`](kinds/overlay.md) with its buttons in its foot                        | A card in the page                                |
| A fleeting confirmation                           | [`Toast`](kinds/toast.md)                                                         | A line that stays                                 |
| Facts along the bottom                            | [`Status`](kinds/status.md) in the dock                                           | A text footer                                     |
| A text field                                      | [`Input`](kinds/input.md)                                                         | —                                                 |

The full list is [the kind table](kinds.md).

## Colour only for meaning

Most of a view is neutral. Colour says one thing per use, and each tone below says one thing:

| Tone      | Means                                                          |
| --------- | -------------------------------------------------------------- |
| `accent`  | Selection, the primary action, focus, a link; work in progress |
| `error`   | Failed, down, deleted, destructive                             |
| `info`    | A second in-progress state beside the first; neutral news      |
| `muted`   | Idle, stale, off, skipped, cancelled                           |
| `pending` | Waiting on someone: queued, awaiting approval, not started     |
| `success` | Healthy, passed, done, added                                   |
| `user`    | The user's own content                                         |
| `warning` | Degraded, slow, needs attention soon, a conflict               |

- A **node** takes a tone (a badge, a card, a dot, a meter); a **word** takes the colour of its tone.
- Colour the word or the dot, not the row. A table whose rows are tinted by status reads as noise; a dot before the name reads at a glance. The one tinted row is a confirm in the dock, which takes the keyboard and so must not be missed.
- A card takes a tone only when the whole panel means it: a failed run. A panel with one bad number keeps a neutral frame and colours the number.
- Never a hard-coded colour. Roles follow the terminal's palette and the user's theme, and when colour is off the text still says the same thing, because a state is always a word or a glyph first.

## Buttons

| Variant   | For                                                                                        | On screen       |
| --------- | ------------------------------------------------------------------------------------------ | --------------- |
| `default` | Most actions: Refresh, Open, Retry                                                         | any             |
| `primary` | The one action the screen exists for, on the selected item: Promote, Approve, Commit       | one             |
| `quiet`   | Secondary actions in a bar or a head, Cancel, toggles that sit in text                     | any             |
| `danger`  | The destructive action: the confirming button of its confirm, or the trigger that opens it | one, in context |

- Labels are verbs in sentence case ("Roll back", "Open logs"), not "OK".
- The key a button answers to is part of the button, so the screen shows it where the action is.
- A button that is running keeps its width and sends nothing more; a button that cannot act says why.
- With a detail card beside a table, the selected item's action is the primary button in the card's head, and the rows carry no buttons. Without one, only the selected row's button is primary. Either way the screen has one primary, and it follows the selection.
- A destructive action asks in a [`Confirm`](widgets/confirm.md) with the error tone and a `danger` button, the highlight starting on Cancel; a consequential one asks with the accent tone and a `primary` button, the highlight starting on it. Cancel is `quiet`.

## Tables

A [`Table`](kinds/table.md) sizes its columns, hides the least important ones when narrow, and draws only the rows on screen.

- One column takes the spare width: the main text one (the name, the step id). Never a number, a trend, a badge, or a button; the spare width would land between a name and its values.
- Numbers are right-aligned with their unit (`182 ms`); secondary values take the `muted` tone.
- Say what is hidden first when the table is narrow: the main text column last, the numbers next, trends and secondary columns first.
- A duration is text (`4m 12s`), drawn again as it grows.
- Long paths are cut in the middle, with the whole value one gesture away.

## Activating a row

A row of a [`Table`](kinds/table.md), a [`List`](kinds/list.md), a [`Tree`](kinds/tree.md) or a [`Picker`](kinds/picker.md) is chosen, then activated. Choosing moves the selection, or the tree's cursor; activating opens the row, as Enter does. `rowActivates(on:)` on a view sets which press activates a row in every table, list, tree and picker inside it, nested ones included. No other kind reads it: an [`Item`](kinds/item.md) outside a list, a nav, a menu, tabs and a breadcrumb ignore it.

| Value          | A press                                                       | Its release                                                           | The second press of a click | A third or later press |
| -------------- | ------------------------------------------------------------- | --------------------------------------------------------------------- | --------------------------- | ---------------------- |
| `.secondPress` | chooses the row; on the row already chosen it reports nothing | nothing                                                               | activates the row           | nothing                |
| `.firstPress`  | chooses the row                                               | activates the row when it lands on the row pressed; elsewhere nothing | nothing                     | nothing                |

- `.secondPress` is the default. Use `.firstPress` where a row's detail is a screen of its own, as on a phone-sized terminal, so one tap opens it; beside a detail that is already in sight, keep the double press.
- Activating a row that is not chosen chooses it first: the program hears `select` (or `cursor`), then `activate`, in one update. Choosing reports only a row other than the one the program states.
- A drag off the row, or a release that never comes, activates nothing; the row stays chosen. A double press under `.firstPress` activates once.
- The keys and the wheel only choose or scroll under either value, and Enter activates.
- A press that continues a click whose view acted (a row's activation or a chosen menu item) and is no longer under it reaches no view. The second press of a double press that opened a row's screen therefore presses nothing on that screen. When the view that took the earlier press did not act, the press reaches the view now under it as a single press.
- Set the value on the view whose rows it governs. Set on a screen around it, it reaches every list on the screen, such as a list of checks inside a card that opens its own detail on a double press.
- A table reads it only when it is `selectable` and not `multi`: on a `multi` table a press picks or unpicks the row, and only the double press and Enter activate. Button cells, bar buttons, Clear and sortable heads do their own action and never choose or activate.
- On a tree, a press on a chevron folds under either value and never activates. A group's label folds where a leaf's activates: on the double press under `.secondPress`, on the release under `.firstPress`.
- A disabled row, the scroll mark's column, a table's header, and the empty space below the rows never choose or activate. A picker's disabled row is the exception: a press chooses it, so its reason can be read, and nothing activates it.

## Letting go on a button

A [`Button`](kinds/button.md), a member of a [`Buttons`](kinds/buttons.md) group, a [`Confirm`](widgets/confirm.md)'s two buttons, and a [`Table`](kinds/table.md)'s buttons, in its cells and its selection bar, `Clear` included, act when the pointer is let go on them, not when it is pressed.

- A press takes the pointer, moves focus as any press there does, and runs nothing. When focus lands on a view partly out of sight, the page scrolls to show it once the pointer is let go, so the button stays under it. The press is taken back by dragging off the button before letting go; dragging off and back still acts.
- The release acts only on the button that was pressed. Letting go on another button, as on the neighbour in a group, runs neither, and a press elsewhere let go on a button runs nothing.
- A button that is disabled, busy, hidden, `inert()` or gone when the pointer is let go runs nothing, and neither does one that was busy at the press. A menu or a confirm that opened over the page in between keeps the release from the button.
- A button is the same one while its place in the view tree is the same: when its label or action changed during the press, the release runs the action it has then, so a label that counts loses no click. Give a button that must not take over another's press an `id` or a branch of its own. A table's button is known by its row, its column or its place in the bar, and its act, so a cell whose act changed runs nothing.
- A button's key acts at once: there is nothing to drag off.
- A double click is two clicks. When the first replaced the button or the page, it did so on its release, so the second press reaches what is there now, as a single press, and a button there acts when it is let go. That lets `Play` turn to `Pause` and back under one finger; a program that opens a page from a button keeps a `danger` action off that cell, or asks in a confirm.
- Tabs, nav items, menu titles and rows, breadcrumbs, pagers, sortable heads and a tree's chevrons act on the press; the rows of tables, lists, trees and pickers follow [Activating a row](#activating-a-row).

## Pressing a button from the row beside it

A finger on a phone often lands one row above or below a [`Button`](kinds/button.md), which is one row tall. `buttonPressArea(_:)` on a view sets which cells press every button inside it, the members of a [`Buttons`](kinds/buttons.md) group included. No other kind reads it: tabs, nav items, menu titles, rows and a table's row buttons answer on their own cells.

| Value           | A press on the button | A press on the blank row directly above or below it |
| --------------- | --------------------- | --------------------------------------------------- |
| `.drawn`        | presses it            | nothing, as on any blank cell                       |
| `.adjacentRows` | presses it            | presses it, when nothing else takes the press       |

- `.drawn` is the default. Use `.adjacentRows` where the screen is read on a phone, by the same condition as `.firstPress` rows; the setting changes no drawing and no layout.
- The row counts as blank only when every cell across the button's visible width is: no text, border edge, fill or rule. The inside of a border and the padding around the button are blank. So the gap between a key and its value, or the space beside other text in line with the button, presses nothing.
- A view that takes the press where it lands comes first, and so does an open menu or a confirm: a press outside one only closes it.
- Between two buttons, one directly below the press and one directly above, the lower one takes it. A disabled one there, or one whose row is not blank, takes nothing and leaves nothing to the other. An `inert()` one is passed over.
- The press and its release count as on the button: a press on the button or beside it, let go on the button or beside it, acts, and one let go anywhere else runs nothing. The release is judged as a press there would be, so letting go on a row that another button takes, or that is not blank, runs nothing. The press moves focus as one on the button does. A `danger` button takes such a press as any other does, so one that needs asking asks in a [`Confirm`](widgets/confirm.md). A confirm's own buttons have its question or its rule above them, so no press beside them reaches them.

## The four states

Design each one; none is an afterthought.

| State   | Show                                                                                                                  | Not                                                         |
| ------- | --------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------- |
| Loading | The page as it will be: a [`Skeleton`](kinds/skeleton.md) shaped like the view, or a spinner naming the work          | A bare spinner in an empty pane, "Loading…"                 |
| Empty   | The table's empty line, or an [`Empty`](kinds/empty.md) in the view's place: what is missing, why, and what fixes it  | An empty frame, a missing view                              |
| Error   | A `Card` with an error tone in place of the view: what failed in its head, the tool's own message, and a Retry button | A red line that scrolls away, a toast for a lasting failure |
| Success | The change itself: the row's state turns, the count ticks. A toast only when the effect is out of sight               | A dialog, a banner that stays                               |

Keep the view's identity the same across the states, so it stays put while its content changes. The head row, the stats, and the tabs stay drawn throughout.

## Keyboard

Every action the pointer reaches, a key reaches, and the keys show.

- The program owns the keys. A button never takes focus from the program, so a click leaves the keys where they were. A confirm is the one exception: while it asks it takes every key but Ctrl-C, and the view that has focus keeps it and draws as unfocused. Left, Right, Tab and Shift-Tab move its highlight between its two buttons, and Return presses the highlighted one.
- Show each key where its action is: on the button, and the page's other keys in the legend in the dock.
- One view has focus from launch, so the keys work before anything is pressed. Mark the view the screen is about, such as its main table, with `prefersDefaultFocus()`; otherwise focus starts on the first view that takes it. A live sample on a page whose keys are the program's is `inert()`.
- A failed save sends focus to the first field that keeps the form from being saved, and scrolls to it. Name the fields with `focused(_:equals:)` and set the value. Give each field a second name for this, such as `.problem(.email)` around `.field(.email)`, so that a second failed save scrolls back to a field that still has focus.
- To check a field when it is left, do it when the focus value changes from the field's name. With a second name for a failed save, `.problem(.email)` still means the email field, so a change between a field's two names leaves no field. A button takes no focus, so pressing Save leaves no field either.
- Use the usual ones: Tab and Shift-Tab move focus, `[` and `]` switch views, the arrows and `j`/`k` move the selection of a list, a table and a tree, Home and End or `g` and `G` go to its first and its last row, Return opens it, `r` refreshes, `/` filters.
- Escape backs out one layer at a time: a confirm, then a filter or search, then an open detail. A selection is not a layer, so Escape does not clear it. With nothing left to back out of, Escape and `q` quit a full-screen app.
- Moving the selection by key changes the selection and the table scrolls it into view. Nothing animates what happens a hundred times a day.

## Anti-patterns

- **A card in a card.** A head card with a stats well inside it, or a panel card holding cards of its own: frames inside frames, and every level of padding costs columns.
- **A dashboard as a grid of cards.** Six cards of three lines each. Make it a table and the selected item's card, and send the other panels to tabs.
- **A page head as a card that holds everything.** The head is a row on the page.
- **Every panel at once.** Lanes, workers, steps, and checks stacked on one screen. One view at a time, tabs between them.
- **Hand-made tables, buttons, and colours.** A kind already has the look, the press, the keys, and the states.
- **Facts as a run of text.** A line of quiet labels and values is a [`KV`](kinds/kv.md).
- **Colour on every row.** Colour the dot or the word that carries the state.
- **A number or a trend that grows.** The spare width belongs to the name column.

## Review checklist

Before a view ships:

- [ ] The page reads from the top: a head row, then at most four stats, then tabs when there are more than two panels.
- [ ] No card holds a table, a stats strip, or another card; cards are objects.
- [ ] One view shows at a time, at the full width; only master and detail sit side by side.
- [ ] No kind is rebuilt by hand.
- [ ] No colour of the view's own; colour appears only where it means a state, on a dot, a badge, a word.
- [ ] At most one `primary` button on screen, on the selection.
- [ ] Each table has one column that takes the spare width, its main text; numbers are right-aligned with their units.
- [ ] Destructive actions ask in an error-toned confirm with a `danger` button, the highlight on Cancel; Cancel is `quiet`.
- [ ] Loading, empty, error, and success each look designed.
- [ ] Every action has a key, the key works, and the screen shows it; Tab and Shift-Tab move focus and `[` and `]` switch views.
- [ ] Escape backs out one layer at a time, and `q` quits when nothing is left.
- [ ] The screen reads at 40 columns, in a dark and a light theme, and with colour off.

## Related pages

- [Design tokens](tokens.md): the roles and glyphs the rules above name.
- [Kinds](kinds.md): every kind, its status, and its milestone.
