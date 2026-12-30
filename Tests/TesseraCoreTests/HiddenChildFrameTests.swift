import InlineSnapshotTesting
import TesseraTerminalCore
import Testing

@testable import TesseraCore

/// A layout that measures every subview, places the first `count` at the origin, and leaves
/// every other one unplaced, so this target can hide children without TesseraLayout.
private struct FirstOnlyStack<Content: View>: View, _LayoutView {
  typealias Body = Never

  let count: Int
  let content: Content

  init(placing count: Int = 1, @ViewBuilder content: () -> Content) {
    self.count = count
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
    let sizes = subviews.map { $0.measure(proposal) }.prefix(count)
    return TerminalSize(
      columns: sizes.map(\.columns).max() ?? 0,
      rows: sizes.map(\.rows).max() ?? 0
    )
  }

  func _placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) {
    for subview in subviews.prefix(count) {
      subview.place(bounds.origin, proposal)
    }
  }
}

/// A top-to-bottom layout that places every subview.
private struct Column<Content: View>: View, _LayoutView {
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
    let childProposal = ProposedSize(width: proposal.width, height: nil)
    return subviews.reduce(into: TerminalSize(columns: 0, rows: 0)) { size, subview in
      let child = subview.measure(childProposal)
      size = TerminalSize(
        columns: max(size.columns, child.columns),
        rows: size.rows + child.rows
      )
    }
  }

  func _placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) {
    let childProposal = ProposedSize(width: bounds.size.columns, height: nil)
    var row = bounds.origin.row
    for subview in subviews {
      subview.place(
        TerminalPosition(column: bounds.origin.column, row: row),
        childProposal
      )
      row += subview.measure(childProposal).rows
    }
  }
}

private struct Wrapper: View {
  var body: some View {
    TextRows("wrapped")
  }
}

private final class HidingModel {
  var placed = 2
}

/// A layout that measures its subviews with no height, then with none to give, then with
/// no height again, and places them with no height.
private struct ProbingStack<Content: View>: View, _LayoutView {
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
    let natural = ProposedSize(width: proposal.width, height: nil)
    let sizes = subviews.map { subview in
      _ = subview.measure(natural)
      _ = subview.measure(ProposedSize(width: proposal.width, height: 0))
      return subview.measure(natural)
    }
    return sizes.first ?? TerminalSize(columns: 0, rows: 0)
  }

  func _placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) {
    for subview in subviews {
      subview.place(bounds.origin, ProposedSize(width: proposal.width, height: nil))
    }
  }
}

/// A leaf three rows tall that shrinks to the height it is offered.
private struct ShrinkingLeaf: LeafView {
  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: 4, rows: min(proposal.height ?? 3, 3))
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {}
}

/// A view whose body is a layout, so the height its parent offers reaches the leaf.
private struct ShrinkingWrapper: View {
  var body: some View {
    FirstOnlyStack {
      ShrinkingLeaf()
    }
  }
}

/// Each node's identity with its frame and clip, in tree order.
private func placements(of graph: ViewGraph) -> String {
  graph.diagnostics.nodes.map { node in
    let frame = node.frame
    let clip = node.clip
    return "\(node.identity) "
      + "frame=(\(frame.origin.column),\(frame.origin.row),"
      + "\(frame.size.columns)x\(frame.size.rows)) "
      + "clip=(\(clip.origin.column),\(clip.origin.row),"
      + "\(clip.size.columns)x\(clip.size.rows))"
  }
  .joined(separator: "\n")
}

@Test(.timeLimit(.minutes(1)))
func `every descendant of a layout child the layout did not place has a zero frame`() {
  let size = TerminalSize(columns: 10, rows: 4)
  let graph = ViewGraph(
    root: {
      FirstOnlyStack {
        TextRows("kept")
        Column {
          TextRows("one")
          TextRows("two")
        }
      }
    },
    size: size
  )
  graph.layoutIfNeeded()

  assertInlineSnapshot(of: placements(of: graph), as: .lines) {
    """
    root frame=(0,0,10x4) clip=(0,0,10x4)
    root/index(0) frame=(0,0,4x1) clip=(0,0,4x1)
    root/index(1) frame=(0,0,0x0) clip=(0,0,0x0)
    root/index(1)/index(0) frame=(0,0,0x0) clip=(0,0,0x0)
    root/index(1)/index(1) frame=(0,0,0x0) clip=(0,0,0x0)
    """
  }
}

@Test(.timeLimit(.minutes(1)))
func `a leaf the layout did not place and its parent have zero frames`() {
  let size = TerminalSize(columns: 10, rows: 4)
  let graph = ViewGraph(
    root: {
      FirstOnlyStack {
        TextRows("kept")
        Wrapper()
      }
    },
    size: size
  )
  graph.layoutIfNeeded()

  assertInlineSnapshot(of: placements(of: graph), as: .lines) {
    """
    root frame=(0,0,10x4) clip=(0,0,10x4)
    root/index(0) frame=(0,0,4x1) clip=(0,0,4x1)
    root/index(1) frame=(0,0,0x0) clip=(0,0,0x0)
    root/index(1)/body frame=(0,0,0x0) clip=(0,0,0x0)
    root/index(1)/body/index(0) frame=(0,0,0x0) clip=(0,0,0x0)
    """
  }
}

@Test(.timeLimit(.minutes(1)))
func `a hidden subtree sits at the layout's origin and returns to its measured frames`() {
  let model = HidingModel()
  let size = TerminalSize(columns: 10, rows: 6)
  let graph = ViewGraph(
    root: {
      Column {
        TextRows("top")
        FirstOnlyStack(placing: model.placed) {
          TextRows("kept")
          Column {
            TextRows("one")
            Wrapper()
          }
        }
      }
    },
    size: size
  )
  graph.layoutIfNeeded()

  assertInlineSnapshot(of: placements(of: graph), as: .lines) {
    """
    root frame=(0,0,10x6) clip=(0,0,10x6)
    root/index(0) frame=(0,0,3x1) clip=(0,0,3x1)
    root/index(1) frame=(0,1,7x2) clip=(0,1,7x2)
    root/index(1)/index(0) frame=(0,1,4x1) clip=(0,1,4x1)
    root/index(1)/index(1) frame=(0,1,7x2) clip=(0,1,7x2)
    root/index(1)/index(1)/index(0) frame=(0,1,3x1) clip=(0,1,3x1)
    root/index(1)/index(1)/index(1) frame=(0,2,7x1) clip=(0,2,7x1)
    root/index(1)/index(1)/index(1)/body frame=(0,2,7x1) clip=(0,2,7x1)
    root/index(1)/index(1)/index(1)/body/index(0) frame=(0,2,7x1) clip=(0,2,7x1)
    """
  }

  model.placed = 1
  graph.update()
  graph.layoutIfNeeded()

  assertInlineSnapshot(of: placements(of: graph), as: .lines) {
    """
    root frame=(0,0,10x6) clip=(0,0,10x6)
    root/index(0) frame=(0,0,3x1) clip=(0,0,3x1)
    root/index(1) frame=(0,1,4x1) clip=(0,1,4x1)
    root/index(1)/index(0) frame=(0,1,4x1) clip=(0,1,4x1)
    root/index(1)/index(1) frame=(0,1,0x0) clip=(0,1,0x0)
    root/index(1)/index(1)/index(0) frame=(0,1,0x0) clip=(0,1,0x0)
    root/index(1)/index(1)/index(1) frame=(0,1,0x0) clip=(0,1,0x0)
    root/index(1)/index(1)/index(1)/body frame=(0,1,0x0) clip=(0,1,0x0)
    root/index(1)/index(1)/index(1)/body/index(0) frame=(0,1,0x0) clip=(0,1,0x0)
    """
  }

  model.placed = 2
  graph.update()
  graph.layoutIfNeeded()

  assertInlineSnapshot(of: placements(of: graph), as: .lines) {
    """
    root frame=(0,0,10x6) clip=(0,0,10x6)
    root/index(0) frame=(0,0,3x1) clip=(0,0,3x1)
    root/index(1) frame=(0,1,7x2) clip=(0,1,7x2)
    root/index(1)/index(0) frame=(0,1,4x1) clip=(0,1,4x1)
    root/index(1)/index(1) frame=(0,1,7x2) clip=(0,1,7x2)
    root/index(1)/index(1)/index(0) frame=(0,1,3x1) clip=(0,1,3x1)
    root/index(1)/index(1)/index(1) frame=(0,2,7x1) clip=(0,2,7x1)
    root/index(1)/index(1)/index(1)/body frame=(0,2,7x1) clip=(0,2,7x1)
    root/index(1)/index(1)/index(1)/body/index(0) frame=(0,2,7x1) clip=(0,2,7x1)
    """
  }
}

@Test(.timeLimit(.minutes(1)))
func `a subview measured under A, then B, then A places its subtree as it is under A`() {
  let size = TerminalSize(columns: 10, rows: 4)
  let graph = ViewGraph(
    root: {
      ProbingStack {
        ShrinkingWrapper()
      }
    },
    size: size
  )
  graph.layoutIfNeeded()

  // The root once, and each of its four descendants under the two proposals: placing
  // measures nothing again, every placement is answered from the pass's cache.
  #expect(graph.statistics.measurements == 9)
  #expect(graph.needsLayout == false)

  assertInlineSnapshot(of: placements(of: graph), as: .lines) {
    """
    root frame=(0,0,10x4) clip=(0,0,10x4)
    root/index(0) frame=(0,0,4x3) clip=(0,0,4x3)
    root/index(0)/body frame=(0,0,4x3) clip=(0,0,4x3)
    root/index(0)/body/index(0) frame=(0,0,4x3) clip=(0,0,4x3)
    root/index(0)/body/index(0)/index(0) frame=(0,0,4x3) clip=(0,0,4x3)
    """
  }
}
