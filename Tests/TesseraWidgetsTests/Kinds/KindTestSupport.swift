import Foundation
import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// One kind of a reference page as its page lists it: its props with the value kinds each
/// takes, its named slots, and the common props its table repeats.
struct KindTableRow: CustomTestStringConvertible, Sendable {
  /// The kind's name in the reference.
  let wire: String
  /// The kind's own props and the value kinds each can hold.
  let props: [String: PropKinds]
  /// The kind's named slots, such as `head` and `end`.
  let slots: Set<String>
  /// Props every kind takes that the kind's table also lists, such as `tone` or `key`.
  let common: Set<String>

  var testDescription: String { wire }

  init(
    _ wire: String,
    props: [String: PropKinds] = [:],
    slots: Set<String> = [],
    common: Set<String> = []
  ) {
    self.wire = wire
    self.props = props
    self.slots = slots
    self.common = common
  }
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

  static func < (lhs: Self, rhs: Self) -> Bool {
    lhs.wire < rhs.wire
  }
}

/// A kind page's record with the reference page it belongs to.
struct DocumentedKind: Sendable {
  let page: String
  let record: KindRecord
}

/// Every kind page in `docs/design/kinds/`.
let documentedKinds: [DocumentedKind] = {
  let root = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .deletingLastPathComponent()
  let directory = root.appending(path: "docs/design/kinds")
  let files = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
  return files.filter { $0.hasSuffix(".md") }.sorted().compactMap { file in
    guard
      let text = try? String(contentsOf: directory.appending(path: file), encoding: .utf8)
    else {
      return nil
    }
    let fields = frontmatter(text)
    guard let page = fields["page"] else {
      return nil
    }
    return DocumentedKind(
      page: page,
      record: KindRecord(
        wire: fields["wire"] ?? "",
        swift: fields["swift"] ?? "",
        cells: fields["cells"] ?? "",
        described: fields["described"] == "true"
      )
    )
  }
}()

/// The kind pages of `page`.
func documentedKinds(of page: KindPage) -> [KindRecord] {
  documentedKinds.filter { $0.page == page.rawValue }.map(\.record).sorted()
}

private func frontmatter(_ text: String) -> [String: String] {
  let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
  guard lines.first == "---" else {
    return [:]
  }
  var fields: [String: String] = [:]
  for line in lines.dropFirst() {
    if line == "---" {
      break
    }
    guard let colon = line.firstIndex(of: ":") else {
      continue
    }
    let key = line[..<colon].trimmingCharacters(in: .whitespaces)
    fields[key] = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
  }
  return fields
}

/// The record `kind`'s code states: its role, its Swift name, its cells, and that it is
/// described.
func codedRecord(_ kind: any KindView.Type) -> KindRecord {
  let reflected = String(describing: kind)
  let swift = reflected.firstIndex(of: "<").map { String(reflected[..<$0]) } ?? reflected
  return KindRecord(
    wire: kind.role,
    swift: swift,
    cells: kind.cells.rawValue,
    described: true
  )
}

/// The props `kind` states, with the value kinds each can hold.
func statedProps<Kind: KindView>(_ kind: Kind.Type) -> [String: PropKinds] {
  Dictionary(uniqueKeysWithValues: kind.props.map { ($0.name, $0.kinds) })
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

/// The text `view` draws at `columns` by `rows`, each line's trailing spaces trimmed.
@MainActor
func drawnText<Root: View>(_ view: Root, columns: Int, rows: Int) -> String {
  let size = TerminalSize(columns: columns, rows: rows)
  let graph = ViewGraph(root: { view }, size: size)
  var buffer = Buffer(size: size)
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

/// Checks `kinds` against `table`: the same kinds in the reference's order, each stating the
/// table's own props with their value kinds and none of the common ones, and `samples`, which
/// together set every prop and fill every slot, describing exactly those props and slots.
@MainActor
func checkTable(
  _ table: [KindTableRow],
  kinds: [any KindView.Type],
  samples: [any View]
) throws {
  #expect(kinds.map(codedRecord).map(\.wire) == table.map(\.wire))
  var describedProps: [String: Set<String>] = [:]
  var describedSlots: [String: Set<String>] = [:]
  for sample in samples {
    let node = try describedRoot(sample)
    let description = try #require(node.viewDescription)
    for (name, value) in description.props {
      describedProps[description.role, default: []].insert(name)
      let row = table.first { $0.wire == description.role }
      let expected = try #require(row?.props[name], "\(description.role).\(name)")
      #expect(
        expected.contains(PropKinds(of: value)),
        "\(description.role).\(name) is \(PropKinds(of: value)), not \(expected)"
      )
    }
    describedSlots[description.role, default: []].formUnion(node.slots.keys)
  }
  for row in table {
    let kind = try #require(kinds.first { $0.role == row.wire })
    let stated = statedProps(kind)
    #expect(stated == row.props, "\(row.wire)'s props")
    #expect(row.common.isDisjoint(with: stated.keys), "\(row.wire) states a common prop")
    #expect(describedProps[row.wire, default: []] == Set(row.props.keys), "\(row.wire)")
    #expect(describedSlots[row.wire, default: []] == row.slots, "\(row.wire)'s slots")
  }
}
