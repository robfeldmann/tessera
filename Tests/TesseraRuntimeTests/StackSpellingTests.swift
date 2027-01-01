import Tessera
import Testing

// This file imports only `Tessera`: each spelling of a stack must mean one initializer to a
// program that has that one import.

@MainActor
@Suite
struct `Spellings of a stack` {
  @ViewBuilder private var pair: some View {
    Text("a")
    Text("b")
  }

  /// The columns and rows `view` takes when nothing limits it.
  private func size(_ view: some View) -> [Int] {
    let graph = ViewGraph(root: { view }, size: TerminalSize(columns: 20, rows: 20))
    graph.layoutIfNeeded()
    let size = graph.diagnostics.nodes.first { $0.parentIdentity == nil }?.measuredSize
    return [size?.columns ?? -1, size?.rows ?? -1]
  }

  @Test
  func `a row takes its alignment, and its spacing in cells or by name`() {
    let named: VerticalAlignment? = .bottom
    let gap = 3
    #expect(size(HStack { pair }) == [2, 1])
    #expect(size(HStack(alignment: .center) { pair }) == [2, 1])
    #expect(size(HStack(alignment: .top) { pair }) == [2, 1])
    #expect(size(HStack(alignment: named) { pair }) == [2, 1])
    #expect(size(HStack(alignment: nil) { pair }) == [2, 1])
    #expect(size(HStack(spacing: 1) { pair }) == [3, 1])
    #expect(size(HStack(spacing: gap) { pair }) == [5, 1])
    #expect(size(HStack(spacing: .sm) { pair }) == [4, 1])
    #expect(size(HStack(alignment: .center, spacing: 1) { pair }) == [3, 1])
    #expect(size(HStack(alignment: .top, spacing: .sm) { pair }) == [4, 1])
    #expect(size(HStack(alignment: .center, spacing: .sm) { pair }) == [4, 1])
  }

  @Test
  func `a column takes its alignment, and its spacing in cells or by name`() {
    let named: HorizontalAlignment? = .trailing
    let gap = 3
    #expect(size(VStack { pair }) == [1, 2])
    #expect(size(VStack(alignment: .center) { pair }) == [1, 2])
    #expect(size(VStack(alignment: .leading) { pair }) == [1, 2])
    #expect(size(VStack(alignment: named) { pair }) == [1, 2])
    #expect(size(VStack(alignment: nil) { pair }) == [1, 2])
    #expect(size(VStack(spacing: 1) { pair }) == [1, 3])
    #expect(size(VStack(spacing: gap) { pair }) == [1, 5])
    #expect(size(VStack(spacing: .sm) { pair }) == [1, 3])
    #expect(size(VStack(alignment: .center, spacing: 1) { pair }) == [1, 3])
    #expect(size(VStack(alignment: .trailing, spacing: .sm) { pair }) == [1, 3])
    #expect(size(VStack(alignment: .center, spacing: .sm) { pair }) == [1, 3])
  }
}
