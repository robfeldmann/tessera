import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

/// The drawing of a ``Text``: its spans laid out in the cells of the width it is offered.
///
/// The leaf prepares the spans for the width, then lets core `Text` break, clamp and cut
/// them: it draws the keycaps, icons and paths of the spans' forms, breaks a character-wrapped
/// text itself, keeps each line of an unwrapped text on one row, and takes the primary role
/// as the style the text inherits where nothing around it set one.
struct TextLeaf: LeafView {
  /// One piece of the text that core `Text` lays out on its own: a whole wrapped text, or
  /// one line of an unwrapped one, with the rows it may take.
  private struct Block {
    var text: TesseraCore.Text
    var limit: Int?
  }

  /// The cells of a `measure: prose` line.
  private static let proseWidth = 80

  /// The ids the key table names, which spell as their glyph or word in a keycap.
  private static let namedKeys = Set(KeyGlyph.ids)

  var spans: [TextSpan]
  var wrap: TextWrap?
  var truncation: Truncation?
  var lineLimit: Int?
  var measure: TextMeasure?

  /// Whether each source line keeps one row: `wrap: none`, and a text that is cut with no
  /// breaking mode or row limit of its own.
  private var keepsLines: Bool {
    wrap == TextWrap.none || (wrap == nil && truncation != nil && lineLimit == nil)
  }

  // MARK: Measuring

  private static func width(of spans: [TextSpan]) -> Int {
    spans.reduce(0) { $0 + width(of: $1.content) }
  }

  private static func width(of text: String) -> Int {
    text.reduce(0) { $0 + max(Cell(character: $1).width, 0) }
  }

  /// `spans` with a line break wherever a row of `width` cells fills: breaking anywhere, a
  /// space that would open a row dropped, and a keycap moved whole to the next row.
  private static func broken(_ spans: [TextSpan], every width: Int) -> [TextSpan] {
    guard width > 0 else {
      return spans
    }
    var result = spans
    var column = 0
    for index in spans.indices {
      result[index].content = ""
      if spans[index].form == .keycap {
        let cap = Self.width(of: spans[index].content)
        if column + cap > width, column > 0 {
          result[index].content = "\n"
          column = 0
        }
        result[index].content += spans[index].content
        column += cap
        continue
      }
      for character in spans[index].content {
        if character == "\n" || character == "\r\n" {
          result[index].content.append(character)
          column = 0
          continue
        }
        let cells = max(Cell(character: character).width, 0)
        if column + cells > width, column > 0 {
          result[index].content.append("\n")
          column = 0
          if character == " " {
            continue
          }
        }
        result[index].content.append(character)
        column += cells
      }
    }
    return result
  }

  // MARK: Glyphs

  /// The keycap text of `content`: a `+`-joined chord with no spaces spelled key by key by the
  /// key table, any other text as written. In ASCII a chord with a named key keeps its `+`.
  private static func chord(
    _ content: String, in charset: Charset, asciiWords: KbdAsciiWords
  ) -> String {
    guard !content.contains(" ") else {
      return content
    }
    let parts = content.split(separator: "+", omittingEmptySubsequences: false)
      .map(String.init)
    let isNamed = parts.contains { namedKeys.contains($0.lowercased()) }
    let separator = charset == .ascii && isNamed ? "+" : ""
    return parts.map { KeyGlyph.label($0, in: charset, asciiWords: asciiWords) }
      .joined(separator: separator)
  }

  /// The icon an icon span of `content` draws in `charset`, without the gap after it: the
  /// glyph of the icon its codepoint names, and a codepoint no icon names as written under a
  /// Nerd Font and as nothing in any other charset.
  private static func icon(_ content: String, in charset: Charset) -> String {
    guard let scalar = content.unicodeScalars.first else {
      return ""
    }
    guard let name = IconName(nerdFont: scalar) else {
      return charset == .nerdFont ? content : ""
    }
    let glyph = name.glyph(in: charset)
    return glyph.endsInGap ? String(glyph.text.dropLast()) : glyph.text
  }

  /// `text` without its private-use characters outside a Nerd Font, where they draw nothing.
  private static func withoutPrivateUse(_ text: String, in charset: Charset) -> String {
    guard charset != .nerdFont,
      text.unicodeScalars.contains(where: { (0xE000...0xF8FF).contains($0.value) })
    else {
      return text
    }
    var scalars = String.UnicodeScalarView()
    scalars.append(
      contentsOf: text.unicodeScalars.filter { !(0xE000...0xF8FF).contains($0.value) })
    return String(scalars)
  }

  /// The core text of `spans`, cut as a kind that shows words cuts: ending a clamped text
  /// after its last whole word, with the mark against the words it joins and in the style of
  /// the span it falls in. A text that breaks anywhere is cut anywhere too.
  private func core(_ spans: [TextSpan]) -> TesseraCore.Text {
    var text = TesseraCore.Text(spans)
    text.cutsAtWords = wrap != .char
    return text
  }

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    let width = cells(offered: proposal.width)
    let environment = adjusted(environment)
    var size = TerminalSize(columns: 0, rows: 0)
    for block in blocks(width: width, environment: environment) {
      let fitted = fit(block, width: width, height: proposal.height, environment)
      size = TerminalSize(
        columns: max(size.columns, fitted.columns), rows: size.rows + fitted.rows)
    }
    return size
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    let bounds = region.bounds.size
    let width = cells(offered: bounds.columns) ?? bounds.columns
    let environment = adjusted(environment)
    var row = 0
    for block in blocks(width: width, environment: environment) {
      guard row < bounds.rows else {
        break
      }
      let rows = fit(block, width: width, height: bounds.rows - row, environment).rows
      let area = Rect(
        origin: TerminalPosition(column: 0, row: row),
        size: TerminalSize(columns: width, rows: rows))
      region.with(area) { part in
        var blockState: Void = ()
        block.text.render(
          in: &part, state: &blockState,
          environment: limited(environment, to: block.limit))
      }
      row += rows
    }
  }

  // MARK: Environment

  /// The width the text lays out in when `offered` cells are on offer: capped at the prose
  /// measure when it has one.
  private func cells(offered: Int?) -> Int? {
    guard measure == .prose else {
      return offered
    }
    return min(offered ?? Self.proseWidth, Self.proseWidth)
  }

  /// The environment the text draws in: the primary role under whatever style an ancestor
  /// set, and the cut the text asks for.
  private func adjusted(_ environment: EnvironmentValues) -> EnvironmentValues {
    var environment = environment
    environment.defaultStyle = environment.styleRoles[.primary].merging(
      environment.defaultStyle)
    if let truncation {
      environment.truncationMode =
        switch truncation {
        case .end: .tail
        case .middle: .middle
        case .start: .head
        }
    }
    return environment
  }

  private func limited(_ environment: EnvironmentValues, to limit: Int?)
    -> EnvironmentValues
  {
    var environment = environment
    environment.lineLimit = limit
    return environment
  }

  private func fit(
    _ block: Block, width: Int?, height: Int?, _ environment: EnvironmentValues
  ) -> TerminalSize {
    var state: Void = ()
    return block.text.sizeThatFits(
      ProposedSize(width: width, height: height), state: &state,
      environment: limited(environment, to: block.limit))
  }

  // MARK: Blocks

  /// The rows a `lines` limit leaves: none for zero, and the environment's own when the
  /// text sets none.
  private func rowLimit(_ environment: EnvironmentValues) -> Int? {
    guard let lineLimit else {
      return environment.lineLimit
    }
    return lineLimit > 0 ? lineLimit : nil
  }

  private func blocks(width: Int?, environment: EnvironmentValues) -> [Block] {
    let drawn = drawnSpans(environment)
    let limit = rowLimit(environment)
    if keepsLines {
      var lines = lines(of: drawn)
      if let limit, lines.count > limit {
        lines.removeLast(lines.count - limit)
      }
      return lines.map { line in
        Block(
          text: core(directories(of: line, within: width, environment)), limit: 1)
      }
    }
    var broken = drawn
    if wrap == .char, let width {
      broken = Self.broken(drawn, every: width)
    }
    if limit == 1 {
      broken = directories(of: broken, within: width, environment)
    }
    return [Block(text: core(broken), limit: limit)]
  }

  /// The spans split into one run of spans for each source line.
  private func lines(of spans: [TextSpan]) -> [[TextSpan]] {
    var lines: [[TextSpan]] = [[]]
    for span in spans {
      let parts = span.content.split(separator: "\n", omittingEmptySubsequences: false)
      for (index, part) in parts.enumerated() {
        if index > 0 {
          lines.append([])
        }
        var piece = span
        piece.content = String(part)
        lines[lines.count - 1].append(piece)
      }
    }
    return lines
  }

  // MARK: Forms

  /// The spans as they draw: keycaps padded and spelled, icons followed by their gap, paths
  /// split at their last `/`, and a private-use character that no icon draws gone.
  private func drawnSpans(_ environment: EnvironmentValues) -> [TextSpan] {
    var drawn: [TextSpan] = []
    for (index, span) in spans.enumerated() {
      switch span.form {
      case .keycap:
        var cap = span
        cap.content = Keycap.padded(
          Self.chord(
            span.content, in: environment.charset,
            asciiWords: environment.kindLooks.kbdAsciiWords))
        drawn.append(cap)
      case .icon:
        var icon = span
        icon.form = nil
        icon.content = Self.icon(span.content, in: environment.charset)
        drawn.append(icon)
        let next = spans.indices.contains(index + 1) ? spans[index + 1].content : ""
        if !icon.content.isEmpty, !next.hasPrefix(" ") {
          drawn.append(TextSpan(" ", style: span.style))
        }
      case .path:
        guard let slash = span.content.lastIndex(of: "/") else {
          var name = span
          name.form = nil
          drawn.append(name)
          break
        }
        let end = span.content.index(after: slash)
        var directories = span
        directories.content = String(span.content[..<end])
        directories.look = .role(.secondary)
        var name = span
        name.content = String(span.content[end...])
        name.form = nil
        drawn.append(directories)
        if !name.content.isEmpty {
          drawn.append(name)
        }
      case nil:
        var plain = span
        plain.content = Self.withoutPrivateUse(span.content, in: environment.charset)
        drawn.append(plain)
      }
    }
    return drawn
  }

  /// `line` with whole leading directories of its first path replaced by one `…/` while the
  /// line is wider than `width` and the cut is in the middle.
  private func directories(
    of line: [TextSpan], within width: Int?, _ environment: EnvironmentValues
  ) -> [TextSpan] {
    guard environment.truncationMode == .middle, let width,
      let index = line.firstIndex(where: { $0.form == .path }),
      Self.width(of: line) > width
    else {
      return line
    }
    let mark = environment.charset == .ascii ? "~/" : "…/"
    let parts = line[index].content.split(
      separator: "/", omittingEmptySubsequences: false
    )
    .dropLast()
    var result = line
    for dropped in parts.indices.map({ $0 + 1 }) {
      result[index].content = mark + parts.dropFirst(dropped).map { $0 + "/" }.joined()
      if Self.width(of: result) <= width {
        break
      }
    }
    return result
  }
}
