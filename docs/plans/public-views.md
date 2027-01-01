---
type: plan
stage: active
created: 2026-12-25
order: 43
description: A program that imports Tessera can use all 63 finished views, and each has a documentation page with a picture.
---

# Every finished view is public

A program with a plain `import Tessera` writes any of the 63 finished views and finds a page with a picture for each. Today they are drawn and tested but hidden behind `@_spi(Kinds)`, and `Text`, `ScrollView`, `SplitView`, and the stacks each have a hidden twin that does more. The twins become one type, then the views open a group at a time.

## Steps

- [x] Checks hold the public surface: an API listing, and hidden imports that only shrink
- [x] One `Text`
- [x] One `ScrollView`
- [x] One `SplitView`
- [x] One `HStack` and one `VStack`
- [x] `Nav` and `Tabs` are one `TabBar`, and every name is settled, while the views are still hidden
- [ ] Text, layout, and scrolling are public
- [ ] Buttons, choices, and text entry are public
- [ ] Lists, menus, and navigation are public
- [ ] Values, tables, trees, and progress are public
- [ ] Documents, work, windows, and notices are public
- [ ] `@_spi(Kinds)` is gone from the repository

## Calls

- Every `Text` draws as the hidden one does: in the theme's `primary` role unless it has a style, and cut at words. The other way: only when one of the hidden one's settings is used, which gives one type two behaviors.
- Styles are named after their views: `ScrollViewStyle` and `SplitViewStyle`. The other way: keep `ScrollStyle` and `SplitStyle`.
- `Confirm`, a question with a yes and a no built from `Status`, becomes public with the notices. The other way: it stays inside the package.
- A fixed `Spacer(.md)` takes its cells along the stack that holds it, as the flexible one does. The other way: always rows, as the hidden one does.

## Done when

- A file that imports only `Tessera` builds each of the 63 views, and `Text`, `ScrollView`, and `SplitView` each name one type.
- `rg '_spi\(Kinds\)'` finds nothing under `Sources`, `Examples`, `Tests`, and `Snippets`.
- Every public view has a page with at least one picture, and `scripts/docs-coverage-exceptions.txt` holds no view of this plan.
- Every public view is the subject of a demo that `mise run dev:launch` opens, alone or with the views it belongs with.
- `api/<Module>.txt` matches the build, and no top-level name is public in two modules.
- The tests of what is sent to a host (`Tests/TesseraTernTests`, among them `CatalogueTests` and `ReplayRoundTripTests`) pass with the bytes they expected before the first merge of twins.

## Not doing

- New views, among them the designs without a type: callout, form, multi-picker, stepper, and navigation split view.
- The 12 kinds the owner left out on 2026-12-25.
- A typealias or a deprecated name for anything that was never public: no program outside the repository can have used it.
- `@_spi(Looks)`, which holds looks that are still to be chosen.
- The version tag, which belongs to the first beta.

## Approach

**What becomes public.** A type or a modifier is public when a program has to write it to build a public view, to set what it shows, to style it, or to change its words. That covers a view's values (`Spacing`, `Tone`, `IconName`, `Spans`, `Extent`, `TableColumn`), its style and style modifier, its group of `Wording`, and the common modifiers (`tone`, `hidden`, `grow`, `shrink`, `basis`, `frame`, `help`, `accessibilityLabel`, `link`, `role`, `mark`). What a program never writes stays `package` or internal: `KindView`, `InteractiveKind`, `DescribedView`, `StatefulView`, `StyledView`, `PropValue`, `NamedOption`, `KindProp`, the engines under the merged views, `Spacing.cells(along:)`, and every drawing helper.

**Names sent to a host stay out of the API.** `SplitDir` gives way to `Axis`, `Truncation` to `TruncationMode`, and `ScrollBar` to `scrollIndicators(_:)`. The description uses Swift names, and the table in `Sources/TesseraTern/Lowering/` maps them, so nothing sent changes. The decoder in `Examples/Sources/ReplayBench/Decoders/` builds the same views under their public names, so every value that can be sent needs a public Swift spelling.

**Twins merge first,** because merging changes what `Text("x")` builds and what a scroll view and a split draw, and pages should describe the merged type. A merged type stays public where it is public today. What it takes from its twin stays hidden until its group opens.

**Order.** The checks, the four merges, and the names are independent and can run side by side; the names touch no file of the merges. The first group waits for all of them, and its three parts land in the order text, layout, scrolling. The groups after it run side by side and land one at a time.

**Rules for each pull request.** The API listing and the list of hidden imports are regenerated after a rebase, never merged by hand. A group changes no drawing and so no snapshot. A merge of twins lists every snapshot it recorded again, with the reason. Rename through the language server, never by text.

A newcomer opens `Sources/TesseraCore/Views/Text.swift`, `Sources/TesseraWidgets/Text/{Text,TextLeaf}.swift`, `Sources/TesseraWidgets/ScrollView.swift`, `Sources/TesseraWidgets/SplitView.swift`, `Sources/TesseraWidgets/Layout/`, `Sources/TesseraWidgets/Shared/{KindView,PropValue,CommonProps,NamedOptions,Spans}.swift`, and `Sources/TesseraLayout/{Stacks,StackLayout,SpaceResolver}.swift`. Pages follow [Writing a view page](../guides/writing-a-view-page.md).

## Step notes

### Text, layout, and scrolling are public

What every group delivers, in a pull request for each part named here: its views, styles, values, and words lose `@_spi(Kinds)`; each view has a page, written from its design page, whose lasting content moves into it, with samples under `Snippets/TesseraWidgets/` and pictures; the module's landing page lists the group; and examples that need no hidden name drop the import. A type needed from a later group moves into the earlier pull request, which says so. Check: `mise run quality:api` shows exactly the group's names as new, `mise run docs:lint` passes with none of its views exempt, and `mise run docs:pictures --check` passes.

Each group also brings its demos, in a pull request of their own. A demo is one screen that shows a view at its best to someone evaluating Tessera: simple, beautiful before any key is pressed, and able to show live as many of the view's features, variations, and settings as fit without clutter. It is not a whole application, which would cost more to keep and take the eye off the view. `split` is the first and sets the pattern. Related views may share one. The rule in the `tui-design` and `tessera-contributing` skills and in [Developer tooling](../architecture/developer-tooling.md), which today asks for a small application, changes with it.

- Text: `Text`, `Icon`, `KeyCaps`, `Badge`, the forms of `TextSpan`, and the common modifiers.
- Layout: `HStack`, `VStack`, `Spacer`, `Rule`, `Section`, `Card`, `Empty`, and their sizes and alignments. The public `Flex` is removed here, once the stacks' own settings are public (the owner's choice).
- Scrolling: `ScrollView` and `SplitView`.

### Buttons, choices, and text entry are public

Samples show a control in use by pressing its keys: `picture(..., after: ["key End"])`, as [Writing a view page](../guides/writing-a-view-page.md) describes. `CalendarView` and `DateView` wait for [the calendar's languages](calendar-languages.md), which change their public values; the rest of the group does not. The step is ticked when both are public.

- Buttons and choices: `Button`, `Buttons`, `Toggle`, `Picker`, `Slider`.
- Text entry: `Input`, `Field`, `Editor`, `OneTimeCodeField`, `CalendarView`, `DateView`.

### Lists, menus, and navigation are public

- Lists and menus: `List`, `Item`, `Menu`, `MenuBar`, `SearchPanel`. With them `rowActivates(on:)`, which lets a program choose activation on the first press.
- Navigation: `TabBar`, `Breadcrumb`, `Pagination`, `Carousel`.

### Values, tables, trees, and progress are public

- Values: `KeyValueView`, `Stats`, `Avatar`, `Avatars`, `Image`, `Attachment`, and the `pictures(_:)` modifier.
- Tables and trees: `Table`, `Tree`, `JSON`.
- Progress: `Spinner`, `ProgressView`, `Meter`, `Elapsed`, `Rate`, `Skeleton`, `Shimmer`, `Chart`.

### Documents, work, windows, and notices are public

- Documents: `MarkdownView`, `Code`, `Diff`, `DocumentView`, `ANSIText`, and `SyntaxHighlighter`. The guide [Highlighting code](../guides/highlighting-code.md) moves into the documentation catalog without its note on hidden names.
- Windows and notices: `Overlay`, `Toast`, `Status`, `StatusItem`, `Confirm`.
- Work: `Checklist`, `Message`, `Questions`, `Stacktrace`.

### `@_spi(Kinds)` is gone from the repository

A view held back from its group becomes `package`, and its catalogue page moves from `Examples/` into the tests. The tests, `Sources/TesseraTern/Lowering.swift`, and `Sources/TesseraHarness/ApplicationRegistry.swift` drop the import. `scripts/spi-importers.txt` goes, and the import check forbids the attribute. The guides that tell a contributor to hide a new kind say `package` instead: [Adding a kind](../guides/adding-a-kind.md), [Adding a catalogue page](../guides/adding-a-catalogue-page.md), and the [design guide](../design/guide.md).

## Decided

- Views become public a group at a time, each group with its pages. Renames may follow a 0.x tag, with deprecations.
- One type for each view: no pair of types that differ in what they can do. Stacks have no `.stretch` and no `ItemAlignment`: a child fills by an unlimited frame, `.frame(maxHeight: .infinity)`.
- Tessera's API is not shaped by a host's vocabulary; a host's names are translated on the way out.
- A merged type's new members stay hidden until its group, so no value is public without a page and a line in the listing.
- A product's icon is named by text, `Icon(.app("docker"))`, so the API lists no products and no host.
- A status that says the work failed is `failed`, as its neighbors `done` and `running` are written: `WorkStatus` has it, and `AttachmentState` follows in its group. `Tone.error` stays.
- A scroll view that keeps up with its end is `.followsEnd()`, and `.followsEnd($isFollowing)` for a program that turns it on or off or reads it. They replace `stick` and `pinned`. The border around the focused view takes the accent color, in place of the text color.
- Buttons on a text field are ordinary buttons in a builder; the described ones stay hidden, for the wire only. A key on a text field only draws, `keyCaps("/")`. `keyboardShortcut` stays unused on fields, so that it can later move focus to the field.
- A level in a range is `Gauge`, not `Meter`, and work in progress is only `ProgressView`, whose spinner takes its look from `spinnerStyle(_:)`. A table takes its columns from a builder, `Table(pods, selection: $picked) { TableColumn("Pod", value: \.name) }`, with a fixed set of cells, and `SearchPanel` takes its columns the same way. `Questions` is a builder as well, with one binding for each question, to an optional value or to a set; an answer is tagged with its value alone, `.tag(.deliveries)`, and the builder takes `if`, `else`, `switch`, and `ForEach`. A table sorts from the keyboard too: Up from the first row reaches the heads, Left and Right move along those that sort, Enter sorts, Down goes back. `Picker` and `TabBar` take their choices from the same builder, `Text("Deliveries").tag(.deliveries)`.
- Of `Editor`'s editing extras only line numbers and suggested text become public. Colored words, the caret, and the scroll position wait for a type for a position in a text. `Code` scrolls to a line now, with `.scrollPosition(line:)`. `DocumentView` keeps its name and takes the format of its text, `format: .markdown` or `.plainText`; the format is a named value, so that code can follow.
- `Overlay` takes a binding, `isPresented:` or `item:`, and sets it back when it closes. Enter answers no to a destructive question, in `Confirm` and in the search panel, and yes to any other. Toasts live in an object the app owns, `let toasts = Toasts()`, put on the screen once with `.toasts(toasts)`; `show` takes the text, a button, and a closure that learns how it ended. A footer or header that toasts and windows stay off is `safeAreaInset(edge:)`, for the top and the bottom, built so that the rest of the safe area can follow. `hoverEffectDisabled()` turns the highlight under the pointer off, and `.background(Color)` fills a whole view with a color.
- A menu row carries its action, `MenuItem("Rename") { rename() }`, as `Button` does; the search panel's buttons do the same. Its key works whether the menu is open or closed, and plain letters still go to a text field that has focus. While a search panel is open, only the keys written on the panel itself work besides its own; the page's stay quiet. `tabStopName(_:)` is public, so the key legend can say where Tab leads. A menu row is in the legend only with a word of its own, `.keyLegend("rotate token")`; that and `keyBinding` take a priority from 0 to 1000 with named levels, `.required` 1000, `.high` 750, `.standard` 500, `.low` 250.

## Unattended execution

- Base and delivery: the checks, the four merges, and the names are built on the branch `public-views`, from `main`, one logical commit per change. They go to the owner as one pull request; nothing merges without approval of it. Each group is built on the branch before it, without waiting for that approval, and goes to the owner as a pull request of its own.
- Agents work in throwaway copies of that branch's worktree; the parent cherry-picks each change that its reviewer ships and is the only one to edit this plan.
- Checks: `swift test --filter` for the types touched while working, `mise run ci:gate` on the branch before the pull request, and CI green before asking for approval.
- Names in the public API that this plan does not give, and the choice about an icon's tone, are asked of the owner; only the groups below them wait.
- A drawing that changes is listed with its reason in the commit body of the merge that changed it.
