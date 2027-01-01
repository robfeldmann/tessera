@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// Draws the rows of a ``CodeState``: the gutter with its number and mark, and the source in
/// its syntax colours with the words of its marks.
///
/// A kind that shows code of its own keeps a ``CodeState``, reconciles it with a ``Code``
/// and the width it has, and draws ``row(_:isHovered:)`` for each of its rows, or
/// ``source(_:)`` alone after a gutter of its own.
struct CodeDrawing {
  /// Told of each row built, for a test that counts them.
  @TaskLocal static var onRow: (@Sendable () -> Void)?

  let state: CodeState
  let environment: EnvironmentValues

  private var charset: Charset { environment.charset }
  private var roles: StyleRoles { environment.styleRoles }

  /// The gutter and what follows it, no wider than the cells the state has for both. The
  /// words of a row that a press acts on are underlined while the pointer `isHovered` over
  /// it.
  func row(_ row: Int, isHovered: Bool = false) -> RowLine {
    Self.onRow?()
    let secondary = roles[.secondary]
    let hover = isHovered ? Style(underlineStyle: .single) : Style()
    switch state.row(at: row) {
    case .fold(_, let isOpen):
      guard let fold = state.fold(onRow: row) else {
        return RowLine()
      }
      let tone = fold.tone.map { roles[$0.role] } ?? secondary
      var label = RowLine()
      if !state.showsNumbers {
        label.append(disclosure(isOpen: isOpen) + " ", tone)
      }
      label.append(
        state.words(ofFoldRow: row, wording: environment.wording) ?? "",
        tone.merging(hover))
      if let note = fold.note {
        label.append("  ")
        label.append(note.rowLine(base: secondary, in: environment))
      }
      var line = gutter(row)
      line.append(label.truncated(to: state.columns, mark: charset.truncationMark))
      return line
    case .less, .more:
      var line = RowLine()
      line.append(disclosure(isOpen: state.row(at: row) == .less) + " ", secondary)
      line.append(
        state.words(ofPreviewRow: row, wording: environment.wording) ?? "",
        secondary.merging(hover))
      return line.truncated(
        to: state.gutter + state.columns, mark: charset.truncationMark)
    case .jump, .line:
      var line = gutter(row)
      line.append(source(row))
      return line
    case nil:
      return RowLine()
    }
  }

  /// The cells of `row` before its source, ``CodeState/gutter`` of them.
  func gutter(_ row: Int) -> RowLine {
    var line = RowLine()
    guard state.gutter > 0 else {
      return line
    }
    let mark = state.mark(onRow: row)
    // Without colour a tone has no look of its own, so the mark is bold among dim numbers.
    let weight =
      roles.inputs.tier == .monochrome ? Style(attributes: .bold) : Style()
    let tone = mark.map { roles[$0.role].merging(weight) }
    if state.showsNumbers {
      let (text, style) = label(ofRow: row, tone: tone)
      let digits = state.gutter - 3
      let indent = String(repeating: " ", count: max(digits - cellWidth(of: text), 0))
      line.append(indent + text, style)
      line.append(" ")
      line.append(
        (tone == nil ? GlyphMark.rail : .selectionBar).glyph(in: charset).text,
        tone ?? roles[.border])
    } else {
      line.append(
        tone == nil ? " " : GlyphMark.selectionBar.glyph(in: charset).text,
        tone ?? Style())
    }
    line.append(" ")
    return line
  }

  /// What stands in the number's place on `row`.
  private func label(ofRow row: Int, tone: Style?) -> (text: String, style: Style) {
    let secondary = roles[.secondary]
    switch state.row(at: row) {
    case .fold(_, let isOpen):
      let fold = state.fold(onRow: row)?.tone
      return (disclosure(isOpen: isOpen), fold.map { roles[$0.role] } ?? secondary)
    case .jump:
      return (charset.truncationMark, secondary)
    case .line(let index, part: 0):
      return (String(state.number(of: index)), tone ?? secondary)
    default:
      return ("", tone ?? secondary)
    }
  }

  /// The source of `row` that is in sight, from its first cell to its last character:
  /// ``CodeState/columns`` cells at most.
  func source(_ row: Int) -> RowLine {
    var line = RowLine()
    guard case .line(let index, _) = state.row(at: row) else {
      if case .jump = state.row(at: row), !state.showsNumbers {
        line.append(charset.truncationMark, roles[.secondary])
      }
      return line
    }
    let tokens = state.line(index).tokens
    let marks = state.marks(onLine: index).filter { !$0.mark.ranges.isEmpty }
    let plain = roles[.syntaxPlain]
    var next = 0
    var used = 0
    state.forEachGlyph(inRow: row) { glyph in
      guard glyph.cells > 0 else {
        return
      }
      if glyph.column > used {
        line.append(String(repeating: " ", count: glyph.column - used))
      }
      used = glyph.column + glyph.cells
      var style = roles[.secondary]
      if let offset = glyph.offset {
        while next < tokens.count, tokens[next].range.upperBound <= offset {
          next += 1
        }
        let isInToken = next < tokens.count && tokens[next].range.contains(offset)
        // A blank outside a token shows no colour, so it asks for none.
        let isBlank =
          glyph.character == " " || glyph.character == "\t"
          || glyph.character.endsTextLine
        style =
          isInToken
          ? roles[tokens[next].role.styleRole] : isBlank ? Style() : plain
        let mark = marks.first { $0.mark.ranges.contains { $0.contains(offset) } }
        if let mark {
          style = roles[mark.mark.role].merging(Style(underlineStyle: .single))
        }
      }
      if glyph.character == "\t" || glyph.character.endsTextLine {
        line.append(String(repeating: " ", count: glyph.cells), style)
      } else {
        line.append(String(glyph.character), style)
      }
    }
    return line
  }

  /// The cells of the scroll mark's column from the top, with the marks of the overview on
  /// it. Beside those marks the thumb is `secondary`, so that no mark in `accent` reads as a
  /// second thumb.
  func scrollMark(isFocused: Bool) -> [RowRun] {
    let viewport = state.viewport ?? 0
    let indicator = ScrollIndicator(
      axis: .vertical, contentExtent: state.rowCount, viewportExtent: viewport,
      effectiveOffset: state.top)
    let thumb = indicator.thumb(track: viewport)
    let thumbCells = thumb.start..<(thumb.start + thumb.length)
    let showsOverview = state.drawsOverview
    // A mark is the other half block where the thumb's style already draws this one.
    let style = environment.scrollIndicatorStyle
    let thumbGlyph = style.glyphs(along: .vertical, in: charset).thumb
    let markGlyph = charset == .ascii ? "<" : thumbGlyph == "▐" ? "▌" : "▐"
    let fill = environment.defaultStyle.background
    return (0..<viewport).map { index in
      if let mark = state.overviewMark(inCell: index) {
        return RowRun(
          text: markGlyph,
          style: ScrollIndicator.barStyle(mark.mark.role, on: fill, in: environment))
      }
      var cell = indicator.cell(
        index, of: thumb, isFocused: isFocused, on: fill, in: environment)
      if showsOverview, thumbCells.contains(index) {
        cell.style = ScrollIndicator.barStyle(.secondary, on: fill, in: environment)
      }
      return RowRun(text: cell.text, style: cell.style)
    }
  }

  private func disclosure(isOpen: Bool) -> String {
    (isOpen ? GlyphMark.disclosureExpanded : .disclosureCollapsed).glyph(in: charset).text
  }
}

// MARK: - Words

extension CodeState {
  /// The label of the fold on `row`, or the numbers of the lines it holds.
  func words(ofFoldRow row: Int, wording: Wording) -> String? {
    guard let fold = fold(onRow: row) else {
      return nil
    }
    if let label = fold.label {
      return label
    }
    return foldNumbers(atRow: row).map {
      wording.code.lines($0.lowerBound, $0.upperBound)
    }
  }

  /// What the row that shows or folds the lines past the preview says.
  func words(ofPreviewRow row: Int, wording: Wording) -> String? {
    switch self.row(at: row) {
    case .less: wording.lines.showLess
    case .more(let count): wording.lines.more(count)
    default: nil
    }
  }
}

extension CodeMark {
  /// The role the mark, its number and its words draw in.
  var role: StyleRole {
    (tone ?? .accent).role
  }
}

extension SyntaxRole {
  /// The role this part of source code draws in.
  package var styleRole: StyleRole {
    switch self {
    case .comment: .syntaxComment
    case .constant: .syntaxConstant
    case .function: .syntaxFunction
    case .keyword: .syntaxKeyword
    case .plain: .syntaxPlain
    case .punctuation: .syntaxPunctuation
    case .string: .syntaxString
    case .type: .syntaxType
    }
  }
}
