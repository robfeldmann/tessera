import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraCore

// MARK: Fixtures

/// Each view `rows` lines below the one before: the core has no stack of its own.
private struct Stack<Content: View>: View, _LayoutView {
  typealias Body = Never

  let rows: Int
  let content: Content

  init(rows: Int, @ViewBuilder content: () -> Content) {
    self.rows = rows
    self.content = content()
  }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    _visitLayoutChildren(
      content, in: environment, environmentOverrides: environmentOverrides, visit)
  }

  func _sizeThatFits(_ proposal: ProposedSize, subviews: _LayoutSubviewsProxy)
    -> TerminalSize
  {
    TerminalSize(columns: proposal.width ?? 0, rows: rows * subviews.count)
  }

  func _placeSubviews(
    in bounds: Rect, proposal: ProposedSize, subviews: _LayoutSubviewsProxy
  ) {
    for (index, subview) in subviews.enumerated() {
      subview.place(
        TerminalPosition(
          column: bounds.origin.column, row: bounds.origin.row + rows * index),
        ProposedSize(width: bounds.size.columns, height: rows))
    }
  }
}

/// A control of one line that takes the presses on it.
private struct Control: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "control")
  }

  var pointerInterest: PointerInterest {
    [.presses, .hover]
  }

  var body: some View {
    TextRows("[control]")
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    DescribedEvent(name: "control")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .handled
  }
}

/// A row with a control in it, which shows `act` while the pointer rests anywhere on it,
/// and after a press on it until a press elsewhere. It takes no press itself.
private struct Row: StatefulView {
  var name: String
  var viewState = false

  var viewDescription: ViewDescription {
    ViewDescription(role: "row", label: name)
  }

  var pointerInterest: PointerInterest {
    [.presses, .hover, .hoverWithin, .watchedPresses]
  }

  var body: some View {
    Stack(rows: 1) {
      TextRows(name)
      Control()
      EnvironmentReader { environment in
        TextRows(environment.hoveredPart != nil || viewState ? "act \(name)" : "-")
      }
    }
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    guard case .press = pointer.kind else {
      return nil
    }
    return DescribedEvent(name: pointer.isInside ? "keep" : "drop")
  }

  func receive(
    _ event: DescribedEvent, state: inout Bool, asking host: inout HostRequests
  )
    -> EventDisposition
  {
    state = event.name == "keep"
    return .ignored
  }
}

/// Two rows of three lines each, drawn as a terminal shows them.
private struct Rows {
  private let size = TerminalSize(columns: 9, rows: 6)
  private let graph: ViewGraph

  /// The third line of each row.
  var shown: [String] {
    let buffer = withTestFrame(size: size) { graph.render(into: $0) }.buffer
    return [2, 5].map { row in
      (0..<size.columns)
        .map { column in
          guard case .grapheme(let grapheme) = buffer[row, column].content else {
            return " "
          }
          return grapheme
        }
        .joined()
        .trimmingPrefix(while: \.isWhitespace)
        .split(separator: " ")
        .joined(separator: " ")
    }
  }

  init() {
    graph = ViewGraph(
      root: {
        Stack(rows: 3) {
          Row(name: "a")
          Row(name: "b")
        }
      }, size: size)
    _ = shown
  }

  func send(_ kind: MouseEventKind, row: Int) {
    let position = TerminalPosition(column: 1, row: row)
    _ = graph.dispatch(.mouse(MouseEvent(kind: kind, position: position)))
    graph.update()
    _ = shown
  }

  func type() {
    _ = graph.dispatch(.key(Key(code: .down)))
    graph.update()
    _ = shown
  }

  func click(row: Int) {
    send(.press(.left), row: row)
    send(.release(.left), row: row)
  }
}

// MARK: Tests

@MainActor
struct PointerWatchTests {
  @Test
  func `a view that watches the presses is told of one outside it`() {
    let rows = Rows()
    rows.click(row: 0)
    #expect(rows.shown == ["act a", "-"])

    // Below both rows.
    rows.click(row: 6)

    #expect(rows.shown == ["-", "-"])
  }

  @Test
  func `a press on another view that watches hands over to it`() {
    let rows = Rows()
    rows.click(row: 0)

    rows.click(row: 3)

    #expect(rows.shown == ["-", "act b"])
  }

  @Test
  func `a view is told of a press that a view inside it takes`() {
    let rows = Rows()

    rows.click(row: 1)

    #expect(rows.shown == ["act a", "-"])
  }

  @Test
  func `a view that asks knows the pointer rests on it, over a view inside it too`() {
    let rows = Rows()

    rows.send(.move, row: 1)
    #expect(rows.shown == ["act a", "-"])

    rows.send(.move, row: 3)
    #expect(rows.shown == ["-", "act b"])
  }

  @Test
  func `a key ends the pointer's rest on a view that asks, until it moves`() {
    let rows = Rows()
    rows.send(.move, row: 1)
    rows.type()
    #expect(rows.shown == ["-", "-"])
    rows.send(.move, row: 1)
    #expect(rows.shown == ["act a", "-"])
  }
}
