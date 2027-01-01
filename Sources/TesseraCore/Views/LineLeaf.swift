import TesseraTerminalCore

/// A leaf view that draws a straight line of cells, such as the divider between two panes,
/// or the ring around the panes, and joins the lines that end beside it.
///
/// A ``_PaneStackView`` draws its panes before the lines between them, and those in order,
/// so a line of the stack knows where each line before it was drawn, in the same pass, and
/// draws the joint in its own cells.
package protocol _LineLeaf: LeafView {
  /// The line the leaf draws where `cells` of its frame, which stands at `origin` on the
  /// screen, are in sight, for the lines drawn after it to read; `nil` when none is to.
  func line(
    cells: Rect, at origin: TerminalPosition, environment: EnvironmentValues
  ) -> _DrawnLine?

  /// Draws the line, whose frame stands at `origin` on the screen, and its joint with each
  /// of the lines `around` it that ends beside it.
  func render(
    in region: inout RenderRegion,
    environment: EnvironmentValues,
    at origin: TerminalPosition,
    around: _LinesAround
  )
}

extension _LineLeaf where NodeState == Void {
  package func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    render(
      in: &region, environment: environment, at: TerminalPosition(column: 0, row: 0),
      around: _LinesAround(lines: [], focusedPane: nil))
  }
}

/// The roles a line of a split draws in, the raw value ranking them: a joint draws in the
/// strongest of the lines it joins.
package enum _LineInk: Int, Comparable, Sendable {
  /// An edge of the pane that holds focus, light in `accent`.
  case focusedPane = 2
  /// A divider held or with focus, heavy and bold in `focus`.
  case held = 4
  /// A divider under the pointer, light in `accent`.
  case hovered = 3
  /// A line at rest, in `border`.
  case rest = 0
  /// A divider that cannot move, in `disabled`.
  case stuck = 1

  package static func < (lhs: Self, rhs: Self) -> Bool {
    lhs.rawValue < rhs.rawValue
  }
}

/// A line that a ``_LineLeaf`` drew.
package struct _DrawnLine {
  /// What stands on the line that this one ends at, on each side of the joint.
  package struct Tip {
    package let before: String
    package let after: String

    package init(before: String, after: String) {
      self.before = before
      self.after = after
    }
  }

  /// The thumb of a scroll view beside a line.
  package struct Thumb {
    package let ride: _ScrollEdgeRide
    /// The row of the screen that ``_ScrollEdgeRide/rows`` counts from.
    package let top: Int

    package init(ride: _ScrollEdgeRide, top: Int) {
      self.ride = ride
      self.top = top
    }
  }

  /// The cells of the line in sight, on the screen.
  package let cells: Rect
  package let isUpright: Bool
  package let ink: _LineInk
  /// Whether a line this one ends beside draws a joint with it. A line that stands free
  /// between two boxes joins neither.
  package let joins: Bool
  package let tip: Tip?
  /// The scroll view whose thumb the line right of this one draws, `nil` for none.
  package let thumb: Thumb?

  package init(
    cells: Rect, isUpright: Bool, ink: _LineInk, joins: Bool = true, tip: Tip? = nil,
    thumb: Thumb? = nil
  ) {
    self.cells = cells
    self.isUpright = isUpright
    self.ink = ink
    self.joins = joins
    self.tip = tip
    self.thumb = thumb
  }

  /// Whether the line has a cell at `position` along the axis it runs on: a row of an upright
  /// line, a column of any other.
  package func reaches(_ position: Int) -> Bool {
    let start = isUpright ? cells.origin.row : cells.origin.column
    let length = isUpright ? cells.size.rows : cells.size.columns
    return position >= start && position - start < length
  }
}

/// What a ``_LineLeaf`` knows of the cells beside it as it draws.
package struct _LinesAround {
  /// The lines drawn before it in the stack that holds it, those inside the panes included.
  package let lines: ArraySlice<_DrawnLine>
  /// The cells of the pane whose edges focus within tints, on the screen; `nil` for none.
  package let focusedPane: Rect?

  package init(lines: ArraySlice<_DrawnLine>, focusedPane: Rect?) {
    self.lines = lines
    self.focusedPane = focusedPane
  }

  /// Whether the cell at `column` and `row` of the screen stands on an edge of the pane that
  /// holds focus.
  package func isFocusEdge(column: Int, row: Int) -> Bool {
    guard let pane = focusedPane, !pane.isEmpty else {
      return false
    }
    return column >= pane.origin.column - 1
      && column <= pane.origin.column + pane.size.columns
      && row >= pane.origin.row - 1 && row <= pane.origin.row + pane.size.rows
  }
}

/// The lines drawn so far in the outermost ``_PaneStackView`` being drawn.
struct _PaneLines {
  private var lines: [_DrawnLine] = []
  /// Where the lines of the innermost stack being drawn start in ``lines``.
  private var start = 0
  /// How many stacks are being drawn, one inside the other.
  private var depth = 0
  /// The cells of the pane whose edges focus within tints, once it is drawn.
  var focusedPane: Rect?

  /// What a line drawn now in the innermost stack knows of the cells beside it.
  var around: _LinesAround {
    _LinesAround(lines: lines[start...], focusedPane: focusedPane)
  }

  /// Keeps `line` for those drawn after it, unless no stack is being drawn.
  mutating func append(_ line: _DrawnLine) {
    if depth > 0 {
      lines.append(line)
    }
  }

  /// Enters a stack and returns what ``leaveStack(_:)`` takes to go back to the one around
  /// it.
  mutating func enterStack() -> Int {
    defer { start = lines.count }
    depth += 1
    return start
  }

  mutating func leaveStack(_ start: Int) {
    self.start = start
    depth -= 1
    if depth == 0 {
      lines.removeAll(keepingCapacity: true)
      focusedPane = nil
    }
  }
}
