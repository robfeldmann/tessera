import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput

/// A boxed table of a page. Its widest column shortens before anything else, and a table
/// whose columns are all as short as they go scrolls sideways over a bar, taking the focus
/// only while it has somewhere to scroll.
struct MdTable: SizeAwareView {
  let page: MdPage
  let grid: MdGrid
  var viewState = SidewaysScroll()
  /// Where the graph last laid the table out.
  var laidOut: LaidOutGeometry?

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

  var declaredKeys: [KeyDeclaration] { viewState.keys(isListed: true) }

  var pointerInterest: PointerInterest { viewState.canMove ? [.wheel] : [] }

  var body: some View {
    EnvironmentReader { environment in
      MdTableRows(
        page: page, grid: grid, offset: viewState.offset,
        isFocused: environment.isFocused)
    }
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
private struct MdTableRows: Equatable, LeafView {
  /// The cells wrapped at the widths of their columns: for each row, each column's lines.
  struct NodeState {
    var page: MdPage?
    var grid: MdGrid?
    var widths: [Int] = []
    var rows: [[[[MdRun]]]] = []
  }

  let page: MdPage
  let grid: MdGrid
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
    let (widths, total) = grid.columns(fitting: proposal.width ?? .max)
    let columns = min(total, proposal.width ?? total)
    let rows = wrapped(at: widths, state: &state)
    // A rule over the header, one under each row but the last, and one under them all.
    let lines = rows.reduce(rows.count + 1) { $0 + height($1) }
    return TerminalSize(columns: columns, rows: lines + (total > columns ? 1 : 0))
  }

  func render(
    in region: inout RenderRegion, state: inout NodeState, environment: EnvironmentValues
  ) {
    let size = region.bounds.size
    let (widths, total) = grid.columns(fitting: size.columns)
    let first = min(offset, max(total - size.columns, 0))
    let rows = wrapped(at: widths, state: &state)
    let border = environment.styleRoles[.border]
    let isAscii = environment.charset == .ascii
    var row = 0
    func write(_ line: RowLine) {
      if row < size.rows {
        region.write(line.window(from: first, width: size.columns), row: row)
      }
      row += 1
    }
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

    write(rule("┌", "┬", "┐"))
    let bar = isAscii ? "|" : "│"
    for (index, cells) in rows.enumerated() {
      if index > 0 {
        write(rule("├", "┼", "┤"))
      }
      for line in 0..<height(cells) {
        var content = RowLine()
        content.append(bar, border)
        for (column, lines) in cells.enumerated() {
          let cell = cell(
            grid.rows[index][column], line: line, of: lines, width: widths[column],
            in: environment)
          let room = max(widths[column] - cell.width, 0)
          let lead =
            switch grid.alignments[column] {
            case .center: (room + 1) / 2
            case .leading: 0
            case .trailing: room
            }
          content.append(String(repeating: " ", count: lead + 1))
          content.append(cell)
          content.append(String(repeating: " ", count: room - lead + 1))
          content.append(bar, border)
        }
        write(content)
      }
    }
    write(rule("└", "┴", "┘"))
    if total > size.columns, row < size.rows {
      var sideways = SidewaysScroll()
      sideways.fit(content: total, viewport: size.columns)
      _ = sideways.move(by: first)
      region.write(sideways.bar(isFocused: isFocused, in: environment), row: row)
    }
  }

  private func height(_ cells: [[[MdRun]]]) -> Int {
    cells.reduce(1) { max($0, $1.count) }
  }

  /// One line of a cell: its text, or the badge of a severity word.
  private func cell(
    _ cell: MdGrid.Cell, line: Int, of lines: [[MdRun]], width: Int,
    in environment: EnvironmentValues
  ) -> RowLine {
    var content = RowLine()
    guard line < lines.count else {
      return content
    }
    if let tone = cell.badge, cell.width <= width {
      return RowLine.capped(
        cell.runs.map(\.text).joined(), fill: Tone?.some(tone).badgeFill, role: tone.role,
        in: environment)
    }
    for run in lines[line] {
      content.append(run.text, run.look.style(in: environment.styleRoles))
    }
    return content
  }

  private func wrapped(at widths: [Int], state: inout NodeState) -> [[[[MdRun]]]] {
    if state.page != page || state.grid != grid || state.widths != widths {
      Md.onLayout?()
      let rows = grid.rows.map { row in
        row.enumerated().map { column, cell in
          cell.badge != nil && cell.width <= widths[column]
            ? [cell.runs] : cell.runs.wrapped(in: widths[column])
        }
      }
      state = NodeState(page: page, grid: grid, widths: widths, rows: rows)
    }
    return state.rows
  }
}

extension RowLine {
  /// The `width` cells of this row from the cell `offset` on. A grapheme cut by either edge
  /// leaves blanks.
  fileprivate func window(from offset: Int, width: Int) -> RowLine {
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
