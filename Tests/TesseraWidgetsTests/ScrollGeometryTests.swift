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
        + "\(geometry.containerSize.columns)x\(geometry.containerSize.rows) "
        + "\(geometry.contentOffset.column),\(geometry.contentOffset.row) "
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
      TextRows((1...model.lines).map { "line \($0)" }.joined(separator: "\n"))
    }
    if model.reportsGeometry {
      scroll.onScrollGeometryChange(for: ScrollGeometry.self) {
        $0
      } action: { _, geometry in
        model.told.append(geometry)
        model.answer(model, geometry)
      }
    } else {
      scroll
    }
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
  `an action given after the first layout is told the geometry at the next frame`()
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
      TextRows(model.heading)
      ScrollView(offset: Binding(get: { model.offset }, set: { model.offset = $0 })) {
        TextRows((1...model.lines).map { "line \($0)" }.joined(separator: "\n"))
      }
      .onScrollGeometryChange(for: String.self) { geometry in
        geometry.maximumOffset.row > 0
          ? "row \(geometry.contentOffset.row) of \(geometry.maximumOffset.row)"
          : "all shown"
      } action: { _, heading in
        model.heading = heading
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
func `an action taken away and given again is told the geometry again`() {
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
      TextRows((1...model.lines).map { "line \($0)" }.joined(separator: "\n"))
    }
    .onScrollGeometryChange(for: ScrollGeometry.self) {
      $0
    } action: {
      model.told.append($1)
    }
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

/// What a program was told of whether there is anything to scroll, each change as
/// `old>new`.
private final class CanScrollModel {
  var lines: Int
  var changes: [String] = []

  init(lines: Int) {
    self.lines = lines
  }

  func record(_ old: Bool, _ new: Bool) {
    changes.append("\(old)>\(new)")
  }
}

/// The lines of `count`, one per row.
private func numberedLines(_ count: Int) -> TextRows {
  TextRows((1...count).map { "line \($0)" }.joined(separator: "\n"))
}

/// A scroll view of `model`'s lines whose program asks only whether there is anything to
/// scroll, or the same scroll view with nothing asked.
private struct CanScrollRoot: View {
  let model: CanScrollModel
  let asks: Bool

  var body: some View {
    let scroll = ScrollView { numberedLines(model.lines) }
    if asks {
      scroll.onScrollGeometryChange(for: Bool.self) { geometry in
        geometry.maximumOffset.row > 0
      } action: { old, new in
        model.record(old, new)
      }
    } else {
      scroll.scrollIndicators(.automatic)
    }
  }
}

@Test
func `the first layout runs the action only when the value differs from that of zero`() {
  let fits = CanScrollModel(lines: 2)
  let overflows = CanScrollModel(lines: 5)
  let size = TerminalSize(columns: 8, rows: 2)
  let fitting = ViewGraph(root: { CanScrollRoot(model: fits, asks: true) }, size: size)
  let overflowing = ViewGraph(
    root: { CanScrollRoot(model: overflows, asks: true) }, size: size)

  _ = withTestFrame(size: size) { fitting.render(into: $0) }
  _ = withTestFrame(size: size) { overflowing.render(into: $0) }

  #expect(fits.changes.isEmpty)
  #expect(overflows.changes == ["false>true"])
}

@Test
func `a move that leaves the value as it was runs no action`() throws {
  let model = CanScrollModel(lines: 5)
  let size = TerminalSize(columns: 8, rows: 2)
  let graph = ViewGraph(root: { CanScrollRoot(model: model, asks: true) }, size: size)
  _ = withTestFrame(size: size) { graph.render(into: $0) }

  _ = try scrollPortView(in: graph).scroll(to: TerminalPosition(column: 0, row: 1))
  _ = withTestFrame(size: size) { graph.render(into: $0) }
  model.lines = 2
  graph.update()
  _ = withTestFrame(size: size) { graph.render(into: $0) }

  #expect(model.changes == ["false>true", "true>false"])
}

@Test
func `a move that leaves the value as it was costs what a move with nothing asked does`()
  throws
{
  let size = TerminalSize(columns: 8, rows: 2)
  let askedModel = CanScrollModel(lines: 5)
  let plainModel = CanScrollModel(lines: 5)
  let asked = ViewGraph(
    root: { CanScrollRoot(model: askedModel, asks: true) }, size: size)
  let plain = ViewGraph(
    root: { CanScrollRoot(model: plainModel, asks: false) }, size: size)
  _ = withTestFrame(size: size) { asked.render(into: $0) }
  _ = withTestFrame(size: size) { plain.render(into: $0) }

  for graph in [asked, plain] {
    _ = try scrollPortView(in: graph).scroll(to: TerminalPosition(column: 0, row: 2))
    graph.update()
    _ = withTestFrame(size: size) { graph.render(into: $0) }
  }

  #expect(askedModel.changes == ["false>true"])
  #expect(asked.statistics.bodyEvaluations == plain.statistics.bodyEvaluations)
  #expect(asked.statistics.measurements == plain.statistics.measurements)
  #expect(asked.statistics.placements == plain.statistics.placements)
}

/// What a program was told of each scroll view it reads, as `content container offset`.
private final class ToldModel {
  var told: [String] = []

  func record(_ geometry: ScrollGeometry) {
    told.append(
      "\(geometry.contentSize.columns)x\(geometry.contentSize.rows) "
        + "\(geometry.containerSize.columns)x\(geometry.containerSize.rows) "
        + "\(geometry.contentOffset.column),\(geometry.contentOffset.row)")
  }
}

extension View {
  /// This view telling `model` each geometry of the nearest scroll view it holds.
  fileprivate func telling(_ model: ToldModel) -> some View {
    onScrollGeometryChange(for: ScrollGeometry.self) {
      $0
    } action: { _, geometry in
      model.record(geometry)
    }
  }
}

@Test
func `a view that holds no scroll view never runs its action`() {
  let model = ToldModel()
  let size = TerminalSize(columns: 8, rows: 2)
  let graph = ViewGraph(
    root: { ScrollView { numberedLines(5).telling(model) } }, size: size)

  _ = withTestFrame(size: size) { graph.render(into: $0) }

  #expect(model.told.isEmpty)
}

@Test
func `a view that holds two scroll views side by side reads the first`() {
  let model = ToldModel()
  let size = TerminalSize(columns: 8, rows: 4)
  let graph = ViewGraph(
    root: {
      VStack {
        ScrollView { numberedLines(3) }.frame(height: 2)
        ScrollView { numberedLines(9) }.frame(height: 2)
      }
      .scrollIndicators(.hidden)
      .telling(model)
    }, size: size)

  _ = withTestFrame(size: size) { graph.render(into: $0) }

  #expect(model.told == ["6x3 8x2 0,0"])
}

@Test
func `a view that holds nested scroll views reads the outer one`() throws {
  let model = ToldModel()
  let size = TerminalSize(columns: 8, rows: 2)
  let graph = ViewGraph(
    root: {
      ScrollView {
        ScrollView(.horizontal) { TextRows("a long line of text") }
      }
      .scrollIndicators(.hidden)
      .telling(model)
    }, size: size)
  _ = withTestFrame(size: size) { graph.render(into: $0) }

  let inner = try #require(
    graph.diagnostics.nodes.last {
      $0.viewType.hasPrefix("TesseraWidgets.ScrollViewport<")
    })
  let innerView = try #require(graph.view(at: inner.identity) as? any _ScrollPortView)
  _ = innerView.scroll(to: TerminalPosition(column: 3, row: 0))
  _ = withTestFrame(size: size) { graph.render(into: $0) }

  #expect(model.told == ["8x1 8x2 0,0"])
}

@Test
func `the action reads the same geometry before and after another modifier`() {
  let before = ToldModel()
  let after = ToldModel()
  let size = TerminalSize(columns: 8, rows: 2)
  let first = ViewGraph(
    root: { ScrollView { numberedLines(5) }.scrollIndicators(.hidden).telling(before) },
    size: size)
  let second = ViewGraph(
    root: { ScrollView { numberedLines(5) }.telling(after).scrollIndicators(.hidden) },
    size: size)

  _ = withTestFrame(size: size) { first.render(into: $0) }
  _ = withTestFrame(size: size) { second.render(into: $0) }

  #expect(before.told == ["6x5 8x2 0,0"])
  #expect(after.told == ["6x5 8x2 0,0"])
}

/// The example of `onScrollGeometryChange(for:of:action:)`, as its documentation writes it.
private struct DocumentedExample: View {
  @Binding var offset: TerminalPosition
  @Binding var canScroll: Bool
  let rows: TextRows

  var body: some View {
    ScrollView(.vertical, offset: $offset) { rows }
      .scrollIndicators(.hidden)
      .onScrollGeometryChange(for: Bool.self) { geometry in
        geometry.maximumOffset.row > 0
      } action: { _, canScroll in
        self.canScroll = canScroll
      }
  }
}

@Test
func `the documented example tells the program whether there is anything to scroll`() {
  final class Program {
    var offset = TerminalPosition(column: 0, row: 0)
    var canScroll = false
  }
  let program = Program()
  let size = TerminalSize(columns: 8, rows: 2)
  let graph = ViewGraph(
    root: {
      DocumentedExample(
        offset: Binding(get: { program.offset }, set: { program.offset = $0 }),
        canScroll: Binding(get: { program.canScroll }, set: { program.canScroll = $0 }),
        rows: numberedLines(5))
    }, size: size)

  _ = withTestFrame(size: size) { graph.render(into: $0) }

  #expect(program.canScroll)
}

@Test
func `two readers of one scroll view are both told, the inner first`() {
  final class Log {
    var told: [String] = []
  }
  let log = Log()
  let size = TerminalSize(columns: 8, rows: 2)
  let graph = ViewGraph(
    root: {
      ScrollView { numberedLines(5) }
        .scrollIndicators(.hidden)
        .onScrollGeometryChange(for: Int.self) {
          $0.maximumOffset.row
        } action: {
          log.told.append("inner \($1)")
        }
        .onScrollGeometryChange(for: Int.self) {
          $0.contentSize.rows
        } action: {
          log.told.append("outer \($1)")
        }
    }, size: size)

  _ = withTestFrame(size: size) { graph.render(into: $0) }

  #expect(log.told == ["inner 3", "outer 5"])
}

@Test
func `a geometry made by a program has the maximum a scroll view reports`() throws {
  for (lines, size) in [
    (20, TerminalSize(columns: 5, rows: 3)), (2, TerminalSize(columns: 12, rows: 6)),
  ] {
    let model = GeometryModel(lines: lines)
    model.axes = [.horizontal, .vertical]
    let graph = ViewGraph(
      root: { GeometryRoot(model: model).scrollIndicators(.hidden) }, size: size)
    _ = withTestFrame(size: size) { graph.render(into: $0) }
    let reported = try #require(model.told.last)

    let made = ScrollGeometry(
      contentOffset: reported.contentOffset, contentSize: reported.contentSize,
      containerSize: reported.containerSize)

    #expect(made.maximumOffset == reported.maximumOffset)
  }
}
