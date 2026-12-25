# Rules 1 to 6: structure and emphasis

The first six rules of the [`tui-design` skill](SKILL.md) in full: how a screen is laid out, and where its weight and colour go. [Rules 7 to 13](rules-behaviour.md) cover what a screen does and what goes in it.

## Screen structure

A screen that shows more than one thing reads downwards: its subject and that subject's health, the other places it leads, and last whatever is being worked on. Whatever has to stay reachable, an open question and the keys, goes at the foot.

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
- **Tabs,** for a third view and beyond: each named, counted where a number helps (`Runs 212`). The chosen view takes the whole width, alone.
- **The view** is its data, straight on the screen. Panes sit side by side only when one drives the other (a list and the detail of its selection, a file tree and its editor), with one line between them, and the detail keeps its place when nothing is selected. Panels that have nothing to do with each other take turns behind the tabs.
- **Foot.** A question while one is open, and under it the key row.

Prefer few large things to many small ones: a table with the detail of its selection, not six boxes of three lines each. Spacing is whole cells, so pick few sizes and repeat them: the rows of one list touch, one blank row parts two groups, and prose wraps at 66 columns at most, however wide the terminal is.

## The subject

Decide what the user is working on, then give that one thing the most weight: the boldest ink, the centre of the space, the largest area. Chrome (the head, rules, the key row, status) gets the least. When everything has the same weight, the eye has nowhere to land and starts reading left to right, top to bottom, like prose.

Emphasis is weight, in three steps: bold for the subject, or for a single word that has to stand out; the default ink for content; a receding ink for facts about it (counts, units, `checked 2 min ago`) and for chrome. Colour is not a fourth step.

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

## Draw what is invisible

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

## Frames

A frame costs two rows and two columns, so it must hold something: one object set apart from the page. The detail of the selection, a question, a failure, one item among its siblings. The screen already frames everything else, so a table that fills the view, the head, and the headline numbers take no frame, nothing is framed inside a frame, and two panes that share an edge share one line.

An object's first line is its title bar, in the frame's top border when it has one: the name, quiet facts after it, and at the right end its status and its action with the key. A thing without a frame is named by its tab or its header row. Either way the name costs no row of its own, and it says what the thing means to the user, never what it is called in code (`pane2`, `fill(1)`, `pad+frame`).

Lines are structure, not decoration. A rule between every block flattens the hierarchy it was meant to create, so prefer whitespace and alignment, and keep a line for where two things meet.

## Colour

Most of a screen is the default ink. Each use of colour means one thing:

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
- Tone a frame only when its whole object is in that state, as a failed run or a destructive question is. When one number in a pane is bad, the number takes the tone and the border stays quiet.
- Name a role, never a literal colour: roles follow light and dark backgrounds and the user's theme.
- One accent. Hues on chrome (the head, borders, the key row) compete with the states they sit beside.

Selection and focus are different things and never share an attribute. Selection is which item is chosen: reverse video or a fill, with a bar in the gutter. Focus is where the keys go: weight, as a bold label, a heavier frame, or a `❯` cursor. When only attributes are available, keep them apart this way: reverse for selection, bold for focus and for the subject's value, underline for key letters, dim for chrome.

## Columns

When a screen shows several of something (accounts, servers, panes, variants), give them identical shapes under one scale and let them differ only where they really differ. A wall of differently shaped blocks reads as an inventory; aligned rows or equal frames read as a comparison.

In a table:

- Exactly one column stretches: the one holding the main text (the name, the subject line). If a number or a bar stretched instead, the extra cells would open a gap between each name and its values.
- Numbers align right and carry their unit (`212 GB`); a duration is text (`4m 12s`).
- Columns leave in order. When the width runs out the least important goes whole: extras first (a trend, a second date), then numbers, and the name never.
- A string too long for its column loses the part that tells the least: the middle of a path, a branch, or an id, and the end of prose.
- A row says its state in a cell of its own and carries no actions: the action shows once, for the selection.
- The selection is always on screen: moving it scrolls it into view.
