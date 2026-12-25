/// The rows of an editor's text, kept from one drawing or event to the next, so that a key
/// in a long text lays out only the lines it changed.
///
/// A layout is kept for each way the text was divided into rows: an editor that fills up
/// wraps one cell narrower, for its scroll indicator, than the same editor before, and a
/// stack asks an editor beside another view for several widths in one layout pass.
///
/// The number kept is the most one round ever asked for, so none a pass needs is laid out
/// again at the next one. A round ends when the editor draws or scrolls to its caret. The
/// layouts share their lines' characters, and each adds only where its rows end.
struct EditorRows: Equatable, Sendable {
  private struct Kept: Sendable {
    var layout: TextEditLayout
    /// The last round that asked for the layout.
    var round: Int
  }

  /// The number of source lines laid out since the rows were made.
  private(set) var linesLaidOut = 0
  /// The layouts, the one asked for last at the end.
  private var kept: [Kept] = []
  private var round = 0
  private var capacity = 1

  /// Rows that laid out as many lines hold the same text's rows, so two states are compared
  /// without reading a long text's rows.
  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.linesLaidOut == rhs.linesLaidOut
  }

  /// `text` divided into `lines`, laid out anew where it differs from what was kept. Places in
  /// a layout are bytes, so another spelling of the same letters is another text.
  mutating func layout(of text: String, lines: TextEditLines) -> TextEditLayout {
    if let index = kept.lastIndex(where: { $0.layout.lines == lines }) {
      var entry = kept.remove(at: index)
      linesLaidOut += entry.layout.update(to: text)
      entry.round = round
      kept.append(entry)
    } else {
      let layout =
        kept.last { $0.layout.text.hasSameBytes(as: text) }?.layout.rewrapped(to: lines)
        ?? TextEditLayout(text, lines: lines)
      linesLaidOut += layout.lineCount
      keep(Kept(layout: layout, round: round))
    }
    return kept[kept.count - 1].layout
  }

  /// Ends the round, after which the layouts it did not ask for may make room for others.
  mutating func endRound() {
    capacity = max(capacity, kept.count { $0.round == round })
    round += 1
  }

  /// Takes the layouts of `other`, which another owner of the same `text` laid out, so that
  /// they are not laid out again here.
  mutating func adopt(_ other: Self, of text: String) {
    capacity = max(capacity, other.capacity)
    for entry in other.kept {
      let lines = entry.layout.lines
      if let index = kept.lastIndex(where: { $0.layout.lines == lines }) {
        if !kept[index].layout.text.hasSameBytes(as: text) {
          kept[index].layout = entry.layout
        }
      } else {
        keep(Kept(layout: entry.layout, round: round - 1))
      }
    }
  }

  /// Adds `entry` in the place of the layout asked for longest ago among those this round
  /// has not asked for, once as many are kept as a round has needed.
  private mutating func keep(_ entry: Kept) {
    if kept.count >= capacity, let stale = kept.firstIndex(where: { $0.round != round }) {
      kept.remove(at: stale)
    }
    kept.append(entry)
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
