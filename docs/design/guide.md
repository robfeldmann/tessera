---
kind: reference
---

# Designing views

The kinds are parts; this page is about the screen they add up to. A screen put together as described here feels like one program: its shape is predictable, colour catches the eye only when there is news, the next step is obvious, each condition its data can be in has been drawn, and the keys are on show. Which kinds you use and which props you set decide all of that, so none of it takes styling of your own. Role names come from [the design tokens](tokens.md). Each kind's page shows how that kind draws.

The ideas began with [Designing Views](https://docs.stencil.so/tern/guides/design.html), Stencil's guide for their Tern terminal. The wording and the example are Tessera's, and so are the rules for cells, presses, and focus.

## The rules

1. **Give every action a key, and show it.** The program reads the keyboard itself, and nobody presses a key they cannot see. ([Keyboard](#keyboard))
2. **Lay out a page, not a heap of boxes.** Downwards: a title line, a few figures, tabs to move between views, then the view, a table with a card for whatever is selected in it. A card stands for a single thing, so tables, figure strips and other cards stay outside it. ([Page structure](#page-structure))
3. **Use the kind that exists.** Its drawing, sizing, theming and description to the emitter are written once and shared by every program. ([Which kind to use](#which-kind-to-use))
4. **Offer one primary action,** aimed at the selection. It sits in the card that shows the selected item, or on that item's row where the screen has no card. ([Buttons](#buttons))
5. **Treat colour as information.** Say it with tones and roles, and never pick a colour yourself. ([Colour only for meaning](#colour-only-for-meaning))
6. **Draw all four states** of each view: loading, empty, success and error. ([The four states](#the-four-states))

## Page structure

A full-screen program is a single page. From the top it answers, in turn: what is this and how is it doing, what else is there, and what am I working on now.

```text
head row     Loans  Eastside branch · synced 2 min ago            [Desk open] [Refresh r]
stats strip  On loan 214 │ Due today 17 │ Overdue 6 │ Holds ready 4
tabs         Loans 214   Holds 31   Members 1,308
view         copies out ····· [All | Overdue]     ┌ The Left Hand of Darkness  [Renew n] ┐
             table across the page, title grows   │ borrower, due date, past renewals    │
dock         key legend; an open confirm covers it
```

- **The head row** is a plain [`HStack`](kinds/row.md) at the top of the page, with no card around it. Its left end names the program and follows the name with quiet facts that place it: what it is looking at and how fresh that is. Its right end holds status [`Badge`](kinds/badge.md)s and the controls that act on the whole page.
- **The stats strip** carries the figures that sum the page up, four at the very most, directly below the head row. [`Stats`](kinds/stats.md) draws no frame and goes on the page itself, never inside a card. Leave it out when the page has nothing worth summing.
- **Tabs** come in past two panels: one [`TabBar`](kinds/tab-bar.md) below the figures, a tab to a view, named for it and counted where the number tells something. Only the chosen view is drawn, across the whole width. Two panels may just sit one above the other.
- **A view** puts its data straight onto the page: a [`Table`](kinds/table.md) as wide as the page, unframed. A toolbar row may go above it, saying quietly at one end what the table holds and offering a segmented [`Picker`](widgets/picker.md) or buttons at the other. The selected item's card sits next to the table. Only a list and its detail share a row like this; panels that have nothing to do with each other are stacked or tabbed.
- **A card** is one thing: the detail of what is selected, an error, one of several alike. Do not use a [`Card`](kinds/card.md) as a border round a table, the figures or another card.
- **The dock** is for what must not scroll away: the key legend or a status bar. Add it to the page with `safeAreaInset(edge: .bottom)`, which leaves the page the rows above it and keeps toasts and drawers off it. An open [`Confirm`](widgets/confirm.md) covers them. It tints the rows holding its question and its buttons with its tone, moves a question too long to sit beside the buttons onto rows above them, and holds the keyboard until someone answers.

A terminal can be narrow. A page that reads at 40 columns, the `mobile` width of [the viewports](tokens.md#viewports), reads everywhere, so a master and its detail card stack when the width cannot hold both, and the table drops its least important columns first.

## Which kind to use

| You have                                                              | Use                                                                                       | Avoid                                           |
| --------------------------------------------------------------------- | ----------------------------------------------------------------------------------------- | ----------------------------------------------- |
| Figures that sum up the page                                          | [`Stats`](kinds/stats.md) below the head row                                              | A card around them; a line of text and badges   |
| More than two panels                                                  | [`TabBar`](kinds/tab-bar.md), showing one view                                            | All of them on screen; a card for each          |
| Records with the same fields, one of them chosen                      | A selectable [`Table`](kinds/table.md) across the page                                    | Framing it in a card; lining columns up by hand |
| What is known about the chosen record, and what can be done to it     | A [`Card`](kinds/card.md) beside the table, with a [`KeyValueView`](kinds/kv.md) inside   | A button repeated down the rows                 |
| A thing that stands on its own: one of several, a question, a failure | A `Card` with a head, toned if all of it shares that state                                | A frame for a table, figures or other cards     |
| A few labelled facts                                                  | [`KeyValueView`](kinds/kv.md)                                                             | Spaces used to align two columns of text        |
| Choices listed one under another                                      | [`List`](kinds/list.md) of [`Item`](kinds/item.md)s                                       | A one-column table                              |
| More rows, log or transcript than the height holds                    | [`ScrollView`](kinds/scroll.md)                                                           | Chopping the stack at a height                  |
| Something to do                                                       | [`Button`](kinds/button.md)                                                               | Text dressed up to look pressable               |
| A choice of one value among several                                   | [`Picker`](widgets/picker.md); [`SearchPanel`](kinds/picker.md) when there are hundreds   | Buttons side by side                            |
| A setting with an on and an off                                       | [`Toggle`](widgets/toggle.md)                                                             | A button whose label flips                      |
| A state to name                                                       | A [`Badge`](kinds/badge.md) with a tone, or the word in that tone                         | A colour you chose                              |
| A key to advertise                                                    | On its [`Button`](kinds/button.md), or in the legend if no button has it                  | `[r] refresh` written as text                   |
| Prose, terminal output, source code                                   | [`MarkdownView`](kinds/md.md), [`ANSIText`](kinds/ansi.md), [`Code`](kinds/code.md)       | Wrapping lines yourself                         |
| A document to read, change and annotate                               | [`DocumentView`](kinds/doc.md)                                                            | A `MarkdownView` next to an `Editor`            |
| Something still running                                               | A [`Spinner`](kinds/spinner.md) that says what                                            | The word "Loading…"                             |
| Data that has not arrived                                             | A [`Skeleton`](kinds/skeleton.md) where it will go                                        | A spinner alone in a blank pane                 |
| No data at all                                                        | [`Empty`](kinds/empty.md), saying what is absent, why, and offering the button that helps | A blank box; just "No data"                     |
| A dialog or a sheet                                                   | [`Overlay`](kinds/overlay.md), buttons in its foot                                        | A card placed in the page                       |
| Word that something worked                                            | [`Toast`](kinds/toast.md)                                                                 | A line that never goes                          |
| Standing facts at the foot                                            | [`Status`](kinds/status.md) in the dock                                                   | Plain text as a footer                          |
| A line to type                                                        | [`Input`](kinds/input.md)                                                                 | -                                               |

[The kind table](kinds.md) lists them all.

## Keyboard

Whatever a click can do, a key can do too, and the screen says which. A view with something to press, open or scroll is one stop for Tab: the arrows move over its parts, and Enter or Space does what a click does. A view with nothing of the kind is no stop.

- The program owns the keys. A button never takes focus from it, so a click leaves the keys where they were. A confirm is the one exception: while it asks it takes every key but Ctrl-C, and gives focus back to the view that had it when it ends. Left, Right, Tab and Shift-Tab move its highlight between its two buttons, and Return presses the highlighted one.
- Print an action's key on its button, and gather the keys that belong to no button in the legend in the dock.
- One view has focus from launch, so the keys work before anything is pressed. Mark the view the screen is about, such as its main table, with `prefersDefaultFocus()`; otherwise focus starts on the first view that takes it. A live sample on a page whose keys are the program's is `inert()`.
- A run of views that each take focus, such as the messages of a conversation or a row of attachments, is a `focusGroup()`: one Tab stop, with the arrows moving in it ([focus and key routing](../spec/phase-4/slice-04-focus-and-key-routing.md#focus-model)).
- A failed save sends focus to the first field that keeps the form from being saved, and scrolls to it. Name the fields with `focused(_:equals:)` and set the value. Give each field a second name for this, such as `.problem(.email)` around `.field(.email)`, so that a second failed save scrolls back to a field that still has focus.
- To check a field when it is left, do it when the focus value changes from the field's name. With a second name for a failed save, `.problem(.email)` still means the email field, so a change between a field's two names leaves no field. A button takes no focus, so pressing Save leaves no field either.
- Stick to the keys people know. Tab and Shift-Tab walk the focus, and `[` and `]` change the view. Where the arrows move something, `h`, `j`, `k` and `l` do too, and Home and End or `g` and `G` jump to either end, except where text is typed or a letter picks a row. In a list, table or tree the arrows or `j` and `k` move the selection, `h` and `l` or ← and → close and open a tree's rows, and Return opens the row. Page Up and Page Down scroll the page wherever focus is, unless the focused view pages itself. `r` refreshes, and `/` moves to the filter in a view that has one; the program binds both.
- Each Escape closes one thing, in this order: an open confirm, a filter or search, a detail that was opened. The selection stays, since nobody opened it. When nothing is left open, `q` leaves a full-screen program, and Escape does nothing. A program that is one form, where `q` is a letter, may leave on Escape instead, and asks first when there are unsaved changes.
- A key that moves the selection also brings it into view in the table. Do not animate what a person sets off a hundred times a day.

## Buttons

| Variant   | For                                                                                                  | How many              |
| --------- | ---------------------------------------------------------------------------------------------------- | --------------------- |
| `primary` | What the screen is there to do, to the selected item: Check out, Approve, Commit                     | One                   |
| `default` | Ordinary actions: Refresh, Open, Retry                                                               | Any number            |
| `quiet`   | What should recede: lesser actions beside a heading or in a toolbar, Cancel, a toggle set among text | Any number            |
| `danger`  | Destroying something: the button that confirms it, or the one that opens that confirm                | One, where it applies |

- A label is a verb in sentence case: "Renew loan", "Open logs", never "OK".
- The key a button answers to is part of the button, so the screen shows it where the action is.
- A button that is running sends nothing more, and keeps its width when it has an icon or a key for the spinner to replace; a button that cannot act says why.
- Where a card shows the selected item, the card's head holds the primary button and the rows have no buttons. Where there is no card, the selected row's button is the primary one and no other row's is. Either way a screen has a single primary button, and it moves with the selection.
- A destructive action asks in a [`Confirm`](widgets/confirm.md) with the error tone and a `danger` button, the highlight starting on Cancel; a consequential one asks with the accent tone and a `primary` button, the highlight starting on it. Cancel is `quiet`.

## Held keys and double clicks

A press that chooses, opens, or does something does it once, whatever takes the place of what it acted on: the rest of a multiple click presses nothing more there, and neither do the repeats of a held key. A slower second click is a new one. In a list, a tree, a table, a search panel or a radio group, a click of a multiple click that slips one cell along the row is still part of it; on an attachment's button, a click on another cell is a new one.

A held key has one limit. A repeat that arrives as a plain press cannot be told from a second press until another follows it closely. The main Enter, Tab and Backspace arrive that way in most terminals, those with the kitty keyboard protocol included, and every key does in a terminal without the protocol. So a held Enter can act a second time once the keyboard's repeat delay has passed, and not again after that while it repeats at the usual rate. Do not design a screen that relies on a held Enter doing one thing only.

## Activating a row

A row of a [`Table`](kinds/table.md), a [`List`](kinds/list.md), a [`Tree`](kinds/tree.md) or a [`SearchPanel`](kinds/picker.md) is chosen, then activated. Choosing moves the selection, or the tree's cursor; activating opens the row, as Enter does. `rowActivates(on:)` on a view sets which press activates a row in every table, list, tree and search panel inside it, nested ones included. No other kind reads it: an [`Item`](kinds/item.md) outside a list, a nav, a menu, tabs and a breadcrumb ignore it.

| Value          | A press                                                       | Its release                                                           | The second press of a click | A third or later press |
| -------------- | ------------------------------------------------------------- | --------------------------------------------------------------------- | --------------------------- | ---------------------- |
| `.secondPress` | chooses the row; on the row already chosen it reports nothing | nothing                                                               | activates the row           | nothing                |
| `.firstPress`  | chooses the row                                               | activates the row when it lands on the row pressed; elsewhere nothing | nothing                     | nothing                |

- `.secondPress` is the default. Use `.firstPress` where a row's detail is a screen of its own, as on a phone-sized terminal, so one tap opens it; beside a detail that is already in sight, keep the double press. The program chooses the value per view; it is not inferred from the terminal's size, and a selection handler does not say whether a key or the pointer chose the row.
- Activating a row that is not chosen chooses it first: the program hears `select` (or `cursor`), then `activate`, in one update. Choosing reports only a row other than the one the program states.
- A drag off the row, or a release that never comes, activates nothing; the row stays chosen. A double press under `.firstPress` activates once.
- The keys and the wheel only choose or scroll under either value, and Enter activates.
- A press that continues a click whose view acted (a row's activation or a chosen menu item) and is no longer under it reaches no view. The second press of a double press that opened a row's screen therefore presses nothing on that screen. A stack trace that only shrank from under the pointer, because a run folded, or the chosen call's code wrapped to fewer rows, still takes its second press and opens the frame. When the view that took the earlier press did not act, the press reaches the view now under it as a single press.
- Set the value on the view whose rows it governs. Set on a screen around it, it reaches every list on the screen, such as a list of checks inside a card that opens its own detail on a double press.
- A table reads it only when it is `selectable` and not `multi`: on a `multi` table a press picks or unpicks the row, and only the double press and Enter activate. Button cells, bar buttons, Clear and sortable heads do their own action and never choose or activate.
- On a tree, a press on a chevron folds under either value and never activates. A group's label folds where a leaf's activates: on the double press under `.secondPress`, on the release under `.firstPress`.
- A disabled row, the scroll mark's column, a table's header, and the empty space below the rows never choose or activate. A search panel's disabled row is the exception: a press chooses it, so its reason can be read, and nothing activates it.

## Letting go on a button

A [`Button`](kinds/button.md), a member of a [`Buttons`](kinds/buttons.md) group, a [`Confirm`](widgets/confirm.md)'s two buttons, the buttons of an [`Attachment`](kinds/attachment.md), and a [`Table`](kinds/table.md)'s buttons, in its cells and its selection bar, `Clear` included, act when the pointer is let go on them, not when it is pressed.

- A press takes the pointer, moves focus as any press there does, and runs nothing. When focus lands on a view partly out of sight, the page scrolls to show it once the pointer is let go, so the button stays under it. The press is taken back by dragging off the button before letting go; dragging off and back still acts.
- The release acts only on the button that was pressed. Letting go on another button, as on the neighbour in a group, runs neither, and a press elsewhere let go on a button runs nothing.
- A button that is disabled, busy, hidden, `inert()` or gone when the pointer is let go runs nothing, and neither does one that was busy at the press. A menu or a confirm that opened over the page in between keeps the release from the button.
- A button is the same one while its place in the view tree is the same: when its label or action changed during the press, the release runs the action it has then, so a label that counts loses no click. Give a button that must not take over another's press an `id` or a branch of its own. A table's button is known by its row, its column or its place in the bar, and its act, so a cell whose act changed runs nothing.
- A button's key acts at once: there is nothing to drag off.
- A double click is two clicks. When the first replaced the button or the page, it did so on its release, so the second press reaches what is there now, as a single press, and a button there acts when it is let go. That lets `Play` turn to `Pause` and back under one finger; a program that opens a page from a button keeps a `danger` action off that cell, or asks in a confirm.
- Tab bar entries, menu titles and rows, breadcrumbs, pagers, sortable heads and a tree's chevrons act on the press; the rows of tables, lists, trees and pickers follow [Activating a row](#activating-a-row).

## Pressing a button from the row beside it

A finger on a phone often lands one row above or below a [`Button`](kinds/button.md), which is one row tall. `buttonPressArea(_:)` on a view sets which cells press every button inside it, the members of a [`Buttons`](kinds/buttons.md) group included. No other kind reads it: tab bar entries, menu titles, rows and a table's row buttons answer on their own cells.

| Value           | A press on the button | A press on the blank row directly above or below it |
| --------------- | --------------------- | --------------------------------------------------- |
| `.drawn`        | presses it            | nothing, as on any blank cell                       |
| `.adjacentRows` | presses it            | presses it, when nothing else takes the press       |

- `.drawn` is the default. Use `.adjacentRows` where the screen is read on a phone, by the same condition as `.firstPress` rows; the setting changes no drawing and no layout. The forgiving area is opt-in and adds no drawing: it is not on for every screen, and buttons do not grow to three rows on a narrow one.
- The row counts as blank only when every cell across the button's visible width is: no text, border edge, fill or rule. The inside of a border and the padding around the button are blank. So the gap between a key and its value, or the space beside other text in line with the button, presses nothing.
- A view that takes the press where it lands comes first, and so does an open menu or a confirm: a press outside one only closes it.
- Between two buttons, one directly below the press and one directly above, the lower one takes it. A disabled one there, or one whose row is not blank, takes nothing and leaves nothing to the other. An `inert()` one is passed over. A button on a card's border is no exception: on a card scrolled so that the row under its head is blank, a tap there presses it.
- The press and its release count as on the button: a press on the button or beside it, let go on the button or beside it, acts, and one let go anywhere else runs nothing. The release is judged as a press there would be, so letting go on a row that another button takes, or that is not blank, runs nothing. The press moves focus as one on the button does. A `danger` button takes such a press as any other does, so one that needs asking asks in a [`Confirm`](widgets/confirm.md). A confirm's own buttons have its question or its rule above them, so no press beside them reaches them.

## Tables

A [`Table`](kinds/table.md) works out its column widths, gives up the columns that matter least as it narrows, and draws just the rows that are visible.

- Give the spare width to one column, the one that names the row. A number, trend, badge or button column that grew would open a gap between a name and the values that belong to it.
- Align numbers on the right and write the unit with them (`14 days`). Values of lesser interest are `muted`.
- Rank the columns for a narrow screen: trends and side columns go first, numbers after them, and the naming column last of all.
- A duration is text (`4m 12s`), drawn again as it grows.
- Shorten a long path from its middle, and show it whole in the selected row's card.

## Colour only for meaning

A view stays neutral until it has something to say, and each colour has one meaning:

| Tone      | Means                                                                                         |
| --------- | --------------------------------------------------------------------------------------------- |
| `accent`  | What you are acting on (the selection, focus, the primary action, a link), and work under way |
| `info`    | A second kind of work under way beside the first; news that is neither good nor bad           |
| `success` | It went well: passed, healthy, finished, added                                                |
| `warning` | Look soon: slow, degraded, in conflict                                                        |
| `error`   | Broken or destructive: failed, down, deleted                                                  |
| `pending` | Held until somebody acts: in a queue, unapproved, not begun                                   |
| `muted`   | Out of play: idle, off, stale, skipped, cancelled                                             |
| `user`    | What the person wrote                                                                         |

- A kind takes a tone as a whole (a badge, a card, a dot, a meter); a single word takes the tone's colour.
- Tint the mark or the word that carries the state and leave its row alone. When every row is washed in a status colour nothing stands out, while a coloured dot ahead of a name is seen at once. The one tinted row is the confirm in the dock: it holds the keyboard, so it has to be noticed.
- A card's tone speaks for all of its contents. Use `error` for a run that failed, not for a healthy service with one slow figure; there, only the figure is toned.
- Do not write a colour value. Roles follow the terminal's palette and the person's theme, and a state is always a word or a glyph first, so the screen still says it with colour off.

## The four states

All four are part of the design.

| State   | Draw                                                                                                                                                                              | Not                                                           |
| ------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------- |
| Loading | The shape of what is coming: a [`Skeleton`](kinds/skeleton.md) where the data will be, or a spinner that says what is being fetched                                               | A spinner alone in a blank pane; "Loading…"                   |
| Empty   | A table's own empty text, or an [`Empty`](kinds/empty.md) where the view would be, saying what is not there, why, and what would change that                                      | A blank frame; a view that vanishes                           |
| Error   | An `error`-toned [`Card`](kinds/card.md) in the view's place. Its title says which step went wrong, its body gives the cause as the tool reported it, and its button tries again. | A message that is gone before it is read, in a log or a toast |
| Success | Nothing extra where the result can be seen, since the updated row is the news. A [`Toast`](kinds/toast.md) when it happened on another view.                                      | Anything that must be dismissed                               |

Keep one `id` on the view through all four, and draw the head row, figures and tabs in each, so nothing moves when the data lands.

## Words of the library

The library says a few things in words of its own: `space` on the cap of a key, `back` beside a key in the legend, `Resize panes` as the name of a divider. They are English, and a program in another language replaces them in one place, a `Wording` set on its root view:

```swift
extension Wording {
  static let german: Self = {
    var words = Self()
    words.keys.space = "Leertaste"
    words.legend.back = "zurück"
    words.splitView.resizePanes = "Bereiche anpassen"
    return words
  }()
}

ContentView().wording(.german)
```

- Replace every word your screens show, since a word left alone stays English beside your own. Tessera ships no translations.
- A kind's words are set the same way: `words.card.running` for the `Running` on a card. The words of a view that is not public yet are `package`, as the view is.
- A sentence with a count in it is a function of the count, so the plural and the order of the words are your language's: `words.lines.more = { $0 == 1 ? "1 weitere Zeile" : "\($0) weitere Zeilen" }`.
- Hold the wording in a `static let`, as here. One built in a `body` counts as a change each time the body runs, and every view that draws a word is drawn again.
- A calendar's names of months and days, and the patterns its dates are written by, are in `words.dates`, beside the day a week starts on: `words.dates.datePattern = "d. MMM y"`.
- A kind makes room for the words it is given. Longer ones still leave less for the rest of the row, so look at the screen at 40 columns again.
- Replace a word to fit your program too, not only its language: `back` may be `discard` in one part of the screen, where the innermost `wording(_:)` counts.

## Common mistakes

- **Frames within frames.** A header card wrapped round the figures, or a panel card with cards of its own, spends columns on borders and padding at every level.
- **The header in a box.** One card carrying the name, the facts, the figures and the buttons. Set them as rows on the page.
- **A wall of small cards.** Half a dozen three-line boxes, none of them the point. Keep a table with the selected item's card and move the rest behind tabs.
- **Everything on screen together.** Loans, holds, members and notices stacked down one page, a few rows each. Show one view and let tabs reach the others.
- **Rebuilding a kind.** A table, button or colour scheme of your own lacks the pointer handling, keys and states the kind already has.
- **Facts written as a sentence.** Quiet labels and values strung along a line belong in a `KeyValueView`.
- **Tinted rows.** The colour goes on the dot or the word.
- **A number or trend column that stretches.** Only the naming column should.

## Review checklist

Go through this before a view ships:

- [ ] Downwards there is a head row, then no more than four figures, then tabs if there are three panels or more.
- [ ] Every card is a single thing, with no table, figure strip or card inside it.
- [ ] One view is on screen, at full width; nothing but a list and its detail share a row.
- [ ] Every table, button and badge is the kind, not a copy of it.
- [ ] Colour marks state only, on a mark or a word, and the view picks none itself.
- [ ] One button at most is primary, aimed at what is selected.
- [ ] In each table the naming column alone takes spare width, and numbers sit right, with units.
- [ ] Anything destructive confirms first: `error` tone, a `danger` button, the highlight resting on Cancel, which is `quiet`.
- [ ] Loading, empty, error and success have each been drawn on purpose.
- [ ] Each action's key works and is visible; Tab and Shift-Tab walk the focus, `[` and `]` change views.
- [ ] Escape closes one thing per press, and `q` leaves once nothing is open; a program that is one form may also leave on Escape.
- [ ] It reads at 40 columns, on a dark theme and a light one, and with colour off.

## Related pages

- [Design tokens](tokens.md): what the role and glyph names here stand for.
- [Kinds](kinds.md): each kind, and how far it has got.
