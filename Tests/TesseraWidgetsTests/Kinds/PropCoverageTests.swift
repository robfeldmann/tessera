import Foundation
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The props each kind page lists against the rows of its kind's table.
///
/// A kind page's `props:` is the reference's wire props for the kind: each prop the SDK's
/// builders write for it, and each the reference's own sample data sets that the SDK has
/// no builder for. A page lists a common prop for one of two reasons: the kind's builder
/// writes it as a prop of its own, such as a breadcrumb's `max` or a tool's `href`, or the
/// samples set it on the kind, as they set `actions`, `hidden` and `hovercard`. A prop of
/// the page is covered when a row of the kind's table names it among its references, or
/// when it is one the samples set that ``CommonProps`` holds, such as `hidden`. Otherwise
/// the kind lacks it and ``leftOut`` says so.
@Suite
struct `Prop coverage` {
  /// Every kind's table, whatever its page.
  private static let tables: [KindTableRow] = [
    chromeTable, dataTable, elTable, inputTable, layoutTable, listsTable, motionTable,
    textTable, workTable,
  ].flatMap(\.self)

  /// Each kind page's wire name and its listed props.
  private static let pages: [(wire: String, props: PropsList)] = documentedProps

  /// The common props a page lists because the reference's samples set them on the kind,
  /// not because its builder writes them as its own; those ``CommonProps`` holds need no
  /// row.
  private static let everyKindTakes: Set<String> = Set(["actions", "hidden", "hovercard"])
    .intersection(commonPropsTable.flatMap(\.references))

  /// The reference props a kind's table covers, by the kind's reference name, with those
  /// every view takes.
  private static var covered: [String: Set<String>] {
    Dictionary(
      uniqueKeysWithValues: tables.map { row in
        (row.reference, Set(row.props.flatMap(\.references)).union(everyKindTakes))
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
    for (wire, listed) in Self.pages {
      guard case .names(let props) = listed else {
        Issue.record(
          "`\(wire)`: `props:` is not a list of names; write an empty list as `props: []`"
        )
        continue
      }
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
      uniqueKeysWithValues: Self.pages.map { ($0.wire, Set($0.props.names)) })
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

/// The props the kinds lack, each kind's by its reference name, with why.
///
/// Each is a prop its kind page lists that no row of the kind's table names and that is
/// not one of the common props the samples set that ``CommonProps`` holds. A prop that
/// gains a row leaves this list, and the test fails until it does.
private let toastButton =
  "`Toast` has no button: the SDK's `onAction` sends its `action` and `label`"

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
  "editor": [
    "actions": "pointer actions arrive with events",
    "disabled": "`Editor` has no way to be disabled",
  ],
  "el": [
    "actions": "pointer actions arrive with events",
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
  "seg": ["actions": "pointer actions arrive with events"],
  "text": [
    "actions": "pointer actions arrive with events",
    "spend": "`Text` has no cost to show beside its spans",
  ],
  "toast": [
    "action": toastButton,
    "label": toastButton,
  ],
  "tool": ["access": "`Tool` has no access to show"],
]

/// Each kind page's wire name and the props its frontmatter lists, in the pages' order.
private let documentedProps: [(wire: String, props: PropsList)] = {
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
