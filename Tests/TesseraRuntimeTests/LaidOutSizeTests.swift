import Tessera
import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

/// What the fixtures saw, in the order they saw it.
private final class Seen {
  var atReconcile: [LaidOutGeometry?] = []
  var bodies = 0
  /// The charset of the geometry each counted body of a ``Sized`` was built from.
  var builtIn: [Charset?] = []

  /// The text of one body evaluation, which it counts.
  func countedBody() -> String {
    bodies += 1
    return "steady"
  }
}

extension Seen: Equatable {
  fileprivate static func == (lhs: Seen, rhs: Seen) -> Bool {
    lhs === rhs
  }
}

/// A pagination over `rows` lines that takes the whole viewport: it declares PgDn only while its
/// content is taller than the part of it on screen and pages its top line by that height,
/// so its keys and its `receive` both depend on the geometry.
///
/// The flags make it break the contract, to see what the graph does about it: pointer input
/// that needs room, and a kind that captures input.
private struct Pagination: SizeAwareView {
  struct Top: Equatable, Sendable {
    var line = 0
  }

  var rows: Int
  var seen: Seen
  var width = 10
  var height: Int?
  var pointerNeedsRows: Int?
  var focusOnlyBeforeLayout = false
  var captures = false
  var capturesWhenNarrow = false
  var viewState = Top()
  var laidOut: LaidOutGeometry?

  var viewDescription: ViewDescription {
    ViewDescription(role: "pager", label: "pager")
  }

  var isFocusable: Bool {
    focusOnlyBeforeLayout ? laidOut == nil : pointerNeedsRows == nil
  }

  var capturesInput: Bool {
    captures || (capturesWhenNarrow && laidOutSize.map { $0.columns < 10 } ?? false)
  }

  var pointerInterest: PointerInterest {
    guard let needed = pointerNeedsRows else {
      return []
    }
    return laidOutSize.map { $0.rows >= needed } ?? true ? [.presses] : []
  }

  var declaredKeys: [KeyDeclaration] {
    guard let height = visibleRect?.size.rows, rows > height else {
      return []
    }
    return [
      KeyDeclaration(
        KeyPattern(.pageDown), label: "page", event: DescribedEvent(name: "page"))
    ]
  }

  var stateDescription: [String: DescriptionValue] {
    let visible = visibleRect
    return [
      "top": .integer(viewState.line),
      "size": .string(laidOutSize.map { "\($0.columns)x\($0.rows)" } ?? "nil"),
      "charset": .string(laidOut.map { "\($0.charset)" } ?? "nil"),
      "visible": .string(
        visible.map {
          "\($0.origin.column),\($0.origin.row) \($0.size.columns)x\($0.size.rows)"
        } ?? "nil"),
    ]
  }

  var body: some View {
    Spacer().frame(width: width, height: height)
  }

  func reconcile(_ state: inout Top, isFocused: Bool) {
    seen.atReconcile.append(laidOut)
  }

  func receive(_ event: DescribedEvent, state: inout Top) -> EventDisposition {
    guard let height = visibleRect?.size.rows, rows > height else {
      return .ignored
    }
    state.line = min(state.line + height, rows - height)
    return .handled
  }
}

/// A size-aware kind that is `Equatable` and counts its body evaluations.
private struct Steady: SizeAwareView, Equatable {
  var seen: Seen
  var viewState = 0
  var laidOut: LaidOutGeometry?

  var viewDescription: ViewDescription {
    ViewDescription(role: "steady", label: "steady")
  }

  var body: some View {
    TextRows(seen.countedBody())
  }
}

/// A size-aware kind whose body counts itself, and reads its size while `reads`. With
/// `grows` it breaks the rule, and takes one row more than it was last laid out at.
private struct Sized: SizeAwareView, Equatable {
  var seen: Seen
  var reads: Bool
  var grows = false
  var viewState = 0
  var laidOut: LaidOutGeometry?

  var bodyReadsLaidOutSize: Bool {
    reads
  }

  var viewDescription: ViewDescription {
    ViewDescription(role: "sized", label: "sized")
  }

  var body: some View {
    seen.bodies += 1
    seen.builtIn.append(laidOut?.charset)
    return TextRows("a text wider than it is given")
      .frame(height: grows ? (laidOutSize?.rows ?? 0) + 1 : 1)
  }
}

private let pageDown = InputEvent.key(Key(code: .pageDown))

@MainActor
private func state(_ graph: ViewGraph, _ name: String) -> DescriptionValue? {
  graph.diagnostics.nodes.first { $0.viewDescription?.label == "pager" }?.viewState[name]
}

/// The text of `row` of the graph, the last row unless one is given.
@MainActor
private func text(_ graph: ViewGraph, _ size: TerminalSize, row: Int? = nil) -> String {
  var buffer = Buffer(size: size)
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  let row = row ?? size.rows - 1
  return (0..<size.columns).map { column -> String in
    if case .grapheme(let grapheme) = buffer[row, column].content {
      return grapheme
    }
    return ""
  }.joined()
}

@MainActor
private func legend(_ graph: ViewGraph) -> [String] {
  graph.keyDeclarations().filter { $0.stage != .program }.map(\.declaration.label)
}

@MainActor
struct LaidOutSizeTests {
  @Test
  func `a view sees no size before its first layout and its frame size after`() {
    let seen = Seen()
    let graph = ViewGraph(
      root: { Pagination(rows: 20, seen: seen) }, size: TerminalSize(columns: 10, rows: 6)
    )

    #expect(state(graph, "size") == .string("nil"))
    #expect(seen.atReconcile == [nil])

    graph.layoutIfNeeded()

    #expect(state(graph, "size") == .string("10x6"))
  }

  @Test
  func `a view is told the charset its node is drawn in`() {
    let seen = Seen()
    let graph = ViewGraph(
      root: { Pagination(rows: 20, seen: seen).environment(\.charset, .ascii) },
      size: TerminalSize(columns: 10, rows: 6))
    #expect(state(graph, "charset") == .string("nil"))

    graph.layoutIfNeeded()

    #expect(state(graph, "charset") == .string("ascii"))
  }

  @Test
  func `a key and its legend entry follow the height the view was laid out at`() {
    let seen = Seen()
    let graph = ViewGraph(
      root: { Pagination(rows: 20, seen: seen) }, size: TerminalSize(columns: 10, rows: 6)
    )
    graph.layoutIfNeeded()

    #expect(legend(graph) == ["page"])

    graph.resize(to: TerminalSize(columns: 10, rows: 25))
    #expect(legend(graph).isEmpty)
    #expect(graph.keyOffers(for: Key(code: .pageDown)).isEmpty)
    #expect(graph.dispatch(pageDown) == .ignored)

    graph.resize(to: TerminalSize(columns: 10, rows: 8))
    #expect(legend(graph) == ["page"])
    #expect(graph.keyOffers(for: Key(code: .pageDown)).count == 1)
  }

  @Test
  func `a key moves the view by the height of the layout the person saw`() {
    let seen = Seen()
    let graph = ViewGraph(
      root: { Pagination(rows: 20, seen: seen) }, size: TerminalSize(columns: 10, rows: 6)
    )
    _ = graph.dispatch(InputEvent.key(Key(code: .tab)))

    #expect(graph.dispatch(pageDown) == .handled)
    #expect(state(graph, "top") == .integer(6))

    // A resize between two keys is laid out before the second key is routed.
    graph.resize(to: TerminalSize(columns: 10, rows: 4))
    #expect(graph.dispatch(pageDown) == .handled)
    #expect(state(graph, "top") == .integer(10))
    #expect(state(graph, "size") == .string("10x4"))

    graph.resize(to: TerminalSize(columns: 10, rows: 30))
    #expect(graph.dispatch(pageDown) == .ignored)
    #expect(state(graph, "top") == .integer(10))
  }

  @Test
  func `a value the app builds again keeps the size its node was laid out at`() {
    let seen = Seen()
    var rows = 20
    let graph = ViewGraph(
      root: { Pagination(rows: rows, seen: seen) },
      size: TerminalSize(columns: 10, rows: 6))
    graph.layoutIfNeeded()
    seen.atReconcile = []

    rows = 40
    graph.update()

    #expect(seen.atReconcile.map { $0?.size } == [TerminalSize(columns: 10, rows: 6)])
    #expect(state(graph, "size") == .string("10x6"))
    #expect(legend(graph) == ["page"])
  }

  @Test
  func `a reader of the declared keys follows the height of a resize`() {
    let seen = Seen()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          DeclaredKeysReader(
            reading: { $0.map(\.declaration.label) },
            content: { TextRows($0.isEmpty ? "none" : $0.joined(separator: ",")) })
          Pagination(rows: 20, seen: seen)
        }
      }, size: TerminalSize(columns: 10, rows: 6))
    var size = TerminalSize(columns: 10, rows: 6)
    func reader() -> String {
      text(graph, size, row: 0)
    }

    #expect(reader() == "page")
    size = TerminalSize(columns: 10, rows: 30)
    graph.resize(to: size)
    #expect(reader() == "none")
    size = TerminalSize(columns: 10, rows: 8)
    graph.resize(to: size)
    #expect(reader() == "page")
  }

  @Test
  func `a graph that routes no input tells the view no size`() {
    let seen = Seen()
    let graph = ViewGraph(
      root: { Pagination(rows: 20, seen: seen) }, size: TerminalSize(columns: 10, rows: 6)
    )
    graph.routesInput = false

    graph.layoutIfNeeded()

    #expect(state(graph, "size") == .string("nil"))
    #expect(graph.dispatch(pageDown) == .ignored)
    #expect(graph.keyDeclarations().isEmpty)
  }

  @Test
  func `an equal value of a size-aware kind is skipped`() {
    let seen = Seen()
    let graph = ViewGraph(
      root: { Steady(seen: seen) }, size: TerminalSize(columns: 10, rows: 6))
    graph.layoutIfNeeded()
    #expect(seen.bodies == 1)

    graph.update()
    graph.update()
    graph.layoutIfNeeded()

    #expect(seen.bodies == 1)
  }

  @Test
  func `a kind that captures input declares the keys of the part that shows`() {
    let seen = Seen()
    let graph = ViewGraph(
      root: {
        ScrollView {
          Pagination(rows: 20, seen: seen, height: 20, captures: true)
        }
        .scrollIndicators(.hidden)
      }, size: TerminalSize(columns: 10, rows: 6))

    #expect(graph.keyOffers(for: Key(code: .pageDown)).map(\.stage) == [.inputCapture])
    #expect(graph.dispatch(pageDown) == .handled)
    #expect(state(graph, "top") == .integer(6))

    graph.resize(to: TerminalSize(columns: 10, rows: 30))
    #expect(legend(graph).isEmpty)
    #expect(graph.dispatch(pageDown) == .handled)
    #expect(state(graph, "top") == .integer(6))
  }

  @Test
  func `a resize alone does not make a kind capture input`() {
    let seen = Seen()
    var width = 12
    let graph = ViewGraph(
      root: {
        HStack(spacing: 0) {
          Pagination(
            rows: 2, seen: seen, width: width, height: 3, capturesWhenNarrow: true)
          Pagination(rows: 2, seen: seen, width: 12, height: 3)
        }
      }, size: TerminalSize(columns: 30, rows: 3))
    graph.layoutIfNeeded()
    #expect(graph.dispatch(InputEvent.key(Key(code: .tab))) == .handled)
    let focused = graph.focusedIdentity
    #expect(focused != nil)

    width = 9
    graph.update()
    graph.layoutIfNeeded()
    #expect(state(graph, "size") == .string("9x3"))

    #expect(graph.dispatch(InputEvent.key(Key(code: .tab))) == .handled)
    #expect(graph.focusedIdentity != focused)
  }

  @Test
  func `a hidden kind keeps its last geometry and is told the new one when it is shown`()
  {
    let seen = Seen()
    let graph = ViewGraph(
      root: {
        ViewThatFits(in: .horizontal) {
          Pagination(rows: 20, seen: seen, height: 6)
          TextRows("narrow")
        }
      }, size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    #expect(state(graph, "size") == .string("10x6"))
    #expect(legend(graph) == ["page"])

    graph.resize(to: TerminalSize(columns: 8, rows: 6))
    graph.layoutIfNeeded()
    #expect(legend(graph).isEmpty)
    #expect(graph.keyOffers(for: Key(code: .pageDown)).isEmpty)
    #expect(state(graph, "size") == .string("10x6"))

    graph.resize(to: TerminalSize(columns: 20, rows: 3))
    graph.layoutIfNeeded()
    #expect(state(graph, "visible") == .string("0,0 10x3"))
    #expect(legend(graph) == ["page"])
  }

  @Test
  func `a kind in a scroll view sees its whole frame and the rows that show`() {
    let seen = Seen()
    var offset = TerminalPosition(column: 0, row: 0)
    let graph = ViewGraph(
      root: {
        ScrollView(offset: Binding(get: { offset }, set: { offset = $0 })) {
          Pagination(rows: 20, seen: seen, height: 20)
        }
        .scrollIndicators(.hidden)
      }, size: TerminalSize(columns: 10, rows: 6))
    graph.layoutIfNeeded()

    #expect(state(graph, "size") == .string("10x20"))
    #expect(state(graph, "visible") == .string("0,0 10x6"))
    #expect(legend(graph) == ["page"])

    offset = TerminalPosition(column: 0, row: 4)
    graph.update()
    graph.layoutIfNeeded()

    #expect(state(graph, "size") == .string("10x20"))
    #expect(state(graph, "visible") == .string("0,4 10x6"))

    offset = TerminalPosition(column: 0, row: 14)
    graph.update()
    graph.layoutIfNeeded()
    #expect(state(graph, "visible") == .string("0,14 10x6"))
    _ = graph.dispatch(InputEvent.key(Key(code: .tab)))
    #expect(graph.dispatch(pageDown) == .handled)
    #expect(state(graph, "top") == .integer(6))
  }

  @Test
  func `a kind in a horizontal scroll view sees the columns that show`() {
    let seen = Seen()
    var offset = TerminalPosition(column: 5, row: 0)
    let graph = ViewGraph(
      root: {
        ScrollView(.horizontal, offset: Binding(get: { offset }, set: { offset = $0 })) {
          Pagination(rows: 20, seen: seen, width: 20, height: 6)
        }
        .scrollIndicators(.hidden)
      }, size: TerminalSize(columns: 8, rows: 6))
    graph.layoutIfNeeded()

    #expect(state(graph, "size") == .string("20x6"))
    #expect(state(graph, "visible") == .string("5,0 8x6"))
  }

  @Test
  func `a kind that overflows its parent sees the rows that are drawn`() {
    let seen = Seen()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          TextRows("head")
          Pagination(rows: 40, seen: seen, height: 20)
        }
      }, size: TerminalSize(columns: 10, rows: 6))
    graph.layoutIfNeeded()

    #expect(state(graph, "size") == .string("10x20"))
    #expect(state(graph, "visible") == .string("0,0 10x5"))
    _ = graph.dispatch(InputEvent.key(Key(code: .tab)))
    #expect(graph.dispatch(pageDown) == .handled)
    #expect(state(graph, "top") == .integer(5))
  }

  @Test
  func `a kind in a scroll view that draws its mark sees the frame less the mark`() {
    let seen = Seen()
    let graph = ViewGraph(
      root: {
        ScrollView {
          Pagination(rows: 20, seen: seen, height: 20)
        }
      }, size: TerminalSize(columns: 10, rows: 6))
    graph.layoutIfNeeded()

    #expect(state(graph, "size") == .string("10x20"))
    #expect(state(graph, "visible") == .string("0,0 9x6"))
  }

  @Test
  func `a kind in a horizontal scroll view that draws its mark sees the rows above it`() {
    let seen = Seen()
    let graph = ViewGraph(
      root: {
        ScrollView(.horizontal) {
          Pagination(rows: 20, seen: seen, width: 20, height: 6)
        }
      }, size: TerminalSize(columns: 8, rows: 6))
    graph.layoutIfNeeded()

    #expect(state(graph, "size") == .string("20x6"))
    #expect(state(graph, "visible") == .string("0,0 8x5"))
  }

  @Test
  func `a focused kind scrolled out of sight is told it shows nothing, keeps its keys`() {
    let seen = Seen()
    var offset = TerminalPosition(column: 0, row: 0)
    let graph = ViewGraph(
      root: {
        ScrollView(offset: Binding(get: { offset }, set: { offset = $0 })) {
          VStack(spacing: 0) {
            TextRows("a")
            TextRows("b")
            Pagination(rows: 20, seen: seen, height: 4)
          }
        }
        .scrollIndicators(.hidden)
      }, size: TerminalSize(columns: 10, rows: 2))
    graph.layoutIfNeeded()
    #expect(state(graph, "visible") == .string("0,0 0x0"))
    #expect(legend(graph).isEmpty)

    offset = TerminalPosition(column: 0, row: 2)
    graph.update()
    graph.layoutIfNeeded()
    #expect(state(graph, "visible") == .string("0,0 10x2"))
    #expect(legend(graph) == ["page"])

    offset = TerminalPosition(column: 0, row: 0)
    graph.update()
    graph.layoutIfNeeded()
    #expect(state(graph, "visible") == .string("0,0 0x0"))
    let offers = graph.keyOffers(for: Key(code: .pageDown)).filter {
      $0.stage != .program
    }
    #expect(offers.map(\.node) == [graph.focusedIdentity])
    #expect(legend(graph) == ["page"])
  }

  @Test
  func `the legend follows a scroll that changes only the part that shows`() {
    let seen = Seen()
    var offset = TerminalPosition(column: 0, row: 0)
    let graph = ViewGraph(
      root: {
        ScrollView(offset: Binding(get: { offset }, set: { offset = $0 })) {
          VStack(spacing: 0) {
            TextRows("a")
            TextRows("b")
            TextRows("c")
            TextRows("d")
            Pagination(rows: 3, seen: seen, height: 4)
          }
        }
        .scrollIndicators(.hidden)
      }, size: TerminalSize(columns: 10, rows: 6))
    // Default focus lands on the pagination, half out of sight, and the graph brings it in.
    graph.layoutIfNeeded()
    #expect(offset == TerminalPosition(column: 0, row: 2))
    #expect(state(graph, "size") == .string("10x4"))
    #expect(state(graph, "visible") == .string("0,0 10x4"))
    #expect(legend(graph).isEmpty)

    offset = TerminalPosition(column: 0, row: 0)
    graph.update()
    graph.layoutIfNeeded()
    #expect(state(graph, "size") == .string("10x4"))
    #expect(state(graph, "visible") == .string("0,0 10x2"))
    #expect(legend(graph) == ["page"])

    offset = TerminalPosition(column: 0, row: 2)
    graph.update()
    graph.layoutIfNeeded()
    #expect(legend(graph).isEmpty)
  }

  @Test
  func `a kind whose focus reads the geometry stops the process in a debug build`() async
  {
    await #expect(processExitsWith: .failure) {
      let graph = ViewGraph(
        root: { Pagination(rows: 20, seen: Seen(), focusOnlyBeforeLayout: true) },
        size: TerminalSize(columns: 10, rows: 6))
      graph.layoutIfNeeded()
    }
  }

  @Test
  func
    `a kind whose pointer input reads the geometry stops the process in a debug build`()
    async
  {
    await #expect(processExitsWith: .failure) {
      let graph = ViewGraph(
        root: { Pagination(rows: 20, seen: Seen(), pointerNeedsRows: 8) },
        size: TerminalSize(columns: 10, rows: 6))
      graph.layoutIfNeeded()
    }
  }

  @Test(arguments: [false, true])
  func `a body that reads its size is built once more for a new size, never for a scroll`(
    reads: Bool
  ) {
    let seen = Seen()
    var width = 6
    var charset = Charset.unicode
    let graph = ViewGraph(
      root: {
        ScrollView {
          VStack(spacing: 0) {
            Sized(seen: seen, reads: reads).frame(width: width)
            TextRows("a")
            TextRows("b")
            TextRows("c")
          }
        }
        .scrollIndicators(.hidden)
        .environment(\.charset, charset)
      }, size: TerminalSize(columns: 10, rows: 2))
    graph.layoutIfNeeded()
    let first = seen.bodies
    #expect(first == (reads ? 2 : 1))
    func row() -> Int? {
      graph.diagnostics.nodes.first { $0.viewDescription?.role == "sized" }?.frame.origin
        .row
    }
    #expect(row() == 0)

    _ = graph.dispatch(
      .mouse(
        MouseEvent(
          kind: .scroll(.down), position: TerminalPosition(column: 0, row: 0),
          modifiers: [])))
    graph.layoutIfNeeded()
    // Scrolled out of sight, so its geometry changed and its size did not.
    #expect(row() == -1)
    #expect(seen.bodies == first)

    width = 8
    graph.update()
    graph.layoutIfNeeded()
    let resized = first + (reads ? 1 : 0)
    #expect(seen.bodies == resized)

    // A new environment builds the body once, from the geometry in that environment;
    // nothing new builds it not at all.
    for (next, built) in [(Charset.ascii, 1), (.ascii, 1), (.unicode, 2), (.unicode, 2)] {
      charset = next
      graph.update()
      graph.layoutIfNeeded()
      #expect(seen.bodies == resized + built)
      #expect(seen.builtIn.last == next)
    }
  }

  @Test
  func `a body that changes its view's own size still ends the layout`() {
    let seen = Seen()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Sized(seen: seen, reads: true, grows: true)
          Spacer()
        }
      }, size: TerminalSize(columns: 10, rows: 20))

    graph.layoutIfNeeded()

    // The first body, and one for each counted pass that was settled.
    #expect(seen.bodies == 3)
  }
}
