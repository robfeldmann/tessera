import Foundation
import Testing

@testable import TesseraWidgets

/// The props each kind page lists against the rows of its kind's table.
///
/// A kind page's `props:` is the reference's wire props for the kind: each prop the SDK's
/// builders write for it, and each the reference's own sample data sets that the SDK has
/// no builder for. A page lists a common prop for one of two reasons: the kind's builder
/// writes it as a prop of its own, such as a breadcrumb's `max` or a picker's `title`, or the
/// samples set it on the kind, as they set `actions`, `hidden` and `hovercard`. A prop of
/// the page is covered when a row of the kind's table names it among its references, or
/// when it is one the samples set that ``CommonProps`` holds, such as `hidden`. Otherwise
/// the kind lacks it and ``leftOut`` says so.
@Suite
struct `Prop coverage` {
  /// Every kind's table, whatever its page.
  private static let tables: [KindTableRow] = [
    chromeTable, dataTable, inputTable, layoutTable, listsTable, motionTable, textTable,
    workTable,
  ].flatMap(\.self)

  /// Each kind page's wire names and its listed props.
  private static let pages: [(wires: [String], props: PropsList)] = documentedProps

  /// The common props a page lists because the reference's samples set them on the kind,
  /// not because its builder writes them as its own; those ``CommonProps`` holds need no
  /// row.
  private static let everyKindTakes: Set<String> = Set(["actions", "hidden", "hovercard"])
    .intersection(commonPropsTable.flatMap(\.references))

  /// The reference props a kind's table covers, by the kind's reference name, with those
  /// every view takes.
  private static var covered: [String: Set<String>] {
    let kinds = tables.map { ($0.reference, Set($0.props.flatMap(\.references))) }
    return Dictionary(uniqueKeysWithValues: kinds + layoutViewProps.map { ($0, $1) })
      .mapValues { $0.union(everyKindTakes) }
  }

  @Test
  func `every kind page has a row in its page's table and every row a page`() {
    let rows = Set(Self.tables.map(\.reference)).union(layoutViewProps.keys)
    let wires = Set(Self.pages.flatMap(\.wires))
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
    for (wires, listed) in Self.pages {
      let page = wires.joined(separator: ", ")
      guard case .names(let props) = listed else {
        Issue.record(
          "`\(page)`: `props:` is not a list of names; write an empty list as `props: []`"
        )
        continue
      }
      // A prop of a page with several kinds may belong to any of them.
      let named = Set(wires.flatMap { covered[$0] ?? [] })
      let excused = Set(wires.flatMap { leftOut[$0].map { Array($0.keys) } ?? [] })
      for prop in props where !named.contains(prop) && !excused.contains(prop) {
        Issue.record(
          """
          `\(page)`: the prop `\(prop)` has no row in its table and is not left out; \
          add a row, or list it in `leftOut` with a reason
          """)
      }
    }
  }

  @Test
  func `a prop left out is listed by its kind page and still missing from its table`() {
    let covered = Self.covered
    let listed = Dictionary(
      uniqueKeysWithValues: Self.pages.flatMap { page in
        page.wires.map { ($0, Set(page.props.names)) }
      })
    for (wire, excused) in leftOut.sorted(by: { $0.key < $1.key }) {
      guard let props = listed[wire] else {
        Issue.record("`\(wire)` is in `leftOut` but has no kind page")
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
            `\(wire)`: the prop `\(prop)` is covered now, by a row in its table or as a \
            common prop; remove it from `leftOut`
            """
          )
        }
      }
    }
  }
}

private let leftOut: [String: [String: String]] = [
  "avatar": ["variant": "every avatar has one shape"],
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
  "col": ["wrap": "a column has one line whatever it says"],
  "editor": [
    "actions": "pointer actions arrive with events",
    "disabled": "`Editor` has no way to be disabled",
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
  "seg": [
    "actions": "pointer actions arrive with events",
    "priority": "`layoutPriority(_:)` ranks a segment",
    "side": "a `Spacer` in the strip divides the two sides",
  ],
  "text": [
    "actions": "pointer actions arrive with events",
    "spend": "`Text` has no cost to show beside its spans",
  ],
]

/// Each kind page's wire names and the props its frontmatter lists, in the pages' order.
private let documentedProps: [(wires: [String], props: PropsList)] = {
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
    return (wire.split(separator: " ").map(String.init), listedProps(text))
  }
}()

/// What a kind page's `props:` holds.
private enum PropsList {
  /// Neither a block of `- name` lines at the margin nor `[]`: no key, no items, or items
  /// indented.
  case missing
  /// A block of `- name` lines at the margin, or `[]`.
  case names([String])

  var names: [String] {
    if case .names(let names) = self {
      return names
    }
    return []
  }
}

/// The `props:` list in `text`'s frontmatter.
private func listedProps(_ text: String) -> PropsList {
  var names: [String] = []
  var found = false
  var inList = false
  for line in text.split(whereSeparator: \.isNewline).dropFirst() {
    if line == "---" {
      break
    }
    if line == "props: []" {
      found = true
    } else if inList, line.hasPrefix("- ") {
      found = true
      names.append(String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces))
    }
    inList = line == "props:" || (inList && line.hasPrefix("- "))
  }
  return found ? .names(names) : .missing
}
