import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// The core text view, which the Text page's kind of the same name would hide.
private typealias Text = TesseraCore.Text

/// The Layout page's kinds as the reference lists them, in its order, each prop under its
/// reference name beside the kind's.
private let table: [KindTableRow] = [
  KindTableRow(
    "col",
    Col<EmptyView>.self,
    props: [
      TableProp("gap", "spacing", .name, names: spacing),
      TableProp("align", "alignment", .name, names: SharedSpellings.alignment),
      TableProp("justify", "justify", .name, names: justification),
      TableProp("wrap", "wrap", .bool),
    ]
  ),
  KindTableRow(
    "row",
    Row<EmptyView>.self,
    props: [
      TableProp("gap", "spacing", .name, names: spacing),
      TableProp("align", "alignment", .name, names: SharedSpellings.alignment),
      TableProp("justify", "justify", .name, names: justification),
      TableProp("wrap", "wrap", .bool),
    ]
  ),
  KindTableRow(
    "card",
    Card<EmptyView, EmptyView, EmptyView>.self,
    props: [
      TableProp("head", "title", .spans),
      icon,
      TableProp("meta", "meta", .spans),
      TableProp("status", "status", .name, names: SharedSpellings.workStatus),
      TableProp("collapsible", "collapsible", .bool),
      TableProp("collapsed", "collapsed", .bool),
      TableProp(
        "preview",
        "preview",
        [.name, .record],
        names: spelled("auto"),
        fields: ["{lines: <n>}": "lines"]
      ),
      TableProp("selected", "selected", .bool),
      TableProp("inset", "inset", .bool),
      TableProp("variant", "variant", .name, names: spelled("bare")),
    ],
    slots: ["head": "header", "end": "end"],
    common: ["role", "tone", "key"]
  ),
  KindTableRow(
    "section",
    Section<EmptyView, EmptyView>.self,
    props: [
      TableProp("head", "head", .spans),
      TableProp("collapsible", "collapsible", .bool),
      TableProp("collapsed", "collapsed", .bool),
    ],
    slots: ["head": "header"],
    common: ["key"]
  ),
  KindTableRow(
    "split",
    Split<EmptyView>.self,
    props: [
      TableProp(
        "variant", "variant", .name, names: spelled("gutter", "hairline", "tiles")
      ),
      TableProp("dir", "direction", .name, names: spelled("col", "row")),
      TableProp("sizes", "sizes", .list),
      TableProp(
        "min",
        "minimum",
        .record,
        fields: ["<extent>": "every", "[<extent> | null]": "each"]
      ),
      TableProp("h", "height", .record, fields: SharedSpellings.extentFields),
      TableProp("active", "active", .integer),
    ],
    common: ["grow", "key"]
  ),
  KindTableRow(
    "scroll",
    Scroll<EmptyView>.self,
    props: [
      TableProp("variant", "variant", .name, names: spelled("bar", "fade")),
      TableProp("stick", "stick", .name, names: spelled("end")),
      TableProp("pinned", "pinned", .bool),
      TableProp("bar", "bar", .name, names: spelled("always", "auto")),
      TableProp("gap", "spacing", .name, names: spacing),
      TableProp(
        "noun",
        "noun",
        .record,
        fields: ["<singular>": "regular", "[<singular>, <plural>]": "irregular"]
      ),
    ]
  ),
  KindTableRow(
    "empty",
    Empty<EmptyView>.self,
    props: [
      TableProp("variant", "variant", .name, names: spelled("center", "drop", "inline")),
      icon,
      TableProp("title", "title", .spans),
      TableProp("text", "text", .spans),
      TableProp("frame", "framed", .bool),
      TableProp("over", "over", .bool),
    ],
    common: ["tone"]
  ),
  KindTableRow(
    "rule",
    Rule<EmptyView>.self,
    props: [
      TableProp("variant", "variant", .name, names: spelled("line", "note", "pin")),
      TableProp("label", "label", .spans),
      icon,
      TableProp("time", "time", .string),
    ],
    slots: ["end": "end"],
    common: ["tone"]
  ),
  KindTableRow(
    "spacer",
    TesseraWidgets.Spacer.self,
    props: [TableProp("size", "size", .name, names: spacing)]
  ),
]

/// The reference's spellings of a gap or a spacer's size.
private let spacing = spelled("lg", "md", "none", "sm", "xs")

/// The reference's spellings of a row's or a column's justification.
private let justification = spelled("between", "end")

/// An icon prop, as every kind that takes one lists it.
private let icon = TableProp(
  "icon",
  "icon",
  [.name, .record],
  names: SharedSpellings.icon,
  fields: SharedSpellings.iconFields
)

/// Views that together set every prop and fill every slot of the page's kinds.
@MainActor
private var samples: [any View] {
  [
    Col(alignment: .center, spacing: .sm) { Text("a") }
      .justify(.between)
      .wrap(),
    Row(alignment: .baseline, spacing: .none) { Text("a") }
      .justify(.end)
      .wrap(),
    Card("Deploys", icon: .app(.vim), meta: "3 today") {
      Text("prod is live")
    } end: {
      Text("⋯")
    }
    .status(.running)
    .collapsible()
    .collapsed()
    .preview(.lines(3))
    .selected()
    .inset()
    .variant(.bare),
    Card(icon: .folder) {
      Text("body")
    } header: {
      Text("custom head")
    }
    .preview(.auto),
    Section("Recent") { Text("a") }
      .collapsible()
      .collapsed(),
    Section {
      Text("a")
    } header: {
      Text("custom head")
    },
    Split(.row, sizes: [0.3, 0.7]) { Text("a") }
      .variant(.gutter)
      .height(.lines(12))
      .active(0)
      .minimums([.characters(20), nil]),
    Split { Text("a") }
      .minimum(.fraction(0.2)),
    Scroll(spacing: .xs) { Text("a") }
      .variant(.fade)
      .stick(.end)
      .pinned(false)
      .bar(.always)
      .noun("entry", plural: "entries"),
    Scroll { Text("a") }
      .noun("line"),
    Empty("No files", icon: .folderOpen, text: "Drop some here")
      .variant(.drop)
      .framed()
      .over(),
    Rule("Checkpoint", icon: .material("flag"), time: "12:04") { Text("undo") }
      .variant(.pin),
    TesseraWidgets.Spacer(.md),
  ]
}

/// A card with a long title, a body of two lines, and a view in its `end` slot.
@MainActor
private var deploys: some View {
  Card("Deploys to production this week", icon: .app(.vim), meta: "3 today") {
    Text("prod is live")
    Text("staging waits for review")
  } end: {
    Text("⋯")
  }
}

/// A line of text 60 columns wide, whatever it is offered.
@MainActor
private var wideLine: some View {
  Text(String(repeating: "0123456789", count: 6)).frame(width: 60)
}

/// An application whose root view is `root`, to check a view as the harness does.
@MainActor
private final class ViewApp<Root: View>: @MainActor Application {
  private let root: @MainActor () -> Root

  var body: some View { root() }

  init(_ root: @escaping @MainActor () -> Root) {
    self.root = root
  }

  func apply(_ event: InputEvent) {}
}

/// The violations a check found, handed out of a host's closure.
@MainActor
private final class Found {
  var violations: [Violation] = []
}

/// The violations of every invariant rule when `root` is shown at `columns` by `rows`.
@MainActor
private func violations<Root: View>(
  of root: @escaping @MainActor () -> Root,
  columns: Int,
  rows: Int
) async throws -> [Violation] {
  var registry = ApplicationRegistry()
  registry.register("box", viewports: [.desktop]) { ViewApp(root) }
  let found = Found()
  try await registry.withHeadlessHost(
    "box", at: .custom(TerminalSize(columns: columns, rows: rows))
  ) { host in
    found.violations = Checker.run(CheckRule.allCases, on: host.projection)
  }
  return found.violations
}

/// The violations of `found` that fail a check; the warnings do not.
private func errors(in found: [Violation]) -> [Violation] {
  found.filter { $0.severity == CheckRule.Severity.error.rawValue }
}

@MainActor
@Suite
struct `Layout kinds` {
  @Test
  func `every Layout kind states and describes the props and slots its page lists`()
    throws
  {
    try checkTable(table, page: .layout, samples: samples)
  }

  @Test
  func `the Layout page's fallback count is at most its ceiling`() {
    #expect(fallbackCount(LayoutKinds.kinds) <= 9)
  }

  @Test
  func `a rule's label is its description's label and a prop`() throws {
    let description = try #require(
      describedRoot(Rule("Checkpoint") { Text("undo") }).viewDescription
    )
    #expect(description.label == "Checkpoint")
    #expect(description.props["label"] == .spans(["Checkpoint"]))
  }

  @Test
  func `a card's fallback box holds its name, its title, and its slots at 80 columns`() {
    assertInlineSnapshot(of: drawnText(deploys, columns: 80, rows: 6), as: .lines) {
      """
      ┌╌ card · Deploys to production this week ╌┐
      ╎prod is live                              ╎
      ╎staging waits for review                  ╎
      ╎end:                                      ╎
      ╎⋯                                         ╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘
      """
    }
  }

  @Test
  func `a card's fallback box cuts its heading at 40 columns`() {
    assertInlineSnapshot(of: drawnText(deploys, columns: 40, rows: 6), as: .lines) {
      """
      ┌╌ card · Deploys to production this …╌┐
      ╎prod is live                          ╎
      ╎staging waits for review              ╎
      ╎end:                                  ╎
      ╎⋯                                     ╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘
      """
    }
  }

  @Test
  func `a fallback box keeps its first dash when its heading is cut from the head`() {
    assertInlineSnapshot(
      of: drawnText(deploys.truncationMode(.head), columns: 40, rows: 6), as: .lines
    ) {
      """
      ┌╌ card · Deploys to production this …╌┐
      ╎prod is live                          ╎
      ╎staging waits for review              ╎
      ╎end:                                  ╎
      ╎⋯                                     ╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘
      """
    }
  }

  @Test
  func `a fallback box in a single row draws the mark of a cut in its place`() {
    assertInlineSnapshot(of: drawnText(deploys, columns: 1, rows: 1), as: .lines) {
      """
      …
      """
    }
  }

  @Test
  func `a fallback box with content and a named slot keeps every invariant rule`()
    async throws
  {
    for columns in [40, 80] {
      let found = try await violations(of: { deploys }, columns: columns, rows: 8)
      #expect(found.isEmpty, "at \(columns) columns: \(found.map(\.text))")
    }
  }

  @Test
  func `a fallback box nested in another keeps every invariant rule`() async throws {
    let found = try await violations(
      of: { Col(spacing: .md) { Card("Outer") { Rule("Inner") } } },
      columns: 40,
      rows: 12
    )
    #expect(found.isEmpty, "\(found.map(\.text))")
  }

  @Test
  func `a fallback box given fewer rows than its content needs is measured within them`()
    async throws
  {
    let lines = Card("Long") {
      ForEach(1...12, id: \.self) { Text("line \($0)") }
    }
    for rows in 1...8 {
      let found = try await violations(of: { lines }, columns: 30, rows: rows)
      #expect(errors(in: found).isEmpty, "at \(rows) rows: \(found.map(\.text))")
    }
  }

  @Test
  func `a fallback box with no room inside keeps its content and slots in the tree`()
    async throws
  {
    for rows in 1...3 {
      let graph = ViewGraph(
        root: { deploys }, size: TerminalSize(columns: 40, rows: rows))
      graph.layoutIfNeeded()
      let node = try #require(graph.describedNodes().first)
      #expect(node.children.count == 2, "at \(rows) rows: \(node.children.count)")
      #expect(node.slots["end"]?.count == 1, "at \(rows) rows: \(node.slots.keys)")

      let found = try await violations(of: { deploys }, columns: 40, rows: rows)
      #expect(errors(in: found).isEmpty, "at \(rows) rows: \(found.map(\.text))")
    }
  }

  @Test
  func `a fallback box cut to its content's first rows marks the cut on the last`() {
    let lines = Card("Long") {
      ForEach(1...12, id: \.self) { Text("line \($0)") }
    }
    assertInlineSnapshot(of: drawnText(lines, columns: 20, rows: 5), as: .lines) {
      """
      ┌╌ card · Long ╌┐
      ╎line 1         ╎
      ╎line 2         ╎
      ╎…              ╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘
      """
    }
  }

  @Test
  func `a fallback box in a few columns keeps its corners and as much heading as fits`() {
    let boxes = (1...6).map { drawnText(Rule("Save"), columns: $0, rows: 2) }
    assertInlineSnapshot(of: boxes.joined(separator: "\n--\n"), as: .lines) {
      """
      ┌
      └
      --
      ┌┐
      └┘
      --
      ┌╌┐
      └╌┘
      --
      ┌╌╌┐
      └╌╌┘
      --
      ┌╌…╌┐
      └╌╌╌┘
      --
      ┌╌ …╌┐
      └╌╌╌╌┘
      """
    }
  }

  @Test
  func `the text kind's content is drawn inside its box`() {
    assertInlineSnapshot(
      of: drawnText(TesseraWidgets.Text("today"), columns: 20, rows: 3), as: .lines
    ) {
      """
      ┌╌ text ╌┐
      ╎today   ╎
      └╌╌╌╌╌╌╌╌┘
      """
    }
    assertInlineSnapshot(
      of: drawnText(
        TesseraWidgets.Text(TextSpan("by "), TextSpan("word")), columns: 20, rows: 3),
      as: .lines
    ) {
      """
      ┌╌ text ╌┐
      ╎by word ╎
      └╌╌╌╌╌╌╌╌┘
      """
    }
  }

  @Test
  func `the text kind's line wider than its box ends in a mark and keeps every rule`()
    async throws
  {
    let long = TesseraWidgets.Text("a line of text too long for the box it is in")
    assertInlineSnapshot(of: drawnText(long, columns: 16, rows: 3), as: .lines) {
      """
      ┌╌ text ╌╌╌╌╌╌╌┐
      ╎a line of tex…╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘
      """
    }
    let found = try await violations(of: { long }, columns: 16, rows: 3)
    #expect(found.isEmpty, "\(found.map(\.text))")
  }

  @Test
  func `the text kind draws each line of its text`() async throws {
    let two = TesseraWidgets.Text("first line of text too long for the box\nsecond")
    assertInlineSnapshot(of: drawnText(two, columns: 16, rows: 4), as: .lines) {
      """
      ┌╌ text ╌╌╌╌╌╌╌┐
      ╎first line of…╎
      ╎second        ╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘
      """
    }
    let found = try await violations(of: { two }, columns: 16, rows: 4)
    #expect(errors(in: found).isEmpty, "\(found.map(\.text))")
  }

  @Test
  func `fallback boxes too many for their holder keep two rows each until the cut`() {
    let field = Field("Name") {
      ForEach(1...20, id: \.self) { Rule("r\($0)") }
    }
    assertInlineSnapshot(of: drawnText(field, columns: 30, rows: 8), as: .lines) {
      """
      ┌╌ field · Name ╌┐
      ╎┌╌ rule · r1 ╌┐ ╎
      ╎└╌╌╌╌╌╌╌╌╌╌╌╌╌┘ ╎
      ╎┌╌ rule · r2 ╌┐ ╎
      ╎└╌╌╌╌╌╌╌╌╌╌╌╌╌┘ ╎
      ╎┌╌ rule · r3 ╌┐ ╎
      ╎…               ╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘
      """
    }
  }

  @Test
  func `a fallback box cuts a line wider than itself at its edge`() {
    let card = Card("Wide") { wideLine }
    assertInlineSnapshot(of: drawnText(card, columns: 40, rows: 4), as: .lines) {
      """
      ┌╌ card · Wide ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┐
      ╎01234567890123456789012345678901234567╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘

      """
    }
  }

  @Test
  func `a fallback box inside another cuts its content at its own edge`() {
    let cards = Card("Outer") {
      Card("Inner") { wideLine }
      Text("after")
    }
    assertInlineSnapshot(of: drawnText(cards, columns: 40, rows: 7), as: .lines) {
      """
      ┌╌ card · Outer ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┐
      ╎┌╌ card · Inner ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┐╎
      ╎╎012345678901234567890123456789012345╎╎
      ╎└╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘╎
      ╎after                                 ╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘

      """
    }
  }

  @Test
  func `two fallback boxes side by side each cut their content at their own edge`() {
    let cards = HStack(spacing: 0) {
      Card("Left") { wideLine }
      Card("Right") { wideLine }
    }
    assertInlineSnapshot(of: drawnText(cards, columns: 40, rows: 4), as: .lines) {
      """
      ┌╌ card · Left ╌╌╌╌┐┌╌ card · Right ╌╌╌┐
      ╎012345678901234567╎╎012345678901234567╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘└╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘

      """
    }
  }

  @Test
  func `a fallback box taller than its space keeps its bottom edge and marks the cut`() {
    let column = Col {
      ForEach(1...20, id: \.self) { Text("child \($0)") }
    }
    assertInlineSnapshot(of: drawnText(column, columns: 40, rows: 6), as: .lines) {
      """
      ┌╌ col ╌╌┐
      ╎child 1 ╎
      ╎child 2 ╎
      ╎child 3 ╎
      ╎…       ╎
      └╌╌╌╌╌╌╌╌┘
      """
    }
  }
}
