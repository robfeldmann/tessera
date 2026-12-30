import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTestSupport
import Testing

@testable import TesseraWidgets

private func renderSplitView(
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

private final class SplitViewModel {
  var axis: Axis = .horizontal
  var panes: [SplitViewPane]

  var axisBinding: Binding<Axis> {
    Binding(get: { self.axis }, set: { self.axis = $0 })
  }

  var panesBinding: Binding<[SplitViewPane]> {
    Binding(get: { self.panes }, set: { self.panes = $0 })
  }

  init(_ panes: [SplitViewPane]) {
    self.panes = panes
  }
}

private func paneFrame(_ graph: ViewGraph, id: String) throws -> Rect {
  try #require(
    graph.diagnostics.nodes.first { $0.identity.description.hasSuffix("/id(\(id))") }
  ).frame
}

/// The frames of a split's panes and dividers, in the order the graph holds them.
private func splitFrames(_ graph: ViewGraph) -> String {
  graph.diagnostics.nodes.compactMap { node in
    let last = node.identity.description.split(separator: "/").last ?? ""
    let name: Substring
    if last.hasPrefix("id(") {
      name = last
    } else if last.hasPrefix("explicit(_SplitViewDividerID(") {
      name = "divider"
    } else {
      return nil
    }
    guard node.proposal != nil else {
      return "\(name) unplaced"
    }
    let frame = node.frame
    return
      "\(name) (\(frame.origin.column),\(frame.origin.row)) \(frame.size.columns)x\(frame.size.rows)"
  }.joined(separator: "\n")
}

@Test
func `split view renders two horizontal panes and divider`() {
  let size = TerminalSize(columns: 10, rows: 4)
  let model = SplitViewModel([
    SplitViewPane(id: "left", sizing: .init(ideal: 3)),
    SplitViewPane(id: "right", sizing: .init(ideal: 4)),
  ])
  let graph = ViewGraph(
    root: {
      SplitView(axis: model.axisBinding, panes: model.panesBinding) {
        TextRows("L")
        TextRows("R")
      }
    },
    size: size
  )

  let buffer = renderSplitView(size: size) { graph.render(into: $0) }
  assertInlineSnapshot(of: buffer, as: .bufferState) {
    """
    ╭{dim} ─{dim} ─{dim} ─{dim} ┳{bold} ─{dim} ─{dim} ─{dim} ─{dim} ╮{dim}
    │{dim} · L · ┃{bold} · R · · │{dim}
    │{dim} · · · ⠿{bold} · · · · │{dim}
    ╰{dim} ─{dim} ─{dim} ─{dim} ┻{bold} ─{dim} ─{dim} ─{dim} ─{dim} ╯{dim}
    """
  }
  assertInlineSnapshot(of: splitFrames(graph), as: .lines) {
    """
    id(left) (1,1) 3x2
    divider (4,1) 1x2
    id(right) (5,1) 4x2
    """
  }
}

@Test
func `split view renders three panes in vertical order`() {
  let size = TerminalSize(columns: 5, rows: 10)
  let model = SplitViewModel([
    SplitViewPane(id: "top", sizing: .init(ideal: 2)),
    SplitViewPane(id: "middle", sizing: .init(ideal: 2)),
    SplitViewPane(id: "bottom", sizing: .init(ideal: 2)),
  ])
  model.axis = .vertical
  let graph = ViewGraph(
    root: {
      SplitView(axis: model.axisBinding, panes: model.panesBinding) {
        TextRows("T")
        TextRows("M")
        TextRows("B")
      }
    },
    size: size
  )

  let buffer = renderSplitView(size: size) { graph.render(into: $0) }
  assertInlineSnapshot(of: buffer, as: .bufferState) {
    """
    ╭{dim} ─{dim} ─{dim} ─{dim} ╮{dim}
    │{dim} · T · │{dim}
    │{dim} · · · │{dim}
    ┣{bold} ━{bold} ⠿{bold} ━{bold} ┫{bold}
    │{dim} · M · │{dim}
    │{dim} · · · │{dim}
    ├{dim} ─{dim} ─{dim} ─{dim} ┤{dim}
    │{dim} · B · │{dim}
    │{dim} · · · │{dim}
    ╰{dim} ─{dim} ─{dim} ─{dim} ╯{dim}
    """
  }
  assertInlineSnapshot(of: splitFrames(graph), as: .lines) {
    """
    id(top) (1,1) 3x2
    divider (1,3) 3x1
    id(middle) (1,4) 3x2
    divider (1,6) 3x1
    id(bottom) (1,7) 3x2
    """
  }
}

@Test
func `split view leaves collapsed panes unplaced and removes their dividers`() {
  let size = TerminalSize(columns: 10, rows: 3)
  let model = SplitViewModel([
    SplitViewPane(id: "left", sizing: .init(ideal: 2)),
    SplitViewPane(id: "middle", sizing: .init(ideal: 2), isCollapsed: true),
    SplitViewPane(id: "right", sizing: .init(ideal: 5)),
  ])
  let graph = ViewGraph(
    root: {
      SplitView(axis: model.axisBinding, panes: model.panesBinding) {
        TextRows("L")
        TextRows("M")
        TextRows("R")
      }
    },
    size: size
  )

  let buffer = renderSplitView(size: size) { graph.render(into: $0) }
  assertInlineSnapshot(of: buffer, as: .bufferState) {
    """
    ╭{dim} ─{dim} ─{dim} ┳{bold} ─{dim} ─{dim} ─{dim} ─{dim} ─{dim} ╮{dim}
    │{dim} · · ⠿{bold} · R · · · │{dim}
    ╰{dim} ─{dim} ─{dim} ┻{bold} ─{dim} ─{dim} ─{dim} ─{dim} ─{dim} ╯{dim}
    """
  }
  assertInlineSnapshot(of: splitFrames(graph), as: .lines) {
    """
    id(left) (1,1) 2x1
    divider (3,1) 1x1
    id(middle) unplaced
    id(right) (4,1) 5x1
    """
  }
}

@Test
func `split view clips over constrained allocations without mutating panes`() {
  let size = TerminalSize(columns: 7, rows: 3)
  let model = SplitViewModel([
    SplitViewPane(id: "leading", sizing: .init(minimum: 3, ideal: 3)),
    SplitViewPane(id: "trailing", sizing: .init(minimum: 3, ideal: 3)),
  ])
  let graph = ViewGraph(
    root: {
      SplitView(axis: model.axisBinding, panes: model.panesBinding) {
        TextRows("A")
        TextRows("B")
      }
    },
    size: size
  )

  let buffer = renderSplitView(size: size) { graph.render(into: $0) }
  assertInlineSnapshot(of: buffer, as: .bufferState) {
    """
    ╭{dim} ─{dim} ─{dim} ─{dim} ┬{dim} ─{dim} ─{dim}
    │{dim} · A · │{dim} · B
    ╰{dim} ─{dim} ─{dim} ─{dim} ┴{dim} ─{dim} ─{dim}
    """
  }
  assertInlineSnapshot(of: splitFrames(graph), as: .lines) {
    """
    id(leading) (1,1) 3x1
    divider (4,1) 1x1
    id(trailing) (5,1) 3x1
    """
  }
  #expect(model.panes.map(\.sizing.ideal) == [3, 3])
}

@Test
func `split view keeps a requested pane smaller than its child ideal`() throws {
  let model = SplitViewModel([
    SplitViewPane(id: "left", sizing: .init(ideal: 0)),
    SplitViewPane(id: "right", sizing: .init(ideal: 2)),
  ])
  let graph = ViewGraph(
    root: {
      SplitView(axis: model.axisBinding, panes: model.panesBinding) {
        TextRows("wider")
        TextRows("B")
      }
    },
    size: TerminalSize(columns: 5, rows: 3)
  )

  graph.layoutIfNeeded()
  let left = try #require(
    graph.diagnostics.nodes.first { $0.identity.description.hasSuffix("/id(left)") }
  )
  #expect(left.frame.size.columns == 0)
  #expect(model.panes[0].sizing.ideal == 0)
}

@Test
func `split view retains controlled pane sizes across resize`() {
  let model = SplitViewModel([
    SplitViewPane(id: "left", sizing: .init(ideal: 2)),
    SplitViewPane(id: "right", sizing: .init(ideal: 4)),
  ])
  let graph = ViewGraph(
    root: {
      SplitView(axis: model.axisBinding, panes: model.panesBinding) {
        TextRows("L")
        TextRows("R")
      }
    },
    size: TerminalSize(columns: 9, rows: 3)
  )

  _ = renderSplitView(size: TerminalSize(columns: 9, rows: 3)) { graph.render(into: $0) }
  graph.resize(to: TerminalSize(columns: 5, rows: 3))
  let buffer = renderSplitView(size: TerminalSize(columns: 5, rows: 3)) {
    graph.render(into: $0)
  }

  assertInlineSnapshot(of: buffer, as: .bufferState) {
    """
    ╭{dim} ┳{bold} ─{dim} ─{dim} ╮{dim}
    │{dim} ⠿{bold} · · │{dim}
    ╰{dim} ┻{bold} ─{dim} ─{dim} ╯{dim}
    """
  }
  #expect(model.panes.map(\.sizing.ideal) == [2, 4])
}

@Test
func `split view omits dividers with fewer than two visible panes`() {
  let size = TerminalSize(columns: 4, rows: 3)
  let model = SplitViewModel([
    SplitViewPane(id: "hidden", sizing: .init(ideal: 2), isCollapsed: true),
    SplitViewPane(id: "visible", sizing: .init(ideal: 2)),
  ])
  let graph = ViewGraph(
    root: {
      SplitView(axis: model.axisBinding, panes: model.panesBinding) {
        TextRows("H")
        TextRows("V")
      }
    },
    size: size
  )

  let buffer = renderSplitView(size: size) { graph.render(into: $0) }
  assertInlineSnapshot(of: buffer, as: .bufferState) {
    """
    ╭{dim} ─{dim} ─{dim} ╮{dim}
    │{dim} · · │{dim}
    ╰{dim} ─{dim} ─{dim} ╯{dim}
    """
  }
  assertInlineSnapshot(of: splitFrames(graph), as: .lines) {
    """
    id(hidden) unplaced
    id(visible) (1,1) 2x1
    """
  }
}

@Test
func `split view rejects duplicate IDs and count mismatches without placing children`() {
  let size = TerminalSize(columns: 4, rows: 1)
  let model = SplitViewModel([
    SplitViewPane(id: "duplicate", sizing: .init(ideal: 2)),
    SplitViewPane(id: "duplicate", sizing: .init(ideal: 2)),
  ])
  let graph = ViewGraph(
    root: {
      SplitView(axis: model.axisBinding, panes: model.panesBinding) {
        TextRows("A")
        TextRows("B")
      }
    },
    size: size
  )

  let buffer = renderSplitView(size: size) { graph.render(into: $0) }
  assertInlineSnapshot(of: buffer, as: .bufferState) {
    """
    · · · ·
    """
  }

  model.panes = [SplitViewPane(id: "only", sizing: .init(ideal: 2))]
  graph.update()
  let countMismatchBuffer = renderSplitView(size: size) { graph.render(into: $0) }
  assertInlineSnapshot(of: countMismatchBuffer, as: .bufferState) {
    """
    · · · ·
    """
  }
}

@Test
func `split view pane sizing clamps to a valid range`() {
  var sizing = SplitViewPaneSizing(minimum: -1, ideal: 8, maximum: 3)
  #expect(sizing.minimum == 0)
  #expect(sizing.maximum == 3)
  #expect(sizing.ideal == 3)

  sizing.ideal = -1
  #expect(sizing.ideal == 0)
}

@Test
func `split view grows capped sides before flexible middle`() throws {
  let model = SplitViewModel([
    SplitViewPane(id: "left", sizing: .init(minimum: 1, ideal: 2, maximum: 3)),
    SplitViewPane(id: "middle", sizing: .init(minimum: 1, ideal: 2)),
    SplitViewPane(id: "right", sizing: .init(minimum: 1, ideal: 2, maximum: 3)),
  ])
  let graph = ViewGraph(
    root: {
      SplitView(panes: model.panesBinding) {
        TextRows("L")
        TextRows("M")
        TextRows("R")
      }
    },
    size: TerminalSize(columns: 16, rows: 3)
  )

  graph.layoutIfNeeded()
  #expect(try paneFrame(graph, id: "left").size.columns == 3)
  #expect(try paneFrame(graph, id: "middle").size.columns == 6)
  #expect(try paneFrame(graph, id: "right").size.columns == 3)
}

@Test
func `split view resolves priorities and deterministic remainder`() throws {
  let prioritized = SplitViewModel([
    SplitViewPane(id: "priority", sizing: .init(ideal: 1)),
    SplitViewPane(id: "ordinary", sizing: .init(ideal: 1)),
  ])
  let prioritizedGraph = ViewGraph(
    root: {
      SplitView(panes: prioritized.panesBinding) {
        TextRows("P").layoutPriority(1)
        TextRows("O")
      }
    },
    size: TerminalSize(columns: 8, rows: 3)
  )
  prioritizedGraph.layoutIfNeeded()
  #expect(try paneFrame(prioritizedGraph, id: "priority").size.columns == 4)
  #expect(try paneFrame(prioritizedGraph, id: "ordinary").size.columns == 1)

  let equal = SplitViewModel([
    SplitViewPane(id: "first", sizing: .init(ideal: 0)),
    SplitViewPane(id: "second", sizing: .init(ideal: 0)),
    SplitViewPane(id: "third", sizing: .init(ideal: 0)),
  ])
  let equalGraph = ViewGraph(
    root: {
      SplitView(panes: equal.panesBinding) {
        TextRows("1")
        TextRows("2")
        TextRows("3")
      }
    },
    size: TerminalSize(columns: 8, rows: 3)
  )
  equalGraph.layoutIfNeeded()
  #expect(try paneFrame(equalGraph, id: "first").size.columns == 2)
  #expect(try paneFrame(equalGraph, id: "second").size.columns == 1)
  #expect(try paneFrame(equalGraph, id: "third").size.columns == 1)
}

@Test
func `split view uses one cell dividers symmetrically on both axes`() throws {
  let horizontal = SplitViewModel([
    SplitViewPane(id: "leading", sizing: .init(ideal: 2)),
    SplitViewPane(id: "trailing", sizing: .init(ideal: 2)),
  ])
  let horizontalGraph = ViewGraph(
    root: {
      SplitView(panes: horizontal.panesBinding) {
        TextRows("L")
        TextRows("R")
      }
    },
    size: TerminalSize(columns: 7, rows: 4)
  )
  horizontalGraph.layoutIfNeeded()
  #expect(try paneFrame(horizontalGraph, id: "leading").origin.column == 1)
  #expect(try paneFrame(horizontalGraph, id: "trailing").origin.column == 4)

  let vertical = SplitViewModel([
    SplitViewPane(id: "leading", sizing: .init(ideal: 2)),
    SplitViewPane(id: "trailing", sizing: .init(ideal: 2)),
  ])
  vertical.axis = .vertical
  let verticalGraph = ViewGraph(
    root: {
      SplitView(axis: vertical.axisBinding, panes: vertical.panesBinding) {
        TextRows("T")
        TextRows("B")
      }
    },
    size: TerminalSize(columns: 4, rows: 7)
  )
  verticalGraph.layoutIfNeeded()
  #expect(try paneFrame(verticalGraph, id: "leading").origin.row == 1)
  #expect(try paneFrame(verticalGraph, id: "trailing").origin.row == 4)
}

@Test
func `split view restores a collapsed pane without mutating its sizing`() throws {
  let model = SplitViewModel([
    SplitViewPane(id: "left", sizing: .init(ideal: 2)),
    SplitViewPane(id: "middle", sizing: .init(ideal: 3), isCollapsed: true),
    SplitViewPane(id: "right", sizing: .init(ideal: 2)),
  ])
  let graph = ViewGraph(
    root: {
      SplitView(panes: model.panesBinding) {
        TextRows("L")
        TextRows("M")
        TextRows("R")
      }
    },
    size: TerminalSize(columns: 11, rows: 3)
  )

  graph.layoutIfNeeded()
  #expect(
    graph.diagnostics.nodes.contains { $0.identity.description.hasSuffix("/id(middle)") })
  model.panes[1].isCollapsed = false
  graph.update()
  graph.layoutIfNeeded()
  #expect(try paneFrame(graph, id: "middle").size.columns == 3)
  #expect(model.panes[1].sizing.ideal == 3)
}

@Test(arguments: [Axis.horizontal, .vertical])
func `a split scrolls past its first divider`(axis: Axis) throws {
  let panes = ["a", "b", "c"].map { SplitViewPane(id: $0, sizing: .init(ideal: 3)) }
  func frames(scrolledBy cells: Int) throws -> [Rect] {
    let graph = ViewGraph(
      root: {
        ScrollView(
          axis == .horizontal ? .horizontal : .vertical,
          offset: .constant(
            axis == .horizontal
              ? TerminalPosition(column: cells, row: 0)
              : TerminalPosition(column: 0, row: cells))
        ) {
          SplitView(axis: .constant(axis), panes: .constant(panes)) {
            TextRows("a")
            TextRows("b")
            TextRows("c")
          }
        }
      },
      size: TerminalSize(columns: 4, rows: 4))
    _ = renderSplitView(size: TerminalSize(columns: 4, rows: 4)) { frame in
      graph.render(into: frame)
    }
    return graph.diagnostics.nodes
      .filter { node in
        ["id(a)", "id(b)", "id(c)"].contains {
          node.identity.description.hasSuffix("/" + $0)
        }
      }
      .map(\.frame)
  }

  // Scrolled by six cells, the split has its first divider, on cell 3, out of sight.
  let shift = axis == .horizontal ? (columns: 6, rows: 0) : (columns: 0, rows: 6)
  let atRest = try frames(scrolledBy: 0)
  let starts = atRest.map { axis == .horizontal ? $0.origin.column : $0.origin.row }
  #expect(starts == [1, 5, 9])
  #expect(
    try frames(scrolledBy: 6)
      == atRest.map { frame in
        Rect(
          column: frame.origin.column - shift.columns, row: frame.origin.row - shift.rows,
          columns: frame.size.columns, rows: frame.size.rows)
      })
}

private struct WrappedSplitView: View {
  let panes: Binding<[SplitViewPane]>

  var body: some View {
    VStack {
      TextRows("Header")
      SplitView(panes: panes) {
        TextRows("L")
        TextRows("R")
      }
    }
  }
}

@Test
func `split view divider fills the area proposed through a wrapper view`() {
  let size = TerminalSize(columns: 10, rows: 7)
  let model = SplitViewModel([
    SplitViewPane(id: "left", sizing: .init(ideal: 3)),
    SplitViewPane(id: "right", sizing: .init(ideal: 4)),
  ])
  let graph = ViewGraph(
    root: { WrappedSplitView(panes: model.panesBinding) },
    size: size
  )

  let buffer = renderSplitView(size: size) { graph.render(into: $0) }
  assertInlineSnapshot(of: buffer, as: .bufferState) {
    """
    H e a d e r · · · ·
    ╭{dim} ─{dim} ─{dim} ─{dim} ┳{bold} ─{dim} ─{dim} ─{dim} ─{dim} ╮{dim}
    │{dim} · L · ┃{bold} · R · · │{dim}
    │{dim} · · · ┃{bold} · · · · │{dim}
    │{dim} · · · ⠿{bold} · · · · │{dim}
    │{dim} · · · ┃{bold} · · · · │{dim}
    ╰{dim} ─{dim} ─{dim} ─{dim} ┻{bold} ─{dim} ─{dim} ─{dim} ─{dim} ╯{dim}
    """
  }
}

private struct PrioritizedSplit: View {
  let priority: Int
  let panes: Binding<[SplitViewPane]>

  var body: some View {
    SplitView(panes: panes) {
      Text("P").layoutPriority(priority)
      Text("O").layoutPriority(1)
    }
  }
}

private final class PriorityModel {
  var priority = 2
}

@Test
func `a changed priority of a pane's content shares the cells again`() throws {
  let panes = SplitViewModel([
    SplitViewPane(id: "first", sizing: .init(ideal: 3)),
    SplitViewPane(id: "second", sizing: .init(ideal: 3)),
  ])
  let model = PriorityModel()
  let graph = ViewGraph(
    root: { PrioritizedSplit(priority: model.priority, panes: panes.panesBinding) },
    size: TerminalSize(columns: 12, rows: 3))
  graph.layoutIfNeeded()
  #expect(try paneFrame(graph, id: "first").size.columns == 6)
  model.priority = 0
  graph.update()
  graph.layoutIfNeeded()
  #expect(try paneFrame(graph, id: "first").size.columns == 3)
}
