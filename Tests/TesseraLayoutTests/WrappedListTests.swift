import InlineSnapshotTesting
import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore
import Testing

@testable import TesseraLayout

/// Three texts, one for each letter.
private typealias Items = ForEach<[String], String, TupleView<TextRows>>

private func items(_ names: [String] = ["a", "b", "c"]) -> Items {
  ForEach(names, id: \.self) { TextRows($0) }
}

/// A view whose body is a list: a text before the items.
private struct Grouped: View {
  var body: some View {
    TextRows("<")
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
  ListWrapper(name: "grow") {
    AnyView($0.layoutValue(key: StackShare.self, value: StackShare(grow: 1)))
  },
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

/// What `root` draws in a screen 12 columns wide and `rows` rows tall, each row's trailing
/// spaces dropped, trailing empty rows dropped, and the rows joined by `/`.
@MainActor
private func drawn<Root: View>(_ root: Root, rows: Int = 4) -> String {
  let size = TerminalSize(columns: 12, rows: rows)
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
    let row = drawn(HStack(alignment: .top, spacing: 1) { wrapper.wrap(items()) })
    let column = drawn(VStack(spacing: 0) { wrapper.wrap(items()) })
    return "\(wrapper.name): \(row) | \(column)"
  }
  assertInlineSnapshot(of: rows.joined(separator: "\n"), as: .lines) {
    """
    none: a b c | a/b/c
    bold: a b c | a/b/c
    environment: a b c | a/b/c
    layoutPriority: a b c | a/b/c
    grow: a    b   c | a/b/c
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
      HStack(alignment: .top, spacing: 1) {
        TextRows("x")
        items([]).bold()
        TextRows("y")
      }) == "x y")
  #expect(
    drawn(
      HStack(alignment: .top, spacing: 1) {
        TextRows("x")
        items([]).padding(1).bold()
        TextRows("y")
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
        TextRows("d")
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
    root: { HStack(alignment: .top, spacing: 1) { items().padding(leading).bold() } },
    size: TerminalSize(columns: 12, rows: 2)
  )
  graph.layoutIfNeeded()
  let texts = graph.diagnostics.nodes.filter { $0.viewType == "TesseraCore.TextRows" }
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

@Test
@MainActor
func
  `a border or overlay around several views stacks them and a border around none draws its ring`()
{
  let rows = [
    "border list: " + drawn(HStack(alignment: .top) { items().bold().border() }, rows: 6),
    "border body: " + drawn(HStack(alignment: .top) { Grouped().border() }, rows: 6),
    "border empty: "
      + drawn(
        HStack(alignment: .top, spacing: 1) {
          TextRows("x")
          items([]).bold().border()
          TextRows("y")
        }),
    "overlay list: "
      + drawn(
        VStack(alignment: .leading, spacing: 0) {
          items().bold().overlay { TextRows("!") }
          TextRows("z")
        }),
  ]
  assertInlineSnapshot(of: rows.joined(separator: "\n"), as: .lines) {
    """
    border list: ┌─┐/│a│/│b│/│c│/└─┘
    border body: ┌─┐/│<│/│a│/│b│/│c│/└─┘
    border empty: x ┌┐ y/  └┘
    overlay list: !/b/c/z
    """
  }
}

/// A column with `u` at its top and `v` at its bottom, however tall it is offered.
private func spread() -> some View {
  VStack(alignment: .leading, spacing: 0) {
    TextRows("u")
    Spacer()
    TextRows("v")
  }
}

@Test
@MainActor
func
  `one view under a border, a layer or a box slot keeps the whole region and its axis`()
{
  let rows = [
    "border: " + drawn(spread().frame(width: 6).border(), rows: 5),
    "overlay: " + drawn(spread().frame(width: 6).overlay { TextRows("!") }),
    "background: " + drawn(spread().frame(width: 6).background { TextRows("!") }),
    "box: " + drawn(Box { spread() }, rows: 5),
    "border divider: "
      + drawn(
        HStack(alignment: .top, spacing: 0) {
          TextRows("a")
          Divider().border()
          TextRows("b")
        }, rows: 3),
    "overlay divider: "
      + drawn(
        HStack(alignment: .top, spacing: 0) {
          TextRows("a")
          Divider().overlay { EmptyView() }
          TextRows("b")
        }, rows: 1),
    "background divider: "
      + drawn(
        HStack(alignment: .top, spacing: 0) {
          TextRows("a")
          Divider().background { EmptyView() }
          TextRows("b")
        }, rows: 1),
  ]
  assertInlineSnapshot(of: rows.joined(separator: "\n"), as: .lines) {
    """
    border: ┌──────────┐/│u         │/│          │/│v         │/└──────────┘
    overlay: !///v
    background: u///v
    box: ╭──────────╮/│ u        │/│          │/│ v        │/╰──────────╯
    border divider: a┌─┐b/ │││/ └─┘
    overlay divider: a│b
    background divider: a│b
    """
  }
}

@Test
@MainActor
func
  `the outermost of two equal layout values wins for one view and for each item of a list`()
{
  func priorities<Content: View>(@ViewBuilder _ content: @escaping () -> Content) -> [Int]
  {
    let reads = LayoutValueReads()
    let graph = ViewGraph(
      root: { ValueRecording(reads: reads) { content() } },
      size: TerminalSize(columns: 12, rows: 2)
    )
    graph.layoutIfNeeded()
    return reads.priorities
  }

  #expect(priorities { TextRows("a").layoutPriority(1).layoutPriority(3) } == [3])
  #expect(
    priorities {
      ForEach(["a", "b", "c"], id: \.self) { TextRows($0).layoutPriority(1) }
        .layoutPriority(
          3)
    }
      == [3, 3, 3])
}

@Test
@MainActor
func
  `a wrapped list that grows from one item to two and back lays out each count afresh`()
  throws
{
  var names = ["a"]
  let size = TerminalSize(columns: 12, rows: 1)
  let graph = ViewGraph(
    root: {
      HStack(alignment: .top, spacing: 1) {
        TextRows("x")
        items(names).padding(leading).bold()
        TextRows("y")
      }
    },
    size: size
  )

  func state() throws -> String {
    graph.layoutIfNeeded()
    let padding = try #require(
      graph.diagnostics.nodes.first {
        $0.viewType.hasPrefix("TesseraLayout._LayoutContainer<")
          && $0.viewType.contains("_PaddingLayout")
      })
    let line = drawnLines(of: graph, size: size).map(trimmingTrailingSpaces).joined()
    return "\(line) padding=\(padding.frame.origin.column)+\(padding.frame.size.columns)"
  }

  var states = [try state()]
  for next in [["a", "b"], ["a"]] {
    names = next
    graph.update()
    states.append(try state())
  }
  #expect(
    states == ["x  a y padding=2+2", "x  a  b y padding=2+5", "x  a y padding=2+2"])
}

@Test
@MainActor
func `a layout pass visits each node of a chain of layout modifiers once`() {
  func visits(depth: Int) -> Int {
    var content = AnyView(TextRows("a"))
    for _ in 0..<depth {
      content = AnyView(content.padding(leading))
    }
    let graph = ViewGraph(
      root: { HStack(alignment: .top) { content } },
      size: TerminalSize(columns: 80, rows: 1)
    )
    graph.layoutIfNeeded()
    return graph.subviewSpreadVisits
  }

  let shallow = visits(depth: 8)
  let deep = visits(depth: 32)
  #expect(deep - shallow == 3 * (shallow - visits(depth: 0)))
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
