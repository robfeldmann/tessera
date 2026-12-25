/// What a ``JSON`` keeps for itself, and the lines it shows of its tree: which values are
/// unfolded, the value the keys act on, and how far the lines are scrolled. It draws nothing
/// and sends nothing.
///
/// A value is known by its index in the ``JSONTree``. ``lines`` holds the index of a value
/// once for each line it takes, so the indices rise from the first line to the last: a value
/// is found by halving, and folding one changes only its own stretch of lines.
package struct JSONState: Equatable, Sendable {
  /// What the layout knows of the value at an index: nil when it stands whole in its row, so
  /// that it has no chevron, or else the lines it takes unfolded, not counting the values
  /// inside it. A folded or a whole value takes one line. An empty object or list is whole,
  /// whatever this says of it.
  ///
  /// It is asked only of values that are unfolded and of the one a key or a press folds.
  package typealias Fit = (Int) -> Int?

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
  private var open = 0
  private var width = 0
  /// The lines the view holds, `Int.max` when it takes all there are.
  private var height = Int.max
  /// Whether the wheel moved the lines last and left the cursor out of sight, where a new
  /// height or new content leaves it.
  private var isCursorLeft = false

  /// The index of the value on each line, none while the text is not JSON.
  package var lines: [Int] { failure == nil ? laid : [] }

  /// The first line in view.
  package var offset: Int { scroll.offset }

  private var visible: Int { min(height, laid.count) }

  package init() {}

  private static func ownLines(_ value: Int, in tree: JSONTree, fit: Fit) -> Int? {
    let node = tree.nodes[value]
    if node.childCount == 0, node.value == .array || node.value == .object {
      return nil
    }
    return fit(value)
  }

  /// The objects and lists of `tree` that `levels` unfolds.
  private static func opened(_ tree: JSONTree, levels: Int) -> Set<Int> {
    guard levels > 0 else {
      return []
    }
    var depths = [Int](repeating: 0, count: tree.nodes.count)
    var opened: Set<Int> = []
    for value in tree.nodes.indices {
      let node = tree.nodes[value]
      if let parent = node.parent, parent > 0 {
        depths[value] = depths[parent] + 1
      }
      if node.childCount > 0, depths[value] < levels {
        opened.insert(value)
      }
    }
    return opened
  }

  /// Where each value of `old` stands in `new` by its path, in which a key that is there
  /// twice means its first entry.
  private static func places(of old: JSONTree, in new: JSONTree) -> [Int?] {
    var places = [Int?](repeating: nil, count: old.nodes.count)
    places[0] = 0
    // A value stands before the values it holds, so its place is known before theirs.
    for value in old.nodes.indices where old.nodes[value].childCount > 0 {
      guard let place = places[value] else {
        continue
      }
      var entries = [JSONTree.Key: Int](minimumCapacity: new.nodes[place].childCount)
      for entry in new.children(of: place) {
        if let key = new.nodes[entry].key, entries[key] == nil {
          entries[key] = entry
        }
      }
      for child in old.children(of: value) {
        places[child] = old.nodes[child].key.flatMap { entries[$0] }
      }
    }
    return places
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

  // MARK: - Content

  /// Takes what the program holds now. `width` is the cells the rows have, which decides
  /// what stands whole; `height` the lines the view holds, nil when it takes them all.
  ///
  /// A changed `open` starts the folds over. A new tree keeps the folds and the cursor by
  /// path. A text that is not JSON shows no lines, and the next one that is carries over
  /// from the last that was.
  package mutating func update(
    _ content: Result<JSONTree, JSONTree.Failure>, open: Int, width: Int, height: Int?,
    fit: Fit
  ) {
    switch content {
    case .failure(let failure):
      self.failure = failure
    case .success(let tree):
      failure = nil
      let height = height ?? .max
      let isNewRows = tree != self.tree || open != self.open || width != self.width
      guard isNewRows || height != self.height else {
        return
      }
      self.height = height
      if isNewRows {
        layOut(tree, open: open, width: width, fit: fit)
      }
      settle()
    }
  }

  private mutating func layOut(_ tree: JSONTree, open: Int, width: Int, fit: Fit) {
    let old = self.tree
    // Where the values of the old tree stand in a new one; nil when the tree is the same.
    let places = old.flatMap { $0 == tree ? nil : Self.places(of: $0, in: tree) }
    if old == nil || open != self.open {
      unfolded = Self.opened(tree, levels: open)
    } else if let old, let places {
      // Values that were there stay as they stood; only new ones start as `open` says.
      var carried = Self.opened(tree, levels: open)
      for value in old.nodes.indices where old.nodes[value].childCount > 0 {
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
    let oldLines = laid
    let oldCursor = cursor
    self.tree = tree
    self.open = open
    self.width = width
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
  private func linesOf(_ values: Range<Int>, in tree: JSONTree, fit: Fit) -> [Int] {
    var lines: [Int] = []
    var value = values.lowerBound
    while value < values.upperBound {
      if unfolded.contains(value), let own = Self.ownLines(value, in: tree, fit: fit) {
        lines.append(contentsOf: repeatElement(value, count: own))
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
    Self.firstLine(from: value, in: laid)..<Self.firstLine(from: value + 1, in: laid)
  }

  /// The levels above the value at `value`; an entry of the outermost value has none.
  package func level(of value: Int) -> Int {
    var level = 0
    var parent = tree?.nodes[value].parent
    while let holder = parent, holder > 0 {
      level += 1
      parent = tree?.nodes[holder].parent
    }
    return level
  }

  /// What a copy of the cursor's value holds, nil while nothing shows: the text of a string,
  /// and anything else as JSON on one line.
  package func copyText() -> String? {
    guard let tree, !lines.isEmpty else {
      return nil
    }
    if case .string(let string) = tree.nodes[cursor].value {
      return string
    }
    var text = ""
    var closers: [(end: Int, bracket: Character)] = []
    for value in cursor..<tree.nodes[cursor].end {
      while let closer = closers.last, closer.end == value {
        text.append(closer.bracket)
        closers.removeLast()
      }
      let node = tree.nodes[value]
      if value != cursor, let parent = node.parent {
        if value != parent + 1 {
          text += ", "
        }
        if case .name(let name) = node.key {
          text += JSONTree.quoted(name) + ": "
        }
      }
      switch node.value {
      case .array:
        text += "["
        closers.append((node.end, "]"))
      case .bool(let bool):
        text += bool ? "true" : "false"
      case .null:
        text += "null"
      case .number(let number):
        text += number
      case .object:
        text += "{"
        closers.append((node.end, "}"))
      case .string(let string):
        text += JSONTree.quoted(string)
      }
    }
    for closer in closers.reversed() {
      text.append(closer.bracket)
    }
    return text
  }

  // MARK: - Keys

  // Each returns whether it was consumed.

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
      return move(to: laid[span.lowerBound - 1])
    }
    return bringBack(span)
  }

  /// `Home` and `g`.
  package mutating func moveToFirst() -> Bool {
    lines.first.map { jump(to: $0) } ?? false
  }

  /// `End` and `G`.
  package mutating func moveToLast() -> Bool {
    lines.last.map { jump(to: $0) } ?? false
  }

  /// `PgDn`.
  package mutating func pageDown() -> Bool {
    page(isDown: true)
  }

  /// `PgUp`.
  package mutating func pageUp() -> Bool {
    page(isDown: false)
  }

  /// `→`: unfolds a folded value, or goes to the first entry of an unfolded one.
  package mutating func right(fit: Fit) -> Bool {
    guard let tree, !lines.isEmpty, Self.ownLines(cursor, in: tree, fit: fit) != nil
    else {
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

  /// A click on a chevron folds or unfolds. The cursor stays, unless its row folds away,
  /// which brings it to the row that was pressed.
  package mutating func pressChevron(_ value: Int, fit: Fit) -> Bool {
    guard shows(value), fold(value, fit: fit) else {
      return false
    }
    if !shows(cursor) {
      cursor = value
    }
    scroll = scroll.clamped(count: laid.count, visible: visible)
    return true
  }

  /// A double click on a row, or one press under `.firstPress`: brings the cursor, then folds
  /// or unfolds. False when the row has no chevron, with the cursor brought all the same.
  package mutating func doublePress(_ value: Int, fit: Fit) -> Bool {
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
    guard let tree, Self.ownLines(value, in: tree, fit: fit) != nil else {
      return false
    }
    let end = tree.nodes[value].end
    let stretch =
      Self.firstLine(from: value, in: laid)..<Self.firstLine(from: end, in: laid)
    if unfolded.remove(value) == nil {
      unfolded.insert(value)
      laid.replaceSubrange(stretch, with: linesOf(value..<end, in: tree, fit: fit))
    } else {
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

  /// Scrolls the least distance that shows the cursor's value whole, or its first line where
  /// the view cannot hold it.
  private mutating func reveal() {
    let span = span(of: cursor)
    if !outgrowsView(span) {
      scroll = scroll.revealing(span.upperBound - 1, count: laid.count, visible: visible)
    }
    scroll = scroll.revealing(span.lowerBound, count: laid.count, visible: visible)
  }

  /// After new lines or a new height: the cursor stays in sight, unless the wheel moved the
  /// lines away from it. A taller value that is being read keeps its place.
  private mutating func settle() {
    scroll = scroll.clamped(count: laid.count, visible: visible)
    let span = span(of: cursor)
    if isInSight(span) {
      isCursorLeft = false
      if !outgrowsView(span) {
        reveal()
      }
    } else if !isCursorLeft {
      reveal()
    }
  }

  private mutating func move(to value: Int) -> Bool {
    cursor = value
    isCursorLeft = false
    reveal()
    return true
  }

  /// The end of the rows in one direction: a key brings a cursor out of view back, and else
  /// goes on to the views around.
  private mutating func bringBack(_ span: Range<Int>) -> Bool {
    isInView(span) ? false : move(to: cursor)
  }

  private mutating func jump(to value: Int) -> Bool {
    let span = span(of: value)
    if value == cursor, span.lowerBound >= offset, isInView(span) {
      return false
    }
    return move(to: value)
  }

  /// A view of lines less one. A taller value is read through before the cursor leaves it.
  private mutating func page(isDown: Bool) -> Bool {
    guard !lines.isEmpty, laid.count > visible else {
      return false
    }
    let span = span(of: cursor)
    let step = max(visible - 1, 1)
    let hidden = isDown ? span.upperBound - offset - visible : offset - span.lowerBound
    if outgrowsView(span), isInSight(span), hidden > 0 {
      return scrollLines(by: isDown ? min(step, hidden) : -min(step, hidden))
    }
    var target: Int
    if isDown {
      let from = outgrowsView(span) ? span.upperBound - 1 : span.lowerBound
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
    scroll = scroll.scrolled(
      by: isDown ? step : -step, count: laid.count, visible: visible)
    return move(to: target)
  }

  private mutating func scrollLines(by rows: Int) -> Bool {
    let moved = scroll.scrolled(by: rows, count: laid.count, visible: visible)
    guard moved != scroll else {
      return false
    }
    scroll = moved
    isCursorLeft = !isInSight(span(of: cursor))
    return true
  }
}
