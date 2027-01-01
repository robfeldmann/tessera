# Tessera specifics

How the [`tui-design` skill](SKILL.md) maps onto Tessera's catalog, roles, and commands, and how Tessera's demos use it.

## The dialect and the roles

- Wireframes and styled grids follow [Wireframe conventions](../../../docs/design.md#wireframe-conventions) and [Styled grids](../../../docs/design.md#styled-grids); callouts and region names follow the same page. Validate a sketch kept in a file with `scripts/check-wireframes.py PATH`.
- Roles come from [tokens.md, Roles](../../../docs/design/tokens.md#roles): `primary` for content, `secondary` for receding text (captions, key-row keys bold and descriptions), `border` for structural lines, `focus` (bold default foreground, never a fill; [Focus](../../../docs/design/tokens.md#focus) adds the heavy ring and the `❯` cursor), one `accent`, the tones `info`, `success`, `warning`, and `error`, and [Selection](../../../docs/design/tokens.md#selection)'s `selection.fill` and `selection.bar`. There is no tone for waiting: a waiting, paused, or stale state is `secondary`. In the 16-colour `slots` tier and under `NO_COLOR`, `secondary` and `border` are dim, `accent` is bold under `NO_COLOR`, and the tones have no attribute there, so a sketch that only works in colour fails the [Colour](rules-layout.md#colour) rule.
- Tessera resolves no roles today, so a screen renders them with the attributes of that monochrome column: `primary` plain, `secondary` and `border` dim, `focus` bold, `selection.fill` reverse, and `accent` bold or, where bold already marks the subject, a glyph. A tone is its word. Key letters are underlined. The harness's grid goldens record those attributes (`dim`, `bold`), so compare a sketch's roles with a build's attributes through this mapping.
- Viewports are named in [tokens.md, Viewports](../../../docs/design/tokens.md#viewports): `desktop` is 80x24; `mobile` is 40 columns at the height the content needs (its natural height); `mobileScreen` is 40x16, for a screen that fills whatever height it is given. Sketch `mobile` first, at its natural height. The harness measures that height from the app's first state, before the app has seen its size, so a screen that adapts to its width should start in its narrow layout.
- A catalog component's look (KeyLegend, Box, TabView, Table, Callout, …) is in its doc under `docs/design/`, and a sketch uses that look rather than inventing one.
- What every screen can use today: `Text(_:style:)`, whose `Style` takes a foreground, a background, the attributes `bold`, `dim`, `italic`, `reverse`, and `strikethrough`, and an `underlineStyle` (`.single` for a key letter); `Divider`; `HStack`, `VStack`, `ZStack`, and `Spacer`; `frame` and `padding`; `ScrollView` and `SplitView`; `Button`, `Buttons`, `Toggle`, `Picker`, `Slider`, `Menu`, `MenuBar`, `TabBar`, `Breadcrumb`, `Pagination`, and `Carousel`, with `disabled(_:)` for any view; `List` with `Item` rows, which scrolls itself when it has more rows than its room; and `LeafView` for a view that draws its own cells. `Box`, the border styles, `KeyLegend`, `Card`, `Section`, `Rule`, and `Empty` are built, and so are the other view kinds [the kinds table](../../../docs/design/kinds.md) lists as `drawn` (`Table`, `Tree`, `Menu`, ...), in `TesseraWidgets`. A kind that is still `package` there is not one a program can write. The catalog's other components, among them `Callout`, are designed and not built: a page's `status` in [the index](../../../docs/design.md#index) says how far the page has got, not whether the component exists, so grep `Sources/` for its name before a sketch relies on it.

## Stand-ins

A design sometimes needs a number or a component Tessera cannot give: no view can report the size it was given, and some of the catalog's components are not built. A screen may then use a stand-in, in this form only:

- One small view, named for what it stands in for, with a comment naming the library piece that replaces it.
- It uses only public API. A measuring stand-in is a `LeafView` that renders the size it was offered (the cells the layout gave it); it never computes what the layout should give, because re-implementing the library's arithmetic would show the screen's arithmetic instead of the library's.
- A key row is never a stand-in: it is a `KeyLegend`, which lists what `keyBinding` declares.
- The sketch and the pull request list each stand-in as the first thing to delete when the real piece lands.

Anything larger, or anything that hides a library defect, is a workaround, not a stand-in: the library gets the fix. A design that would need a stand-in for a whole component is too large for what Tessera draws today; choose one that needs less.

## Demos are showcases

A demo is an `Application` in `Examples/Sources/DemoSupport` that conforms to `Demo` (the [`tessera-contributing` skill](../tessera-contributing/SKILL.md#add-a-demo) says how to add one). It is one screen that shows a view at its best to someone evaluating Tessera. It is beautiful before any key is pressed, and it shows live as many of the view's features, styles, and settings as fit without clutter. Related views may share a demo. A demo is not a whole application, which takes the eye off the view, and not a specimen sheet, which shows every variant at once with nothing they serve; the catalogue holds every state of every kind.

[`split`](../../../Examples/Sources/DemoSupport/SplitDemo.swift) is the pattern: `mise run dev:shot split desktop`. The rules of the skill hold for a demo as they do for any screen, with these on top:

1. **The view fills the screen.** One row above it holds the settings and one below it the keys. There is no title, no settings page, no saved state, and no readout for a test.
2. **One small, real subject.** Its content visibly changes when the view does: a wider pane shows another column, a narrower one a shorter name. Abstract content (`A B C`, rows of dots, `Item 0`) shows nothing.
3. **Settings are in the head,** each as its key, its name, and its choices with the current one marked. A narrow screen shows the current choice of every setting alone. A setting that cannot change anything at a size is left out there, with its key, and comes back when there is room. A setting takes no focus, so `Tab` stays with the view.
4. **One letter steps each setting** and wraps around. It is a letter the view does not take itself in any state: a split's divider takes `h`, `j`, `k`, and `l`. A key both take must mean the same to both.
5. **A setting changes only what it names.** A new style keeps the sizes, the selection, and the focus someone set, so the styles can be compared.
6. **Nothing needs an arrow or a function key,** which a tablet's keyboard may not have. Arrows can do the same as a letter or a sign. `=` puts back what was changed, and `q` quits.
7. **The key row is a `KeyLegend`,** most important key first, and it is true in every state and at every width: a key it lists works now, and the way to the next focus and out of the demo stay when it gets narrow.
8. **Focus is visible** where the view takes it, also without color, on the first screen and after every key.
9. **It holds at 40x12 and in the height above a tablet's keyboard** (100x14). Whole things drop as rows run out, least important first. The view, a line of its content in each part, and the keys stay.
10. **It uses only what the library provides,** and draws around no defect: the library gets the fix.

A demo that needs more than about 450 lines shows too much. Leave out the feature that costs the most and says the least.

What the view does with space shows on its own parts, as [Draw what is invisible](rules-layout.md#draw-what-is-invisible) asks, and a number is there only where the drawing cannot say it.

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
