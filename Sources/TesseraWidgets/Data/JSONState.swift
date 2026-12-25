@_spi(Kinds) import TesseraCore
import TesseraTerminalCore

/// What a ``JSON`` keeps for itself, and the lines it shows of its tree: which values are
/// unfolded, the value the keys act on, and how far the lines are scrolled. It draws nothing
/// and sends nothing.
///
/// A value is known by its index in the ``JSONTree``. ``lines`` holds the index of a value
/// once for each line it takes, so the indices rise from the first line to the last: a value
/// is found by halving, and folding one changes only its own stretch of lines.
package struct JSONState: Equatable, Sendable {
  /// What the layout knows of the value at an index: nil when it stands whole in its row, so
  /// that it has no chevron, or else what makes the rows of text that stand under its key
  /// when it is unfolded: a string wrapped, and none for an object or a list, whose entries
  /// follow. Unfolded, the value takes a line for its key and one for each of those rows,
  /// not counting the values inside it. A folded or a whole value takes one line.
  ///
  /// It is asked only of values that are unfolded and of the one a key or a press folds, and
  /// the rows are made only for those that are unfolded.
  package typealias Fit = (Int) -> (() -> [String])?

  /// Told of each time the lines of a whole tree are laid out, for a test that counts them.
  @TaskLocal static var onLayOut: (@Sendable () -> Void)?

  /// The last text that was JSON.
  package private(set) var tree: JSONTree?
  /// Where the text the program holds now stops being JSON, or nil while it is JSON.
  package private(set) var failure: JSONTree.Failure?
  /// The values that were unfolded, also those a folded one hides and those that now stand
  /// whole.
  package private(set) var unfolded: Set<Int> = []
  /// The value the keys act on. Its first line carries the cursor.
  package private(set) var cursor = 0

  private var scroll = ListScroll()
  private var laid: [Int] = []
  private var texts: [Int: [String]] = [:]
  /// The `open` the folds started from.
  package private(set) var open = 0
  package private(set) var width = 0
  private var wording = Wording()
  /// The size at whose full width the rows overflow, set while they are laid out beside a
  /// scroll mark and forgotten with any change of the rows.
  package var overflowed: TerminalSize?
  /// The lines the view holds, `Int.max` when it takes all there are.
  private var height = Int.max
  /// Whether the wheel moved the lines last and left the cursor out of view, where a new
  /// height or new content leaves it.
  private var isCursorLeft = false

  /// The index of the value on each line, none while the text is not JSON.
  package var lines: [Int] { failure == nil ? laid : [] }

  /// The first line in view.
  package var offset: Int { failure == nil ? scroll.offset : 0 }

  private var visible: Int { min(height, laid.count) }

  package init() {}

  /// Where each value of `old` stands in `new` by its path, in which a key that is there
  /// twice means its first entry, and how many entries of `new` were read to find out.
  package static func places(
    of old: JSONTree, in new: JSONTree
  ) -> (places: [Int?], entriesRead: Int) {
    var places = [Int?](repeating: nil, count: old.nodes.count)
    places[0] = 0
    // The entries by key of each value of `new` that was looked into, so that a key written
    // many times in `old` reads the value it means once.
    var keyed: [Int: [JSONTree.Key: Int]] = [:]
    var entriesRead = 0
    // A value stands before the values it holds, so its place is known before theirs.
    for value in old.nodes.indices where old.nodes[value].childCount > 0 {
      guard let place = places[value] else {
        continue
      }
      var entries = keyed[place]
      if entries == nil {
        var read = [JSONTree.Key: Int](minimumCapacity: new.nodes[place].childCount)
        for entry in new.children(of: place) {
          entriesRead += 1
          if let key = new.nodes[entry].key, read[key] == nil {
            read[key] = entry
          }
        }
        keyed[place] = read
        entries = read
      }
      for child in old.children(of: value) {
        places[child] = old.nodes[child].key.flatMap { entries?[$0] }
      }
    }
    return (places, entriesRead)
  }

  /// The objects and lists of `tree` that `levels` unfolds, the empty ones among them, so
  /// that one that fills later is already unfolded.
  private static func opened(_ tree: JSONTree, levels: Int) -> Set<Int> {
    guard levels > 0 else {
      return []
    }
    var depths = [Int](repeating: 0, count: tree.nodes.count)
    var opened: Set<Int> = []
    // Not the outermost value: it has no row to unfold, and its mark would pass to a string
    // that takes its place.
    for value in tree.nodes.indices.dropFirst() {
      let node = tree.nodes[value]
      if let parent = node.parent, parent > 0 {
        depths[value] = depths[parent] + 1
      }
      if depths[value] < levels, holdsValues(node.value) {
        opened.insert(value)
      }
    }
    return opened
  }

  private static func holdsValues(_ value: JSONTree.Value) -> Bool {
    value == .array || value == .object
  }

  private static func firstLine(from value: Int, in lines: [Int]) -> Int {
    var low = 0
    var high = lines.count
    while low < high {
      let middle = (low + high) / 2
      if lines[middle] < value {
        low = middle + 1
      } else {
        high = middle
      }
    }
    return low
  }

  /// The rows of text under the first line of the value at `value`, while it is unfolded.
  package func text(of value: Int) -> [String] { texts[value] ?? [] }

  // MARK: - Content

  /// Takes what the program holds now. `width` is the cells the rows have, which decides
  /// what stands whole; `height` the lines the view holds, nil when it takes them all.
  ///
  /// A changed `open` starts the folds over. A new tree keeps the folds and the cursor by
  /// path. A text that is not JSON shows no lines, and the next one that is carries over
  /// from the last that was.
  package mutating func update(
    _ content: Result<JSONTree, JSONTree.Failure>, open: Int, width: Int, height: Int?,
    wording: Wording = Wording(), fit: Fit
  ) {
    switch content {
    case .failure(let failure):
      self.failure = failure
    case .success(let tree):
      failure = nil
      let height = height ?? .max
      let isNewRows =
        tree != self.tree || open != self.open || width != self.width
        || !wording.lines.countsTextLines(as: self.wording.lines)
      guard isNewRows || height != self.height else {
        return
      }
      self.height = height
      if isNewRows {
        self.wording = wording
        layOut(tree, open: open, width: width, fit: fit)
      }
      settle()
    }
  }

  private mutating func layOut(_ tree: JSONTree, open: Int, width: Int, fit: Fit) {
    Self.onLayOut?()
    let old = self.tree
    // Where the values of the old tree stand in a new one; nil when the tree is the same.
    let places = old.flatMap { $0 == tree ? nil : Self.places(of: $0, in: tree).places }
    if old == nil || open != self.open {
      unfolded = Self.opened(tree, levels: open)
    } else if let old, let places {
      // Values that were there stay as they stood, also an emptied one; only new ones
      // start as `open` says.
      var carried = Self.opened(tree, levels: open)
      for value in old.nodes.indices where Self.holdsValues(old.nodes[value].value) {
        if let place = places[value] {
          carried.remove(place)
        }
      }
      for value in unfolded {
        if let place = places[value] {
          carried.insert(place)
        }
      }
      unfolded = carried
    }
    overflowed = nil
    let oldLines = laid
    let oldCursor = cursor
    self.tree = tree
    self.open = open
    self.width = width
    texts = [:]
    // The outermost object or list has no row of its own, unless it is empty.
    let values = tree.nodes[0].childCount > 0 ? 1..<tree.nodes.count : 0..<1
    laid = linesOf(values, in: tree, fit: fit)

    // The cursor's value, or the nearest row above it that still shows.
    cursor = laid[0]
    let above = oldLines.prefix(Self.firstLine(from: oldCursor, in: oldLines) + 1)
    for value in above.reversed() {
      if let place = places == nil ? value : places?[value], !span(of: place).isEmpty {
        cursor = place
        break
      }
    }
  }

  /// The lines of the values in `values`, a whole stretch of `tree`.
  private mutating func linesOf(_ values: Range<Int>, in tree: JSONTree, fit: Fit)
    -> [Int]
  {
    var lines: [Int] = []
    var value = values.lowerBound
    while value < values.upperBound {
      if unfolded.contains(value), let rows = fit(value) {
        let text = rows()
        texts[value] = text.isEmpty ? nil : text
        lines.append(contentsOf: repeatElement(value, count: 1 + text.count))
        value += 1
      } else {
        lines.append(value)
        value = tree.nodes[value].end
      }
    }
    return lines
  }

  // MARK: - Facts

  /// The lines of the value at `value`, not counting the values inside it; empty when it
  /// does not show.
  package func span(of value: Int) -> Range<Int> {
    guard failure == nil else {
      return 0..<0
    }
    return Self.firstLine(
      from: value, in: laid)..<Self.firstLine(from: value + 1, in: laid)
  }

  /// Whether the row of the value at `value` has a chevron, folded or unfolded.
  package func hasChevron(_ value: Int, fit: Fit) -> Bool {
    fit(value) != nil
  }

  // MARK: - Keys

  /// Whether `->` does anything: it unfolds a folded value, or enters an unfolded one that
  /// has entries.
  package func canEnter(fit: Fit) -> Bool {
    guard let tree, !lines.isEmpty, hasChevron(cursor, fit: fit) else {
      return false
    }
    return !unfolded.contains(cursor) || tree.nodes[cursor].childCount > 0
  }

  /// Whether `<-` does anything: it folds an unfolded value, or leaves for the one that
  /// holds this one.
  package func canLeave(fit: Fit) -> Bool {
    guard let tree, !lines.isEmpty else {
      return false
    }
    if unfolded.contains(cursor), hasChevron(cursor, fit: fit) {
      return true
    }
    return tree.nodes[cursor].parent.map { $0 > 0 } ?? false
  }

  // Each of the transitions below returns whether it was consumed.

  /// `↓` and `j`.
  package mutating func moveDown() -> Bool {
    guard !lines.isEmpty else {
      return false
    }
    let span = span(of: cursor)
    if outgrowsView(span), isInSight(span), span.upperBound > offset + visible {
      return scrollLines(by: 1)
    }
    if span.upperBound < laid.count {
      return move(to: laid[span.upperBound])
    }
    return bringBack(span)
  }

  /// `↑` and `k`.
  package mutating func moveUp() -> Bool {
    guard !lines.isEmpty else {
      return false
    }
    let span = span(of: cursor)
    if outgrowsView(span), isInSight(span), span.lowerBound < offset {
      return scrollLines(by: -1)
    }
    if span.lowerBound > 0 {
      return move(to: laid[span.lowerBound - 1], atEnd: true)
    }
    return bringBack(span)
  }

  /// `Home` and `g`.
  package mutating func moveToFirst() -> Bool {
    guard let first = lines.first else {
      return false
    }
    // A tall first value that was read into still has its first line to go back to.
    return first == cursor && offset == 0 ? false : move(to: first)
  }

  /// `End` and `G`.
  package mutating func moveToLast() -> Bool {
    guard let last = lines.last else {
      return false
    }
    return last == cursor ? bringBack(span(of: last)) : move(to: last)
  }

  /// `PgDn`. `onScreen` is the lines on screen, fewer than the view holds where a scroll
  /// view around it cuts them; nil when all it holds are on screen.
  package mutating func pageDown(onScreen: Range<Int>? = nil) -> Bool {
    page(isDown: true, onScreen: onScreen)
  }

  /// `PgUp`.
  package mutating func pageUp(onScreen: Range<Int>? = nil) -> Bool {
    page(isDown: false, onScreen: onScreen)
  }

  /// `→`: unfolds a folded value, or goes to the first entry of an unfolded one.
  package mutating func right(fit: Fit) -> Bool {
    guard let tree, !lines.isEmpty, hasChevron(cursor, fit: fit) else {
      return false
    }
    if !unfolded.contains(cursor) {
      return toggle(fit: fit)
    }
    guard tree.nodes[cursor].childCount > 0 else {
      return false
    }
    return move(to: cursor + 1)
  }

  /// `←`: folds an unfolded value, or goes to the value that holds this one.
  package mutating func left(fit: Fit) -> Bool {
    guard let tree, !lines.isEmpty else {
      return false
    }
    if unfolded.contains(cursor), toggle(fit: fit) {
      return true
    }
    guard let parent = tree.nodes[cursor].parent, parent > 0 else {
      return false
    }
    return move(to: parent)
  }

  /// `Enter` and `Space`: folds or unfolds a value with a chevron.
  package mutating func toggle(fit: Fit) -> Bool {
    guard !lines.isEmpty, fold(cursor, fit: fit) else {
      return false
    }
    isCursorLeft = false
    reveal()
    return true
  }

  // MARK: - Mouse

  /// A click on a row brings the cursor and leaves the lines where they are.
  package mutating func press(_ value: Int) -> Bool {
    guard shows(value) else {
      return false
    }
    cursor = value
    isCursorLeft = false
    return true
  }

  /// A click on a chevron, a double click on a row, or one press under `.firstPress`: brings
  /// the cursor, then folds or unfolds. False when the row has no chevron, with the cursor
  /// brought all the same.
  package mutating func pressFold(_ value: Int, fit: Fit) -> Bool {
    guard press(value), fold(value, fit: fit) else {
      return false
    }
    scroll = scroll.clamped(count: laid.count, visible: visible)
    if !isInSight(span(of: cursor)) {
      reveal()
    }
    return true
  }

  /// A notch of the wheel, which leaves the cursor where it is.
  package mutating func wheel(isDown: Bool) -> Bool {
    !lines.isEmpty
      && scrollLines(by: isDown ? ListScroll.wheelRows : -ListScroll.wheelRows)
  }

  // MARK: - Moving

  private func shows(_ value: Int) -> Bool {
    !lines.isEmpty && !span(of: value).isEmpty
  }

  private mutating func fold(_ value: Int, fit: Fit) -> Bool {
    guard let tree, hasChevron(value, fit: fit) else {
      return false
    }
    let end = tree.nodes[value].end
    let stretch =
      Self.firstLine(from: value, in: laid)..<Self.firstLine(from: end, in: laid)
    if unfolded.remove(value) == nil {
      // Lines are only added, so rows that overflowed still do.
      unfolded.insert(value)
      let inside = linesOf(value..<end, in: tree, fit: fit)
      laid.replaceSubrange(stretch, with: inside)
    } else {
      overflowed = nil
      texts[value] = nil
      laid.replaceSubrange(stretch, with: CollectionOfOne(value))
    }
    return true
  }

  private func outgrowsView(_ span: Range<Int>) -> Bool {
    span.count > visible
  }

  private func isInSight(_ span: Range<Int>) -> Bool {
    span.upperBound > offset && span.lowerBound < offset + visible
  }

  /// Whether nothing is left to bring into view: all of a value the view can hold, or any of
  /// a taller one.
  private func isInView(_ span: Range<Int>) -> Bool {
    outgrowsView(span)
      ? isInSight(span)
      : span.lowerBound >= offset && span.upperBound <= offset + visible
  }

  /// Scrolls the least distance that shows the cursor's value whole. One the view cannot
  /// hold shows its first line, or with `atEnd` its last, to be read upward from there.
  private mutating func reveal(atEnd: Bool = false) {
    let span = span(of: cursor)
    let outgrows = outgrowsView(span)
    if atEnd || !outgrows {
      scroll = scroll.revealing(span.upperBound - 1, count: laid.count, visible: visible)
    }
    if !atEnd || !outgrows {
      scroll = scroll.revealing(span.lowerBound, count: laid.count, visible: visible)
    }
  }

  /// After new lines or a new height: the cursor stays in view, unless the wheel moved the
  /// lines away from it. A taller value that is being read keeps its place.
  private mutating func settle() {
    scroll = scroll.clamped(count: laid.count, visible: visible)
    if isInView(span(of: cursor)) {
      isCursorLeft = false
    } else if !isCursorLeft {
      reveal()
    }
  }

  private mutating func move(to value: Int, atEnd: Bool = false) -> Bool {
    cursor = value
    isCursorLeft = false
    reveal(atEnd: atEnd)
    return true
  }

  /// The end of the rows in one direction: a key brings a cursor out of view back, and else
  /// goes on to the views around.
  private mutating func bringBack(_ span: Range<Int>) -> Bool {
    isInView(span) ? false : move(to: cursor)
  }

  /// The lines on screen less one. A taller value than the view holds is read through
  /// before the cursor leaves it.
  ///
  /// Where a scroll view around has lines of this view to show in the key's direction, the
  /// press is left to it while the cursor's value has lines off screen that way. So is a
  /// `PgUp` to a value that starts more than a screen further up: the scroll view would
  /// bring its first line into view and pass lines on the way.
  private mutating func page(isDown: Bool, onScreen: Range<Int>?) -> Bool {
    let screen = onScreen ?? offset..<offset + visible
    let shown = screen.count
    guard !lines.isEmpty, laid.count > shown else {
      return false
    }
    let span = span(of: cursor)
    let isCut =
      isDown ? screen.upperBound < offset + visible : screen.lowerBound > offset
    let isOffScreen =
      isDown ? span.upperBound > screen.upperBound : span.lowerBound < screen.lowerBound
    if isCut, isOffScreen {
      return false
    }
    let step = max(shown - 1, 1)
    let hidden = isDown ? span.upperBound - offset - visible : offset - span.lowerBound
    if outgrowsView(span), isInSight(span), hidden > 0 {
      return scrollLines(by: isDown ? min(step, hidden) : -min(step, hidden))
    }
    var target: Int
    if isDown {
      let from = span.count > shown ? span.upperBound - 1 : span.lowerBound
      target = laid[min(from + step, laid.count - 1)]
      if target == cursor, span.upperBound < laid.count {
        target = laid[span.upperBound]
      }
    } else {
      target = laid[max(span.lowerBound - step, 0)]
    }
    guard target != cursor else {
      return bringBack(span)
    }
    if isCut, !isDown, self.span(of: target).lowerBound < screen.lowerBound - shown {
      return false
    }
    // As on a tree: the lines move with a cursor that was in view, so that it keeps its
    // place on screen.
    if isInView(span) {
      scroll = scroll.scrolled(
        by: isDown ? step : -step, count: laid.count, visible: visible)
    }
    return move(to: target, atEnd: !isDown)
  }

  private mutating func scrollLines(by rows: Int) -> Bool {
    let moved = scroll.scrolled(by: rows, count: laid.count, visible: visible)
    guard moved != scroll else {
      return false
    }
    scroll = moved
    isCursorLeft = !isInView(span(of: cursor))
    return true
  }
}
