@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// The rows of a ``DocumentView``, its margin and its scroll mark.
struct DocumentRows: Equatable, LeafView {
  var state: DocumentViewState
  var isFocused: Bool
  var hoveredButton: DocumentButton?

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
    let drawing = DocumentDrawing(
      state: placed, isFocused: isFocused, hoveredButton: hoveredButton,
      environment: environment)
    drawing.draw(in: &region)
    state.endFrame()
  }
}

/// One drawing of a document.
private struct DocumentDrawing {
  let state: DocumentViewState
  let isFocused: Bool
  let hoveredButton: DocumentButton?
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
        let cell = indicator.cell(
          row, of: thumb, isFocused: showsFocus, on: environment.defaultStyle.background,
          in: environment)
        region.write(
          cell.text,
          at: TerminalPosition(column: region.bounds.size.columns - 1, row: row),
          style: cell.style)
      }
    }
  }

  // MARK: Body

  private func draw(_ plan: DocumentPlan, in region: inout RenderRegion) {
    let offset = state.document.offset
    let drawing = DocumentBodyDrawing(
      body: plan.body, highlights: highlights(), environment: environment)
    for row in 0..<region.bounds.size.rows where offset + row < plan.rows.count {
      let content = plan.rows[offset + row]
      if let index = content.body {
        region.write(drawing.line(index) { state.sideways[$0] }, row: row)
      }
      if let note = content.note {
        draw(note, of: plan, row: row, in: &region)
      }
    }
  }

  private func highlights() -> [DocumentBodyDrawing.Highlight] {
    let document = state.document
    func bytes(_ range: Range<Int>) -> Range<Int> {
      document.source.utf8Range(ofUTF16: range)
    }
    var highlights = document.comments.filter { !$0.isLost }.map {
      DocumentBodyDrawing.Highlight.comment(on: bytes($0.range))
    }
    var selected = document.selection?.range
    if case .quote(let quote, let start)? = document.note?.target {
      selected = start..<start + quote.utf16.count
    }
    if let selected {
      let fill = roles[.selectionFill]
      highlights.append(
        DocumentBodyDrawing.Highlight(words: bytes(selected)) { $0.merging(fill) })
    } else if isFocused, document.note == nil, let word = document.word {
      let chip = roles.solid(.focus)
      highlights.append(
        DocumentBodyDrawing.Highlight(words: bytes(word.range)) { _ in chip })
    }
    return highlights
  }

  // MARK: Notes

  private func draw(
    _ part: DocumentNotePart, of plan: DocumentPlan, row: Int,
    in region: inout RenderRegion
  ) {
    let column = plan.noteColumn
    let accent = roles[.accent]
    if part == .button {
      draw(
        .comment, at: TerminalPosition(column: column, row: row),
        columns: plan.noteWidth, in: &region)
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
      let label = DocumentNumber.label(comment.number, in: charset)
      if line == 0, !comment.isLost {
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
          columns: place.columns.count, in: &region)
      }
    case .field(let line):
      if let field = state.field, let note = state.document.note {
        if line == 0, !field.isUnderMark, let label = field.label {
          region.write(
            label, at: TerminalPosition(column: start, row: row), style: accent)
        }
        var status = TextEntryStatus()
        // A note that only opens to be deleted takes no text, and has no caret.
        let isWritable = state.document.isCommentable
        status.isFocused = isFocused && isWritable
        draw(
          field.drawing(of: note.text), line: line, columns: field.columns,
          on: TextEntryLook(status, in: environment), hasCaret: isWritable,
          at: TerminalPosition(column: column + field.lead, row: row), in: &region)
      }
    case .mark(let index, let line):
      let label = DocumentNumber.label(state.document.comments[index].number, in: charset)
      if line == 0 {
        region.write(
          label, at: TerminalPosition(column: start, row: row), style: accent)
      }
      for case let mark? in plan.parts.items.map(\.mark) where mark.index == index {
        region.write(
          mark.lines[line],
          at: TerminalPosition(column: start + cellWidth(of: label) + 1, row: row),
          style: roles[.warning])
      }
    }
  }

  private func draw(
    _ field: TextEntryDrawing, line: Int, columns: Int, on look: TextEntryLook,
    hasCaret: Bool = true,
    at origin: TerminalPosition, in region: inout RenderRegion
  ) {
    region.write(
      String(repeating: " ", count: columns), at: origin, style: look.blank)
    draw(
      field, line: line, styles: look.text, hasCaret: hasCaret, at: origin, in: &region)
  }

  private func draw(
    _ field: TextEntryDrawing, line: Int, styles: TextEntryDrawing.Styles,
    decorations: [TextEntryDrawing.Decoration] = [], hasCaret: Bool = true,
    at origin: TerminalPosition,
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
    if hasCaret, let caret = field.caret, caret.row == line {
      region.requestCursor(
        at: TerminalPosition(column: origin.column + caret.column, row: origin.row))
    }
  }

  private func draw(
    _ button: DocumentButton, at origin: TerminalPosition, columns: Int,
    in region: inout RenderRegion
  ) {
    var environment = environment
    environment.isFocused = false
    environment.hoveredPart = button == hoveredButton ? 0 : nil
    var column = origin.column
    for run in button.cells(in: environment).runs(fitting: columns) {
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

extension DocumentViewState {
  /// Where the buttons of the open note stand, from the first cell after the rail.
  func noteButtons(
    in environment: EnvironmentValues
  ) -> [(button: DocumentButton, row: Int, columns: Range<Int>)] {
    guard let field, let note = document.note else {
      return []
    }
    return DocumentButton.places(
      DocumentButton.note(
        note, isCommentable: document.isCommentable, isDeletable: document.isDeletable),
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
