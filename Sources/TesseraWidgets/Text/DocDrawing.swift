import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// The rows of a ``Doc``, its margin and its scroll mark.
struct DocRows: Equatable, LeafView {
  var state: DocViewState
  var isFocused: Bool
  var hoveredButton: DocButton?

  func sizeThatFits(
    _ proposal: ProposedSize, state _: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    var placed = state
    placed.layOut(width: proposal.width, height: proposal.height, in: environment)
    return placed.screen?.size ?? TerminalSize(columns: 0, rows: 0)
  }

  func render(
    in region: inout RenderRegion, state _: inout Void, environment: EnvironmentValues
  ) {
    let size = region.bounds.size
    var placed = state
    if placed.screen?.size != size {
      placed.layOut(width: size.columns, height: size.rows, in: environment)
    }
    let drawing = DocDrawing(
      state: placed, isFocused: isFocused, hoveredButton: hoveredButton,
      environment: environment)
    drawing.draw(in: &region)
  }
}

/// One drawing of a document.
private struct DocDrawing {
  /// Words that are drawn in another way than the text around them.
  private struct Highlight {
    var words: Range<Int>
    var change: (Style) -> Style
  }

  let state: DocViewState
  let isFocused: Bool
  let hoveredButton: DocButton?
  let environment: EnvironmentValues

  private var roles: StyleRoles { environment.styleRoles }
  private var charset: Charset { environment.charset }

  func draw(in region: inout RenderRegion) {
    guard let screen = state.screen else {
      return
    }
    if let plan = screen.plan {
      draw(plan, in: &region)
    } else {
      drawSource(in: &region)
    }
    if screen.hasScrollMark {
      let rows = region.bounds.size.rows
      let indicator = ScrollIndicator(
        axis: .vertical, contentExtent: screen.rowCount, viewportExtent: rows,
        effectiveOffset: state.document.offset)
      let thumb = indicator.thumb(track: rows)
      // A document with a position, a caret or a note shows its focus there.
      let showsFocus = isFocused && !state.document.hasUseForWords
      for row in 0..<rows {
        let cell = indicator.cell(row, of: thumb, isFocused: showsFocus, in: environment)
        region.write(
          cell.text,
          at: TerminalPosition(column: region.bounds.size.columns - 1, row: row),
          style: cell.style)
      }
    }
  }

  // MARK: Body

  private func draw(_ plan: DocPlan, in region: inout RenderRegion) {
    let offset = state.document.offset
    let highlights = highlights()
    for row in 0..<region.bounds.size.rows where offset + row < plan.rows.count {
      let content = plan.rows[offset + row]
      if let index = content.body {
        region.write(line(index, of: plan.body, with: highlights), row: row)
      }
      if let note = content.note {
        draw(note, of: plan, row: row, in: &region)
      }
    }
  }

  private func highlights() -> [Highlight] {
    let document = state.document
    func bytes(_ range: Range<Int>) -> Range<Int> {
      document.source.utf8Range(ofUTF16: range)
    }
    var highlights = document.comments.map { comment in
      Highlight(words: bytes(comment.range)) { style in
        var style = style
        style.underlineStyle = .single
        return style
      }
    }
    var selected = document.selection?.range
    if case .quote(let quote, let start)? = document.note?.target {
      selected = start..<start + quote.utf16.count
    }
    if let selected {
      let fill = roles[.selectionFill]
      highlights.append(Highlight(words: bytes(selected)) { $0.merging(fill) })
    } else if isFocused, document.note == nil, let word = document.word {
      let chip = roles.solid(.focus)
      highlights.append(Highlight(words: bytes(word.range)) { _ in chip })
    }
    return highlights
  }

  private func line(
    _ index: Int, of body: DocBody, with highlights: [Highlight]
  ) -> RowLine {
    let row = body.rows[index]
    var line = RowLine()
    line.append(row.prefix, in: environment)
    var content = RowLine()
    switch row.content {
    case .bar(let block):
      content = state.sideways[block].bar(
        isFocused: isFocused && !state.document.hasUseForWords, in: environment)
    case .code(let block, let codeLine):
      if case .code(let code) = body.blocks[block].content {
        content = CodeDrawing(state: code, environment: environment).source(codeLine)
      }
    case .prose(let runs):
      for run in runs {
        content.append(run.text, run.look.style(in: roles))
      }
    case .rule:
      content.append(
        String(
          repeating: GlyphMark.hairline.glyph(in: charset).text,
          count: max(proseWidth(of: body) - row.lead, 0)), roles[.border])
    case .table(let block, let tableLine):
      if case .table(let wrap) = body.blocks[block].content {
        content = wrap.row(of: tableLine, in: environment)
      }
    }
    for highlight in highlights {
      for run in row.runs {
        if let columns = run.columns(of: highlight.words) {
          content = content.restyled(in: columns, highlight.change)
        }
      }
    }
    if let block = row.block, !row.content.isBar {
      let offset = state.sideways[block].offset
      let shown = body.blocks[block].shown
      content = content.window(from: offset, width: shown)
      if let labels = body.rowLabels[index] {
        if case .table = row.content {
          content = content.padded(to: shown)
        }
        content.append(labels.joined(), roles[.accent])
      }
    }
    line.append(content)
    return line
  }

  /// The cells of a row of prose, which a rule fills.
  private func proseWidth(of body: DocBody) -> Int {
    min(environment.readableWidth, body.width)
  }

  // MARK: Notes

  private func draw(
    _ part: DocNotePart, of plan: DocPlan, row: Int, in region: inout RenderRegion
  ) {
    let column = plan.noteColumn
    let accent = roles[.accent]
    if part == .button {
      draw(.comment, at: TerminalPosition(column: column, row: row), in: &region)
      return
    }
    let rail = GlyphMark.rail.glyph(in: charset).text
    region.write(rail, at: TerminalPosition(column: column, row: row), style: accent)
    let start = column + 2
    switch part {
    case .button:
      break
    case .comment(let index, let line):
      let comment = state.document.comments[index]
      let label = DocNumber.label(comment.number, in: charset)
      if line == 0 {
        region.write(
          label, at: TerminalPosition(column: start, row: row), style: accent)
      }
      for case .comment(index, let lines) in plan.parts.items.map(\.content) {
        region.write(
          lines[line],
          at: TerminalPosition(column: start + cellWidth(of: label) + 1, row: row),
          style: roles[.secondary])
      }
    case .controls(let line):
      for place in state.noteButtons(in: environment) where place.row == line {
        draw(
          place.button,
          at: TerminalPosition(column: start + place.columns.lowerBound, row: row),
          in: &region)
      }
    case .field(let line):
      if let field = state.field, let note = state.document.note {
        if line == 0, let label = field.label {
          region.write(
            label, at: TerminalPosition(column: start, row: row), style: accent)
        }
        var status = TextEntryStatus()
        status.isFocused = isFocused
        draw(
          field.drawing(of: note.text), line: line, columns: field.columns,
          on: TextEntryLook(status, in: environment),
          at: TerminalPosition(column: column + field.lead, row: row), in: &region)
      }
    }
  }

  private func draw(
    _ field: TextEntryDrawing, line: Int, columns: Int, on look: TextEntryLook,
    at origin: TerminalPosition, in region: inout RenderRegion
  ) {
    region.write(
      String(repeating: " ", count: columns), at: origin, style: look.blank)
    draw(field, line: line, styles: look.text, at: origin, in: &region)
  }

  private func draw(
    _ field: TextEntryDrawing, line: Int, styles: TextEntryDrawing.Styles,
    decorations: [TextEntryDrawing.Decoration] = [], at origin: TerminalPosition,
    in region: inout RenderRegion
  ) {
    let runs = field.runs(
      row: line, styles: styles, cutMark: charset.cutMark, decorations: decorations)
    for run in runs {
      region.write(
        run.text,
        at: TerminalPosition(column: origin.column + run.column, row: origin.row),
        style: run.style)
    }
    if let caret = field.caret, caret.row == line {
      region.requestCursor(
        at: TerminalPosition(column: origin.column + caret.column, row: origin.row))
    }
  }

  private func draw(
    _ button: DocButton, at origin: TerminalPosition, in region: inout RenderRegion
  ) {
    var environment = environment
    environment.isFocused = false
    environment.hoveredPart = button == hoveredButton ? 0 : nil
    var column = origin.column
    for run in button.view.cells(in: environment).runs {
      region.write(
        run.text, at: TerminalPosition(column: column, row: origin.row), style: run.style)
      column += run.width
    }
  }

  // MARK: Source

  private func drawSource(in region: inout RenderRegion) {
    let source = state.document.source
    guard let drawing = state.document.editing?.drawing(of: source) else {
      return
    }
    let styles = TextEntryDrawing.Styles(
      value: roles[.primary], secondary: roles[.secondary],
      selection: roles[.primary].merging(roles[.selectionFill]))
    let marks = state.sourceMarks()
    let first = drawing.edit.reveal.row
    for row in 0..<min(region.bounds.size.rows, drawing.layout.rowCount) {
      func offset(ofRow row: Int) -> Int {
        drawing.layout.offset(at: TerminalPosition(column: 0, row: row)).offset
      }
      let start = offset(ofRow: first + row)
      let end =
        first + row + 1 < drawing.layout.rowCount
        ? offset(ofRow: first + row + 1) : source.utf8.count
      let decorations = marks[marks.partitioningIndex { $0.upperBound > start }...]
        .prefix { $0.lowerBound < end }
        .map { mark in
          TextEntryDrawing.Decoration(
            range: source.utf16Range(ofUTF8: mark), style: roles[.secondary])
        }
      draw(
        drawing, line: row, styles: styles, decorations: decorations,
        at: TerminalPosition(column: 0, row: row), in: &region)
    }
  }
}

extension DocRow.Content {
  fileprivate var isBar: Bool {
    if case .bar = self { true } else { false }
  }
}

extension DocViewState {
  /// Where the buttons of the open note stand, from the first cell after the rail.
  func noteButtons(
    in environment: EnvironmentValues
  ) -> [(button: DocButton, row: Int, columns: Range<Int>)] {
    guard let field else {
      return []
    }
    return DocButton.places(
      DocButton.note(hasDelete: field.label != nil),
      width: field.columns + field.lead - 2, in: environment)
  }
}

extension String {
  /// The UTF-16 units of `range`, which counts UTF-8 units.
  func utf16Range(ofUTF8 range: Range<Int>) -> Range<Int> {
    let start = utf8.index(utf8.startIndex, offsetBy: range.lowerBound)
    let end = utf8.index(start, offsetBy: range.count)
    let lower = utf16.distance(from: utf16.startIndex, to: start)
    return lower..<lower + utf16.distance(from: start, to: end)
  }
}

extension RowLine {
  /// This row with `change` made to the style of the cells of `columns`.
  fileprivate func restyled(
    in columns: Range<Int>, _ change: (Style) -> Style
  ) -> RowLine {
    var column = 0
    return RowLine(
      cells: cells.map { cell in
        defer { column += cell.width }
        guard columns.contains(column) else {
          return cell
        }
        var cell = cell
        cell.style = change(cell.style)
        return cell
      })
  }
}
