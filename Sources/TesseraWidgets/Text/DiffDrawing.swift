@_spi(Kinds) import TesseraCore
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

  private static let black = TerminalRGBColor(red: 0, green: 0, blue: 0)
  private static let white = TerminalRGBColor(red: 255, green: 255, blue: 255)

  let state: DiffState
  /// Whether the first column is left to the mark of the focus.
  var isMarked = false
  let environment: EnvironmentValues

  private var roles: StyleRoles { environment.styleRoles }
  private var charset: Charset { environment.charset }
  private var words: Wording.Diff { environment.wording.diff }

  /// Writes `row` of the diff on `line` of `region`.
  func draw(_ row: Int, to region: inout RenderRegion, line: Int) {
    Self.onRow?()
    guard state.rows.indices.contains(row) else {
      write(
        words.noChanges, to: &region, column: 0, line: line,
        room: region.bounds.size.columns)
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
          words.noNewline, to: &region, column: start, line: line,
          room: column.cells.upperBound - start)
      }
      divide(&region, line: line)
    case .binary:
      write(
        words.binaryFilesDiffer, to: &region, column: state.gutterWidth, line: line,
        room: region.bounds.size.columns - state.gutterWidth)
    case .file(let path):
      drawGap(path, to: &region, line: line)
    case .moved(let isCopy, let from, let to):
      let arrow = charset == .ascii ? " -> " : " → "
      let change = "\(from)\(arrow)\(to)"
      drawGap(
        isCopy ? words.copied(change) : words.renamed(change), to: &region, line: line)
    case .gap(let skipped, let heading):
      let separator = charset == .ascii ? " - " : " · "
      let count = skipped.map(words.unchanged)
      drawGap(
        [count, heading].compactMap(\.self).joined(separator: separator), to: &region,
        line: line)
    }
  }

  /// Writes the bar under the lines of every column.
  func drawBar(isFocused: Bool, to region: inout RenderRegion, line: Int) {
    let bar = state.sideways.bar(
      isFocused: isFocused, on: environment.defaultStyle.background, in: environment)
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

  /// The colour `color` has on screen, where that is known. One of the terminal's own 16 is
  /// what the terminal reports for it, and at 256 colours an exact colour rounds to the
  /// entry of the palette nearest it.
  private func shown(_ color: Color) -> TerminalRGBColor? {
    guard case .rgb = color, roles.inputs.depth == .indexed256,
      case .indexed(let index) = color.resolved(for: .indexed256)
    else {
      return roles.rgb(of: color)
    }
    let entry = rgbForXterm256Index(index)
    return TerminalRGBColor(red: entry.red, green: entry.green, blue: entry.blue)
  }

  /// `color` as text on `fill`: where at 256 colours it falls under 4.5:1 there, the first
  /// step from it towards white, or black on a light background, that does not.
  private func lifted(_ color: Color, on fill: TerminalRGBColor) -> Color {
    guard roles.inputs.depth == .indexed256, let background = roles.inputs.background,
      let seen = shown(color), seen.contrast(with: fill) < 4.5,
      let own = roles.rgb(of: color)
    else {
      return color
    }
    let end = isDark(background) ? Self.white : Self.black
    for percent in stride(from: 10, to: 100, by: 10) {
      let mixed = own.mixed(with: end, percent: percent)
      let step = Color.rgb(mixed.red, mixed.green, mixed.blue)
      if let seen = shown(step), seen.contrast(with: fill) >= 4.5 {
        return step
      }
    }
    return .rgb(end.red, end.green, end.blue)
  }

  /// Draws in `primary` what cannot be read on `fill`: the greys, which are read against the
  /// background alone, and any syntax colour under 4.5:1 on the fill that `primary` reads
  /// better than.
  ///
  /// The answer is the colour for text that has none of its own, where `primary` had to be
  /// lifted to be read.
  private func keepReadable(
    _ roles: inout StyleRoles, on fill: TerminalRGBColor
  ) -> Color? {
    // `primary` is as a rule the terminal's own foreground.
    let primary = roles[.primary].foreground
    let colour = lifted(primary, on: fill)
    guard let target = shown(colour)?.contrast(with: fill) else {
      return nil
    }
    let greys: [StyleRole] = [.secondary, .syntaxComment, .syntaxPunctuation]
    let colours: [StyleRole] = [
      .syntaxConstant, .syntaxFunction, .syntaxKeyword, .syntaxPlain, .syntaxString,
      .syntaxType,
    ]
    let faint = colours.filter { role in
      guard let has = shown(roles[role].foreground)?.contrast(with: fill) else {
        return false
      }
      return has < 4.5 && has < target
    }
    for role in greys + faint + (colour == primary ? [] : [.primary]) {
      var style = roles[role]
      style.foreground = colour
      style.attributes.remove(.dim)
      roles.override(role, with: style)
    }
    return colour == primary ? nil : colour
  }

  /// One part of `shown` in its column: the gutter, the source and the fill behind them.
  /// Draws the part inside the cells of its column, so a column too narrow for its gutter
  /// is cut at its edge.
  private func draw(
    _ shown: DiffState.Line, part: Int, in block: Int,
    to region: inout RenderRegion, line: Int
  ) {
    let cells = state.columns[block].cells
    region.with(Rect(column: cells.lowerBound, row: line, columns: cells.count, rows: 1))
    {
      draw(shown, part: part, in: block, toColumn: &$0)
    }
  }

  private func draw(
    _ shown: DiffState.Line, part: Int, in block: Int,
    toColumn region: inout RenderRegion
  ) {
    let column = state.columns[block]
    // Where the gutter starts among the column's own cells.
    let edge = column.gutter - column.cells.lowerBound
    let role: StyleRole? =
      switch shown.kind {
      case .added: .success
      case .removed: .error
      case .context: nil
      }
    let fill = role.flatMap { lineFill(of: $0) }
    // The mark of the focus takes the place of the line's fill.
    let marked = isMarked && column.gutter == 0 ? 1 : 0
    if let fill {
      region.fill(
        Cell(character: " ", style: Style(background: fill)),
        in: Rect(
          column: marked, row: 0, columns: max(column.cells.count - marked, 0), rows: 1))
    }
    // The shorter line of a pair keeps its fill under the other's further rows.
    guard let row = state.row(ofLine: shown.index, part: part, in: block) else {
      return
    }

    var environment = environment
    var plain: Color?
    var tone = role.map { roles[$0] }
    if let fill, let behind = roles.rgb(of: fill) {
      plain = keepReadable(&environment.styleRoles, on: behind)
      if let own = tone?.foreground {
        tone?.foreground = lifted(own, on: behind)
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
    let label =
      String(repeating: " ", count: max(state.digits - number.count, 0)) + number + " "
    gutter.append(String(label.prefix(marked)), tone ?? roles[.secondary])
    gutter.append(String(label.dropFirst(marked)), filled(tone ?? roles[.secondary]))
    // A wrapped line says on its first row only that it came or went.
    switch shown.kind {
    case .added where part == 0: gutter.append("+", filled(tone ?? Style()))
    case .removed where part == 0: gutter.append("-", filled(tone ?? Style()))
    case .added, .removed: gutter.append(" ", filled(Style()))
    case .context:
      gutter.append(GlyphMark.rail.glyph(in: charset).text, filled(roles[.border]))
    }
    gutter.append(" ", filled(Style()))
    region.write(gutter, row: 0, column: edge)
    let start = edge + state.gutterWidth
    var source = CodeDrawing(state: state.blocks[block], environment: environment).source(
      row)
    source.runs = source.runs.map { RowRun(text: $0.text, style: filled($0.style)) }
    region.write(source, row: 0, column: start)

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
          at: TerminalPosition(column: start + glyph.column, row: 0), style: marked)
      }
    }
  }
}
