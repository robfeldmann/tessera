---
type: guide
description: 'How a reference page gets its states in the kind catalogue: the page file, state names, gaps, goldens, the elements app, its scenario, and the checks'
---

# Adding a catalogue page

The kind catalogue holds named states of every kind: each state is one kind drawn with the sample data of swift-tsp's elements module for its reference page, so both projects show the same data. One list, `Catalogue.states` in `Examples/Sources/KindCatalogue/`, feeds everything that draws a state: each state is registered as the app `kinds/<kind>/<state>`, so `tessera shot`, scenarios, and `tessera check` reach it, and the same list feeds the goldens, the invariant checks, the coverage test, and the `elements` app. A page is filled by adding files only; no shared file changes.

The library's own package compiles these sources, as the target `_KindCatalogue`, so a state may use names that only that package can see. `Examples` takes them as a product of the same name, which is internal to this repository, and reaches the apps through `Catalogue.register(into:)`. A page's driven app, one that holds the values its kind edits, is registered in `DrivenApps.swift` beside the pages.

## Files

| File                                                              | Holds                                                                                        |
| ----------------------------------------------------------------- | -------------------------------------------------------------------------------------------- |
| `Examples/Sources/KindCatalogue/<Page>.swift`                     | `extension <Page>Page { static var states; static var gaps }`, and the views the states draw |
| `Examples/KindGoldens/<kind>/<state>/<width>.txt` and `.grid.txt` | each state's text and styled-grid goldens at 40, 80, and 120 columns, recorded               |
| `Examples/Scenarios/elements-<page>.scn` and `elements-<page>/`   | the page's scenario in the `elements` app and its shot goldens                               |

`<Page>` is the reference page as the kind pages' `page` field spells it (`Layout`, `Text`, `Data`, `Lists`, `Motion`, `Input`, `Chrome`, `Work`); `<page>` is the same in lowercase. The page's enum, `<Page>Page`, is already declared in `Catalogue.swift` with no states, and the `elements` app already shows it as an empty page.

## States

A page file is an extension of its page's enum:

```swift
import Tessera
@_spi(Kinds) import TesseraWidgets

extension LayoutPage {
  public static var states: [KindState] {
    [
      KindState("rule", "default") { rule() },
      KindState("split", "default", rows: 60) { split() },
    ]
  }

  public static var gaps: [KindGap] {
    [KindGap("card", "preview-chips", lacks: "the props `kind` and `expansion`")]
  }
}
```

- `KindState(kind, name)` takes the kind's wire name, as its kind page's `wire` field gives it, and the state's name. Its builder may hold several views; they stack from the top with no gap, as the nodes of a surface's main region do.
- `rows:` is for a state that fills any height it is offered (a growing split, a pane that takes its height): the state is drawn in that many rows at every width. Every other state is drawn at its natural height. A state that fills its height without `rows:` fails its golden test with a message saying so.
- List the states grouped by kind, in the order the reference page gives its kinds; the `elements` app shows them in that order.
- Copy the strings, numbers, and structure of the elements module (`scripts/elements/<page>.ts` in swift-tsp) and of the previews of every kind on the page. The previews are declared in swift-tsp's `Sources/TSPViews/Previews.swift`, `LayoutPreviews.swift`, and the other `*Previews.swift` files, and joined in `PreviewCatalogue.states`; go through that list for each kind of the page, since a kind's previews can sit in a file or group named for another page. The variants of `PreviewVariants.swift` are not catalogued. Write a span's style tokens with `span(_:_:)` in `Catalogue.swift`: `strong` bold, `em` italic, `muted` and `dim` dim.
- Event wiring the sample data sets (actions, key ids, handlers) is left out: a state is a picture.

## Names

A state's name is lowercase words joined by hyphens, unique among its kind's states.

- **An elements section** is named after the kind it demonstrates, the first kind word in its title. The state's name is the rest of the title, hyphenated, without `and <kind>`; a section that is only the kind's name is `default`. `card status` is `card/status`, `card` is `card/default`, `col and row` is `col/default`, `empty drop` is `empty/drop`.
- **A section with steps** (a `next` frame after the first) gives one state per frame: the first under the section's name, then `<name>-step-1`, `<name>-step-2`. `split drag` is `split/drag` and `split/drag-step-1`.
- **A section whose title names no kind** takes its whole title under the kind it demonstrates: `blank pane` is `empty/blank-pane`.
- **A preview**, a state of `PreviewCatalogue.states`, is `preview` for its default state, and `preview-<name>` for its others: `card/selected` is `card/preview-selected`.
- **A section whose name would be `preview`** is `preview-section`, so that it does not collide with the kind's default preview: `code preview` is `code/preview-section`.

## Gaps

When a kind lacks the prop or slot a section's sample data sets, leave the state out and list it in `gaps` as `KindGap(kind, name, lacks:)`, naming what the kind lacks. Never draw a state with the missing part quietly dropped: the gaps list is what tells the kind's owner what to add, and the coverage test fails when a state is both drawn and listed as a gap. A kind needs at least one state; a kind whose every section and preview is a gap gets a state named `minimal`, drawn from its first section's data with only the props the kind has.

Two states of a kind never draw the same view. When the reference tells two apart by something a state cannot show (a host setting, or where the node is placed), draw one and list the other as a gap that names what is missing.

## Goldens

```sh
cd Examples
TESSERA_RECORD_GOLDENS=1 swift test --only-use-versions-from-resolved-file --filter GoldenTests
swift test --only-use-versions-from-resolved-file --filter GoldenTests
```

The first run writes `Examples/KindGoldens/<kind>/<state>/<width>.txt` and `.grid.txt` for every state at 40, 80, and 120 columns; the second compares them, and must pass. Record twice and check that `git status` shows no change between the runs. Review the files as a set: open the `.txt` of each state at the three widths, and look for a state cut off, an empty one, or one wider than its width. The `.grid.txt` beside it is the same screen with a style letter per cell; review it when a style should differ. When a state is renamed or removed, delete its old directory under `Examples/KindGoldens/`; `GoldenFileTests` fails on any file there that belongs to no state and width. A later axis, such as a colour tier or ASCII glyphs, adds files named `<width>-<axis>` beside these, so today's names stay.

One state from the command line, with the natural height measured for you at 40 columns:

```sh
mise run dev:shot kinds/rule/default mobile
mise run dev:shot kinds/rule/default 80x<rows>   # <rows>: the line count of 80.txt
```

## The elements app

`mise run dev:launch elements` opens the app on the Layout page; `elements/<page>` opens it on another page. `[` and `]` switch pages, `ArrowDown` or `j` and `ArrowUp` or `k` bring the next or the previous state to the top, `Home` returns to the page's first state, and `q` quits. The states are drawn inert: they take no focus, key or click, so a live list or table among them never takes these keys.

The page's scenario, `Examples/Scenarios/elements-<page>.scn`, opens `elements/<page>`, checks the head row names the page, steps through a few states with `j`, and takes a `shot`. Its `check` names the rules that must hold, `siblings-disjoint` among them. Record its goldens with `mise run dev:run Examples/Scenarios/elements-<page>.scn --record`, then run it again without `--record`.

## Checks

```sh
swift build --package-path Examples --only-use-versions-from-resolved-file
cd Examples
swift test --only-use-versions-from-resolved-file --filter CoverageTests
swift test --only-use-versions-from-resolved-file --filter GoldenTests
swift test --only-use-versions-from-resolved-file --filter GoldenFileTests
swift run --only-use-versions-from-resolved-file tessera run --repeat 2 Scenarios/elements-<page>.scn
mise exec -- hk check <the files you added>
```

`CoverageTests` reads the kind table from the kind pages' frontmatter in `docs/design/kinds/` and fails when a kind has no state, when a state names a kind that is not on its page, when two states of a kind share a name, when a state or a gap is not lowercase words joined by hyphens, or when a state is also a gap. `GoldenTests` compares every state's goldens and runs every invariant rule of `tessera check` on it at each width, and fails on any error.
