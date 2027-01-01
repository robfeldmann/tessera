import Foundation
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// One prop of a kind as its reference page lists it, beside the name and the values the
/// kind gives it.
///
/// A page's table is test data: it is where the reference's spellings live, so no
/// reference prop name or value spelling appears in the kinds' sources.
struct TableProp: Sendable {
  /// The prop's names in the reference: one, or each of the reference props the Swift prop
  /// stands for, such as `min` and `max` for a slider's `bounds`.
  let references: [String]
  /// The kind's name for the prop: the label a caller writes to set it.
  let name: String
  /// The value kinds the prop's description can hold.
  let kinds: PropKinds
  /// Each reference spelling of a named value, beside the Swift case it describes as.
  let names: [String: String]
  /// Each reference spelling of a record's field or a shape, beside the Swift field or
  /// case it describes as.
  let fields: [String: String]
  /// Whether the prop's records are keyed by the data's own keys, as a JSON value's are.
  let isKeyed: Bool

  init(
    _ reference: String,
    _ name: String,
    _ kinds: PropKinds,
    names: [String: String] = [:],
    fields: [String: String] = [:],
    keyed: Bool = false
  ) {
    self.init([reference], name, kinds, names: names, fields: fields, keyed: keyed)
  }

  init(
    _ references: [String],
    _ name: String,
    _ kinds: PropKinds,
    names: [String: String] = [:],
    fields: [String: String] = [:],
    keyed: Bool = false
  ) {
    self.references = references
    self.name = name
    self.kinds = kinds
    self.names = names
    self.fields = fields
    isKeyed = keyed
  }
}

/// One kind of a reference page as its page lists it: its name, its props, its named
/// slots, and the common props its table repeats.
struct KindTableRow: CustomTestStringConvertible, Sendable {
  /// The kind's name in the reference.
  let reference: String
  /// The kind's view.
  let kind: any (KindView & SendableMetatype).Type
  /// The kind's own props, in the order the reference lists them.
  let props: [TableProp]
  /// The kind's named slots, each reference name beside the kind's, such as `head` beside
  /// `header`.
  let slots: [String: String]
  /// The reference's names of props every kind takes that the kind's table also lists,
  /// such as `tone`, `key` or `aria`.
  let common: Set<String>

  var testDescription: String { reference }

  init(
    _ reference: String,
    _ kind: any (KindView & SendableMetatype).Type,
    props: [TableProp] = [],
    slots: [String: String] = [:],
    common: Set<String> = []
  ) {
    self.reference = reference
    self.kind = kind
    self.props = props
    self.slots = slots
    self.common = common
  }
}

/// Spellings the reference and Swift share, each beside itself.
func spelled(_ names: String...) -> [String: String] {
  Dictionary(uniqueKeysWithValues: names.map { ($0, $0) })
}

/// A kind as both its page and its code state it.
struct KindRecord: Comparable, CustomStringConvertible, Sendable {
  let wire: String
  let swift: String
  let cells: String
  let described: Bool

  var description: String {
    "\(wire) \(swift) cells=\(cells) described=\(described)"
  }

  /// The record without its reference name, which only a page's table states.
  var coded: Self {
    Self(wire: "", swift: swift, cells: cells, described: described)
  }

  static func < (lhs: Self, rhs: Self) -> Bool {
    (lhs.swift, lhs.wire) < (rhs.swift, rhs.wire)
  }
}

/// A kind page's record with the reference page it belongs to.
struct DocumentedKind: Sendable {
  let page: String
  let record: KindRecord
}

/// Every kind the pages in `docs/design/kinds/` record.
let documentedKinds: [DocumentedKind] = {
  let root = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .deletingLastPathComponent()
  let directory = root.appending(path: "docs/design/kinds")
  let files = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
  return files.filter { $0.hasSuffix(".md") }.sorted().flatMap { file in
    documentedKinds(at: directory.appending(path: file))
  }
}()

/// The kinds the page at `url` records, none when it is not one of a kind.
private func documentedKinds(at url: URL) -> [DocumentedKind] {
  guard
    let text = try? String(contentsOf: url, encoding: .utf8)
  else {
    return []
  }
  let fields = frontmatter(text)
  guard let page = fields["page"] else {
    return []
  }
  return (fields["wire"] ?? "").split(separator: " ").map { wire in
    DocumentedKind(
      page: page,
      record: KindRecord(
        wire: String(wire),
        swift: fields["swift"] ?? "",
        cells: fields["cells"] ?? "",
        described: fields["described"] == "true"
      )
    )
  }
}

/// The reference props that `VStack`, `HStack` and `Spacer` stand for, by their reference
/// names. They have kind pages, but are views of the layout package and so have no row in a
/// table.
let layoutViewProps: [String: Set<String>] = [
  "col": ["align", "gap", "justify"],
  "row": ["align", "gap", "justify", "wrap"],
  "spacer": ["size"],
]

/// The kind pages of `page` whose kinds are in its index.
func documentedKinds(of page: KindPage) -> [KindRecord] {
  documentedKinds.map { ($0.page, $0.record) }
    .filter { $0 == page.rawValue && layoutViewProps[$1.wire] == nil }
    .map(\.1).sorted()
}

/// The fields of `text`'s frontmatter, whatever its lines end with. A block of `- name`
/// lines is its names joined by spaces.
func frontmatter(_ text: String) -> [String: String] {
  let lines = text.split(whereSeparator: \.isNewline)
  guard lines.first == "---" else {
    return [:]
  }
  var fields: [String: String] = [:]
  var key = ""
  for line in lines.dropFirst() {
    if line == "---" {
      break
    }
    if line.hasPrefix("- ") {
      fields[key] = [fields[key] ?? "", String(line.dropFirst(2))]
        .filter { !$0.isEmpty }.joined(separator: " ")
      continue
    }
    guard let colon = line.firstIndex(of: ":") else {
      continue
    }
    key = line[..<colon].trimmingCharacters(in: .whitespaces)
    fields[key] = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
  }
  return fields
}

/// The record `kind`'s code states: its Swift name, its cells, and that it is described.
func codedRecord(_ kind: any KindView.Type) -> KindRecord {
  KindRecord(
    wire: "",
    swift: swiftName(kind),
    cells: kind.cells.rawValue,
    described: true
  )
}

/// The Swift name of the view a program writes for `kind`, without its generic arguments.
/// That is `kind` itself, or the view that picks its style and then builds it.
func swiftName(_ kind: any KindView.Type) -> String {
  if kind == PickerControl.self {
    return "Picker"
  }
  if kind == ToggleControl.self {
    return "Toggle"
  }
  if kind == BreadcrumbControl.self {
    return "Breadcrumb"
  }
  if kind == CarouselControl<EmptyView>.self {
    return "Carousel"
  }
  if kind == ChecklistControl.self {
    return "Checklist"
  }
  if kind == TableControl.self {
    return "Table"
  }
  if kind == TreeControl.self {
    return "Tree"
  }
  if kind == SearchPanelControl<EmptyView>.self {
    return "SearchPanel"
  }
  if kind == QuestionsControl<EmptyView>.self {
    return "Questions"
  }
  if kind == PaginationControl.self {
    return "Pagination"
  }
  if kind == NavElement.self || kind == TabsElement.self {
    return "TabBar"
  }
  let reflected = String(describing: kind)
  return reflected.firstIndex(of: "<").map { String(reflected[..<$0]) } ?? reflected
}

/// The roles a kind named `swift` may describe as: the name with its leading capitals
/// lowercased, but for a view that draws kinds of other names.
func roles(ofKindNamed swift: String) -> [String] {
  let capitals = swift.prefix(while: \.isUppercase)
  return rolesOfRenamedKinds[swift]
    ?? [capitals.lowercased() + swift[capitals.endIndex...]]
}

/// The roles of each view that is not named after the kinds it draws.
private let rolesOfRenamedKinds = [
  "ANSIText": ["ansi"], "DocumentView": ["doc"], "KeyCaps": ["kbd"],
  "KeyValueView": ["kv"], "MarkdownView": ["md"], "MenuBar": ["menubar"],
  "OneTimeCodeField": ["otp"], "Pagination": ["pager"], "Picker": ["select"],
  "ScrollView": ["scroll"], "SearchPanel": ["picker"], "SplitView": ["split"],
  "StatusItem": ["seg"], "TabBar": ["nav", "tabs"], "Toggle": ["switch"],
]

/// The props `kind` states, in its order.
func statedProps<Kind: KindView>(_ kind: Kind.Type) -> [StatedProp] {
  kind.props.map { prop in
    StatedProp(
      name: prop.name,
      kinds: prop.kinds,
      names: prop.names,
      fields: prop.fields,
      isKeyed: prop.isKeyed
    )
  }
}

/// A prop as a kind states it.
struct StatedProp: Equatable {
  let name: String
  let kinds: PropKinds
  let names: Set<String>
  let fields: Set<String>
  var isKeyed = false
}

/// The props every kind takes, as the SDK's modifiers name them on the wire: what a page's
/// `common:` may list.
let referenceCommonProps: Set<String> = [
  "actions", "aria", "basis", "grow", "hidden", "hovercard", "href", "key", "mark", "max",
  "min", "role", "shrink", "title", "tone",
]

/// The common props ``CommonProps`` holds, each reference name beside its Swift name, in
/// its order. `min.w` is the `w` field of the reference's `min`.
let commonPropsTable: [TableProp] = [
  TableProp("role", "role", .string),
  TableProp("tone", "tone", .name, names: SharedSpellings.tone),
  TableProp("mark", "mark", .name, names: SharedSpellings.mark),
  TableProp("title", "help", .string),
  TableProp("aria", "accessibilityLabel", .string),
  TableProp("href", "link", .string),
  TableProp("hidden", "hidden", .bool),
  TableProp("grow", "grow", .number),
  TableProp("shrink", "shrink", .number),
  TableProp(
    "basis", "basis", [.name, .record],
    names: SharedSpellings.basisNames, fields: SharedSpellings.basisFields),
  TableProp("min.w", "minWidth", .record, fields: SharedSpellings.extentFields),
  TableProp("min.h", "minHeight", .record, fields: SharedSpellings.extentFields),
  TableProp("max.w", "maxWidth", .record, fields: SharedSpellings.extentFields),
  TableProp("max.h", "maxHeight", .record, fields: SharedSpellings.extentFields),
]

/// The common props that are not in ``CommonProps``, each with where it is instead.
let commonPropsElsewhere: [String: String] = [
  "actions": "left out: pointer actions arrive with events",
  "hovercard": "left out: a modifier cannot add a slot to the node",
  "key": "the node's key, from `.id(_:)`",
]

/// A kind with no drawing of its own, so it always draws the fallback box: the sample of a
/// test about that box, which holds whichever kinds have drawings.
struct Fixture<Content: View, End: View>: KindView {
  static var role: String { "fixture" }
  static var cells: KindCells { .fallback }
  static var props: [KindProp<Self>] {
    [KindProp("title", \.title)]
  }

  var title: String
  private let content: Content
  private let end: End

  var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {
      LabeledSlot("end", end)
      Slot(content)
    }
  }

  init(_ title: String, @ViewBuilder content: () -> Content, @ViewBuilder end: () -> End)
  {
    self.title = title
    self.content = content()
    self.end = end()
  }
}

extension Fixture where End == TesseraCore.EmptyView {
  init(_ title: String, @ViewBuilder content: () -> Content) {
    self.init(title, content: content) {}
  }
}

/// How many of `kinds` draw the fallback box.
func fallbackCount(_ kinds: [any KindView.Type]) -> Int {
  kinds.count { $0.cells == .fallback }
}

/// The described node `view` becomes as the root of a surface.
@MainActor
func describedRoot<Root: View>(_ view: Root) throws -> DescribedNode {
  let graph = ViewGraph(root: { view }, size: TerminalSize(columns: 40, rows: 12))
  graph.layoutIfNeeded()
  return try #require(graph.describedNodes().first)
}

/// The look each `role` in `view` is sent as, its `variant`, from the top.
@MainActor
func sentLooks<Root: View>(of role: String, in view: Root) -> [DescriptionValue?] {
  let graph = ViewGraph(root: { view }, size: TerminalSize(columns: 60, rows: 24))
  graph.layoutIfNeeded()
  return graph.diagnostics.nodes.compactMap(\.viewDescription)
    .filter { $0.role == role }
    .map { $0.props["variant"] }
}

/// The text `view` draws at `columns` by `rows`, each line's trailing spaces trimmed.
@MainActor
func drawnText<Root: View>(_ view: Root, columns: Int, rows: Int) -> String {
  drawnText(
    of: ViewGraph(root: { view }, size: TerminalSize(columns: columns, rows: rows)),
    columns: columns, rows: rows)
}

/// The text `graph`, a surface of `columns` by `rows`, draws now, each line's trailing
/// spaces trimmed.
@MainActor
func drawnText(of graph: ViewGraph, columns: Int, rows: Int) -> String {
  var buffer = Buffer(size: TerminalSize(columns: columns, rows: rows))
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  return (0..<rows)
    .map { row in
      let line = (0..<columns)
        .map { column -> String in
          switch buffer[row, column].content {
          case .grapheme(let grapheme): grapheme
          case .continuation: ""
          default: " "
          }
        }
        .joined()
      return String(line.reversed().drop { $0 == " " }.reversed())
    }
    .joined(separator: "\n")
}

/// Checks `page`'s kinds against `table`, and `samples`, which together set every prop
/// and fill every slot, against both.
///
/// The kinds are the table's, in its order, each with the role its Swift name gives and
/// the record its kind page states. Each states the table's props, in its order, under
/// the kind's names, with the table's value kinds, Swift cases and fields, and none of
/// the common ones. The samples describe exactly those props and slots, with values the props
/// state.
@MainActor
func checkTable(_ table: [KindTableRow], page: KindPage, samples: [any View]) throws {
  let kinds = try #require(page.index, "\(page.indexName) is missing").kinds
  #expect(kinds.map(swiftName) == table.map { swiftName($0.kind) })
  let records = table.map { row in
    KindRecord(
      wire: row.reference,
      swift: swiftName(row.kind),
      cells: row.kind.cells.rawValue,
      described: true
    )
  }
  #expect(records.sorted() == documentedKinds(of: page))
  var describedProps: [String: Set<String>] = [:]
  var describedSlots: [String: Set<String>] = [:]
  for sample in samples {
    let node = try describedRoot(sample)
    let description = try #require(node.viewDescription)
    let row = try #require(table.first { $0.kind.role == description.role })
    let stated = statedProps(row.kind)
    for (name, value) in description.props {
      describedProps[description.role, default: []].insert(name)
      let prop = try #require(stated.first { $0.name == name }, "\(row).\(name)")
      check(value, of: prop, at: "\(row).\(name)")
    }
    describedSlots[description.role, default: []].formUnion(node.slots.keys)
    if let kind = sample as? any KindView {
      checkSwiftNames(of: kind)
    }
  }
  for row in table {
    let swift = swiftName(row.kind)
    #expect(roles(ofKindNamed: swift).contains(row.kind.role), "\(swift)'s role")
    let expected = row.props.map { prop in
      StatedProp(
        name: prop.name,
        kinds: prop.kinds,
        names: Set(prop.names.values),
        fields: Set(prop.fields.values),
        isKeyed: prop.isKeyed
      )
    }
    #expect(statedProps(row.kind) == expected, "\(row)'s props")
    #expect(
      row.common.isDisjoint(with: row.props.flatMap(\.references)),
      "\(row) lists a common prop"
    )
    #expect(
      row.common.isSubset(of: referenceCommonProps),
      "\(row) lists \(row.common.subtracting(referenceCommonProps)) as common"
    )
    let role = row.kind.role
    #expect(describedProps[role, default: []] == Set(row.props.map(\.name)), "\(row)")
    #expect(describedSlots[role, default: []] == Set(row.slots.values), "\(row)'s slots")
  }
}

/// Checks that every prop of `kind` describes in its value's Swift names: a record's fields
/// are the stored properties of a structure (a flag stored as `isOpen` is the field `open`),
/// a case with a payload is a record of the case's name holding the payload, a case without
/// one is the case's name, the labels of a payload of several values are the fields of its
/// record (each unlabeled value takes one other name), a structure that only wraps one
/// value describes as that value, a structure that stores its form as an enumeration
/// describes the form's case as one of its fields, and one that stores a `role` and a
/// `style` describes the two as its `variant`.
private func checkSwiftNames<Kind: KindView>(of kind: Kind) {
  for prop in Kind.props {
    if let described = prop.value(kind) {
      checkSwiftNames(
        described, of: prop.swiftValue(kind), at: "\(Kind.self).\(prop.name)")
    }
  }
}

private func checkSwiftNames(
  _ described: DescriptionValue, of value: Any, at path: String
) {
  let mirror = Mirror(reflecting: value)
  switch (mirror.displayStyle, described) {
  case (.optional?, _):
    if let wrapped = mirror.children.first?.value {
      checkSwiftNames(described, of: wrapped, at: path)
    }
  case (_, _) where value is JSONValue:
    break
  case (.collection?, .list(let elements)), (.set?, .list(let elements)):
    for (index, (element, child)) in zip(elements, mirror.children).enumerated() {
      checkSwiftNames(element, of: child.value, at: "\(path)[\(index)]")
    }
  case (.dictionary?, .record(let fields)):
    for child in mirror.children {
      let pair = Mirror(reflecting: child.value).children.map(\.value)
      if let key = pair.first as? String, let field = fields[key] {
        checkSwiftNames(field, of: pair[1], at: "\(path).\(key)")
      }
    }
  case (.enum?, .record(let fields)):
    let payload = mirror.children.first
    #expect(
      fields.keys.map { swiftLabel($0, of: value) } == [payload?.label],
      "\(path) is not \(value)'s case")
    if let payload, let field = fields.first?.value {
      checkSwiftNames(field, of: payload.value, at: "\(path).\(payload.label ?? "")")
    }
  case (.enum?, .name(let name)):
    // The host calls the sides of the window left and right.
    if mirror.children.isEmpty,
      !(value is CustomStringConvertible || value is OverlaySide)
    {
      #expect(name == "\(value)", "\(path) is not \(value)'s case")
    } else if let payload = mirror.children.first {
      Issue.record(
        "\(path): the case \(payload.label ?? "") describes without its payload")
    }
  case (.enum?, _) where !mirror.children.isEmpty:
    let label = mirror.children.first?.label ?? ""
    Issue.record("\(path): the case \(label) is not a record of its payload")
  case (.struct?, _) where wraps(mirror, described) && !(value is Spans):
    checkSwiftNames(described, of: mirror.children.first?.value ?? (), at: path)
  case (.struct?, .record(let fields)), (.tuple?, .record(let fields)):
    var children: [String: Any] = [:]
    var forms: [String: Any] = [:]
    var unlabeled = 0
    for child in mirror.children {
      guard let label = child.label, !label.hasPrefix(".") else {
        unlabeled += 1
        continue
      }
      children[label] = child.value
      let form = Mirror(reflecting: child.value)
      if form.displayStyle == .enum, let payload = form.children.first?.label {
        forms[payload] = form.children.first?.value
      } else if form.displayStyle == .enum {
        forms["\(child.value)"] = ()
      }
    }
    for key in fields.keys.sorted() {
      let label = swiftLabel(key, of: value)
      let flag = "is" + label.prefix(1).uppercased() + label.dropFirst()
      if let child = children[label] ?? children[flag] ?? forms[label] {
        checkSwiftNames(fields[key] ?? .bool(false), of: child, at: "\(path).\(key)")
      } else if key == "variant", children["role"] != nil, children["style"] != nil {
        continue
      } else if key == "variant", children["isSquare"] != nil {
        // An avatar's look is sent from whether it is square.
        continue
      } else if unlabeled > 0 {
        unlabeled -= 1
      } else {
        Issue.record("\(path).\(key) is not a stored property of \(type(of: value))")
      }
    }
  default:
    break
  }
}

/// The Swift label of what a description of `value` holds under `key`: a host reads names of
/// its own for some of them.
private func swiftLabel(_ key: String, of value: Any) -> String {
  switch (value, key) {
  case (_, "act"): "action"
  case (is CodeMark, "wash"): "heat"
  case (is Chart, "last"): "lastValue"
  case (is Chart, "cols"): "columns"
  case (is ChartMark, "title"): "label"
  case (is ChartBar, "title"), (is ChartValue, "title"), (is ChartSegment, "title"):
    "help"
  default: key
  }
}

/// Whether `mirror`, a structure, only wraps one value that `described` is made from: it has
/// one stored property, and `described` is not a record holding it as a field.
private func wraps(_ mirror: Mirror, _ described: DescriptionValue) -> Bool {
  guard mirror.children.count == 1, let label = mirror.children.first?.label else {
    return false
  }
  if case .record(let fields) = described {
    return fields[label] == nil
  }
  return true
}

/// Checks that `value` is one `prop` states: one of its value kinds, and a name or a
/// record field, or a list of them, that it lists.
private func check(_ value: DescriptionValue, of prop: StatedProp, at path: String) {
  #expect(prop.kinds.contains(PropKinds(of: value)), "\(path) is \(PropKinds(of: value))")
  let elements: [DescriptionValue]
  if case .list(let values) = value {
    elements = values
  } else {
    elements = [value]
  }
  for element in elements {
    switch element {
    case .name(let name):
      #expect(prop.names.contains(name), "\(path) names \(name)")
    case .record(let fields) where !prop.isKeyed:
      #expect(Set(fields.keys).isSubset(of: prop.fields), "\(path) holds \(fields.keys)")
    default:
      break
    }
  }
}

/// What a headless terminal shows of a view: its rows of text, and the grid of styles under
/// them in the dialect of the design pages.
struct DrawnPicture {
  /// The screen's rows, trailing blanks trimmed.
  var rows: [String]
  /// The styled grid, the style rows and their legend.
  var styles: String

  /// The rows joined by newlines.
  var text: String {
    rows.joined(separator: "\n")
  }
}

/// How a picture is drawn: with the probe palette, which names each colour by its role, in a
/// dark or a light terminal's own colours at 16 colours or in true colour, or with no
/// colour, and in the Unicode, the Nerd Font or the ASCII glyphs.
enum PictureProfile {
  case ascii
  case dark
  case dark16
  case light
  case light16
  case nerdFont
  case noColor
  case roles
  case unicode

  fileprivate var terminal: TerminalProfile {
    switch self {
    case .ascii: TerminalProfile(colors: .truecolor, glyphs: .ascii, theme: .probe)
    case .dark: TerminalProfile(colors: .truecolor, theme: .dark)
    case .dark16: TerminalProfile(colors: .ansi16, theme: .dark)
    case .light: TerminalProfile(colors: .truecolor, theme: .light)
    case .light16: TerminalProfile(colors: .ansi16, theme: .light)
    case .nerdFont: TerminalProfile(colors: .truecolor, glyphs: .nerdFont, theme: .probe)
    case .noColor: TerminalProfile(colors: .none)
    case .roles, .unicode: TerminalProfile(colors: .truecolor, theme: .probe)
    }
  }
}

private final class PictureBox {
  var picture: DrawnPicture?
}

/// `content` drawn on a screen `columns` wide and `rows` tall.
@MainActor
func drawnPicture<Content: View>(
  _ content: Content, columns: Int, rows: Int, profile: PictureProfile = .roles
) async throws -> DrawnPicture {
  var registry = ApplicationRegistry()
  registry.register(
    "picture", viewports: [.custom(TerminalSize(columns: columns, rows: rows))]
  ) {
    ListViewApp { content }
  }
  let box = PictureBox()
  try await registry.entry(named: "picture").headless(
    .custom(TerminalSize(columns: columns, rows: rows)), profile.terminal
  ) { host in
    box.picture = DrawnPicture(
      rows: host.screenRows, styles: (try? host.screen.styledGridText()) ?? "")
  }
  return try #require(box.picture)
}

/// The size a ``MeasuringProbe``'s child last measured.
private final class Measurement {
  var size = TerminalSize(columns: 0, rows: 0)
}

/// Measures its one child under `proposal`.
private struct MeasuringProbe: Layout {
  let proposal: ProposedSize
  let measurement: Measurement

  func sizeThatFits(_ offered: ProposedSize, subviews: Subviews) -> TerminalSize {
    measurement.size = subviews[0].sizeThatFits(proposal)
    return measurement.size
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {}
}

/// What `view` measures under `proposal`.
@MainActor
func measuredSize(_ view: some View, _ proposal: ProposedSize) -> TerminalSize {
  let measurement = Measurement()
  let probe = MeasuringProbe(proposal: proposal, measurement: measurement)
  _ = drawnText(probe { view }, columns: 40, rows: 10)
  return measurement.size
}

/// The screen `root` draws at `columns` by `rows` on a terminal of `profile`.
@MainActor
func screen<Root: View>(
  of root: @escaping @MainActor () -> Root,
  columns: Int,
  rows: Int,
  profile: TerminalProfile = TerminalProfile()
) async throws -> ScreenGrid {
  try await listScreen(
    of: { ListViewApp(root) }, columns: columns, rows: rows, profile: profile)
}

/// The violations a check found, handed out of a host's closure.
@MainActor
final class Found {
  var violations: [Violation] = []
}

/// The violations of every invariant rule when `root` is shown at `columns` by `rows`.
@MainActor
func violations<Root: View>(
  of root: @escaping @MainActor () -> Root,
  columns: Int,
  rows: Int
) async throws -> [Violation] {
  var registry = ApplicationRegistry()
  registry.register("view", viewports: [.desktop]) { ListViewApp(root) }
  let found = Found()
  try await registry.withHeadlessHost(
    "view", at: .custom(TerminalSize(columns: columns, rows: rows))
  ) { host in
    found.violations = host.violations(of: CheckRule.allCases)
  }
  return found.violations
}

/// The violations of `found` that fail a check; the warnings do not.
func errors(in found: [Violation]) -> [Violation] {
  found.filter { $0.severity == CheckRule.Severity.error.rawValue }
}
