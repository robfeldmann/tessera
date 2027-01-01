import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput

/// A boxed table of a page. Its widest column shortens before anything else, and a table
/// whose columns are all as short as they go scrolls sideways over a bar, taking the focus
/// only while it has somewhere to scroll.
struct MarkdownTableView: SizeAwareView, StyledView {
  let page: MarkdownPage
  let grid: MarkdownGrid
  var viewState = SidewaysScroll()
  /// Where the graph last laid the table out.
  var laidOut: LaidOutGeometry?
  /// The words of the environment the view sits in.
  var wording = Wording()

  var bodyReadsLaidOutSize: Bool { true }

  var viewDescription: ViewDescription {
    ViewDescription(
      role: "mdTable", label: grid.rows.first?.first?.runs.map(\.text).joined())
  }

  var stateDescription: [String: DescriptionValue] {
    [
      "sideways": .integer(viewState.offset),
      "sidewaysMaximum": .integer(viewState.maximum),
    ]
  }

  var isFocusable: Bool { viewState.canMove }

  var isControl: Bool { viewState.canMove }

  var declaredKeys: [KeyDeclaration] { viewState.keys(in: wording, isListed: true) }

  var pointerInterest: PointerInterest { viewState.canMove ? [.wheel] : [] }

  var body: some View {
    EnvironmentReader { environment in
      MarkdownTableRows(
        page: page, grid: grid, offset: viewState.offset,
        isFocused: environment.isFocused)
    }
  }

  mutating func takeStyle(from environment: EnvironmentValues) {
    wording = environment.wording
  }

  func reconcile(_ state: inout SidewaysScroll, isFocused: Bool) {
    guard let room = laidOut?.size.columns else {
      return
    }
    let total = grid.columns(fitting: room).total
    state.fit(content: total, viewport: min(room, total))
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    guard case .scroll(let direction) = pointer.kind else {
      return nil
    }
    return viewState.event(for: direction)
  }

  func receive(_ event: DescribedEvent, state: inout SidewaysScroll) -> EventDisposition {
    state.take(event) ?? .ignored
  }
}

/// The lines of a table, moved `offset` cells to the left, and the bar under one too wide.
private struct MarkdownTableRows: Equatable, LeafView {
  /// The table as it was last wrapped.
  struct NodeState {
    var page: MarkdownPage?
    var wrap: MarkdownTableWrap?
  }

  let page: MarkdownPage
  let grid: MarkdownGrid
  var offset: Int
  var isFocused: Bool

  static func == (lhs: Self, rhs: Self) -> Bool {
    // A page holds its grids for good, so the page stands for them.
    lhs.page == rhs.page && lhs.offset == rhs.offset && lhs.isFocused == rhs.isFocused
      && lhs.grid == rhs.grid
  }

  func makeState() -> NodeState {
    NodeState()
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout NodeState, environment: EnvironmentValues
  ) -> TerminalSize {
    let wrap = wrapped(in: proposal.width ?? .max, state: &state)
    let columns = min(wrap.total, proposal.width ?? wrap.total)
    return TerminalSize(
      columns: columns, rows: wrap.lines.count + (wrap.total > columns ? 1 : 0))
  }

  func render(
    in region: inout RenderRegion, state: inout NodeState, environment: EnvironmentValues
  ) {
    let size = region.bounds.size
    let wrap = wrapped(in: size.columns, state: &state)
    let first = min(offset, max(wrap.total - size.columns, 0))
    for (row, line) in wrap.lines.prefix(size.rows).enumerated() {
      region.write(
        wrap.row(of: line, in: environment).window(from: first, width: size.columns),
        row: row)
    }
    if wrap.total > size.columns, wrap.lines.count < size.rows {
      var sideways = SidewaysScroll()
      sideways.fit(content: wrap.total, viewport: size.columns)
      _ = sideways.move(by: first)
      // The rows are drawn on no fill, and the bar with them.
      region.write(
        sideways.bar(isFocused: isFocused, on: .default, in: environment),
        row: wrap.lines.count)
    }
  }

  private func wrapped(in room: Int, state: inout NodeState) -> MarkdownTableWrap {
    let columns = grid.columns(fitting: room)
    if let wrap = state.wrap, state.page == page, wrap.grid == grid,
      wrap.widths == columns.widths
    {
      return wrap
    }
    MarkdownView.onLayout?()
    let wrap = MarkdownTableWrap(grid, widths: columns.widths, total: columns.total)
    state = NodeState(page: page, wrap: wrap)
    return wrap
  }
}

/// A table with its cells wrapped at the widths of their columns, line by line.
struct MarkdownTableWrap: Sendable {
  enum Line: Equatable, Sendable {
    case bottom
    /// A line of the cells of a row.
    case cells(row: Int, line: Int)
    /// The line between two rows.
    case middle
    case top
  }

  /// What a line shows of a cell.
  struct Place {
    /// Where the text starts, or the badge of a severity word, whose text is a cell in.
    var column: Int
    /// The column of the line after the cell.
    var end: Int
    var runs: [MarkdownRun]
    var badge: Tone?
  }

  let grid: MarkdownGrid
  let widths: [Int]
  /// The cells of a line.
  let total: Int
  let lines: [Line]
  /// For each row, each column's lines.
  private let rows: [[[[MarkdownRun]]]]

  init(_ grid: MarkdownGrid, widths: [Int], total: Int) {
    self.grid = grid
    self.widths = widths
    self.total = total
    rows = grid.rows.map { row in
      row.enumerated().map { column, cell in
        cell.badge != nil && cell.width <= widths[column]
          ? [cell.runs] : cell.runs.wrapped(in: widths[column])
      }
    }
    var lines: [Line] = [.top]
    for (index, cells) in rows.enumerated() {
      if index > 0 {
        lines.append(.middle)
      }
      let height = cells.reduce(1) { max($0, $1.count) }
      lines += (0..<height).map { .cells(row: index, line: $0) }
    }
    self.lines = lines + [.bottom]
  }

  /// A line as it is drawn, ``total`` cells wide.
  func row(of line: Line, in environment: EnvironmentValues) -> RowLine {
    let border = environment.styleRoles[.border]
    let isAscii = environment.charset == .ascii
    func rule(_ left: String, _ middle: String, _ right: String) -> RowLine {
      let dash = isAscii ? "-" : "─"
      let runs = widths.map { String(repeating: dash, count: $0 + 2) }
      return RowLine([
        RowRun(
          text: (isAscii ? "+" : left) + runs.joined(separator: isAscii ? "+" : middle)
            + (isAscii ? "+" : right),
          style: border)
      ])
    }
    switch line {
    case .bottom: return rule("└", "┴", "┘")
    case .middle: return rule("├", "┼", "┤")
    case .top: return rule("┌", "┬", "┐")
    case .cells:
      let bar = isAscii ? "|" : "│"
      var content = RowLine()
      content.append(bar, border)
      for cell in cells(of: line) {
        content = content.padded(to: cell.column)
        if let tone = cell.badge {
          content.append(
            RowLine.capped(
              cell.runs.map(\.text).joined(), fill: Tone?.some(tone).badgeFill,
              role: tone.role, in: environment))
        } else {
          for run in cell.runs {
            content.append(run.text, run.look.style(in: environment.styleRoles))
          }
        }
        content = content.padded(to: cell.end)
        content.append(bar, border)
      }
      return content
    }
  }

  /// What a line of cells shows of each; none for another line.
  func cells(of line: Line) -> [Place] {
    guard case .cells(let row, let line) = line else {
      return []
    }
    var start = 1
    return rows[row].enumerated().map { column, lines in
      let cell = grid.rows[row][column]
      let runs = line < lines.count ? lines[line] : []
      let badge = line < lines.count && cell.width <= widths[column] ? cell.badge : nil
      let width = runs.reduce(badge == nil ? 0 : 2) { $0 + cellWidth(of: $1.text) }
      let room = max(widths[column] - width, 0)
      let lead =
        switch grid.alignments[column] {
        case .center: (room + 1) / 2
        case .leading: 0
        case .trailing: room
        }
      let end = start + widths[column] + 2
      defer { start = end + 1 }
      return Place(column: start + lead + 1, end: end, runs: runs, badge: badge)
    }
  }
}

extension RowLine {
  /// The `width` cells of this row from the cell `offset` on. A grapheme cut by either edge
  /// leaves blanks.
  func window(from offset: Int, width: Int) -> RowLine {
    guard offset > 0 || self.width > width else {
      return self
    }
    var line = RowLine()
    var column = 0
    for cell in cells {
      let end = column + cell.width
      if column >= offset, end <= offset + width {
        line.append(String(cell.character), cell.style)
      } else if end > offset, column < offset + width {
        let shown = min(end, offset + width) - max(column, offset)
        line.append(String(repeating: " ", count: shown), cell.style)
      }
      column = end
    }
    return line
  }
}
