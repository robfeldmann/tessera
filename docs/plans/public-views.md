---
type: plan
stage: proposed
created: 2026-12-25
order: 42
description: Make the 64 finished views public a group at a time, each group with its DocC pages, after merging `Text`, `ScrollView` and `SplitView` with their hidden twins, so that `@_spi(Kinds)` leaves the repository.
---

# Make the finished views public

Goal: a program that imports `Tessera` writes any of the 64 finished views with a plain import, and finds a page with a picture for each. `Text`, `ScrollView` and `SplitView` are each one type that does what its hidden twin did, and the twins are gone. The views arrive in 13 groups, one reviewed pull request each, in the order a first-time reader needs them. At the end no declaration and no import carries `@_spi(Kinds)`, the examples import only public names, and a committed listing of the public API shows every later change to it.

## Progress

- [ ] 1 The checks that hold the surface
  - [ ] 1.1 The listing of the public API
  - [ ] 1.2 Page coverage
  - [ ] 1.3 Hidden imports only shrink
- [ ] 2 One `Text`
- [ ] 3 One `ScrollView`
- [ ] 4 One `SplitView`
- [ ] 5 Names settled while they are hidden
- [ ] 8 One `HStack` and one `VStack` (before 6.2)
- [ ] 6 The groups
  - [ ] 6.1 Text
  - [ ] 6.2 Layout
  - [ ] 6.3 Scrolling and panes
  - [ ] 6.4 Buttons and choices
  - [ ] 6.5 Text entry
  - [ ] 6.6 Lists and menus
  - [ ] 6.7 Navigation
  - [ ] 6.8 Values
  - [ ] 6.9 Tables and trees
  - [ ] 6.10 Progress
  - [ ] 6.11 Documents
  - [ ] 6.12 Windows and notices
  - [ ] 6.13 Work
- [ ] 7 `@_spi(Kinds)` goes

Next: milestone 5 of [the kind layer](kind-layer.md) and the branch `docs/view-pictures` reach `main`; then slices 1 to 5 and 8 start side by side.

## Approach

Where it stands, at `9bb40fbc5`. The 64 kinds of [the kind table](../design/kinds.md) are drawn and implemented, and hidden: 498 lines of `Sources/` carry `@_spi(Kinds)`, on 242 types (65 views, about 40 styles, about 135 values), 50 view modifiers and 31 groups of `Wording`. 46 of the 104 files under `Examples/Sources` and 226 test files import them. Three public views have a hidden twin that does more: core `Text` and the kind `Text`, `ScrollView` and `Scroll`, `SplitView` and `Split`. The repository has no listing of its public API, and the page coverage check of the documentation tooling is not built.

Where it ends. One type per view, in `TesseraWidgets`, public with its styles, its values and its words; the engines under them `package` or internal. The description walk, the roles and the props do not change, so the emitter in `Sources/TesseraTern/Lowering/` sends the same wire names, and the decoder in `Examples/Sources/ReplayBench/Decoders/` builds the same views under their public names.

The three merges come first, because they change what `Text("x")` builds in every file without the hidden import and what a scroll view and a split draw, and a group's pages should be written against the merged type. A merged type stays public where it is public today (it has no page today either), and the members it takes from its twin stay `@_spi(Kinds)` members of it until its group opens them with their values.

Files that orient a newcomer: `Sources/TesseraCore/Views/Text.swift` and `Sources/TesseraWidgets/Text/{Text,TextLeaf}.swift`; `Sources/TesseraWidgets/ScrollView.swift` and `Layout/{Scroll,ScrollColumn,ScrollPane}.swift`; `Sources/TesseraWidgets/SplitView.swift` and `Layout/{Split,SplitPanes}.swift`; `Shared/{KindView,PropValue,CommonProps,NamedOptions,Spans}.swift`; `Sources/TesseraCore/Environment/Wording.swift`; `Layout/KindStack.swift` beside `Sources/TesseraLayout/{Stacks,Flex}.swift`. Pages, samples and pictures follow `docs/guides/writing-a-view-page.md` on `docs/view-pictures`: a page at `Sources/<Module>/<Module>.docc/Extensions/<View>.md`, its samples under `Snippets/<Module>/`, its pictures from `mise run docs:pictures`.

Patterns to follow: a rename through the language server, never by text; the description under Swift names and the emitter's table mapping them (kind-layer, 2026-12-07 0.11); a style named after its view. Patterns to avoid: a typealias or a deprecated alias for a name that was never public; a second public spelling of one thing; a page written before the names of its group are settled.

Non-goals: new views, among them the designs under `docs/design/widgets/` that have no type (callout, form, multi-picker, stepper, navigation split view); the 12 kinds the owner left out; `@_spi(Looks)`, which holds the looks still to be chosen and ends with kind-layer's last look decision; a version tag.

## Contract

1. One rule decides what becomes public: a type or modifier is public when a program has to write it to build a public view, to set what it shows, to style it, or to change its words. That covers a view's values (`Spacing`, `Tone`, `IconName`, `Spans`, `Extent`, `TableColumn`), its style and `…Style(_:)` modifier, its group of `Wording`, and the common modifiers (`tone`, `hidden`, `grow`, `shrink`, `basis`, `frame`, `help`, `accessibilityLabel`, `link`, `role`, `mark`). Everything a program never writes stays `package` or internal: `KindView`, `InteractiveKind`, `DescribedView`, `StatefulView`, `StyledView`, `PropValue`, `NamedOption`, `KindProp`, `KindStack`, the engines of the three merged views, `Spacing.cells(along:)`, and every drawing helper.
2. A name the wire alone needs is not public. `SplitDir` gives way to `Axis`, `Truncation` to `TruncationMode`, `ScrollBar` to `scrollIndicators(_:)`; the description says the Swift name and the emitter's table maps it.
3. A view goes public only in its group's pull request, with its page, its samples and its pictures, and with its line in the API listing. A type one group needs from a later group moves into the earlier pull request, which says so.
4. File ownership while groups run side by side: a group edits the files of its views, its styles, its value file, its own lines of `Wording.swift`, its pages and its samples. The API listing and the list of hidden imports are regenerated after a rebase, never merged by hand. Groups land one at a time.
5. No pull request re-pins a snapshot it did not mean to change: a group changes no drawing, and a merge slice lists the snapshots it re-recorded and why.

## Slices

Slices 1 to 5 and 8 are independent of each other and run side by side after milestone 5 is on `main`; 1.2 also needs `docs/view-pictures` there. Groups 6.1, 6.2 and 6.3 land in that order after slices 2 to 5, and 6.2 also waits for 8; 6.4 to 6.13 run side by side after 6.2. Slices 2, 3, 4 and 8 want a senior; 1 and 5 an engineer; in each group an engineer opens the API and cloud agents on Linux write the pages, one view each; 7 is mechanical.

### 1 The checks that hold the surface

#### 1.1 The listing of the public API

Delivers: `scripts/public-api.py` and `mise run quality:api` write `api/<Module>.txt` for the five modules `Tessera` exports, one line for each public declaration, sorted, from the symbol graphs the documentation build already makes; hidden declarations are left out. The check fails when a listing differs from the build, and when one top-level name is public in two of the modules. Verify: `mise run quality:api` passes on `main`; making one hidden type public and running it again fails with that type's line; the listing names `Alignment` once.

#### 1.2 Page coverage

Delivers: the documentation lint fails for a public view (a public type that conforms to `View`) with no page under `<Module>.docc/Extensions/`, read from the same symbol graphs, less the names in `scripts/pages-exempt.txt`, each with its reason; the list starts with the views that are public without a page today, `Text`, `ScrollView` and `SplitView` among them, and only shrinks. Verify: `mise run docs:lint` passes; deleting `HStack.md` fails it by name.

#### 1.3 Hidden imports only shrink

Delivers: `scripts/check-target-imports.py` fails for a file under `Examples/` or `Snippets/` that imports with `@_spi(Kinds)` and is not in `scripts/spi-importers.txt`, and for a listed file that no longer does. Verify: the check passes with the 46 files listed; adding the import to `Examples/Sources/HelloTessera` fails it.

### 2 One `Text`

Delivers: `Text` is one public leaf in `TesseraWidgets`. The kind takes `TextLeaf`'s drawing into itself, so a text is one node where the kind was two, and it describes as `text` with the props it has. Core's type stays in `TesseraCore` as the engine, renamed `TextRows` and `package`, unchanged in what it draws; `TesseraLayout`'s box title, the 117 uses inside `TesseraWidgets`, and the tests of the lower modules write `TextRows`. `Truncation` gives way to the public `TruncationMode`, and the emitter maps `head`, `middle` and `tail` to `start`, `middle` and `end`. `TextLeaf`'s two switches (`inheritsPrimary`, `isDrawn`) become internal properties for the kinds that set them (`Seg`, `KV`, `Spinner`, the bar shape).

```swift
/// Text a person reads, laid out in the cells it is offered: wrapped at words, cut with a
/// mark where it does not fit, in the theme's primary color unless a style says otherwise.
public struct Text: Equatable, LeafView {
  /// A text of `content` in `style`.
  public init(_ content: String, style: Style = Style())
  /// A text of styled runs.
  public init(_ spans: TextSpan...)
  public init(_ spans: [TextSpan])
  /// A text of anything that converts to runs: a string, a span, a list of spans, `Spans`.
  public init(_ text: some SpansConvertible)
  /// This text cut at its start, middle or end when it does not fit.
  public func truncationMode(_ mode: TruncationMode) -> Text
  /// This text on at most `limit` rows.
  public func lineLimit(_ limit: Int) -> Text
  /// This text broken at words, anywhere, or only at its own line ends.
  public func wrap(_ wrap: TextWrap) -> Text
  /// This text with lines no longer than `measure`.
  public func measure(_ measure: TextMeasure) -> Text
  /// How the runs that cite a source look, and whether the sources show.
  public func cite(_ look: TextCite) -> Text
  public func sources(_ show: Bool = true) -> Text
}
```

The initializers of core `Text` are public from this slice; every member that came from the kind stays hidden until 6.1. At call sites: `Text("x")` compiles everywhere it does today, and the qualified spellings `TesseraCore.Text` and `TesseraWidgets.Text` go. A site that built core `Text` now draws in the `primary` role, cuts at words, drops private-use characters outside a Nerd Font, and is a `text` node on a described surface where it was cells. The environment's `lineLimit(_:)` and `truncationMode(_:)` stay, as the default a text's own setting overrides. Cost: a text with no forms, no wrap and no measure hands its runs to `TextRows` unchanged, so it measures and draws as often as core `Text` did. Verify: the catalogue's goldens for `text` are unchanged and `swift test --filter TesseraTernTests` passes with no expected bytes edited; no test that counts measures or nodes counts more than before, and those that counted the kind's two nodes count one; the snapshots that changed are listed with the reason for each; `rg 'TesseraCore\.Text|TesseraWidgets\.Text'` finds nothing.

### 3 One `ScrollView`

Delivers: `ScrollView` is one public view that draws and behaves as `Scroll` does and keeps `ScrollView`'s axes; `Scroll` is gone. The port that moves the content becomes the internal engine `ScrollViewport`. A vertical scroll view describes as `scroll` with its content as the slot; one that also scrolls sideways adds the prop `axes`, which the emitter drops, as the wire scrolls rows only. `scrollIndicators(_:)` sets what `bar(_:)` set, and the description keeps the prop `bar`. Its style takes the name the names of the styles gives it.

```swift
/// A view that scrolls what it holds when that does not fit.
public struct ScrollView<Content: View>: View {
  /// A scroll view of `content` along `axes`, at `offset` when the program holds one.
  public init(
    _ axes: Axis.Set = .vertical, offset: Binding<TerminalPosition>? = nil,
    @ViewBuilder content: () -> Content)
  /// A scroll view whose children stand `spacing` apart.
  public init(
    _ axes: Axis.Set = .vertical, offset: Binding<TerminalPosition>? = nil,
    spacing: Spacing, @ViewBuilder content: () -> Content)
  /// This scroll view following its last row as children come in, until the user moves up.
  public func stick(_ stick: ScrollStick) -> ScrollView
  /// Whether it follows its last row now, read and written by the program.
  public func pinned(_ isPinned: Binding<Bool>) -> ScrollView
  /// What its counts are called, as in "4 more lines".
  public func noun(_ singular: String, plural: String) -> ScrollView
}
```

The first initializer is public from this slice; the rest stays hidden until 6.3. At call sites: `ScrollView { … }` compiles as it does, its children still flush one under the other, and now draws the kind's bar and fade from the environment's style. Cost: a scroll view is the engine and its content today; merged it adds the kind's fixed wrappers (the pin writer, the environment reader, the column and its rows), a constant per scroll view and none per row. State under the content keeps its identity across updates, and the offset lives where the kind keeps it. Verify: every test of `Scroll` and of `ScrollView` passes against the one type, among them "a move that changes only the offset measures nothing"; the goldens for `scroll` are unchanged and `swift test --filter TesseraTernTests` passes with no expected bytes edited; the snapshots of the 10 `ScrollView` call sites in `Examples/` are re-recorded and listed.

### 4 One `SplitView`

Delivers: `SplitView` is one public view over one layout; `Split` and today's `SplitView` layout are gone. `SplitPanes`' layout takes over what the old one alone did: a pane's least, ideal and greatest size in cells, a least size that follows the content, collapsed panes, stable pane ids, and focus that leaves a collapsing pane and returns. Every pane scrolls and every split draws by the environment's style, whichever initializer built it; its style is `SplitViewStyle`. `Axis` replaces `SplitDir`, and the emitter maps `horizontal` and `vertical` to `row` and `col`.

```swift
/// Panes side by side or stacked, with dividers the user drags.
public struct SplitView<Content: View>: View {
  /// A split of the panes `content` along `axis`, starting with the shares `sizes`.
  public init(_ axis: Axis? = nil, sizes: [Double] = [], @ViewBuilder content: () -> Content)
  /// A split whose dividers write the panes' shares to `sizes` as they move.
  public init(_ axis: Axis? = nil, sizes: Binding<[Double]>, @ViewBuilder content: () -> Content)
  /// A split whose panes the program holds: their sizes in cells, and which are collapsed.
  public init(
    axis: Binding<Axis> = .constant(.horizontal), panes: Binding<[SplitViewPane]>,
    @ViewBuilder content: () -> Content)
  /// This split's height, and the least size of every pane or of each.
  public func height(_ height: Extent) -> SplitView
  public func minimum(_ minimum: Extent) -> SplitView
  public func minimums(_ minimums: [Extent?]) -> SplitView
  /// This split drawn inside the ring of the view around it.
  public func inset(_ inset: Bool = true) -> SplitView
  /// The divider drawn as active, for a program that moves it itself.
  public func active(_ handle: Int?) -> SplitView
  /// An action that runs with the panes' shares when a divider moves.
  public func onChange(_ action: @escaping ([Double]) -> Void) -> SplitView
}
```

The initializer over `panes` is public from this slice; the rest stays hidden until 6.3. At call sites: `SplitView(axis:panes:)` compiles as it does and now draws the `automatic` style, a ring with a line between two panes, where it drew a bare divider, and its panes scroll where they were cut. It describes as `split` with its shares where it was cells. Cost: one layout pass as today; each pane gains the pane box and scroll view the kind already had. Verify: the tests of `SplitView` (collapse, focus after a collapse, a least size from the content, joined dividers) and of `Split` pass against the one type; the goldens for `split` are unchanged and `swift test --filter TesseraTernTests` passes with no expected bytes edited; the three `SplitView` call sites in `Examples/` are re-recorded and listed.

### 5 Names settled while they are hidden

Delivers: the settled names, before any page uses them: the kinds' `Alignment` under its new name, `Spacer(_ size: Spacing)` for a fixed blank along its stack's axis in place of `SpacerView` (it describes as `spacerView`, so the wire keeps `spacer` with its size), and full names for the abbreviated types (`Kbd`, `KV`, `Md`, `Otp`, `Seg`, `Nav`, `Doc`, `Act`), each with its role unchanged, as `Toggle` kept `switch`. The pull request lists every final name for the owner. `Nav` does not become `NavigationBar`, which on Apple's platforms is the bar with the title and the back button. Scale tokens such as `.sm` and `.md` stay. The slice also reads the 135 value types once for names only the wire explains (`ScrollStick` with its one case, `MenuAlign`, `KVLayout`, `ChartCol`, `SegSide`, `TextOrNumber`, `IconAct`, `Pick`) and lists them for the owner in its pull request, renaming none on its own. It touches no file of slices 2 to 4. Verify: `mise run quality:kinds` and the catalogue's goldens pass unchanged; `swift test --filter TesseraTernTests` passes with no expected bytes edited; `Alignment.center` compiles unqualified in a file that imports `Tessera` with the hidden names.

### 6 The groups

Each group delivers the same four things. Its views, their styles and style modifiers, the values their initializers and modifiers take, and their groups of `Wording` lose `@_spi(Kinds)`. Each view gets its page, written from its page in the design catalogue, whose durable content moves into it (kind-layer, slice 6.3), with samples under `Snippets/TesseraWidgets/` and pictures. The module's landing page lists the group under a heading of its own. The files under `Examples/` that then need no hidden name drop the import and leave `scripts/spi-importers.txt`. Verify, for every group: `mise run quality:api` shows exactly the group's names as new; `mise run docs:lint` passes with none of the group's views exempt; `mise run docs:pictures --check` passes; no snapshot changed.

A view with keys needs samples that press them, which the documentation tooling lacks today (its review, finding 8); groups 6.4 to 6.7 wait for that or show each state from its props.

#### 6.1 Text

`Text`, `Icon`, `Kbd`, `Badge`. With them the values every later group writes: `Spans`, `SpansConvertible`, the forms of `TextSpan` (icon, key, mark, path), `SpanToken`, `SpanEffect`, `Tone`, `IconName`, `AppIcon`, `TextWrap`, `TextMeasure`, `TextCite`, and the modifiers `tone`, `help`, `link`, `accessibilityLabel`, `hidden`, `role`, `mark`. `Text` leaves the exempt list.

#### 6.2 Layout

`HStack` and `VStack` with the members slice 8 left hidden, the fixed spacer, `Rule`, `Section`, `Card`, `Empty`. With them `Spacing`, the kinds' alignment, `Justification`, `Extent`, `Basis`, `WorkStatus`, and the modifiers `grow`, `shrink`, `basis`, `frame`.

#### 6.3 Scrolling and panes

`ScrollView`, `SplitView`, with their styles and the members slices 3 and 4 left hidden. Both leave the exempt list.

#### 6.4 Buttons and choices

`Button`, `Buttons`, `Toggle`, `Picker`, `Slider`. With them `ControlSize`, `ButtonRole`, `Act`, `Disabling`, `ButtonPressArea`.

#### 6.5 Text entry

`Input`, `Field`, `Editor`, `Otp`, `CalendarView`, `DateView`.

#### 6.6 Lists and menus

`List`, `Item`, `Menu`, `Menubar`, `PickerSheet`. With them `RowActivation`, `Chip`, `IconAct`.

#### 6.7 Navigation

`Nav`, `Tabs`, `Breadcrumb`, `Pager`, `Carousel`.

#### 6.8 Values

`KV`, `Stats`, `Avatar`, `Avatars`, `Image`, `Attachment`. With them `Picture` and the `pictures(_:)` modifier.

#### 6.9 Tables and trees

`Table`, `Tree`, `JSON`. With them `JSONValue`.

#### 6.10 Progress

`Spinner`, `ProgressView`, `Meter`, `Elapsed`, `Rate`, `Skeleton`, `Shimmer`, `Chart`. With them `Thresholds` and `MeterPart`.

#### 6.11 Documents

`Md`, `Code`, `Diff`, `Doc`, `ANSIText`. With them `SyntaxHighlighter` and its tokens. The guide [Highlighting code](../guides/highlighting-code.md) moves into the DocC catalog with them, without its note on `@_spi(Kinds)`.

#### 6.12 Windows and notices

`Overlay`, `Toast`, `Status`, `Seg`, and `Confirm`, which is no kind: it is built from `Status`, the dashboard uses it, and its design is `docs/design/widgets/confirm.md`. Whether it goes public with this group is the owner's (owner to weigh); this plan assumes it does.

#### 6.13 Work

`Checklist`, `Message`, `Questions`, `Stacktrace`.

### 7 `@_spi(Kinds)` goes

Delivers: no declaration and no import in the repository carries `@_spi(Kinds)`. A view the owner held back from its group is `package`, and its page of the catalogue moves from `Examples/` into the tests. The 226 test files and `Sources/TesseraTern/Lowering.swift` and `Sources/TesseraHarness/ApplicationRegistry.swift` drop the import; `scripts/spi-importers.txt` and the exempt entries of slice 1.2 that this plan added are deleted, and the import check forbids the attribute outright. The guides that tell a contributor to hide a new kind (`docs/guides/adding-a-kind.md`, `adding-a-catalogue-page.md`, `docs/design/guide.md`) say instead that a new view is `package` until its group. Kind-layer's Acceptance line "every kind … is a public view in `TesseraWidgets`" is ticked with this slice's commit. Verify: `rg '_spi\(Kinds\)' Sources Examples Tests Snippets` finds nothing; `mise run ci:gate` passes.

### 8 One `HStack` and one `VStack`

Delivers: `HStack` and `VStack` do what `Row` and `Col` do (named gaps, `justify`, `wrap`, children that grow), and `Row` and `Col` are gone. They describe as `row` and `col` with the props those have, so the wire does not change. The slice first settles, with evidence, whether one layout answers both sets of rules or the arguments choose between two (Discoveries), and whether `Flex` still has a job. Members taken from `Row` and `Col` stay hidden until 6.2. A row that shrinks no longer breaks a word that would fit on a line of its own (Discoveries). Verify: every test of both pairs passes against the one type; `swift test --filter TesseraTernTests` passes with no expected bytes edited; each screen that shifts is listed with its rule in the pull request, for the owner to look at.

## Acceptance

- [ ] A file that imports only `Tessera` builds each of the 64 views, and `Text`, `ScrollView` and `SplitView` each name one type.
- [ ] `rg '_spi\(Kinds\)'` finds nothing under `Sources`, `Examples`, `Tests` and `Snippets`.
- [ ] Every public view has a page with at least one picture, and the exempt list holds no view of this plan.
- [ ] `api/<Module>.txt` matches the build, and no top-level name is public in two modules.
- [ ] The emitter's tests (`Tests/TesseraTernTests`, among them `CatalogueTests` and `ReplayRoundTripTests`) pass with the expected bytes they had on `main` before slice 2.
- [ ] Every snapshot that changed is named in the slice that changed it, with the reason.

## Decisions

- 2026-12-25 A view that has been through its milestone and whose merge to `main` the owner approved becomes public under one type. Views become public a group at a time, each group with its DocC pages. `Text`, `ScrollView` and `SplitView` keep their names and take what `Text` of `TesseraWidgets`, `Scroll` and `Split` do, and those go. Renames may follow: the first tag is 0.x, with deprecations. (owner)
- 2026-12-25 Rows and columns have one type each: `HStack` and `VStack` take in what `Row` and `Col` do, and those go. This replaces the decision of 2026-12-07 to keep both pairs. (owner)
- 2026-12-25 A gap of a fixed size is `Spacer(.md)`, along its stack's axis, and `SpacerView` goes. This replaces the rename of 2026-12-07; the page of `Spacer` explains both forms. (owner)
- 2026-12-25 Views with abbreviated names get full names before they become public; what is sent to a host keeps its names. (owner)
- 2026-12-25 Tessera's API is not shaped by a host's vocabulary, Tern's or Rex's: a host's names are translated on the way out. (owner)
- 2026-12-25 The public `Text` lives in `TesseraWidgets` and core's type becomes the `package` engine `TextRows`, because the kind's drawing needs the icon and key tables of `TesseraWidgets`, and 117 uses inside it rely on core's type drawing its runs as written. The alternative was one type in `TesseraCore`, which moves about 1,300 lines of glyph tables down and still needs the engine apart from the view. `TesseraCore` alone then has no text view; it is no product of its own. (plan author)
- 2026-12-25 Each merged view has one drawing and one layout whichever initializer built it, because a type that looks different by initializer is two types under one name. The alternative for `SplitView` was to keep the old layout behind the pane initializer. (plan author)
- 2026-12-25 Renames happen while the names are hidden, in slice 5, and no alias is left, because no program outside the repository can have used them. (plan author)
- 2026-12-25 A merged type's new members stay hidden until its group, so that no value type becomes public without its page and its listing line. (plan author)
- 2026-12-25 The repository gets a committed listing of its public API, checked in the gate, because 13 pull requests each change the surface and the listing's diff is what the owner approves. The alternative was `swift-api-digester` against a tag, which needs a tag. (plan author)
- 2026-12-25 The groups follow what a reader builds first (text, layout, scrolling, controls) and not the milestones or the folders of `TesseraWidgets`, and none holds more than eight views. (plan author)
- 2026-12-25 A sideways `ScrollView` describes as `scroll` with an `axes` prop the emitter drops; `TruncationMode.clip`, which the wire lacks, is sent as `end`. Both go into the emitter's table of differences. (plan author)
- 2026-12-25 The kinds' `Alignment` becomes `ItemAlignment`, since the layout has a type of that name and a program that imports `Tessera` could not write `Alignment.center`. The alternatives fold it into `FlexAlignment`, which gains two cases `Flex` does not lay out, or leave both and qualify. (owner to weigh)
- 2026-12-25 The merged views' styles are `ScrollViewStyle` and `SplitViewStyle`, named after their views as every other style is. The alternative keeps `ScrollStyle` and `SplitStyle`. (owner to weigh)
- 2026-12-25 Every `Text` draws as the kind does: in the theme's `primary` role unless it has a style, cut at words, described as `text`. The alternative draws as the core `Text` did unless a property of the kind is set, which gives one type two behaviours; the cost is a reviewed new record of the demos' snapshots. (owner to weigh)
- 2026-12-25 `Confirm` becomes public with the windows and notices. The alternative keeps it for the package. (owner to weigh)

## Discoveries

- `Row` and `Col` do not lay out through the stacks or `Flex`. Their body is `KindStack` (`Sources/TesseraWidgets/Layout/KindStack.swift`, 983 lines) over a private layout with the reference's rules, by the two decisions of 2026-12-08 that came after the owner's of 2026-12-07; `HStack` and `VStack` use `_LinearStackLayout` (`Stacks.swift`, 748 lines) and `Flex` uses `_FlexLayout` (`Flex.swift`, 900 lines). The three share `Axis` and `FlexAlignment` and no layout code. Uses: `Row` and `Col` 196 in `Examples/Sources` and 428 in `Tests`; `HStack` and `VStack` 137 and 944; `Flex` 7 and 46, and none in `TesseraWidgets`. They differ in behaviour too: a hidden child gets no gap in a `Row` and keeps its spacing in an `HStack`.
- A merge of the two pairs means one layout that answers both sets of rules: the stacks' sharing by priority and their spacing in cells, and the reference's `grow`, `shrink`, `basis`, `justify` and wrapping lines. Either `KindStack` learns the stacks' rules and 1,081 call sites move onto it, or both layouts stay behind one type and the arguments choose between them. [INFERENCE] one to two weeks for a senior, and a re-record of most layout snapshots.
- A `Row` too narrow for its texts breaks words between letters: at 24 columns `Row { Text("13 active days · longest streak 13 days"); Text("Less") }` draws `Less` as `Le` over `ss`. A row shrinks its children in proportion to their size, and a child's least width is what it takes when offered none, which for a `Text` lets it wrap anywhere. CSS stops at the longest word. Recorded sessions show it at 40 columns.
- `SpacerView` and `Spacer` share nothing: `SpacerView` is an empty view in a frame of no width and a named number of rows, whatever stack it is in (`Layout/SpacerView.swift`), and `Spacer` is a flexible leaf (`Stacks.swift:619`). `SpacerView` has 6 uses in `Examples/Sources`.
- The wire decoder is an example (`Examples/Sources/ReplayBench/Decoders/`, 22 files that import the hidden names), so every value the wire can carry needs a public Swift spelling before the examples can import only public names.
- Two spellings of one thing are already in the tree: `Truncation` beside the public `TruncationMode`, `SplitDir` beside `Axis`, `bar(_:)` beside `scrollIndicators(_:)`, and two types named `Alignment`.
- No kind's name is a top-level name of Foundation [INFERENCE]: 12 example files import Foundation beside the hidden names and build. The names shared with SwiftUI (`Text`, `Image`, `List`, `Section`, `Button`, `Toggle`, `Picker`, `Slider`, `Menu`, `Table`, `ProgressView`, `ControlSize`, `ButtonRole`, `ButtonStyle`, `ToggleStyle`, `PickerStyle`) are shared on purpose (kind-layer, 2026-12-25), and a file that imports both qualifies them.
- In a monochrome theme the `primary` role is the empty style (`StyleRoles.swift:457`), so the `primary` default of `Text` changes no cell there; in a color theme it is the theme's text color [INFERENCE].
- `scripts/`, `mise-tasks/`, `hk.pkl` and `.github/` hold no API listing, digest or symbol-graph check. The page coverage check is named in the review of the documentation tooling and not built; its prototype found 12 public views without a page.

## Outcome

Not yet written.
