/// The rows of an editor's text, kept from one drawing or event to the next, so that a key
/// in a long text lays out only the lines it changed.
///
/// A layout is kept for each way the text was last divided into rows: an editor that fills
/// up wraps one cell narrower, for its scroll indicator, than the same editor before.
struct EditorRows: Equatable, Sendable {
  private static let limit = 3

  /// The number of source lines laid out since the rows were made.
  private(set) var linesLaidOut = 0
  /// The layouts, the one asked for last at the end.
  private var layouts: [TextEditLayout] = []

  /// Rows that laid out as many lines hold the same layouts, so two states are compared
  /// without reading a long text's rows.
  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.linesLaidOut == rhs.linesLaidOut
  }

  /// `text` divided into `lines`, laid out anew where it differs from what was kept.
  mutating func layout(of text: String, lines: TextEditLines) -> TextEditLayout {
    if let index = layouts.lastIndex(where: { $0.lines == lines }) {
      var layout = layouts.remove(at: index)
      linesLaidOut += layout.update(to: text)
      keep(layout)
    } else {
      let layout = TextEditLayout(text, lines: lines)
      linesLaidOut += layout.lineCount
      keep(layout)
    }
    return layouts[layouts.count - 1]
  }

  /// Takes the layouts of `other`, which another owner of the same text laid out, so that
  /// they are not laid out again here.
  mutating func adopt(_ other: Self) {
    for layout in other.layouts {
      layouts.removeAll { $0.lines == layout.lines }
      keep(layout)
    }
  }

  private mutating func keep(_ layout: TextEditLayout) {
    if layouts.count == Self.limit {
      layouts.removeFirst()
    }
    layouts.append(layout)
  }
}

/// The text an editor draws, which is its own less the ranges `decor` hides and with the
/// ghost after its end, and the lines of the one among the lines of the other.
struct EditorSurface: Equatable {
  /// Line breaks a hidden range takes: the first drawn line numbered past them, how many
  /// they are, and the drawn line that shows what is left of their lines.
  private struct Join: Equatable {
    var line: Int
    var count: Int
    var shownOn: Int
  }

  /// The program's text as `decor` has it drawn, which the caret moves over.
  let decorated: DecoratedText
  /// The text drawn: the decorated one, then the ghost.
  let text: String
  /// The ghost, empty without one.
  let ghost: String
  /// The number of source lines of the drawn text.
  let lineCount: Int
  /// The lines of the program's text that hiding joined to the drawn line before them.
  private let joins: [Join]

  init(_ source: String, decorations: [EditorDecor], ghost: String) {
    let decorated = DecoratedText(source, decorations: decorations)
    self.decorated = decorated
    self.ghost = ghost
    text = ghost.isEmpty ? decorated.text : decorated.text + ghost
    let breaks = { (bytes: Substring.UTF8View) in
      bytes.reduce(0) { $1 == UInt8(ascii: "\n") ? $0 + 1 : $0 }
    }
    lineCount = 1 + breaks(Substring(text).utf8)

    var joins: [Join] = []
    var drawnLine = 0
    var end = 0
    var startsLine = true
    for range in decorated.hiddenBytes {
      let before = Substring(source.utf8.prefix(range.lowerBound).dropFirst(end))
      drawnLine += breaks(before.utf8)
      startsLine = before.isEmpty ? startsLine : before.utf8.last == UInt8(ascii: "\n")
      let inside = Substring(
        source.utf8.prefix(range.upperBound).dropFirst(range.lowerBound))
      let count = breaks(inside.utf8)
      // Whole lines hidden leave the next line's number on the drawn line they were on.
      let wholeLines = startsLine && inside.utf8.last == UInt8(ascii: "\n")
      if count > 0 {
        let line = wholeLines ? drawnLine : drawnLine + 1
        joins.append(Join(line: line, count: count, shownOn: drawnLine))
      }
      end = range.upperBound
    }
    self.joins = joins
  }

  /// The number, in the program's text, of the drawn line `line`.
  func sourceLine(ofDrawn line: Int) -> Int {
    joins.reduce(line) { $1.line <= line ? $0 + $1.count : $0 }
  }

  /// The drawn line that shows the line `line` of the program's text, or the one after it
  /// when it is hidden.
  func drawnLine(ofSource line: Int) -> Int {
    var taken = 0
    for join in joins {
      let first = join.line + taken
      if line < first {
        break
      }
      if line < first + join.count {
        return join.shownOn
      }
      taken += join.count
    }
    return line - taken
  }
}
