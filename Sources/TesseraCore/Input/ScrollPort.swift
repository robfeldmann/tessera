import TesseraTerminalCore
import TesseraTerminalInput

/// What a scrolling view drew at its last layout: the offset it drew its content at, the
/// size of that content, and the size of the viewport that shows it.
///
/// An axis the view does not scroll has a maximum offset of zero, so the view draws it at
/// zero whatever its content measures.
package struct ScrollPort: Equatable, Sendable {
  /// The offset the content was drawn at, held to `0...maximumOffset` on each axis.
  package var offset: TerminalPosition
  /// The size the content measured at.
  package var contentSize: TerminalSize
  /// The size of the part of the view that shows the content.
  package var viewportSize: TerminalSize
  /// Whether the view moves its content up and down.
  package var scrollsRows: Bool
  /// Whether the view moves its content left and right.
  package var scrollsColumns: Bool

  /// The largest offset that still fills the viewport, `max(content - viewport, 0)` on
  /// each axis the view scrolls and zero on the other.
  package var maximumOffset: TerminalPosition {
    TerminalPosition(
      column: scrollsColumns ? max(contentSize.columns - viewportSize.columns, 0) : 0,
      row: scrollsRows ? max(contentSize.rows - viewportSize.rows, 0) : 0
    )
  }

  /// Whether the content is larger than the viewport on an axis the view scrolls, so a
  /// move can show another part of it.
  package var overflows: Bool {
    maximumOffset != TerminalPosition(column: 0, row: 0)
  }

  package init(
    offset: TerminalPosition,
    contentSize: TerminalSize,
    viewportSize: TerminalSize,
    scrollsRows: Bool,
    scrollsColumns: Bool
  ) {
    self.offset = offset
    self.contentSize = contentSize
    self.viewportSize = viewportSize
    self.scrollsRows = scrollsRows
    self.scrollsColumns = scrollsColumns
  }

  /// `offset` held to `0...maximumOffset` on each axis.
  package func held(_ offset: TerminalPosition) -> TerminalPosition {
    let maximum = maximumOffset
    return TerminalPosition(
      column: min(max(offset.column, 0), maximum.column),
      row: min(max(offset.row, 0), maximum.row)
    )
  }
}

/// A layout that shows a moving part of its content through a viewport, and keeps the
/// offset it is moved to either in a binding the program gives it or in its node.
///
/// The graph lends each such view a binding onto its node's offset before it reads the
/// view, and writes the view's port after each layout. Whatever moves the content, the
/// wheel, a key, or bringing a view into sight, moves it through ``scroll(to:)``.
package protocol _ScrollPortView: _LayoutView {
  /// A binding onto the offset the view's node keeps, which the graph lends the view
  /// before it reads it; `nil` while no graph holds the view.
  var nodeOffset: Binding<TerminalPosition>? { get set }

  /// What the view drew at its last layout; `nil` before its first.
  var port: ScrollPort? { get set }

  /// Reads the port of the view's node as it is now, which the graph lends the view before
  /// it reads it; `nil` while no graph holds the view. A view's child that draws after
  /// layout reads the port through it, where the view's own copy is as old as the last
  /// time the graph brought the view up to date.
  var nodePort: (() -> ScrollPort?)? { get set }

  /// The port of the view as it lays out at `bounds`, measuring its content through
  /// `subviews` as ``_LayoutView/_placeSubviews(in:proposal:subviews:)`` does.
  func _port(
    in bounds: Rect, proposal: ProposedSize, subviews: _LayoutSubviewsProxy
  ) -> ScrollPort

  /// Moves the content to `offset` held to the content, writing the held offset through
  /// the view's binding, or its node's when the program gave none. Answers `.ignored`,
  /// writing nothing, when that is the offset already drawn or the view has not been laid
  /// out, and answers `.ignored` too when the binding refuses the write, so the move can
  /// pass to the next scrolling view out.
  func scroll(to offset: TerminalPosition) -> EventDisposition

  /// Moves the content for a turn of the wheel the graph offers the view, which no view
  /// under the pointer inside it took, and answers `.ignored` when the turn moved nothing,
  /// so the graph offers it to the next scrolling view out.
  func wheel(_ direction: MouseScrollDirection) -> EventDisposition
}

/// A view that tells the program the port of the nearest scrolling view it holds.
///
/// After a layout that leaves that view's port different from the last port the graph
/// gave the observer, the graph calls ``observe(from:to:)``; never while a view is measured
/// or drawn. The nearest scrolling view is the first in document order whose path up to
/// the observer crosses no other scrolling view.
package protocol _ScrollPortObserver: _StructuralView {
  /// Tells the program `new`, the port laid out after `old`, which is `nil` before the
  /// graph gives the observer its first port, and answers whether the program ran
  /// anything, so the graph evaluates the root again only when it did.
  func observe(from old: ScrollPort?, to new: ScrollPort) -> Bool
}
