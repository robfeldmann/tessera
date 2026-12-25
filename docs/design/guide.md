---
kind: reference
---

# Designing views

Each [kind](kinds.md) knows how to draw itself. This page is about the screen around it: which kinds go on, where they sit, and what to leave off, so that a person at a keyboard, in a window 40 columns wide and without colour, still sees where they are and what a key will do. The rules concern structure and properties, so a view that keeps them has no styling to write.

The ideas began with [Designing Views](https://docs.stencil.so/tern/guides/design.html), Stencil's guide for their Tern terminal. The wording and the example are Tessera's, and so are the rules for cells, presses, and focus.

One example runs through the page: a street's seed library, where growers borrow packets in spring and bring seed back in autumn. Roles are named as in [the design tokens](tokens.md). A kind's own page shows how it draws; the wireframes here show how kinds share a screen.

## In short

1. **Lay the screen out flat.** Its name and condition come first, then a few figures, then one view at a time. A border goes round a single thing, and never round a table, a strip of figures, or another card. ([Page structure](#page-structure))
2. **Put every key on the screen.** Keys belong to the program, and each is drawn beside what it does. ([Keyboard](#keyboard))
3. **Promote a single button.** It works on whatever is selected, from the selection's card or, on a screen without one, from the selected row. ([Buttons](#buttons))
4. **Spend colour on state.** Use tones and roles; a view defines no colour. ([Colour only for meaning](#colour-only-for-meaning))
5. **Draw a view four times:** waiting for its data, without any, broken, and just changed. ([The four states](#the-four-states))
6. **Use the kind that exists.** Its drawing, sizes, theming, and description for the emitter are written once and shared by every program. ([Choosing a kind](#choosing-a-kind))

## Page structure

Rows are scarce: the classic terminal has 24 of them, and a phone with its keyboard up has fewer. The parts that never leave are therefore short, and the view gets what remains.

```wireframe 80x16 id=seed-library-80
Seed library  Elm Street · counted on Sunday       ▐Frost tonight▌  ▐Recount  r▌

Varieties       │  On loan         │  Sprouted        │  Due back
214             │  37 packets      │  86 %            │  5 packets
12 new          │  to 9 growers    │  last test       │  by Friday

 Varieties 214  Loans 37  Growers 52  Swaps
━━━━━━━━━━━━━━━─────────────────────────────────────────────────────────────────
  Variety                Packets  Sprouted  ╭─ Painted Lady bean ── ▐Lend  l▌ ─╮
──────────────────────────────────────────  │ Donor    Ines Calloway           │
  ● Boothby's cucumber         3      64 %  │ Harvest  September               │
  Cherokee tomato             28      88 %  │ Sow      May, 5 cm deep          │
▌ Painted Lady bean           12      91 %  ╰──────────────────────────────────╯
  Red Russian kale            40      95 %

↑↓ move · / filter · [/] view · q quit
```

From the top:

- **Head row.** A [`Row`](kinds/row.md) with no card round it. The page's name leads, followed by quiet facts such as the place and the last count. The far end has [`Badge`](kinds/badge.md)s for the page's condition and the buttons that concern all of it, here `Recount`.
- **Stats.** One [`Stats`](kinds/stats.md) strip directly below, with the figures a grower checks on arrival: four or fewer. The strip is drawn without a box and is never put in one. Leave it out when there is no figure worth the rows.
- **Tabs.** Two panels can go one above the other. From three on, give each its own view in a [`Tabs`](kinds/tabs.md) strip, named, with a quiet count if that helps someone choose. The open view has the whole width.
- **View.** A [`Table`](kinds/table.md) without a frame, using the width there is. A row above it may explain the table at the start and filter it at the end, with buttons, or with segmented `Tabs` whose key the legend shows. The one thing allowed beside the table is the card of its selected row; panels that have nothing to do with each other never sit side by side.
- **Card.** A [`Card`](kinds/card.md) stands for one thing: the chosen bean, a grower among other growers, a failure. Tables, stats strips, and other cards stay out of it.
- **Dock.** The rows at the bottom that never scroll: a key legend or a status bar. A [`Confirm`](widgets/confirm.md) replaces them while it asks. It fills its rows with its tone, moves a question too long for the buttons' row onto a row above, and holds the keyboard until someone answers.

Check the page at 40 columns, the `mobile` width of [the viewports](tokens.md#viewports); a page that works there works at any width. The selection's card moves under the table, and the table gives up its least important columns first:

```wireframe 40x27 id=seed-library-40
Seed library  Elm Street
▐Frost tonight▌  ▐Recount  r▌

Varieties       │  On loan
214             │  37 packets
12 new          │  to 9 growers

Sprouted        │  Due back
86 %            │  5 packets
last test       │  by Friday

 Varieties 214  Loans 37  Growers 52  ›
━━━━━━━━━━━━━━━─────────────────────────
  Variety                        Packets
────────────────────────────────────────
  ● Boothby's cucumber                 3
  Cherokee tomato                     28
▌ Painted Lady bean                   12
  Red Russian kale                    40

╭─ Painted Lady bean ────── ▐Lend  l▌ ─╮
│ Donor    Ines Calloway               │
│ Harvest  September                   │
│ Sow      May, 5 cm deep              │
╰──────────────────────────────────────╯

↑↓ move · / filter · [/] view · q quit
```

## Choosing a kind

[The kind table](kinds.md) lists them all. These are the choices that come up on most screens.

To show things:

| Kind                                                                  | Give it                                                                                                                                  | Instead of                                                    |
| --------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------- |
| [`Stats`](kinds/stats.md)                                             | The page's main figures, such as packets on loan, below the head row                                                                     | Boxing the figures, or stringing them along a row with badges |
| [`Table`](kinds/table.md)                                             | Records with the same fields, one of them selected: the varieties                                                                        | Framing the table, or lining up text with spaces              |
| [`Card`](kinds/card.md)                                               | A single thing under its own head: the selected variety, a grower, a failure, a question. It is toned only if all of it is in that state | Framing a table, a stats strip, or more cards                 |
| [`KV`](kinds/kv.md)                                                   | One thing's named facts, such as a bean's donor and harvest; in the selection's card, its actions go with them                           | Padding labels until the values line up                       |
| [`Scroll`](kinds/scroll.md)                                           | Content taller than its place: a season's lending log                                                                                    | Clipping a stack after some number of rows                    |
| [`Md`](kinds/md.md), [`Ansi`](kinds/ansi.md), [`Code`](kinds/code.md) | Growing notes, a command's output, source                                                                                                | Breaking the lines yourself                                   |
| [`Doc`](kinds/doc.md)                                                 | Writing that people read, change, and annotate, such as the lending rules                                                                | Pairing an `Md` with an `Editor`                              |

To move about and choose:

| Kind                                                | Give it                                             | Instead of                                 |
| --------------------------------------------------- | --------------------------------------------------- | ------------------------------------------ |
| [`Tabs`](kinds/tabs.md)                             | Three or more panels, shown in turn                 | Showing them all together, or tiling cards |
| [`List`](kinds/list.md) of [`Item`](kinds/item.md)s | One run of choices, such as the growers' names      | A table that has a single column           |
| [`Picker`](kinds/picker.md)                         | One value from many: the grower a packet goes to    | A button for each value                    |
| [`Switch`](kinds/switch.md)                         | Something on or off: reminding borrowers in October | A button whose label flips                 |
| [`Input`](kinds/input.md)                           | A line someone types                                | Drawing a box and a cursor                 |

To act:

| Kind                          | Give it                                                                                    | Instead of                                                                                                    |
| ----------------------------- | ------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------- |
| [`Button`](kinds/button.md)   | Anything a person can do, with its key. A key that belongs to no button goes in the legend | Text dressed up as a button, a key typed into a label, or a button in every row when the selection has a card |
| [`Overlay`](kinds/overlay.md) | A form or a dialog that sets the page aside, its buttons in its foot                       | A card among the page's other parts                                                                           |

To say what is going on:

| Kind                            | Give it                                                                                  | Instead of                                   |
| ------------------------------- | ---------------------------------------------------------------------------------------- | -------------------------------------------- |
| [`Badge`](kinds/badge.md)       | A state in a word, with its tone. Inside other text, the word alone in the tone's colour | A colour you made up                         |
| [`Spinner`](kinds/spinner.md)   | Work under way, by name: "Weighing packets"                                              | "Loading…"                                   |
| [`Skeleton`](kinds/skeleton.md) | The view's rows and columns in outline until its records arrive                          | Blank rows with a spinner turning in them    |
| [`Empty`](kinds/empty.md)       | A view without records, with a line that explains it and a button that would fill it     | A blank frame, or "No data" and nothing else |
| [`Toast`](kinds/toast.md)       | News of a success, gone again in a few seconds                                           | Leaving the news on the page                 |
| [`Status`](kinds/status.md)     | Facts that stay in the dock, such as the ledger's file                                   | A row of text used as a footer               |

## Colour only for meaning

A screen in the terminal's plain foreground is the starting point. Each tone added to it makes one claim:

| Tone      | Claims                                                                                                      | In the seed library                                      |
| --------- | ----------------------------------------------------------------------------------------------------------- | -------------------------------------------------------- |
| `accent`  | You are here, or can go from here: focus, the selection, a link, the main action. Also work that is running | The bean under the cursor; a recount as it runs          |
| `error`   | Something is broken or removed, or pressing this removes it                                                 | A test tray where nothing came up; composting a packet   |
| `info`    | Other work is running alongside the `accent` kind, or here is news that is neither good nor bad             | A tray sprouting during the recount                      |
| `muted`   | Safe to ignore: it is resting, switched off, or out of date, or someone cancelled or skipped it             | A variety out of season                                  |
| `pending` | Held up by a person, who has to accept it, start it, or reach it in the queue                               | A swap the other grower has yet to accept                |
| `success` | Nothing is wrong: it works, it passed, it is finished, or it was just added                                 | A returned packet, weighed and filed                     |
| `user`    | The person at the keyboard wrote this, or it is theirs                                                      | Your own growing notes                                   |
| `warning` | Look at this before it gets worse: it runs slowly or only in part, or two sources disagree                  | Three packets left; a count that differs from the ledger |

- Badges, cards, dots, and meters have a property for the tone. Text outside them is drawn in the tone's role.
- Tone the smallest mark that says it. One dot finds the cucumber that is running out among 214 varieties; tinting whole rows by state hides it. A confirm in the dock is the single exception: it has taken the keyboard, so its rows are filled and cannot be overlooked.
- A toned card claims that everything inside is so. The card of a failed test is `error`; the card of a bean with a low count stays neutral, and only the count is toned.
- Name roles, never literal colours, because the terminal's palette and the person's theme decide what a role looks like. Write the word or draw the glyph before adding the tone, so that the state survives `NO_COLOR`.

## Buttons

| Variant   | At one time                    | Use it for                                                                          |
| --------- | ------------------------------ | ----------------------------------------------------------------------------------- |
| `default` | Any number                     | Ordinary work: Recount, Show notes, Try again                                       |
| `primary` | One                            | What people come to this screen to do to the selection: Lend                        |
| `quiet`   | Any number                     | What should recede: Cancel, an extra in the head row or a bar, a toggle within text |
| `danger`  | One, where the question arises | Losing something: Compost, in its confirm or on the button that opens the confirm   |

- A button reads as the thing it does, `Lend` or `Compost packet`: start with the verb and capitalize nothing after it. "OK" says nothing about what follows.
- Give the key to the button itself, which then draws it.
- Pressed twice, `Recount` counts once: until its work is done a button ignores presses, and its width holds so that nothing beside it shifts. One that cannot be used gives the reason.
- `Lend` sits in the head of the bean's card, so the table's rows need no buttons. On a screen with no such card, rows may have them: `primary` in the selected row, `default` in the others. The screen never has a second one, and moving the selection moves what it acts on.
- Before something is destroyed, a [`Confirm`](widgets/confirm.md) asks in the `error` tone, with a `danger` button and the highlight resting on Cancel. For a step that matters but destroys nothing, it asks in `accent`, with a `primary` button that has the highlight. Cancel is `quiet` in both.

## Tables

Widths, scrolling, and hiding columns are a [`Table`](kinds/table.md)'s own work, and a ledger of thousands of varieties costs no more to draw than the rows in view. What each column is worth is yours to say:

- Let one column stretch, and make it the one people read first: the variety. If a figure, a trend, a badge, or a button stretched, it would drift away from the name it belongs to.
- Align figures at the end of their column and write the unit in the cell, `86 %`. A figure of second rank is `muted`.
- Rank the columns for a narrow window. Trends and minor facts go first, figures after them, and the stretching column last of all.
- How long a packet has been out is text, `6d 4h`, which the program redraws while the time runs.
- Shorten a long path from its middle, `photos/…/bean.jpg`, and let one gesture show all of it.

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

A view is finished once all four have been drawn on purpose.

| State   | The seed library shows                                                                                                                                             | Avoid                                                                             |
| ------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------ | --------------------------------------------------------------------------------- |
| Loading | A [`Skeleton`](kinds/skeleton.md) with the table's rows and columns, or a spinner that says "Reading the ledger"                                                   | Anything that does not say what is being waited for, such as "Loading…"           |
| Empty   | The table's own line for no rows, or an [`Empty`](kinds/empty.md) filling the view: "No loans yet", "Packets go out from March", and `Lend`                        | Leaving the view out, or a border round nothing                                   |
| Error   | An error-toned `Card` where the table was. Its head says "Could not read the ledger", its body quotes `ledger.csv: line 48 has no count`, and a button tries again | Word of it that leaves before the fault does, as a toast or a scrolled line would |
| Success | The thing that changed, changed in place: the packet's dot turns and the loans go from 37 to 38. If the row is scrolled away, a toast reports it                   | A message to dismiss, or one that is still there an hour later                    |

To Tessera the four are one view with one identity, so only its inside is replaced and nothing around it moves. Everything above it, from the head row to the tabs, is drawn as usual.

## Keyboard

Many people will never touch the pointer, and over some connections there is none. A screen is therefore finished only when each of its actions has a key and the key can be read there.

- Keys go to the program. Pressing a button leaves focus where it was, so the next key does what it did before. Only a confirm interrupts: while it asks it takes every key but Ctrl-C, and the view that has focus keeps it and draws as unfocused. Left, Right, Tab and Shift-Tab move its highlight between its two buttons, and Return presses the highlighted one.
- A button draws its own key. The legend in the dock has the page's remaining keys.
- One view has focus from launch, so the keys work before anything is pressed. Mark the view the screen is about, such as its main table, with `prefersDefaultFocus()`; otherwise focus starts on the first view that takes it. A live sample on a page whose keys are the program's is `inert()`.
- A failed save sends focus to the first field that keeps the form from being saved, and scrolls to it. Name the fields with `focused(_:equals:)` and set the value. Give each field a second name for this, such as `.problem(.email)` around `.field(.email)`, so that a second failed save scrolls back to a field that still has focus.
- To check a field when it is left, do it when the focus value changes from the field's name. With a second name for a failed save, `.problem(.email)` still means the email field, so a change between a field's two names leaves no field. A button takes no focus, so pressing Save leaves no field either.
- When the selection moves by key, the table scrolls far enough to show it. Nothing people repeat all day is animated, moving the selection included.

People arrive knowing these keys, so keep their meaning:

| Key                    | Does                                              |
| ---------------------- | ------------------------------------------------- |
| Tab, Shift-Tab         | Moves focus                                       |
| `[`, `]`               | Changes the view                                  |
| The arrows, `j`, `k`   | Moves the selection in a list, a table, or a tree |
| Home, End, or `g`, `G` | Selects the first or the last row                 |
| Return                 | Opens the selected row                            |
| `/`                    | Filters                                           |
| `r`                    | Refreshes; in the seed library, recounts          |
| Escape                 | Closes the innermost thing that is open           |
| `q`                    | Quits a full-screen app when nothing is open      |

Escape puts away what was opened, one thing for each press. With a bean's detail open, a filter typed, and a confirm asking, the first press closes the confirm, the second drops the filter, and the third closes the detail. A fourth quits a full-screen app, as `q` does. The bean stays selected throughout, since choosing it opened nothing.

## Signs of trouble

The first two rows cost a person keys, presses, or the state itself; the others cost room or make the screen harder to read.

| On the screen                                          | Change                                                                                                  |
| ------------------------------------------------------ | ------------------------------------------------------------------------------------------------------- |
| Columns, buttons, or colours the view draws for itself | Use the kind, which also answers presses and keys and has its states drawn                              |
| Rows striped in the colours of their states            | Tone the dot or the word                                                                                |
| Varieties, loans, growers, and swaps all at once       | Show one, and put the rest behind tabs                                                                  |
| A border right inside another                          | Remove the outer one. Every level takes columns from both sides, and there may be only 40               |
| A wide gap beside a figure                             | Give the spare width to the name's column                                                               |
| Labels and values run together on one line             | Make them a [`KV`](kinds/kv.md)                                                                         |
| A frame round the page's name and figures              | Put both straight on the page                                                                           |
| Small cards tiled across the page                      | Turn them into the rows of a table, with a card for the selected one, and move unrelated panels to tabs |

## Before it ships

Try the screen rather than reading its code:

- [ ] Narrow it to 40 columns. Everything can still be read.
- [ ] Switch between a dark and a light theme, then set `NO_COLOR`. Every state still has its word or its glyph.
- [ ] Read down it: a head row, four figures or fewer, tabs if there are three panels or more, and one view using the full width. Nothing sits side by side but a table and its selection's card.
- [ ] Follow each border. It surrounds one thing, and that thing is no table, stats strip, or card.
- [ ] Look for anything drawn by hand that a kind draws, and for a colour that is not a role. There is none.
- [ ] Find each colour. It sits on a mark or a word and says what state that thing is in.
- [ ] Count the `primary` buttons. There is one at most, and it acts on the selection.
- [ ] Widen each table. Only its main text stretches, and figures stay at the end of their columns with their units.
- [ ] Put the pointer away. Everything it did has a key that works and is drawn; Tab and Shift-Tab move focus, and `[` and `]` change the view.
- [ ] Press Escape until the app quits. Each press closes one thing, and `q` quits once nothing is open.
- [ ] Destroy something. The confirm has the `error` tone, a `danger` button, and a `quiet` Cancel with the highlight.
- [ ] Make the view wait, run dry, fail, and succeed. Each looks intended.

## Related pages

- [Design tokens](tokens.md): the roles, glyphs, and viewports named above.
- [Kinds](kinds.md): each kind, with its status and milestone.
