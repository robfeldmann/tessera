---
type: guide
description: 'How a kind of the Tern element reference becomes a Tessera view: its file, names, props, values, slots, fallback box, page index, and test table'
---

# Adding a kind

A kind is one element of the [Tern element reference](https://docs.stencil.so/tern/elements/) as a Tessera view in `TesseraWidgets`. It takes the names swift-tern-sdk gives its builder, states its props once, describes itself to the emitter under its Swift names, and draws in cells: its own drawing, or the fallback box until it has one. [Kinds](../design/kinds.md) lists every kind and how far each has come; each kind's design page is in `docs/design/kinds/`.

The reference decides what a kind is: its props, their meaning, and its slots. swift-tern-sdk decides the Swift spelling: the type's name, the initializers' labels, and the modifiers' names. Where the two disagree on what a prop is or does, the reference wins.

## Files

| File                                                      | Holds                                                                     |
| --------------------------------------------------------- | ------------------------------------------------------------------------- |
| `Sources/TesseraWidgets/<Page>/<Kind>.swift`              | the kind: its props, slots, initializers, modifiers, and body             |
| `Sources/TesseraWidgets/<Page>/<Page>Values.swift`        | the value types only that page's kinds take                               |
| `Sources/TesseraWidgets/<Page>/<Page>Kinds.swift`         | the page index, `<Page>Kinds`, listing the page's kinds in its order      |
| `Sources/TesseraWidgets/Shared/`                          | what every kind uses, and the values kinds of several pages take          |
| `Tests/TesseraWidgetsTests/<Page>/<Page>KindsTests.swift` | the page's test table, samples, and fallback snapshots                    |
| `docs/design/kinds/<wire>.md`                             | the kind's design page; its frontmatter feeds [Kinds](../design/kinds.md) |

`<Page>` is the reference page's name as `KindPage` spells it (`Layout`, `Text`, `Data`, `Lists`, `Motion`, `Input`, `Chrome`, `Work`, `El`). The page index is found by its name, so it is always `<Page>Kinds`. After changing a design page's frontmatter (`cells`, `described`, `milestone`, `props`), run `python3 scripts/kinds.py` to render [Kinds](../design/kinds.md) again; `mise run quality:kinds` checks it is current, and that the pages list every prop the SDK at its pin writes and a page for every kind the SDK builds.

## Access

Kinds are `@_spi(Kinds) public`: `Examples/` is a separate package and builds them, while ordinary importers of `Tessera` do not see them. A caller writes `@_spi(Kinds) import TesseraWidgets`.

- The kind and every value type it takes are `@_spi(Kinds) public`, with `public` members.
- The `KindView` and `PropValue` witnesses (`role`, `cells`, `props`, `descriptionLabel`, `propKinds`, `names`, `fields`, `descriptionValue`) and the page index stay `package`.
- A conformance of a type Tessera does not own to an SPI protocol is an `@_spi(Kinds) extension`.

## Names

- **Kind**: the SDK builder's name, which is the reference name capitalised except `CalendarView`, `DateView` and `ProgressView`, and `SpacerView`, which is Tessera's own because `TesseraLayout` already has a `Spacer`; a styled run of text is `TextSpan`.
- **Role**: the Swift name with its leading capitals lowercased (`card`, `kv`, `json`, `progressView`, `spacerView`). It differs from the reference name only for those five.
- **Prop**: the label a caller writes to set it, as the SDK writes it: an initializer's argument label, a positional parameter's name, or a modifier's name. `Row(alignment:spacing:)` gives `alignment` and `spacing` (reference `align` and `gap`); `.height(_:)` gives `height` (reference `h`). Two modifiers that set one reference prop share one stored property and one prop. One Swift prop may stand for several reference props: `Slider`'s `bounds` for `min` and `max`, a text's `text` for `text` and `spans`.
- **Slot**: the label of the `@ViewBuilder` argument (`header`, `end`); the default slot is unnamed.
- **Named value**: an enum conforming to `NamedOption`, one case per SDK member, the case named as the SDK's Swift member (`alignCenter`, `ascending`); a Swift keyword case is backticked.
- **Record**: a struct whose stored properties carry the SDK's Swift field names.

A reference name never appears in `Sources/` as a described name: the test table is the one place the reference's spellings stand beside the Swift ones, and a test fails when a described field or case name is not a stored property or case of its Swift type.

## Values

A prop's stored property has a typed value; nothing describes as a wire string. `PropValue.swift` states how each shape describes, and every value follows it:

| The reference's value                        | Stored as                                                | Described as                           |
| -------------------------------------------- | -------------------------------------------------------- | -------------------------------------- |
| text a person reads                          | `Spans?` (initializers take `some SpansConvertible`)     | spans                                  |
| a string no one reads (an id, a path)        | `String?`                                                | a string                               |
| a flag, `false` by default                   | `Bool`, Swift name `isX`; modifier `x(_ x: Bool = true)` | the flag, absent while `false`         |
| a count or an index                          | `Int?`                                                   | an integer                             |
| a width or height in cells                   | `Int?`                                                   | cells                                  |
| a fractional number                          | `Double?`                                                | a number                               |
| a closed set of names                        | a `NamedOption` enum                                     | the case's name                        |
| an open set of names (`Act`, `SpanToken`)    | a struct with `name`, static members, a string literal   | its name                               |
| a list                                       | `[T]`, default `[]`                                      | a list, absent while empty             |
| an object of fields                          | a struct                                                 | a record of its set fields             |
| a choice of shapes                           | an enum with payloads                                    | a record of one field, the case's name |
| a flag or text (`false` hides a label)       | two properties: the text and a flag                      | each as itself                         |
| data handed over as it is (JSON, attributes) | `JSONValue`, `[String: JSONValue]`                       | records keyed by the data's own keys   |

A case with several payloads is a record of one field holding a record of the payloads under their labels; an unlabeled payload takes the name of the property it stands for. A measure is `Extent` or `Basis`, never a string such as `"20ch"`. An icon is an `IconName`, which carries the reference's icon name.

A value type goes in its page's `<Page>Values.swift`. When kinds of a second page take it, it moves to `Shared/`, keeping one name: `Disabling` (disabled, or disabled with a reason), `SpanEffect`, `JSONValue`, `IconName`, `Tone`, `Extent`, `Basis`, and the shared records are there.

Event handlers (`on…`) and the reference's `actions` are not props of a kind.

## Props every kind takes

`Shared/CommonProps.swift` gives every view the modifiers for the props the reference lets every kind take: `.role(_:)`, `.tone(_:)`, `.mark(_:)`, `.help(_:)`, `.accessibilityLabel(_:)`, `.link(_:)`, `.hidden(_:)`, `.grow(_:)`, `.shrink(_:)`, `.basis(_:)`, and `.frame(minWidth:minHeight:maxWidth:maxHeight:)` for the bounds. A kind never declares one of these. They are described in the node's `nodeProps`, not in the description's props, and the nearest modifier to the view wins. A hidden view stays mounted, so its state is kept, but it takes no room, draws nothing, and takes no gap in a `Row` or `Col` (a plain `VStack` or `HStack` keeps its spacing). It stays in the described tree where it stands, with `hidden` true and everything it holds, so its unkeyed siblings keep their ids; an event delivered to it or to anything it holds is refused as hidden until it is shown again. A cell body that needs one reads it from the environment (`EnvironmentReader { $0.commonProps.tone }`).

## The kind file

`Sources/TesseraWidgets/Layout/Card.swift` is the model:

- `@_spi(Kinds) public struct <Kind><Slots…>: KindView`, one generic parameter per slot (`Content` for the children, `Head`, `End`, …); none for a kind with no slots.
- `static var role`, `static var cells` (`.fallback` until the kind draws), and `static var props`: one `KindProp("<Swift label>", \.<stored>)` per prop, in the reference's order.
- Stored props are `public var` with a one-line doc each; slots are `private let`.
- `body` is `FallbackBox(Self.role, title: descriptionLabel) { … }` until the kind draws: `Slot(content)` for the default slot and `LabeledSlot("<Swift label>", slot)` for a named one, in reading order. A kind with no slots writes `FallbackBox(Self.role, title: descriptionLabel) {}`.
- Initializers mirror the SDK builder's labels and defaults. A slot the SDK defaults to empty gets a constrained extension (`where End == EmptyView`) that passes `{}`. Where the SDK's default is "unset", split it into an initializer without the argument and one with it non-optional rather than adding a `none` case.
- Modifiers mirror the SDK's, one line each: `setting(\.x, value)`.

### The label

A kind never chooses its label, which is also the box's title. `KindView` takes it from the props' names: the text of the first prop named `title`, `head`, `label`, `name`, `path` or `tag` that holds text. The label is what a person reads to tell two views of one kind apart in a list of boxes, never the kind's content: a toast's text, an avatar's initials, an image's alt text or a chart's summary is no label. A kind whose name prop is spelled otherwise has no label.

## The fallback box

`FallbackBox` draws a kind that has no drawing yet: a dashed frame with the kind's role and label in its top edge, and its slots' content inside, one row per view, from the top.

- A heading too wide for the box ends in `…`.
- Content too tall for the box gives its last row inside to a `…`, so the bottom edge always shows.
- A box offered or given one row draws a single `…`; offered or given none, nothing.
- A named slot that holds content starts with a dim `<label>:` line, so it never reads as part of the body; an empty slot draws nothing.

## The test table

Each page's test file holds:

1. `<page>Table` (`layoutTable`, `textTable`), shared with the other tests of the kinds: one `KindTableRow("<reference name>", <Kind>.self, props: [...], slots: [...], common: [...])` per kind, in the reference's order. Each prop is `TableProp("<reference name>", "<Swift label>", <kinds>, names: [...], fields: [...])`, or `TableProp(["min", "max"], "bounds", …)` when one Swift prop stands for several reference props; `names` and `fields` map reference spellings to Swift ones, and `keyed: true` marks data keyed by its own keys. `common` lists the reference props the kind's table repeats that every kind takes. This table is the one place reference spellings meet Swift ones; the emitter's lowering is built from it.
2. `samples`: views that together set every prop and fill every named slot.
3. Fallback snapshots, one kind of the page at 80 and 40 columns.
4. The count test, `fallbackCount(<Page>Kinds.kinds) == n`, where `n` is the page's kinds that do not draw yet. It is an equality, so a kind that gains a drawing, or joins the page, fails it until `n` moves with it, as does `fallbackKindCount` in `Tests/TesseraWidgetsTests/Kinds/KindPageTests.swift`, which holds the total.

`checkTable(<page>Table, page:, samples:)` checks that the page index lists the table's kinds in order, that each role follows the naming rule, that each design page's frontmatter (`wire`, `swift`, `cells`, `described`) matches, that each kind states exactly the table's props, value kinds, names and fields, that no prop every kind takes is stated, and that the samples describe every prop and slot with Swift names only.

The `Prop coverage` suite checks the tables against the design pages. A page lists a common prop for one of two reasons: the kind's builder writes it as a prop of its own (a breadcrumb's `max`, a tool's `href`, a picker's `title`), or the reference's samples set it on the kind (`actions`, `hidden`, `hovercard`). Each prop in a page's `props:` frontmatter must be named by a row of the kind's table (among a `TableProp`'s reference names), or be one of the props the samples set that `CommonProps` holds (`hidden`), and otherwise the kind lacks it and the suite's `leftOut` lists it, by kind, with the reason. The suite fails, naming the kind and the prop, when a listed prop has neither, and when a prop in `leftOut` gains a row or is not in its page's `props:`. A new prop of a kind gets its row in the table and, when the page does not list it, its name in the page's `props:`, sorted; `scripts/kinds.py` refuses a `props:` that is malformed or unsorted. The SDK's half of each list was taken at the commit the generated [Kinds](../design/kinds.md) page names; when the SDK pin moves, run `python3 scripts/kind_props.py --sdk <a swift-tern-sdk checkout> --check` (by hand: the SDK is not a dependency, so `quality:kinds` does not run it), which prints each prop the SDK writes that a page lacks and each prop a page lists that neither the SDK nor `leftOut` accounts for.

## Names the core also uses

`Text` and `Alignment` are both kinds and core types (`TesseraCore.Text`, `TesseraLayout.Alignment`); no other kind's name is a public name of another module. How a bare name resolves depends on what the file imports:

- A file that does not import the SPI sees no kind; `import Tessera` code keeps its meaning.
- Inside `TesseraWidgets`, the module's own kind wins; a file there that means the core view writes `TesseraCore.Text` or `TesseraLayout.Alignment`.
- A file that imports `Tessera` and `@_spi(Kinds) TesseraWidgets` gets the kind for `Text("x")`, `Text(string)`, a string literal in a view builder, and `Text("x").lineLimit(2)`. `Text` built from a `TextSpan` or an array of them, and `Alignment` with a bare member such as `Alignment.center`, are ambiguous there, because the core types take the same arguments: write `TesseraWidgets.Text(…)` and `TesseraWidgets.Alignment`, or pass `.center` where the type is known. `Examples/Sources/DemoSupport/KindNames.swift` stops compiling if one of the bare spellings stops building the kind.
- A test file that imports the core modules and `@testable import TesseraWidgets` sees both everywhere: qualify, or add a file-private alias.

## Checks

```sh
swift build --only-use-versions-from-resolved-file --build-tests
swift test --only-use-versions-from-resolved-file --filter TesseraWidgetsTests
swift build --package-path Examples
mise run quality:kinds
```
