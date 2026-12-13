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

  /// `spans` cut after the last whole word that fits in `limit` rows of `width` cells, with a
  /// line break after it and the rest of the text behind it, so that a tail cut ends the last
  /// row after its last whole word and not in the middle of the next one.
  ///
  /// The spans stay as they are when everything fits, when no whole word fits, and when the
  /// word that follows is wider than a row, which breaks by character and fills the row.
  private static func endingAtWord(
    _ spans: [TextSpan], within limit: Int, rowsOf width: Int
  ) -> [TextSpan] {
    guard width > 0, rows(of: spans, in: width) > limit else {
      return spans
    }
    let characters = spans.flatMap(\.content)
    func isBreak(_ character: Character) -> Bool {
      character == " " || character.isNewline
    }
    // The offsets just after a word, in order, where text follows the spaces after them.
    var boundaries: [Int] = []
    var textAhead = false
    for offset in characters.indices.reversed() {
      if !isBreak(characters[offset]) {
        textAhead = true
      } else if textAhead, offset > 0, !isBreak(characters[offset - 1]) {
        boundaries.append(offset)
      }
    }
    boundaries.reverse()
    var low = 0
    var high = boundaries.count
    while low < high {
      let middle = (low + high) / 2
      if rows(of: slice(spans, 0..<boundaries[middle]), in: width) <= limit {
        low = middle + 1
      } else {
        high = middle
      }
    }
    guard low > 0 else {
      return spans
    }
    let cut = boundaries[low - 1]
    var next = cut
    while isBreak(characters[next]) {
      next += 1
    }
    var end = next
    while end < characters.count, !isBreak(characters[end]) {
      end += 1
    }
    guard
      characters[next..<end].reduce(0, { $0 + max(Cell(character: $1).width, 0) })
        <= width
    else {
      return spans
    }
    var lineBreak = slice(spans, (cut - 1)..<cut)[0]
    lineBreak.content = "\n"
    return slice(spans, 0..<cut) + [lineBreak] + slice(spans, next..<characters.count)
  }

  /// The rows `spans` take in `width` cells without a row limit.
  private static func rows(of spans: [TextSpan], in width: Int) -> Int {
    var state: Void = ()
    return Self.core(spans).sizeThatFits(
      ProposedSize(width: width, height: nil), state: &state,
      environment: EnvironmentValues()
    ).rows
  }

  /// The part of `spans` between the character offsets in `range`, each span cut to it.
  private static func slice(_ spans: [TextSpan], _ range: Range<Int>) -> [TextSpan] {
    var result: [TextSpan] = []
    var start = 0
    for span in spans {
      let count = span.content.count
      let lower = max(range.lowerBound, start)
      let upper = min(range.upperBound, start + count)
      if lower < upper {
        var piece = span
        piece.content = String(
          span.content.dropFirst(lower - start).prefix(upper - lower))
        result.append(piece)
      }
      start += count
    }
    return result
  }

  /// The core text of `spans`, with its cut mark standing against the words it joins.
  private static func core(_ spans: [TextSpan]) -> TesseraCore.Text {
    var text = TesseraCore.Text(spans)
    text.dropsSpacesBesideMark = true
    return text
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
          text: Self.core(directories(of: line, within: width, environment)), limit: 1)
      }
    }
    var broken = drawn
    if wrap == .char, let width {
      broken = Self.broken(drawn, every: width)
    }
    if limit == 1 {
      broken = directories(of: broken, within: width, environment)
    }
    if let limit, let width, wrap != .char, environment.truncationMode == .tail {
      broken = Self.endingAtWord(broken, within: limit, rowsOf: width)
    }
    return [Block(text: Self.core(broken), limit: limit)]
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
        cap.content = " " + SpanGlyphs.keycap(span.content, in: environment.charset) + " "
        drawn.append(cap)
      case .icon:
        var icon = span
        icon.form = nil
        let glyph = SpanGlyphs.icon(span.content, in: environment.charset)
        icon.content = glyph ?? ""
        drawn.append(icon)
        let next = spans.indices.contains(index + 1) ? spans[index + 1].content : ""
        if glyph != nil, !next.hasPrefix(" ") {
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
        plain.content = SpanGlyphs.withoutPrivateUse(span.content)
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

/// The glyphs a span's form draws: the key glyphs of a keycap and the icons of an icon span.
///
/// Stand-in for the shared glyph tables: the key glyph table of the kbd page and the icon
/// catalog, which the shared tables hold once they exist.
private enum SpanGlyphs {
  /// The key ids of the kbd page's table, each with its glyph and its ASCII word.
  private static let keys: [String: (glyph: String, ascii: String)] = [
    "ctrl": ("⌃", "ctrl"), "control": ("⌃", "ctrl"),
    "alt": ("⌥", "alt"), "option": ("⌥", "alt"), "opt": ("⌥", "alt"),
    "shift": ("⇧", "shift"),
    "cmd": ("⌘", "cmd"), "command": ("⌘", "cmd"), "meta": ("⌘", "cmd"),
    "super": ("⌘", "cmd"), "win": ("⌘", "cmd"),
    "up": ("↑", "^"), "down": ("↓", "v"), "left": ("←", "<"), "right": ("→", ">"),
    "pageup": ("⇞", "pgup"), "pagedown": ("⇟", "pgdn"),
    "home": ("↖", "home"), "end": ("↘", "end"),
    "enter": ("⏎", "enter"), "return": ("⏎", "enter"),
    "esc": ("esc", "esc"), "escape": ("esc", "esc"),
    "tab": ("⇥", "tab"),
    "backspace": ("⌫", "bksp"),
    "delete": ("⌦", "del"), "del": ("⌦", "del"),
    "space": ("space", "space"),
  ]

  /// The icons a span draws by codepoint: the Unicode glyph and the ASCII glyph of the
  /// catalog name the codepoint belongs to, `nil` where the catalog draws none.
  private static let icons: [Unicode.Scalar: (unicode: String?, ascii: String)] = [
    "\u{F00C}": ("✔", "[ok]"),
    "\u{F07B}": (nil, "[D]"),
  ]

  /// The keycap text of `content`: a `+`-joined id with no spaces spelled by its keys'
  /// glyphs, any other text as written.
  static func keycap(_ content: String, in charset: Charset) -> String {
    guard !content.contains(" ") else {
      return content
    }
    let parts = content.split(separator: "+", omittingEmptySubsequences: false)
      .map { part -> (text: String, isWord: Bool) in
        let id = part.lowercased()
        if let key = keys[id] {
          return (charset == .ascii ? key.ascii : key.glyph, true)
        }
        if part.count == 1 || (id.first == "f" && Int(id.dropFirst()) != nil) {
          return (part.uppercased(), false)
        }
        return (String(part), false)
      }
    if charset == .ascii, parts.contains(where: \.isWord) {
      return parts.map(\.text).joined(separator: "+")
    }
    return parts.map(\.text).joined()
  }

  /// The glyph an icon span of `content` draws in `charset`, `nil` for a codepoint no
  /// catalog name lists, drawn as nothing outside the Nerd Font charset.
  static func icon(_ content: String, in charset: Charset) -> String? {
    guard let scalar = content.unicodeScalars.first, let icon = icons[scalar] else {
      return nil
    }
    return charset == .ascii ? icon.ascii : icon.unicode
  }

  /// `text` without its private-use characters, which draw nothing outside the Nerd Font
  /// charset.
  static func withoutPrivateUse(_ text: String) -> String {
    guard text.unicodeScalars.contains(where: isPrivateUse) else {
      return text
    }
    var scalars = String.UnicodeScalarView()
    scalars.append(contentsOf: text.unicodeScalars.filter { !isPrivateUse($0) })
    return String(scalars)
  }

  private static func isPrivateUse(_ scalar: Unicode.Scalar) -> Bool {
    (0xE000...0xF8FF).contains(scalar.value)
  }
}
