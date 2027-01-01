@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// What of a trace's layout the state keeps, so that it is not made again for each frame.
struct StacktraceKept: Equatable, Sendable {
  /// The first row of each place of the plain look and one past the last, at ``width``
  /// for the list ``list``.
  var offsets: [Int] = []
  var width = 0
  var list = 0
  /// The placed source of the frame ``chosen``, whose rows are laid once.
  var code: CodeState?
  var chosen: Int?
}

/// Where the parts of a stack trace lie at one width and height. The drawing, the size,
/// the pointer and the scroll that brings the cursor into sight read the same places.
///
/// Under the head stands the list of calls. Where no column stands for the source, it has
/// a place of its own under the list, headed by a rule that names the chosen call. A view
/// with fewer rows than it likes shows a window of the list round the cursor, and keeps
/// the source in sight under it.
///
/// A row of the calls is one row of cells but in the plain look, so a list of any length
/// is placed, and drawn, at the cost of the rows in sight.
struct StacktraceLayout {
  /// The width under which the split look puts the source under the calls.
  private static let splitWidth = 60

  private let trace: Stacktrace
  private let environment: EnvironmentValues
  private let look: StacktraceStyle.Look
  /// The cells the layout was made for: the card's inside in the frames look.
  let width: Int

  /// The rows above the list: the error and its message, or what of them the card's edge
  /// does not hold.
  private(set) var head: [RowLine] = []
  /// The first row of the list.
  private(set) var listTop = 0
  /// The cells of the calls' column.
  private(set) var listWidth = 0
  /// The rows of the list, in sight or not.
  private(set) var listRows = 0
  /// The rows of the list that are scrolled past.
  private(set) var first = 0
  /// The rows of the list in sight.
  private(set) var viewport = 0
  /// The first row of each place in the list, and one past the last, where a call may
  /// take more than one row; empty where each takes one.
  private var offsets: [Int] = []
  /// How many calls were wrapped to find their rows.
  private(set) var wrapped = 0
  /// The source of the chosen call, placed at ``codeWidth``; `nil` where none shows.
  private var code: CodeState?
  private var codeColumn = 0
  private var codeWidth = 0
  /// What stands in the source's place where the chosen call has none.
  private var noSource: [RowLine] = []
  /// Whether the source has its place under the list, after a rule.
  private var isCodeUnderList = false
  /// The rows of source in sight under the rule; none where the view has no room for them.
  private var codeShown = 0
  /// The row of the source the first of those shows.
  private var codeFirst = 0
  /// The row of the button that copies, for the looks that place it themselves; `nil`
  /// where the view has no row for it.
  private(set) var copyRow: Int?
  /// Whether the button stands at the right end of the first row.
  private(set) var copyFitsHead = false
  /// The rows the trace likes, the card's edges not counted.
  private(set) var height = 0
  /// The rows the view has, where they are fewer than ``height``.
  private var bottom = 0

  private var state: StacktraceState { trace.viewState }
  private var charset: Charset { environment.charset }
  private var roles: StyleRoles { environment.styleRoles }
  private var words: Wording.Stacktrace { environment.wording.stacktrace }
  /// The cells a card's edge has for its title beside the button that copies, or without
  /// it where fewer than two would be left, since the card then drops the button.
  private var titleRoom: Int {
    let alone = width - 4
    let beside = alone - 3 - Self.copyWidth(in: words)
    return beside >= 2 ? beside : alone
  }
  private var isSideBySide: Bool { look == .split && width >= Self.splitWidth }

  /// The cells the button that copies may take and leave all else as it is: beside a
  /// card's whole title, beside the head of a plain trace, or on its own row.
  var copyRoom: Int {
    switch look {
    case .frames: width - 9 - cellWidth(of: Self.title(of: trace.error, in: environment))
    case .mono, .split: copyFitsHead ? width - (head.first?.width ?? 0) - 2 : width
    }
  }

  /// The cells of the view after the last one of the button that copies.
  var copyAfter: Int {
    switch look {
    // The blank, the rule and the corner that end the card's first row.
    case .frames: 3
    case .mono, .split:
      copyFitsHead ? 0 : width - Self.copyWidth(in: environment.wording.stacktrace)
    }
  }

  /// Whether the list has more rows than are in sight, so that the trace scrolls it.
  var overflows: Bool { listRows > viewport }

  /// What the state keeps of this layout.
  var kept: StacktraceKept {
    StacktraceKept(
      offsets: offsets, width: width, list: state.list, code: code, chosen: state.chosen)
  }

  /// The rows of the source under, or beside, the calls.
  private var codeRows: Int {
    code?.rowCount ?? noSource.count
  }

  /// The rows kept under the list for the rule and the source: as many as the longest
  /// excerpt has lines, so that the height stays as another call is chosen.
  private var blockRows: Int {
    isCodeUnderList ? 1 + max(state.longestExcerpt, codeRows) : 0
  }

  /// The cells the rule over the source stands in from each edge: a card's edge has a cell
  /// of blank beside it.
  private var ruleInset: Int { look == .frames ? 1 : 0 }

  /// A scroll mark takes the last cell of the calls' rows. A plain line may use it.
  private var marksScroll: Bool { overflows && look != .mono && listWidth > 1 }

  init(
    trace: Stacktrace, width: Int, height room: Int? = nil,
    environment: EnvironmentValues
  ) {
    self.trace = trace
    self.environment = environment
    look = environment.stacktraceStyle.look
    self.width = max(width, 0)
    switch look {
    case .frames: placeFrames()
    case .mono: placeMono()
    case .split: placeSplit()
    }
    bottom = height
    viewport = listRows
    codeShown = isCodeUnderList ? codeRows : 0
    if let room, room < height {
      window(in: max(room, 0))
    }
  }

  /// The cells of the button that copies, its caps and its key counted, in every charset.
  static func copyWidth(in words: Wording.Stacktrace) -> Int {
    cellWidth(of: words.copy) + 5
  }

  /// The mark and type a card's edge is headed with.
  static func title(of error: StackError?, in environment: EnvironmentValues) -> String {
    let type = error?.type ?? ""
    return IconName.xmark.glyph(in: environment.charset).text + " "
      + (type.isEmpty ? environment.wording.stacktrace.error : type)
  }

  /// Fits the list into a view of `room` rows. The head stays, cut only where it would
  /// leave the list no row, and the list is scrolled no further than shows the cursor.
  /// The source under the list stays in sight: it takes rows from the list down to half of
  /// those under the head, is cut round its failed line, and goes where not even that line
  /// fits.
  private mutating func window(in room: Int) {
    // The row of the button under a plain trace.
    let under = look == .mono && !copyFitsHead ? 1 : 0
    bottom = room
    listTop = min(listTop, max(room - under - 1, 0))
    viewport = min(max(room - listTop - under, 0), listRows)
    if isCodeUnderList {
      shareRows(viewport: max(room - listTop, 0))
    }
    if under == 1 {
      copyRow = listTop + viewport
    } else if listTop == 0 || (look == .split && !copyFitsHead && head.count >= listTop) {
      copyRow = nil
    } else if let row = copyRow {
      copyRow = min(row, listTop - 1)
    }
    guard overflows else {
      return
    }
    first = state.scroll.offset
    if !state.wheeled, let place = state.cursorPlace {
      let top = top(of: place)
      // A call of more rows than are in sight shows its first.
      first = min(max(first, top + rows(of: place) - viewport), top)
    }
    first = max(min(first, listRows - viewport), 0)
  }

  /// Shares the `room` rows under the head between the list and the source under it. The
  /// list takes its rows by the longest excerpt, not by the chosen one as it wraps, so the
  /// rule stays where it is as another call is chosen. One long excerpt takes no more than
  /// half of them, and never leaves the list fewer than three.
  private mutating func shareRows(viewport room: Int) {
    let least = min(listRows, max(room / 2, 3))
    let shared = min(max(room - 1 - state.longestExcerpt, least), listRows, room)
    // The rule takes a row.
    let left = room - shared - 1
    guard left > 0 else {
      codeShown = 0
      return
    }
    viewport = shared
    codeShown = min(left, codeRows)
    codeFirst = firstCodeRow(showing: codeShown)
  }

  /// The row of the source to start on where `count` rows show: the first, or one far
  /// enough down that the failed line is the last in sight.
  private func firstCodeRow(showing count: Int) -> Int {
    guard let code, count < code.rowCount else {
      return 0
    }
    let rows = 0..<code.rowCount
    guard let failed = rows.first(where: { code.mark(onRow: $0) != nil }),
      let last = rows.last(where: { code.mark(onRow: $0) != nil })
    else {
      return 0
    }
    return min(max(last - count + 1, 0), failed, code.rowCount - count)
  }

  private mutating func placeFrames() {
    let error = trace.error
    let title = Self.title(of: error, in: environment)
    if cellWidth(of: title) > titleRoom, let type = error?.type, !type.isEmpty {
      head += inset(type, errorStyle(bold: true))
    }
    if let message = error?.message, !message.isEmpty {
      head += inset(message, roles[.primary])
    }
    let count = state.rows.count
    listTop = head.count + (head.isEmpty || count == 0 ? 0 : 1)
    listWidth = width
    listRows = count
    placeCodeUnderList()
    height = listTop + listRows + blockRows
  }

  /// Places the source of the chosen call under the list, where a call has any.
  private mutating func placeCodeUnderList() {
    guard state.longestExcerpt > 0, state.chosen != nil else {
      return
    }
    isCodeUnderList = true
    codeColumn = 2
    codeWidth = max(width - 3, 0)
    code = excerpt()
    if code == nil {
      placeNoSource(width: codeWidth)
    }
  }

  private mutating func placeNoSource(width: Int) {
    noSource = wrap(
      RowLine([RowRun(text: words.noSource, style: roles[.secondary])]), width: width)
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
    let kept = state.kept
    if kept.width == width, kept.list == state.list,
      kept.offsets.count == state.rows.count + 1
    {
      offsets = kept.offsets
    } else {
      offsets = [0]
      offsets.reserveCapacity(state.rows.count + 1)
      var total = 0
      for case .frame(let number, _) in state.rows {
        // A call that fits its row is measured once, when the list comes.
        if state.plainWidths[number] + 4 <= width {
          total += 1
        } else {
          total += plainLines(of: number).count
          wrapped += 1
        }
        offsets.append(total)
      }
    }
    listRows = offsets.last ?? 0
    copyFitsHead =
      head.count == 1 && head[0].width + 2 + Self.copyWidth(in: words) <= width
    copyRow = copyFitsHead ? 0 : listTop + listRows
    height = listTop + listRows + (copyFitsHead ? 0 : 1)
  }

  private mutating func placeSplit() {
    head = splitHead()
    copyFitsHead =
      head.count == 1 && head[0].width + 2 + Self.copyWidth(in: words) <= width
    copyRow = copyFitsHead ? 0 : head.count
    let top = head.count + (copyFitsHead ? 0 : 1)
    let count = state.rows.count
    listWidth = width
    guard count > 0 else {
      listTop = top
      height = top
      return
    }
    listTop = top + 1
    listRows = count
    guard isSideBySide else {
      placeCodeUnderList()
      height = listTop + count + blockRows
      return
    }
    listWidth = min(state.longestCall + 3, width * 2 / 5)
    codeColumn = listWidth + 4
    codeWidth = width - codeColumn
    code = excerpt()
    if code == nil {
      placeNoSource(width: codeWidth)
    }
    height = listTop + max(count, codeRows)
  }

  private func splitHead() -> [RowLine] {
    let type = trace.error?.type ?? ""
    let message = trace.error?.message ?? ""
    let mark = IconName.xmark.glyph(in: charset).text + " "
    let indent = cellWidth(of: "  ")
    var line = RowLine()
    line.append(type.isEmpty ? words.error : type, errorStyle(bold: true))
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
    // The one kept for this call keeps its rows where nothing changed.
    var placed =
      (state.kept.chosen == chosen ? state.kept.code : nil) ?? state.highlighted.code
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
    return TextRows(string).wrappedRows(in: max(width, 1)).map { range in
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

  /// The row of the list `place` starts on.
  private func top(of place: Int) -> Int {
    offsets.isEmpty ? place : offsets[place]
  }

  /// The place whose row is the list's `row`, and which of its rows that is; `nil` past
  /// the last call.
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
    return state.rows.indices.contains(row) ? (row, 0) : nil
  }

  /// The place in the state's rows of the call under `position`.
  func place(at position: TerminalPosition) -> Int? {
    guard position.column >= 0, position.column < listWidth,
      position.row >= listTop, position.row < listTop + viewport
    else {
      return nil
    }
    return call(at: position.row - listTop + first)?.place
  }

  /// Whether the first row of `place` is in sight.
  func shows(_ place: Int) -> Bool {
    (first..<(first + viewport)).contains(top(of: place))
  }

  /// The cells of the calls' row at `place`.
  func rect(of place: Int) -> Rect {
    Rect(
      column: 0, row: listTop + top(of: place) - first, columns: listWidth,
      rows: rows(of: place))
  }

  /// The cells a scroll view around the trace brings into sight for the cursor at
  /// `place`: its row, and the source of the chosen call where it stands beside it.
  func reveal(of place: Int) -> Rect {
    let row = rect(of: place)
    guard isSideBySide, place == state.chosenPlace, codeRows > 0 else {
      return row
    }
    let source = codeTop(in: 0..<bottom)
    let top = min(row.origin.row, source)
    let end = max(row.origin.row + row.size.rows, source + codeRows)
    return Rect(column: 0, row: top, columns: width, rows: end - top)
  }

  /// The row the source beside the calls starts on where the rows `visible` show: level
  /// with the chosen call, as far as the source then stays among them.
  private func codeTop(in visible: Range<Int>) -> Int {
    let call = state.chosenPlace.map { listTop + top(of: $0) - first } ?? listTop
    let last = min(bottom, visible.upperBound) - codeRows
    return max(min(call, last), listTop, visible.lowerBound)
  }

  // MARK: Drawing

  /// Draws the rows of `region` that are in sight, and answers how many calls that drew.
  @discardableResult
  func draw(in region: inout RenderRegion, isFocused: Bool) -> Int {
    guard let visible = region.visibleBounds else {
      return 0
    }
    let drawing = code.map { CodeDrawing(state: $0, environment: environment) }
    let list = listTop..<(listTop + viewport)
    let ruleRow = codeShown > 0 ? listTop + viewport : nil
    // The first row of the source on screen.
    let sourceTop = isSideBySide ? codeTop(in: visible.rowRange) : ruleRow.map { $0 + 1 }
    // Beside the calls the source has the rows under the head, however few of them a scroll
    // view around the trace shows.
    let codeFirst =
      isSideBySide ? firstCodeRow(showing: max(bottom - listTop, 0)) : self.codeFirst
    let sourceRows = isSideBySide ? codeRows - codeFirst : codeShown
    var drawn = 0
    for row in visible.rowRange {
      if row < min(head.count, listTop) {
        region.write(head[row], row: row)
      }
      if list.contains(row), let call = call(at: row - listTop + first) {
        let line = self.line(of: call.place, part: call.line, isFocused: isFocused)
        region.write(line, row: row)
        drawn += 1
      }
      if row == ruleRow {
        region.write(rule(), row: row, column: ruleInset)
      }
      if let sourceTop, row >= listTop,
        (sourceTop..<(sourceTop + sourceRows)).contains(row)
      {
        let index = row - sourceTop + codeFirst
        let line = drawing.map { source(index, of: $0) } ?? noSource[index]
        region.write(line, row: row, column: codeColumn)
      }
      if isSideBySide, !state.rows.isEmpty, row >= listTop, row < bottom {
        region.write(
          GlyphMark.rail.glyph(in: charset).text,
          at: TerminalPosition(column: listWidth + 2, row: row), style: roles[.border]
        )
      }
    }
    if marksScroll {
      drawScrollMark(
        in: &region, rows: visible.rowRange.clamped(to: list), isFocused: isFocused)
    }
    return drawn
  }

  /// The rule over the source, with the chosen call's function in the middle of it, as a
  /// ``Rule`` has its label.
  private func rule() -> RowLine {
    let room = max(width - 2 * ruleInset, 0)
    let hairline = GlyphMark.hairline.glyph(in: charset).text
    let border = roles[.border]
    var line = RowLine()
    guard let chosen = state.chosen, room > 4 else {
      line.append(String(repeating: hairline, count: room), border)
      return line
    }
    let name = Stacktrace.name(of: trace.frames[chosen], in: words)
    let label = RowLine([RowRun(text: name, style: roles[.secondary])])
      .truncated(to: room - 4, mark: charset.truncationMark)
    let left = (room - label.width - 2) / 2
    line.append(String(repeating: hairline, count: left), border)
    line.append(" ")
    line.append(label)
    line.append(" ")
    line.append(
      String(repeating: hairline, count: room - left - label.width - 2), border)
    return line
  }

  private func drawScrollMark(
    in region: inout RenderRegion, rows: Range<Int>, isFocused: Bool
  ) {
    let indicator = ScrollIndicator(
      axis: .vertical, contentExtent: listRows, viewportExtent: viewport,
      effectiveOffset: first)
    let thumb = indicator.thumb(track: viewport)
    for row in rows {
      let cell = indicator.cell(
        row - listTop, of: thumb, isFocused: isFocused,
        on: environment.defaultStyle.background, in: environment)
      region.write(
        cell.text, at: TerminalPosition(column: listWidth - 1, row: row),
        style: cell.style)
    }
  }

  /// Row `row` of the source, the failed line on its fill to the right edge. The fill
  /// takes the gutter whole and goes under the source, whose colours stay.
  private func source(_ row: Int, of drawing: CodeDrawing) -> RowLine {
    // A fill is drawn only where it can be mixed from the terminal's colours: without
    // colour it would reverse the line, and a colour of the palette would hide the
    // source's own. The bar and the number mark the line in both.
    let fill = roles.faint(.error)
    guard drawing.state.mark(onRow: row) != nil, case .rgb = fill.background else {
      return drawing.row(row)
    }
    let under = Style(background: fill.background)
    let number = fill.merging(Style(attributes: .bold))
    var line = RowLine()
    for (index, run) in drawing.gutter(row).runs.enumerated() {
      // The number, where the row has one, comes first.
      let isNumber = index == 0 && run.text.contains(where: \.isNumber)
      line.append(run.text, run.style.merging(isNumber ? number : fill))
    }
    for run in drawing.source(row).runs {
      line.append(run.text, run.style.merging(under))
    }
    return line.padded(to: width - codeColumn, style: roles[.syntaxPlain].merging(under))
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
          text: "\(mark.glyph(in: charset).text) \(words.libraryFrames(count))",
          style: roles[.secondary])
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
    return line.padded(to: listWidth - (marksScroll ? 1 : 0), style: fill)
  }

  /// The function and, at the right edge, the file and line of the call `number`.
  private func call(_ number: Int, indent: Int, isChosen: Bool) -> RowLine {
    let frame = trace.frames[number]
    let isOwn = frame.app != false
    let secondary = roles[.secondary]
    let name = isOwn ? roles[.primary] : secondary
    var line = RowLine()
    line.append(String(repeating: " ", count: indent))
    let function = Stacktrace.name(of: frame, in: words)
    let style = isChosen ? name.merging(Style(attributes: .bold)) : name
    // Two cells stand before the line, and one is left free after it.
    let room = listWidth - 2 - 1 - indent
    guard let file = frame.file, !file.isEmpty else {
      line.append(function, style)
      return line
    }
    let base = String(file.split(separator: "/").last ?? Substring(file))
    let number = frame.line.map { ":\($0)" } ?? ""
    // The line is never cut. Where the file and the function do not fit beside it, the
    // function keeps up to half of the rest and the file's name is shortened.
    let rest = max(room - 1 - cellWidth(of: number), 0)
    let functionRoom = max(
      rest - cellWidth(of: base), min(cellWidth(of: function), rest / 2), 1)
    let shown = RowLine([RowRun(text: function, style: style)])
      .truncated(to: functionRoom, mark: charset.truncationMark)
    line.append(shown)
    let pathRoom = max(rest - shown.width, 0)
    let path =
      cellWidth(of: file) <= pathRoom
      ? RowLine([RowRun(text: file, style: secondary)])
      : RowLine([RowRun(text: base, style: secondary)])
        .truncated(to: pathRoom, mark: charset.truncationMark, cut: .start)
    let used = shown.width + path.width + cellWidth(of: number)
    line.append(String(repeating: " ", count: max(room - used, 1)))
    line.append(path)
    line.append(
      number, isOwn ? roles[.primary].merging(Style(attributes: .bold)) : secondary)
    return line
  }

  /// The call `number` as the plain look writes it, on as many rows as the width needs.
  private func plainLines(of number: Int) -> [RowLine] {
    let frame = trace.frames[number]
    let style = roles[frame.app == false ? .secondary : .primary]
    let room = max(width - 4, 1)
    let function = words.call(Stacktrace.name(of: frame, in: words))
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
      trace.viewState.longestCall + 3,
      cellWidth(of: trace.viewState.title) + 2
        + StacktraceLayout.copyWidth(in: environment.wording.stacktrace))
    let columns = proposal.width ?? natural
    let layout = StacktraceLayout(trace: trace, width: columns, environment: environment)
    return TerminalSize(
      columns: columns, rows: min(layout.height, proposal.height ?? .max))
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    StacktraceLayout(
      trace: trace, width: region.bounds.size.columns, height: region.bounds.size.rows,
      environment: environment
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
      trace: trace, width: bounds.size.columns, height: bounds.size.rows,
      environment: environment)
    let button = subviews[1].sizeThatFits(ProposedSize(width: nil, height: nil))
    let column = layout.copyFitsHead ? max(bounds.size.columns - button.columns, 0) : 0
    // A view with no row for the button has it past its last one, where nothing shows.
    let row = layout.copyRow ?? bounds.size.rows
    subviews[1].place(
      at: TerminalPosition(
        column: bounds.origin.column + column, row: bounds.origin.row + row),
      proposal: ProposedSize(width: button.columns, height: button.rows))
  }
}
