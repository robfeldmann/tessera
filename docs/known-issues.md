# Known issues

Defects that are understood and not fixed yet. A step of the [release checklist](../CONTRIBUTING.md#source-release-checklist) reads this page: before a release, each issue is fixed or the maintainer accepts it and the changelog section says so. An issue leaves the page with the change that fixes it.

## Ending a program while it draws

When a program ends, Tessera restores the terminal: it ends what a cut frame left on, leaves the alternate screen, and resets the modes. The restore waits up to a second for writes under way and drops later ones. Four cases get past that.

- **A frozen terminal can show part of a frame after the restore.** It takes a terminal that stops reading for over a second just then, and a program whose stdin and stdout were opened apart.
- **On Windows, Ctrl-C and Ctrl-Break can let part of a frame through after the restore.** They do not hold writes back, because a program may handle them and go on, and would then lose its output for two seconds.
- **Two endings at once can mix their restores.** When a program calls `exit()` while a signal ends it on another thread, a few stray characters can show at the prompt. One owner of the restore, claimed by a compare-exchange, would fix it.
- **A terminal that never reads again can keep the process from ending.**

## Layers

- **A layer placed at a caret can stand on the wrong row when the caret is in a layer shown after it.** When the content over the caret shrinks, the caret moves and the layer stays where it was, also after the next update.

## Pickers

- **A match is highlighted in the wrong cells when a label is drawn otherwise than it is written.** It happens in a label with an icon, a keycap, or a mark whose ASCII form is longer, and it moves the cut at a `/` too. The search also matches the text of a mark that stands in a label.

## Split views

- **A `ForEach` or an `if` among the panes of a `SplitView` counts as one pane.** The panes then do not match the sizes the program gave, and the split draws nothing. Writing each pane out by itself avoids it.

## Languages and regions

- **The calendar and the date field are in English only.** Their names of days and months are written into the library, two letters for each day. The owner requires them gone before a tagged release, with as many languages and regions as can be supported (2026-12-24). Foundation has the names for most languages and the first day of the week for each region, on every platform, but on Linux and Windows it does not report the person's language. [Languages and regions for the calendar](research/calendar-languages-and-regions.md) has what the library fixes today, what Foundation gives, and the designs.
- **Decimals and a few number suffixes are in English only.** A program can replace the library's words and write its counts, but these are fixed: the point in a decimal (`1.5s` of `Elapsed`, the numbers of `Rate`, a slider and a chart), and in the facts of a picker sheet the `k`, `M` and `G` after a number and the `$` before a price.

## Frames in a `VStack`

- **A greatest height given as a fraction is applied twice in a `VStack`.** A `Text` with `.frame(maxHeight: .fraction(0.5))` in a `VStack` of 20 rows is given 9 rows and draws 4. In a `Col` it is applied once.

## Scroll views

- **A scroll view that is built again while it is away from its end counts every line below it as new.** A program that moves its log to another screen, as a split that becomes two screens in a narrow terminal does, keeps the place in the log, but the pill then counts lines the person had seen. Moving to the end sets the count right.

## Skeleton

- **A `block` with a fraction for its least height can be drawn shorter than its frame, with blank rows under it.** It happens when its greatest height is a count of lines, so `min 50%, max 5 lines` in 20 rows draws 2 of 5 rows; when the greatest is a larger fraction, by a row at some heights; and in a `VStack`. In a `Col`, a block with no greatest height is drawn whole.

## Terminal modes

- **Adding or removing one mode of `TerminalApplicationConfiguration.modes` can turn the Kitty keyboard off.** It happens in a configuration that asks for it with `.kittyIfAvailable`: the set is read before the terminal is known, so it leaves that mode out, and writing the edited set back takes it as exact. Setting the protocol fields, such as `mouseTracking`, or replacing the set whole avoids it. Making `modes` read-only would fix it, and changes public API.
