---
type: plan
stage: active
created: 2026-12-25
order: 43
description: A program that imports Tessera can use all 64 finished views, and each has a documentation page with a picture.
---

# Every finished view is public

A program with a plain `import Tessera` writes any of the 64 finished views and finds a page with a picture for each. Today they are drawn and tested but hidden behind `@_spi(Kinds)`, and `Text`, `ScrollView`, `SplitView`, and the stacks each have a hidden twin that does more. The twins become one type, then the views open a group at a time.

## Steps

- [ ] Checks hold the public surface: an API listing, and hidden imports that only shrink
- [ ] One `Text`
- [ ] One `ScrollView`
- [ ] One `SplitView`
- [ ] One `HStack` and one `VStack`
- [ ] Every name is settled while the views are still hidden
- [ ] Text, layout, and scrolling are public
- [ ] Buttons, choices, and text entry are public
- [ ] Lists, menus, and navigation are public
- [ ] Values, tables, trees, and progress are public
- [ ] Documents, work, windows, and notices are public
- [ ] `@_spi(Kinds)` is gone from the repository

## Calls

- Every `Text` draws as the hidden one does: in the theme's `primary` role unless it has a style, and cut at words. The other way: only when one of the hidden one's settings is used, which gives one type two behaviors.
- The hidden `Alignment` becomes `ItemAlignment`, because the layout already has an `Alignment`. The other way: fold it into `FlexAlignment`, which gains two cases `Flex` does not lay out.
- Styles are named after their views: `ScrollViewStyle` and `SplitViewStyle`. The other way: keep `ScrollStyle` and `SplitStyle`.
- `Confirm`, a question with a yes and a no built from `Status`, becomes public with the notices. The other way: it stays inside the package.

## Done when

- A file that imports only `Tessera` builds each of the 64 views, and `Text`, `ScrollView`, and `SplitView` each name one type.
- `rg '_spi\(Kinds\)'` finds nothing under `Sources`, `Examples`, `Tests`, and `Snippets`.
- Every public view has a page with at least one picture, and `scripts/docs-coverage-exceptions.txt` holds no view of this plan.
- `api/<Module>.txt` matches the build, and no top-level name is public in two modules.
- The tests of what is sent to a host (`Tests/TesseraTernTests`, among them `CatalogueTests` and `ReplayRoundTripTests`) pass with the bytes they expected before the first merge of twins.

## Not doing

- New views, among them the designs without a type: callout, form, multi-picker, stepper, and navigation split view.
- The 12 kinds the owner left out on 2026-12-25.
- A typealias or a deprecated name for anything that was never public: no program outside the repository can have used it.
- `@_spi(Looks)`, which holds looks that are still to be chosen.
- The version tag, which belongs to the first beta.

## Approach

**What becomes public.** A type or a modifier is public when a program has to write it to build a public view, to set what it shows, to style it, or to change its words. That covers a view's values (`Spacing`, `Tone`, `IconName`, `Spans`, `Extent`, `TableColumn`), its style and style modifier, its group of `Wording`, and the common modifiers (`tone`, `hidden`, `grow`, `shrink`, `basis`, `frame`, `help`, `accessibilityLabel`, `link`, `role`, `mark`). What a program never writes stays `package` or internal: `KindView`, `InteractiveKind`, `DescribedView`, `StatefulView`, `StyledView`, `PropValue`, `NamedOption`, `KindProp`, `KindStack`, the engines under the merged views, `Spacing.cells(along:)`, and every drawing helper.

**Names sent to a host stay out of the API.** `SplitDir` gives way to `Axis`, `Truncation` to `TruncationMode`, and `ScrollBar` to `scrollIndicators(_:)`. The description uses Swift names, and the table in `Sources/TesseraTern/Lowering/` maps them, so nothing sent changes. The decoder in `Examples/Sources/ReplayBench/Decoders/` builds the same views under their public names, so every value that can be sent needs a public Swift spelling.

**Twins merge first,** because merging changes what `Text("x")` builds and what a scroll view and a split draw, and pages should describe the merged type. A merged type stays public where it is public today. What it takes from its twin stays hidden until its group opens.

**Order.** The checks, the four merges, and the names are independent and can run side by side; the names touch no file of the merges. The first group waits for all of them, and its three parts land in the order text, layout, scrolling. The groups after it run side by side and land one at a time.

**Rules for each pull request.** The API listing and the list of hidden imports are regenerated after a rebase, never merged by hand. A group changes no drawing and so no snapshot. A merge of twins lists every snapshot it recorded again, with the reason. Rename through the language server, never by text.

A newcomer opens `Sources/TesseraCore/Views/Text.swift`, `Sources/TesseraWidgets/Text/{Text,TextLeaf}.swift`, `Sources/TesseraWidgets/ScrollView.swift`, `Sources/TesseraWidgets/SplitView.swift`, `Sources/TesseraWidgets/Layout/`, `Sources/TesseraWidgets/Shared/{KindView,PropValue,CommonProps,NamedOptions,Spans}.swift`, and `Sources/TesseraLayout/{Stacks,Flex}.swift`. Pages follow [Writing a view page](../guides/writing-a-view-page.md).

## Step notes

### Checks hold the public surface: an API listing, and hidden imports that only shrink

- **API listing.** `scripts/public-api.py` and `mise run quality:api` write `api/<Module>.txt` for the five modules `Tessera` exports: one sorted line for each public declaration, read from the symbol graphs the documentation build already makes. It fails when a listing differs from the build and when a top-level name is public in two modules. `swift-api-digester` was refused because it compares against a tag. Check: making one hidden type public fails with that type's line; the listing names `Alignment` once.
- **Page coverage** exists: the documentation lint runs `scripts/check-docs-coverage.py`, and `scripts/docs-coverage-exceptions.txt` lists the views without a page. Each group deletes its lines there.
- **Hidden imports.** `scripts/check-target-imports.py` fails for a file under `Examples/` or `Snippets/` that imports with `@_spi(Kinds)` and is not in `scripts/spi-importers.txt`, and for a listed file that no longer does. Check: adding the import to `Examples/Sources/HelloTessera` fails.

### One `Text`

`Text` is one public leaf in `TesseraWidgets`, described as `text` with the props it has now. It takes `TextLeaf`'s drawing into itself, so a text is one node where it was two. Core's type stays in `TesseraCore` as the `package` engine `TextRows`, with its drawing unchanged; box titles, the 117 uses inside `TesseraWidgets`, and the lower modules' tests write `TextRows`. One type in `TesseraCore` was refused: it moves about 1,300 lines of glyph tables down and still needs the engine apart from the view.

```swift
public struct Text: Equatable, LeafView {
  public init(_ content: String, style: Style = Style())
  public init(_ spans: TextSpan...)
  public init(_ spans: [TextSpan])
  public init(_ text: some SpansConvertible)
  public func truncationMode(_ mode: TruncationMode) -> Text
  public func lineLimit(_ limit: Int) -> Text
  public func wrap(_ wrap: TextWrap) -> Text
  public func measure(_ measure: TextMeasure) -> Text
  public func cite(_ look: TextCite) -> Text
  public func sources(_ show: Bool = true) -> Text
}
```

- The initializers core has today are public from this step; the rest waits for the text group.
- `TextLeaf`'s switches `inheritsPrimary` and `isDrawn` become internal, for `Seg`, `KV`, `Spinner`, and the bar.
- The environment's `lineLimit(_:)` and `truncationMode(_:)` stay as the default that a text's own setting overrides. `TruncationMode.clip`, which a host lacks, is sent as `end`.
- A text without forms, wrap, or measure hands its runs to `TextRows` unchanged, so it measures and draws as often as before. No test that counts measures or nodes counts more.
- In a theme without color `primary` is the empty style, so nothing should change there.
- Check: the catalogue's goldens for `text` are unchanged, and `rg 'TesseraCore\.Text|TesseraWidgets\.Text'` finds nothing.

### One `ScrollView`

`ScrollView` draws and behaves as `Scroll` does and keeps its axes; `Scroll` is gone, and the port that moves the content becomes the internal `ScrollViewport`. It is described as `scroll`; one that also scrolls sideways adds an `axes` prop, which is dropped before sending, since a host scrolls rows only. `scrollIndicators(_:)` sets what `bar(_:)` set, and the description keeps the prop `bar`.

```swift
public struct ScrollView<Content: View>: View {
  public init(_ axes: Axis.Set = .vertical, offset: Binding<TerminalPosition>? = nil, @ViewBuilder content: () -> Content)
  public init(_ axes: Axis.Set = .vertical, offset: Binding<TerminalPosition>? = nil, spacing: Spacing, @ViewBuilder content: () -> Content)
  public func stick(_ stick: ScrollStick) -> ScrollView
  public func pinned(_ isPinned: Binding<Bool>) -> ScrollView
  public func noun(_ singular: String, plural: String) -> ScrollView
}
```

The first initializer is public from this step. Existing calls compile, their children still flush one under the other, and they now draw the bar and the fade. The cost is a fixed number of wrappers for each scroll view and none for each row. State under the content keeps its identity. Check: every test of both types passes against the one, among them "a move that changes only the offset measures nothing"; the goldens for `scroll` are unchanged.

### One `SplitView`

`SplitView` is one view over one layout, `SplitPanes`, which takes over what the old one alone did: a pane's least, ideal, and greatest size in cells, a least size that follows the content, collapsed panes, stable pane ids, and focus that leaves a collapsing pane and returns. Every split draws by the environment's style whichever initializer built it, because a type that looks different by initializer is two types under one name.

```swift
public struct SplitView<Content: View>: View {
  public init(_ axis: Axis? = nil, sizes: [Double] = [], @ViewBuilder content: () -> Content)
  public init(_ axis: Axis? = nil, sizes: Binding<[Double]>, @ViewBuilder content: () -> Content)
  public init(axis: Binding<Axis> = .constant(.horizontal), panes: Binding<[SplitViewPane]>, @ViewBuilder content: () -> Content)
  public func height(_ height: Extent) -> SplitView
  public func minimum(_ minimum: Extent) -> SplitView
  public func minimums(_ minimums: [Extent?]) -> SplitView
  public func inset(_ inset: Bool = true) -> SplitView
  public func active(_ handle: Int?) -> SplitView
  public func onChange(_ action: @escaping ([Double]) -> Void) -> SplitView
}
```

The initializer over `panes` is public from this step; its calls now draw a ring with a line between panes, and panes scroll where they were cut. It is described as `split`, with `horizontal` and `vertical` sent as `row` and `col`. Check: the tests of both types pass against the one, and the goldens for `split` are unchanged.

### One `HStack` and one `VStack`

The stacks do what `Row` and `Col` do (named gaps, `justify`, `wrap`, children that grow), and `Row` and `Col` are gone. They are described as `row` and `col`.

First settle, with evidence, whether one layout answers both sets of rules or the arguments choose between two, and whether `Flex` still has a job. The three share `Axis` and `FlexAlignment` and no layout code: `KindStack` follows the reference's `grow`, `shrink`, `basis`, `justify`, and wrapping, while the stacks share space by priority. A hidden child also gets no gap in a `Row` and keeps its spacing in an `HStack`.

A row that shrinks must no longer break a word that would fit on a line of its own. Today `Row { Text("13 active days · longest streak 13 days"); Text("Less") }` at 24 columns draws `Le` over `ss`; CSS stops at the longest word. Settle here too the [known issue](../known-issues.md) of a greatest height applied twice in a `VStack`.

Check: every test of both pairs passes against the one type, and the pull request shows each screen that shifts, with its rule.

### Every name is settled while the views are still hidden

`Spacer(_ size: Spacing)` replaces `SpacerView`, and its page explains the fixed and the flexible form. The abbreviated types get full names: `Kbd`, `KV`, `Md`, `Otp`, `Seg`, `Nav`, `Doc`, and `Act`. `Nav` does not become `NavigationBar`, which on Apple's platforms is another thing. Sizes such as `.sm` and `.md` stay. Names shared with SwiftUI are shared on purpose.

The pull request lists every final name. It also lists, without renaming them, the values whose names only the host's vocabulary explains: `ScrollStick`, `MenuAlign`, `KVLayout`, `ChartCol`, `SegSide`, `TextOrNumber`, and `IconAct`. Check: `mise run quality:kinds` and the goldens pass unchanged, and `Alignment.center` compiles unqualified beside the hidden names.

`Icon(_:).tone(_:)` compiles and does nothing, because an icon draws in the current text colour. The owner chooses here: an icon takes a tone, or the modifier is refused on kinds that have none.

### Text, layout, and scrolling are public

What every group delivers, in a pull request for each part named here: its views, styles, values, and words lose `@_spi(Kinds)`; each view has a page, written from its design page, whose lasting content moves into it, with samples under `Snippets/TesseraWidgets/` and pictures; the module's landing page lists the group; and examples that need no hidden name drop the import. A type needed from a later group moves into the earlier pull request, which says so. Check: `mise run quality:api` shows exactly the group's names as new, `mise run docs:lint` passes with none of its views exempt, and `mise run docs:pictures --check` passes.

- Text: `Text`, `Icon`, `Kbd`, `Badge`, the forms of `TextSpan`, and the common modifiers.
- Layout: `HStack`, `VStack`, `Spacer`, `Rule`, `Section`, `Card`, `Empty`, and their sizes and alignments.
- Scrolling: `ScrollView` and `SplitView`.

### Buttons, choices, and text entry are public

Samples show a control in use by pressing its keys: `picture(..., after: ["key End"])`, as [Writing a view page](../guides/writing-a-view-page.md) describes. `CalendarView` and `DateView` wait for [the calendar's languages](calendar-languages.md), which change their public values; the rest of the group does not. The step is ticked when both are public.

- Buttons and choices: `Button`, `Buttons`, `Toggle`, `Picker`, `Slider`.
- Text entry: `Input`, `Field`, `Editor`, `Otp`, `CalendarView`, `DateView`.

### Lists, menus, and navigation are public

- Lists and menus: `List`, `Item`, `Menu`, `Menubar`, `PickerSheet`. With them `rowActivates(on:)`, which lets a program choose activation on the first press.
- Navigation: `Nav`, `Tabs`, `Breadcrumb`, `Pager`, `Carousel`.

### Values, tables, trees, and progress are public

- Values: `KV`, `Stats`, `Avatar`, `Avatars`, `Image`, `Attachment`, and the `pictures(_:)` modifier.
- Tables and trees: `Table`, `Tree`, `JSON`.
- Progress: `Spinner`, `ProgressView`, `Meter`, `Elapsed`, `Rate`, `Skeleton`, `Shimmer`, `Chart`.

### Documents, work, windows, and notices are public

- Documents: `Md`, `Code`, `Diff`, `Doc`, `ANSIText`, and `SyntaxHighlighter`. The guide [Highlighting code](../guides/highlighting-code.md) moves into the documentation catalog without its note on hidden names.
- Windows and notices: `Overlay`, `Toast`, `Status`, `Seg`, `Confirm`.
- Work: `Checklist`, `Message`, `Questions`, `Stacktrace`.

### `@_spi(Kinds)` is gone from the repository

A view held back from its group becomes `package`, and its catalogue page moves from `Examples/` into the tests. The tests, `Sources/TesseraTern/Lowering.swift`, and `Sources/TesseraHarness/ApplicationRegistry.swift` drop the import. `scripts/spi-importers.txt` goes, and the import check forbids the attribute. The guides that tell a contributor to hide a new kind say `package` instead: [Adding a kind](../guides/adding-a-kind.md), [Adding a catalogue page](../guides/adding-a-catalogue-page.md), and the [design guide](../design/guide.md).

## Decided

- Views become public a group at a time, each group with its pages. Renames may follow a 0.x tag, with deprecations.
- One type for each view: no pair of types that differ in what they can do.
- Tessera's API is not shaped by a host's vocabulary; a host's names are translated on the way out.
- A merged type's new members stay hidden until its group, so no value is public without a page and a line in the listing.

## Unattended execution

- Base and delivery: the checks, the four merges, and the names are built on the branch `public-views`, from `main`, one logical commit per change. They go to the owner as one pull request; nothing merges without approval of it.
- Agents work in throwaway copies of that branch's worktree; the parent cherry-picks each change that its reviewer ships and is the only one to edit this plan.
- Checks: `swift test --filter` for the types touched while working, `mise run ci:gate` on the branch before the pull request, and CI green before asking for approval.
- Names in the public API that this plan does not give, and the choice about an icon's tone, are asked of the owner; only the groups below them wait.
- A drawing that changes is listed with its reason in the commit body of the merge that changed it.
