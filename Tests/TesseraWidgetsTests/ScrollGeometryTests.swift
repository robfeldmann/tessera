import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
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

/// A program that shows a scroll view of numbered lines and keeps every geometry it is
/// given.
private final class GeometryModel {
  var lines: Int
  var axes: Axis.Set = .vertical
  var reportsGeometry = true
  var told: [ScrollGeometry] = []
  /// What the program does with each geometry, beside keeping it.
  var answer: (GeometryModel, ScrollGeometry) -> Void = { _, _ in }

  /// Each geometry told, as `content viewport offset maximum`, sizes as columns by rows
  /// and positions as column and row.
  var toldDescriptions: [String] {
    told.map { geometry in
      "\(geometry.contentSize.columns)x\(geometry.contentSize.rows) "
        + "\(geometry.viewportSize.columns)x\(geometry.viewportSize.rows) "
        + "\(geometry.offset.column),\(geometry.offset.row) "
        + "\(geometry.maximumOffset.column),\(geometry.maximumOffset.row)"
    }
  }

  init(lines: Int) {
    self.lines = lines
  }
}

/// The scroll view of `model`, alone, reporting its geometry while the model says so.
private struct GeometryRoot: View {
  let model: GeometryModel

  var body: some View {
    let scroll = ScrollView(model.axes) {
      Text((1...model.lines).map { "line \($0)" }.joined(separator: "\n"))
    }
    // One expression of one type, so the scroll view keeps its node whether it reports.
    model.reportsGeometry
      ? scroll.onScrollGeometryChange { geometry in
        model.told.append(geometry)
        model.answer(model, geometry)
      } : scroll
  }
}

/// The scroll view below the root of `graph`, as the graph holds it now.
private func scrollPortView(in graph: ViewGraph) throws -> any _ScrollPortView {
  let node = try #require(
    graph.diagnostics.nodes.first { $0.viewType.hasPrefix("TesseraWidgets.ScrollView<") })
  return try #require(graph.view(at: node.identity) as? any _ScrollPortView)
}

@Test
func `the first layout tells the program the scroll view's geometry`() {
  let model = GeometryModel(lines: 5)
  let size = TerminalSize(columns: 8, rows: 2)
  let graph = ViewGraph(root: { GeometryRoot(model: model) }, size: size)

  _ = withTestFrame(size: size) { graph.render(into: $0) }

  #expect(model.toldDescriptions == ["6x5 7x2 0,0 0,3"])
}

@Test
func `a resize tells the program the new viewport`() {
  let model = GeometryModel(lines: 5)
  let graph = ViewGraph(
    root: { GeometryRoot(model: model) }, size: TerminalSize(columns: 8, rows: 2))
  _ = withTestFrame(size: TerminalSize(columns: 8, rows: 2)) { graph.render(into: $0) }

  graph.resize(to: TerminalSize(columns: 8, rows: 4))
  _ = withTestFrame(size: TerminalSize(columns: 8, rows: 4)) { graph.render(into: $0) }

  #expect(model.toldDescriptions == ["6x5 7x2 0,0 0,3", "6x5 7x4 0,0 0,1"])
}

@Test
func `a change of content tells the program the new content size`() {
  let model = GeometryModel(lines: 5)
  let size = TerminalSize(columns: 8, rows: 2)
  let graph = ViewGraph(root: { GeometryRoot(model: model) }, size: size)
  _ = withTestFrame(size: size) { graph.render(into: $0) }

  model.lines = 9
  graph.update()
  _ = withTestFrame(size: size) { graph.render(into: $0) }

  #expect(model.toldDescriptions == ["6x5 7x2 0,0 0,3", "6x9 7x2 0,0 0,7"])
}

@Test
func `a move tells the program the new offset`() throws {
  let model = GeometryModel(lines: 5)
  let size = TerminalSize(columns: 8, rows: 2)
  let graph = ViewGraph(root: { GeometryRoot(model: model) }, size: size)
  _ = withTestFrame(size: size) { graph.render(into: $0) }

  _ = try scrollPortView(in: graph).scroll(to: TerminalPosition(column: 0, row: 2))
  _ = withTestFrame(size: size) { graph.render(into: $0) }

  #expect(model.toldDescriptions == ["6x5 7x2 0,0 0,3", "6x5 7x2 0,2 0,3"])
}

@Test
func `a layout that leaves the geometry as it was tells the program nothing`() {
  let model = GeometryModel(lines: 5)
  let size = TerminalSize(columns: 8, rows: 2)
  let graph = ViewGraph(root: { GeometryRoot(model: model) }, size: size)
  _ = withTestFrame(size: size) { graph.render(into: $0) }

  graph.resize(to: TerminalSize(columns: 8, rows: 3))
  graph.resize(to: size)
  graph.update()
  _ = withTestFrame(size: size) { graph.render(into: $0) }

  #expect(model.told.count == 1)
}

@Test
func
  `a scroll view given the action after its first layout tells it at the next frame`()
{
  let model = GeometryModel(lines: 5)
  model.reportsGeometry = false
  let size = TerminalSize(columns: 8, rows: 2)
  let graph = ViewGraph(root: { GeometryRoot(model: model) }, size: size)
  _ = withTestFrame(size: size) { graph.render(into: $0) }

  model.reportsGeometry = true
  graph.update()
  _ = withTestFrame(size: size) { graph.render(into: $0) }

  #expect(model.toldDescriptions == ["6x5 7x2 0,0 0,3"])
}

/// A program whose heading shows whether there is anything to scroll and pages by its own
/// count, as a program that reads its scroll view's geometry does.
private final class HeadingModel {
  var lines = 3
  var heading = "no geometry"
  var offset = TerminalPosition(column: 0, row: 0)
}

private struct HeadingRoot: View {
  let model: HeadingModel

  var body: some View {
    VStack {
      Text(model.heading)
      ScrollView(offset: Binding(get: { model.offset }, set: { model.offset = $0 })) {
        Text((1...model.lines).map { "line \($0)" }.joined(separator: "\n"))
      }
      .onScrollGeometryChange { geometry in
        model.heading =
          geometry.maximumOffset.row > 0
          ? "row \(geometry.offset.row) of \(geometry.maximumOffset.row)" : "all shown"
      }
    }
  }
}

@Test
func `what the program does with the geometry shows in the frame of the same step`() {
  let model = HeadingModel()
  let graph = ViewGraph(
    root: { HeadingRoot(model: model) }, size: TerminalSize(columns: 10, rows: 3))

  let first = withTestFrame(size: TerminalSize(columns: 10, rows: 3)) {
    graph.render(into: $0)
  }
  graph.resize(to: TerminalSize(columns: 10, rows: 5))
  graph.update()
  let resized = withTestFrame(size: TerminalSize(columns: 10, rows: 5)) {
    graph.render(into: $0)
  }

  assertInlineSnapshot(of: first, as: .bufferState) {
    """
    r o w   0   o f   1
    l i n e   1 · · · █{fg=ansi(TesseraTerminalANSI.ANSIColor.brightCyan)}
    l i n e   2 · · · │{dim}
    """
  }
  assertInlineSnapshot(of: resized, as: .bufferState) {
    """
    a l l   s h o w n ·
    l i n e   1 · · · ·
    l i n e   2 · · · ·
    l i n e   3 · · · ·
    · · · · · · · · · ·
    """
  }
  #expect(!graph.needsLayout)
  #expect(!graph.needsRender)
}

@Test
func `a program that answers every change with another is told twice in one frame`() {
  let model = GeometryModel(lines: 5)
  model.answer = { model, _ in model.lines += 1 }
  let size = TerminalSize(columns: 8, rows: 2)
  let graph = ViewGraph(root: { GeometryRoot(model: model) }, size: size)

  let buffer = withTestFrame(size: size) { graph.render(into: $0) }

  #expect(model.toldDescriptions == ["6x5 7x2 0,0 0,3", "6x6 7x2 0,0 0,4"])
  #expect(model.lines == 7)
  #expect(!graph.needsLayout)
  assertInlineSnapshot(of: buffer, as: .bufferState) {
    """
    l i n e   1 · █{fg=ansi(TesseraTerminalANSI.ANSIColor.brightCyan)}
    l i n e   2 · │{dim}
    """
  }
}

@Test
func
  `a geometry the last pass leaves untold is counted until something lays the view out`()
{
  let model = GeometryModel(lines: 5)
  model.answer = { model, _ in model.lines += 1 }
  let size = TerminalSize(columns: 8, rows: 2)
  let graph = ViewGraph(root: { GeometryRoot(model: model) }, size: size)
  _ = withTestFrame(size: size) { graph.render(into: $0) }
  let stopped = graph.statistics.unreportedScrollGeometries

  model.answer = { _, _ in }
  graph.update()
  _ = withTestFrame(size: size) { graph.render(into: $0) }
  let idle = graph.statistics.unreportedScrollGeometries
  let toldWhileIdle = model.toldDescriptions

  let wider = TerminalSize(columns: 9, rows: 2)
  graph.resize(to: wider)
  graph.update()
  _ = withTestFrame(size: wider) { graph.render(into: $0) }

  #expect(stopped == 1)
  #expect(idle == 1)
  #expect(toldWhileIdle == ["6x5 7x2 0,0 0,3", "6x6 7x2 0,0 0,4"])
  #expect(graph.statistics.unreportedScrollGeometries == 0)
  #expect(model.toldDescriptions.last == "6x7 8x2 0,0 0,5")
}

@Test
func `a scroll view that stops reporting forgets the geometry it last reported`() {
  let model = GeometryModel(lines: 5)
  let size = TerminalSize(columns: 8, rows: 2)
  let graph = ViewGraph(root: { GeometryRoot(model: model) }, size: size)
  _ = withTestFrame(size: size) { graph.render(into: $0) }

  model.reportsGeometry = false
  graph.update()
  _ = withTestFrame(size: size) { graph.render(into: $0) }
  model.reportsGeometry = true
  graph.update()
  _ = withTestFrame(size: size) { graph.render(into: $0) }

  #expect(model.toldDescriptions == ["6x5 7x2 0,0 0,3", "6x5 7x2 0,0 0,3"])
}

@Test
func `a graph that routes no input reports no geometry`() {
  let model = GeometryModel(lines: 5)
  let size = TerminalSize(columns: 8, rows: 2)
  let graph = ViewGraph(root: { GeometryRoot(model: model) }, size: size)
  graph.routesInput = false

  _ = withTestFrame(size: size) { graph.render(into: $0) }

  #expect(model.told.isEmpty)
}

/// Five lines in a scroll view two rows tall, which overflows, with its indicators shown
/// or hidden.
private struct MarkRoot: View {
  let model: GeometryModel
  let indicators: ScrollIndicatorVisibility

  var body: some View {
    ScrollView {
      Text((1...model.lines).map { "line \($0)" }.joined(separator: "\n"))
    }
    .onScrollGeometryChange { model.told.append($0) }
    .scrollIndicators(indicators)
  }
}

@Test
func `the viewport a program is told leaves out the column the mark takes`() {
  let size = TerminalSize(columns: 8, rows: 2)
  let marked = GeometryModel(lines: 5)
  let unmarked = GeometryModel(lines: 5)
  let markedGraph = ViewGraph(
    root: { MarkRoot(model: marked, indicators: .automatic) }, size: size)
  let unmarkedGraph = ViewGraph(
    root: { MarkRoot(model: unmarked, indicators: .hidden) }, size: size)

  _ = withTestFrame(size: size) { markedGraph.render(into: $0) }
  _ = withTestFrame(size: size) { unmarkedGraph.render(into: $0) }

  #expect(marked.toldDescriptions == ["6x5 7x2 0,0 0,3"])
  #expect(unmarked.toldDescriptions == ["6x5 8x2 0,0 0,3"])
}
