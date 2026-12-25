import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// Where the parts of a stack trace lie at one width. The drawing, the size, the pointer
/// and the scroll that brings the cursor into sight read the same places.
///
/// A row of the calls is one row of cells but in the plain look, so a list of any length
/// is placed, and drawn, at the cost of the rows in sight.
struct StacktraceLayout {
  /// The cells of the button that copies, caps and key with it, in every charset.
  private static let copyWidth = 9
  /// The width under which the split look puts the source below the calls.
  private static let splitWidth = 60
  /// The cells inside a card's edge that its heading leaves to the title beside a button.
  private static let headRoom = 16

  private let trace: Stacktrace
  private let environment: EnvironmentValues
  private let look: StacktraceStyle.Look
  /// The cells the layout was made for: the card's inside in the frames look.
  let width: Int

  /// The rows above the calls: the error and its message, or what of them the card's edge
  /// does not hold.
  private(set) var head: [RowLine] = []
  /// The first row of the calls.
  private(set) var listTop = 0
  /// The cells of the calls' column.
  private(set) var listWidth = 0
  /// The first row of each place below ``listTop``, and one past the last, where a call may
  /// take more than one row; empty where each takes one.
  private var offsets: [Int] = []
  /// The source of the chosen call, placed at ``codeWidth``; `nil` where none shows.
  private var code: CodeState?
  /// The column and first row of the source.
  private(set) var codeOrigin = TerminalPosition(column: 0, row: 0)
  private(set) var codeWidth = 0
  /// What stands in the source's place where the chosen call has none.
  private var noSource: [RowLine] = []
  /// The row of the button that copies, for the looks that place it themselves.
  private(set) var copyRow = 0
  /// Whether the button stands at the right end of the first row.
  private(set) var copyFitsHead = false
  /// The rows the trace takes, the card's edges not counted.
  private(set) var height = 0

  private var state: StacktraceState { trace.viewState }
  private var charset: Charset { environment.charset }
  private var roles: StyleRoles { environment.styleRoles }
  private var isSideBySide: Bool { look == .split && width >= Self.splitWidth }

  /// The rows the source takes below, or beside, the calls.
  private var codeRows: Int {
    code?.rowCount ?? noSource.count
  }

  init(trace: Stacktrace, width: Int, environment: EnvironmentValues) {
    self.trace = trace
    self.environment = environment
    look = environment.stacktraceStyle.look
    self.width = max(width, 0)
    switch look {
    case .frames: placeFrames()
    case .mono: placeMono()
    case .split: placeSplit()
    }
  }

  /// The mark and type a card's edge is headed with.
  static func title(of error: StackError?, in environment: EnvironmentValues) -> String {
    let type = error?.type ?? ""
    return IconName.x.glyph(in: environment.charset).text + " "
      + (type.isEmpty ? "Error" : type)
  }

  private mutating func placeFrames() {
    let error = trace.error
    let title = Self.title(of: error, in: environment)
    if cellWidth(of: title) > width - Self.headRoom, let type = error?.type, !type.isEmpty
    {
      head += inset(type, errorStyle(bold: true))
    }
    if let message = error?.message, !message.isEmpty {
      head += inset(message, roles[.primary])
    }
    let count = state.rows.count
    listTop = head.count + (head.isEmpty || count == 0 ? 0 : 1)
    listWidth = width
    height = listTop + count
    guard let place = state.chosenPlace else {
      return
    }
    codeWidth = max(width - 3, 0)
    codeOrigin = TerminalPosition(column: 2, row: listTop + place + 1)
    code = excerpt()
    height += codeRows
  }

  /// `text` wrapped one cell in from both of the card's edges.
  private func inset(_ text: String, _ style: Style) -> [RowLine] {
    wrap(RowLine([RowRun(text: text, style: style)]), width: width - 2).map { row in
      var line = RowLine([RowRun(text: " ", style: Style())])
      line.append(row)
      return line
    }
  }

  private mutating func placeMono() {
    let report = RowLine([RowRun(text: state.title, style: roles[.error])])
    head = wrap(report, width: width)
    listTop = head.count
    listWidth = width
    offsets = [0]
    offsets.reserveCapacity(state.rows.count + 1)
    var total = 0
    for case .frame(let number, _) in state.rows {
      // A call that fits its row is measured once, when the list comes.
      total +=
        state.plainWidths[number] + 4 <= width ? 1 : plainLines(of: number).count
      offsets.append(total)
    }
    copyFitsHead = head.count == 1 && head[0].width + 2 + Self.copyWidth <= width
    copyRow = copyFitsHead ? 0 : listTop + total
    height = listTop + total + (copyFitsHead ? 0 : 1)
  }

  private mutating func placeSplit() {
    head = splitHead()
    copyFitsHead = head.count == 1 && head[0].width + 2 + Self.copyWidth <= width
    copyRow = copyFitsHead ? 0 : head.count
    let top = head.count + (copyFitsHead ? 0 : 1)
    let count = state.rows.count
    guard count > 0 else {
      listTop = top
      listWidth = width
      height = top
      return
    }
    listTop = top + 1
    if isSideBySide {
      listWidth = min(state.longestCall + 3, width * 2 / 5)
      codeWidth = width - listWidth - 4
      codeOrigin = TerminalPosition(column: listWidth + 4, row: listTop)
    } else {
      listWidth = width
      codeWidth = width
      codeOrigin = TerminalPosition(column: 0, row: listTop + count + 1)
    }
    code = excerpt()
    if code == nil {
      noSource = wrap(
        RowLine([
          RowRun(text: "There is no source to show here", style: roles[.secondary])
        ]), width: codeWidth)
    }
    height =
      isSideBySide ? listTop + max(count, codeRows) : codeOrigin.row + codeRows
  }

  private func splitHead() -> [RowLine] {
    let type = trace.error?.type ?? ""
    let message = trace.error?.message ?? ""
    let mark = IconName.x.glyph(in: charset).text + " "
    let indent = cellWidth(of: "  ")
    var line = RowLine()
    line.append(type.isEmpty ? "Error" : type, errorStyle(bold: true))
    if !message.isEmpty {
      line.append("  ")
      line.append(message, roles[.primary])
    }
    let markWidth = cellWidth(of: mark)
    let wrapped = wrap(line, width: width - max(markWidth, indent)).enumerated()
    return wrapped.map { index, row in
      var full = RowLine()
      full.append(
        index == 0 ? mark : String(repeating: " ", count: indent),
        index == 0 ? roles[.error] : Style())
      full.append(row)
      return full
    }
  }

  private func excerpt() -> CodeState? {
    guard let chosen = state.chosen, let code = trace.excerpt(of: chosen), codeWidth > 0
    else {
      return nil
    }
    var placed = state.highlighted.code
    placed.reconcile(
      with: code, tokens: state.highlighted.tokens,
      tabWidth: environment.codeTabWidth.cells(for: code.grammar),
      width: codeWidth, height: nil)
    return placed
  }

  private func errorStyle(bold: Bool) -> Style {
    roles[.error].merging(Style(attributes: bold ? .bold : []))
  }

  /// `line` broken at its words into rows of `width` cells.
  private func wrap(_ line: RowLine, width: Int) -> [RowLine] {
    let string = line.runs.map(\.text).joined()
    let cells = line.cells
    return TesseraCore.Text(string).wrappedRows(in: max(width, 1)).map { range in
      let start = string.distance(from: string.startIndex, to: range.lowerBound)
      let count = string.distance(from: range.lowerBound, to: range.upperBound)
      return RowLine(cells: Array(cells.dropFirst(start).prefix(count)))
    }
  }

  // MARK: Places

  /// The rows `place` takes.
  private func rows(of place: Int) -> Int {
    offsets.isEmpty ? 1 : offsets[place + 1] - offsets[place]
  }

  /// The first row of `place`.
  private func top(of place: Int) -> Int {
    if !offsets.isEmpty {
      return listTop + offsets[place]
    }
    let isUnderCode =
      look == .frames && state.chosenPlace.map { place > $0 } == true
    return listTop + place + (isUnderCode ? codeRows : 0)
  }

  /// The place whose row is `row` rows below ``listTop``, and which of its rows that is;
  /// `nil` on the source and past the last call.
  private func call(at row: Int) -> (place: Int, line: Int)? {
    guard row >= 0 else {
      return nil
    }
    if !offsets.isEmpty {
      guard row < (offsets.last ?? 0) else {
        return nil
      }
      var low = 0
      var high = offsets.count - 1
      while high - low > 1 {
        let middle = (low + high) / 2
        if offsets[middle] > row {
          high = middle
        } else {
          low = middle
        }
      }
      return (low, row - offsets[low])
    }
    var place = row
    if look == .frames, let chosen = state.chosenPlace, row > chosen {
      guard row > chosen + codeRows else {
        return nil
      }
      place -= codeRows
    }
    return state.rows.indices.contains(place) ? (place, 0) : nil
  }

  /// The place in the state's rows of the call under `position`.
  func place(at position: TerminalPosition) -> Int? {
    guard position.column >= 0, position.column < listWidth else {
      return nil
    }
    return call(at: position.row - listTop)?.place
  }

  /// The cells of the calls' row at `place`, with the source under it in the frames look.
  func rect(of place: Int) -> Rect {
    var rows = rows(of: place)
    if look == .frames, place == state.chosenPlace {
      rows += codeRows
    }
    return Rect(column: 0, row: top(of: place), columns: listWidth, rows: rows)
  }

  // MARK: Drawing

  /// Draws the rows of `region` that are in sight, and answers how many calls that drew.
  @discardableResult
  func draw(in region: inout RenderRegion, isFocused: Bool) -> Int {
    guard let visible = region.visibleBounds else {
      return 0
    }
    let drawing = code.map { CodeDrawing(state: $0, environment: environment) }
    var drawn = 0
    for row in visible.rowRange {
      if row < head.count {
        region.write(head[row], row: row)
      }
      if let call = call(at: row - listTop) {
        let line = self.line(of: call.place, part: call.line, isFocused: isFocused)
        region.write(line, row: row)
        drawn += 1
      }
      let sourceRow = row - codeOrigin.row
      if sourceRow >= 0, sourceRow < codeRows {
        let line = drawing.map { source(sourceRow, of: $0) } ?? noSource[sourceRow]
        region.write(line, row: row, column: codeOrigin.column)
      }
      if look == .split, !state.rows.isEmpty {
        if isSideBySide {
          if row >= listTop, row < height {
            region.write(
              GlyphMark.rail.glyph(in: charset).text,
              at: TerminalPosition(column: listWidth + 2, row: row), style: roles[.border]
            )
          }
        } else if row == codeOrigin.row - 1 {
          region.write(
            String(repeating: GlyphMark.hairline.glyph(in: charset).text, count: width),
            at: TerminalPosition(column: 0, row: row), style: roles[.border])
        }
      }
    }
    return drawn
  }

  /// Row `row` of the source, the failed line on its fill to the right edge.
  private func source(_ row: Int, of drawing: CodeDrawing) -> RowLine {
    let line = drawing.row(row)
    // Without colour a fill would reverse the line, so the bar and the number mark it.
    guard drawing.state.mark(onRow: row) != nil, roles.inputs.tier != .monochrome else {
      return line
    }
    let fill = roles.faint(.error)
    let filled = RowLine(
      line.runs.map { RowRun(text: $0.text, style: $0.style.merging(fill)) })
    return filled.padded(to: width - codeOrigin.column, style: fill)
  }

  /// Row `part` of the call or the library run at `place`.
  private func line(of place: Int, part: Int, isFocused: Bool) -> RowLine {
    let row = state.rows[place]
    let isUnderCursor = isFocused && state.cursorPlace == place
    let isChosen: Bool
    let text: RowLine
    switch row {
    case .frame(let number, let run):
      isChosen = number == state.chosen
      text =
        look == .mono
        ? plainLines(of: number)[part]
        : call(number, indent: run == nil ? 0 : 2, isChosen: isChosen)
    case .run(_, let count, let isOpen):
      isChosen = false
      let mark: GlyphMark = isOpen ? .disclosureExpanded : .disclosureCollapsed
      text = RowLine([
        RowRun(
          text: "\(mark.glyph(in: charset).text) \(count) library "
            + (count == 1 ? "frame" : "frames"), style: roles[.secondary])
      ])
    }
    return lit(text, isChosen: isChosen, isUnderCursor: isUnderCursor)
  }

  /// `text` two cells in, with the bar and fill of the chosen call or the cursor.
  private func lit(_ text: RowLine, isChosen: Bool, isUnderCursor: Bool) -> RowLine {
    let body = text.truncated(to: listWidth - 2, mark: charset.truncationMark)
    var line = RowLine()
    guard isChosen || isUnderCursor else {
      line.append("  ")
      line.append(body)
      return line
    }
    let fill = roles.currentRowFill(isFocused: isUnderCursor)
    var bar = roles.currentRowBar(isFocused: isUnderCursor)
    if roles.inputs.tier != .monochrome {
      bar = bar.merging(Style(background: fill.background))
    }
    line.append(GlyphMark.selectionBar.glyph(in: charset).text, bar)
    line.append(" ", fill)
    for run in body.runs {
      line.append(run.text, run.style.merging(fill))
    }
    return line.padded(to: listWidth, style: fill)
  }

  /// The function and, at the right edge, the file and line of the call `number`.
  private func call(_ number: Int, indent: Int, isChosen: Bool) -> RowLine {
    let frame = trace.frames[number]
    let isOwn = frame.app != false
    let secondary = roles[.secondary]
    let name = isOwn ? roles[.primary] : secondary
    var line = RowLine()
    line.append(String(repeating: " ", count: indent))
    let function = Stacktrace.name(of: frame)
    let style = isChosen ? name.merging(Style(attributes: .bold)) : name
    // Two cells stand before the line, and one is left free after it.
    let room = listWidth - 2 - 1 - indent
    guard let file = frame.file, !file.isEmpty else {
      line.append(function, style)
      return line
    }
    let base = String(file.split(separator: "/").last ?? Substring(file))
    let number = frame.line.map { ":\($0)" } ?? ""
    let short = cellWidth(of: base) + cellWidth(of: number)
    let functionRoom = max(room - short - 1, 1)
    let shown = RowLine([RowRun(text: function, style: style)])
      .truncated(to: functionRoom, mark: charset.truncationMark)
    line.append(shown)
    let full = cellWidth(of: file) + cellWidth(of: number)
    let path = shown.width + 1 + full <= room ? file : base
    let used = shown.width + cellWidth(of: path) + cellWidth(of: number)
    line.append(String(repeating: " ", count: max(room - used, 1)))
    line.append(path, secondary)
    line.append(
      number, isOwn ? roles[.primary].merging(Style(attributes: .bold)) : secondary)
    return line
  }

  /// The call `number` as the plain look writes it, on as many rows as the width needs.
  private func plainLines(of number: Int) -> [RowLine] {
    let frame = trace.frames[number]
    let style = roles[frame.app == false ? .secondary : .primary]
    let room = max(width - 4, 1)
    let function = "at " + Stacktrace.name(of: frame)
    let place = Stacktrace.place(of: frame).map { "(\($0))" }
    func line(_ text: String, indent: Int = 0) -> RowLine {
      RowLine([
        RowRun(text: String(repeating: " ", count: 2 + indent), style: Style()),
        RowRun(text: text, style: style),
      ])
    }
    let whole = place.map { "\(function) \($0)" } ?? function
    if cellWidth(of: whole) <= room {
      return [line(whole)]
    }
    var lines = wrap(RowLine([RowRun(text: function, style: style)]), width: room)
      .map { line($0.runs.map(\.text).joined()) }
    if let place {
      lines += wrap(RowLine([RowRun(text: place, style: style)]), width: room - 2)
        .map { line($0.runs.map(\.text).joined(), indent: 2) }
    }
    return lines
  }
}

// MARK: - Views

/// The inside of a stack trace: everything but the card's edges and the button.
struct StacktraceRows: Equatable, LeafView {
  /// The program's values and the state in them. Its closures play no part here.
  var trace: Stacktrace
  var isFocused: Bool

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.trace.viewState == rhs.trace.viewState && lhs.isFocused == rhs.isFocused
      && lhs.trace.language == rhs.trace.language && lhs.trace.frames == rhs.trace.frames
      && lhs.trace.error == rhs.trace.error
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    // With no width offered it is as wide as its longest call and what surrounds one.
    let natural = max(
      trace.viewState.longestCall + 3, cellWidth(of: trace.viewState.title) + 11)
    let columns = proposal.width ?? natural
    let layout = StacktraceLayout(trace: trace, width: columns, environment: environment)
    return TerminalSize(
      columns: columns, rows: min(layout.height, proposal.height ?? .max))
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    StacktraceLayout(
      trace: trace, width: region.bounds.size.columns, environment: environment
    )
    .draw(in: &region, isFocused: isFocused)
  }
}

/// The rows of a stack trace with no card, and the button that copies: at the right end of
/// the first row where the heading leaves it room, else on a row of its own. The button is
/// drawn over cells the rows leave blank for it.
struct StacktraceCopyLayout: Layout {
  var trace: Stacktrace
  var environment: EnvironmentValues

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    subviews.first?.sizeThatFits(proposal) ?? TerminalSize(columns: 0, rows: 0)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    guard subviews.count == 2 else {
      return
    }
    subviews[0].place(
      at: bounds.origin,
      proposal: ProposedSize(width: bounds.size.columns, height: bounds.size.rows))
    let layout = StacktraceLayout(
      trace: trace, width: bounds.size.columns, environment: environment)
    let button = subviews[1].sizeThatFits(ProposedSize(width: nil, height: nil))
    let column = layout.copyFitsHead ? max(bounds.size.columns - button.columns, 0) : 0
    subviews[1].place(
      at: TerminalPosition(
        column: bounds.origin.column + column, row: bounds.origin.row + layout.copyRow),
      proposal: ProposedSize(width: button.columns, height: button.rows))
  }
}
