import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore
import Testing

@testable import TesseraLayout

private struct Composite: View {
  var body: some View {
    TextRows("Ship one thing")
  }
}

/// A wrapper that is not a layout, named for the table.
private struct Wrapper {
  let name: String
  let wrap: (TextRows) -> AnyView
}

@MainActor
private let wrappers: [Wrapper] = [
  Wrapper(name: "bold") { AnyView($0.bold()) },
  Wrapper(name: "foreground") { AnyView($0.foreground(.ansi(.red))) },
  Wrapper(name: "style") { AnyView($0.style(Style(attributes: .italic))) },
  Wrapper(name: "tint") { AnyView($0.tint(.ansi(.blue))) },
  Wrapper(name: "environment") { AnyView($0.environment(\.lineLimit, 3)) },
  Wrapper(name: "lineLimit") { AnyView($0.lineLimit(3)) },
  Wrapper(name: "truncationMode") { AnyView($0.truncationMode(.tail)) },
  Wrapper(name: "grow") {
    AnyView($0.layoutValue(key: StackShare.self, value: StackShare(grow: 1)))
  },
  Wrapper(name: "layoutPriority") { AnyView($0.layoutPriority(1)) },
  Wrapper(name: "id") { AnyView($0.id("text")) },
  Wrapper(name: "AnyView") { AnyView($0) },
  Wrapper(name: "if") { text in AnyView(conditional(true, text)) },
  Wrapper(name: "else") { text in AnyView(conditional(false, text)) },
  Wrapper(name: "EnvironmentReader") { text in AnyView(EnvironmentReader { _ in text }) },
  Wrapper(name: "composite") { _ in AnyView(Composite()) },
  Wrapper(name: "two wrappers") { AnyView($0.bold().layoutPriority(1)) },
]

@ViewBuilder
private func conditional(_ flag: Bool, _ text: TextRows) -> some View {
  if flag {
    text
  } else {
    text.bold()
  }
}

@MainActor
func drawnLines(of graph: ViewGraph, size: TerminalSize) -> [String] {
  var buffer = Buffer(size: size)
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  return (0..<size.rows).map { row in
    (0..<size.columns)
      .map { column -> String in
        switch buffer[row, column].content {
        case .grapheme(let grapheme): grapheme
        default: " "
        }
      }
      .joined()
  }
}

@MainActor
private func textNode(in graph: ViewGraph) throws -> NodeDiagnostics {
  try #require(graph.diagnostics.nodes.first { $0.viewType == "TesseraCore.TextRows" })
}

@Test
@MainActor
func `text under any wrapper that is not a layout is proposed the wrapper's height`()
  throws
{
  var table: [String] = []
  for wrapper in wrappers {
    let size = TerminalSize(columns: 10, rows: 3)
    let graph = ViewGraph(
      root: { wrapper.wrap(TextRows("Ship one thing")).frame(width: 8, height: 1) },
      size: size
    )
    graph.layoutIfNeeded()
    let node = try textNode(in: graph)
    let measured = node.measuredSize.map { "\($0.columns)x\($0.rows)" } ?? "-"
    let frame = "\(node.frame.size.columns)x\(node.frame.size.rows)"
    let drawn = drawnLines(of: graph, size: size)
      .map { $0.replacingOccurrences(of: " ", with: "·") }
      .joined(separator: "/")
    table.append("\(wrapper.name): \(measured) \(frame) \(drawn)")
  }
  let expected = wrappers.map { "\($0.name): 8x1 8x1 Ship·on…··/··········/··········" }
  #expect(table == expected)
}

@Test
@MainActor
func `a middle truncated text under its wrapper keeps both ends in a one row frame`() {
  let size = TerminalSize(columns: 8, rows: 2)
  let graph = ViewGraph(
    root: {
      TextRows("Ship one thing").truncationMode(.middle).frame(width: 8, height: 1)
    },
    size: size
  )
  #expect(drawnLines(of: graph, size: size) == ["Ship…ing", "        "])
}

@Test
@MainActor
func `a prioritized text left standing in a priority row truncates at its height`() {
  let size = TerminalSize(columns: 7, rows: 2)
  let graph = ViewGraph(
    root: {
      PriorityRow(spacing: 1) {
        TextRows("Deploying").layoutPriority(1)
        TextRows("x")
      }
      .frame(width: 7, height: 1)
    },
    size: size
  )
  #expect(drawnLines(of: graph, size: size) == ["Deploy…", "       "])
}

/// Takes all of the length it is offered, and two cells where it is offered none.
private struct FillsItsOffer: Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 2, rows: proposal.height ?? 2)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {}
}

@Test
@MainActor
func `a frame with the greatest length there is offers no length where it has none`() {
  let framed = FillsItsOffer { TextRows("a") }
    .frame(maxWidth: .max, maxHeight: .max)
  #expect(
    measuredSize(framed, ProposedSize(width: nil, height: nil))
      == TerminalSize(columns: 2, rows: 2))
  #expect(
    measuredSize(framed, ProposedSize(width: 9, height: 4))
      == TerminalSize(columns: 9, rows: 4))
}
