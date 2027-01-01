# Tessera specifics

How the [`tui-design` skill](SKILL.md) maps onto Tessera's catalog, roles, and commands, and how Tessera's demos use it.

## The dialect and the roles

- Wireframes and styled grids follow [Wireframe conventions](../../../docs/design.md#wireframe-conventions) and [Styled grids](../../../docs/design.md#styled-grids); callouts and region names follow the same page. Validate a sketch kept in a file with `scripts/check-wireframes.py PATH`.
- Roles come from [tokens.md, Roles](../../../docs/design/tokens.md#roles): `primary` for content, `secondary` for receding text (captions, key-row keys bold and descriptions), `border` for structural lines, `focus` (bold default foreground, never a fill; [Focus](../../../docs/design/tokens.md#focus) adds the heavy ring and the `❯` cursor), one `accent`, the tones `info`, `success`, `warning`, and `error`, and [Selection](../../../docs/design/tokens.md#selection)'s `selection.fill` and `selection.bar`. There is no tone for waiting: a waiting, paused, or stale state is `secondary`. In the 16-colour `slots` tier and under `NO_COLOR`, `secondary` and `border` are dim, `accent` is bold under `NO_COLOR`, and the tones have no attribute there, so a sketch that only works in colour fails the [Colour](rules-layout.md#colour) rule.
- Tessera resolves no roles today, so a screen renders them with the attributes of that monochrome column: `primary` plain, `secondary` and `border` dim, `focus` bold, `selection.fill` reverse, and `accent` bold or, where bold already marks the subject, a glyph. A tone is its word. Key letters are underlined. The harness's grid goldens record those attributes (`dim`, `bold`), so compare a sketch's roles with a build's attributes through this mapping.
- Viewports are named in [tokens.md, Viewports](../../../docs/design/tokens.md#viewports): `desktop` is 80x24; `mobile` is 40 columns at the height the content needs (its natural height); `mobileScreen` is 40x16, for a screen that fills whatever height it is given. Sketch `mobile` first, at its natural height. The harness measures that height from the app's first state, before the app has seen its size, so a screen that adapts to its width should start in its narrow layout.
- A catalog component's look (KeyLegend, Box, TabView, Table, Callout, …) is in its doc under `docs/design/`, and a sketch uses that look rather than inventing one.
- What every screen can use today: `Text(_:style:)`, whose `Style` takes a foreground, a background, the attributes `bold`, `dim`, `italic`, `reverse`, and `strikethrough`, and an `underlineStyle` (`.single` for a key letter); `Divider`; `HStack`, `VStack`, `ZStack`, and `Spacer`; `frame` and `padding`; `ScrollView` and `SplitView`; and `LeafView` for a view that draws its own cells. `Box`, the border styles, `KeyLegend`, `Card`, `Section`, `Rule`, and `Empty` are built, and so are the other view kinds [the kinds table](../../../docs/design/kinds.md) lists as `drawn` (`Table`, `Tree`, `TabBar`, ...), behind `@_spi(Kinds)` in `TesseraWidgets`. The catalog's other components, among them `Callout`, are designed and not built: a page's `status` in [the index](../../../docs/design.md#index) says how far the page has got, not whether the component exists, so grep `Sources/` for its name before a sketch relies on it.

## Stand-ins

A design sometimes needs a number or a component Tessera cannot give: no view can report the size it was given, and some of the catalog's components are not built. A screen may then use a stand-in, in this form only:

- One small view, named for what it stands in for, with a comment naming the library piece that replaces it.
- It uses only public API. A measuring stand-in is a `LeafView` that renders the size it was offered (the cells the layout gave it); it never computes what the layout should give, because re-implementing the library's arithmetic would show the screen's arithmetic instead of the library's.
- A key row in the KeyLegend look has exactly one stand-in for all of Tessera's demos: a single shared view or function in `Examples/Sources/DemoSupport` that every demo calls with its entries and their priorities, with KeyLegend's drop-by-priority rule written once inside it, so that KeyLegend replaces it in one place. A demo never draws its own key row or keeps its own copy of the rule; a demo that needs a key row and finds no shared one adds it there.
- The sketch and the pull request list each stand-in as the first thing to delete when the real piece lands.

Anything larger, or anything that hides a library defect, is a workaround, not a stand-in: the library gets the fix. A design that would need a stand-in for a whole component (tabs, a table) is too large for what Tessera draws today; choose an application that needs less.

## Demos are worked applications

A demo is an `Application` in `Examples/Sources/DemoSupport` that conforms to `Demo` (the [`tessera-contributing` skill](../tessera-contributing/SKILL.md) says how to add one). It applies every rule of the skill: a demo is a small, concrete application with a goal, a task someone is doing, that the component serves, not a specimen sheet of the component's variants. The component's behaviour then shows as what happens to the task: panes narrowing as a window shrinks, a tag moving when a list is reordered, a message box growing as it wraps. Invent the application first, then make the component the thing that decides how it looks and behaves, with real content throughout. Abstract content (`A B C`, rows of dots, `Item 0`) is the failure this rule exists to prevent.

The `Demo` contract says which of the component's styles and variants a demo covers; this skill says how they appear: as states of the application, reached through its controls. A demo's application is small, so it needs few of the page's parts: most demos are one view and a key row, with no head, headline numbers, or tabs.

Demos share one key row: every demo that shows its keys calls the single KeyLegend stand-in in `DemoSupport` described above, and none draws its own.

The component's own quantities still show, as [Draw what is invisible](rules-layout.md#draw-what-is-invisible) asks, but on the application's own parts. A demo of a row as an editor window, with each pane's measured width under it and what it asks for under that:

```wireframe 40x7 id=editor-window
Files       Editor              Docs
main.swift  struct Window: View # Row
App.swift     HStack {          Panes
README.md       Files()         share it
├── 11 ───┤ ├────── 19 ───────┤ ├─ 8 ──┤
width 11    grow 1              width 8
←→ window · ⇥ pane · -+ width · q quit
```

```text
── chars ──
Files       Editor              Docs
main.swift  struct Window: View # Row
App.swift     HStack {          Panes
README.md       Files()         share it
├── 11 ───┤ ├────── 19 ───────┤ ├─ 8 ──┤
width 11    grow 1              width 8
←→ window · ⇥ pane · -+ width · q quit
── style ──
DDDDD.......DDDDDD..............RRRR



BBBBNNBBBBB.BBBBBBBBNNBBBBBBBBB.BBBNBBBB
DDDDDDDD....DDDDDD..............VVVVVVV
KKDDDDDDDSSSKDDDDDSSSKKDDDDDDSSSKDDDDD
── legend ──
.  default
D  fg=secondary -- pane names and what each pane asks for
R  reverse -- the selected pane, whose width the keys change
V  fg=primary bold -- what the selected pane asks for
B  fg=border -- the run each pane got
N  fg=primary bold -- its width in cells
K  fg=secondary bold -- keys
S  fg=border -- separators
```

The window edge is the one control (`←` `→` change the width offered), `⇥` selects a pane, and `-` `+` change its length; `Editor`, the one that grows, takes what is left, so its 19 is 40 less the two fixed panes and the two gaps. At the extremes the sketch draws the window just wide enough for the two fixed panes, where `Editor` gets 0 cells and stays named, with its `0`, in a pane list beside the window ([The four states](rules-behaviour.md#the-four-states)), and a fixed pane wider than the window, cut where the window ends ([Viewport](rules-behaviour.md#viewport)'s exception). A measuring stand-in draws the width rows, and the key row comes from the shared KeyLegend stand-in in `DemoSupport`, like every demo's.

For a layout component, the sketch's numbers come from the catalog doc's rules (for example [stacks](../../../docs/design/primitives/stacks.md)), computed rather than eyeballed; they become the scenarios' `expect node … frame` values. When computing them is impractical, mark them approximate and read the exact frames from `tessera tree` once the demo builds.

## Sketching and reviewing a demo

Every slice that adds or changes a demo has a designer agent with this skill sketch it before it is written, at `mobile` and `desktop`, and review it once it is built. Record the sketch in the slice's pull request description, under `## Demo sketch`, and, when the slice records its evidence on the plan's Progress line, cite the sketch there too. Run the review on the built demo before the slice's critic review hands the pull request to the owner, and put its findings, fixed or listed, in the pull request. The owner glances at the sketch when available; in an unattended run the slice builds against the sketch, and the owner approves or redirects in pull request review.

## Reviewing with the `tessera` commands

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
- A picture: `tessera shot NAME SIZE --svg FILE` (`mise run dev:shot …`) writes the first screen as an SVG in a dark true-colour terminal's colours; for a state after input, give the scratch scenario a `term colors=true theme=dark` header and run it from its own directory: `cd /tmp/review && tessera run counter.scn --record --svg pictures` records the goldens and writes `/tmp/review/pictures/counter/before.svg` and `after-plus.svg`, one per `shot`. Convert one with `rsvg-convert -w 800 FILE -o FILE.png` to look at it (`resvg -w 800 FILE FILE.png` is the other converter; there is no `--png` option or mise task). Borders, caps, scroll marks, and shades are drawn as shapes on the cell grid, so they are exact in any converter; each word starts on its column, and the letters take whatever monospace font the converter finds (`rsvg-convert` ignores `textLength`, so a long word can drift a little, and `resvg` draws a box for a glyph its fonts lack, such as a braille spinner), so judge weight and colour from the picture, and alignment from the text shot. Use pictures for weight and colour, which text shots cannot show.
