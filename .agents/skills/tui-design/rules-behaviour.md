# Rules 7 to 13: behaviour and content

Rules 7 to 13 of the [`tui-design` skill](SKILL.md) in full: what a screen does when it is used, the states it can be in, how it fits its size, and what goes in it. [Rules 1 to 6](rules-layout.md) cover how a screen is laid out and where its weight and colour go.

## State

Every interaction must change something visibly at the place it acts on: a selection moves, a value changes, a label flips, a row re-lays out. Never answer a key press only with a sentence in a status line somewhere else. If a change cannot be seen, the interaction is not finished.

A control that is busy keeps its width and shows that it is working. One that cannot act now stays where it is, quiet, with the reason.

Motion draws the eye harder than anything else, so it marks only what is live: a spinner beside work in progress, a graph that scrolls with time. Nothing that happens all day long animates: moving the selection, switching a tab.

## Actions

A screen has one primary action: what it exists to do, done to the selection (retry the failed backup, send the message, stage the file). It is drawn once, in the accent, with its key, in the detail's title bar; a screen without a detail puts it on the selected row. It follows the selection, and every other action is quiet.

An action's label is the verb for what will happen (`Delete`, `Retry`), never `OK` or `Yes`; one that asks for more before it acts ends in `…`.

A destructive action never acts at once. It asks in place: one framed object in the error tone, above the key row, saying in a sentence what will be lost, with `esc` to cancel and `⏎` to confirm, labelled with the verb. Until it is answered, no other action on the screen is drawn as primary. An action that can be undone skips the question and offers the undo. A decision that needs more than a sentence takes an overlay, placed so that it does not cover what it asks about.

The border and `⏎ Delete` are in the error tone, the question is bold, and `esc Cancel` is as quiet as a key row:

```wireframe 60x3 id=question
┌ Delete all 30 runs of studio? ──── esc Cancel · ⏎ Delete ┐
│ Frees 212 GB. The runs cannot be restored.               │
└──────────────────────────────────────────────────────────┘
```

## Keys

Every action has a key, and the key is on screen in one of two places. Either inside the control it drives (the `-` and `+` beside a value, the underlined key letter of a label, as in a menu bar, the key before an action's verb), or in one quiet key row that lists only the keys that apply to what has focus and changes when focus moves. The key row uses two inks, the key bolder than its description, and recedes below the content. Its entries run in the order a hand reaches for them (move, open, the view's own actions, quit) and drop whole, least important first, when the row is narrow. A key that is drawn in its control needs no entry in the row.

Mark a key letter inside a label with an underline, not with bold or colour alone: the underline survives monochrome and does not compete with the subject's bold. Colour may add to it.

Keys mean what they mean in other terminal applications: the arrows or `j` and `k` move, `⏎` opens, `⇥` and `⇧⇥` step between panes or views, `/` moves to the filter where a view has one, `?` lists every key, `q` quits. `esc` closes the innermost open thing and only that: a question, then a filter or a search, then an opened detail. The selection is not one of those, so `esc` never clears it. A program that is one form, where `q` is a letter, may also close on `esc` once nothing is open, and asks first when there are unsaved changes.

Before: the sort order is narrated under the list, and every key is listed in the same ink as the files.

```wireframe 40x8 id=files-before
Name                Size   Modified
notes.md            4 KB   today
photos/             —      May 2
report.pdf          2 MB   Apr 30
────────────────────────────────────────
sorted by name, ascending
n name  s size  m modified  r reverse
↑↓ move  ⏎ open  d delete  q quit
```

After: each column's label carries its own sort key, the arrow shows the order on the column itself (press the same key again to reverse it), and the key row keeps only the keys that are not already on screen.

```wireframe 40x5 id=files-after
 Name ▲             Size   Modified
▌notes.md           4 KB   today
 photos/            —      May 2
 report.pdf         2 MB   Apr 30
↑↓ move · ⏎ open · d delete · q quit
```

```text
── chars ──
 Name ▲             Size   Modified
▌notes.md           4 KB   today
 photos/            —      May 2
 report.pdf         2 MB   Apr 30
↑↓ move · ⏎ open · d delete · q quit
── style ──
.UDDD.A.............UDDD...UDDDDDDD
ARRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR


KKDDDDDSSSKDDDDDSSSKDDDDDDDSSSKDDDDD
── legend ──
.  default
U  fg=secondary underline -- each column's sort key, inside its own label
D  fg=secondary -- column labels
A  fg=accent -- the sort direction and the selection bar
R  reverse -- the selected file
K  fg=secondary bold -- keys not already on screen
S  fg=border -- separators
```

## The four states

A view that loads, can be empty, or can fail has four states, and each is a screen someone designed:

- **Loading** keeps the view's place and names the work there (`Reading 5 machines…`), with a spinner or with the outline of what is coming, such as the table's header over empty rows. Not `Loading…`, and not a spinner alone in an empty pane.
- **Empty** says, where the content would be, what is absent, why, and the key that puts something there. In a field, the placeholder is also the affordance. Not a bare frame, `[]`, a view that is missing, or `No data`.
- **Failed** replaces the view with one object in the error tone: what failed as its name, the failing tool's own message word for word, and the key that tries again. Not a line in a status bar, and not a message that goes away while the failure stays.
- **Done** is the change itself, where it happened: the row's state word turns, the count goes up. A passing message is for an effect that is off screen. Not a dialog to dismiss or a banner that stays.

The head, the tabs, and each pane's place stay drawn in every one of them, so the arrival of data moves nothing.

Something that legitimately takes no space (a pane squeezed to nothing, a category with no data, a column hidden by a narrow window) still exists. Keep it named where the user can find it, in a list or legend beside the subject with its value (`Outline 0`), or leave a one-cell mark where it would be. Never let it vanish without trace, and never fake it by drawing space it does not have.

## Viewport

Design at the smallest size first, then decide what the larger sizes gain. When space runs out, drop whole things by priority (a key-row entry, a column, a side pane) rather than truncating mid-word or clipping. The page drawn under [Screen structure](rules-layout.md#screen-structure) has, at 40 columns, given up its headline numbers, the head's facts, the `Last run` column, and the detail beside the list, which `⏎` now opens as the whole view; the primary action has moved onto the selected row.

```wireframe 40x9 id=page-narrow
Backups                           online
▌Machines 5▐ Runs 212  Schedule
 Machine       State       Size
▌studio        failed    212 GB  r Retry
 ana-laptop    ok         88 GB
 ben-laptop    ok        131 GB
 render-01     queued    640 GB
 archive       paused    1.1 TB
↑↓ machine · ⏎ open · ⇥ view · q quit
```

The exception is a screen whose subject is the cut itself (a truncation setting, a pane squeezed below its content): there, show the cut honestly where it happens, with its ellipsis or clipped edge.

At larger sizes, use the space for the subject: more rows of it, more of its content, a second pane that helps the task. Do not fill space with padding or filler, leave the subject hugging one edge with the rest empty, or stretch a label and its value to opposite edges.

## Content

Content that means something explains the screen by itself: an inbox shows that the highlighted row is the open message, a file list shows that a pane scrolls, an editor's code shows that a pane is the wide one. `Item 0` to `Item 19`, `A B C`, `foo`, and rows of filler dots make the user work out what the structure is for, and they hide the problems real content would show (long names, empty values, wide characters).

Words are plain: sentence case (`Last run`, not `LAST RUN`), no colon after a column heading, and the user's names for things.

## Components

When the toolkit has a component for the job (a table, tabs, a key row, a progress bar), use it before placing cells by hand. It is already sized, themed, focusable, and degraded for narrow widths, few colours, and ASCII, and it looks the same on every screen, so a selectable row in one list is recognised in the next. Hand-placed cells are for the subject itself, when no component draws it (the disk's track, a pane's measured width), and they take their inks from the same roles.
