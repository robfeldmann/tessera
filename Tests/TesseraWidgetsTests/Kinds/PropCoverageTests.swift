import Foundation
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The props each kind page lists against the rows of its kind's table.
///
/// A kind page's `props:` is the reference's wire props for the kind: each prop the SDK's
/// builders write for it, and each the reference's own sample data sets that the SDK has
/// no builder for, other than the common props every kind takes through ``CommonProps``
/// (`key` too, from `.id(_:)`), which the SDK's modifiers set on any kind. A prop of the
/// page is covered when a row of the kind's table names it among its references or it is
/// one of those, and otherwise the kind lacks it and ``leftOut`` says so.
@Suite
struct `Prop coverage` {
  /// Every kind's table, whatever its page.
  private static let tables: [KindTableRow] = [
    chromeTable, dataTable, elTable, inputTable, layoutTable, listsTable, motionTable,
    textTable, workTable,
  ].flatMap(\.self)

  /// Each kind page's wire name and its listed props.
  private static let pages: [(wire: String, props: [String])] = documentedProps

  /// The props every kind takes: the reference names of the common props ``CommonProps``
  /// holds, `min` and `max` for their `w` and `h`, and `key`.
  private static let everyKind: Set<String> = Set(
    commonPropsTable.flatMap(\.references).map { String($0.split(separator: ".")[0]) }
  ).union(["key"])

  /// The reference props a kind's table covers, by the kind's reference name.
  private static var covered: [String: Set<String>] {
    Dictionary(
      uniqueKeysWithValues: tables.map { row in
        (row.reference, Set(row.props.flatMap(\.references)).union(everyKind))
      })
  }

  @Test
  func `every kind page has a row in its page's table and every row a page`() {
    let rows = Set(Self.tables.map(\.reference))
    let wires = Set(Self.pages.map(\.wire))
    for wire in wires.subtracting(rows).sorted() {
      Issue.record("`\(wire)` has a kind page and no table row")
    }
    for wire in rows.subtracting(wires).sorted() {
      Issue.record("`\(wire)` has a table row and no kind page")
    }
  }

  @Test
  func `a prop a kind page lists has a row in the kind's table or is left out`() {
    let covered = Self.covered
    for (wire, props) in Self.pages {
      let named = covered[wire] ?? []
      let excused = leftOut[wire] ?? [:]
      for prop in props where !named.contains(prop) && excused[prop] == nil {
        Issue.record(
          """
          `\(wire)`: the prop `\(prop)` has no row in its table and is not left out; \
          add a row, or list it in `leftOut` with a reason
          """)
      }
    }
  }

  @Test
  func `a prop left out is listed by its kind page and still missing from its table`() {
    let covered = Self.covered
    let listed = Dictionary(
      uniqueKeysWithValues: Self.pages.map { ($0.wire, Set($0.props)) })
    for (wire, excused) in leftOut.sorted(by: { $0.key < $1.key }) {
      guard let props = listed[wire] else {
        Issue.record("`\(wire)` is left out of but has no kind page")
        continue
      }
      let named = covered[wire] ?? []
      for prop in excused.keys.sorted() {
        if !props.contains(prop) {
          Issue.record(
            "`\(wire)`: the left-out prop `\(prop)` is not in its page's props")
        } else if named.contains(prop) {
          Issue.record(
            """
            `\(wire)`: the prop `\(prop)` has a row in its table now; remove it from \
            `leftOut`
            """
          )
        }
      }
    }
  }
}

/// The props the kinds lack, each kind's by its reference name, with why.
///
/// Each is a prop its kind page lists that no row of the kind's table names. A prop that
/// gains a row leaves this list, and the test fails until it does.
private let leftOut: [String: [String: String]] = [
  "agent": ["hovercard": "a modifier cannot add a slot to the node"],
  "button": ["actions": "pointer actions arrive with events"],
  "card": [
    "expansion": "a card in a chips row has no full text to carry",
    "kind": "a card in a chips row has no kind of attachment to carry",
  ],
  "chart": [
    "frontier": "the scatter chart: `ChartData` has no scatter case",
    "points": "the scatter chart: `ChartData` has no scatter case",
    "selected": "the scatter chart: `ChartData` has no scatter case",
    "xLabel": "the scatter chart: `ChartData` has no scatter case",
    "xLog": "the scatter chart: `ChartData` has no scatter case",
    "xUnit": "the scatter chart: `ChartData` has no scatter case",
    "yLabel": "the scatter chart: `ChartData` has no scatter case",
    "yUnit": "the scatter chart: `ChartData` has no scatter case",
  ],
  "col": ["hidden": "no modifier keeps a view mounted without laying it out"],
  "editor": [
    "actions": "pointer actions arrive with events",
    "disabled": "`Editor` has no way to be disabled",
    "hidden": "no modifier keeps a view mounted without laying it out",
  ],
  "el": [
    "actions": "pointer actions arrive with events",
    "hidden": "no modifier keeps a view mounted without laying it out",
    "hovercard": "a modifier cannot add a slot to the node",
  ],
  "image": ["actions": "pointer actions arrive with events"],
  "input": ["typeahead": "`Input` has no typeahead"],
  "item": ["actions": "pointer actions arrive with events"],
  "kbd": ["actions": "pointer actions arrive with events"],
  "picker": [
    "anchor": "a picker is placed by its surface, not at a caret",
    "completion": "a picker has no completion to show after the query",
    "flow": "a picker's rows run one way, down",
    "modal": "a picker is always modal",
    "search": "a picker's search is its query and nothing else",
  ],
  "row": ["hidden": "no modifier keeps a view mounted without laying it out"],
  "seg": ["actions": "pointer actions arrive with events"],
  "text": [
    "actions": "pointer actions arrive with events",
    "hidden": "no modifier keeps a view mounted without laying it out",
    "spend": "`Text` has no cost to show beside its spans",
  ],
  "toast": [
    "action": "the reference's page does not list it; the SDK sends it for a button",
    "label": "the reference's page does not list it; the SDK sends it for a button",
  ],
  "tool": ["access": "`Tool` has no access to show"],
]

/// Each kind page's wire name and the props its frontmatter lists, in the pages' order.
private let documentedProps: [(wire: String, props: [String])] = {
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
    guard let wire = frontmatter(text)["wire"] else {
      return nil
    }
    return (wire, listedProps(text))
  }
}()

/// The items of the `props:` list in `text`'s frontmatter: a block of `- name` lines, or
/// none when the list is written `[]`.
private func listedProps(_ text: String) -> [String] {
  var names: [String] = []
  var inList = false
  for line in text.split(whereSeparator: \.isNewline).dropFirst() {
    if line == "---" {
      break
    }
    if inList, line.hasPrefix("- ") {
      names.append(String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces))
    } else {
      inList = line == "props:"
    }
  }
  return names
}
