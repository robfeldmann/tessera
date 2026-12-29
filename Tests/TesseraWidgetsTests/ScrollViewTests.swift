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

/// The environment that stops a scroll view drawing its indicators, so a test of how the
/// content moves reads the frame as the content alone fills it.
private var hiddenIndicators: EnvironmentValues {
  var environment = EnvironmentValues()
  environment.scrollIndicatorVisibility = .hidden
  return environment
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
    size: size,
    environment: hiddenIndicators
  )

  graph.layoutIfNeeded()

  #expect(recorder.proposals == [ProposedSize(width: 4, height: nil)])
  assertInlineSnapshot(of: graph, as: .viewGraph) {
    """
    root ScrollView [proposal=(4,2), measured=(4x2), frame=(0,0,4x2), clip=(0,0,4x2), needsRender]
      body TupleView [proposal=(4,2), measured=(4x2), frame=(0,0,4x2), clip=(0,0,4x2), needsRender]
        index(0) ConditionalView [proposal=(4,2), measured=(4x2), frame=(0,0,4x2), clip=(0,0,4x2), needsRender]
          branch(false) TupleView [proposal=(4,2), measured=(4x2), frame=(0,0,4x2), clip=(0,0,4x2), needsRender]
            index(0) EnvironmentReader [proposal=(4,2), measured=(4x2), frame=(0,0,4x2), clip=(0,0,4x2), needsRender]
              index(0) TupleView [proposal=(4,2), measured=(4x2), frame=(0,0,4x2), clip=(0,0,4x2), needsRender]
                index(0) ScrollViewport [proposal=(4,2), measured=(4x2), frame=(0,0,4x2), clip=(0,0,4x2), needsRender, handlers=["key"]]
                  index(0) ScrollColumn [proposal=(4,nil), measured=(7x5), frame=(0,0,7x5), clip=(0,0,4x2), needsRender]
                    index(0) SizedLeaf [proposal=(4,nil), measured=(7x5), frame=(0,0,7x5), clip=(0,0,4x2), needsRender, environmentOverrides=1]
    statistics: created=9 destroyed=0 updated=0 bodies=1 equatableSkips=0 leaves=0 measurements=9 placements=9 renders=0 reasons=[]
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
        TextRows("ABCD\nEFGH\nIJKL")
      }
    },
    size: size,
    environment: hiddenIndicators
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
    root ScrollView [proposal=(4,2), measured=(4x2), frame=(0,0,4x2), clip=(0,0,4x2)]
      body TupleView [proposal=(4,2), measured=(4x2), frame=(0,0,4x2), clip=(0,0,4x2)]
        index(0) ConditionalView [proposal=(4,2), measured=(4x2), frame=(0,0,4x2), clip=(0,0,4x2)]
          branch(false) TupleView [proposal=(4,2), measured=(4x2), frame=(0,0,4x2), clip=(0,0,4x2)]
            index(0) EnvironmentReader [proposal=(4,2), measured=(4x2), frame=(0,0,4x2), clip=(0,0,4x2)]
              index(0) TupleView [proposal=(4,2), measured=(4x2), frame=(0,0,4x2), clip=(0,0,4x2)]
                index(0) ScrollViewport [proposal=(4,2), measured=(4x2), frame=(0,0,4x2), clip=(0,0,4x2), handlers=["key"]]
                  index(0) ScrollColumn [proposal=(4,nil), measured=(4x3), frame=(0,0,4x3), clip=(0,0,4x2)]
                    index(0) Text [proposal=(4,nil), measured=(4x3), frame=(0,0,4x3), clip=(0,0,4x2), environmentOverrides=1]
    statistics: created=9 destroyed=0 updated=0 bodies=1 equatableSkips=0 leaves=0 measurements=9 placements=9 renders=1 reasons=["renderRequested"]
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
        TextRows(model.content)
      }
    },
    size: size,
    environment: hiddenIndicators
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
    root ScrollView [proposal=(3,2), measured=(3x2), frame=(0,0,3x2), clip=(0,0,3x2)]
      body TupleView [proposal=(3,2), measured=(3x2), frame=(0,0,3x2), clip=(0,0,3x2)]
        index(0) ConditionalView [proposal=(3,2), measured=(3x2), frame=(0,0,3x2), clip=(0,0,3x2)]
          branch(false) TupleView [proposal=(3,2), measured=(3x2), frame=(0,0,3x2), clip=(0,0,3x2)]
            index(0) EnvironmentReader [proposal=(3,2), measured=(3x2), frame=(0,0,3x2), clip=(0,0,3x2)]
              index(0) TupleView [proposal=(3,2), measured=(3x2), frame=(0,0,3x2), clip=(0,0,3x2)]
                index(0) ScrollViewport [proposal=(3,2), measured=(3x2), frame=(0,0,3x2), clip=(0,0,3x2), handlers=["key"]]
                  index(0) ScrollColumn [proposal=(nil,2), measured=(5x2), frame=(-2,0,5x2), clip=(0,0,3x2)]
                    index(0) Text [proposal=(nil,2), measured=(5x2), frame=(-2,0,5x2), clip=(0,0,3x2), environmentOverrides=1]
    statistics: created=9 destroyed=0 updated=0 bodies=1 equatableSkips=0 leaves=0 measurements=9 placements=9 renders=1 reasons=["renderRequested"]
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
        TextRows(model.content)
      }
    },
    size: size,
    environment: hiddenIndicators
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
    root ScrollView [proposal=(3,2), measured=(3x2), frame=(0,0,3x2), clip=(0,0,3x2)]
      body TupleView [proposal=(3,2), measured=(3x2), frame=(0,0,3x2), clip=(0,0,3x2)]
        index(0) ConditionalView [proposal=(3,2), measured=(3x2), frame=(0,0,3x2), clip=(0,0,3x2)]
          branch(false) TupleView [proposal=(3,2), measured=(3x2), frame=(0,0,3x2), clip=(0,0,3x2)]
            index(0) EnvironmentReader [proposal=(3,2), measured=(3x2), frame=(0,0,3x2), clip=(0,0,3x2)]
              index(0) TupleView [proposal=(3,2), measured=(3x2), frame=(0,0,3x2), clip=(0,0,3x2)]
                index(0) ScrollViewport [proposal=(3,2), measured=(3x2), frame=(0,0,3x2), clip=(0,0,3x2), handlers=["key"]]
                  index(0) ScrollColumn [proposal=(nil,nil), measured=(5x3), frame=(-2,-1,5x3), clip=(0,0,3x2)]
                    index(0) Text [proposal=(nil,nil), measured=(5x3), frame=(-2,-1,5x3), clip=(0,0,3x2), environmentOverrides=1]
    statistics: created=9 destroyed=0 updated=0 bodies=1 equatableSkips=0 leaves=0 measurements=9 placements=9 renders=1 reasons=["renderRequested"]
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
    size: size,
    environment: hiddenIndicators
  )

  graph.layoutIfNeeded()

  #expect(recorder.proposals == [.unspecified])
  assertInlineSnapshot(of: graph, as: .viewGraph) {
    """
    root UnspecifiedHost [proposal=(2,2), measured=(7x5), frame=(0,0,2x2), clip=(0,0,2x2), needsRender]
      index(0) ScrollView [proposal=(nil,nil), measured=(7x5), frame=(0,0,7x5), clip=(0,0,2x2), needsRender]
        body TupleView [proposal=(nil,nil), measured=(7x5), frame=(0,0,7x5), clip=(0,0,2x2), needsRender]
          index(0) ConditionalView [proposal=(nil,nil), measured=(7x5), frame=(0,0,7x5), clip=(0,0,2x2), needsRender]
            branch(false) TupleView [proposal=(nil,nil), measured=(7x5), frame=(0,0,7x5), clip=(0,0,2x2), needsRender]
              index(0) EnvironmentReader [proposal=(nil,nil), measured=(7x5), frame=(0,0,7x5), clip=(0,0,2x2), needsRender]
                index(0) TupleView [proposal=(nil,nil), measured=(7x5), frame=(0,0,7x5), clip=(0,0,2x2), needsRender]
                  index(0) ScrollViewport [proposal=(nil,nil), measured=(7x5), frame=(0,0,7x5), clip=(0,0,2x2), needsRender]
                    index(0) ScrollColumn [proposal=(nil,nil), measured=(7x5), frame=(0,0,7x5), clip=(0,0,2x2), needsRender]
                      index(0) SizedLeaf [proposal=(nil,nil), measured=(7x5), frame=(0,0,7x5), clip=(0,0,2x2), needsRender, environmentOverrides=1]
    statistics: created=10 destroyed=0 updated=0 bodies=1 equatableSkips=0 leaves=0 measurements=10 placements=10 renders=0 reasons=[]
    requirements: requested=[] effective=unavailable
    """
  }
}

/// The frame of the text the scroll view in `graph` holds.
@MainActor
private func textFrame(in graph: ViewGraph) -> Rect? {
  graph.diagnostics.nodes.first { $0.viewType == "TesseraCore.TextRows" }?.frame
}

@Test
@MainActor
func `offsets clamp after binding content and viewport changes without writeback`() {
  let model = ScrollModel(
    content: "A\nB\nC",
    position: TerminalPosition(column: 4, row: 1)
  )
  let graph = ViewGraph(
    root: {
      ScrollView(.vertical, offset: model.binding) {
        TextRows(model.content)
      }
    },
    size: TerminalSize(columns: 4, rows: 2),
    environment: hiddenIndicators
  )

  _ = withTestFrame(size: TerminalSize(columns: 4, rows: 2)) { graph.render(into: $0) }
  #expect(
    textFrame(in: graph) == Rect(column: 0, row: -1, columns: 1, rows: 3))

  model.position = TerminalPosition(column: 7, row: 20)
  graph.update()
  _ = withTestFrame(size: TerminalSize(columns: 4, rows: 2)) { graph.render(into: $0) }
  #expect(
    textFrame(in: graph) == Rect(column: 0, row: -1, columns: 1, rows: 3))

  model.content = "A\nB\nC\nD\nE"
  graph.update()
  _ = withTestFrame(size: TerminalSize(columns: 4, rows: 2)) { graph.render(into: $0) }
  #expect(
    textFrame(in: graph) == Rect(column: 0, row: -3, columns: 1, rows: 5))

  graph.resize(to: TerminalSize(columns: 4, rows: 4))
  _ = withTestFrame(size: TerminalSize(columns: 4, rows: 4)) { graph.render(into: $0) }
  #expect(
    textFrame(in: graph) == Rect(column: 0, row: -1, columns: 1, rows: 5))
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
          TextRows(model.content)
        }
        .frame(width: 6, height: 2)
        TextRows("x")
      }
    },
    size: TerminalSize(columns: 6, rows: 2),
    environment: hiddenIndicators
  )
  func contentFrame() -> Rect? {
    let nodes = graph.diagnostics.nodes
    let scroll = nodes.first { $0.viewType.hasPrefix("TesseraWidgets.ScrollViewport<") }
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
      TextRows(counter.content)
    }
    .scrollIndicators(.hidden)
  }
}

/// The scroll view below the root of `graph`, as the graph holds it now.
private func scrollPortView(in graph: ViewGraph) throws -> any _ScrollPortView {
  let node = try #require(
    graph.diagnostics.nodes.first {
      $0.viewType.hasPrefix("TesseraWidgets.ScrollViewport<")
    })
  return try #require(graph.view(at: node.identity) as? any _ScrollPortView)
}

/// The state tools read of the scroll view below the root of `graph`.
private func scrollState(in graph: ViewGraph) -> [String: DescriptionValue] {
  graph.diagnostics.nodes.first {
    $0.viewType.hasPrefix("TesseraWidgets.ScrollViewport<")
  }?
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
    root: { CountingRoot(counter: counter, axes: .vertical) }, size: size,
    environment: hiddenIndicators
  )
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
    root: { CountingRoot(counter: counter, axes: .vertical) }, size: size,
    environment: hiddenIndicators
  )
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
    root: { CountingRoot(counter: counter, axes: .vertical) }, size: size,
    environment: hiddenIndicators
  )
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
        TextRows(model.content)
      }
    },
    size: size,
    environment: hiddenIndicators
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
        TextRows(model.content)
      }
    },
    size: size,
    environment: hiddenIndicators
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
  let view = ScrollViewport(offset: Binding(get: { offset }, set: { offset = $0 })) {
    TextRows("A\nB\nC")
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
    root: { CountingRoot(counter: tall, axes: .vertical) }, size: size,
    environment: hiddenIndicators
  )
  let both = ViewGraph(
    root: { CountingRoot(counter: wide, axes: .all) }, size: size,
    environment: hiddenIndicators
  )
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
        TextRows("A\nB\nC\nD")
      }
    },
    size: size,
    environment: hiddenIndicators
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
    root: { CountingRoot(counter: counter, axes: .vertical) }, size: size,
    environment: hiddenIndicators
  )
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
      ScrollView { TextRows("A\nB\nC\nD") }
    } else {
      ScrollView { TextRows("A\nB\nC\nD") }
    }
  }
}

@Test
func `a scroll view that takes the place of another starts at the origin`() throws {
  let model = BranchModel()
  let size = TerminalSize(columns: 4, rows: 2)
  let graph = ViewGraph(
    root: { BranchRoot(model: model) }, size: size,
    environment: hiddenIndicators
  )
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
    .filter { $0.viewType.hasPrefix("TesseraWidgets.ScrollViewport<") }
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
          TextRows("A\nB\nC\nD")
        }
        .scrollIndicators(.hidden)
        .frame(height: 2)
        TextRows("x\ny\nz")
      }
    }
    .scrollIndicators(.hidden)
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
        TextRows(model.content)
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
  _ = graph.dispatch(turn(.right, at: 0, 0))
  graph.layoutIfNeeded()
  _ = graph.dispatch(turn(.right, at: 0, 0))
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

// MARK: - The mark

private final class MarkModel {
  var content: String

  init(content: String) {
    self.content = content
  }
}

private func markGraph(
  _ model: MarkModel,
  axes: Axis.Set = .vertical,
  size: TerminalSize,
  visibility: ScrollIndicatorVisibility = .automatic
) -> ViewGraph {
  ViewGraph(
    root: {
      ScrollView(axes) {
        TextRows(model.content)
      }
      .scrollIndicators(visibility)
    },
    size: size
  )
}

@Test
func `a scroll view whose content overflows rows draws its mark in the last column`()
  throws
{
  let size = TerminalSize(columns: 6, rows: 3)
  let graph = markGraph(MarkModel(content: "AAAA\nBBBB\nCCCC\nDDDD\nEEEE"), size: size)

  let buffer = withTestFrame(size: size) { graph.render(into: $0) }

  let port = try #require(try scrollPortView(in: graph).port)
  #expect(port.viewportSize == TerminalSize(columns: 5, rows: 3))
  #expect(port.contentSize == TerminalSize(columns: 4, rows: 5))
  assertInlineSnapshot(of: buffer, as: .bufferState) {
    """
    A A A A · █{fg=ansi(TesseraTerminalANSI.ANSIColor.brightCyan)}
    B B B B · │{dim}
    C C C C · │{dim}
    """
  }
}

@Test
func `the mark comes and goes as the content crosses the height of the viewport`() throws
{
  let size = TerminalSize(columns: 8, rows: 2)
  let model = MarkModel(content: "AA\nBB")
  let graph = markGraph(model, size: size)

  let fits = withTestFrame(size: size) { graph.render(into: $0) }
  let fitting = try #require(try scrollPortView(in: graph).port)

  model.content = "AA\nBB\nCC"
  graph.update()
  let overflows = withTestFrame(size: size) { graph.render(into: $0) }
  let overflowing = try #require(try scrollPortView(in: graph).port)

  model.content = "AA\nBB"
  graph.update()
  let fitsAgain = withTestFrame(size: size) { graph.render(into: $0) }

  #expect(fitting.viewportSize == size)
  #expect(overflowing.viewportSize == TerminalSize(columns: 7, rows: 2))
  #expect(fitsAgain == fits)
  assertInlineSnapshot(of: fits, as: .bufferState) {
    """
    A A · · · · · ·
    B B · · · · · ·
    """
  }
  assertInlineSnapshot(of: overflows, as: .bufferState) {
    """
    A A · · · · · █{fg=ansi(TesseraTerminalANSI.ANSIColor.brightCyan)}
    B B · · · · · │{dim}
    """
  }
}

@Test
func `content that fits at the whole width keeps it though one column less would wrap`()
  throws
{
  let size = TerminalSize(columns: 8, rows: 1)
  let graph = markGraph(MarkModel(content: "ab cd ef"), size: size)

  let first = withTestFrame(size: size) { graph.render(into: $0) }
  graph.update()
  let second = withTestFrame(size: size) { graph.render(into: $0) }

  let port = try #require(try scrollPortView(in: graph).port)
  #expect(port.viewportSize == size)
  #expect(port.contentSize == TerminalSize(columns: 8, rows: 1))
  #expect(second == first)
  assertInlineSnapshot(of: first, as: .bufferState) {
    """
    a b   c d   e f
    """
  }
}

@Test
func `a mark that narrows the content wraps one more line and the view settles`() throws {
  let size = TerminalSize(columns: 8, rows: 2)
  let graph = markGraph(MarkModel(content: "ab cd ef\ngh\nij"), size: size)

  let first = withTestFrame(size: size) { graph.render(into: $0) }
  graph.layoutIfNeeded()
  graph.update()
  let second = withTestFrame(size: size) { graph.render(into: $0) }

  let port = try #require(try scrollPortView(in: graph).port)
  #expect(port.viewportSize == TerminalSize(columns: 7, rows: 2))
  #expect(port.contentSize == TerminalSize(columns: 5, rows: 4))
  #expect(second == first)
  assertInlineSnapshot(of: first, as: .bufferState) {
    """
    a b   c d · · █{fg=ansi(TesseraTerminalANSI.ANSIColor.brightCyan)}
    e f · · · · · │{dim}
    """
  }
}

@Test
func `a scroll view whose content overflows columns draws its mark in the last row`()
  throws
{
  let size = TerminalSize(columns: 4, rows: 3)
  let graph = markGraph(
    MarkModel(content: "ABCDEFGH\nIJKLMNOP"), axes: .horizontal, size: size)

  let buffer = withTestFrame(size: size) { graph.render(into: $0) }

  let port = try #require(try scrollPortView(in: graph).port)
  #expect(port.viewportSize == TerminalSize(columns: 4, rows: 2))
  assertInlineSnapshot(of: buffer, as: .bufferState) {
    """
    A B C D
    I J K L
    ━{fg=ansi(TesseraTerminalANSI.ANSIColor.brightCyan)} ━{fg=ansi(TesseraTerminalANSI.ANSIColor.brightCyan)} ─{dim} ─{dim}
    """
  }
}

@Test
func `a scroll view that overflows both axes leaves the corner to the content's clip`()
  throws
{
  let size = TerminalSize(columns: 4, rows: 3)
  let graph = markGraph(
    MarkModel(content: "ABCDEFGH\nIJKLMNOP\nQRSTUVWX\nYZ012345"), axes: .all, size: size)

  let buffer = withTestFrame(size: size) { graph.render(into: $0) }

  let port = try #require(try scrollPortView(in: graph).port)
  #expect(port.viewportSize == TerminalSize(columns: 3, rows: 2))
  assertInlineSnapshot(of: buffer, as: .bufferState) {
    """
    A B C █{fg=ansi(TesseraTerminalANSI.ANSIColor.brightCyan)}
    I J K │{dim}
    ━{fg=ansi(TesseraTerminalANSI.ANSIColor.brightCyan)} ─{dim} ─{dim} ·
    """
  }
}

@Test
func `a scroll view told to hide its marks keeps its whole frame`() throws {
  let size = TerminalSize(columns: 6, rows: 3)
  let graph = markGraph(
    MarkModel(content: "AAAA\nBBBB\nCCCC\nDDDD\nEEEE"), size: size, visibility: .hidden)

  let buffer = withTestFrame(size: size) { graph.render(into: $0) }

  #expect(try scrollPortView(in: graph).port?.viewportSize == size)
  assertInlineSnapshot(of: buffer, as: .bufferState) {
    """
    A A A A · ·
    B B B B · ·
    C C C C · ·
    """
  }
}

@Test
func `the nearest scroll view's visibility is the one a scroll view reads`() throws {
  let size = TerminalSize(columns: 6, rows: 3)
  let graph = ViewGraph(
    root: {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          ScrollView {
            TextRows("AAAA\nBBBB\nCCCC\nDDDD")
          }
          .scrollIndicators(.automatic)
          .frame(width: 5, height: 2)
          TextRows("1\n2\n3\n4")
        }
      }
      .scrollIndicators(.hidden)
    },
    size: size
  )

  let buffer = withTestFrame(size: size) { graph.render(into: $0) }

  assertInlineSnapshot(of: buffer, as: .bufferState) {
    """
    A A A A █{fg=ansi(TesseraTerminalANSI.ANSIColor.brightCyan)} ·
    B B B B │{dim} ·
    1 · · · · ·
    """
  }
}

@Test
func `a scroll view in a frame of one column draws no mark and keeps its content`() throws
{
  let size = TerminalSize(columns: 1, rows: 2)
  let graph = markGraph(MarkModel(content: "A\nB\nC"), size: size)

  let buffer = withTestFrame(size: size) { graph.render(into: $0) }

  #expect(try scrollPortView(in: graph).port?.viewportSize == size)
  assertInlineSnapshot(of: buffer, as: .bufferState) {
    """
    A
    B
    """
  }
}

@Test
func `a scroll view's node reads the viewport the marks leave`() {
  let size = TerminalSize(columns: 4, rows: 3)
  let graph = markGraph(
    MarkModel(content: "ABCDEFGH\nIJKLMNOP\nQRSTUVWX\nYZ012345"), axes: .all, size: size)
  _ = withTestFrame(size: size) { graph.render(into: $0) }

  let state = scrollState(in: graph)

  #expect(state["viewport"] == .integer(2))
  #expect(state["viewportColumns"] == .integer(3))
  #expect(state["content"] == .integer(4))
  #expect(state["contentColumns"] == .integer(8))
}

private struct WidthDependentLeaf: LeafView {
  let rowsAt: @Sendable (Int) -> Int

  init(rowsAt: @escaping @Sendable (Int) -> Int) {
    self.rowsAt = rowsAt
  }

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    let columns = proposal.width ?? 8
    return TerminalSize(columns: columns, rows: rowsAt(columns))
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {}
}

private struct ProposingHost<Content: View>: View, _LayoutView {
  typealias Body = Never

  let proposal: ProposedSize
  let content: Content

  init(proposal: ProposedSize, @ViewBuilder content: () -> Content) {
    self.proposal = proposal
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
    subviews[0].measure(self.proposal)
  }

  func _placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) {
    subviews[0].place(bounds.origin, self.proposal)
  }
}

private func viewport(of view: some View, size: TerminalSize) throws -> TerminalSize {
  let graph = ViewGraph(root: { view }, size: size)
  graph.layoutIfNeeded()
  return try #require(try scrollPortView(in: graph).port).viewportSize
}

@Test
func `a frame with no rows or no columns reserves no mark edge`() throws {
  let content = SizedLeaf(
    size: TerminalSize(columns: 5, rows: 5), recorder: MeasurementRecorder())

  #expect(
    try viewport(of: ScrollView { content }, size: TerminalSize(columns: 3, rows: 0))
      == TerminalSize(columns: 3, rows: 0))
  #expect(
    try viewport(
      of: ScrollView(.horizontal) { content }, size: TerminalSize(columns: 0, rows: 3))
      == TerminalSize(columns: 0, rows: 3))
}

@Test
func
  `a mark on one axis that makes the other overflow settles on both after a third pass`()
  throws
{
  let content = SizedLeaf(
    size: TerminalSize(columns: 9, rows: 3), recorder: MeasurementRecorder())

  #expect(
    try viewport(
      of: ScrollView(.all) { content }, size: TerminalSize(columns: 8, rows: 3))
      == TerminalSize(columns: 7, rows: 2))
}

@Test
func `a mark stays once taken though the content then fits without it`() throws {
  let leaf = WidthDependentLeaf { $0 >= 8 ? 5 : 2 }
  let graph = ViewGraph(
    root: { ScrollView { leaf } }, size: TerminalSize(columns: 8, rows: 3))
  graph.layoutIfNeeded()

  let port = try #require(try scrollPortView(in: graph).port)

  #expect(port.viewportSize == TerminalSize(columns: 7, rows: 2))
  #expect(port.contentSize == TerminalSize(columns: 7, rows: 2))
}

@Test
func `a scroll view measured without a width is as wide as its content and its mark`()
  throws
{
  let content = SizedLeaf(
    size: TerminalSize(columns: 7, rows: 5), recorder: MeasurementRecorder())
  let graph = ViewGraph(
    root: {
      ProposingHost(proposal: ProposedSize(width: nil, height: 3)) {
        ScrollView { content }
      }
    },
    size: TerminalSize(columns: 20, rows: 10))
  graph.layoutIfNeeded()

  #expect(
    try #require(try scrollPortView(in: graph).port).viewportSize
      == TerminalSize(columns: 7, rows: 3))
}

@Test
func `a one row frame draws no mark under a horizontal scroll view`() throws {
  let size = TerminalSize(columns: 4, rows: 1)
  let graph = markGraph(MarkModel(content: "ABCDEFGH"), axes: .horizontal, size: size)

  let buffer = withTestFrame(size: size) { graph.render(into: $0) }

  #expect(try scrollPortView(in: graph).port?.viewportSize == size)
  assertInlineSnapshot(of: buffer, as: .bufferState) {
    """
    A B C D
    """
  }
}

@Test
func `a column that wraps one more line comes and goes as the text changes`() throws {
  let size = TerminalSize(columns: 8, rows: 1)
  let model = MarkModel(content: "ab cd ef")
  let graph = markGraph(model, size: size)
  func port() throws -> ScrollPort {
    try #require(try scrollPortView(in: graph).port)
  }

  _ = withTestFrame(size: size) { graph.render(into: $0) }
  let fits = try port().viewportSize

  model.content = "ab cd ef gh"
  graph.update()
  let marked = withTestFrame(size: size) { graph.render(into: $0) }
  let overflowing = try port()

  model.content = "ab cd ef"
  graph.update()
  _ = withTestFrame(size: size) { graph.render(into: $0) }
  let fitsAgain = try port().viewportSize

  #expect(fits == size)
  #expect(overflowing.viewportSize == TerminalSize(columns: 7, rows: 1))
  #expect(overflowing.contentSize == TerminalSize(columns: 5, rows: 2))
  #expect(fitsAgain == size)
  assertInlineSnapshot(of: marked, as: .bufferState) {
    """
    a b   c d · · █{fg=ansi(TesseraTerminalANSI.ANSIColor.brightCyan)}
    """
  }
}

@Test
func `a move of one row measures the scroll view and none of a thousand rows`() throws {
  let size = TerminalSize(columns: 80, rows: 24)
  let graph = ViewGraph(
    root: {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(0..<1_000, id: \.self) { TextRows("row \($0)") }
        }
      }
    },
    size: size)
  graph.layoutIfNeeded()
  let scroller = try scrollPortView(in: graph)

  _ = scroller.scroll(to: TerminalPosition(column: 0, row: 1))
  graph.layoutIfNeeded()

  #expect(graph.statistics.measurements == 7)
}

// MARK: - Several views

@Test
@MainActor
func `a divider and a spacer in a scroll view follow its column, in a row too`() {
  let page = ScrollView {
    TextRows("A")
    Divider()
    TextRows("B")
    Spacer(minLength: 2)
    TextRows("C")
  }

  assertInlineSnapshot(of: drawnText(page, columns: 3, rows: 6), as: .lines) {
    """
    A
    ───
    B


    C
    """
  }
  assertInlineSnapshot(of: drawnText(HStack { page }, columns: 3, rows: 6), as: .lines) {
    """
    A
    ───
    B


    C
    """
  }
}

/// The offset, content size and rows of a `size` frame of `graph` before and after its
/// scroll view moves to `offset`.
private func frames(
  of graph: ViewGraph, size: TerminalSize, movingTo offset: TerminalPosition
) throws -> (first: Buffer, contentSize: TerminalSize?, moved: Buffer) {
  let first = withTestFrame(size: size) { graph.render(into: $0) }
  let contentSize = try scrollPortView(in: graph).port?.contentSize
  _ = try scrollPortView(in: graph).scroll(to: offset)
  let moved = withTestFrame(size: size) { graph.render(into: $0) }
  return (first, contentSize, moved)
}

@Test
func `the two views of a scroll view stack and scroll as one`() throws {
  let size = TerminalSize(columns: 4, rows: 2)
  let graph = ViewGraph(
    root: {
      ScrollView {
        TextRows("A\nB")
        TextRows("C")
      }
    }, size: size, environment: hiddenIndicators)

  let drawn = try frames(
    of: graph, size: size, movingTo: TerminalPosition(column: 0, row: 1))

  #expect(drawn.contentSize == TerminalSize(columns: 1, rows: 3))
  assertInlineSnapshot(of: drawn.first, as: .bufferState) {
    """
    A · · ·
    B · · ·
    """
  }
  assertInlineSnapshot(of: drawn.moved, as: .bufferState) {
    """
    B · · ·
    C · · ·
    """
  }
}

@Test
func `the views of a ForEach stack in a scroll view`() throws {
  let size = TerminalSize(columns: 6, rows: 2)
  let graph = ViewGraph(
    root: {
      ScrollView {
        ForEach(["one", "two", "three"], id: \.self) { TextRows($0) }
      }
    }, size: size, environment: hiddenIndicators)

  let drawn = try frames(
    of: graph, size: size, movingTo: TerminalPosition(column: 0, row: 1))

  #expect(drawn.contentSize == TerminalSize(columns: 5, rows: 3))
  assertInlineSnapshot(of: drawn.first, as: .bufferState) {
    """
    o n e · · ·
    t w o · · ·
    """
  }
  assertInlineSnapshot(of: drawn.moved, as: .bufferState) {
    """
    t w o · · ·
    t h r e e ·
    """
  }
}

@Test
func `a second view that comes into a scroll view stands below the first`() {
  let model = BranchModel()
  model.showsFirst = false
  let size = TerminalSize(columns: 4, rows: 3)
  let graph = ViewGraph(
    root: {
      ScrollView {
        TextRows("A")
        if model.showsFirst {
          TextRows("B")
        }
      }
    }, size: size, environment: hiddenIndicators)
  let alone = withTestFrame(size: size) { graph.render(into: $0) }

  model.showsFirst = true
  graph.update()
  let joined = withTestFrame(size: size) { graph.render(into: $0) }

  assertInlineSnapshot(of: alone, as: .bufferState) {
    """
    A · · ·
    · · · ·
    · · · ·
    """
  }
  assertInlineSnapshot(of: joined, as: .bufferState) {
    """
    A · · ·
    B · · ·
    · · · ·
    """
  }
}

@Test
func `a horizontal scroll view stacks its views and is as wide as the widest`() throws {
  let size = TerminalSize(columns: 4, rows: 2)
  let graph = ViewGraph(
    root: {
      ScrollView(.horizontal) {
        TextRows("ABCDEF")
        TextRows("abc")
      }
    }, size: size, environment: hiddenIndicators)

  let drawn = try frames(
    of: graph, size: size, movingTo: TerminalPosition(column: 2, row: 0))

  #expect(drawn.contentSize == TerminalSize(columns: 6, rows: 2))
  assertInlineSnapshot(of: drawn.moved, as: .bufferState) {
    """
    C D E F
    c · · ·
    """
  }
}

@Test
func `views that wrap stack beside the mark and scroll to the last`() throws {
  let size = TerminalSize(columns: 6, rows: 3)
  let graph = ViewGraph(
    root: {
      ScrollView {
        TextRows("ab cd ef")
        TextRows("g")
        TextRows("hi jk l")
      }
    }, size: size)

  let drawn = try frames(
    of: graph, size: size, movingTo: TerminalPosition(column: 0, row: 9))

  #expect(drawn.contentSize == TerminalSize(columns: 5, rows: 5))
  assertInlineSnapshot(of: drawn.first, as: .bufferState) {
    """
    a b   c d █{fg=ansi(TesseraTerminalANSI.ANSIColor.brightCyan)}
    e f · · · │{dim}
    g · · · · │{dim}
    """
  }
  assertInlineSnapshot(of: drawn.moved, as: .bufferState) {
    """
    g · · · · │{dim}
    h i   j k │{dim}
    l · · · · █{fg=ansi(TesseraTerminalANSI.ANSIColor.brightCyan)}
    """
  }
}

@Test
func `a scroll view of both axes stacks its views`() throws {
  let size = TerminalSize(columns: 4, rows: 2)
  let graph = ViewGraph(
    root: {
      ScrollView([.horizontal, .vertical]) {
        TextRows("ABCDEF")
        TextRows("abc")
        TextRows("xyz")
      }
    }, size: size, environment: hiddenIndicators)

  let drawn = try frames(
    of: graph, size: size, movingTo: TerminalPosition(column: 2, row: 1))

  #expect(drawn.contentSize == TerminalSize(columns: 6, rows: 3))
  assertInlineSnapshot(of: drawn.moved, as: .bufferState) {
    """
    c · · ·
    z · · ·
    """
  }
}

@Test
func `a scroll view whose views all go away has no content and no offset`() throws {
  let model = BranchModel()
  model.showsFirst = true
  let size = TerminalSize(columns: 4, rows: 2)
  let graph = ViewGraph(
    root: {
      ScrollView {
        if model.showsFirst {
          TextRows("A\nB")
          TextRows("C")
        }
      }
    }, size: size, environment: hiddenIndicators)
  _ = try frames(of: graph, size: size, movingTo: TerminalPosition(column: 0, row: 1))

  model.showsFirst = false
  graph.update()
  let emptied = withTestFrame(size: size) { graph.render(into: $0) }

  let port = try scrollPortView(in: graph).port
  #expect(port?.contentSize == TerminalSize(columns: 0, rows: 0))
  #expect(port?.offset == TerminalPosition(column: 0, row: 0))
  assertInlineSnapshot(of: emptied, as: .bufferState) {
    """
    · · · ·
    · · · ·
    """
  }
}
