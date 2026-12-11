import InlineSnapshotTesting
import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore
import Testing

@testable import TesseraLayout

/// Three texts, one for each letter.
private typealias Items = ForEach<[String], String, TupleView<Text>>

private func items(_ names: [String] = ["a", "b", "c"]) -> Items {
  ForEach(names, id: \.self) { Text($0) }
}

/// A view whose body is a list: a text before the items.
private struct Grouped: View {
  var body: some View {
    Text("<")
    items()
  }
}

/// A wrapper around a list of three texts, named for the table.
private struct ListWrapper {
  let name: String
  let wrap: (Items) -> AnyView
}

@MainActor
private let listWrappers: [ListWrapper] = [
  ListWrapper(name: "none") { AnyView($0) },
  ListWrapper(name: "bold") { AnyView($0.bold()) },
  ListWrapper(name: "environment") { AnyView($0.environment(\.lineLimit, 1)) },
  ListWrapper(name: "layoutPriority") { AnyView($0.layoutPriority(1)) },
  ListWrapper(name: "flex") { AnyView($0.flex(.min(1))) },
  ListWrapper(name: "id") { AnyView($0.id("items")) },
  ListWrapper(name: "EnvironmentReader") { list in
    AnyView(EnvironmentReader { _ in list })
  },
  ListWrapper(name: "frame") { AnyView($0.frame(width: 2)) },
  ListWrapper(name: "frame bounds") { AnyView($0.frame(minWidth: 2)) },
  ListWrapper(name: "padding") { AnyView($0.padding(leading)) },
  ListWrapper(name: "two wrappers") { AnyView($0.padding(leading).bold()) },
  ListWrapper(name: "if") { list in AnyView(conditional(true, list).bold()) },
  ListWrapper(name: "group") { _ in AnyView(Grouped().bold()) },
]

@ViewBuilder
private func conditional(_ flag: Bool, _ list: Items) -> some View {
  if flag {
    list
  }
}

/// What `root` draws in a 12 by 4 screen, each row's trailing spaces dropped and the rows
/// joined by `/`.
@MainActor
private func drawn<Root: View>(_ root: Root) -> String {
  let size = TerminalSize(columns: 12, rows: 4)
  let graph = ViewGraph(root: { root }, size: size)
  return drawnLines(of: graph, size: size)
    .map(trimmingTrailingSpaces)
    .reversed()
    .drop(while: \.isEmpty)
    .reversed()
    .joined(separator: "/")
}

@Test
@MainActor
func `each item of a wrapped list is a child of the stack around it`() {
  let rows = listWrappers.map { wrapper in
    let row = drawn(HStack(spacing: 1) { wrapper.wrap(items()) })
    let column = drawn(VStack(spacing: 0) { wrapper.wrap(items()) })
    return "\(wrapper.name): \(row) | \(column)"
  }
  assertInlineSnapshot(of: rows.joined(separator: "\n"), as: .lines) {
    """
    none: a b c | a/b/c
    bold: a b c | a/b/c
    environment: a b c | a/b/c
    layoutPriority: a b c | a/b/c
    flex: a b c | a/b/c
    id: a b c | a/b/c
    EnvironmentReader: a b c | a/b/c
    frame: a  b  c | a/b/c
    frame bounds: a  b  c | a/b/c
    padding:  a  b  c |  a/ b/ c
    two wrappers:  a  b  c |  a/ b/ c
    if: a b c | a/b/c
    group: < a b c | </a/b/c
    """
  }
}

@Test
@MainActor
func `an empty wrapped list takes no room unless a frame or padding sizes nothing`() {
  #expect(
    drawn(
      HStack(spacing: 1) {
        Text("x")
        items([]).bold()
        Text("y")
      }) == "x y")
  #expect(
    drawn(
      HStack(spacing: 1) {
        Text("x")
        items([]).padding(1).bold()
        Text("y")
      })
      == "x    y")
}

@Test
@MainActor
func `each item of a wrapped list reads the wrapper's layout values`() {
  let reads = LayoutValueReads()
  let graph = ViewGraph(
    root: {
      ValueRecording(reads: reads) {
        items().layoutPriority(3).bold()
        Text("d")
      }
    },
    size: TerminalSize(columns: 12, rows: 2)
  )
  graph.layoutIfNeeded()
  #expect(reads.priorities == [3, 3, 3, 0])
}

@Test
@MainActor
func `a wrapped list's node frames hold each item where the stack put it`() throws {
  let graph = ViewGraph(
    root: { HStack(spacing: 1) { items().padding(leading).bold() } },
    size: TerminalSize(columns: 12, rows: 2)
  )
  graph.layoutIfNeeded()
  let texts = graph.diagnostics.nodes.filter { $0.viewType == "TesseraCore.Text" }
  #expect(
    texts.map(\.frame) == [
      Rect(column: 1, row: 0, columns: 1, rows: 1),
      Rect(column: 4, row: 0, columns: 1, rows: 1),
      Rect(column: 7, row: 0, columns: 1, rows: 1),
    ])
  let padding = try #require(
    graph.diagnostics.nodes.first {
      $0.viewType.hasPrefix("TesseraLayout._LayoutContainer<")
        && $0.viewType.contains("_PaddingLayout")
    })
  #expect(padding.frame == Rect(column: 0, row: 0, columns: 8, rows: 1))
}

/// What a ``ValueRecording`` layout read from its subviews, in order.
private final class LayoutValueReads {
  var priorities: [Int] = []
}

/// A layout that records each subview's priority and stacks them in a row.
private struct ValueRecording: Layout {
  let reads: LayoutValueReads

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    reads.priorities = subviews.map(\.priority)
    return TerminalSize(columns: subviews.count, rows: 1)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    for (offset, subview) in subviews.enumerated() {
      subview.place(
        at: TerminalPosition(
          column: bounds.origin.column + offset, row: bounds.origin.row),
        proposal: ProposedSize(width: 1, height: 1))
    }
  }
}

private let leading = EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 0)

private func trimmingTrailingSpaces(_ line: String) -> String {
  String(line.reversed().drop { $0 == " " }.reversed())
}
