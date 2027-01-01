@_spi(Kinds) import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

/// What a ``Code`` keeps between frames: which folds and whether the preview are open, the
/// first row in view, and how far the lines are moved sideways.
///
/// It also holds the source as read and the rows it makes. That is work in the length of
/// the source, so a line is read again only for a new source, and wrapped again only for a
/// number of columns it was not wrapped to before, never for a key or a press.
///
/// ``reconcile(with:tokens:tabWidth:width:height:)`` comes before everything else, with the
/// size the block is given; ``size(of:tokens:tabWidth:width:height:)`` can come before
/// that. A row is named by its place among all rows, and a line by its index in the source.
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

  /// A row that opens or closes, named so that it is found again when rows come or go.
  private enum Stop: Equatable, Sendable {
    /// The fold by the number of its first line.
    case fold(from: Int)
    case preview
  }

  /// The bytes of a line that are shown before it stops and says how much is left.
  package static let lineByteLimit = 4_096

  // What the program last said.
  private var nums: [Int] = []
  private var start = 1
  package private(set) var showsNumbers = false
  private var hasMarks = false
  private var showsOverview = false
  private var wraps = false
  private var scrollsSideways = true
  /// The rows above the lines: one for a file's name or the button that copies.
  package private(set) var headerRows = 0
  private var folds: [CodeFold] = []
  /// The places in ``folds`` by first line, the longer before the shorter.
  private var foldOrder: [Int] = []
  private var previewLimit: Int?
  private var width = 0
  private var height: Int?
  /// The cells of the widest line of a block beside this one, which moves with it.
  private var longestBeside = 0

  /// What a person or the program made of each fold, by the number of its first line.
  private var openedFolds: [Int: Opening] = [:]
  private var openedPreview: Opening?
  /// Where the cursor was last put.
  private var cursor: Stop?

  private var source = CodeSource()
  /// A new source a size query read, until it is placed.
  private var proposed: CodeSource?
  private var usesNums = false
  /// The lines whose number does not follow the one before.
  private var jumps: [Int] = []

  // The rows.
  private var laid = Rows()
  /// The rows the last pass made or used, for the next and for size queries; none once the
  /// source or its numbers change.
  private var keptRows: [Rows] = []
  /// The cells before the source: the numbers, or the marks' two.
  package private(set) var gutter = 0
  /// The cells the source has in a row.
  package private(set) var columns = 0
  /// The marks on lines there are, in the order of the lines.
  package private(set) var marks: [Mark] = []

  /// The first row in view.
  package private(set) var top = 0
  /// The rows the last press opened or closed, for the scroll views around a block as
  /// tall as its rows. Only a press changes them, so text that arrives moves nothing.
  package private(set) var namedRows: Range<Int>?
  /// The program's `top` at the last pass.
  private var sentTop: Int?
  /// The first lines in view the program does not hold yet.
  private var askedTop = Unanswered<Int>()
  /// The program's `top` until it is the first line in view: a block with no height, or
  /// with rows enough for the lines after it, cannot show it there yet. A person who moves
  /// the rows or opens a fold gives it up.
  private var wantedTop: Int?
  /// The spot a kind asked to have in view at the last pass.
  private var sentSpot: CodeSpot?
  /// That spot, kept in view until a person moves the lines or opens a fold.
  private var wantedSpot: CodeSpot?
  /// Whether a person moved the lines or opened a fold since a spot was last taken.
  private var isSpotReleased = false
  /// ``Code/reading`` at the last pass.
  private var reading: Int?
  /// How far the lines are moved to the left. A kind with several blocks that move together
  /// keeps one of its own and gives it to each.
  package var sideways = SidewaysScroll()
  /// Whether the row under the lines is the bar that shows how far they are moved.
  package private(set) var hasBar = false
  /// How many times a line has been read to measure or to wrap it, or for its number.
  package private(set) var linesLaid = 0
  /// How many times the rows of the whole source have been laid.
  package private(set) var layouts = 0

  /// The cells of the longest line.
  package var longest: Int { source.longest }
  package var rowCount: Int { laid.count }
  private var segments: [Segment] { laid.segments }
  private var shownLines: Int { laid.shape.shownLines }

  package init() {}

  /// Brings the state in line with what the program now says of `code`, in a block of
  /// `width` by `height` cells, header included. A `height` of `nil` is as tall as the
  /// rows.
  ///
  /// A new layout holds the first line in view, and which of its rows was first. A new
  /// source keeps the row.
  ///
  /// A changed `open`, on a fold or the preview, and a changed `top` take the place of a
  /// person's choice. A choice the program does not hold yet is not undone by an earlier
  /// one coming back. While the program's `top` is the first line in view it stays so,
  /// whatever changed around it.
  ///
  /// - Parameter tokens: The highlighter's, for the whole text.
  package mutating func reconcile(
    with code: Code,
    tokens: [SyntaxToken] = [],
    tabWidth: Int = 2,
    width: Int,
    height: Int?,
    longestBeside: Int = 0
  ) {
    let heldTop = topNumber == sentTop ? sentTop : nil
    let tabWidth = max(tabWidth, 1)
    let isNewText = code.text != source.text
    // Text that is still arriving only adds to its end.
    let hasGrown =
      isNewText && code.text.utf8.count > source.text.utf8.count
      && code.text.utf8.starts(with: source.text.utf8)
    let isNewSource = !source.reads(
      code.text, tokens: tokens, tabWidth: tabWidth, words: code.wording.code)
    let isNumberedAnew = code.nums != nums || (code.start ?? 1) != start
    let isTabbedAnew = tabWidth != source.tabWidth

    // Where the folds are, before their lines or numbers change.
    let held = isNewText || isNumberedAnew ? foldLines() : []
    let oldLines = isNewText ? source.lines : []
    if isNewSource {
      if let proposed,
        proposed.reads(
          code.text, tokens: tokens, tabWidth: tabWidth, words: code.wording.code)
      {
        source = proposed
      } else {
        source = CodeSource(
          code.text, tokens: tokens, tabWidth: tabWidth, words: code.wording.code)
        linesLaid += source.lines.count
      }
    }
    proposed = nil
    if isNewSource || code.nums != nums {
      nums = code.nums
      readNumbers()
    }
    if isNewText || isNumberedAnew || isTabbedAnew {
      keptRows = []
    }
    start = code.start ?? 1
    showsNumbers = code.showsNumbers
    showsOverview = code.showsOverview
    hasMarks = !code.marks.isEmpty
    wraps = code.wraps
    scrollsSideways = code.scrollsSideways ?? true
    headerRows = code.path != nil || code.isCopyable ? 1 : 0
    self.width = width
    self.height = height
    self.longestBeside = longestBeside

    if isNewText || isNumberedAnew {
      moveFolds(held, from: isNewText ? oldLines : source.lines)
    }
    folds = code.folds
    foldOrder = folds.indices.sorted {
      (folds[$0].from, folds[$1].to, $0) < (folds[$1].from, folds[$0].to, $1)
    }
    var kept: [Int: Opening] = [:]
    for place in foldOrder {
      let fold = folds[place]
      guard kept[fold.from] == nil else {
        continue
      }
      var opening = openedFolds[fold.from] ?? Opening(sent: fold.isOpen)
      opening.take(fold.isOpen)
      kept[fold.from] = opening
    }
    openedFolds = kept

    previewLimit = code.preview.map(\.lines).flatMap { $0 > 0 ? $0 : nil }
    if previewLimit == nil {
      openedPreview = nil
    } else if let binding = code.previewBinding {
      // The program holds it, so a press it did not take leaves nothing behind.
      openedPreview = Opening(sent: binding.wrappedValue)
    } else {
      var opening = openedPreview ?? Opening(sent: code.preview?.open)
      opening.take(code.preview?.open)
      openedPreview = opening
    }

    marks = code.marks.enumerated()
      .compactMap { place, mark in
        index(numbered: mark.line).map { (line: $0, place: place, mark: mark) }
      }
      .sorted { ($0.line, $0.place) < ($1.line, $1.place) }
      .map { Mark(line: $0.line, mark: $0.mark) }

    if code.top != sentTop {
      sentTop = code.top
      if !askedTop.answers(code.top) {
        wantedTop = code.top
      }
    }
    let isSameReading = code.reading != nil && code.reading == reading
    reading = code.reading
    if code.spot != sentSpot || isNewText {
      sentSpot = code.spot
      // A person who moved the lines stays where they are while the text arrives.
      let yields = hasGrown || isSameReading
      if !(yields && isSpotReleased) {
        wantedSpot = code.spot
        isSpotReleased = false
      }
    }
    layOut(keepingPlace: !isNewText)
    if let heldTop, heldTop == sentTop, topNumber != heldTop {
      wantedTop = heldTop
      layOut(keepingPlace: true)
    }
    if sentTop == topNumber {
      askedTop = Unanswered()
    }
  }

  /// The cells the block takes at `width`, `nil` for as wide as it likes: the gutter and
  /// the longest line or the preview's row, whichever is wider, and every row, the header
  /// and the bar among them. It moves nothing
  /// and places no rows, so a view can be measured at any width before it is placed, and
  /// what it reads is not read again. At the width it is placed at, or at none, it lays
  /// nothing.
  ///
  /// One with more rows than `height` is two cells wider for its scroll mark, where
  /// `width` has them. The rows are those of a block given all of its height. One given
  /// less scrolls, and with `wrap` breaks its lines two cells narrower, so it can have more
  /// rows than this: ``rowCount`` says how many, never the measured height.
  package mutating func size(
    of code: Code,
    tokens: [SyntaxToken] = [],
    tabWidth: Int = 2,
    width: Int?,
    height: Int? = nil,
    wording: Wording = Wording()
  ) -> TerminalSize {
    var asked = self
    asked.reconcile(
      with: code, tokens: tokens, tabWidth: tabWidth, width: width ?? .max, height: nil)
    linesLaid = asked.linesLaid
    layouts = asked.layouts
    if asked.source.reads(
      source.text, tokens: source.tokens, tabWidth: source.tabWidth, words: source.words)
    {
      source = asked.source
    } else {
      proposed = asked.source
    }
    let rows = asked.headerRows + asked.rowCount + (asked.hasBar ? 1 : 0)
    let scrolls = height.map { rows > $0 } ?? false
    let folds = asked.widestFoldRow(wording: wording)
    // The preview's row is the last one, behind its mark and a space.
    let preview = asked.words(ofPreviewRow: asked.rowCount - 1, wording: wording)
    let natural =
      max(asked.gutter + asked.longest, folds, preview.map { cellWidth(of: $0) + 2 } ?? 0)
      + (scrolls ? 2 : 0)
    return TerminalSize(columns: width.map { min($0, natural) } ?? natural, rows: rows)
  }
}

// MARK: - Width

extension CodeState {
  /// The cells the widest row of a fold asks for: its gutter, the mark where no number
  /// column holds it, its label and its note.
  fileprivate func widestFoldRow(wording: Wording) -> Int {
    let limit = openedPreview?.isOpen == true ? nil : previewLimit
    var widest = 0
    for drawn in drawnFolds() where drawn.lines.lowerBound < limit ?? lineCount {
      let fold = folds[drawn.given]
      let label =
        fold.label
        ?? wording.code.lines(
          number(of: drawn.lines.lowerBound), number(of: drawn.lines.upperBound - 1))
      let note = fold.note.map { 2 + cellWidth(of: $0.plainText) } ?? 0
      widest = max(widest, (showsNumbers ? 0 : 2) + cellWidth(of: label) + note)
    }
    return widest == 0 ? 0 : gutter + widest
  }
}

// MARK: - What is in view

extension CodeState {
  /// The rows under the header, or `nil` when the block is as tall as it likes.
  private var room: Int? {
    height.map { max($0 - headerRows, 0) }
  }

  /// The rows the block has for its rows, or `nil` when it is as tall as they are.
  package var viewport: Int? {
    room.map { hasBar ? $0 - 1 : $0 }
  }

  /// Whether there is less height than rows, so the rows scroll.
  package var scrollsRows: Bool {
    guard let viewport, viewport > 0 else {
      return false
    }
    return rowCount > viewport
  }

  /// Whether the marks of the overview stand on the scroll mark's column.
  package var drawsOverview: Bool { showsOverview && scrollsRows && !marks.isEmpty }

  /// Whether a key has somewhere to go: up and down, sideways, or to a row that opens.
  package var takesFocus: Bool {
    viewport != 0 && (scrollsRows || sideways.canMove || !openableRows.isEmpty)
  }

  /// The number of the first line in view, or of the line that comes after a row that
  /// shows none.
  package var topNumber: Int? {
    guard rowCount > 0 else {
      return nil
    }
    let segment = segments[segmentPlace(ofRow: top)]
    var line = segment.line
    if case .lines = segment.kind {
      line += top - segment.row
    }
    return number(of: min(line, lineCount - 1))
  }

  /// The rows to draw.
  package var visibleRows: Range<Int> {
    guard viewport != 0 else {
      return 0..<0
    }
    return scrollsRows ? top..<top + (viewport ?? 0) : 0..<rowCount
  }

  private var lastTop: Int {
    scrollsRows ? rowCount - (viewport ?? 0) : 0
  }

  /// Whether the last pass was for a block of `size`, header included.
  package func isPlaced(in size: TerminalSize) -> Bool {
    width == size.columns && height == size.rows
  }

  package func row(at row: Int) -> Row? {
    guard row >= 0, row < rowCount else {
      return nil
    }
    let segment = segments[segmentPlace(ofRow: row)]
    let part = row - segment.row
    switch segment.kind {
    case .fold(let place):
      let fold = laid.shape.folds[place]
      return .fold(fold.given, isOpen: fold.isOpen)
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
    index < source.lines.count
      ? source.lines[index] : SyntaxLines.Line(text: "", tokens: [])
  }

  /// The program's fold that `row` is the row of.
  package func fold(onRow row: Int) -> CodeFold? {
    guard case .fold(let given, _) = self.row(at: row) else {
      return nil
    }
    return folds[given]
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
    switch self.row(at: row) {
    case .fold(_, isOpen: false):
      return fold(atRow: row).flatMap { marks(on: $0.lines).first?.mark }
    case .line(let index, _):
      return marks(onLine: index).first?.mark
    default:
      return nil
    }
  }

  /// The marks on the line at `index`, in the order the program gave them.
  package func marks(onLine index: Int) -> ArraySlice<Mark> {
    marks(on: index..<index + 1)
  }

  private func marks(on lines: Range<Int>) -> ArraySlice<Mark> {
    let first = Self.firstIndex(in: marks.count) { marks[$0].line >= lines.lowerBound }
    let end = Self.firstIndex(in: marks.count) { marks[$0].line >= lines.upperBound }
    return marks[first..<end]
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
    var origin = sideways.offset
    var limit = Int.max
    var indent = 0
    switch segment.kind {
    case .lines:
      index = segment.line + part
    case .wrapped(let wrapping):
      index = segment.line
      origin = wrapping.starts[part]
      limit = part + 1 < wrapping.starts.count ? wrapping.starts[part + 1] : .max
      indent = part == 0 ? 0 : wrapping.indent
    default:
      return
    }
    source.walk(index) { character, offset, lineColumn, cells in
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

// MARK: - Moving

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

  /// Gives up the spot a person moved away from.
  private mutating func releaseSpot() {
    wantedSpot = nil
    isSpotReleased = true
  }

  /// Moves the lines sideways for an event of ``sideways``; `nil` for any other.
  package mutating func moveSideways(_ event: DescribedEvent) -> EventDisposition? {
    guard viewport != 0 else {
      return nil
    }
    let offset = sideways.offset
    let disposition = sideways.take(event)
    if sideways.offset != offset {
      releaseSpot()
    }
    return disposition
  }

  /// Brings the line numbered `number`, or the next there is, to the top of the view as far
  /// as the rows go.
  package mutating func scroll(toNumber number: Int) -> Bool {
    scroll(to: rows(ofLine: firstLine(numberedFrom: number)).lowerBound)
  }

  private mutating func scroll(to row: Int) -> Bool {
    // A block with no room for a row keeps its place, so nothing moves it.
    guard scrollsRows else {
      return false
    }
    let row = min(max(row, 0), lastTop)
    guard row != top else {
      return false
    }
    top = row
    wantedTop = nil
    releaseSpot()
    return true
  }

  /// Notes that a person moved the first line in view to the one numbered `number`, which
  /// the program is told of.
  package mutating func ask(top number: Int) {
    // A program that gives no `top` has none to send back late.
    if sentTop != nil {
      askedTop.ask(number)
    }
  }
}

// MARK: - Pointer

/// What a press on a ``Code`` tells its program.
package enum CodeEvent: Equatable, Sendable {
  /// `onFold`: the program's fold, and whether it is open now.
  case fold(CodeFold, isOpen: Bool)
  /// Whether the lines past the preview show now.
  case preview(isOpen: Bool)
}

extension CodeState {
  /// The rows a press opens or closes: the folds and the preview's row.
  private var openableRows: some BidirectionalCollection<Int> {
    segments.lazy.filter {
      switch $0.kind {
      case .fold, .less, .more: true
      case .jump, .lines, .wrapped: false
      }
    }.map(\.row)
  }

  /// The rows among those in view that are drawn on `lines`, counted from the first row
  /// under the header: fewer than are in view where a view around the block has a part of
  /// it out of sight.
  package func rows(onLines lines: Range<Int>) -> Range<Int> {
    let inView = visibleRows
    return (lines.lowerBound + inView.lowerBound..<lines.upperBound + inView.lowerBound)
      .clamped(to: inView)
  }

  /// Whether `seen` holds two rows a press opens or closes, so that the cursor has
  /// somewhere to move.
  package func hasSeveralOpenableRows(in seen: Range<Int>) -> Bool {
    openableRows.lazy.filter(seen.contains).dropFirst().first != nil
  }

  /// The row of `seen` under the cursor, one that a press opens or closes; `nil` when
  /// there is none. While the row the cursor was put on is not in `seen`, the cursor is on
  /// the row of `seen` nearest to it.
  package func cursorRow(in seen: Range<Int>) -> Int? {
    var first: Int?
    var last: Int?
    var chosen: Int?
    for row in openableRows {
      if seen.contains(row) {
        first = first ?? row
        last = row
      }
      if let cursor, stop(atRow: row) == cursor {
        chosen = row
      }
    }
    guard let chosen else {
      return first
    }
    if seen.contains(chosen) {
      return chosen
    }
    return chosen < seen.lowerBound ? first : last
  }
}

extension CodeState {
  /// What a press on `row` does: opens or closes its fold or the preview. `nil` for a row
  /// that has neither.
  package func event(atRow row: Int) -> CodeEvent? {
    switch self.row(at: row) {
    case .fold(let given, let isOpen): .fold(folds[given], isOpen: !isOpen)
    case .less: .preview(isOpen: false)
    case .more: .preview(isOpen: true)
    case .jump, .line, nil: nil
    }
  }

  private func stop(atRow row: Int) -> Stop? {
    switch self.row(at: row) {
    case .fold(let given, _): .fold(from: folds[given].from)
    case .less, .more: .preview
    case .jump, .line, nil: nil
    }
  }

  /// Moves the cursor to the next row of `seen` that opens or closes, `down` or up, and
  /// answers whether there is one.
  package mutating func moveCursor(down: Bool, in seen: Range<Int>) -> Bool {
    guard let current = cursorRow(in: seen) else {
      return false
    }
    let next =
      down
      ? openableRows.first { $0 > current } : openableRows.last { $0 < current }
    guard let next, seen.contains(next) else {
      return false
    }
    cursor = stop(atRow: next)
    return true
  }

  /// Forgets the rows the last press named, once the focus has left.
  package mutating func forgetNamedRows() {
    namedRows = nil
  }

  private func row(of stop: Stop) -> Int? {
    openableRows.first { self.stop(atRow: $0) == stop }
  }

  /// The rows to bring into view after `event`: what was closed, or the first line that
  /// opened with the row above it.
  private func rowsToName(
    after event: CodeEvent, pressedAt before: Int?, nowAt after: Int?
  ) -> Range<Int>? {
    switch event {
    case .fold(_, isOpen: true):
      // The fold keeps its row, over the first of its lines.
      after.map { $0..<$0 + 2 }
    case .preview(isOpen: true):
      // The first line it opens stands where its row stood; the row is at the end now.
      before.map { max($0 - 1, 0)..<$0 + 1 }
    case .fold, .preview:
      after.map { $0..<$0 + 1 }
    }
  }

  /// Opens or closes what `event` says, and answers whether that changed anything.
  package mutating func apply(_ event: CodeEvent) -> Bool {
    let changed: Bool?  // swiftlint:disable:this discouraged_optional_boolean
    let pressed: Stop
    switch event {
    case .fold(let fold, let isOpen):
      changed = openedFolds[fold.from]?.choose(isOpen)
      pressed = .fold(from: fold.from)
    case .preview(let isOpen):
      changed = openedPreview?.choose(isOpen)
      pressed = .preview
    }
    guard changed == true else {
      return false
    }
    cursor = pressed
    wantedTop = nil
    releaseSpot()
    let before = row(of: pressed)
    // A scroll view reveals the named rows of a block that shows all of them, which is as
    // tall as they are: the height it had before them is no limit.
    if !scrollsRows {
      height = nil
    }
    layOut(keepingPlace: true)
    namedRows = rowsToName(
      after: event, pressedAt: before, nowAt: row(of: pressed))
    return true
  }

  /// The first mark in `cell` of the overview's column; `nil` while the block draws no
  /// overview.
  package func overviewMark(inCell cell: Int) -> Mark? {
    drawsOverview ? marks.first { overviewCell(ofLine: $0.line) == cell } : nil
  }

  /// Brings the line numbered `number` into view, and answers whether there is one. A line
  /// in a closed fold or past the preview brings the row that stands for it, which stays
  /// closed.
  package mutating func reveal(numbered number: Int) -> Bool {
    guard scrollsRows, let line = index(numbered: number) else {
      return false
    }
    reveal(line: line)
    return true
  }

  /// Moves the view no further than it takes to show the line at `index`, its first row
  /// before its last.
  private mutating func reveal(line index: Int) {
    let found = rows(ofLine: index)
    let viewport = viewport ?? 0
    if found.lowerBound < top {
      top = found.lowerBound
    } else if found.upperBound > top + viewport {
      top = min(found.lowerBound, found.upperBound - viewport)
    }
    top = min(top, lastTop)
    wantedTop = nil
    releaseSpot()
  }
}

// MARK: - Numbers

extension CodeState {
  private var lineCount: Int {
    source.lines.isEmpty && showsNumbers ? 1 : source.lines.count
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

  /// Takes `nums` when it has a rising number for every line, and notes where they jump.
  private mutating func readNumbers() {
    usesNums =
      !source.lines.isEmpty && nums.count == source.lines.count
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

// MARK: - Folds

extension CodeState {
  /// A fold that holds lines, before they or their numbers change.
  private struct HeldFold {
    var from: Int
    /// The number of the first line it holds, which `from` need not be.
    var number: Int
    var lines: Range<Int>
  }

  /// The lines `fold` holds, which can be none.
  private func lines(of fold: CodeFold) -> Range<Int> {
    let first = firstLine(numberedFrom: fold.from)
    let end = Self.firstIndex(in: lineCount) { number(of: $0) > fold.to }
    return first..<max(first, end)
  }

  /// Each fold that can be open and holds a line.
  private func foldLines() -> [HeldFold] {
    var seen: Set<Int> = []
    return foldOrder.compactMap { place in
      let fold = folds[place]
      guard seen.insert(fold.from).inserted else {
        return nil
      }
      let lines = lines(of: fold)
      return lines.isEmpty
        ? nil
        : HeldFold(from: fold.from, number: number(of: lines.lowerBound), lines: lines)
    }
  }

  /// Takes what was made of each fold along with its first line, changing its `from` by as
  /// much as the number of that line changed. A fold is the same one while its first line
  /// and every line before it are as they were, or while all its lines and every line
  /// after them are. Any other loses it, so that it starts as the program says.
  private mutating func moveFolds(_ held: [HeldFold], from old: [SyntaxLines.Line]) {
    guard !held.isEmpty else {
      return
    }
    let new = source.lines
    let shorter = min(old.count, new.count)
    var start = 0
    while start < shorter, old[start].text == new[start].text {
      start += 1
    }
    var end = 0
    while end < shorter - start,
      old[old.count - 1 - end].text == new[new.count - 1 - end].text
    {
      end += 1
    }
    var moved: [Int: Opening] = [:]
    let chosen = cursor
    if case .fold? = chosen {
      cursor = nil
    }
    for fold in held {
      guard let opening = openedFolds.removeValue(forKey: fold.from),
        fold.lines.upperBound <= old.count
      else {
        continue
      }
      let index: Int
      if fold.lines.lowerBound < start {
        index = fold.lines.lowerBound
      } else if fold.lines.lowerBound >= old.count - end {
        index = fold.lines.lowerBound + new.count - old.count
      } else {
        continue
      }
      let from = fold.from + number(of: index) - fold.number
      moved[from] = opening
      if chosen == .fold(from: fold.from) {
        cursor = .fold(from: from)
      }
    }
    // What is left held no line, so it has nothing to move with.
    openedFolds.merge(moved) { _, moved in moved }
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
    var folds: [DrawnFold] = []
    var lineCount = 0
    var shownLines = 0
    var footer: Row?
  }

  /// The rows of a shape.
  private struct Rows: Equatable, Sendable {
    var shape = Shape()
    /// The cells its lines are broken to, `nil` when none is broken.
    var columns: Int?
    var segments: [Segment] = []
    var count = 0
    /// The cells of the longest line that has a row.
    var longest = 0

    mutating func append(_ kind: Segment.Kind, line: Int, rows: Int = 1) {
      segments.append(Segment(row: count, line: line, kind: kind))
      count += rows
    }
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
      /// One line of several rows.
      case wrapped(CodeWrapping)
    }

    /// The first row.
    var row: Int
    /// The line of the first row, or the one that comes next.
    var line: Int
    var kind: Kind
  }

  /// What the first row in view shows, in words that outlast a new layout.
  private enum Place {
    case fold(line: Int)
    case footer
    case jump(line: Int)
    case line(Int, part: Int)
  }

  /// The folds that have a row: those that hold a line, without those that overlap one
  /// that starts first, or a longer one that starts with them.
  private func drawnFolds() -> [DrawnFold] {
    var drawn: [DrawnFold] = []
    for given in foldOrder {
      let fold = folds[given]
      let lines = lines(of: fold)
      guard !lines.isEmpty, lines.lowerBound >= drawn.last?.lines.upperBound ?? 0 else {
        continue
      }
      drawn.append(
        DrawnFold(
          given: given, lines: lines,
          isOpen: openedFolds[fold.from]?.isOpen ?? false))
    }
    return drawn
  }

  /// Lays the rows again if what they are made from changed, then holds both offsets to
  /// their limits.
  private mutating func layOut(keepingPlace: Bool) {
    let folds = drawnFolds()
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
    // The scroll mark takes two cells, and leaves the source at least one.
    let beside = max(full - 2, min(full, 1))
    // A closed fold that holds every line past the preview leaves it nothing to show.
    let footer = limit.flatMap { limit -> Row? in
      // A closed fold that crosses the limit stands for its lines past it.
      let held = folds.last { !$0.isOpen && $0.lines.lowerBound < limit }
      let hidden = lineCount - max(limit, held?.lines.upperBound ?? 0)
      return hidden == 0 ? nil : isPreviewOpen ? .less : .more(hidden)
    }
    // Wrapped lines have no bar, and the rows of others do not depend on it.
    hasBar = false
    let shape = Shape(
      folds: folds, lineCount: lineCount, shownLines: shownLines, footer: footer)
    let place = keepingPlace ? place(ofRow: top) : nil
    // What a size query asks for: at no width in particular, and at the block's own.
    let unbroken = rows(of: shape, brokenAt: nil)
    let whole = rows(of: shape, brokenAt: breaks(at: full))
    laid = whole
    if scrollsRows {
      laid = rows(of: shape, brokenAt: breaks(at: beside))
    }
    keptRows = [unbroken, whole, laid]
    if let place {
      top = row(of: place)
    }
    let moves = scrollsSideways && !wraps
    // The bar can take the row that makes the rows scroll, and the scroll mark the cells
    // that make a line too long.
    hasBar = moves && needsBar(columns: full)
    columns = scrollsRows ? beside : full
    hasBar = moves && needsBar(columns: columns)
    sideways.fit(content: moves ? max(laid.longest, longestBeside) : 0, viewport: columns)
    if let wanted = wantedTop, let viewport, viewport > 0 {
      top = rows(ofLine: firstLine(numberedFrom: wanted)).lowerBound
      if top <= lastTop {
        wantedTop = nil
      }
    }
    if let spot = wantedSpot, let viewport, viewport > 0 {
      show(spot, viewport: viewport, columns: columns)
    }
    // With no room for a row there is no view to fill, so the place is kept.
    top = min(top, viewport == 0 ? max(rowCount - 1, 0) : lastTop)
  }

  /// Puts the line of `spot` in the middle of the `viewport` rows, and its column in the
  /// middle of the `columns` when it would be past them.
  private mutating func show(_ spot: CodeSpot, viewport: Int, columns: Int) {
    guard let line = index(numbered: spot.line) else {
      return
    }
    let row = rows(ofLine: line).lowerBound
    if !(spot.leavesLineInView && (top..<top + viewport).contains(row)) {
      top = max(row - (viewport - 1) / 2, 0)
    }
    var cell = 0
    var character = 1
    source.walk(line) { _, _, column, cells in
      cell = character < spot.column ? column + cells : column
      character += 1
      return character <= spot.column
    }
    let target = cell < columns ? 0 : cell - columns / 2
    _ = sideways.move(by: target - sideways.offset)
  }

  /// Whether a line is longer than `columns`, and the bar leaves the lines a row.
  private func needsBar(columns: Int) -> Bool {
    columns > 0 && max(laid.longest, longestBeside) > columns
      && room.map { $0 > 1 } ?? true
  }

  /// The cells to break lines to where the source has `columns`, `nil` when none breaks.
  private func breaks(at columns: Int) -> Int? {
    wraps && columns > 0 && columns < longest ? columns : nil
  }

  /// The rows of `shape`, laid only when none are kept.
  private mutating func rows(of shape: Shape, brokenAt columns: Int?) -> Rows {
    if let kept = keptRows.first(where: { $0.shape == shape && $0.columns == columns }) {
      return kept
    }
    let rows = lay(shape, columns: columns)
    keptRows.append(rows)
    return rows
  }

  private mutating func lay(_ shape: Shape, columns: Int?) -> Rows {
    layouts += 1
    var rows = Rows(shape: shape, columns: columns)
    var pieces: [CodePiece] = []
    var line = 0
    var fold = 0
    var jump = 0
    while line < shape.shownLines {
      while jump < jumps.count, jumps[jump] < line {
        jump += 1
      }
      if jump < jumps.count, jumps[jump] == line {
        rows.append(.jump, line: line)
        jump += 1
      }
      if fold < shape.folds.count, shape.folds[fold].lines.lowerBound == line {
        rows.append(.fold(fold), line: line)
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
      append(line..<end, to: &rows, pieces: &pieces)
      line = end
    }
    switch shape.footer {
    case .less: rows.append(.less, line: shape.shownLines)
    case .more(let count): rows.append(.more(count), line: shape.shownLines)
    default: break
    }
    return rows
  }

  /// Adds the rows of the lines in `run`, broken to the columns of `rows`.
  private mutating func append(
    _ run: Range<Int>, to rows: inout Rows, pieces: inout [CodePiece]
  ) {
    var first = run.lowerBound
    for width in source.widths[run.clamped(to: source.widths.indices)] {
      rows.longest = max(rows.longest, width)
    }
    if let columns = rows.columns {
      for index in run
      where index < source.widths.count && source.widths[index] > columns {
        if first < index {
          rows.append(.lines, line: first, rows: index - first)
        }
        let wrapping: CodeWrapping
        if let known = source.wrapping(of: index, columns: columns) {
          wrapping = known
        } else {
          linesLaid += 1
          wrapping = source.wrap(index, columns: columns, pieces: &pieces)
        }
        rows.append(.wrapped(wrapping), line: index, rows: wrapping.starts.count)
        first = index + 1
      }
    }
    if first < run.upperBound {
      rows.append(.lines, line: first, rows: run.upperBound - first)
    }
  }

  private func segmentPlace(ofRow row: Int) -> Int {
    Self.firstIndex(in: segments.count) { segments[$0].row > row } - 1
  }

  /// The rows of the line at `index`, or the one row that stands for it.
  private func rows(ofLine index: Int) -> Range<Int> {
    guard index < shownLines else {
      return max(rowCount - 1, 0)..<rowCount
    }
    let segment =
      segments[Self.firstIndex(in: segments.count) { segments[$0].line > index } - 1]
    switch segment.kind {
    case .lines:
      let row = segment.row + index - segment.line
      return row..<row + 1
    case .wrapped(let wrapping):
      return segment.row..<segment.row + wrapping.starts.count
    default:
      return segment.row..<segment.row + 1
    }
  }

  private func place(ofRow row: Int) -> Place? {
    guard row >= 0, row < rowCount else {
      return nil
    }
    let segment = segments[segmentPlace(ofRow: row)]
    switch segment.kind {
    case .fold:
      return .fold(line: segment.line)
    case .jump:
      return .jump(line: segment.line)
    case .less, .more:
      return .footer
    case .lines:
      return .line(segment.line + row - segment.row, part: 0)
    case .wrapped:
      return .line(segment.line, part: row - segment.row)
    }
  }

  private func row(of place: Place) -> Int {
    let line: Int
    var part = 0
    switch place {
    case .footer:
      return max(rowCount - 1, 0)
    case .fold(let index), .jump(let index):
      line = index
    case .line(let index, let held):
      line = index
      part = held
    }
    // The fold's or the jump's own row, while it is still there.
    var next = Self.firstIndex(in: segments.count) { segments[$0].line >= line }
    while line < shownLines, next < segments.count, segments[next].line == line {
      switch (place, segments[next].kind) {
      case (.fold, .fold), (.jump, .jump):
        return segments[next].row
      default:
        next += 1
      }
    }
    let rows = rows(ofLine: line)
    return rows.isEmpty ? 0 : min(rows.lowerBound + part, rows.upperBound - 1)
  }

  private func fold(atRow row: Int) -> DrawnFold? {
    guard row >= 0, row < rowCount,
      case .fold(let place) = segments[segmentPlace(ofRow: row)].kind
    else {
      return nil
    }
    return laid.shape.folds[place]
  }
}

// MARK: - The source as read

/// A drawn character as wrapping sees it.
private struct CodePiece {
  var column: Int
  var cells: Int
  var isBlank: Bool
  /// Whether a row can end after it.
  var isBreak: Bool

  /// `byte` is the character when it is one of ASCII.
  init(_ byte: UInt8?, column: Int, cells: Int) {
    self.column = column
    self.cells = cells
    isBlank = byte == UInt8(ascii: " ") || byte == UInt8(ascii: "\t")
    isBreak =
      isBlank || byte == UInt8(ascii: ",") || byte == UInt8(ascii: ")")
      || byte == UInt8(ascii: "]") || byte == UInt8(ascii: "}")
  }
}

/// Where the rows of a wrapped line start.
private struct CodeWrapping: Equatable, Sendable {
  /// The column of the line each row starts at.
  var starts: [Int]
  /// The cells the rows after the first are set in.
  var indent: Int
}

/// The source as read: its lines, how wide each is, and where the rows of those wrapped so
/// far start.
private struct CodeSource: Equatable, Sendable {
  /// Where a very long line stops.
  private struct Cut: Equatable, Sendable {
    /// The UTF-8 offset of the first character left out.
    var end: Int
    /// The characters left out.
    var rest: Int
  }

  private struct Wrappings: Equatable, Sendable {
    var columns: Int
    var lines: [Int: CodeWrapping]
  }

  /// The numbers of columns whose rows are kept: the width a block is measured at, and
  /// the one it is placed at with and without the scroll mark, with one to spare.
  private static let widthsKept = 4

  private(set) var text = ""
  private(set) var tokens: [SyntaxToken] = []
  private(set) var tabWidth = 2
  /// The words that end a line that is cut.
  private(set) var words = Wording().code
  private(set) var lines: [SyntaxLines.Line] = []
  /// The cells of each line.
  private(set) var widths: [Int] = []
  /// The cells of the longest line.
  private(set) var longest = 0
  private var cuts: [Int: Cut] = [:]
  private var wrappings: [Wrappings] = []

  init() {}

  init(_ text: String, tokens: [SyntaxToken], tabWidth: Int, words: Wording.Code) {
    self.text = text
    self.tokens = tokens
    self.tabWidth = tabWidth
    self.words = words
    lines = SyntaxLines(text, tokens: tokens).lines
    widths.reserveCapacity(lines.count)
    for index in lines.indices {
      let text = lines[index].text
      if text.utf8.count > CodeState.lineByteLimit {
        cuts[index] = Self.cut(text)
      }
      let width = cuts[index] == nil ? asciiWidth(of: text) : nil
      widths.append(width ?? walkedWidth(of: index))
      longest = max(longest, widths[index])
    }
  }

  private static func cut(_ text: String) -> Cut {
    var index = text.startIndex
    var end = 0
    while index < text.endIndex {
      let length = text[index].utf8.count
      guard end + length <= CodeState.lineByteLimit else {
        break
      }
      end += length
      text.formIndex(after: &index)
    }
    return Cut(end: end, rest: text[index...].count)
  }

  /// Whether this was read from the same.
  func reads(
    _ text: String, tokens: [SyntaxToken], tabWidth: Int, words: Wording.Code
  ) -> Bool {
    self.text == text && self.tokens == tokens && self.tabWidth == tabWidth
      && self.words.countsCharacters(as: words)
  }

  /// Visits the drawn characters of a line until `body` answers `false`, each with the
  /// column it has counted from the line's start.
  func walk(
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
    for character in cut.map({ words.moreCharacters($0.rest) }) ?? "" {
      let cells = cells(of: character, at: column)
      guard body(character, nil, column, cells) else {
        return
      }
      column += cells
    }
  }

  func wrapping(of index: Int, columns: Int) -> CodeWrapping? {
    wrappings.first { $0.columns == columns }?.lines[index]
  }

  /// Finds where each row of a line starts, and keeps it. A row ends after a blank, a
  /// comma or a closing bracket, or anywhere when there is none past the line's own
  /// indent; blanks that do not fit stay on the row they follow. The rows after the first
  /// are set two cells in from the line's indent, as far as four cells of source are left.
  mutating func wrap(
    _ index: Int, columns: Int, pieces: inout [CodePiece]
  ) -> CodeWrapping {
    read(index, into: &pieces)
    let leading = pieces.prefix(while: \.isBlank).count
    let indentation = leading < pieces.count ? pieces[leading].column : 0
    let continuation = min(indentation + 2, max(columns - 4, 0))
    var starts = [0]
    var start = 0
    while start < pieces.count {
      let indent = start == 0 ? 0 : continuation
      let origin = pieces[start].column
      var end = start
      var lastBreak: Int?
      while end < pieces.count {
        let piece = pieces[end]
        let reach = indent + piece.column + piece.cells - origin
        guard end == start || piece.isBlank || reach <= columns else {
          break
        }
        if end >= leading, piece.isBreak {
          lastBreak = end + 1
        }
        end += 1
      }
      guard end < pieces.count else {
        break
      }
      start = lastBreak ?? end
      starts.append(pieces[start].column)
    }
    let wrapping = CodeWrapping(starts: starts, indent: continuation)
    if let place = wrappings.firstIndex(where: { $0.columns == columns }) {
      wrappings[place].lines[index] = wrapping
    } else {
      if wrappings.count == Self.widthsKept {
        wrappings.removeFirst()
      }
      wrappings.append(Wrappings(columns: columns, lines: [index: wrapping]))
    }
    return wrapping
  }

  /// Fills `pieces` with the characters of a line that take cells, without taking a line
  /// of ASCII apart into characters.
  private func read(_ index: Int, into pieces: inout [CodePiece]) {
    pieces.removeAll(keepingCapacity: true)
    if cuts[index] == nil {
      var column = 0
      var isASCII = true
      for byte in lines[index].text.utf8 {
        guard byte < 0x80 else {
          isASCII = false
          break
        }
        let cells = cells(ofByte: byte, at: column)
        if cells > 0 {
          pieces.append(CodePiece(byte, column: column, cells: cells))
          column += cells
        }
      }
      if isASCII {
        return
      }
      pieces.removeAll(keepingCapacity: true)
    }
    walk(index) { character, _, column, cells in
      if cells > 0 {
        let byte = character.endsTextLine ? UInt8(ascii: " ") : character.asciiValue
        pieces.append(CodePiece(byte, column: column, cells: cells))
      }
      return true
    }
  }

  /// The cells of a line of ASCII, or `nil` when it has more than that.
  private func asciiWidth(of text: String) -> Int? {
    var width = 0
    for byte in text.utf8 {
      guard byte < 0x80 else {
        return nil
      }
      width += cells(ofByte: byte, at: width)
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

  private func cells(of character: Character, at column: Int) -> Int {
    if let byte = character.asciiValue {
      return cells(ofByte: byte, at: column)
    }
    // A line of code ends only at a line feed, so a line or paragraph separator is a blank.
    if character.endsTextLine {
      return 1
    }
    return storedCellWidth(of: String(character)) ?? 0
  }

  private func cells(ofByte byte: UInt8, at column: Int) -> Int {
    if byte == UInt8(ascii: "\t") {
      return tabWidth - column % tabWidth
    }
    return (0x20..<0x7F).contains(byte) ? 1 : 0
  }
}
