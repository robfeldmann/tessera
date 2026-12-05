---
name: tui-design
description: Design terminal applications that are useful, look good, and work well, so that what a screen shows, what state it is in, and what the keys do are obvious without explanatory text. Use before building or changing a screen of a TUI (an app, an example, or a Tessera demo) to sketch it, after building to review it from `tessera shot` output, styled grids, or screenshots, or when a screen feels ugly, unclear, or awkward to use.
version: 0.3.0
---

# TUI design

A terminal application is intuitive when someone who has never seen it can say, in a few seconds and without reading a sentence of explanation, what they are looking at, what state it is in, and what they can do next, and when doing it then feels direct. Good TUIs get there by drawing, not by describing: the screen reads from the top, the thing the user is working on is the most prominent thing on it, its invisible parts are made visible, state changes where the eye already is, and the keys sit beside what they act on. A title line, a "what to watch" sentence, or a bolted-on key list never repairs a screen that fails at this; it adds one more thing to read.

The look that results is quiet. Most of the screen is the terminal's default ink, one thing is bold, lines appear only where two things meet, colour appears only where it reports a state, every key that works is on screen, and every state the screen can be in has been drawn.

This skill has two modes. **Sketch** runs before a screen is built and produces a wireframe the owner can take in at a glance. **Review** runs after and judges the built screen against the sketch and the checklist. The rules, the [What to draw](#what-to-draw) table, and the checklist apply to any TUI; [Tessera specifics](#tessera-specifics) maps them onto Tessera's catalog, roles, and commands, and says how Tessera's demos use the skill. [Sources](#sources) holds the evidence.

Wireframes here use Tessera's catalog dialect: a `wireframe WxH` fence holds exactly the screen's cells, and a styled grid below it gives each cell a role (`primary`, `secondary`, `border`, `accent`, `focus`, …) or an attribute (`bold`, `dim`, `underline`, `reverse`).

## The rules

1. **Read from the top.** A screen says what it is and how it is doing, then where you can go, then shows the one thing being worked on; questions and keys stay at the bottom. ([Screen structure](#screen-structure))
2. **One subject, and it is the loudest thing.** Emphasis is weight, and chrome gets the least. ([The subject](#the-subject))
3. **Draw what is invisible.** Space, bounds, and shares are drawn and labelled with their measured value. ([Draw what is invisible](#draw-what-is-invisible))
4. **Frames are for objects.** A frame holds one thing and names it; the screen already frames the rest. ([Frames](#frames))
5. **Colour reports state, and nothing else.** A word or a mark says it first, so it survives monochrome. ([Colour](#colour))
6. **Columns line up.** Like things share one shape, one column takes the spare width, and numbers align right. ([Columns](#columns))
7. **State changes where the eye already is,** never in a sentence somewhere else. ([State](#state))
8. **One primary action, on the selection.** A destructive one asks first, in place. ([Actions](#actions))
9. **Every key shows, beside what it acts on,** and means what it means elsewhere. ([Keys](#keys))
10. **Every view has four states:** loading, empty, failed, and done, each drawn in the view's own place. ([The four states](#the-four-states))
11. **Fit the viewport by dropping whole things,** least important first. ([Viewport](#viewport))
12. **Real content, plain words.** ([Content](#content))
13. **A component before cells of your own.** ([Components](#components))

### Screen structure

A screen with more than one thing to show is a page read from the top: what this is and how it is doing, where you can go, then the one thing you are working on. What must stay in reach, an open question and the keys, sits at the bottom.

```wireframe 80x11 id=page
Backups  vault-2 · 5 machines · checked 2 min ago                         online
Protected 4 of 5    Stored 2.2 TB    Last night 38 GB    Failed 1

▌Machines 5▐ Runs 212  Schedule
 Machine       State     Last run     Size │ studio  failed 2 h ago      r Retry
▌studio        failed    2 h ago    212 GB │ vault-2: No space left on device
 ana-laptop    ok        14 min ago  88 GB │ Destination  vault-2/studio
 ben-laptop    ok        1 h ago    131 GB │ Schedule     nightly at 02:00
 render-01     queued    yesterday  640 GB │ Keeps        30 daily, 12 monthly
 archive       paused    Mar 3      1.1 TB │ l Log · p Pause
↑↓ machine · ⏎ runs · ⇥ view · / filter · q quit
```

```text
── chars ──
Backups  vault-2 · 5 machines · checked 2 min ago                         online
Protected 4 of 5    Stored 2.2 TB    Last night 38 GB    Failed 1

▌Machines 5▐ Runs 212  Schedule
 Machine       State     Last run     Size │ studio  failed 2 h ago      r Retry
▌studio        failed    2 h ago    212 GB │ vault-2: No space left on device
 ana-laptop    ok        14 min ago  88 GB │ Destination  vault-2/studio
 ben-laptop    ok        1 h ago    131 GB │ Schedule     nightly at 02:00
 render-01     queued    yesterday  640 GB │ Keeps        30 daily, 12 monthly
 archive       paused    Mar 3      1.1 TB │ l Log · p Pause
↑↓ machine · ⏎ runs · ⇥ view · / filter · q quit
── style ──
VVVVVVV..DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD.........................GGGGGG
DDDDDDDDDDVVVVVV....DDDDDDDVVVVVV....DDDDDDDDDDDVVVVV....DDDDDDDE

CHHHHHHHHHHC.DDDDDDDD..DDDDDDDD
.DDDDDDD.......DDDDD.....DDDDDDDD.....DDDD.B.VVVVVV..EEEEEEDDDDDDDD......PPPPPPP
ARRRRRRRRRRRRRRXXXXXXRRRRRRRRRRRRRRRRRRRRR.B
...............GG..........................B.DDDDDDDDDDD
...............GG..........................B.DDDDDDDD
...............DDDDDD......................B.DDDDD
...............DDDDDD......................B.KDDDDSSSKDDDDDD
KKDDDDDDDDSSSKDDDDDSSSKDDDDDSSSKDDDDDDDSSSKDDDDD
── legend ──
.  default
V  fg=primary bold -- the screen's name, the headline values, and the detail's name
D  fg=secondary -- facts about a thing, labels, waiting states, key descriptions
E  fg=error bold -- the one bad number, and the selected machine's state
G  fg=success -- healthy states
C  fg=accent -- the active tab's caps
H  fg=contrast bg=accent bold -- the active tab
P  fg=accent bold -- the primary action, with its key
A  fg=accent -- the selection bar
R  bg=selection.fill -- the selected row
X  fg=error bg=selection.fill -- its state keeps its tone
B  fg=border -- the one line between the list and its detail
K  fg=secondary bold -- keys
S  fg=border -- separators
```

- **Head.** One row, with no rule under it: the name, then quiet facts that say what is being watched and how fresh it is, and the overall status at the right end. A head earns its row by reporting. A screen with one job and nothing to report (a timer, a prompt) has none.
- **Headline numbers.** The few numbers the screen is about, at most four, in one strip under the head, each a quiet label and a bold value. Every other number belongs to the view, and a screen with nothing to sum up has no strip.
- **Tabs,** when there are more than two views: each named, with a count where it helps (`Runs 212`). One view shows at a time and has the full width.
- **The view** is its data, straight on the screen. Panes sit side by side only when one drives the other (a list and the detail of its selection, a file tree and its editor), with one line between them, and the detail keeps its place when nothing is selected. Panels that have nothing to do with each other take turns behind the tabs.
- **Foot.** A question while one is open, and under it the key row.

Prefer few large things to many small ones: a table and the selected row's detail, not six boxes of three lines each. Spacing is whole cells, so pick few sizes and repeat them: the rows of one list touch, one blank row parts two groups, and prose wraps at 66 columns at most, however wide the terminal is.

### The subject

Decide what the user is working on, then give that one thing the most weight: the boldest ink, the centre of the space, the largest area. Chrome (the head, rules, the key row, status) gets the least. When everything has the same weight, the eye has nowhere to land and starts reading left to right, top to bottom, like prose.

Emphasis is weight, in three steps: bold for the subject, or for the one word that matters; the default ink for content; a receding ink for facts about it (counts, units, `checked 2 min ago`) and for chrome. Colour is not a fourth step.

Before: a focus timer whose title, two rules, and key list outweigh the time left, which sits alone at the far right edge.

```wireframe 40x5 id=timer-before
Focus timer
────────────────────────────────────────
Remaining                          24:13
────────────────────────────────────────
space pause   r reset   q quit
```

After: the time is centred and bold, what it belongs to sits quietly under it, and the keys recede into one row.

```wireframe 40x5 id=timer-after

                 24:13
          focus · round 2 of 4

space pause · r reset · q quit
```

```text
── chars ──

                 24:13
          focus · round 2 of 4

space pause · r reset · q quit
── style ──

.................VVVVV
..........DDDDDDDDDDDDDDDDDDDD

KKKKKDDDDDDSSSKDDDDDDSSSKDDDDD
── legend ──
.  default
V  fg=primary bold -- the time left, the one thing that changes
D  fg=secondary -- what the time belongs to, and the key descriptions
K  fg=secondary bold -- keys
S  fg=border -- separators
```

### Draw what is invisible

Much of what a screen is about has no glyph of its own: free space, a container's bounds, padding, a size, a share of a whole, focus, selection. Draw it, quietly, and label it with its measured value, not with a sentence about it. A quantity is understood the moment its extent is visible and its size is a number.

Before: a backup disk described in sentences. The free space, the thing the user wants to know about, is one more number to read.

```wireframe 40x4 id=disk-before
Backup disk
Used: 312 GB of 500 GB (62%)
Photos 180 GB, Mail 72 GB, Misc 60 GB
Free: 188 GB
```

After: the disk is a track, each kind of data a run on it with its size under it, and the free space is the empty part of the track.

```wireframe 40x4 id=disk-after
Backup disk · 312 of 500 GB
██████████████▓▓▓▓▓▓▒▒▒▒▒░░░░░░░░░░░░░░░
Photos        Mail  Misc free
180           72    60   188
```

```text
── chars ──
Backup disk · 312 of 500 GB
██████████████▓▓▓▓▓▓▒▒▒▒▒░░░░░░░░░░░░░░░
Photos        Mail  Misc free
180           72    60   188
── style ──
TTTTTTTTTTTSSSDDDDDDDDDDDDD
PPPPPPPPPPPPPPPPPPPPPPPPPFFFFFFFFFFFFFFF
DDDDDD........DDDD..DDDD.DDDD
NNN...........NN....NN...NNN
── legend ──
.  default
T  fg=primary -- what the screen is about
P  fg=primary -- the used space, one glyph per kind
F  fg=border -- the free space, drawn as a track
N  fg=primary bold -- each run's measured size, in GB
D  fg=secondary -- names and the total
S  fg=border -- separator
```

### Frames

A frame costs two rows and two columns, so it must hold something: one object set apart from the page. The detail of the selection, a question, a failure, one item among its siblings. The screen already frames everything else, so a table that fills the view, the head, and the headline numbers take no frame, nothing is framed inside a frame, and two panes that share an edge share one line.

An object's first line is its title bar, in the frame's top border when it has one: the name, quiet facts after it, and at the right end its status and its action with the key. A thing without a frame is named by its tab or its header row. Either way the name costs no row of its own, and it says what the thing means to the user, never what it is called in code (`pane2`, `fill(1)`, `pad+frame`).

Lines are structure, not decoration. A rule between every block flattens the hierarchy it was meant to create, so prefer whitespace and alignment, and keep a line for where two things meet.

### Colour

Most of a screen is the default ink. Colour says one thing per use:

| Tone | Says |
| --- | --- |
| `accent` | The current thing: the selection, the primary action, work under way, a link |
| `success` | It worked: passing, healthy, finished, added |
| `warning` | It works, with a problem: slow, degraded, about to run out |
| `error` | It did not work: failed, unreachable, removed; and anything destructive |
| `info` | News that is neither good nor bad; a value the user entered |
| the receding ink | Nothing is happening: waiting, paused, off, skipped, out of date |

- The state's word or mark comes first and its colour second. Every distinction must survive monochrome (bold, dim, reverse, underline, position, a glyph), so colour may reinforce a difference and never be its only carrier.
- Put the tone on the state's word, or on a one-cell mark before the name, and leave the rest of the row alone: a list tinted row by row has no quiet place left for the eye.
- A frame takes a tone only when its whole object is in that state, as a failed run or a destructive question is. When one number in a pane is bad, the number takes the tone and the border stays quiet.
- Name a role, never a literal colour: roles follow light and dark backgrounds and the user's theme.
- One accent. Hues on chrome (the head, borders, the key row) compete with the states they sit beside.

Selection and focus are different things and never share an attribute. Selection is which item is chosen: reverse video or a fill, with a bar in the gutter. Focus is where the keys go: weight, as a bold label, a heavier frame, or a `❯` cursor. When only attributes are available, keep them apart this way: reverse for selection, bold for focus and for the subject's value, underline for key letters, dim for chrome.

### Columns

When a screen shows several of something (accounts, servers, panes, variants), give them identical shapes under one scale and let them differ only where they really differ. A wall of differently shaped blocks reads as an inventory; aligned rows or equal frames read as a comparison.

In a table:

- Exactly one column stretches: the one holding the main text (the name, the subject line). If a number or a bar stretched instead, the extra cells would open a gap between each name and its values.
- Numbers align right and carry their unit (`212 GB`); a duration is text (`4m 12s`).
- Columns leave in order. When the width runs out the least important goes whole: extras first (a trend, a second date), then numbers, and the name never.
- A string too long for its column loses the part that tells the least: the middle of a path, a branch, or an id, and the end of prose.
- A row says its state in a cell of its own and carries no actions: the action shows once, for the selection.
- The selection is always on screen: moving it scrolls it into view.

### State

Every interaction must change something visibly at the place it acts on: a selection moves, a value changes, a label flips, a row re-lays out. Never answer a key press only with a sentence in a status line somewhere else. If a change cannot be seen, the interaction is not finished.

A control that is busy keeps its width and shows that it is working. One that cannot act now stays where it is, quiet, with the reason.

Motion draws the eye harder than anything else, so it marks only what is live: a spinner beside work in progress, a graph that scrolls with time. Nothing that happens all day long animates: moving the selection, switching a tab.

### Actions

A screen has one primary action: what it exists to do, done to the selection (retry the failed backup, send the message, stage the file). It is drawn once, in the accent, with its key, in the detail's title bar, or on the selected row when there is no detail. It follows the selection, and every other action is quiet.

An action's label is the verb for what will happen (`Delete`, `Retry`), never `OK` or `Yes`; one that asks for more before it acts ends in `…`.

A destructive action never acts at once. It asks in place: one framed object in the error tone, above the key row, with the consequence in one sentence, `esc` to cancel, and `⏎` to confirm, labelled with the verb. While the question is open its confirm is the screen's one primary. An action that can be undone skips the question and offers the undo. A decision that needs more than a sentence takes an overlay, placed so that it does not cover what it asks about.

The border and `⏎ Delete` are in the error tone, the question is bold, and `esc Cancel` is as quiet as a key row:

```wireframe 60x3 id=question
┌ Delete all 30 runs of studio? ──── esc Cancel · ⏎ Delete ┐
│ Frees 212 GB. The runs cannot be restored.               │
└──────────────────────────────────────────────────────────┘
```

### Keys

Every action has a key, and the key is on screen in one of two places. Either inside the control it drives (the `-` and `+` beside a value, the underlined key letter of a label, as in a menu bar, the key before an action's verb), or in one quiet key row that lists only the keys that apply to what has focus and changes when focus moves. The key row uses two inks, the key bolder than its description, and recedes below the content. Its entries run in the order a hand reaches for them (move, open, the view's own actions, quit) and drop whole, least important first, when the row is narrow. A key that is drawn in its control needs no entry in the row.

Mark a key letter inside a label with an underline, not with bold or colour alone: the underline survives monochrome and does not compete with the subject's bold. Colour may add to it.

Keys mean what they mean in other terminal applications: the arrows or `j` and `k` move, `⏎` opens, `⇥` and `⇧⇥` step between panes or views, `/` filters, `?` lists every key, `q` quits. `esc` closes the innermost open thing and only that: a question, then a filter or a search, then an opened detail. The selection is not one of those, so `esc` never clears it.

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

### The four states

A view that loads, can be empty, or can fail has four states, and each is a screen someone designed:

- **Loading** keeps the view's place and names the work there (`Reading 5 machines…`), with a spinner or with the outline of what is coming, such as the table's header over empty rows. Not `Loading…`, and not a spinner alone in an empty pane.
- **Empty** says, where the content would be, what is absent, why, and the key that puts something there. In a field, the placeholder is also the affordance. Not a bare frame, `[]`, a view that is missing, or `No data`.
- **Failed** replaces the view with one object in the error tone: what failed as its name, the failing tool's own message word for word, and the key that tries again. Not a line in a status bar, and not a message that goes away while the failure stays.
- **Done** is the change itself, where it happened: the row's state word turns, the count goes up. A passing message is for an effect that is off screen. Not a dialog to dismiss or a banner that stays.

The head, the tabs, and each pane's place stay drawn through all four, so nothing jumps when the data arrives.

Something that legitimately takes no space (a pane squeezed to nothing, a category with no data, a column hidden by a narrow window) still exists. Keep it named where the user can find it, in a list or legend beside the subject with its value (`Outline 0`), or leave a one-cell mark where it would be. Never let it vanish without trace, and never fake it by drawing space it does not have.

### Viewport

Design at the smallest size first, then decide what the larger sizes gain. When space runs out, drop whole things by priority (a key-row entry, a column, a side pane) rather than truncating mid-word or clipping. The page above at 40 columns has given up its headline numbers, the head's facts, the `Last run` column, and the detail beside the list, which `⏎` now opens as the whole view; the primary action has moved onto the selected row.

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

### Content

Content that means something explains the screen by itself: an inbox shows that the highlighted row is the open message, a file list shows that a pane scrolls, an editor's code shows that a pane is the wide one. `Item 0` to `Item 19`, `A B C`, `foo`, and rows of filler dots make the user work out what the structure is for, and they hide the problems real content would show (long names, empty values, wide characters).

Words are plain: sentence case (`Last run`, not `LAST RUN`), no colon after a column heading, and the user's names for things.

### Components

When the toolkit has a component for the job (a table, tabs, a key row, a progress bar), use it before placing cells by hand. It is already sized, themed, focusable, and degraded for narrow widths, few colours, and ASCII, and it looks the same on every screen, so a selectable row in one list is recognised in the next. Hand-placed cells are for the subject itself, when no component draws it (the disk's track, a pane's measured width), and they take their inks from the same roles.

## What to draw

| To show | Draw | Not |
| --- | --- | --- |
| What the screen is and how it is doing | A head row: name, quiet facts, status at the right end | A title over a full-width rule; a framed header that holds everything |
| What the screen is about | The subject, largest and boldest | A "what to watch" sentence; a caption that explains the picture |
| A few headline numbers | One strip of at most four, each a quiet label and a bold value | A sentence that packs them together; a frame round them |
| More than two panels | Tabs, one view at a time | Every panel at once, each squeezed to a few rows; a grid of boxes |
| Things that share fields | A table across the view, with one stretching column | A frame round it; a rule between every row; blocks of different shapes |
| The selected row's facts and actions | A detail pane beside the table, behind one line | The action repeated on every row |
| A few labelled facts | Two aligned columns, the labels quiet | A run of `label value · label value`; a label and its value at opposite edges |
| A state | Its word in its tone, or a one-cell mark before the name | A tinted row; colour alone; a status line that narrates it (`focus=catalog`) |
| Free space, bounds, a share, a size | The extent itself, drawn quietly, with its measured number | A sentence or a percentage alone; alignment or padding shown without the edges that make it visible |
| Selection and focus | Reverse and a gutter bar for selection; weight for focus | One attribute for both; focus nobody can see, or focus on something off screen |
| A key | Inside its control, or in the one key row for what has focus | `[r] refresh` in running text; every key in the content's ink; keys for things that are not on screen |
| A name | What the thing means to the user | Code (`fill(1)`, `pad+frame`); `Item 0`, `foo`, `A B C` |
| A component's variants | States of one application, reached through its controls | A specimen sheet: every variant at once, with no task they serve |
| Layers | A frame round the upper one, so the overlap reads as intended | Text over text that reads as a typo (`OKatus`) |

## Sketch mode

Run before a screen is built. The output is short enough for the owner to take in at a glance and precise enough to review the built screen against. Record it where the work is reviewed, so the owner can glance at it and the review can compare against it; [Sketching and reviewing a demo](#sketching-and-reviewing-a-demo) names the place for a Tessera slice. The owner's glance never blocks the build: when the owner is away, build against the sketch, and the owner approves or redirects it when reviewing the work.

1. Write the goal in one sentence, for yourself and the owner, not for the screen: who is doing what, and what they need to see ("someone arranging an editor window, watching how wide each pane ends up").
2. Lay out the page: which of head, headline numbers, tabs, view, and foot the screen needs, and what the one view shows. Most small screens are a view and a key row.
3. List the interactions, and name the primary action if there is one. Prefer one control that drives the subject through all its states (dragging a window edge, stepping a value) over a key per variant. For each interaction write the key and what visibly changes where.
4. List the states: for every interaction its extremes (the minimum, the maximum, and the absent case: zero size, nothing selected, a value that no longer fits), and for every view that loads or can fail its loading, empty, and failed states. These are drawn, not listed; "states not drawn" is only for states nothing can reach, because the extremes are where first builds fail.
5. Draw the smallest viewport first, then the largest, as `wireframe WxH` fences at the real sizes, with real content. Where the screen shows computed values (sizes, totals, positions), take them from the rules the toolkit documents and compute them (a throwaway script is fine), so the sketch's numbers can become the tests' expected values; if you cannot, mark them approximate and take the exact ones from the build.
6. Add a styled grid for each wireframe that carries emphasis: which cells are the subject, which recede, which are structure, which carry a tone, which mark selection and focus.
7. Write the eye path: the first three things the eye lands on, in order, by region and cell (`r1 c17`). The subject must be first.
8. Write the interaction table. Every "where" must be the subject, the region the eye is on, or the control the key is drawn in; a "where" in a status line elsewhere is a design bug.
9. Run the checklist below against the sketch, then record it.

Output:

````markdown
## Sketch: NAME

Goal: one sentence.

### mobile (40 columns, natural height)

```wireframe 40x7 id=mobile
...
```

(styled grid)

Eye path: 1. r1 c17 the time left; 2. r2 what it belongs to; 3. r4 the keys.

### desktop (80x24)

(wireframe, styled grid, eye path)

### States and extremes

(a wireframe per interaction extreme: minimum, maximum, absent; and per view state that can occur: loading, empty, failed)

| Key | What changes | Where |
| --- | --- | --- |
| `space` | the time stops; `paused` replaces the round | the time, r1, and the line under it, r2 |

States not drawn: none (or the states nothing reaches, and why).
````

## Review mode

Run after the screen is built, on the built screen, and before the work is handed off for review, so the findings are fixed or listed when a reviewer first sees it. Inputs: the sketch, the screen at every viewport, the screen after each interaction, at each extreme, and in each state, the styles, and a picture of the real terminal when one is available.

1. **Glance test.** Look at the shot for a moment, cover the key row, and write down what you are looking at and the three things the eye lands on, in order. Compare with the sketch's goal and eye path. If you cannot name the subject from the screen alone, that is the first finding. Weight and colour decide the eye path, and text cannot fully show them: confirm it on a picture when one exists, and say so when none does.
2. **Interaction test.** For each row of the interaction table, compare the screen before and after the key, and at each extreme. Which cells changed? Are they the subject or the control, and is the change large enough to notice without comparing row by row? A key whose only visible effect is in a status line, or that has none, is a finding. So is a destructive key that acts without asking.
3. **State test.** Put the view in each state it can reach (loading, empty, failed) and look at each. Is it drawn in the view's place, does it say what is happening and which key helps, and did the rest of the screen stay put?
4. **Colour test.** Read the styles with colour removed. Does every distinction still hold through bold, dim, reverse, underline, position, or a glyph? Are selection and focus still told apart? Then, with colour: does each colour report a state, and does the screen read on a light and on a dark background?
5. **Viewport test.** At the smallest size, is anything clipped mid-word that is not the point of the screen, or does chrome crowd out the subject? At the largest, is the space used for the subject?
6. **Checklist pass.**
7. **Report**, ranked:
   - **Blocker:** the subject cannot be named from the screen; an interaction has no visible effect where it acts; a destructive action acts without asking; something reads as a bug (an overlap that looks like a typo, a focus nobody can see, a thing that vanished without trace).
   - **Major:** the eye lands on chrome first; state narrated instead of shown; keys not tied to what they act on; meaning carried by colour alone; filler instead of real content; a state the view can reach that nobody drew; more than one primary action; a frame round a frame, or round the only thing on screen.
   - **Minor:** weight, spacing, wording, density.

   Each finding gives the evidence (the viewport, the rows and columns, the before and after), the rule it breaks, and the change, as a wireframe fragment when it is not obvious. Judge the screen, not the code; when the cause is in the toolkit rather than the screen, say so.

## Checklist

- [ ] The subject can be named from the screen in a few seconds, and it is the loudest thing on it; chrome is the quietest ink.
- [ ] The screen reads from the top: a head that reports, or none; at most four headline numbers; tabs for more than two views; one view at full width; questions and keys at the foot.
- [ ] Only panes where one drives the other sit side by side, with one line between them.
- [ ] Each frame holds one object and names it in its border; no frame holds a table that fills the view, the head, or another frame.
- [ ] Space, bounds, focus, and selection that matter are drawn, and sizes are shown as numbers.
- [ ] Colour appears only as a state's tone, on a word or a mark; every distinction survives monochrome; no literal colours; one accent.
- [ ] Selection and focus use different attributes.
- [ ] Like things share one shape and differ where they really differ.
- [ ] Each table has one stretching column, its main text; numbers align right with their units; long paths are cut in the middle.
- [ ] Every interaction changes something visible where it acts; no state lives only in a status line; nothing that happens constantly animates.
- [ ] At most one primary action is on screen, on the selection, with its key; a destructive action asks in place, `esc` cancels, and `⏎` confirms.
- [ ] Every action has a key and the key shows: inside its control (key letters underlined), or in one quiet key row for the focused thing, the key bolder than its description.
- [ ] `esc` backs out one layer at a time and never clears the selection.
- [ ] Loading, empty, failed, and done are each drawn in the view's place; zero-size and absent things stay named.
- [ ] The smallest viewport drops whole things (or cuts honestly where the cut is the point); the largest uses its space for the subject.
- [ ] Content is real; names are words, not code; labels are sentence case and actions are verbs.
- [ ] Components the toolkit has are used as they are, not redrawn.

## Tessera specifics

### The dialect and the roles

- Wireframes and styled grids follow [Wireframe conventions](../../../docs/design.md#wireframe-conventions) and [Styled grids](../../../docs/design.md#styled-grids); callouts and region names follow the same page. Validate a sketch kept in a file with `scripts/check-wireframes.py PATH`.
- Roles come from [tokens.md, Roles](../../../docs/design/tokens.md#roles): `primary` for content, `secondary` for receding text (captions, key-row keys bold and descriptions), `border` for structural lines, `focus` (bold default foreground, never a fill; [Focus](../../../docs/design/tokens.md#focus) adds the heavy ring and the `❯` cursor), one `accent`, the tones `info`, `success`, `warning`, and `error`, and [Selection](../../../docs/design/tokens.md#selection)'s `selection.fill` and `selection.bar`. There is no tone for waiting: a waiting, paused, or stale state is `secondary`. In the 16-colour `slots` tier and under `NO_COLOR`, `secondary` and `border` are dim, `accent` is bold under `NO_COLOR`, and the tones have no attribute there, so a sketch that only works in colour fails the [Colour](#colour) rule.
- Tessera resolves no roles today, so a screen renders them with the attributes of that monochrome column: `primary` plain, `secondary` and `border` dim, `focus` bold, `selection.fill` reverse, and `accent` bold or, where bold already marks the subject, a glyph. A tone is its word. Key letters are underlined. The harness's grid goldens record those attributes (`dim`, `bold`), so compare a sketch's roles with a build's attributes through this mapping.
- Viewports are named in [tokens.md, Viewports](../../../docs/design/tokens.md#viewports): `desktop` is 80x24; `mobile` is 40 columns at the height the content needs (its natural height); `mobileScreen` is 40x16, for a screen that fills whatever height it is given. Sketch `mobile` first, at its natural height. The harness measures that height from the app's first state, before the app has seen its size, so a screen that adapts to its width should start in its narrow layout.
- A catalog component's look (KeyLegend, Box, TabView, Table, Callout, …) is in its doc under `docs/design/`, and a sketch uses that look rather than inventing one.
- What every screen can use today: `Text(_:style:)`, whose `Style` takes a foreground, a background, the attributes `bold`, `dim`, `italic`, `reverse`, and `strikethrough`, and an `underlineStyle` (`.single` for a key letter); `Divider`; `HStack`, `VStack`, `ZStack`, `Spacer`, and `Flex`; `frame` and `padding`; `ScrollView` and `SplitView`; and `LeafView` for a view that draws its own cells. The catalog's other components, among them Box, the border styles, KeyLegend, TabView, and Table, are designed and not built: a component is available only once [the index](../../../docs/design.md#index) lists it as `implemented`.

### Stand-ins

A design sometimes needs a number or a component Tessera cannot give: no view can report the size it was given, and Box and KeyLegend are not built. A screen may then use a stand-in, in this form only:

- One small view, named for what it stands in for, with a comment naming the library piece that replaces it.
- It uses only public API. A measuring stand-in is a `LeafView` that renders the size it was offered (the cells the layout gave it); it never computes what the layout should give, because re-implementing the library's arithmetic would show the screen's arithmetic instead of the library's.
- A key row in the KeyLegend look has exactly one stand-in for all of Tessera's demos: a single shared view or function in `Examples/Sources/DemoSupport` that every demo calls with its entries and their priorities, with KeyLegend's drop-by-priority rule written once inside it, so that KeyLegend replaces it in one place. A demo never draws its own key row or keeps its own copy of the rule; a demo that needs a key row and finds no shared one adds it there.
- The sketch and the pull request list each stand-in as the first thing to delete when the real piece lands.

Anything larger, or anything that hides a library defect, is a workaround, not a stand-in: the library gets the fix. A design that would need a stand-in for a whole component (tabs, a table) is too large for what Tessera draws today; choose an application that needs less.

### Demos are worked applications

A demo is an `Application` in `Examples/Sources/DemoSupport` that conforms to `Demo` (the [`tessera-contributing` skill](../tessera-contributing/SKILL.md) says how to add one). It applies everything above: a demo is a small, concrete application with a goal, a task someone is doing, that the component serves, not a specimen sheet of the component's variants. The component's behaviour then shows as what happens to the task: panes narrowing as a window shrinks, a tag moving when a list is reordered, a message box growing as it wraps. Invent the application first, then make the component the thing that decides how it looks and behaves, with real content throughout. Abstract content (`A B C`, rows of dots, `Item 0`) is the failure this rule exists to prevent.

The `Demo` contract says which of the component's styles and variants a demo covers; this skill says how they appear: as states of the application, reached through its controls. A demo's application is small, so it needs few of the page's parts: most demos are one view and a key row, with no head, headline numbers, or tabs.

Demos share one key row: every demo that shows its keys calls the single KeyLegend stand-in in `DemoSupport` described above, and none draws its own.

The component's own quantities still show, as [Draw what is invisible](#draw-what-is-invisible) asks, but on the application's own parts. A `Flex` demo as an editor window, with each pane's measured width under it and the constraint it asks for under that:

```wireframe 40x7 id=editor-window
Files       Editor              Docs
main.swift  struct Window: View # Flex
App.swift     Flex(.horizontal) Panes
README.md       Files()         share it
├── 11 ───┤ ├────── 19 ───────┤ ├─ 8 ──┤
length 11   fill 1              length 8
←→ window · ⇥ pane · -+ width · q quit
```

```text
── chars ──
Files       Editor              Docs
main.swift  struct Window: View # Flex
App.swift     Flex(.horizontal) Panes
README.md       Files()         share it
├── 11 ───┤ ├────── 19 ───────┤ ├─ 8 ──┤
length 11   fill 1              length 8
←→ window · ⇥ pane · -+ width · q quit
── style ──
DDDDD.......DDDDDD..............RRRR



BBBBNNBBBBB.BBBBBBBBNNBBBBBBBBB.BBBNBBBB
DDDDDDDDD...DDDDDD..............VVVVVVVV
KKDDDDDDDSSSKDDDDDSSSKKDDDDDDSSSKDDDDD
── legend ──
.  default
D  fg=secondary -- pane names and the constraint each pane asks for
R  reverse -- the selected pane, whose constraint the keys change
V  fg=primary bold -- the selected pane's constraint
B  fg=border -- the run each pane got
N  fg=primary bold -- its width in cells
K  fg=secondary bold -- keys
S  fg=border -- separators
```

The window edge is the one control (`←` `→` change the width offered), `⇥` selects a pane, and `-` `+` change its length; `Editor`, the one `fill`, takes what is left, so its 19 is 40 less the two fixed panes and the two gaps. At the extremes the sketch draws the window just wide enough for the two fixed panes, where `Editor` gets 0 cells and stays named, with its `0`, in a pane list beside the window ([The four states](#the-four-states)), and a fixed pane wider than the window, cut where the window ends ([Viewport](#viewport)'s exception). A measuring stand-in draws the width rows, and the key row comes from the shared KeyLegend stand-in in `DemoSupport`, like every demo's.

For a layout component, the sketch's numbers come from the catalog doc's rules (for example [Flex](../../../docs/design/primitives/flex.md)), computed rather than eyeballed; they become the scenarios' `expect node … frame` values. When computing them is impractical, mark them approximate and read the exact frames from `tessera tree` once the demo builds.

### Sketching and reviewing a demo

Every slice that adds or changes a demo has a designer agent with this skill sketch it before it is written, at `mobile` and `desktop`, and review it once it is built. Record the sketch in the slice's pull request description, under `## Demo sketch`, and, when the slice records its evidence on the plan's Progress line, cite the sketch there too. Run the review on the built demo before the slice's critic review hands the pull request to the owner, and put its findings, fixed or listed, in the pull request. The owner glances at the sketch when available; in an unattended run the slice builds against the sketch, and the owner approves or redirects in pull request review.

### Reviewing with the `tessera` commands

The [`tessera` skill](../tessera/SKILL.md) documents each command; contributors run them as `mise run dev:shot`, `dev:tree`, and `dev:run`.

- `tessera shot NAME mobile --pretty` and `tessera shot NAME desktop --pretty` give each viewport's screen as text; read them for the glance and viewport tests.
- `tessera tree NAME mobile --pretty` gives every node's frame, for measuring what the screen draws (is the subject the largest region; where did the space go) and for the exact numbers a sketch marked approximate.
- Before and after each interaction, at each extreme, in each state, and the styles: write a scratch scenario outside the repository with one `shot` per state, run it once with `--record`, and read the goldens it writes. `NAME.txt` is the screen; `NAME.grid.txt` is the screen with one style letter per cell, so a grid whose legend is only `.  default` has no emphasis at all. Run it again with `term colors=none` for the colour test's monochrome half.

  ```text
  # /tmp/review/counter.scn
  app counter
  size mobile
  term colors=256 theme=dark
  shot before
  type "+"
  shot after-plus
  ```

  `tessera run /tmp/review/counter.scn --record` (or `mise run dev:run …`) writes `/tmp/review/counter/before.txt`, `before.grid.txt`, `after-plus.txt`, and `after-plus.grid.txt`. Never record goldens inside `Examples/Scenarios` for a review.
- A picture: `tessera launch NAME` (`mise run dev:launch NAME`) in a real terminal, and a screenshot of it, from the owner when you have no terminal. Use pictures for weight and colour, which text shots cannot show.

## Sources

- [Intuitive TUI design](../../../docs/research/intuitive-tui-design.md): the terminal applications the rules were drawn from, what Tessera's first demos got wrong, a blind trial of the skill, and what was taken from Tern's guide, adapted to cells, or left out.
- [Designing Views](https://docs.stencil.so/tern/guides/design.html), the design guide for Tern's native views: the source of the page structure, the one primary action, the four states, the table and colour rules, and the form of the What to draw table.
