import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraTestSupport
import Testing

@testable import TesseraWidgets

private func withTestFrame(
  size: TerminalSize,
  _ body: (borrowing Frame) -> Void
) -> Buffer {
  var buffer = Buffer(size: size)
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      body(Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  return buffer
}

private final class MeasurementRecorder {
  var proposals: [ProposedSize] = []
}

private struct SizedLeaf: LeafView {
  let size: TerminalSize
  let recorder: MeasurementRecorder

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    recorder.proposals.append(proposal)
    return size
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {}
}

private struct UnspecifiedHost<Content: View>: View, _LayoutView {
  typealias Body = Never

  let content: Content

  init(@ViewBuilder content: () -> Content) {
    self.content = content()
  }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    _visitLayoutChildren(
      content,
      in: environment,
      environmentOverrides: environmentOverrides,
      visit
    )
  }

  func _sizeThatFits(
    _ proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) -> TerminalSize {
    subviews[0].measure(.unspecified)
  }

  func _placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) {
    subviews[0].place(bounds.origin, .unspecified)
  }
}

private final class ScrollModel {
  var content: String
  var position: TerminalPosition
  var writes = 0

  var binding: Binding<TerminalPosition> {
    Binding(
      get: { self.position },
      set: {
        self.writes += 1
        self.position = $0
      }
    )
  }

  init(content: String, position: TerminalPosition) {
    self.content = content
    self.position = position
  }
}

@Test
func
  `vertical scrolling measures unbounded content height without indicator reservation`()
{
  let recorder = MeasurementRecorder()
  let size = TerminalSize(columns: 4, rows: 2)
  let graph = ViewGraph(
    root: {
      ScrollView(.vertical) {
        SizedLeaf(size: TerminalSize(columns: 7, rows: 5), recorder: recorder)
      }
    },
    size: size
  )

  graph.layoutIfNeeded()

  #expect(recorder.proposals == [ProposedSize(width: 4, height: nil)])
  assertInlineSnapshot(of: graph, as: .viewGraph) {
    """
    root ScrollView [proposal=(4,2), measured=(4x2), frame=(0,0,4x2), clip=(0,0,4x2), needsRender, handlers=["key"]]
      index(0) SizedLeaf [proposal=(4,nil), measured=(7x5), frame=(0,0,7x5), clip=(0,0,4x2), needsRender]
    statistics: created=2 destroyed=0 updated=0 bodies=0 equatableSkips=0 leaves=0 measurements=2 placements=2 renders=0 reasons=[]
    requirements: requested=[] effective=unavailable
    """
  }
}

@Test
func `a vertical scroll view without input remains at the origin and clips content`() {
  let size = TerminalSize(columns: 4, rows: 2)
  let graph = ViewGraph(
    root: {
      ScrollView {
        Text("ABCD\nEFGH\nIJKL")
      }
    },
    size: size
  )

  let buffer = withTestFrame(size: size) { graph.render(into: $0) }

  assertInlineSnapshot(of: buffer, as: .bufferState) {
    """
    A B C D
    E F G H
    """
  }
  assertInlineSnapshot(of: graph, as: .viewGraph) {
    """
    root ScrollView [proposal=(4,2), measured=(4x2), frame=(0,0,4x2), clip=(0,0,4x2), handlers=["key"]]
      index(0) Text [proposal=(4,nil), measured=(4x3), frame=(0,0,4x3), clip=(0,0,4x2)]
    statistics: created=2 destroyed=0 updated=0 bodies=0 equatableSkips=0 leaves=0 measurements=2 placements=2 renders=1 reasons=["renderRequested"]
    requirements: requested=[] effective=unavailable
    """
  }
}

@Test
func `horizontal scrolling translates only the enabled axis without binding writeback`() {
  let model = ScrollModel(
    content: "ABCDE\nFGHIJ",
    position: TerminalPosition(column: 2, row: 9)
  )
  let size = TerminalSize(columns: 3, rows: 2)
  let graph = ViewGraph(
    root: {
      ScrollView(.horizontal, offset: model.binding) {
        Text(model.content)
      }
    },
    size: size
  )

  let buffer = withTestFrame(size: size) { graph.render(into: $0) }

  assertInlineSnapshot(of: buffer, as: .bufferState) {
    """
    C D E
    H I J
    """
  }
  assertInlineSnapshot(of: graph, as: .viewGraph) {
    """
    root ScrollView [proposal=(3,2), measured=(3x2), frame=(0,0,3x2), clip=(0,0,3x2), handlers=["key"]]
      index(0) Text [proposal=(nil,2), measured=(5x2), frame=(-2,0,5x2), clip=(0,0,3x2)]
    statistics: created=2 destroyed=0 updated=0 bodies=0 equatableSkips=0 leaves=0 measurements=2 placements=2 renders=1 reasons=["renderRequested"]
    requirements: requested=[] effective=unavailable
    """
  }
  #expect(model.position == TerminalPosition(column: 2, row: 9))
  #expect(model.writes == 0)
}

@Test
func `two axis scrolling translates and clips both axes`() {
  let model = ScrollModel(
    content: "ABCDE\nFGHIJ\nKLMNO",
    position: TerminalPosition(column: 2, row: 1)
  )
  let size = TerminalSize(columns: 3, rows: 2)
  let graph = ViewGraph(
    root: {
      ScrollView(.all, offset: model.binding) {
        Text(model.content)
      }
    },
    size: size
  )

  let buffer = withTestFrame(size: size) { graph.render(into: $0) }

  assertInlineSnapshot(of: buffer, as: .bufferState) {
    """
    H I J
    M N O
    """
  }
  assertInlineSnapshot(of: graph, as: .viewGraph) {
    """
    root ScrollView [proposal=(3,2), measured=(3x2), frame=(0,0,3x2), clip=(0,0,3x2), handlers=["key"]]
      index(0) Text [proposal=(nil,nil), measured=(5x3), frame=(-2,-1,5x3), clip=(0,0,3x2)]
    statistics: created=2 destroyed=0 updated=0 bodies=0 equatableSkips=0 leaves=0 measurements=2 placements=2 renders=1 reasons=["renderRequested"]
    requirements: requested=[] effective=unavailable
    """
  }
}

@Test
func `an unspecified viewport adopts the content ideal size`() {
  let recorder = MeasurementRecorder()
  let size = TerminalSize(columns: 2, rows: 2)
  let graph = ViewGraph(
    root: {
      UnspecifiedHost {
        ScrollView {
          SizedLeaf(size: TerminalSize(columns: 7, rows: 5), recorder: recorder)
        }
      }
    },
    size: size
  )

  graph.layoutIfNeeded()

  #expect(recorder.proposals == [.unspecified])
  assertInlineSnapshot(of: graph, as: .viewGraph) {
    """
    root UnspecifiedHost [proposal=(2,2), measured=(7x5), frame=(0,0,2x2), clip=(0,0,2x2), needsRender]
      index(0) ScrollView [proposal=(nil,nil), measured=(7x5), frame=(0,0,7x5), clip=(0,0,2x2), needsRender]
        index(0) SizedLeaf [proposal=(nil,nil), measured=(7x5), frame=(0,0,7x5), clip=(0,0,2x2), needsRender]
    statistics: created=3 destroyed=0 updated=0 bodies=0 equatableSkips=0 leaves=0 measurements=3 placements=3 renders=0 reasons=[]
    requirements: requested=[] effective=unavailable
    """
  }
}

@Test
func `offsets clamp after binding content and viewport changes without writeback`() {
  let model = ScrollModel(
    content: "A\nB\nC",
    position: TerminalPosition(column: 4, row: 1)
  )
  let graph = ViewGraph(
    root: {
      ScrollView(.vertical, offset: model.binding) {
        Text(model.content)
      }
    },
    size: TerminalSize(columns: 4, rows: 2)
  )

  _ = withTestFrame(size: TerminalSize(columns: 4, rows: 2)) { graph.render(into: $0) }
  #expect(
    graph.diagnostics.nodes[1].frame == Rect(column: 0, row: -1, columns: 1, rows: 3))

  model.position = TerminalPosition(column: 7, row: 20)
  graph.update()
  _ = withTestFrame(size: TerminalSize(columns: 4, rows: 2)) { graph.render(into: $0) }
  #expect(
    graph.diagnostics.nodes[1].frame == Rect(column: 0, row: -1, columns: 1, rows: 3))

  model.content = "A\nB\nC\nD\nE"
  graph.update()
  _ = withTestFrame(size: TerminalSize(columns: 4, rows: 2)) { graph.render(into: $0) }
  #expect(
    graph.diagnostics.nodes[1].frame == Rect(column: 0, row: -3, columns: 1, rows: 5))

  graph.resize(to: TerminalSize(columns: 4, rows: 4))
  _ = withTestFrame(size: TerminalSize(columns: 4, rows: 4)) { graph.render(into: $0) }
  #expect(
    graph.diagnostics.nodes[1].frame == Rect(column: 0, row: -1, columns: 1, rows: 5))
  #expect(model.position == TerminalPosition(column: 7, row: 20))
  #expect(model.writes == 0)
}

@Test
func `a chosen-again scroll view candidate clamps its kept offset on its next layout`() {
  let model = ScrollModel(
    content: "A\nB\nC\nD\nE",
    position: TerminalPosition(column: 0, row: 20)
  )
  let graph = ViewGraph(
    root: {
      ViewThatFits(in: .horizontal) {
        ScrollView(.vertical, offset: model.binding) {
          Text(model.content)
        }
        .frame(width: 6, height: 2)
        Text("x")
      }
    },
    size: TerminalSize(columns: 6, rows: 2)
  )
  func contentFrame() -> Rect? {
    let nodes = graph.diagnostics.nodes
    let scroll = nodes.first { $0.viewType.hasPrefix("TesseraWidgets.ScrollView<") }
    return nodes.first { $0.parentIdentity == scroll?.identity }?.frame
  }

  _ = withTestFrame(size: TerminalSize(columns: 6, rows: 2)) { graph.render(into: $0) }
  #expect(contentFrame() == Rect(column: 0, row: -3, columns: 1, rows: 5))

  graph.resize(to: TerminalSize(columns: 4, rows: 2))
  _ = withTestFrame(size: TerminalSize(columns: 4, rows: 2)) { graph.render(into: $0) }
  #expect(contentFrame()?.size == TerminalSize(columns: 0, rows: 0))

  model.content = "A\nB\nC"
  graph.update()
  graph.resize(to: TerminalSize(columns: 6, rows: 2))
  let buffer = withTestFrame(size: TerminalSize(columns: 6, rows: 2)) {
    graph.render(into: $0)
  }
  #expect(contentFrame() == Rect(column: 0, row: -1, columns: 1, rows: 3))
  assertInlineSnapshot(of: buffer, as: .bufferState) {
    """
    B · · · · ·
    C · · · · ·
    """
  }
  #expect(model.position == TerminalPosition(column: 0, row: 20))
  #expect(model.writes == 0)
}

// MARK: - The port

private final class BodyCounter {
  var evaluations = 0
  var content = "A\nB\nC\nD"
}

/// A root whose body counts its evaluations and holds a scroll view with no binding.
private struct CountingRoot: View {
  let counter: BodyCounter
  let axes: Axis.Set

  var body: some View {
    counter.evaluations += 1
    return ScrollView(axes) {
      Text(counter.content)
    }
  }
}

/// The scroll view below the root of `graph`, as the graph holds it now.
private func scrollPortView(in graph: ViewGraph) throws -> any _ScrollPortView {
  let node = try #require(
    graph.diagnostics.nodes.first { $0.viewType.hasPrefix("TesseraWidgets.ScrollView<") })
  return try #require(graph.view(at: node.identity) as? any _ScrollPortView)
}

/// The state tools read of the scroll view below the root of `graph`.
private func scrollState(in graph: ViewGraph) -> [String: DescriptionValue] {
  graph.diagnostics.nodes.first { $0.viewType.hasPrefix("TesseraWidgets.ScrollView<") }?
    .viewState ?? [:]
}

@Test
func
  `an unbound scroll view moved through its port draws the content moved without evaluating the root again`()
  throws
{
  let counter = BodyCounter()
  let size = TerminalSize(columns: 4, rows: 2)
  let graph = ViewGraph(
    root: { CountingRoot(counter: counter, axes: .vertical) }, size: size)
  _ = withTestFrame(size: size) { graph.render(into: $0) }

  let disposition = try scrollPortView(in: graph).scroll(
    to: TerminalPosition(column: 0, row: 1))
  let buffer = withTestFrame(size: size) { graph.render(into: $0) }

  #expect(disposition == .handled)
  #expect(counter.evaluations == 1)
  assertInlineSnapshot(of: buffer, as: .bufferState) {
    """
    B · · ·
    C · · ·
    """
  }
}

@Test
func `an unbound scroll view keeps its offset when its body is evaluated again`() throws {
  let counter = BodyCounter()
  let size = TerminalSize(columns: 4, rows: 2)
  let graph = ViewGraph(
    root: { CountingRoot(counter: counter, axes: .vertical) }, size: size)
  _ = withTestFrame(size: size) { graph.render(into: $0) }
  _ = try scrollPortView(in: graph).scroll(to: TerminalPosition(column: 0, row: 2))

  graph.update()
  let buffer = withTestFrame(size: size) { graph.render(into: $0) }

  #expect(counter.evaluations == 2)
  assertInlineSnapshot(of: buffer, as: .bufferState) {
    """
    C · · ·
    D · · ·
    """
  }
}

@Test
func
  `content that shrinks under an unbound offset draws held and keeps the offset asked for`()
  throws
{
  let counter = BodyCounter()
  counter.content = "A\nB\nC\nD\nE\nF"
  let size = TerminalSize(columns: 4, rows: 2)
  let graph = ViewGraph(
    root: { CountingRoot(counter: counter, axes: .vertical) }, size: size)
  _ = withTestFrame(size: size) { graph.render(into: $0) }
  _ = try scrollPortView(in: graph).scroll(to: TerminalPosition(column: 0, row: 4))

  counter.content = "A\nB\nC"
  graph.update()
  let shrunk = withTestFrame(size: size) { graph.render(into: $0) }
  let shrunkPort = try scrollPortView(in: graph).port
  counter.content = "A\nB\nC\nD\nE\nF"
  graph.update()
  let grown = withTestFrame(size: size) { graph.render(into: $0) }

  #expect(shrunkPort?.offset == TerminalPosition(column: 0, row: 1))
  assertInlineSnapshot(of: shrunk, as: .bufferState) {
    """
    B · · ·
    C · · ·
    """
  }
  assertInlineSnapshot(of: grown, as: .bufferState) {
    """
    E · · ·
    F · · ·
    """
  }
}

@Test
func
  `an offset asked for past the content is drawn at the maximum and the binding keeps its value`()
  throws
{
  let model = ScrollModel(
    content: "A\nB\nC\nD",
    position: TerminalPosition(column: 3, row: 10)
  )
  let size = TerminalSize(columns: 4, rows: 2)
  let graph = ViewGraph(
    root: {
      ScrollView(.vertical, offset: model.binding) {
        Text(model.content)
      }
    },
    size: size
  )

  let buffer = withTestFrame(size: size) { graph.render(into: $0) }
  let port = try #require(try scrollPortView(in: graph).port)

  #expect(port.offset == port.maximumOffset)
  #expect(port.maximumOffset == TerminalPosition(column: 0, row: 2))
  #expect(model.position == TerminalPosition(column: 3, row: 10))
  #expect(model.writes == 0)
  assertInlineSnapshot(of: buffer, as: .bufferState) {
    """
    C · · ·
    D · · ·
    """
  }
}

@Test
func
  `a bound scroll view moves from the offset drawn and writes the held result through its binding`()
  throws
{
  let model = ScrollModel(
    content: "A\nB\nC\nD",
    position: TerminalPosition(column: 0, row: 10)
  )
  let size = TerminalSize(columns: 4, rows: 2)
  let graph = ViewGraph(
    root: {
      ScrollView(.vertical, offset: model.binding) {
        Text(model.content)
      }
    },
    size: size
  )
  _ = withTestFrame(size: size) { graph.render(into: $0) }
  let scroller = try scrollPortView(in: graph)

  let atDrawn = scroller.scroll(to: TerminalPosition(column: 0, row: 7))
  let back = scroller.scroll(to: TerminalPosition(column: 5, row: 1))

  #expect(atDrawn == .ignored)
  #expect(back == .handled)
  #expect(model.position == TerminalPosition(column: 0, row: 1))
  #expect(model.writes == 1)
}

@Test
func `a scroll view not yet laid out ignores a move`() {
  var offset = TerminalPosition(column: 0, row: 0)
  let view = ScrollView(offset: Binding(get: { offset }, set: { offset = $0 })) {
    Text("A\nB\nC")
  }

  #expect(view.scroll(to: TerminalPosition(column: 0, row: 1)) == .ignored)
  #expect(offset == TerminalPosition(column: 0, row: 0))
}

@Test
func `a scroll view's node shows its offset content and viewport to tools`() throws {
  let tall = BodyCounter()
  let wide = BodyCounter()
  wide.content = "ABCDEF\nB\nC\nD"
  let size = TerminalSize(columns: 4, rows: 2)
  let vertical = ViewGraph(
    root: { CountingRoot(counter: tall, axes: .vertical) }, size: size)
  let both = ViewGraph(root: { CountingRoot(counter: wide, axes: .all) }, size: size)
  _ = withTestFrame(size: size) { vertical.render(into: $0) }
  _ = withTestFrame(size: size) { both.render(into: $0) }
  _ = try scrollPortView(in: both).scroll(to: TerminalPosition(column: 1, row: 1))
  _ = withTestFrame(size: size) { both.render(into: $0) }

  #expect(
    scrollState(in: vertical) == [
      "scroll": .integer(0), "content": .integer(4), "viewport": .integer(2),
      "wheeled": .bool(false),
    ])
  #expect(
    scrollState(in: both) == [
      "scroll": .integer(1), "content": .integer(4), "viewport": .integer(2),
      "scrollColumns": .integer(1), "contentColumns": .integer(6),
      "viewportColumns": .integer(4), "wheeled": .bool(false),
    ])
}

@Test
func
  `a bound scroll view whose program refuses the move ignores it and draws the same rows`()
  throws
{
  let size = TerminalSize(columns: 4, rows: 2)
  let pinned = Binding(get: { TerminalPosition(column: 0, row: 0) }, set: { _ in })
  let graph = ViewGraph(
    root: {
      ScrollView(.vertical, offset: pinned) {
        Text("A\nB\nC\nD")
      }
    },
    size: size
  )
  _ = withTestFrame(size: size) { graph.render(into: $0) }

  let disposition = try scrollPortView(in: graph).scroll(
    to: TerminalPosition(column: 0, row: 1))
  graph.update()
  let buffer = withTestFrame(size: size) { graph.render(into: $0) }

  #expect(disposition == .ignored)
  assertInlineSnapshot(of: buffer, as: .bufferState) {
    """
    A · · ·
    B · · ·
    """
  }
}

@Test
func `a scroll view brought up to date and not yet drawn again still takes a move`()
  throws
{
  let counter = BodyCounter()
  let size = TerminalSize(columns: 4, rows: 2)
  let graph = ViewGraph(
    root: { CountingRoot(counter: counter, axes: .vertical) }, size: size)
  _ = withTestFrame(size: size) { graph.render(into: $0) }

  graph.update()
  let disposition = try scrollPortView(in: graph).scroll(
    to: TerminalPosition(column: 0, row: 1))
  let buffer = withTestFrame(size: size) { graph.render(into: $0) }

  #expect(counter.evaluations == 2)
  #expect(disposition == .handled)
  assertInlineSnapshot(of: buffer, as: .bufferState) {
    """
    B · · ·
    C · · ·
    """
  }
}

private final class BranchModel {
  var showsFirst = true
}

/// A root that shows one of two scroll views with no binding, each its own node.
private struct BranchRoot: View {
  let model: BranchModel

  var body: some View {
    if model.showsFirst {
      ScrollView { Text("A\nB\nC\nD") }
    } else {
      ScrollView { Text("A\nB\nC\nD") }
    }
  }
}

@Test
func `a scroll view that takes the place of another starts at the origin`() throws {
  let model = BranchModel()
  let size = TerminalSize(columns: 4, rows: 2)
  let graph = ViewGraph(root: { BranchRoot(model: model) }, size: size)
  _ = withTestFrame(size: size) { graph.render(into: $0) }
  _ = try scrollPortView(in: graph).scroll(to: TerminalPosition(column: 0, row: 2))
  _ = withTestFrame(size: size) { graph.render(into: $0) }

  model.showsFirst = false
  graph.update()
  let buffer = withTestFrame(size: size) { graph.render(into: $0) }

  #expect(
    try scrollPortView(in: graph).port?.offset == TerminalPosition(column: 0, row: 0))
  assertInlineSnapshot(of: buffer, as: .bufferState) {
    """
    A · · ·
    B · · ·
    """
  }
}

// MARK: - The wheel

/// A turn of the wheel over the cell at `column` and `row`.
private func turn(_ direction: MouseScrollDirection, at column: Int, _ row: Int)
  -> InputEvent
{
  .mouse(
    MouseEvent(
      kind: .scroll(direction), position: TerminalPosition(column: column, row: row))
  )
}

/// The rows each scroll view of `graph` is scrolled by, the outermost first.
private func scrolls(in graph: ViewGraph) -> [Int] {
  graph.layoutIfNeeded()
  return graph.diagnostics.nodes
    .filter { $0.viewType.hasPrefix("TesseraWidgets.ScrollView<") }
    .compactMap { node in
      guard case .integer(let row)? = node.viewState["scroll"] else {
        return nil
      }
      return row
    }
}

/// A scroll view two rows tall, scrolled by `inner` when given, above three rows of its
/// own, in a scroll view with no binding.
private struct NestedRoot: View {
  let inner: Binding<TerminalPosition>?

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        ScrollView(offset: inner) {
          Text("A\nB\nC\nD")
        }
        .frame(height: 2)
        Text("x\ny\nz")
      }
    }
  }
}

@Test
func `a turn of the wheel over a scroll view's blank cells moves it one row`() {
  let counter = BodyCounter()
  let size = TerminalSize(columns: 4, rows: 2)
  let graph = ViewGraph(
    root: { CountingRoot(counter: counter, axes: .vertical) }, size: size)
  _ = withTestFrame(size: size) { graph.render(into: $0) }

  let down = graph.dispatch(turn(.down, at: 3, 1))
  let moved = withTestFrame(size: size) { graph.render(into: $0) }
  let wheeled = scrollState(in: graph)["wheeled"]
  let up = graph.dispatch(turn(.up, at: 3, 1))
  let back = withTestFrame(size: size) { graph.render(into: $0) }

  #expect(down == .handled)
  #expect(up == .handled)
  #expect(wheeled == .bool(true))
  assertInlineSnapshot(of: moved, as: .bufferState) {
    """
    B · · ·
    C · · ·
    """
  }
  assertInlineSnapshot(of: back, as: .bufferState) {
    """
    A · · ·
    B · · ·
    """
  }
}

@Test
func `a turn of the wheel writes the row it moves to through the scroll view's binding`()
{
  let model = ScrollModel(
    content: "A\nB\nC\nD", position: TerminalPosition(column: 0, row: 0))
  let size = TerminalSize(columns: 4, rows: 2)
  let graph = ViewGraph(
    root: {
      ScrollView(.vertical, offset: model.binding) {
        Text(model.content)
      }
    },
    size: size
  )
  _ = withTestFrame(size: size) { graph.render(into: $0) }

  let disposition = graph.dispatch(turn(.down, at: 0, 0))

  #expect(disposition == .handled)
  #expect(model.position == TerminalPosition(column: 0, row: 1))
  #expect(model.writes == 1)
}

@Test
func `a sideways turn moves a scroll view one column only when it scrolls columns`() {
  let wide = BodyCounter()
  wide.content = "ABCDEF\nB\nC\nD"
  let size = TerminalSize(columns: 4, rows: 2)
  let both = ViewGraph(root: { CountingRoot(counter: wide, axes: .all) }, size: size)
  let rows = ViewGraph(root: { CountingRoot(counter: wide, axes: .vertical) }, size: size)
  _ = withTestFrame(size: size) { both.render(into: $0) }
  _ = withTestFrame(size: size) { rows.render(into: $0) }

  let right = both.dispatch(turn(.right, at: 0, 0))
  both.layoutIfNeeded()
  let rightOnRows = rows.dispatch(turn(.right, at: 0, 0))

  #expect(right == .handled)
  #expect(scrollState(in: both)["scrollColumns"] == .integer(1))
  #expect(scrollState(in: both)["scroll"] == .integer(0))
  #expect(rightOnRows == .ignored)
}

@Test
func `a left turn moves a scroll view one column back`() {
  let wide = BodyCounter()
  wide.content = "ABCDEF\nB\nC\nD"
  let size = TerminalSize(columns: 4, rows: 2)
  let graph = ViewGraph(root: { CountingRoot(counter: wide, axes: .all) }, size: size)
  _ = withTestFrame(size: size) { graph.render(into: $0) }

  let atStart = graph.dispatch(turn(.left, at: 0, 0))
  graph.dispatch(turn(.right, at: 0, 0))
  graph.layoutIfNeeded()
  graph.dispatch(turn(.right, at: 0, 0))
  graph.layoutIfNeeded()
  let left = graph.dispatch(turn(.left, at: 0, 0))
  graph.layoutIfNeeded()

  #expect(atStart == .ignored)
  #expect(left == .handled)
  #expect(scrollState(in: graph)["scrollColumns"] == .integer(1))
}

@Test
func `a turn at either end of a scroll view passes to the scroll view that holds it`() {
  let size = TerminalSize(columns: 4, rows: 3)
  let graph = ViewGraph(root: { NestedRoot(inner: nil) }, size: size)
  _ = withTestFrame(size: size) { graph.render(into: $0) }
  var trail: [String] = []

  for event in [
    turn(.up, at: 3, 0), turn(.down, at: 3, 0), turn(.down, at: 3, 0),
    turn(.down, at: 3, 0), turn(.down, at: 3, 0), turn(.up, at: 3, 0),
    turn(.up, at: 3, 0),
  ] {
    let disposition = graph.dispatch(event)
    trail.append("\(disposition) \(scrolls(in: graph))")
  }

  #expect(
    trail == [
      "ignored [0, 0]", "handled [0, 1]", "handled [0, 2]", "handled [1, 2]",
      "handled [2, 2]", "handled [1, 2]", "handled [1, 1]",
    ])
}

@Test
func `a turn a scroll view's program refuses passes to the scroll view that holds it`() {
  let pinned = Binding(get: { TerminalPosition(column: 0, row: 0) }, set: { _ in })
  let size = TerminalSize(columns: 4, rows: 3)
  let graph = ViewGraph(root: { NestedRoot(inner: pinned) }, size: size)
  _ = withTestFrame(size: size) { graph.render(into: $0) }

  let disposition = graph.dispatch(turn(.down, at: 0, 0))

  #expect(disposition == .handled)
  #expect(scrolls(in: graph) == [1, 0])
}
