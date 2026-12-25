import TesseraTerminalBuffer

/// What a ``Code`` keeps between frames: which folds and whether the preview are open, the
/// first row in view, and how far the lines are moved sideways.
///
/// It also holds the rows the source makes. Laying them out is work in the length of the
/// source, so it is done again only when what they are made from changes, never for a key.
///
/// ``reconcile(with:tokens:tabWidth:width:height:previewOpen:followsOpen:)`` comes before
/// everything else, with the size the block is given. A row is named by its place among all
/// rows, and a line by its index in the source.
package struct CodeState: Equatable, Sendable {
  /// One row of the block, under its header.
  package enum Row: Equatable, Sendable {
    /// The row of a fold, by its place among the program's folds.
    case fold(Int, isOpen: Bool)
    /// Stands where the numbers do not follow each other.
    case jump
    /// Takes the lines past the preview away again.
    case less
    /// A line of the source, `part` counting the rows of a line that wraps.
    case line(Int, part: Int)
    /// Shows the lines past the preview, this many.
    case more(Int)
  }

  /// A character of a row, where it is drawn.
  package struct Glyph: Equatable, Sendable {
    /// A tab draws as ``cells`` blanks.
    package var character: Character
    /// The character's UTF-8 offset in its line; `nil` for the words that say how much of
    /// a very long line is left.
    package var offset: Int?
    /// Counted from the first cell the source has, past the gutter.
    package var column: Int
    package var cells: Int
  }

  /// A mark and the line it is on.
  package struct Mark: Equatable, Sendable {
    package var line: Int
    package var mark: CodeMark
  }

  /// The bytes of a line that are shown before it stops and says how much is left.
  package static let lineByteLimit = 4_096

  // What the program last said.
  private var text = ""
  private var tokens: [SyntaxToken] = []
  private var tabWidth = 2
  private var nums: [Int] = []
  private var start = 1
  private var showsNumbers = false
  private var hasMarks = false
  private var showsOverview = false
  private var wraps = false
  private var hasHeader = false
  private var folds: [CodeFold] = []
  /// The places in ``folds`` by first line, the longer before the shorter.
  private var foldOrder: [Int] = []
  private var previewLimit: Int?
  private var width = 0
  private var height: Int?

  /// What a person or the program made of each fold, by the line it starts at.
  private var openedFolds: [Int: CodeOpening] = [:]
  private var openedPreview: CodeOpening?

  // The source, measured.
  private var lines: [SyntaxLines.Line] = []
  private var widths: [Int] = []
  private var cuts: [Int: Cut] = [:]
  private var usesNums = false
  /// The lines whose number does not follow the one before.
  private var jumps: [Int] = []
  /// The cells of the longest line.
  package private(set) var longest = 0

  // The rows.
  private var laid: Shape?
  private var segments: [Segment] = []
  private var shownLines = 0
  package private(set) var rowCount = 0
  /// The cells before the source: the numbers, or the marks' two.
  package private(set) var gutter = 0
  /// The cells the source has in a row.
  package private(set) var columns = 0
  /// The marks on lines there are, in the order of the lines.
  package private(set) var marks: [Mark] = []

  /// The first row in view.
  package private(set) var top = 0
  /// The cells the lines are moved to the left.
  package private(set) var sideways = 0
  /// How many lines have been read to measure or to lay out rows, ever.
  package private(set) var linesLaid = 0

  package init() {}

  /// Brings the state in line with what the program now says of `code`, in a block of
  /// `width` by `height` cells, header included. A `height` of `nil` is as tall as the
  /// rows.
  ///
  /// - Parameters:
  ///   - tokens: The highlighter's, for the whole text.
  ///   - previewOpen: The preview's `open`, when the program gives one.
  ///   - followsOpen: Whether a changed `open`, on a fold or the preview, takes the place
  ///     of a person's choice, unless it is an earlier choice coming back. Otherwise `open`
  ///     counts only when the fold or the preview is first seen. Which it is waits on the
  ///     page's open question about keys.
  package mutating func reconcile(
    with code: Code,
    tokens: [SyntaxToken] = [],
    tabWidth: Int = 2,
    width: Int,
    height: Int?,
    previewOpen: Bool? = nil,  // swiftlint:disable:this discouraged_optional_boolean
    followsOpen: Bool
  ) {
    let tabWidth = max(tabWidth, 1)
    let isNewSource =
      code.text != text || tokens != self.tokens || tabWidth != self.tabWidth
    if isNewSource {
      text = code.text
      self.tokens = tokens
      self.tabWidth = tabWidth
      measure()
    }
    if isNewSource || code.nums != nums {
      nums = code.nums
      readNumbers()
      laid = nil
    }
    start = code.start ?? 1
    showsNumbers = code.showsNumbers
    showsOverview = code.showsOverview
    hasMarks = !code.marks.isEmpty
    wraps = code.wraps
    hasHeader = code.path != nil
    self.width = width
    self.height = height

    folds = code.folds
    foldOrder = folds.indices.sorted {
      (folds[$0].from, folds[$1].to, $0) < (folds[$1].from, folds[$0].to, $1)
    }
    var kept: [Int: CodeOpening] = [:]
    for place in foldOrder {
      let fold = folds[place]
      guard kept[fold.from] == nil else {
        continue
      }
      var opening = openedFolds[fold.from] ?? CodeOpening(sent: fold.isOpen)
      if followsOpen {
        opening.take(fold.isOpen)
      }
      kept[fold.from] = opening
    }
    openedFolds = kept

    previewLimit = code.preview.map(\.lines).flatMap { $0 > 0 ? $0 : nil }
    if previewLimit == nil {
      openedPreview = nil
    } else {
      var opening = openedPreview ?? CodeOpening(sent: previewOpen)
      if followsOpen {
        opening.take(previewOpen)
      }
      openedPreview = opening
    }

    marks = code.marks.enumerated()
      .compactMap { place, mark in
        index(numbered: mark.line).map { (line: $0, place: place, mark: mark) }
      }
      .sorted { ($0.line, $0.place) < ($1.line, $1.place) }
      .map { Mark(line: $0.line, mark: $0.mark) }
    layOut()
  }
}

// MARK: - What is in view

extension CodeState {
  /// The rows the block has for its rows, or `nil` when it is as tall as they are.
  package var viewport: Int? {
    height.map { max($0 - (hasHeader ? 1 : 0), 0) }
  }

  /// Whether there is less height than rows, so the rows scroll and the block takes focus.
  package var takesFocus: Bool {
    guard let viewport, viewport > 0 else {
      return false
    }
    return rowCount > viewport
  }

  /// The rows to draw.
  package var visibleRows: Range<Int> {
    top..<(takesFocus ? top + (viewport ?? 0) : rowCount)
  }

  private var lastTop: Int {
    takesFocus ? rowCount - (viewport ?? 0) : 0
  }

  private var lastSideways: Int {
    wraps ? 0 : max(longest - columns, 0)
  }

  package func row(at row: Int) -> Row? {
    guard row >= 0, row < rowCount else {
      return nil
    }
    let segment = segments[segmentPlace(ofRow: row)]
    let part = row - segment.row
    switch segment.kind {
    case .fold(let place):
      return laid.map { .fold($0.folds[place].given, isOpen: $0.folds[place].isOpen) }
    case .jump:
      return .jump
    case .less:
      return .less
    case .lines:
      return .line(segment.line + part, part: 0)
    case .more(let count):
      return .more(count)
    case .wrapped:
      return .line(segment.line, part: part)
    }
  }

  /// The gutter's number for the line at `index`.
  package func number(of index: Int) -> Int {
    usesNums ? nums[index] : start + index
  }

  /// The text and tokens of the line at `index`.
  package func line(_ index: Int) -> SyntaxLines.Line {
    // The one row of an empty source with numbers has no line.
    index < lines.count ? lines[index] : SyntaxLines.Line(text: "", tokens: [])
  }

  /// The first and last number of the lines the fold in `row` holds.
  package func foldNumbers(atRow row: Int) -> ClosedRange<Int>? {
    fold(atRow: row).map {
      number(of: $0.lines.lowerBound)...number(of: $0.lines.upperBound - 1)
    }
  }

  /// The mark `row` bears: its line's, or for a closed fold the first inside it. Of two on
  /// one line it is the one the program gave first.
  package func mark(onRow row: Int) -> CodeMark? {
    let held: Range<Int>
    switch self.row(at: row) {
    case .fold(_, isOpen: false):
      guard let fold = fold(atRow: row) else {
        return nil
      }
      held = fold.lines
    case .line(let index, _):
      held = index..<index + 1
    default:
      return nil
    }
    let first = Self.firstIndex(in: marks.count) { marks[$0].line >= held.lowerBound }
    guard first < marks.count, held.contains(marks[first].line) else {
      return nil
    }
    return marks[first].mark
  }

  /// The cell of the overview's column, from its top, for the line at `index`.
  package func overviewCell(ofLine index: Int) -> Int {
    lineCount == 0 ? 0 : index * (viewport ?? 0) / lineCount
  }

  /// Visits the characters of `row` that show, from the left. A tab cut by an edge gives
  /// the cells of it that are in sight; a wide character cut by one is left out.
  package func forEachGlyph(inRow row: Int, _ body: (Glyph) -> Void) {
    guard row >= 0, row < rowCount else {
      return
    }
    let segment = segments[segmentPlace(ofRow: row)]
    let part = row - segment.row
    let index: Int
    var origin = sideways
    var limit = Int.max
    var indent = 0
    switch segment.kind {
    case .lines:
      index = segment.line + part
    case .wrapped(let starts, let continuation):
      index = segment.line
      origin = starts[part]
      limit = part + 1 < starts.count ? starts[part + 1] : .max
      indent = part == 0 ? 0 : continuation
    default:
      return
    }
    walk(index) { character, offset, lineColumn, cells in
      let column = indent + lineColumn - origin
      guard lineColumn < limit, column < columns else {
        return false
      }
      let from = max(column, indent)
      let to = min(column + cells, columns)
      if to > from, to - from == cells || character == "\t" {
        body(
          Glyph(character: character, offset: offset, column: from, cells: to - from))
      }
      return true
    }
  }
}

// MARK: - Keys

extension CodeState {
  private var page: Int {
    max((viewport ?? 0) - 1, 1)
  }

  package mutating func up() -> Bool {
    scroll(to: top - 1)
  }

  package mutating func down() -> Bool {
    scroll(to: top + 1)
  }

  package mutating func pageUp() -> Bool {
    scroll(to: top - page)
  }

  package mutating func pageDown() -> Bool {
    scroll(to: top + page)
  }

  package mutating func home() -> Bool {
    scroll(to: 0)
  }

  package mutating func end() -> Bool {
    scroll(to: lastTop)
  }

  package mutating func left() -> Bool {
    takesFocus && move(to: sideways - 1)
  }

  package mutating func right() -> Bool {
    takesFocus && move(to: sideways + 1)
  }

  private mutating func scroll(to row: Int) -> Bool {
    let row = min(max(row, 0), lastTop)
    defer { top = row }
    return row != top
  }

  private mutating func move(to column: Int) -> Bool {
    let column = min(max(column, 0), lastSideways)
    defer { sideways = column }
    return column != sideways
  }
}

// MARK: - Pointer

/// What a press on a ``Code`` tells its program.
package enum CodeEvent: Equatable, Sendable {
  /// `onFold`: the program's fold, and whether it is open now.
  case fold(CodeFold, isOpen: Bool)
  /// `onPreview`: whether the lines past the preview show now.
  case preview(isOpen: Bool)
}

extension CodeState {
  package mutating func wheelUp() -> Bool {
    scroll(to: top - 1)
  }

  package mutating func wheelDown() -> Bool {
    scroll(to: top + 1)
  }

  package mutating func wheelLeft() -> Bool {
    move(to: sideways - 1)
  }

  package mutating func wheelRight() -> Bool {
    move(to: sideways + 1)
  }

  /// Opens or closes the fold or the preview whose row is `row`. `nil`, and nothing done,
  /// for any other row.
  package mutating func press(row: Int) -> CodeEvent? {
    let event: CodeEvent
    switch self.row(at: row) {
    case .fold(let given, _):
      let fold = folds[given]
      guard let isOpen = openedFolds[fold.from]?.toggle() else {
        return nil
      }
      event = .fold(fold, isOpen: isOpen)
    case .less, .more:
      guard let isOpen = openedPreview?.toggle() else {
        return nil
      }
      event = .preview(isOpen: isOpen)
    default:
      return nil
    }
    layOut()
    return event
  }

  /// Brings into view the line of the first mark in `cell` of the overview's column. A line
  /// in a closed fold or past the preview brings the row that stands for it, which stays
  /// closed.
  package mutating func pressOverview(cell: Int) -> Bool {
    guard showsOverview, takesFocus,
      let mark = marks.first(where: { overviewCell(ofLine: $0.line) == cell })
    else {
      return false
    }
    reveal(line: mark.line)
    return true
  }

  /// Moves the view no further than it takes to show the line at `index`, its first row
  /// before its last.
  private mutating func reveal(line index: Int) {
    let found: Range<Int>
    if index >= shownLines {
      found = rowCount - 1..<rowCount
    } else {
      let place =
        Self.firstIndex(in: segments.count) { segments[$0].line > index } - 1
      let segment = segments[place]
      switch segment.kind {
      case .lines:
        let row = segment.row + index - segment.line
        found = row..<row + 1
      case .wrapped(let starts, _):
        found = segment.row..<segment.row + starts.count
      default:
        found = segment.row..<segment.row + 1
      }
    }
    let viewport = viewport ?? 0
    if found.lowerBound < top {
      top = found.lowerBound
    } else if found.upperBound > top + viewport {
      top = min(found.lowerBound, found.upperBound - viewport)
    }
    top = min(top, lastTop)
  }
}

// MARK: - Measuring the source

extension CodeState {
  /// Where a very long line stops.
  private struct Cut: Equatable, Sendable {
    /// The UTF-8 offset of the first character left out.
    var end: Int
    /// The characters left out.
    var rest: Int

    var words: String {
      "… \(PagerFigures.grouped(rest)) more character\(rest == 1 ? "" : "s")"
    }
  }

  private var lineCount: Int {
    lines.isEmpty && showsNumbers ? 1 : lines.count
  }

  /// The first of `0..<count` that `isPast` takes, or `count`.
  private static func firstIndex(in count: Int, where isPast: (Int) -> Bool) -> Int {
    var low = 0
    var high = count
    while low < high {
      let middle = (low + high) / 2
      if isPast(middle) {
        high = middle
      } else {
        low = middle + 1
      }
    }
    return low
  }

  private static func cut(_ text: String) -> Cut {
    var index = text.startIndex
    var end = 0
    while index < text.endIndex {
      let length = text[index].utf8.count
      guard end + length <= lineByteLimit else {
        break
      }
      end += length
      text.formIndex(after: &index)
    }
    return Cut(end: end, rest: text[index...].count)
  }

  private mutating func measure() {
    lines = SyntaxLines(text, tokens: tokens).lines
    cuts = [:]
    widths = []
    widths.reserveCapacity(lines.count)
    longest = 0
    for index in lines.indices {
      let text = lines[index].text
      if text.utf8.count > Self.lineByteLimit {
        cuts[index] = Self.cut(text)
      }
      let width = cuts[index] == nil ? asciiWidth(of: text) : nil
      widths.append(width ?? walkedWidth(of: index))
      longest = max(longest, widths[index])
    }
    linesLaid += lines.count
  }

  /// The cells of a line of ASCII, without taking it apart into characters.
  private func asciiWidth(of text: String) -> Int? {
    var width = 0
    for byte in text.utf8 {
      switch byte {
      case 0x09: width += tabWidth - width % tabWidth
      case 0x20..<0x7F: width += 1
      case 0x80...: return nil
      default: break
      }
    }
    return width
  }

  private func walkedWidth(of index: Int) -> Int {
    var width = 0
    walk(index) { _, _, column, cells in
      width = column + cells
      return true
    }
    return width
  }

  /// Visits the drawn characters of a line until `body` answers `false`, each with the
  /// column it has counted from the line's start.
  private func walk(
    _ index: Int,
    _ body: (_ character: Character, _ offset: Int?, _ column: Int, _ cells: Int) -> Bool
  ) {
    guard index < lines.count else {
      return
    }
    let cut = cuts[index]
    let end = cut?.end ?? .max
    var offset = 0
    var column = 0
    for character in lines[index].text {
      guard offset < end else {
        break
      }
      let cells = cells(of: character, at: column)
      guard body(character, offset, column, cells) else {
        return
      }
      offset += character.utf8.count
      column += cells
    }
    for character in cut?.words ?? "" {
      let cells = cells(of: character, at: column)
      guard body(character, nil, column, cells) else {
        return
      }
      column += cells
    }
  }

  private func cells(of character: Character, at column: Int) -> Int {
    if let byte = character.asciiValue {
      if byte == 0x09 {
        return tabWidth - column % tabWidth
      }
      return (0x20..<0x7F).contains(byte) ? 1 : 0
    }
    return storedCellWidth(of: String(character)) ?? 0
  }

  /// Takes `nums` when it has a rising number for every line, and notes where they jump.
  private mutating func readNumbers() {
    usesNums =
      !lines.isEmpty && nums.count == lines.count
      && zip(nums, nums.dropFirst()).allSatisfy(<)
    jumps = usesNums ? (1..<nums.count).filter { nums[$0] != nums[$0 - 1] + 1 } : []
    if usesNums {
      linesLaid += nums.count
    }
  }

  /// The first line numbered `number` or above, or the count of the lines.
  private func firstLine(numberedFrom number: Int) -> Int {
    Self.firstIndex(in: lineCount) { self.number(of: $0) >= number }
  }

  private func index(numbered number: Int) -> Int? {
    let index = firstLine(numberedFrom: number)
    return index < lineCount && self.number(of: index) == number ? index : nil
  }
}

// MARK: - Laying out rows

extension CodeState {
  /// A fold that has a row.
  private struct DrawnFold: Equatable, Sendable {
    var given: Int
    /// The lines it holds, never none.
    var lines: Range<Int>
    var isOpen: Bool
  }

  /// Everything the rows are made from besides the source and its numbers.
  private struct Shape: Equatable, Sendable {
    var folds: [DrawnFold]
    var lineCount: Int
    var shownLines: Int
    var footer: Row?
    /// The cells the source has with no scroll mark, and the viewport; `nil` without wrap,
    /// where neither changes a row.
    var wrap: Wrap?
  }

  private struct Wrap: Equatable, Sendable {
    var columns: Int
    var viewport: Int?
  }

  /// Rows that follow from one thing.
  private struct Segment: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
      /// By its place among the drawn folds.
      case fold(Int)
      case jump
      case less
      /// A run of lines of one row each.
      case lines
      case more(Int)
      /// One line: the column of the line each of its rows starts at, and the cells the
      /// rows after the first are set in.
      case wrapped(starts: [Int], indent: Int)
    }

    /// The first row.
    var row: Int
    /// The line of the first row, or the one that comes next.
    var line: Int
    var kind: Kind
  }

  /// The folds that have a row: those that hold a line, without those that overlap one
  /// that starts first, or a longer one that starts with them.
  private func drawnFolds() -> [DrawnFold] {
    var drawn: [DrawnFold] = []
    for given in foldOrder {
      let fold = folds[given]
      let first = firstLine(numberedFrom: fold.from)
      let end = Self.firstIndex(in: lineCount) { number(of: $0) > fold.to }
      guard first < end, first >= drawn.last?.lines.upperBound ?? 0 else {
        continue
      }
      drawn.append(
        DrawnFold(
          given: given, lines: first..<end,
          isOpen: openedFolds[fold.from]?.isOpen ?? false))
    }
    return drawn
  }

  /// Lays the rows again if what they are made from changed, then holds both offsets to
  /// their limits.
  private mutating func layOut() {
    let limit = previewLimit.flatMap { $0 < lineCount ? $0 : nil }
    let isPreviewOpen = openedPreview?.isOpen ?? false
    let shownLines = isPreviewOpen ? lineCount : limit ?? lineCount
    if showsNumbers {
      let digits =
        shownLines == 0
        ? 1
        : max(
          String(number(of: 0)).count, String(number(of: shownLines - 1)).count)
      gutter = digits + 3
    } else {
      gutter = hasMarks ? 2 : 0
    }
    let full = max(width - gutter, 0)
    let shape = Shape(
      folds: drawnFolds(),
      lineCount: lineCount,
      shownLines: shownLines,
      footer: limit.map { isPreviewOpen ? .less : .more(lineCount - $0) },
      wrap: wraps ? Wrap(columns: full, viewport: viewport) : nil
    )
    if shape != laid {
      laid = shape
      self.shownLines = shownLines
      lay(shape, columns: shape.wrap?.columns)
      // The scroll mark takes two cells, which wraps the lines anew.
      if wraps, takesFocus {
        lay(shape, columns: max(full - 2, 0))
      }
    }
    columns = takesFocus ? max(full - 2, 0) : full
    top = min(top, lastTop)
    sideways = min(sideways, lastSideways)
  }

  private mutating func lay(_ shape: Shape, columns: Int?) {
    segments.removeAll(keepingCapacity: true)
    rowCount = 0
    var line = 0
    var fold = 0
    var jump = 0
    while line < shape.shownLines {
      while jump < jumps.count, jumps[jump] < line {
        jump += 1
      }
      if jump < jumps.count, jumps[jump] == line {
        append(.jump, line: line)
        jump += 1
      }
      if fold < shape.folds.count, shape.folds[fold].lines.lowerBound == line {
        append(.fold(fold), line: line)
        fold += 1
        if !shape.folds[fold - 1].isOpen {
          line = shape.folds[fold - 1].lines.upperBound
          continue
        }
      }
      var end = shape.shownLines
      if fold < shape.folds.count {
        end = min(end, shape.folds[fold].lines.lowerBound)
      }
      if jump < jumps.count {
        end = min(end, jumps[jump])
      }
      appendLines(line..<end, columns: columns)
      line = end
    }
    switch shape.footer {
    case .less: append(.less, line: shape.shownLines)
    case .more(let count): append(.more(count), line: shape.shownLines)
    default: break
    }
  }

  private mutating func append(_ kind: Segment.Kind, line: Int, rows: Int = 1) {
    segments.append(Segment(row: rowCount, line: line, kind: kind))
    rowCount += rows
  }

  /// Adds the rows of `run`, wrapped to `columns` when there are any.
  private mutating func appendLines(_ run: Range<Int>, columns: Int?) {
    var first = run.lowerBound
    if let columns, columns > 0 {
      linesLaid += run.count
      for index in run where index < widths.count && widths[index] > columns {
        if first < index {
          append(.lines, line: first, rows: index - first)
        }
        let (starts, indent) = wrapped(index, columns: columns)
        append(
          .wrapped(starts: starts, indent: indent), line: index, rows: starts.count)
        first = index + 1
      }
    }
    if first < run.upperBound {
      append(.lines, line: first, rows: run.upperBound - first)
    }
  }

  /// Where each row of a wrapped line starts. A row ends after a blank, a comma or a
  /// closing bracket, or anywhere when there is none past the line's own indent; blanks
  /// that do not fit stay on the row they follow. The rows after the first are set two
  /// cells in from the line's indent, as far as four cells of source are left.
  private func wrapped(_ index: Int, columns: Int) -> (starts: [Int], indent: Int) {
    var glyphs: [(character: Character, column: Int, cells: Int)] = []
    walk(index) { character, _, column, cells in
      if cells > 0 {
        glyphs.append((character, column, cells))
      }
      return true
    }
    let leading = glyphs.prefix { $0.character == " " || $0.character == "\t" }.count
    let indentation = leading < glyphs.count ? glyphs[leading].column : 0
    let continuation = min(indentation + 2, max(columns - 4, 0))
    var starts = [0]
    var start = 0
    while start < glyphs.count {
      let indent = start == 0 ? 0 : continuation
      let origin = glyphs[start].column
      var end = start
      var lastBreak: Int?
      while end < glyphs.count {
        let glyph = glyphs[end]
        let isBlank = glyph.character == " " || glyph.character == "\t"
        let reach = indent + glyph.column + glyph.cells - origin
        guard end == start || isBlank || reach <= columns else {
          break
        }
        if end >= leading, isBlank || ",)]}".contains(glyph.character) {
          lastBreak = end + 1
        }
        end += 1
      }
      guard end < glyphs.count else {
        break
      }
      start = lastBreak ?? end
      starts.append(glyphs[start].column)
    }
    return (starts, continuation)
  }

  private func segmentPlace(ofRow row: Int) -> Int {
    Self.firstIndex(in: segments.count) { segments[$0].row > row } - 1
  }

  private func fold(atRow row: Int) -> DrawnFold? {
    guard row >= 0, row < rowCount,
      case .fold(let place) = segments[segmentPlace(ofRow: row)].kind
    else {
      return nil
    }
    return laid?.folds[place]
  }
}

// MARK: - Open and closed

/// Whether a fold or the preview is open, between the program's word and a person's.
private struct CodeOpening: Equatable, Sendable {
  private(set) var isOpen: Bool
  /// The program's `open` at the last pass.
  private var sent: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  private var asked = Unanswered<Bool>()

  init(sent: Bool?) {  // swiftlint:disable:this discouraged_optional_boolean
    self.sent = sent
    isOpen = sent ?? false
  }

  /// Takes the program's `open`. A changed one wins over a person's choice, unless it is
  /// an earlier choice coming back. One that is no longer given changes nothing.
  mutating func take(_ open: Bool?) {
    // swiftlint:disable:previous discouraged_optional_boolean
    if open != sent {
      sent = open
      if let open, !asked.answers(open) {
        isOpen = open
      }
    }
    // The program holds the person's latest choice, so no echo of an earlier one is due.
    if sent == isOpen {
      asked = Unanswered()
    }
  }

  /// A person's press. Answers whether it is open now.
  mutating func toggle() -> Bool {
    isOpen.toggle()
    asked.ask(isOpen)
    return isOpen
  }
}
