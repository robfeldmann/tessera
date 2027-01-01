@_spi(Kinds) import TesseraCore
import TesseraTerminalBuffer

/// What a node of ``ANSIText`` keeps: the output as read, how far it is scrolled, and whether
/// its preview is open.
///
/// Output that grows is read on from where it ended, and only its new lines are measured and
/// wrapped. Telling that it goes on from the last one, and copying what is kept, still take
/// time that grows with the whole output.
package struct ANSITextState: Equatable, Sendable {
  private(set) var lines = ANSITextLines()
  /// The most columns a line takes, as the program last said.
  private(set) var cols: Int?
  /// The lines a preview shows, while the program asks for one.
  private(set) var previewLines: Int?
  private(set) var opening: Opening?
  /// Whether the program asks for the end to stay in view.
  private(set) var follows = false
  /// Whether the end is in view and stays there, which is only so while ``follows``.
  private(set) var isFollowing = false
  /// The top row while the end is not followed.
  private(set) var place = ANSITextPlace()
  /// The lines that were there when the reader left the end, or have been in view since.
  private(set) var seen = 0
  /// Whether rows were out of sight at the last layout, which makes the view one a reader
  /// scrolls.
  private(set) var overflows = false
  /// Whether the view was last laid out with lines behind a preview, which makes it a Tab
  /// stop. Set by a layout, as ``overflows`` is, so that of the two neither takes the first
  /// focus before the other can.
  private(set) var hasLaidOutPreview = false
  /// The lines wrapped at the widths the view was last laid out at.
  var rows = ANSITextRowsCache()

  /// Whether the lines past the preview show.
  var isOpen: Bool {
    opening?.isOpen ?? false
  }

  /// The lines that came since the reader left the end and have not been in view.
  var newLines: Int {
    max(lines.count - seen, 0)
  }

  /// The lines a preview keeps back while it is closed, and that its row counts.
  var previewHidden: Int {
    previewLines.map { max(lines.count - $0, 0) } ?? 0
  }

  /// The lines shown: all of them, or those of a closed preview, the newest with
  /// ``follows``.
  var shown: Range<Int> {
    let count = lines.count
    guard let limit = previewLines, count > limit, !isOpen else {
      return 0..<count
    }
    return follows ? (count - limit)..<count : 0..<limit
  }

  /// What the rows in view are made of.
  private var content:
    (revision: Int, cols: Int?, previewLines: Int?, isOpen: Bool, follows: Bool)
  {
    (lines.revision, cols, previewLines, isOpen, follows)
  }

  /// What the row that shows or folds the lines past the preview says.
  func previewWords(in wording: Wording) -> String {
    guard !isOpen else {
      return wording.lines.showLess
    }
    return (follows ? wording.lines.earlier : wording.lines.more)(previewHidden)
  }

  /// The row a view that got taller draws at its top, above the one it holds, having too
  /// few rows below that one; `nil` where it draws the held row.
  ///
  /// A resize alone leaves the held row, so that the view shows the same rows once it
  /// shrinks back. A change of ``content`` can give the view the room to move down to it,
  /// so the drawn row is held from then on: look before the change.
  private mutating func rowDrawnAbove(in geometry: LaidOutGeometry?) -> ANSITextPlace? {
    guard !isFollowing, let geometry else {
      return nil
    }
    let plan = plan(in: geometry)
    return plan.isHeldBack ? plan.place(of: plan.offset, in: self) : nil
  }

  /// Brings the state in line with `ansi`, and, once it is laid out, with its size.
  mutating func reconcile(with ansi: ANSIText, geometry: LaidOutGeometry?) {
    let drawn = rowDrawnAbove(in: geometry)
    let before = content
    if lines.read(ansi.text) {
      seen = lines.count
    }
    cols = ansi.cols.flatMap { $0 > 0 ? $0 : nil }
    previewLines = ansi.preview.flatMap { $0.lines > 0 ? $0.lines : nil }
    if previewLines == nil {
      opening = nil
    } else if let binding = ansi.previewBinding {
      // The program holds it, so a press it did not take leaves nothing behind.
      opening = Opening(sent: binding.wrappedValue)
    } else {
      var opening = opening ?? Opening(sent: ansi.preview?.open)
      opening.take(ansi.preview?.open)
      self.opening = opening
    }
    if ansi.follows != follows {
      // Output that stops following stays where it is.
      if !ansi.follows, isFollowing, let geometry {
        let plan = plan(in: geometry)
        place = plan.place(of: plan.offset, in: self)
      }
      follows = ansi.follows
      isFollowing = follows
      seen = lines.count
    }
    if let drawn, content != before {
      place = drawn
    }
    hasLaidOutPreview = geometry != nil && previewHidden > 0
    guard let geometry else {
      overflows = false
      return
    }
    let plan = plan(in: geometry)
    overflows = plan.overflows
    // With every row in sight the end is, too.
    if !overflows, follows {
      isFollowing = true
    }
    if !isFollowing {
      seen = max(seen, plan.linesSeen(to: plan.offset))
    }
  }

  /// The plan of the view at the size it was last laid out, keeping the wrapped rows.
  mutating func plan(in geometry: LaidOutGeometry) -> ANSITextPlan {
    ANSITextPlan(
      self, width: geometry.size.columns, height: geometry.size.rows,
      marks: geometry.environment.scrollIndicatorVisibility == .automatic, rows: &rows)
  }

  /// Opens or folds the preview of the view laid out in `geometry`. Answers whether that
  /// changed anything.
  mutating func setOpen(_ isOpen: Bool, in geometry: LaidOutGeometry?) -> Bool {
    let drawn = rowDrawnAbove(in: geometry)
    guard opening?.choose(isOpen) == true else {
      return false
    }
    if let drawn {
      place = drawn
    }
    return true
  }

  /// Moves the rows of `plan` as `move` asks. Answers whether any moved.
  mutating func scroll(_ move: ANSITextMove, in plan: ANSITextPlan) -> Bool {
    let page = max(plan.viewport - 1, 1)
    let maximum = plan.maximumOffset
    let asked =
      switch move {
      case .down: plan.offset + 1
      case .end: maximum
      case .home: 0
      case .pageDown: plan.offset + page
      case .pageUp: plan.offset - page
      case .up: plan.offset - 1
      }
    let target = min(max(asked, 0), maximum)
    // Also with no row to move to: a view that got taller shows the end without following
    // it.
    if follows, !isFollowing, target == maximum {
      isFollowing = true
      return true
    }
    guard target != plan.offset else {
      return false
    }
    if isFollowing {
      seen = lines.count
      isFollowing = false
    }
    seen = max(seen, plan.linesSeen(to: target))
    place = plan.place(of: target, in: self)
    return true
  }
}

/// A move of the rows in view.
enum ANSITextMove: String, Sendable {
  case down
  case end
  case home
  case pageDown
  case pageUp
  case up
}

/// A row of the output, told by its line so that it stays the same row as the width or the
/// preview changes.
struct ANSITextPlace: Equatable, Sendable {
  /// The line, or -1 for the row above the first, and the count of lines for the row below
  /// the last.
  var line = -1
  /// The row of the line, from 0.
  var row = 0
}

// MARK: - Lines

/// The output and the cells each of its lines takes, read on from where it ended.
///
/// Two values are equal when the same readings made them, so that a long output is never
/// compared line by line.
struct ANSITextLines: Equatable, Sendable {
  private(set) var output = ANSIOutput()
  /// Counts the times the output was read from the top.
  private(set) var generation = 0
  /// Counts the readings that changed the lines.
  private(set) var revision = 0
  /// The cells of each line.
  private(set) var widths: [Int] = []
  /// The cells of the longest line.
  private(set) var longest = 0
  /// The lines measured since the value was made.
  private(set) var linesMeasured = 0
  /// The longest of the ended lines.
  private var longestEnded = 0

  var count: Int {
    output.lines.count
  }

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.generation == rhs.generation && lhs.revision == rhs.revision
  }

  /// Reads `text`, and measures the lines that are not as they were. Answers whether this
  /// is another output, not the one read before with more to it.
  ///
  /// A program that decodes all the bytes it has so far can end its text in half a
  /// character, which the next piece completes. A text that differs from the last one only
  /// in that one's last character is the same output.
  mutating func read(_ text: String) -> Bool {
    let before = output.text
    var isAnother = false
    let kept: Int
    switch output.update(to: text) {
    case .appended(let keeping):
      kept = keeping
    case .replaced:
      let shared = Substring(before.unicodeScalars.dropLast())
      isAnother = shared.isEmpty || !text.utf8.starts(with: shared.utf8)
      generation += 1
      longestEnded = 0
      kept = 0
    case .unchanged:
      return false
    }
    revision += 1
    widths.removeLast(widths.count - kept)
    for index in kept..<output.lines.count {
      let width = output.lines[index].reduce(0) { $0 + cellWidth(of: $1.content) }
      widths.append(width)
      linesMeasured += 1
      if index < output.endedCount {
        longestEnded = max(longestEnded, width)
      }
    }
    longest = max(longestEnded, output.endedCount < count ? widths[count - 1] : 0)
    return isAnother
  }

  /// Calls `body` with each character of the line at `index` wrapped at `columns`, the row
  /// of the line it falls in, and its style, while `body` answers `true`.
  ///
  /// A line breaks between any two characters, as a terminal breaks it.
  func walk(
    _ index: Int, columns: Int, _ body: (Character, _ row: Int, Style) -> Bool
  ) {
    var row = 0
    var column = 0
    for span in output.lines[index] {
      for character in span.content {
        let width = character.isASCII ? 1 : terminalCellWidth(of: String(character))
        if column + width > columns, column > 0 {
          row += 1
          column = 0
        }
        column += width
        guard body(character, row, span.style) else {
          return
        }
      }
    }
  }
}

// MARK: - Rows

/// The rows each line breaks into at one width, kept as the output grows.
struct ANSITextRows: Equatable, Sendable {
  /// The width lines break at.
  let columns: Int
  /// The rows up to the end of each line.
  private(set) var ends: [Int] = []
  /// The lines wrapped since the value was made.
  private(set) var linesWrapped = 0
  private var generation = 0
  private var revision = -1
  /// The lines that no more output changes, whose ends stand.
  private var settled = 0

  /// The rows of all the lines.
  var total: Int {
    ends.last ?? 0
  }

  init(columns: Int) {
    self.columns = columns
  }

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.columns == rhs.columns && lhs.generation == rhs.generation
      && lhs.revision == rhs.revision
  }

  /// Wraps the lines of `lines` that are not as they were.
  mutating func wrap(_ lines: ANSITextLines) {
    guard revision != lines.revision || generation != lines.generation else {
      return
    }
    if generation != lines.generation {
      settled = 0
      generation = lines.generation
    }
    revision = lines.revision
    ends.removeLast(ends.count - settled)
    var end = total
    for index in settled..<lines.count {
      var last = 0
      if lines.widths[index] > columns {
        lines.walk(index, columns: columns) { _, row, _ in
          last = row
          return true
        }
      }
      end += last + 1
      ends.append(end)
      linesWrapped += 1
    }
    settled = lines.output.endedCount
  }

  /// The first row of the line at `index`, and the row after the last for the count of
  /// lines.
  func start(of index: Int) -> Int {
    index == 0 ? 0 : ends[index - 1]
  }

  /// The line holding the row at `row`.
  func line(at row: Int) -> Int {
    var low = 0
    var high = ends.count
    while low < high {
      let middle = (low + high) / 2
      if ends[middle] > row {
        high = middle
      } else {
        low = middle + 1
      }
    }
    return low
  }
}

/// The rows of the output at the few widths a view is measured and drawn at: its own, one
/// less for the scroll mark, and another asked in passing.
struct ANSITextRowsCache: Equatable, Sendable {
  private static let limit = 3

  /// The widths kept, the last asked at the end.
  private(set) var kept: [ANSITextRows] = []

  /// The rows of `lines` at `columns`; `nil` when no line is longer, so each is one row and
  /// nothing need be wrapped.
  mutating func rows(of lines: ANSITextLines, columns: Int) -> ANSITextRows? {
    guard lines.longest > columns else {
      return nil
    }
    var rows: ANSITextRows
    if let index = kept.lastIndex(where: { $0.columns == columns }) {
      rows = kept.remove(at: index)
    } else {
      rows = ANSITextRows(columns: columns)
      if kept.count == Self.limit {
        kept.removeFirst()
      }
    }
    rows.wrap(lines)
    kept.append(rows)
    return rows
  }

  /// Takes the rows another owner of the same output wrapped.
  mutating func adopt(_ other: Self) {
    for rows in other.kept where !kept.contains(rows) {
      kept.removeAll { $0.columns == rows.columns }
      if kept.count == Self.limit {
        kept.removeFirst()
      }
      kept.append(rows)
    }
  }
}

// MARK: - The plan of a view

/// Which rows a view of one size shows, and where its scroll mark and preview row stand.
struct ANSITextPlan: Sendable {
  /// The width lines break at.
  let columns: Int
  /// The wrapped rows; `nil` when each line is one row.
  private let wrapped: ANSITextRows?
  /// The lines shown.
  let shown: Range<Int>
  /// The rows of the preview row above the output, 0 or 1.
  let lead: Int
  /// The rows of the preview row under the output, 0 or 1.
  let tail: Int
  /// The rows the output's shown lines take.
  let outputRows: Int
  /// The rows in view.
  let viewport: Int
  /// Whether rows are out of sight.
  let overflows: Bool
  /// Whether the last column holds the scroll mark.
  let marked: Bool
  /// The first row in view.
  private(set) var offset = 0
  /// Whether the view stands above the row it holds, having too few rows below that one.
  private(set) var isHeldBack = false

  /// The rows there are.
  var content: Int {
    lead + outputRows + tail
  }

  var maximumOffset: Int {
    max(content - viewport, 0)
  }

  /// The row in view that shows or folds the lines past a preview, counted from the top
  /// of the view; `nil` without such a row and while it is out of sight.
  var previewRow: Int? {
    guard lead + tail > 0 else {
      return nil
    }
    let row = (lead > 0 ? 0 : outputRows) - offset
    return (0..<viewport).contains(row) ? row : nil
  }

  /// The plan of `state` in `width` columns and `height` rows, `nil` for any height.
  init(
    _ state: ANSITextState, width: Int, height: Int?, marks: Bool,
    rows cache: inout ANSITextRowsCache
  ) {
    let shown = state.shown
    let hasRow = state.previewHidden > 0
    let lead = hasRow && state.follows ? 1 : 0
    let tail = hasRow && !state.follows ? 1 : 0
    func wrap(_ width: Int) -> (columns: Int, rows: ANSITextRows?, output: Int) {
      let columns = max(min(width, state.cols ?? width), 1)
      let wrapped = cache.rows(of: state.lines, columns: columns)
      let start = { (line: Int) in wrapped?.start(of: line) ?? line }
      return (columns, wrapped, start(shown.upperBound) - start(shown.lowerBound))
    }
    var wrapping = wrap(width)
    let overflows = height.map { lead + wrapping.output + tail > $0 } ?? false
    let marked = overflows && marks && width > 1
    if marked {
      wrapping = wrap(width - 1)
    }
    self.shown = shown
    self.lead = lead
    self.tail = tail
    self.overflows = overflows
    self.marked = marked
    columns = wrapping.columns
    wrapped = wrapping.rows
    outputRows = wrapping.output
    viewport = min(lead + wrapping.output + tail, height ?? .max)
    guard !state.isFollowing else {
      offset = maximumOffset
      return
    }
    let held = max(row(of: state.place), 0)
    offset = min(held, maximumOffset)
    isHeldBack = held > maximumOffset
  }

  /// How many of the output's lines have been in view once `offset` is the first row.
  func linesSeen(to offset: Int) -> Int {
    let last = min(offset + viewport - 1 - lead, outputRows - 1)
    guard last >= 0 else {
      return 0
    }
    return line(at: start(of: shown.lowerBound) + last) + 1
  }

  /// The first row of the line at `index`, counted in the output.
  func start(of index: Int) -> Int {
    wrapped?.start(of: index) ?? index
  }

  /// The line holding the output's row at `row`.
  func line(at row: Int) -> Int {
    wrapped?.line(at: row) ?? row
  }

  /// The row of the content where `place` stands.
  private func row(of place: ANSITextPlace) -> Int {
    if place.line < 0 {
      return 0
    }
    if place.line >= shown.upperBound {
      return lead + outputRows
    }
    if place.line < shown.lowerBound {
      return lead
    }
    let rows = start(of: place.line + 1) - start(of: place.line)
    return lead + start(of: place.line) - start(of: shown.lowerBound)
      + min(place.row, rows - 1)
  }

  /// The place of the content's row at `offset`.
  func place(of offset: Int, in state: ANSITextState) -> ANSITextPlace {
    if offset < lead {
      return ANSITextPlace()
    }
    let row = offset - lead + start(of: shown.lowerBound)
    if row >= start(of: shown.upperBound) {
      return ANSITextPlace(line: shown.upperBound, row: 0)
    }
    let line = line(at: row)
    return ANSITextPlace(line: line, row: row - start(of: line))
  }
}
