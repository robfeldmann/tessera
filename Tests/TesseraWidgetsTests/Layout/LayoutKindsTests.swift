import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// The Layout page's cross-axis name, which the layout package's own would hide.
private typealias Alignment = TesseraWidgets.Alignment

/// The Layout page's kinds as the reference lists them, in its order, each prop under its
/// reference name beside the kind's.
let layoutTable: [KindTableRow] = [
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
    SplitView<EmptyView>.self,
    props: [
      TableProp(
        "variant", "variant", .name, names: spelled("gutter", "hairline", "tiles")
      ),
      TableProp("dir", "axis", .name, names: ["row": "horizontal", "col": "vertical"]),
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
    ScrollView<EmptyView>.self,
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
      TableProp("axes", "axes", .name, names: spelled("both", "horizontal")),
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
    SpacerView.self,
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
    Col(alignment: .center, spacing: .sm) { TextRows("a") }
      .justify(.between)
      .wrap(),
    HStack(alignment: .baseline, spacing: .none) { TextRows("a") }
      .justify(.end)
      .wrap(),
    Card("Deploys", icon: .app(.vim), meta: "3 today") {
      TextRows("prod is live")
    } end: {
      TextRows("⋯")
    }
    .status(.running)
    .collapsible()
    .collapsed()
    .preview(.lines(3))
    .selected()
    .inset()
    .cardStyle(.bare),
    Card(icon: .folder) {
      TextRows("body")
    } header: {
      TextRows("custom head")
    }
    .preview(.auto),
    Section("Recent") { TextRows("a") }
      .collapsible()
      .collapsed(),
    Section {
      TextRows("a")
    } header: {
      TextRows("custom head")
    },
    SplitView(.horizontal, sizes: [0.3, 0.7]) { TextRows("a") }
      .height(.lines(12))
      .active(0)
      .minimums([.characters(20), nil])
      .splitStyle(.gutter),
    SplitView { TextRows("a") }
      .minimum(.fraction(0.2)),
    ScrollView(spacing: .xs) { TextRows("a") }
      .stick(.end)
      .pinned(false)
      .noun("entry", plural: "entries")
      .scrollIndicators(.visible)
      .scrollStyle(.fade),
    ScrollView { TextRows("a") }
      .noun("line"),
    ScrollView(.all) { Text("a") },
    Empty("No files", icon: .folderOpen, text: "Drop some here")
      .dropZone()
      .framed()
      .over(),
    Rule("Checkpoint", icon: .material("flag"), time: "12:04") { TextRows("undo") }
      .kind(.pin),
    SpacerView(.md),
  ]
}

/// A fallback box with a long title, a body of two lines, and a view in its `end` slot.
@MainActor
private var deploys: some View {
  Fixture("Deploys to production this week") {
    TextRows("prod is live")
    TextRows("staging waits for review")
  } end: {
    TextRows("⋯")
  }
}

/// A line of text 60 columns wide, whatever it is offered.
@MainActor
private var wideLine: some View {
  TextRows(String(repeating: "0123456789", count: 6)).frame(width: 60)
}

/// The described nodes of `node` and below, one line each: the role and the props of its
/// description, or a dash for a node that has none, indented by depth, slots after
/// children.
private func outline(_ node: DescribedNode, depth: Int = 0) -> String {
  let indent = String(repeating: "  ", count: depth)
  let head =
    node.viewDescription.map { description in
      let props = description.props.keys.sorted().map { name in
        "\(name)=\(description.props[name].map { "\($0)" } ?? "")"
      }
      return ([description.role] + props).joined(separator: " ")
    } ?? "-"
  var lines = [indent + head]
  lines += node.children.map { outline($0, depth: depth + 1) }
  for name in node.slots.keys.sorted() {
    lines.append("\(indent)  \(name):")
    lines += (node.slots[name] ?? []).map { outline($0, depth: depth + 2) }
  }
  return lines.joined(separator: "\n")
}

@MainActor
@Suite
struct `Layout kinds` {
  @Test
  func `every Layout kind states and describes the props and slots its page lists`()
    throws
  {
    try checkTable(layoutTable, page: .layout, samples: samples)
  }

  @Test
  func `the Layout page's fallback count is the kinds that do not draw`() {
    #expect(fallbackCount(LayoutKinds.kinds) == 0)
  }

  @Test
  func `a row and a column describe their own props and children whatever lays them out`()
    throws
  {
    let views: [any View] = [
      HStack(spacing: .md) {
        TextRows("a")
        TextRows("b")
      },
      HStack(alignment: .end) {
        TextRows("a")
        TextRows("b")
      }.justify(.between),
      HStack {
        TextRows("a")
        TextRows("b")
      }.justify(.end),
      HStack {
        TextRows("a")
        TextRows("b")
      }.wrap(),
      VStack(spacing: .lg) {
        TextRows("a")
        TextRows("b")
      },
    ]
    let outlines = try views.map { try outline(describedRoot($0)) }
    assertInlineSnapshot(of: outlines.joined(separator: "\n--\n"), as: .lines) {
      """
      row spacing=name("md")
        -
        -
      --
      row alignment=name("end") justify=name("between")
        -
        -
      --
      row justify=name("end")
        -
        -
      --
      row wrap=bool(true)
        -
        -
      --
      col spacing=name("lg")
        -
        -
      """
    }
  }

  @Test
  func `a row lays three children side by side at each named spacing`() async throws {
    let spacings: [Spacing] = [.none, .xs, .sm, .md, .lg]
    var pictures: [String] = []
    for gap in spacings {
      let row = HStack(spacing: gap) {
        TextRows("one")
        TextRows("two")
        TextRows("three")
      }
      pictures.append("\(gap):\n" + drawnText(row, columns: 30, rows: 2))
      let found = try await violations(of: { row }, columns: 40, rows: 4)
      #expect(errors(in: found).isEmpty, "at \(gap): \(found.map(\.text))")
    }
    assertInlineSnapshot(of: pictures.joined(separator: "\n"), as: .lines) {
      """
      none:
      onetwothree

      xs:
      one two three

      sm:
      one  two  three

      md:
      one   two   three

      lg:
      one    two    three

      """
    }
  }

  @Test
  func `a column lays three children one under another at each named spacing`()
    async throws
  {
    let spacings: [Spacing] = [.none, .xs, .sm, .md, .lg]
    var pictures: [String] = []
    for gap in spacings {
      let column = VStack(spacing: gap) {
        TextRows("one")
        TextRows("two")
        TextRows("three")
      }
      pictures.append("\(gap):\n" + drawnText(column, columns: 10, rows: 8))
      let found = try await violations(of: { column }, columns: 40, rows: 12)
      #expect(errors(in: found).isEmpty, "at \(gap): \(found.map(\.text))")
    }
    assertInlineSnapshot(of: pictures.joined(separator: "\n"), as: .lines) {
      """
      none:
      one
      two
      three





      xs:
      one
      two
      three





      sm:
      one

      two

      three



      md:
      one

      two

      three



      lg:
      one


      two


      three

      """
    }
  }

  @Test
  func `a row lines its children up across it by its alignment`() async throws {
    let alignments: [Alignment?] = [nil, .start, .center, .end]
    var pictures: [String] = []
    for alignment in alignments {
      let row = Row(alignment: alignment) {
        TextRows("tall\nest\nbox")
        TextRows("short")
      }
      pictures.append(
        "\(alignment.map { "\($0)" } ?? "default"):\n"
          + drawnText(row, columns: 12, rows: 3))
      let found = try await violations(of: { row }, columns: 40, rows: 6)
      #expect(errors(in: found).isEmpty, "at \(String(describing: alignment))")
    }
    assertInlineSnapshot(of: pictures.joined(separator: "\n"), as: .lines) {
      """
      default:
      tall
      est short
      box
      start:
      tallshort
      est
      box
      center:
      tall
      est short
      box
      end:
      tall
      est
      box short
      """
    }
  }

  @Test
  func `a column lines its children up across it by its alignment`() async throws {
    let alignments: [Alignment?] = [nil, .start, .center, .end]
    var pictures: [String] = []
    for alignment in alignments {
      let column = Col(alignment: alignment) {
        TextRows("a long line")
        TextRows("short")
      }
      pictures.append(
        "\(alignment.map { "\($0)" } ?? "default"):\n"
          + drawnText(column, columns: 13, rows: 2))
      let found = try await violations(of: { column }, columns: 40, rows: 6)
      #expect(errors(in: found).isEmpty, "at \(String(describing: alignment))")
    }
    assertInlineSnapshot(of: pictures.joined(separator: "\n"), as: .lines) {
      """
      default:
      a long line
      short
      start:
      a long line
      short
      center:
      a long line
         short
      end:
      a long line
            short
      """
    }
  }

  @Test
  func `a row justified between spreads its children over a wider box`() async throws {
    let row = HStack(spacing: .xs) {
      TextRows("one")
      TextRows("two")
      TextRows("three")
    }
    .justify(.between)
    assertInlineSnapshot(of: drawnText(row, columns: 30, rows: 2), as: .lines) {
      """
      one         two          three

      """
    }
    let found = try await violations(of: { row }, columns: 40, rows: 4)
    #expect(errors(in: found).isEmpty, "\(found.map(\.text))")
  }

  @Test
  func `a row justified to the end packs its children against the end of a wider box`()
    async throws
  {
    let row = HStack(spacing: .xs) {
      TextRows("one")
      TextRows("two")
      TextRows("three")
    }.justify(.end)
    assertInlineSnapshot(of: drawnText(row, columns: 30, rows: 2), as: .lines) {
      """
                       one two three

      """
    }
    let found = try await violations(of: { row }, columns: 40, rows: 4)
    #expect(errors(in: found).isEmpty, "\(found.map(\.text))")
  }

  @Test
  func `a column justified between or to the end takes only its content's height`()
    async throws
  {
    var pictures: [String] = []
    for justification in [Justification.between, .end] {
      let column = VStack {
        VStack {
          TextRows("one")
          TextRows("two")
          TextRows("three")
        }
        .justify(justification)
        TextRows("below")
      }
      pictures.append("\(justification):\n" + drawnText(column, columns: 8, rows: 6))
      let found = try await violations(of: { column }, columns: 40, rows: 8)
      #expect(errors(in: found).isEmpty, "\(found.map(\.text))")
    }
    assertInlineSnapshot(of: pictures.joined(separator: "\n"), as: .lines) {
      """
      between:
      one
      two
      three
      below


      end:
      one
      two
      three
      below


      """
    }
  }

  @Test
  func `a wrapping row flows its children onto more lines in a narrower box`()
    async throws
  {
    let row = HStack(spacing: .sm) {
      Text("alpha")
      Text("beta")
      Text("gamma")
      Text("delta")
      TextRows("epsilon")
    }
    .wrap()
    assertInlineSnapshot(of: drawnText(row, columns: 20, rows: 4), as: .lines) {
      """
      alpha  beta  gamma

      delta  epsilon

      """
    }
    for columns in [12, 20, 40] {
      let found = try await violations(of: { row }, columns: columns, rows: 8)
      #expect(errors(in: found).isEmpty, "at \(columns) columns: \(found.map(\.text))")
    }
  }

  @Test
  func
    `a wrapping row offered fewer rows than its lines need cuts the lines that do not fit`()
    async throws
  {
    let row = HStack(spacing: .sm) {
      Text("alpha")
      Text("beta")
      Text("gamma")
      Text("delta")
    }
    .wrap()
    assertInlineSnapshot(of: drawnText(row, columns: 24, rows: 2), as: .lines) {
      """
      alpha  beta  gamma

      """
    }
    for rows in [1, 2, 4] {
      let found = try await violations(of: { row }, columns: 24, rows: rows)
      #expect(errors(in: found).isEmpty, "at \(rows) rows: \(found.map(\.text))")
    }
  }

  @Test
  func `a column short of rows keeps its children their heights and cuts at the edge`()
    async throws
  {
    let column = VStack {
      HStack(spacing: .sm) {
        Text("alpha")
        Text("beta")
        Text("gamma")
        Text("delta")
      }
      .wrap()
      TextRows("box")
    }
    assertInlineSnapshot(of: drawnText(column, columns: 12, rows: 3), as: .lines) {
      """
      alpha  beta

      gamma  delta
      """
    }
    let found = try await violations(of: { column }, columns: 12, rows: 3)
    #expect(errors(in: found).isEmpty, "\(found.map(\.text))")
  }

  @Test
  func `a column ignores wrap and keeps its children in one column`() async throws {
    let wrapped = Col {
      Text("alpha")
      Text("beta")
      Text("gamma")
      Text("delta")
    }
    .wrap()
    let plain = Col {
      Text("alpha")
      Text("beta")
      Text("gamma")
      Text("delta")
    }
    #expect(
      drawnText(wrapped, columns: 20, rows: 3) == drawnText(plain, columns: 20, rows: 3))
    assertInlineSnapshot(of: drawnText(wrapped, columns: 20, rows: 3), as: .lines) {
      """
      alpha
      beta
      gamma
      """
    }
    let found = try await violations(of: { wrapped }, columns: 20, rows: 4)
    #expect(errors(in: found).isEmpty, "\(found.map(\.text))")
  }

  @Test
  func `a row justified to the end draws children that fit whole against its end`()
    async throws
  {
    let row = Row(spacing: .sm) {
      Text("justify end: left")
      Text("right")
    }
    .justify(.end)
    assertInlineSnapshot(of: drawnText(row, columns: 40, rows: 3), as: .lines) {
      """
                      justify end: left  right


      """
    }
    let found = try await violations(of: { row }, columns: 40, rows: 4)
    #expect(errors(in: found).isEmpty, "\(found.map(\.text))")
  }

  @Test
  func `a justified row beside a shrinkable label shares the row's room with it`()
    async throws
  {
    let row = HStack {
      TextRows("shrinking label").lineLimit(1)
      HStack(spacing: .sm) {
        TextRows("left")
        TextRows("right")
      }
      .justify(.between)
    }
    #expect(drawnText(row, columns: 14, rows: 1) == "shrinki…l…  r…")
    let found = try await violations(of: { row }, columns: 14, rows: 1)
    #expect(errors(in: found).isEmpty, "\(found.map(\.text))")
  }

  @Test
  func `a row inside a column inside a fallback box keeps every invariant rule`()
    async throws
  {
    let view = Fixture("Deploys") {
      VStack(spacing: .xs) {
        HStack(spacing: .sm) {
          TextRows("prod")
          TextRows("live")
        }
        HStack(spacing: .sm) {
          TextRows("staging")
          TextRows("waiting")
        }.justify(.between)
        HStack { TextRows("done") }.justify(.end)
      }
    }
    assertInlineSnapshot(of: drawnText(view, columns: 40, rows: 8), as: .lines) {
      """
      ┌╌ fixture · Deploys ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┐
      ╎prod  live                            ╎
      ╎staging                        waiting╎
      ╎                                  done╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘



      """
    }
    for columns in [40, 80, 120] {
      let found = try await violations(of: { view }, columns: columns, rows: 10)
      #expect(errors(in: found).isEmpty, "at \(columns) columns: \(found.map(\.text))")
    }
  }

  @Test
  func `a rule's label is its description's label and a prop`() throws {
    let description = try #require(
      describedRoot(Rule("Checkpoint") { TextRows("undo") }).viewDescription
    )
    #expect(description.label == "Checkpoint")
    #expect(description.props["label"] == .spans(["Checkpoint"]))
  }

  @Test
  func
    `a fallback box holds its name, its title, and its slots at 80 columns`()
  {
    assertInlineSnapshot(of: drawnText(deploys, columns: 80, rows: 6), as: .lines) {
      """
      ┌╌ fixture · Deploys to production this week ╌┐
      ╎end:                                         ╎
      ╎⋯                                            ╎
      ╎prod is live                                 ╎
      ╎staging waits for review                     ╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘
      """
    }
  }

  @Test
  func `a fallback box cuts its heading at 40 columns`() {
    assertInlineSnapshot(of: drawnText(deploys, columns: 40, rows: 6), as: .lines) {
      """
      ┌╌ fixture · Deploys to production th…╌┐
      ╎end:                                  ╎
      ╎⋯                                     ╎
      ╎prod is live                          ╎
      ╎staging waits for review              ╎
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
      ┌╌ fixture · Deploys to production th…╌┐
      ╎end:                                  ╎
      ╎⋯                                     ╎
      ╎prod is live                          ╎
      ╎staging waits for review              ╎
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
      of: { ScrollView(spacing: .md) { Fixture("Outer") { Rule("Inner") } } },
      columns: 40,
      rows: 12
    )
    #expect(found.isEmpty, "\(found.map(\.text))")
  }

  @Test
  func `a fallback box given fewer rows than its content needs is measured within them`()
    async throws
  {
    let lines = Fixture("Long") {
      ForEach(1...12, id: \.self) { TextRows("line \($0)") }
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
    let lines = Fixture("Long") {
      ForEach(1...12, id: \.self) { TextRows("line \($0)") }
    }
    assertInlineSnapshot(of: drawnText(lines, columns: 20, rows: 5), as: .lines) {
      """
      ┌╌ fixture · Long ╌┐
      ╎line 1            ╎
      ╎line 2            ╎
      ╎…                 ╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘
      """
    }
  }

  @Test
  func `a fallback box in a few columns keeps its corners and as much heading as fits`() {
    let boxes = (1...6).map { drawnText(Fixture("Save") {}, columns: $0, rows: 2) }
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
  func `fallback boxes too many for their holder keep two rows each until the cut`() {
    let holder = Fixture("Name") {
      ForEach(1...20, id: \.self) { Fixture("r\($0)") {} }
    }
    assertInlineSnapshot(of: drawnText(holder, columns: 30, rows: 8), as: .lines) {
      """
      ┌╌ fixture · Name ╌╌┐
      ╎┌╌ fixture · r1 ╌┐ ╎
      ╎└╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘ ╎
      ╎┌╌ fixture · r2 ╌┐ ╎
      ╎└╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘ ╎
      ╎┌╌ fixture · r3 ╌┐ ╎
      ╎…                  ╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘
      """
    }
  }

  @Test
  func `a fallback box cuts a line wider than itself at its edge`() {
    let card = Fixture("Wide") { wideLine }
    assertInlineSnapshot(of: drawnText(card, columns: 40, rows: 4), as: .lines) {
      """
      ┌╌ fixture · Wide ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┐
      ╎01234567890123456789012345678901234567╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘

      """
    }
  }

  @Test
  func `a fallback box inside another cuts its content at its own edge`() {
    let cards = Fixture("Outer") {
      Fixture("Inner") { wideLine }
      TextRows("after")
    }
    assertInlineSnapshot(of: drawnText(cards, columns: 40, rows: 7), as: .lines) {
      """
      ┌╌ fixture · Outer ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┐
      ╎┌╌ fixture · Inner ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┐╎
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
      Fixture("Left") { wideLine }
      Fixture("Right") { wideLine }
    }
    assertInlineSnapshot(of: drawnText(cards, columns: 40, rows: 4), as: .lines) {
      """
      ┌╌ fixture · Left ╌┐┌╌ fixture · Right╌┐
      ╎012345678901234567╎╎012345678901234567╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘└╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘

      """
    }
  }

  @Test
  func `a fallback box taller than its space keeps its bottom edge and marks the cut`() {
    let column = Fixture("Tall") {
      ForEach(1...20, id: \.self) { TextRows("child \($0)") }
    }
    assertInlineSnapshot(of: drawnText(column, columns: 40, rows: 6), as: .lines) {
      """
      ┌╌ fixture · Tall ╌┐
      ╎child 1           ╎
      ╎child 2           ╎
      ╎child 3           ╎
      ╎…                 ╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘
      """
    }
  }
}
