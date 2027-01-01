@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput

/// How a step of each status is drawn: its mark, and the looks of the mark and the text.
struct ChecklistStepLook: Equatable, Sendable {
  /// A word that is never struck, after the text of a step whose mark does not say it all.
  enum Word {
    case cancelled
    case failed
  }

  var mark: String
  var asciiMark: String
  var markRole: StyleRole
  var textRole: StyleRole
  var isBold = false
  var isStruck = false
  var word: Word?

  /// A status a program left out reads as pending.
  init(_ status: WorkStatus?) {
    switch status {
    case .running:
      (mark, asciiMark, markRole, textRole, isBold) = (
        "◐", "[>]", .accent, .primary, true
      )
    case .ask:
      (mark, asciiMark, markRole, textRole) = ("⚠", "[?]", .warning, .primary)
    case .failed:
      (mark, asciiMark, markRole, textRole) = ("✘", "[!]", .error, .primary)
      word = .failed
    case .done:
      (mark, asciiMark, markRole, textRole, isStruck) =
        ("✔", "[x]", .success, .secondary, true)
    case .cancelled:
      (mark, asciiMark, markRole, textRole, isStruck) =
        ("⊘", "[-]", .secondary, .secondary, true)
      word = .cancelled
    case .pending, nil:
      (mark, asciiMark, markRole, textRole) = ("○", "[ ]", .secondary, .primary)
    }
  }

  func mark(in charset: Charset) -> String {
    charset == .ascii ? asciiMark : mark
  }
}

/// What a press on a checklist acts on.
enum ChecklistTarget: Equatable, Sendable {
  case capsule
  /// The row of the phase at this place in the list.
  case phase(Int)
  /// The popover away from its phase rows, which takes a press and does nothing.
  case popover
  case reminder
}

/// One row of a checklist as drawn.
struct ChecklistRow: Equatable, Sendable {
  var line: RowLine
  /// What a press on the row acts on; `nil` for a row that only reports: the rows of a step
  /// and of its note.
  var target: ChecklistTarget?
  /// The step that starts on this row.
  var step: ChecklistControlStep?
  /// Whether the row stands at the right end, where only its own cells take a press.
  var isTrailing = false

  /// The column the row starts at, in a checklist `columns` wide.
  func column(in columns: Int) -> Int {
    isTrailing ? max(columns - line.width, 0) : 0
  }
}

extension Collection<ChecklistRow> {
  /// The parts among these rows, which start at the cell `origin` of a view and are
  /// `columns` wide: one for each phase row, capsule and reminder row in sight, and one,
  /// which takes no press, for each step that starts in sight.
  func parts(
    of phases: [ChecklistControlPhase], state: ChecklistState, columns: Int,
    origin: TerminalPosition = TerminalPosition(column: 0, row: 0), charset: Charset,
    wording: Wording
  ) -> [DescribedPart] {
    var parts: [DescribedPart] = []
    var last: ChecklistTarget?
    var isInStep = false
    func grow() {
      let rect = parts[parts.count - 1].rect
      parts[parts.count - 1].rect = Rect(
        column: rect.origin.column, row: rect.origin.row, columns: rect.size.columns,
        rows: rect.size.rows + 1)
    }
    for (row, content) in enumerated() {
      let target = content.target
      if target == last, target != nil {
        grow()
        continue
      }
      last = target
      if let step = content.step {
        isInStep = true
        parts.append(
          step.part(
            rect: Rect(
              column: origin.column, row: origin.row + row, columns: columns, rows: 1),
            charset: charset, wording: wording))
        continue
      }
      if target == nil {
        if isInStep {
          grow()
        }
        continue
      }
      isInStep = false
      let role: String
      let label: String
      var props: [String: DescriptionValue] = [:]
      switch target {
      case nil, .popover: continue
      case .capsule:
        (role, label) = ("checklistCapsule", wording.checklist.capsule)
      case .phase(let place):
        (role, label) = (
          "checklistPhase",
          phases[place].title?.drawnText(in: charset, wording: wording)
            ?? phases[place].id
        )
        props = ["folded": .bool(state.isFolded(place)), "index": .integer(place)]
      case .reminder:
        (role, label) = ("checklistReminder", wording.checklist.reminder)
      }
      let column = content.column(in: columns)
      parts.append(
        DescribedPart(
          role: role, label: label,
          rect: Rect(
            column: origin.column + column, row: origin.row + row,
            columns: content.isTrailing ? content.line.width : columns, rows: 1),
          props: props))
    }
    return parts
  }
}

extension ChecklistControlStep {
  /// The step as a part at `rect`, labelled with its text and the word of its status.
  fileprivate func part(
    rect: Rect, charset: Charset, wording: Wording
  ) -> DescribedPart {
    let words = text.drawnText(in: charset, wording: wording)
    let label =
      switch ChecklistStepLook(status).word {
      case .cancelled: wording.checklist.cancelledStep(words)
      case .failed: wording.checklist.failedStep(words)
      case nil: words
      }
    return DescribedPart(
      role: "checklistStep", label: label, rect: rect,
      props: ["status": (status ?? .pending).descriptionValue], press: .nowhere)
  }
}

/// The rows of a checklist at a width.
struct ChecklistLayout {
  /// The rows one phase or one step takes in the full list. A step's are counted, and
  /// laid out only when asked for.
  private enum Block {
    case phase(Int, [ChecklistRow])
    case step(ChecklistControlStep, indent: Int, height: Int)

    var height: Int {
      switch self {
      case .phase(_, let rows): rows.count
      case .step(_, _, let height): height
      }
    }
  }

  var phases: [ChecklistControlPhase]
  var note: Spans?
  var state: ChecklistState
  var environment: EnvironmentValues
  /// Whether the phase the cursor is on, or the count of a reminder, shows the focus.
  var showsFocus: Bool

  private var charset: Charset {
    environment.charset
  }

  /// The rows the checklist takes in its own place.
  func rows(columns: Int) -> [ChecklistRow] {
    switch state.mode {
    case .full: listRows(columns: columns)
    case .hud where state.count.total == 0: []
    case .hud:
      [ChecklistRow(line: capsule(columns: columns), target: .capsule, isTrailing: true)]
    case .reminder: reminderRows(columns: columns)
    }
  }

  /// The rows of ``rows(columns:)`` that fall in `window`. A full list lays out no other.
  func rows(columns: Int, in window: Range<Int>) -> [ChecklistRow] {
    switch state.mode {
    case .full: listRows(columns: columns, in: window)
    case .hud, .reminder:
      Array(rows(columns: columns).dropFirst(window.lowerBound).prefix(window.count))
    }
  }

  /// How many rows ``rows(columns:)`` has.
  func height(columns: Int) -> Int {
    guard state.mode == .full else {
      return rows(columns: columns).count
    }
    var height = 0
    forEachBlock(columns: columns) { top, block in
      height = top + block.height
      return true
    }
    return height
  }

  // MARK: Styles

  private func style(_ role: StyleRole, bold: Bool = false, struck: Bool = false) -> Style
  {
    var style = environment.styleRoles[environment.isEnabled ? role : .disabled]
    if bold {
      style.attributes.insert(.bold)
    }
    if struck {
      style.attributes.insert(.strikethrough)
    }
    return style
  }

  /// `line`, filled across `columns` as the current row of a view with the focus is.
  private func current(_ line: RowLine, columns: Int) -> RowLine {
    line.filled(
      environment.styleRoles.currentRowFill(isFocused: true), from: 0, to: columns)
  }

  // MARK: Text

  /// `spans` wrapped into rows of at most `columns` cells, each span's own look over
  /// `base`.
  private func wrapped(_ spans: Spans, in base: Style, columns: Int) -> [RowLine] {
    let drawn = spans.runs.drawnAsText(in: charset, wording: environment.wording)
    let text = TextRows(drawn)
    let content = drawn.map(\.content).joined()
    var cells: [(index: String.Index, cell: RowCell)] = []
    var span = 0
    var scalars = drawn.first?.content.unicodeScalars.count ?? 0
    var index = content.startIndex
    while index < content.endIndex {
      while scalars <= 0, span + 1 < drawn.count {
        span += 1
        scalars += drawn[span].content.unicodeScalars.count
      }
      let character = content[index]
      let style =
        environment.isEnabled
        ? base.merging(drawn[span].resolvedStyle(in: environment.styleRoles)) : base
      cells.append((index, RowCell(character: character, style: style)))
      scalars -= character.unicodeScalars.count
      content.formIndex(after: &index)
    }
    var next = 0
    return text.wrappedRows(in: max(columns, 1)).map { range in
      while next < cells.count, cells[next].index < range.lowerBound {
        next += 1
      }
      var row: [RowCell] = []
      while next < cells.count, cells[next].index < range.upperBound {
        row.append(cells[next].cell)
        next += 1
      }
      return RowLine(cells: row)
    }
  }

  private func blank(_ columns: Int) -> RowLine {
    RowLine([RowRun(text: String(repeating: " ", count: columns), style: Style())])
  }

  // MARK: Full list

  /// The phases and their steps from the top, each with its first row, until `visit`
  /// answers `false`; nothing for a list without a step.
  private func forEachBlock(columns: Int, _ visit: (Int, Block) -> Bool) {
    guard phases.contains(where: { !$0.items.isEmpty }) else {
      return
    }
    let isPlain = state.isPlain
    let indent = isPlain ? 0 : 2
    let charset = charset
    var row = 0
    for (place, phase) in phases.enumerated() {
      if !isPlain {
        let head = Block.phase(place, phaseRows(place, columns: columns))
        guard visit(row, head) else {
          return
        }
        row += head.height
        if state.isFolded(place) {
          continue
        }
      }
      for item in phase.items {
        let height = stepHeight(item, indent: indent, columns: columns, charset: charset)
        guard visit(row, .step(item, indent: indent, height: height)) else {
          return
        }
        row += height
      }
    }
  }

  /// The phases and their steps, those of their rows that fall in `window`.
  func listRows(columns: Int, in window: Range<Int> = 0..<Int.max) -> [ChecklistRow] {
    var rows: [ChecklistRow] = []
    forEachBlock(columns: columns) { top, block in
      guard top < window.upperBound else {
        return false
      }
      guard top + block.height > window.lowerBound else {
        return true
      }
      let made =
        switch block {
        case .phase(_, let rows): rows
        case .step(let item, let indent, _):
          stepRows(item, indent: indent, columns: columns)
        }
      rows += made.dropFirst(max(window.lowerBound - top, 0))
        .prefix(window.upperBound - max(top, window.lowerBound))
      return true
    }
    return rows
  }

  /// The rows of the phase at `place` in the full list, its count with them.
  func headRows(ofPhase place: Int, columns: Int) -> Range<Int> {
    var head = 0..<0
    forEachBlock(columns: columns) { top, block in
      guard case .phase(place, let rows) = block else {
        return true
      }
      head = top..<top + rows.count
      return false
    }
    return head
  }

  private func phaseRows(_ place: Int, columns: Int) -> [ChecklistRow] {
    let isFocused = showsFocus && state.cursorPlace == place
    let disclosure: GlyphMark =
      state.isFolded(place) ? .disclosureCollapsed : .disclosureExpanded
    var count = RowLine()
    if let finished = state.count(ofPhase: place) {
      if finished.finished == finished.total {
        count.append(ChecklistStepLook(.done).mark(in: charset), style(.success))
        count.append(" ")
      }
      count.append("\(finished.finished)/\(finished.total)", style(.secondary))
    }
    let room = columns - 2
    var lines =
      phases[place].title.map { title in
        wrapped(title, in: style(.primary, bold: true), columns: room)
      } ?? []
    if count.width > 0 {
      if let last = lines.last, last.width + 2 + count.width <= room {
        lines[lines.count - 1].append("  ")
        lines[lines.count - 1].append(count)
      } else {
        lines.append(count)
      }
    }
    if lines.isEmpty {
      lines = [RowLine()]
    }
    return lines.enumerated().map { index, text in
      var line = RowLine()
      if index == 0 {
        line.append(disclosure.glyph(in: charset).text, style(.secondary))
        line.append(" ")
      } else {
        line.append(blank(2))
      }
      line.append(text)
      return ChecklistRow(
        line: isFocused ? current(line, columns: columns) : line, target: .phase(place))
    }
  }

  /// The word after the text of a step whose mark does not say it all.
  private func word(_ kind: ChecklistStepLook.Word) -> String {
    let words = environment.wording.checklist
    return kind == .failed ? words.failed : words.cancelled
  }

  /// How many rows ``stepRows(_:indent:columns:)`` makes. A step whose text, word and
  /// note each fit a row is counted without being laid out.
  private func stepHeight(
    _ item: ChecklistControlStep, indent: Int, columns: Int, charset: Charset
  ) -> Int {
    let look = ChecklistStepLook(item.status)
    let room = columns - indent - cellWidth(of: look.mark(in: charset)) - 1
    if let width = item.text.plainCells, width <= room,
      item.note.map({ ($0.plainCells ?? .max) <= room }) ?? true,
      look.word.map({ width + 2 + cellWidth(of: word($0)) <= room }) ?? true
    {
      return item.note == nil ? 1 : 2
    }
    return stepRows(item, indent: indent, columns: columns).count
  }

  private func stepRows(
    _ item: ChecklistControlStep, indent: Int, columns: Int
  ) -> [ChecklistRow] {
    let look = ChecklistStepLook(item.status)
    let mark = look.mark(in: charset)
    let textColumn = indent + cellWidth(of: mark) + 1
    let room = columns - textColumn
    var text = wrapped(
      item.text, in: style(look.textRole, bold: look.isBold, struck: look.isStruck),
      columns: room)
    if let kind = look.word {
      let word = word(kind)
      let role: StyleRole = kind == .failed ? .error : .secondary
      // Two blanks after the last word, or the whole word on the row below.
      if let last = text.last, last.width + 2 + cellWidth(of: word) <= room {
        text[text.count - 1].append("  ")
        text[text.count - 1].append(word, style(role))
      } else {
        text += wrapped(Spans([TextSpan(word)]), in: style(role), columns: room)
      }
    }
    var rows = (text.isEmpty ? [RowLine()] : text).enumerated().map { index, text in
      var line = RowLine()
      if index == 0 {
        line.append(blank(indent))
        line.append(mark, style(look.markRole))
        line.append(" ")
      } else {
        line.append(blank(textColumn))
      }
      line.append(text)
      return ChecklistRow(line: line, step: index == 0 ? item : nil)
    }
    if let note = item.note {
      let role: StyleRole =
        switch item.status {
        case .ask: .warning
        case .failed: .error
        default: .secondary
        }
      for text in wrapped(note, in: style(role), columns: room) {
        var line = blank(textColumn)
        line.append(text)
        rows.append(ChecklistRow(line: line))
      }
    }
    return rows
  }

  // MARK: Reminder

  /// How many steps are open and, once disclosed, those steps; nothing when none is.
  private func reminderRows(columns: Int) -> [ChecklistRow] {
    let open = state.openSteps
    guard !open.isEmpty else {
      return []
    }
    let disclosure: GlyphMark =
      state.isReminderOpen ? .disclosureExpanded : .disclosureCollapsed
    let mark = IconName.warning.glyph(in: charset).text
    let column = 2 + cellWidth(of: mark) + 1
    let room = columns - column
    let words = environment.wording.checklist.stepsOpen(open.count)
    var lines = wrapped(
      Spans([TextSpan(words)]), in: style(.primary, bold: true), columns: room)
    if let note {
      let noteLines = wrapped(note, in: style(.secondary), columns: room)
      if lines.count == 1, noteLines.count == 1,
        lines[0].width + 2 + noteLines[0].width <= room
      {
        lines[0].append("  ")
        lines[0].append(noteLines[0])
      } else {
        lines += noteLines
      }
    }
    var rows = lines.enumerated().map { index, text in
      var line = RowLine()
      if index == 0 {
        line.append(disclosure.glyph(in: charset).text, style(.secondary))
        line.append(" ")
        line.append(mark, style(.warning))
        line.append(" ")
      } else {
        line.append(blank(column))
      }
      line.append(text)
      return ChecklistRow(
        line: showsFocus ? current(line, columns: columns) : line, target: .reminder)
    }
    if state.isReminderOpen {
      for item in open {
        rows += stepRows(item, indent: column, columns: columns)
      }
    }
    return rows
  }

  // MARK: Capsule

  /// The current step and the count of all, between the caps of a raised fill, cut to
  /// `columns`. Where there is no fill to end, square brackets stand for the caps. With the
  /// focus the whole capsule is one solid chip.
  private func capsule(columns: Int) -> RowLine {
    let count = state.count
    var caps = CapShape.capsule.caps(in: charset)
    let chip = showsFocus ? environment.styleRoles.solid(.focus) : nil
    let fill = chip ?? (caps.inFill ? environment.styleRoles[.surface] : Style())
    /// `look` on the capsule's fill; the chip has one look for all it holds.
    func filled(_ look: Style) -> Style {
      chip ?? fill.merging(look)
    }
    var capStyle = style(chip == nil ? .primary : .focus)
    if caps.inFill {
      if let painted = fill.chipCaps {
        capStyle = painted
      } else {
        caps = CapShape.capsule.caps(in: .ascii)
      }
    }
    let step = state.currentStep
    let look = ChecklistStepLook(step.map(\.status) ?? .done)
    let mark = RowRun(text: look.mark(in: charset), style: style(look.markRole))
    var words =
      step.map { $0.text.drawnText(in: charset, wording: environment.wording) }
      ?? environment.wording.checklist.allDone
    let tally = "\(count.finished)/\(count.total)"
    let markCells = cellWidth(of: mark.text) + 1
    let tallyCells = tally.count + 2
    let room =
      columns - cellWidth(of: caps.leading) - cellWidth(of: caps.trailing) - markCells
      - tallyCells
    if cellWidth(of: words) > room {
      words = CellText.cut(words, to: max(room, 0), mark: charset.cutMark)
    }
    var line = RowLine()
    line.append(caps.leading, capStyle.ending(.openingBracket))
    line.append(mark.text, filled(mark.style))
    line.append(" ", fill)
    line.append(words, filled(style(.primary)))
    line.append("  ", fill)
    line.append(tally, filled(style(.secondary)))
    // A place too narrow for the count cuts into it and keeps the closing cap.
    line = line.cropped(to: max(columns - cellWidth(of: caps.trailing), 0))
    line.append(caps.trailing, capStyle.ending(.closingBracket))
    return line.cropped(to: columns)
  }
}

/// Writes `line` from `column` of `row`, its blank cells in no style unless the style shows
/// on a blank.
private func write(
  _ line: RowLine, column: Int, row: Int, in region: inout RenderRegion
) {
  var column = column
  for run in line.runs {
    let style = run.style
    let showsOnBlank =
      style.background != .default || style.underlineStyle != .none
      || style.attributes.contains(.strikethrough) || style.attributes.contains(.reverse)
    let pieces =
      showsOnBlank
      ? [Substring(run.text)]
      : run.text.split(separator: " ", omittingEmptySubsequences: false)
    for (index, piece) in pieces.enumerated() {
      if index > 0 {
        region.write(" ", at: TerminalPosition(column: column, row: row), style: Style())
        column += 1
      }
      let text = String(piece)
      region.write(text, at: TerminalPosition(column: column, row: row), style: style)
      column += cellWidth(of: text)
    }
  }
}

extension Spans {
  /// The cells the spans take on one row where every span is drawn as it is written, in
  /// printable ASCII; `nil` where only laying them out tells.
  fileprivate var plainCells: Int? {
    var cells = 0
    for run in runs {
      guard run.form == nil, run.content.utf8.allSatisfy({ (0x20..<0x7F).contains($0) })
      else {
        return nil
      }
      cells += run.content.utf8.count
    }
    return cells
  }
}

/// A checklist in its own place.
struct ChecklistLeaf: Equatable, LeafView {
  var phases: [ChecklistControlPhase]
  var note: Spans?
  var state: ChecklistState

  private func layout(
    _ environment: EnvironmentValues, showsFocus: Bool
  ) -> ChecklistLayout {
    ChecklistLayout(
      phases: phases, note: note, state: state, environment: environment,
      showsFocus: showsFocus)
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    // The focus moves nothing, and its fill would make a row as wide as it is offered.
    let layout = layout(environment, showsFocus: false)
    // What is taller than the height offered is cut, so it draws over nothing below.
    func height(_ rows: Int) -> Int {
      min(rows, proposal.height ?? rows)
    }
    if let columns = proposal.width {
      return TerminalSize(columns: columns, rows: height(layout.height(columns: columns)))
    }
    let rows = layout.rows(columns: 1_000)
    return TerminalSize(
      columns: rows.map(\.line.width).max() ?? 0, rows: height(rows.count))
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let size = region.bounds.size
    guard let seen = region.visibleBounds else {
      return
    }
    let window = seen.origin.row..<min(seen.origin.row + seen.size.rows, size.rows)
    let rows = layout(
      environment, showsFocus: environment.isFocused && environment.isEnabled
    ).rows(columns: size.columns, in: window)
    for (row, content) in zip(window, rows) {
      write(content.line, column: content.column(in: size.columns), row: row, in: &region)
    }
  }
}

/// The ring and the whole list in it that stand above a capsule.
struct ChecklistPopoverLayout {
  /// The cells the popover takes where the surface has them.
  static let columns = 40

  /// The cells the ring and its padding take across.
  static let chrome = 4

  var rows: [ChecklistRow]
  /// The rows in sight.
  var visible: Int
  /// The row first in sight.
  var offset: Int

  /// The list of `layout` in a popover of `size`, scrolled to `scroll`.
  init(_ layout: ChecklistLayout, size: TerminalSize, scroll: ListScroll) {
    rows = layout.listRows(columns: size.columns - Self.chrome)
    visible = max(size.rows - 2, 0)
    offset = scroll.clamped(count: rows.count, visible: visible).offset
  }

  /// Whether the arrow toward `step`, `1` down and `-1` up, from the phase at `cursor`
  /// scrolls a row instead of moving to the next phase: where there is no phase that way,
  /// or its row is so far that moving to it would pass over rows unseen.
  func scrolls(toward step: Int, from cursor: Int?) -> Bool {
    let next = cursor.map { ChecklistTarget.phase($0 + step) }
    if step > 0 {
      guard offset + visible < rows.count else {
        return false
      }
      let line = next.flatMap { next in rows.lastIndex { $0.target == next } }
      return line.map { $0 >= offset + 2 * visible } ?? true
    }
    guard offset > 0 else {
      return false
    }
    let line = next.flatMap { next in rows.firstIndex { $0.target == next } }
    return line.map { $0 < offset - visible } ?? true
  }

  /// The rows of `step`, its text and its note.
  func lines(of step: ChecklistControlStep) -> Range<Int>? {
    guard let first = rows.firstIndex(where: { $0.step == step }) else {
      return nil
    }
    let rest = rows[(first + 1)...]
    return first..<(rest.firstIndex { $0.step != nil || $0.target != nil } ?? rows.count)
  }
}

extension ChecklistRow: RowRingLine {
  /// A phase's rows are those the ring keeps in sight for the cursor.
  var rowID: String? {
    guard case .phase(let place)? = target else {
      return nil
    }
    return String(place)
  }

  var isEnabled: Bool { true }

  var isFirst: Bool { true }
}

/// The drawing of a ``ChecklistPopover``.
struct ChecklistPopoverLeaf: Equatable, LeafView {
  var phases: [ChecklistControlPhase]
  var state: ChecklistState
  var scroll: ListScroll

  private func layout(_ environment: EnvironmentValues) -> ChecklistLayout {
    ChecklistLayout(
      phases: phases, note: nil, state: state, environment: environment,
      showsFocus: true)
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    let columns = min(
      proposal.width ?? ChecklistPopoverLayout.columns, ChecklistPopoverLayout.columns)
    let rows =
      layout(environment).listRows(columns: columns - ChecklistPopoverLayout.chrome).count
      + 2
    return TerminalSize(columns: columns, rows: min(rows, proposal.height ?? rows))
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let size = region.bounds.size
    guard size.columns >= ChecklistPopoverLayout.chrome, size.rows >= 2 else {
      return
    }
    let popover = ChecklistPopoverLayout(layout(environment), size: size, scroll: scroll)
    let glyphs = BorderStyle.rounded.glyphs(in: environment.charset)
    let border = environment.styleRoles[.border]
    let rule = String(repeating: String(glyphs.horizontal), count: size.columns - 2)
    // The layer covers what its cells draw over, so every one is drawn.
    let blank = String(repeating: " ", count: size.columns - 2)
    region.write(
      String(glyphs.topLeading) + rule + String(glyphs.topTrailing),
      at: TerminalPosition(column: 0, row: 0), style: border)
    for row in 1..<size.rows - 1 {
      for column in [0, size.columns - 1] {
        region.write(
          String(glyphs.vertical), at: TerminalPosition(column: column, row: row),
          style: border)
      }
      region.write(blank, at: TerminalPosition(column: 1, row: row), style: Style())
    }
    region.write(
      String(glyphs.bottomLeading) + rule + String(glyphs.bottomTrailing),
      at: TerminalPosition(column: 0, row: size.rows - 1), style: border)
    let hint =
      " \(environment.wording.keys.escape) \(environment.wording.legend.close) "
    let hintColumns = cellWidth(of: hint)
    // A cell of the border stays on each side of it.
    if hintColumns + 4 <= size.columns {
      region.write(
        hint,
        at: TerminalPosition(column: size.columns - 2 - hintColumns, row: size.rows - 1),
        style: environment.styleRoles[.secondary])
    }
    let shown = popover.rows.dropFirst(popover.offset).prefix(popover.visible)
    for (row, content) in shown.enumerated() {
      write(content.line, column: 2, row: row + 1, in: &region)
    }
    if popover.rows.count > popover.visible, popover.visible > 0 {
      let thumb = ScrollThumb(
        track: popover.visible, content: popover.rows.count, viewport: popover.visible,
        offset: popover.offset)
      for line in thumb.start..<thumb.start + thumb.length {
        region.write(
          environment.charset == .ascii ? "#" : "█",
          at: TerminalPosition(column: size.columns - 1, row: line + 1), style: border)
      }
    }
  }
}

/// Where a capsule's popover is scrolled to.
struct ChecklistPopoverState: Equatable, Sendable {
  var ring = RowRing.Position()
  /// The rows a page key scrolls, `0` while every row is in sight.
  var page = 0
  /// Whether the current step has been brought into view since the popover opened.
  var isPlaced = false
}

/// The layer of a capsule: the whole list in a ring, which scrolls when it has more rows
/// than fit. It stands beside the checklist, which holds the focus and the state while it
/// is up. The popover takes an arrow or a page key that scrolls it, and hands the rest of
/// what it is sent to the checklist.
struct ChecklistPopover: DescribedView, StatefulView, SizeAwareView {
  var phases: [ChecklistControlPhase]
  var state: ChecklistState
  var wording: Wording

  var viewState = ChecklistPopoverState()
  var laidOut: LaidOutGeometry?

  var viewDescription: ViewDescription {
    ViewDescription(role: "checklistPopover")
  }

  var bodyReadsLaidOutSize: Bool { true }

  var pointerInterest: PointerInterest {
    [.presses, .wheel]
  }

  var declaredKeys: [KeyDeclaration] {
    var keys = [(KeyCode.up, ChecklistEvent.up), (.down, .down)].flatMap { code, event in
      RowKeys.declarations(
        code, label: wording.legend.move, event: event.described, priority: 530)
    }
    keys += RowRing.pageKeys(viewState.page, wording: wording)
    return keys
  }

  var body: some View {
    ChecklistPopoverLeaf(phases: phases, state: state, scroll: viewState.ring.scroll)
  }

  private func layout(
    _ environment: EnvironmentValues, size: TerminalSize, scroll: ListScroll
  ) -> ChecklistPopoverLayout {
    ChecklistPopoverLayout(
      ChecklistLayout(
        phases: phases, note: nil, state: state, environment: environment,
        showsFocus: true),
      size: size, scroll: scroll)
  }

  /// The phase with the cursor stays in sight, moved the least distance after a key acts on
  /// it, and the popover opens with the current step in sight.
  func reconcile(_ position: inout ChecklistPopoverState, isFocused: Bool) {
    guard let laidOut else {
      return
    }
    let popover = layout(
      laidOut.environment, size: laidOut.size, scroll: position.ring.scroll)
    let visible = popover.visible
    guard visible > 0 else {
      return
    }
    let count = popover.rows.count
    position.page = count > visible ? visible : 0
    position.ring.reconcile(
      popover.rows, cursor: state.cursorPlace.map(String.init), keyMoves: state.keyMoves,
      visible: visible)
    guard !position.isPlaced else {
      return
    }
    position.isPlaced = true
    if let step = state.currentStep, let lines = popover.lines(of: step) {
      // The step's first row, where it is taller than the popover.
      position.ring.scroll =
        position.ring.scroll
        .revealing(lines.upperBound - 1, count: count, visible: visible)
        .revealing(lines.lowerBound, count: count, visible: visible)
    }
  }

  func receive(
    _ event: DescribedEvent, state position: inout ChecklistPopoverState
  ) -> EventDisposition {
    guard let laidOut else {
      return .ignored
    }
    let popover = layout(
      laidOut.environment, size: laidOut.size, scroll: position.ring.scroll)
    let rows: Int
    switch (event.name, event.value) {
    case ("page", .integer(let page)?):
      rows = page
    case ("scroll", .integer(let notch)?):
      rows = notch
    case ("down", nil) where popover.scrolls(toward: 1, from: state.cursorPlace):
      rows = 1
    case ("up", nil) where popover.scrolls(toward: -1, from: state.cursorPlace):
      rows = -1
    default:
      return .ignored
    }
    // A notch at an end is taken too, so that it never scrolls what is behind.
    position.ring.scroll = position.ring.scroll.scrolled(
      by: rows, count: popover.rows.count, visible: popover.visible)
    return .handled
  }

  func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart] {
    var environment = EnvironmentValues()
    environment.charset = charset
    environment.wording = wording
    let popover = layout(environment, size: size, scroll: viewState.ring.scroll)
    return popover.rows.dropFirst(popover.offset).prefix(popover.visible).parts(
      of: phases, state: state, columns: size.columns - ChecklistPopoverLayout.chrome,
      origin: TerminalPosition(column: 2, row: 1), charset: charset, wording: wording)
  }

  private func target(at pointer: PointerEvent) -> ChecklistTarget {
    let popover = layout(
      pointer.environment, size: pointer.size, scroll: viewState.ring.scroll)
    let line = pointer.position.row - 1
    let column = pointer.position.column
    let row = line + popover.offset
    guard (0..<popover.visible).contains(line), popover.rows.indices.contains(row),
      (1..<pointer.size.columns - 1).contains(column)
    else {
      return .popover
    }
    return popover.rows[row].target ?? .popover
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    switch pointer.kind {
    case .press(.left):
      return ChecklistEvent.press(target(at: pointer)).described
    case .release(.left), .release(nil):
      let target = target(at: pointer)
      guard pointer.isOnPressedView,
        pointer.pressEvent == ChecklistEvent.press(target).described
      else {
        return nil
      }
      return ChecklistEvent.pick(target).described
    case .scroll:
      let popover = layout(
        pointer.environment, size: pointer.size, scroll: viewState.ring.scroll)
      return RowRing.describedEvent(for: pointer, popover.rows, at: viewState.ring.scroll)
    default:
      return nil
    }
  }
}

/// What a key or the pointer asks of a checklist.
enum ChecklistEvent: Equatable, Sendable {
  /// A press is beside the popover, ahead of the press itself.
  case beside
  /// The popover asks to close.
  case close
  /// A press beside the capsule and its popover.
  case dismiss
  case down
  case escape
  case fold
  /// The pointer came up on what it went down on.
  case pick(ChecklistTarget)
  /// `Enter` or `Space`: a pick of what has the cursor, which the event names by naming
  /// nothing.
  case pickCursor
  case press(ChecklistTarget)
  case tab
  case unfold
  case up

  var described: DescribedEvent {
    switch self {
    case .beside: DescribedEvent(name: "beside")
    case .close: DescribedEvent(name: "close")
    case .dismiss: DescribedEvent(name: "dismiss")
    case .down: DescribedEvent(name: "down")
    case .escape: DescribedEvent(name: "escape")
    case .fold: DescribedEvent(name: "fold")
    case .pick(let target): DescribedEvent(name: "pick", value: Self.value(of: target))
    case .press(let target): DescribedEvent(name: "press", value: Self.value(of: target))
    case .tab: DescribedEvent(name: "tab")
    case .pickCursor: DescribedEvent(name: "pick")
    case .unfold: DescribedEvent(name: "unfold")
    case .up: DescribedEvent(name: "up")
    }
  }

  init?(_ event: DescribedEvent) {
    switch (event.name, event.value) {
    case ("beside", nil): self = .beside
    case ("close", nil): self = .close
    case ("dismiss", nil): self = .dismiss
    case ("down", nil): self = .down
    case ("escape", nil): self = .escape
    case ("fold", nil): self = .fold
    case ("pick", let value?):
      guard let target = Self.target(of: value) else {
        return nil
      }
      self = .pick(target)
    case ("press", let value?):
      guard let target = Self.target(of: value) else {
        return nil
      }
      self = .press(target)
    case ("tab", nil): self = .tab
    case ("pick", nil): self = .pickCursor
    case ("unfold", nil): self = .unfold
    case ("up", nil): self = .up
    default: return nil
    }
  }

  private static func value(of target: ChecklistTarget) -> DescriptionValue {
    switch target {
    case .capsule: .string("capsule")
    case .phase(let place): .integer(place)
    case .popover: .string("popover")
    case .reminder: .string("reminder")
    }
  }

  private static func target(of value: DescriptionValue) -> ChecklistTarget? {
    switch value {
    case .integer(let place): .phase(place)
    case .string("capsule"): .capsule
    case .string("popover"): .popover
    case .string("reminder"): .reminder
    default: nil
    }
  }
}
