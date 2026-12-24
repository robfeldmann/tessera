import TesseraTerminalCore

/// A leaf view that draws one straight line of cells, such as the divider between two panes,
/// and joins the lines that end beside it.
///
/// A ``_PaneStackView`` draws its panes before the lines between them, so a line of the stack
/// knows where each line inside the panes was drawn, in the same pass, and draws the joint
/// in its own cells.
package protocol _LineLeaf: LeafView {
  /// Whether the line runs down the rows of its frame rather than along its columns.
  var isUpright: Bool { get }

  /// Whether the line is drawn heavy.
  func isHeavy(in environment: EnvironmentValues) -> Bool

  /// Draws the line, whose frame stands at `origin` on the screen, and its joint with each
  /// of `lines` that ends beside it.
  func render(
    in region: inout RenderRegion,
    environment: EnvironmentValues,
    at origin: TerminalPosition,
    meeting lines: ArraySlice<_DrawnLine>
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
      meeting: [])
  }
}

/// A line that a ``_LineLeaf`` drew.
package struct _DrawnLine: Equatable, Sendable {
  /// The cells of the line in sight, on the screen.
  package let cells: Rect
  package let isUpright: Bool
  package let isHeavy: Bool

  package init(cells: Rect, isUpright: Bool, isHeavy: Bool) {
    self.cells = cells
    self.isUpright = isUpright
    self.isHeavy = isHeavy
  }

  /// Whether the line has a cell at `position` along the axis it runs on: a row of an upright
  /// line, a column of any other.
  package func reaches(_ position: Int) -> Bool {
    let start = isUpright ? cells.origin.row : cells.origin.column
    let length = isUpright ? cells.size.rows : cells.size.columns
    return position >= start && position - start < length
  }
}

/// The lines drawn so far inside the panes of the outermost ``_PaneStackView`` being drawn.
///
/// A line of the outermost stack is not kept, as no line is drawn around it, so a stack
/// that holds no other keeps none.
struct _PaneLines {
  private var lines: [_DrawnLine] = []
  /// Where the lines inside the innermost stack being drawn start in ``lines``.
  private var start = 0
  /// How many stacks are being drawn, one inside the other.
  private var depth = 0

  /// The lines drawn inside the innermost stack being drawn.
  var inside: ArraySlice<_DrawnLine> {
    lines[start...]
  }

  /// Whether a line drawn now can be met by one of a stack around it.
  var keepsLines: Bool {
    depth > 1
  }

  mutating func append(_ line: _DrawnLine) {
    lines.append(line)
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
    }
  }
}
