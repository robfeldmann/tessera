import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// The well or the ring of an editor, with its gutter, its text and its scroll indicator.
struct EditorCells: Equatable, LeafView {
  typealias Body = Never

  let model: EditorModel

  func makeState() -> EditorRows {
    model.rows
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout EditorRows, environment: EnvironmentValues
  ) -> TerminalSize {
    let plan = plan(width: proposal.width, height: proposal.height, rows: &state)
    return TerminalSize(columns: plan.columns, rows: plan.rows)
  }

  func render(
    in region: inout RenderRegion, state: inout EditorRows, environment: EnvironmentValues
  ) {
    let size = region.bounds.size
    let plan = plan(width: size.columns, height: size.rows, rows: &state)
    state.endRound()
    var status = model.status
    status.isRinged = plan.isRinged
    let look = TextEntryLook(status, in: environment)
    let base = environment.defaultStyle
    func write(_ text: String, _ column: Int, _ row: Int, _ style: Style) {
      region.write(
        text, at: TerminalPosition(column: column, row: row),
        style: base.merging(style))
    }

    if let ring = look.ring, plan.hasEdges {
      writeRing(ring, plan: plan) { write($0, $1, $2, look.edge) }
    } else {
      for row in 0..<plan.rows {
        write(String(repeating: " ", count: plan.columns), 0, row, look.blank)
        if plan.hasEdges {
          let edge = look.fill.merging(look.edge)
          write(look.edges.leading, 0, row, edge)
          write(look.edges.trailing, plan.columns - 1, row, edge)
        }
      }
    }

    var edit = model.drawnEdit
    plan.reveal(&edit, in: model)
    let drawing = drawing(edit, plan: plan)
    writeText(drawing, look: look, plan: plan, environment: environment) {
      write($0, $1, $2, $3)
    }
    if plan.isOverflowing, plan.hasEdges {
      let indicator = ScrollIndicator(
        axis: .vertical, contentExtent: plan.layout.rowCount,
        viewportExtent: plan.textRows, effectiveOffset: drawing.edit.reveal.row)
      let thumb = indicator.thumb(track: plan.textRows)
      let fill = base.merging(look.fill).background
      for row in 0..<plan.textRows {
        let mark = indicator.cell(row, of: thumb, on: fill, in: environment)
        region.write(
          mark.text,
          at: TerminalPosition(column: plan.columns - 2, row: plan.textTop + row),
          style: model.status.isDisabled
            ? ScrollIndicator.barStyle(.disabled, on: fill, in: environment) : mark.style)
      }
    }
    if let caret = drawing.caret, plan.textColumns > 0 {
      region.requestCursor(
        at: TerminalPosition(
          column: plan.textLeft + caret.column, row: plan.textTop + caret.row))
    }
  }

  private func plan(width: Int?, height: Int?, rows: inout EditorRows) -> EditorPlan {
    rows.adopt(model.rows, of: model.surface.text)
    return EditorPlan(model, width: width, height: height, cache: &rows)
  }

  /// The drawn text as a field of its own, with the node's caret and selection in it.
  private func drawing(_ edit: TextEditState, plan: EditorPlan) -> TextEntryDrawing {
    // Without focus a ghost is blank cells, and an empty text shows its placeholder.
    let isEmpty = !model.status.isFocused && model.surface.decorated.text.isEmpty
    var entry = TextEntry(isEmpty ? "" : model.surface.text)
    entry.rules = model.entry.rules
    entry.access = model.entry.access
    var state = TextEntryState(entry)
    state.edit = edit
    state.isFocused = model.status.isFocused
    return TextEntryDrawing(
      entry, state: state, size: plan.textSize, layout: isEmpty ? nil : plan.layout)
  }

  private func writeRing(
    _ ring: BorderGlyphs, plan: EditorPlan, write: (String, Int, Int) -> Void
  ) {
    let inside = String(repeating: ring.horizontal, count: plan.columns - 2)
    write("\(ring.topLeading)\(inside)\(ring.topTrailing)", 0, 0)
    for row in 1..<max(plan.rows - 1, 1) {
      write(String(ring.vertical), 0, row)
      write(String(ring.vertical), plan.columns - 1, row)
    }
    write("\(ring.bottomLeading)\(inside)\(ring.bottomTrailing)", 0, plan.rows - 1)
  }

  private func writeText(
    _ drawing: TextEntryDrawing, look: TextEntryLook, plan: EditorPlan,
    environment: EnvironmentValues, write: (String, Int, Int, Style) -> Void
  ) {
    let roles = environment.styleRoles
    let disabled = model.status.isDisabled
    func style(_ tokens: [SpanToken]) -> Style {
      disabled ? Style() : TextSpan("", tokens: tokens).resolvedStyle(in: roles)
    }
    func resolved(_ span: TextSpan) -> TextSpan {
      TextSpan(span.content, style: disabled ? Style() : span.resolvedStyle(in: roles))
    }
    /// Writes `spans` from `column` in the `room` cells there, cut where they are longer.
    func writeSpans(_ spans: [TextSpan], at column: Int, _ row: Int, room: Int) {
      var column = column
      var room = room
      let secondary = look.fill.merging(look.secondary)
      for span in spans where room > 0 {
        let text = CellText.cut(
          span.content, to: room, mark: environment.charset.cutMark)
        write(text, column, row, secondary.merging(resolved(span).style))
        let width = cellWidth(of: text)
        column += width
        room = text == span.content ? room - width : 0
      }
    }

    var decorations = model.surface.decorated.styles.map {
      TextEntryDrawing.Decoration(range: $0.range, style: style($0.tokens))
    }
    if !model.surface.ghost.isEmpty {
      let end = model.surface.text.utf16.count
      decorations.append(
        TextEntryDrawing.Decoration(
          range: end - model.surface.ghost.utf16.count..<end, style: look.secondary,
          isDrawn: model.status.isFocused && model.state.isAtEnd))
    }
    let placeholder = model.placeholder.map(resolved)
    let reveal = drawing.edit.reveal
    let layout = plan.layout
    for screenRow in 0..<plan.textRows {
      let row = plan.textTop + screenRow
      let textRow = reveal.row + screenRow
      let line = layout.line(atRow: textRow)
      if plan.leadColumns > 0 {
        let lead = plan.textLeft - plan.leadColumns
        if model.numbersLines {
          if textRow == line.firstRow {
            let source = model.surface.sourceLine(ofDrawn: line.index)
            let digits = model.gutterColumns - 1
            writeSpans(
              [TextSpan(EditorModel.lineNumber(source + 1, digits: digits))],
              at: lead, row, room: plan.leadColumns)
          }
        } else if model.gutter.isEmpty {
          if textRow == 0 {
            writeSpans(model.prompt, at: lead, row, room: plan.leadColumns)
          }
        } else if textRow == line.firstRow {
          let source = model.surface.sourceLine(ofDrawn: line.index)
          if model.gutter.indices.contains(source) {
            writeSpans(
              model.gutter[source].runs.drawnAsText(
                in: environment.charset, wording: environment.wording),
              at: lead, row, room: plan.leadColumns)
          }
        }
      }
      let runs = drawing.runs(
        row: screenRow, styles: look.text, cutMark: "", placeholder: placeholder,
        decorations: decorations)
      for run in runs {
        write(run.text, plan.textLeft + run.column, row, run.style)
      }
      if textRow == line.firstRow + line.rowCount - 1 {
        let source = model.surface.sourceLine(ofDrawn: line.index)
        let end = line.endColumn - reveal.column
        if model.virtualText.indices.contains(source), end >= 0 {
          writeSpans(
            model.virtualText[source].runs.drawnAsText(
              in: environment.charset, wording: environment.wording),
            at: plan.textLeft + end, row, room: plan.textColumns - end)
        }
      }
    }
    if model.modeAtEnd, let chip = model.chip {
      let column = plan.columns - 2 - cellWidth(of: chip)
      if column >= plan.textLeft {
        let role =
          disabled
          ? look.secondary
          : environment.styleRoles[chip == Input.insertMode ? .secondary : .accent]
        write(chip, column, plan.textTop + plan.textRows - 1, look.fill.merging(role))
      }
    }
  }
}

/// The mode's label in the row under the well, after one blank cell.
struct EditorModeChip: Equatable, LeafView {
  typealias Body = Never

  let label: String
  let isDisabled: Bool

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: cellWidth(of: label) + 1, rows: 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let role: StyleRole =
      isDisabled ? .disabled : label == Input.insertMode ? .secondary : .accent
    region.write(
      " \(label)", at: TerminalPosition(column: 0, row: 0),
      style: environment.defaultStyle.merging(environment.styleRoles[role]))
  }
}

/// The count of the characters left under an editor with a limit, or how many are too many.
struct EditorCounter: Equatable, LeafView {
  typealias Body = Never

  let remaining: Int
  let status: TextEntryStatus
  /// Whether the counter stands in the well and not under it.
  let isInside: Bool

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: EditorModel.counter(remaining).utf8.count, rows: 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let role: StyleRole =
      status.isDisabled ? .disabled : remaining < 0 ? .error : .secondary
    let look = TextEntryLook(status, in: environment)
    let ink = remaining < 0 ? look.error : look.secondary
    let style = isInside ? look.fill.merging(ink) : environment.styleRoles[role]
    region.write(
      EditorModel.counter(remaining), at: TerminalPosition(column: 0, row: 0),
      style: environment.defaultStyle.merging(style))
  }
}
