# Known issues

Defects that are understood and not fixed yet. A step of the [release checklist](../CONTRIBUTING.md#source-release-checklist) reads this page: before a release, each issue is fixed or the maintainer accepts it and the changelog section says so. An issue leaves the page with the change that fixes it.

## Ending a program while it draws

When a program ends, Tessera restores the terminal: it ends what a cut frame left on, leaves the alternate screen, and resets the modes. The restore waits up to a second for writes under way and drops later ones. Four cases get past that. A restore that a stalled terminal cut short is finished once the terminal drains.

- **A frozen terminal can show part of a frame after the restore.** It takes a terminal that stops reading for over a second just then, and a program whose stdin and stdout were opened apart.
- **On Windows, Ctrl-C and Ctrl-Break can let part of a frame through after the restore.** They do not hold writes back, because a program may handle them and go on, and would then lose its output for two seconds.
- **Two endings at once can mix their restores.** When a program calls `exit()` while a signal ends it on another thread, a few stray characters can show at the prompt. One owner of the restore, claimed by a compare-exchange, would fix it.
- **A terminal that never reads again can keep the process from ending.**

## Speed and power

- **A program that shows nothing new still wakes the processor.** The thread that reads input looks for it every 25 ms. It draws nothing and takes little processor time ([measured](research/measuring-performance.md)).
- **Every update of a very long list is slow, a scroll included.** A `ScrollView` of a `ForEach` builds and places all its lines each time the root view is built again, so a log of 10,000 lines takes longer than a frame however few are in sight.
- **A paste takes more time and memory than it should.** Each pasted byte is allocated on its own.

## Layers

- **A layer placed at a caret can stand on the wrong row when the caret is in a layer shown after it.** When the content over the caret shrinks, the caret moves and the layer stays where it was, also after the next update.

## Charts

- **A line or area of more points than columns hides what is below the largest.** Each column shows its largest value, so a short dip can vanish, and a last value below another in its column is written on the row of the larger one.

## Lists

- **A program cannot bring a selection back into view when it has not changed.** After the wheel moves the rows away from the selection, they stay there until the selection changes or a key moves it.
- **A `List` sets no space between its sections.** A program puts an empty row before a heading.
- **In 16 colors, the icon of the selected row stands on a block of its own color.** The selection is drawn in reverse video there, which turns the icon's color into its background.

## Pickers

- **A match is highlighted in the wrong cells when a label is drawn otherwise than it is written.** It happens in a label with an icon, a keycap, or a mark whose ASCII form is longer, and it moves the cut at a `/` too. The search also matches the text of a mark that stands in a label.

## Search panel

- **A narrow panel drops the key hints of all its buttons at once.** The keys go on working, and the key legend shows them where it has room.
- **An empty result is one line of text.** A program cannot draw a picture there.

## Split views

- **A long `Text` above a view that scrolls rows of its own is cut in a `SplitView` pane.** In a `VStack` that also holds a vertical `ScrollView`, another `SplitView`, or a view such as `Code` or `Table`, the pane does not scroll, so a `Text` too long for the rows left is cut with `…`, however few rows the view under it has. Putting the text inside the `ScrollView`, or in a pane of its own, avoids it.

## Menus, pickers, and the calendar

- **A row nobody sees can be chosen.** In an open picker the wheel scrolls the options and leaves the cursor, and in a card beside the caret Page Down does the same, so Enter can choose a row out of sight.
- **A menu in a window two or three rows high draws its border and no row.**
- **A very narrow menu draws a long key hint over its left border.**
- **The key of a menu's button stops working while the button is scrolled out of view.** The key of an ordinary button goes on working.
- **A picker's open menu can close when the program's data changes after a resize.**
- **A date field that has focus but is scrolled out of view opens its calendar on Enter and closes it at once.** Nothing shows, and the program gets two toggle events.
- **The calendar can jump back to an older month when the program answers a change of month late.**
- **An open date field covers the key legend in a window of 12 rows.** In the demo `night-train` at 40x12, Enter or a click on the field opens a month that takes rows 3 to 12 with its border, over the field and over all of the legend but its first entry, so `esc close` is out of sight. At 100x14 the legend stays whole.

## Text

- **A program that changes a field's text can move the selection to the wrong text.** It takes lines added at the top and dropped at the bottom at once, or lines that are mostly alike.
- **Typing in a very long line is slow.** A key took about 2 ms in a line of 10 KB and 21 ms in one of 100 KB.
- **A `Style` value cannot ask for the default colour or for no underline inside a container that sets them.** The container's style wins, against the spec, because `Style` has no value for "not set". The modifiers `.foreground(.default)` and `.underline(false)` do work.
- **A cut line in a list can lose a character from its middle.** It happens when a wide character does not fit and narrow ones after it do.
- **Without colour, emoji made of several code points can vanish from the end of a row with no mark.** In the harness's `noColor` picture, `四百十二👩‍👩‍👧‍👦🇩🇪` drawn as one line in 12 or 13 columns shows the four characters alone, though all of it fits; in 40 columns, or with colour, both emoji show.
- **A Markdown line such as `[^b]: Word` vanishes, and `[^b]` in the text becomes a link.** Footnotes have no meaning here, so both should stay as text.

## Keys and the pointer

- **A `Confirm` that Enter opened can be answered by the same held Enter.** Where Enter arrives as a plain press, as the main Enter does in most terminals, the first repeat after the keyboard's repeat delay reads as a second press, and it presses the highlighted button.
- **A narrow key legend can drop the entry a person needs.** Entries of one priority leave together, so at 40 columns only `q quit` may be left.
- **A shortcut of Shift and a character without case, such as Shift-1, fires on the plain `1` and not on Shift-1.**
- **The second press of a double click can land on another row.** It happens when the first press focuses a table and the page scrolls to show it.
- **Escape pressed after a color or picture reply that the terminal cut short is reported only with the next key.** The `ESC \` that ends such a reply may arrive in two parts, so the parser cannot tell a late `\` from an Escape until another byte comes.
- **A paste whose end never arrives takes in every key after it until Ctrl-C.** Ctrl-C ends it only once input has been idle for a second, and what was pasted and typed is lost. Any other input within that second starts it over. A paste that is only slow looks the same, and typing its rest could run a command, so nothing but Ctrl-C, Ctrl-`\`, and suspending the program gets out of it.

## Languages and regions

- **A `DatePicker` is in English until a program sets its words.** `Wording.dates` takes the names of months and days, the patterns of a date and the first day of a week. The `TesseraLocales` product fills them from Foundation, which has them for [most languages](research/calendar-languages-and-regions.md); the placeholders and the key legend stay the program's to translate. A range is written with `–` between its days in every language.
- **No public call writes a date, or an amount with decimals, in the words of a `Wording`.** A `DatePicker` writes its own dates, and the function it does that with is not public. A program writes a day with Foundation, as `Date(day, in: .gmt).formatted(…)` with the person's locale, and puts an amount together from `decimalSeparator` and `groupingSeparator`. The demo `night-train` does both.
- **A calendar's weekday headings can repeat in a few languages.** Swahili is one: neither the very short names nor the short ones cut to three cells tell its days apart. A program sets names of its own there.
- **A Tern host starts a calendar's week on Monday or Sunday only.** A week that starts on another day is sent as one from Monday, and the host draws its own names of months and days.
- **A few number suffixes are in English only.** A program can replace the library's words and write its counts, but these are fixed: in the facts of a search panel the `k`, `M` and `G` after a number and the `$` before a price.

## Children that share a row or a column

- **A child whose least size is a fraction can be drawn smaller than that** when its row runs short.
- **A `VStack` given no alignment draws a button or a badge at its own width in a terminal, and a host stretches it to the width of the column.** Such a stack sends no alignment, so the host lays the column out by its own default. `VStack(alignment: .leading)` sends one, and both draw it alike.
- **A row that wraps and gets only part of a line's height cuts a bordered child without its bottom edge.**
- **A child whose greatest size is a fraction can be drawn smaller than that and leave a gap** when it also has a fractional `basis`, or when a container around it grows past its own length: the limit is then a fraction of the share, not of the row.

## Checks

- **`siblings-disjoint` can report a `ForEach` that overlaps nothing** when the list is in a view of its own, or has a modifier such as `bold()`, and stands on several lines of a wrapping row. The rule then compares the box around the list, not its elements.

## Content that is turned off

- **Tables and some other views inside `disabled()` stop answering but are not drawn grey.**

## Tones and roles

- **A `Toast` with the neutral or user tone keeps the gray edge.** Both tones draw in `primary`, which has no colour of its own, and the toast reads that as no tone, so its edge is drawn in `border`.
- **In an underlined `TabBar`, a label run in the `primary` role draws in the tab's quiet style while the tab is not the current one.** It looks like the rest of the label; runs in other roles keep their colour.

## Toasts and windows

- **A toast can cover the last rows of an open `Overlay`**, such as its buttons, until it leaves or is pressed. The keys of what it covers still work.

## Scroll views

- **A scroll view that is built again while it is away from its end counts every line below it as new.** A program that moves its log to another screen, as a split that becomes two screens in a narrow terminal does, keeps the place in the log, but the pill then counts lines the person had seen. Moving to the end sets the count right.

## Images

- **A Tern host shows an `Image`'s label and not its picture.** The host is sent the label, and neither the pixels nor the size.

## Terminal modes

- **Adding or removing one mode of `TerminalApplicationConfiguration.modes` can turn the Kitty keyboard off.** It happens in a configuration that asks for it with `.kittyIfAvailable`: the set is read before the terminal is known, so it leaves that mode out, and writing the edited set back takes it as exact. Setting the protocol fields, such as `mouseTracking`, or replacing the set whole avoids it. Making `modes` read-only would fix it, and changes public API.
- **A reply about pictures that arrives in two parts can be read as typed keys.** It takes a pause of 25 ms right after its first two characters.
