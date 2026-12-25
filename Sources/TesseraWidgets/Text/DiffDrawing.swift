import TesseraCore
import TesseraLayout
import TesseraTerminalANSI
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput

/// Draws the rows of a ``DiffState``.
///
/// A changed line is filled from the first cell of its column to the last with its role's
/// faint fill, and the words that differ from its partner stand on the role's solid fill. At
/// 256 colours, where the faint fill would round to a grey, a tinted entry of the palette
/// stands in for it. In 16 colours and without colour a line has no fill: its sign and
/// number are bold, and the solid fill, which is then reverse video, marks the words.
struct DiffDrawing {
  /// Told of each row drawn, for a test that counts them.
  @TaskLocal static var onRow: (@Sendable () -> Void)?

  static let emptyText = "No changes"
  private static let binaryText = "Binary files differ"
  private static let noNewlineText = "No newline at end of file"
  private static let black = TerminalRGBColor(red: 0, green: 0, blue: 0)
  private static let white = TerminalRGBColor(red: 255, green: 255, blue: 255)

  let state: DiffState
  let environment: EnvironmentValues

  private var roles: StyleRoles { environment.styleRoles }
  private var charset: Charset { environment.charset }

  private static func rgb(_ color: Color) -> TerminalRGBColor? {
    guard case .rgb(let red, let green, let blue) = color else {
      return nil
    }
    return TerminalRGBColor(red: red, green: green, blue: blue)
  }

  /// Writes `row` of the diff on `line` of `region`.
  func draw(_ row: Int, to region: inout RenderRegion, line: Int) {
    Self.onRow?()
    guard state.rows.indices.contains(row) else {
      region.write(
        Self.emptyText, at: TerminalPosition(column: 0, row: line),
        style: roles[.secondary])
      return
    }
    let place = state.rows[row]
    switch state.entries[place.entry] {
    case .lines(let first, let second):
      for (block, shown) in [first, second].prefix(state.columns.count).enumerated() {
        if let shown {
          draw(shown, part: place.part, in: block, to: &region, line: line)
        }
      }
      divide(&region, line: line)
    case .noNewline(let first, let second):
      for (block, isShown) in [first, second].prefix(state.columns.count).enumerated()
      where isShown {
        let column = state.columns[block]
        let start = column.gutter + state.gutterWidth
        write(
          Self.noNewlineText, to: &region, column: start, line: line,
          room: column.cells.upperBound - start)
      }
      divide(&region, line: line)
    case .binary:
      write(
        Self.binaryText, to: &region, column: state.gutterWidth, line: line,
        room: region.bounds.size.columns - state.gutterWidth)
    case .file(let path):
      drawGap(path, to: &region, line: line)
    case .moved(let isCopy, let from, let to):
      let arrow = charset == .ascii ? " -> " : " → "
      drawGap(
        "\(isCopy ? "Copied" : "Renamed") \(from)\(arrow)\(to)", to: &region, line: line)
    case .gap(let skipped, let heading):
      let separator = charset == .ascii ? " - " : " · "
      let count = skipped.map {
        "\(PagerFigures.grouped($0)) unchanged \($0 == 1 ? "line" : "lines")"
      }
      drawGap(
        [count, heading].compactMap(\.self).joined(separator: separator), to: &region,
        line: line)
    }
  }

  /// Writes the bar under the lines of every column.
  func drawBar(isFocused: Bool, to region: inout RenderRegion, line: Int) {
    let bar = state.sideways.bar(isFocused: isFocused, in: environment)
    for column in state.columns {
      region.write(bar, row: line, column: column.gutter + state.gutterWidth)
    }
    divide(&region, line: line)
  }

  /// The line between two columns.
  private func divide(_ region: inout RenderRegion, line: Int) {
    guard state.columns.count == 2 else {
      return
    }
    region.write(
      GlyphMark.rail.glyph(in: charset).text,
      at: TerminalPosition(column: state.columns[0].cells.upperBound, row: line),
      style: roles[.border])
  }

  /// A row for lines that are not shown: the mark that says so, and `label` under the source.
  private func drawGap(_ label: String, to region: inout RenderRegion, line: Int) {
    let mark = charset.truncationMark
    region.write(
      mark, at: TerminalPosition(column: state.digits - cellWidth(of: mark), row: line),
      style: roles[.secondary])
    write(
      label, to: &region, column: state.gutterWidth, line: line,
      room: region.bounds.size.columns - state.gutterWidth)
  }

  /// Text of the diff's own, in `secondary`, cut at its end to `room` cells.
  private func write(
    _ text: String, to region: inout RenderRegion, column: Int, line: Int, room: Int
  ) {
    guard room > 0 else {
      return
    }
    // A name or a heading from a patch can hold tabs and control characters.
    let plain = String(text.map { $0.asciiValue.map { $0 < 0x20 } == true ? " " : $0 })
    let cut = RowLine([RowRun(text: plain, style: roles[.secondary])])
      .truncated(to: room, mark: charset.truncationMark)
    region.write(cut, row: line, column: column)
  }

  /// The fill of a changed line of `role`, `nil` where its tier has none.
  private func lineFill(of role: StyleRole) -> Color? {
    let faint = roles.faint(role).background
    guard case .rgb = faint else {
      return nil
    }
    guard roles.inputs.depth == .indexed256, let background = roles.inputs.background
    else {
      return faint
    }
    // The darkest red and green of the palette's colour cube, and the palest.
    return switch (role == .error, isDark(background)) {
    case (true, true): .rgb(95, 0, 0)
    case (false, true): .rgb(0, 95, 0)
    case (true, false): .rgb(255, 215, 215)
    case (false, false): .rgb(215, 255, 215)
    }
  }

  private func isDark(_ background: TerminalRGBColor) -> Bool {
    background.contrast(with: Self.white) > background.contrast(with: Self.black)
  }

  /// How far `text` stands out from `fill` as the terminal shows it: at 256 colours, from
  /// the entry of the palette nearest to it.
  private func contrast(_ text: TerminalRGBColor, on fill: TerminalRGBColor) -> Double {
    var shown = text
    if roles.inputs.depth == .indexed256,
      case .indexed(let index) = Color.rgb(text.red, text.green, text.blue)
        .resolved(for: .indexed256)
    {
      let entry = rgbForXterm256Index(index)
      shown = TerminalRGBColor(red: entry.red, green: entry.green, blue: entry.blue)
    }
    return shown.contrast(with: fill)
  }

  /// `text`, or at 256 colours where it falls under 4.5:1 on `fill`, the first step from it
  /// towards white, or black on a light background, that does not.
  private func lifted(
    _ text: TerminalRGBColor, on fill: TerminalRGBColor
  ) -> TerminalRGBColor {
    guard roles.inputs.depth == .indexed256, let background = roles.inputs.background
    else {
      return text
    }
    let end = isDark(background) ? Self.white : Self.black
    for percent in stride(from: 0, to: 100, by: 10) {
      let step = text.mixed(with: end, percent: percent)
      if contrast(step, on: fill) >= 4.5 {
        return step
      }
    }
    return end
  }

  /// Draws in `primary` what cannot be read on `fill`: the greys, which are read against the
  /// background alone, and any syntax colour under 4.5:1 on the fill that `primary` reads
  /// better than.
  /// The answer is the colour for text that has none of its own, where `primary` had to be
  /// lifted to be read.
  private func keepReadable(
    _ roles: inout StyleRoles, on fill: TerminalRGBColor
  ) -> Color? {
    // `primary` is as a rule the terminal's own foreground.
    let style = roles[.primary]
    let own =
      style.foreground == .default ? roles.inputs.foreground : Self.rgb(style.foreground)
    guard let own else {
      return nil
    }
    let primary = lifted(own, on: fill)
    let colour =
      primary == own
      ? style.foreground
      : .rgb(primary.red, primary.green, primary.blue)
    let target = contrast(primary, on: fill)

    let greys: [StyleRole] = [.secondary, .syntaxComment, .syntaxPunctuation]
    let colours: [StyleRole] = [
      .syntaxConstant, .syntaxFunction, .syntaxKeyword, .syntaxPlain, .syntaxString,
      .syntaxType,
    ]
    let faint = colours.filter { role in
      guard let text = Self.rgb(roles[role].foreground) else {
        return false
      }
      let has = contrast(text, on: fill)
      return has < 4.5 && has < target
    }
    for role in greys + faint + (primary == own ? [] : [.primary]) {
      var style = roles[role]
      style.foreground = colour
      style.attributes.remove(.dim)
      roles.override(role, with: style)
    }
    return primary == own ? nil : colour
  }

  /// One part of `shown` in its column: the gutter, the source and the fill behind them.
  private func draw(
    _ shown: DiffState.Line, part: Int, in block: Int,
    to region: inout RenderRegion, line: Int
  ) {
    let column = state.columns[block]
    let role: StyleRole? =
      switch shown.kind {
      case .added: .success
      case .removed: .error
      case .context: nil
      }
    let fill = role.flatMap { lineFill(of: $0) }
    if let fill {
      region.fill(
        Cell(character: " ", style: Style(background: fill)),
        in: Rect(
          column: column.cells.lowerBound, row: line, columns: column.cells.count, rows: 1
        ))
    }
    // The shorter line of a pair keeps its fill under the other's further rows.
    guard let row = state.row(ofLine: shown.index, part: part, in: block) else {
      return
    }

    var environment = environment
    var plain: Color?
    var tone = role.map { roles[$0] }
    if let fill, let behind = Self.rgb(fill) {
      plain = keepReadable(&environment.styleRoles, on: behind)
      if let text = tone.flatMap({ Self.rgb($0.foreground) }) {
        let read = lifted(text, on: behind)
        tone?.foreground = .rgb(read.red, read.green, read.blue)
      }
    } else {
      // With no fill the sign and the number say what the line is.
      tone?.attributes.insert(.bold)
    }
    func filled(_ style: Style) -> Style {
      var style = style
      if let fill {
        style.background = fill
      }
      if let plain, style.foreground == .default {
        style.foreground = plain
      }
      return style
    }
    let number =
      part == 0 ? shown.number.map(String.init) ?? "" : ""
    var gutter = RowLine()
    gutter.append(
      String(repeating: " ", count: max(state.digits - number.count, 0)) + number + " ",
      filled(tone ?? roles[.secondary]))
    switch shown.kind {
    case .added: gutter.append("+", filled(tone ?? Style()))
    case .removed: gutter.append("-", filled(tone ?? Style()))
    case .context:
      gutter.append(GlyphMark.rail.glyph(in: charset).text, filled(roles[.border]))
    }
    gutter.append(" ", filled(Style()))
    region.write(gutter, row: line, column: column.gutter)

    let start = column.gutter + state.gutterWidth
    var source = CodeDrawing(state: state.blocks[block], environment: environment).source(
      row)
    source.runs = source.runs.map { RowRun(text: $0.text, style: filled($0.style)) }
    region.write(source, row: line, column: start)

    if let role, !shown.changed.isEmpty {
      let marked = roles.solid(role)
      var next = 0
      state.blocks[block].forEachGlyph(inRow: row) { glyph in
        guard let offset = glyph.offset else {
          return
        }
        while next < shown.changed.count, shown.changed[next].upperBound <= offset {
          next += 1
        }
        guard next < shown.changed.count, shown.changed[next].contains(offset) else {
          return
        }
        region.write(
          glyph.character == "\t"
            ? String(repeating: " ", count: glyph.cells) : String(glyph.character),
          at: TerminalPosition(column: start + glyph.column, row: line), style: marked)
      }
    }
  }
}
