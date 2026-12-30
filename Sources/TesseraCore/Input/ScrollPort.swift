import TesseraTerminalCore
import TesseraTerminalInput

/// What a scrolling view drew at its last layout: the offset it drew its content at, the
/// size of that content, and the size of the viewport that shows it.
///
/// An axis the view does not scroll has a maximum offset of zero, so the view draws it at
/// zero whatever its content measures.
package struct ScrollPort: Equatable {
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
  /// How the view held its place in its content; `nil` when the view keeps none, or its
  /// content has never had a ``_ScrollAnchoring/scrollPin``.
  package internal(set) var anchor: ScrollAnchor?
  /// How many children of the content start below the viewport, in a view that tells its
  /// user so; 0 in any other.
  package var childrenBelow = 0
  /// Whether the ring the view's thumb stands on is right beside the viewport, in a view
  /// that draws a pill over its rows.
  package var isBesideRing = false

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
  var nodeOffset: Binding<KeptScrollOffset>? { get set }

  /// The words of the environment of the view's node, which name its keys in a legend. The
  /// graph lends them with ``nodeOffset``.
  var wording: Wording { get set }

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
  /// pass to the next scrolling view out. A view that let go of the end of its content, a
  /// ``_ScrollAnchoring``, takes a move to the last row even where it is drawn there, and
  /// follows the end.
  func scroll(to offset: TerminalPosition) -> EventDisposition

  /// Moves the content for a turn of the wheel the graph offers the view, which no view
  /// under the pointer inside it took, and answers `.ignored` when the turn moved nothing,
  /// so the graph offers it to the next scrolling view out.
  func wheel(_ direction: MouseScrollDirection) -> EventDisposition
}

/// A view that draws a scroll view's indicator on the edge of the nearest
/// ``_ScrollEdgeHost`` above it, rather than in cells of its own.
///
/// The view is a child of the scroll view it draws for, which places it with no columns
/// over the rows of its viewport while those rows overflow. Each layout gives a host the
/// first rider so placed in document order below it, with no other host between. A rider
/// placed while the host has another, or whose scroll view's right side is not the right
/// side of the host's content, reads ``_ScrollEdgeTakenKey`` as `true`, and its scroll
/// view keeps a column of its own.
package protocol _ScrollEdgeRider: View {
  /// What the scroll view drew at its last layout, for a host that draws the thumb itself.
  var scrollPort: ScrollPort? { get }

  /// Draws the scroll view's indicator in `column` of `region`, the host's cells, on
  /// `track`, the rows of the host's edge beside the viewport, as the scroll view is at
  /// its last layout. The edge is the host's, so `environment` is the host's, and
  /// `riderEnvironment` holds what was set for the scroll view below it.
  func drawEdge(
    in region: inout RenderRegion, column: Int, track: Range<Int>,
    environment: EnvironmentValues, riderEnvironment: EnvironmentValues)
}

/// A rider of a ``_ScrollEdgeHost`` as the last layout placed it.
package struct _ScrollEdgeRide {
  /// The rider, as it is now.
  package let rider: any _ScrollEdgeRider
  /// The rows of the rider's viewport, counted from the host's top row.
  package let rows: Range<Int>
  /// The environment the rider is drawn in.
  package let environment: EnvironmentValues
}

/// A view with an edge that a ``_ScrollEdgeRider`` below it draws a scroll view's
/// indicator on.
///
/// The graph tells the view's children that they have a host, through
/// ``EnvironmentValues/hasScrollEdgeHost``, and lends the view ``edgeRide`` before it
/// reads it.
package protocol _ScrollEdgeHost: _EdgeHost {
  /// Reads the rider the last layout gave the view; `nil` while no graph holds the view,
  /// and answers `nil` when the last layout gave it none.
  var edgeRide: (() -> _ScrollEdgeRide?)? { get set }
  /// The columns between the right side of the view's content and its own right side,
  /// while the view is `columns` wide on a surface `surfaceColumns` wide.
  func edgeInset(columns: Int, surfaceColumns: Int) -> Int
  /// The column of the ring the thumb stands on, counted from the view's first, while the
  /// view is `columns` wide; `nil` while the thumb stands in a blank column instead. Unless
  /// a view says otherwise, its ring is its last column.
  func ringColumn(columns: Int) -> Int?
}

extension _ScrollEdgeHost {
  package func ringColumn(columns: Int) -> Int? { columns - 1 }
}

/// A view whose children ride no ``_ScrollEdgeHost`` above it, as a ring that is not the
/// host's stands between them and the host's edge.
package protocol _ScrollEdgeBarrier: View {}

/// The layout value the graph gives a ``_ScrollEdgeRider``: whether its scroll view keeps
/// a column of its own, as it does when it falls short of the right side of the nearest
/// host's content or another rider holds that host's edge in the layout under way.
package enum _ScrollEdgeTakenKey {}

/// The layout value the graph gives a ``_ScrollEdgeRider``: whether the ring of the nearest
/// host is right beside its scroll view, with no blank column between them.
package enum _ScrollEdgeBesideRingKey {}

private enum _HasScrollEdgeHostKey: EnvironmentKey {
  static let defaultValue = false
}

extension EnvironmentValues {
  /// Whether a ``_ScrollEdgeHost`` holds the view with no scroll view or
  /// ``_ScrollEdgeBarrier`` between them, so a scroll view here can draw its indicator on
  /// the host's edge.
  package var hasScrollEdgeHost: Bool {
    get { self[_HasScrollEdgeHostKey.self] }
    set { self[_HasScrollEdgeHostKey.self] = newValue }
  }
}

/// A view that is one scroll port inside wrappers, so tools also read the port's offset,
/// content, and viewport on the view's own node, which its type and identity name.
package protocol _ScrollPortReporting: View {}

/// A view that tells the program the port of the nearest scrolling view it holds.
///
/// After a layout that leaves that view's port different from the last port the graph
/// gave the observer, the graph calls ``observe(from:to:)``; never while a view is measured
/// or drawn. The nearest scrolling view is the first in document order whose path up to
/// the observer crosses no other scrolling view.
package protocol _ScrollPortObserver: _StructuralView {
  /// Whether this value has anyone to tell. The graph gives no port to one that does not.
  var observesPorts: Bool { get }
  /// Tells the program `new`, the port laid out after `old`, which is `nil` before the
  /// graph gives the observer its first port, and answers whether the program ran
  /// anything, so the graph evaluates the root again only when it did.
  func observe(from old: ScrollPort?, to new: ScrollPort) -> Bool
}

extension _ScrollPortObserver {
  package var observesPorts: Bool { true }
}
