// MARK: - Edit

/// An edit of a text: the UTF-16 units it replaced, and how many it put there.
struct DocEdit: Equatable, Sendable {
  var replaced: Range<Int>
  var inserted: Int

  var growth: Int { inserted - replaced.count }

  /// The edit that takes this one back.
  var reversed: Self {
    let start = replaced.lowerBound
    return Self(replaced: start..<start + inserted, inserted: replaced.count)
  }
}

// MARK: - Text change

/// One of the changes that make a text of the program's into its next one.
struct DocTextChange: Equatable, Sendable {
  /// The most pairs of lines that are compared between two lines that are in both texts.
  private static let pairLimit = 10_000
  private static let lineEnd = UInt8(ascii: "\n")

  var edit: DocEdit
  /// Whether a line ends in what was put there.
  var hasLineEnd: Bool
  /// Whether what was put there ends with the end of a line.
  var endsLine: Bool

  private init(_ change: Hunk, from old: Text, to new: Text) {
    let replaced = old.string.range(change.old)
    let inserted = new.string.range(change.new)
    let start = old.string.utf16.distance(
      from: old.string.startIndex, to: replaced.lowerBound)
    edit = DocEdit(
      replaced: start..<start + old.string[replaced].utf16.count,
      inserted: new.string[inserted].utf16.count)
    hasLineEnd = new.bytes[change.new].contains(Self.lineEnd)
    endsLine = new.bytes[change.new].last == Self.lineEnd
  }

  /// The changes from `old` to `new`, in order.
  ///
  /// Each line that changed is compared with the one it became, so that words are not taken
  /// for those of another line.
  static func changes(from old: String, to new: String) -> [Self] {
    let change = TextEditChange(from: old, to: new)
    guard !change.isEmpty else {
      return []
    }
    let old = Text(old)
    let new = Text(new)
    let whole = Hunk(old: change.old, new: change.new)
    let hunks =
      whole.old.isEmpty || whole.new.isEmpty
      ? [whole.slidToLineEnd(from: old, to: new)]
      : hunks(in: whole.widenedToLines(in: old), from: old, to: new)
    return hunks.map { Self($0, from: old, to: new) }
  }

  /// The changes in `part`, which is whole lines.
  private static func hunks(in part: Hunk, from old: Text, to new: Text) -> [Hunk] {
    let oldLines = old.lines(in: part.old)
    let newLines = new.lines(in: part.new)
    var hunks: [Hunk] = []
    var (nextOld, nextNew) = (0, 0)
    /// Adds the lines without a pair that come before this one.
    func addLines(before oldLine: Int, _ newLine: Int) {
      let (olds, news) = (oldLines[nextOld..<oldLine], newLines[nextNew..<newLine])
      if olds.count == news.count {
        // As many as there were are the same lines, written anew.
        hunks += zip(olds, news).map {
          Hunk(old: $0, new: $1).trimmed(from: old, to: new)
        }
        return
      }
      let end = olds.last?.upperBound
      if let first = olds.first, let end {
        hunks.append(Hunk(old: first.lowerBound..<end, new: 0..<0))
      }
      if let first = news.first, let last = news.last {
        let place =
          end
          ?? (oldLine < oldLines.count
            ? oldLines[oldLine].lowerBound : part.old.upperBound)
        hunks.append(Hunk(old: place..<place, new: first.lowerBound..<last.upperBound))
      }
    }
    for (oldLine, newLine) in pairs(
      of: oldLines.map { old.bytes[$0] }, and: newLines.map { new.bytes[$0] })
    {
      addLines(before: oldLine, newLine)
      let hunk = Hunk(old: oldLines[oldLine], new: newLines[newLine])
        .trimmed(from: old, to: new)
      if !hunk.old.isEmpty || !hunk.new.isEmpty {
        hunks.append(hunk)
      }
      (nextOld, nextNew) = (oldLine + 1, newLine + 1)
    }
    addLines(before: oldLines.count, newLines.count)
    return hunks
  }

  /// Which of the `old` lines became which of the `new` ones, in order.
  private static func pairs(
    of old: [ArraySlice<UInt8>], and new: [ArraySlice<UInt8>]
  ) -> [(Int, Int)] {
    var pairs: [(Int, Int)] = []
    var (nextOld, nextNew) = (0, 0)
    for (oldLine, newLine) in uniquePairs(of: old, and: new) + [(old.count, new.count)] {
      var (lastOld, lastNew) = (oldLine, newLine)
      while nextOld < lastOld, nextNew < lastNew, old[nextOld] == new[nextNew] {
        pairs.append((nextOld, nextNew))
        nextOld += 1
        nextNew += 1
      }
      while nextOld < lastOld, nextNew < lastNew, old[lastOld - 1] == new[lastNew - 1] {
        lastOld -= 1
        lastNew -= 1
      }
      pairs += likePairs(of: old[nextOld..<lastOld], and: new[nextNew..<lastNew])
      pairs += zip(lastOld..<oldLine, lastNew..<newLine)
      if oldLine < old.count {
        pairs.append((oldLine, newLine))
      }
      (nextOld, nextNew) = (oldLine + 1, newLine + 1)
    }
    return pairs
  }

  /// The most lines, in order, that are once in `old` and once in `new`.
  private static func uniquePairs(
    of old: [ArraySlice<UInt8>], and new: [ArraySlice<UInt8>]
  ) -> [(Int, Int)] {
    /// The place of each line that is there once.
    func places(_ lines: [ArraySlice<UInt8>]) -> [ArraySlice<UInt8>: Int] {
      Dictionary(lines.enumerated().map { ($1, $0) }) { _, _ in -1 }
        .filter { $0.value >= 0 }
    }
    let newPlaces = places(new)
    let shared = places(old)
      .compactMap { line, place in newPlaces[line].map { (place, $0) } }
      .sorted { $0.0 < $1.0 }

    // The longest run of them that is in order in `new` too: for each length the pair that
    // ends one soonest, and for each pair the one before it.
    var ends: [Int] = []
    var before = [Int?](repeating: nil, count: shared.count)
    for (index, pair) in shared.enumerated() {
      let length = ends.partitioningIndex { shared[$0].1 >= pair.1 }
      before[index] = length > 0 ? ends[length - 1] : nil
      if length < ends.count {
        ends[length] = index
      } else {
        ends.append(index)
      }
    }
    var pairs: [(Int, Int)] = []
    var next = ends.last
    while let index = next {
      pairs.append(shared[index])
      next = before[index]
    }
    return pairs.reversed()
  }

  /// The lines of `old` and `new` that are most alike, in order; none of too many. Where
  /// there are as many as before, their order tells, and not what they are like.
  private static func likePairs(
    of old: ArraySlice<ArraySlice<UInt8>>, and new: ArraySlice<ArraySlice<UInt8>>
  ) -> [(Int, Int)] {
    guard old.count != new.count else {
      return Array(zip(old.indices, new.indices))
    }
    guard !old.isEmpty, !new.isEmpty, old.count * new.count <= pairLimit else {
      return []
    }
    // How much alike the lines from each pair on can be.
    let width = new.count + 1
    var best = [Int](repeating: 0, count: (old.count + 1) * width)
    var alike = best
    for (row, oldLine) in old.enumerated().reversed() {
      for (column, newLine) in new.enumerated().reversed() {
        let cell = row * width + column
        alike[cell] = likeness(oldLine, newLine)
        best[cell] = max(
          best[cell + 1], best[cell + width], alike[cell] + best[cell + width + 1])
      }
    }
    var pairs: [(Int, Int)] = []
    var (row, column) = (0, 0)
    while row < old.count, column < new.count {
      let cell = row * width + column
      if alike[cell] > 0, best[cell] == alike[cell] + best[cell + width + 1] {
        pairs.append((old.startIndex + row, new.startIndex + column))
        row += 1
        column += 1
      } else if best[cell] == best[cell + 1] {
        column += 1
      } else {
        row += 1
      }
    }
    return pairs
  }

  /// How many bytes two lines start and end with alike, and one more when they are equal.
  private static func likeness(_ old: ArraySlice<UInt8>, _ new: ArraySlice<UInt8>) -> Int
  {
    let old = old.last == lineEnd ? old.dropLast() : old
    let new = new.last == lineEnd ? new.dropLast() : new
    let start = zip(old, new).prefix { $0 == $1 }.count
    if start == old.count, start == new.count {
      return start + 1
    }
    return start
      + zip(old.dropFirst(start).reversed(), new.dropFirst(start).reversed())
      .prefix { $0 == $1 }.count
  }
}

extension DocTextChange {
  /// A text and its bytes.
  private struct Text {
    let string: String
    let bytes: [UInt8]

    init(_ string: String) {
      self.string = string
      bytes = Array(string.utf8)
    }

    /// The lines of a part of the text, each with its end.
    func lines(in part: Range<Int>) -> [Range<Int>] {
      var lines: [Range<Int>] = []
      var start = part.lowerBound
      for index in part where bytes[index] == lineEnd {
        lines.append(start..<index + 1)
        start = index + 1
      }
      if start < part.upperBound {
        lines.append(start..<part.upperBound)
      }
      return lines
    }
  }

  /// A part of the old text and what it became in the new one, in bytes.
  private struct Hunk {
    var old: Range<Int>
    var new: Range<Int>

    /// The hunk with the rest of its first and its last line, which are in both texts.
    func widenedToLines(in text: Text) -> Self {
      var (before, after) = (0, 0)
      while old.lowerBound > before, text.bytes[old.lowerBound - before - 1] != lineEnd {
        before += 1
      }
      while old.upperBound + after < text.bytes.count,
        text.bytes[old.upperBound + after - 1] != lineEnd
      {
        after += 1
      }
      return Self(
        old: old.lowerBound - before..<old.upperBound + after,
        new: new.lowerBound - before..<new.upperBound + after)
    }

    /// The hunk without what its two parts start and end with alike.
    func trimmed(from oldText: Text, to newText: Text) -> Self {
      var (old, new) = (oldText.bytes[old], newText.bytes[new])
      while let first = old.first, first == new.first {
        old.removeFirst()
        new.removeFirst()
      }
      while let last = old.last, last == new.last {
        old.removeLast()
        new.removeLast()
      }
      return Self(old: old.indices, new: new.indices)
    }

    /// The only change of a text, moved back to be of whole lines where it can be. A line
    /// put before one that starts alike makes the text differ in the middle of both.
    func slidToLineEnd(from oldText: Text, to newText: Text) -> Self {
      guard old.isEmpty != new.isEmpty else {
        return self
      }
      let (bytes, part) = old.isEmpty ? (newText.bytes, new) : (oldText.bytes, old)
      var shift = 0
      while bytes[part.upperBound - shift - 1] != lineEnd {
        guard part.lowerBound > shift,
          bytes[part.upperBound - shift - 1] == bytes[part.lowerBound - shift - 1]
        else {
          return self
        }
        shift += 1
      }
      return Self(
        old: old.lowerBound - shift..<old.upperBound - shift,
        new: new.lowerBound - shift..<new.upperBound - shift)
    }
  }
}

// MARK: - Place

/// Where the words of a comment are in a text that a person edits, in UTF-16 units.
///
/// An edit beside the words moves them, and one in them breaks them. Of broken words the
/// place keeps what is left and what was put among it, so that they are known again once
/// they are written or pasted back.
struct DocPlace: Equatable, Sendable {
  /// What is known of words that are not there whole.
  struct Break: Equatable, Sendable {
    /// Where the words would start if all that was taken out came back.
    var home: Int
    /// Whether their first letter is left, which is then at the start of the range. What is
    /// put before it is none of the words.
    var hasStart: Bool
    /// Whether their last letter is left, at the end of the range.
    var hasEnd: Bool
  }

  private(set) var range: Range<Int>
  /// `nil` while the words are whole.
  private(set) var broken: Break?
  /// Whether the words ever stood here. Words that never did may be found anywhere.
  let hadWords: Bool

  var isWhole: Bool { broken == nil }

  init(_ range: Range<Int>) {
    self.range = range
    hadWords = true
  }

  /// The place at `offset` of words that are not in the text.
  init(lostAt offset: Int) {
    range = offset..<offset
    broken = Break(home: offset, hasStart: false, hasEnd: false)
    hadWords = false
  }

  /// Takes the words for broken though all their letters are there, as when the last one
  /// got an accent.
  mutating func breakUp() {
    broken = Break(home: range.lowerBound, hasStart: true, hasEnd: true)
  }

  /// Whether the words are whole and `edit` leaves them so.
  func staysWhole(in edit: DocEdit) -> Bool {
    var moved = self
    return isWhole && moved.follow(edit) == nil
  }

  /// Moves the place with `edit`.
  ///
  /// When the edit was in the words, or beside them where they lack an end, this returns
  /// where they start if the edit brought them back.
  mutating func follow(_ edit: DocEdit) -> Int? {
    let hasStart = broken?.hasStart ?? true
    let hasEnd = broken?.hasEnd ?? true
    let isDeletion = edit.inserted == 0
    let isBefore = edit.replaced.upperBound < range.lowerBound
    let touchesStart = edit.replaced.upperBound == range.lowerBound
    if isBefore || touchesStart && (hasStart || isDeletion) {
      range = range.lowerBound + edit.growth..<range.upperBound + edit.growth
      if isBefore || hasStart {
        broken?.home += edit.growth
      }
      return nil
    }
    let touchesEnd = edit.replaced.lowerBound == range.upperBound
    if edit.replaced.lowerBound > range.upperBound || touchesEnd && (hasEnd || isDeletion)
    {
      return nil
    }
    let start = range.lowerBound
    let home = broken?.home ?? start
    broken = Break(
      home: home, hasStart: hasStart && edit.replaced.lowerBound > start,
      hasEnd: hasEnd && edit.replaced.upperBound < range.upperBound)
    let end = max(range.upperBound, edit.replaced.upperBound) + edit.growth
    range = min(start, edit.replaced.lowerBound)..<end
    return home + max(0, edit.replaced.lowerBound - start)
  }

  /// Moves the place with a `change` that the program made to its text.
  ///
  /// Unlike what a person types, a line written before or after the place is none of it.
  mutating func follow(_ change: DocTextChange) {
    let edit = change.edit
    let isAtGap = range.isEmpty && edit.replaced == range
    if isAtGap ? change.endsLine : edit.replaced.upperBound <= range.lowerBound {
      range = range.lowerBound + edit.growth..<range.upperBound + edit.growth
      broken?.home += edit.growth
    } else if isAtGap ? !change.hasLineEnd : edit.replaced.lowerBound < range.upperBound {
      _ = follow(edit)
    }
  }

  /// The one place the words can be at, `length` long, when an end of them is left.
  func pinnedStart(length: Int) -> Int? {
    guard let broken, broken.hasStart || broken.hasEnd else {
      return nil
    }
    return broken.hasStart ? range.lowerBound : range.upperBound - length
  }

  /// Of `starts`, in order, the one inside the place that is nearest to `start`; the first
  /// of two that are as near.
  func nearest(to start: Int, in starts: [Int], length: Int) -> Int? {
    guard range.count >= length else {
      return nil
    }
    let last = range.upperBound - length
    let start = min(max(start, range.lowerBound), last)
    let index = starts.partitioningIndex { $0 >= start }
    let after = index < starts.count && starts[index] <= last ? starts[index] : nil
    let before =
      index > 0 && starts[index - 1] >= range.lowerBound ? starts[index - 1] : nil
    guard let after, let before else {
      return after ?? before
    }
    return start - before <= after - start ? before : after
  }
}

// MARK: - Places

/// The comments the program stated and where their words are, in the source or in the draft
/// a person makes of it.
///
/// The places move with each edit as it is made. An edit taken back or made again gives
/// each comment the place it had, and a text that comes back by hand gives it to those
/// whose words were not there whole. A place the program gives for a draft it answers late
/// is taken along through the edits made since. For all that the edits are kept, and the
/// places only where the edits do not tell them.
struct DocPlaces: Equatable, Sendable {
  /// A text the person made, and the edit that made it of the one before.
  private struct Step: Equatable, Sendable {
    var text: DocDraft
    var edit: DocEdit
    /// The number of the step whose text came back with it: the one undo or redo went to,
    /// or the last before it with the same text.
    var earlier: Int?
    /// Whether undo or redo made the text.
    var isRestored = false
    /// The places in the text; `nil` when they are those of the step before, moved by the
    /// edit.
    var places: [DocPlace?]?  // swiftlint:disable:this discouraged_optional_collection
  }

  /// The most drafts that are known, besides the text they were made of.
  static let draftLimit = 1_000

  private(set) var comments: [DocMarginComment] = []
  /// The place of each comment; `nil` when its words were not found, or not looked for yet.
  private(set) var places: [DocPlace?] = []
  /// Whether a comment is without its words.
  var hasLost: Bool { places.contains { $0?.isWhole != true } }

  /// How often a whole text was searched.
  private(set) var passes = 0
  /// The text before the person's first edit, with no edit of its own, and those after it.
  /// None when the program's text is the one that shows.
  private var steps: [Step] = []
  /// How many steps are forgotten. A step's number counts them too.
  private var forgotten = 0
  /// The numbers of the steps that undo and redo go through, in order.
  private var line: [Int] = []
  /// Which of the ``line`` is the present one.
  private var lineIndex = 0
  /// Whether every place is whole or its words were looked for in the present text.
  private var isSettled = true

  // MARK: Edits

  /// The place of a `comment` whose words are not in `text`: at its `at`, no further than
  /// the end, and at the start without one.
  private static func lost(_ comment: DocMarginComment, in text: String) -> DocPlace {
    DocPlace(lostAt: min(max(comment.at ?? 0, 0), text.utf16.count))
  }

  /// Takes the places along through the person's edit of `old` to `new`, which replaced
  /// `bytes` of `old`. `draft` stands for `new`, and `key` is the one that took an edit back
  /// or made it again. Answers the edit in UTF-16 units.
  mutating func follow(
    from old: String, to new: String, replacing bytes: Range<Int>, as draft: DocDraft,
    by key: TextEditHistoryKey?
  ) -> DocEdit {
    if steps.isEmpty {
      let edit = DocEdit(replaced: 0..<0, inserted: 0)
      steps = [Step(text: DocDraft(old), edit: edit, places: places)]
      line = [0]
    }
    let end = bytes.upperBound + new.utf8.count - old.utf8.count
    let start = old.utf16.distance(
      from: old.startIndex, to: old.index(atUTF8: bytes.lowerBound))
    let edit = DocEdit(
      replaced: start..<start + old[old.range(bytes)].utf16.count,
      inserted: new[new.range(bytes.lowerBound..<end)].utf16.count)
    var step = Step(text: draft, edit: edit)
    if let index = lineIndex(of: draft, by: key) {
      step.earlier = line[index]
      step.isRestored = true
      places = places(at: line[index] - forgotten)
      step.places = places
      lineIndex = index
      line[index] = forgotten + steps.count
    } else {
      let earlier = steps.lastIndex { $0.text == draft }
      step.earlier = earlier.map { forgotten + $0 }
      let returning = earlier.map { earlier in
        zip(places, places(at: earlier)).map {
          $0?.staysWhole(in: edit) == true ? nil : $1
        }
      }
      let hasFound = move(by: edit, to: new, inserting: bytes.lowerBound..<end)
      if let returning {
        places = zip(returning, places).map { $0 ?? $1 }
      }
      if hasFound || returning != nil {
        step.places = places
      }
      lineIndex += 1
      line.replaceSubrange(lineIndex..., with: [forgotten + steps.count])
    }
    steps.append(step)
    forgetFirstStep()
    isSettled = false
    return edit
  }

  /// Where in the ``line`` `key` comes to the text `draft`; `nil` for another key, or when
  /// that is forgotten.
  private func lineIndex(of draft: DocDraft, by key: TextEditHistoryKey?) -> Int? {
    func isDraft(_ index: Int) -> Bool { steps[line[index] - forgotten].text == draft }
    return switch key {
    case .undo: line.indices[..<lineIndex].last(where: isDraft)
    case .redo: line.indices[(lineIndex + 1)...].first(where: isDraft)
    case nil: nil
    }
  }

  /// Moves every place by `edit`, which put `bytes` into `text`, and looks there for the
  /// words it may have brought back. Answers whether it found any.
  private mutating func move(
    by edit: DocEdit, to text: String, inserting bytes: Range<Int>
  ) -> Bool {
    var hasFound = false
    var open: [(index: Int, start: Int)] = []
    for index in places.indices {
      guard let start = places[index]?.follow(edit), let place = places[index] else {
        continue
      }
      let quote = comments[index].quote
      let length = quote.utf16.count
      if let pinned = place.pinnedStart(length: length) {
        if text.holds(quote, at: pinned) {
          places[index] = DocPlace(pinned..<pinned + length)
          hasFound = true
        }
      } else if length > 0, place.range.count >= length {
        open.append((index, start))
      }
    }
    guard !open.isEmpty else {
      return hasFound
    }
    let quotes = open.map { comments[$0.index].quote }
    let reach = (quotes.map(\.utf8.count).max() ?? 1) - 1
    let first = max(0, bytes.lowerBound - reach)
    let last = min(text.utf8.count, bytes.upperBound + reach)
    let starts = text.starts(of: quotes, in: first..<last)
    for (entry, starts) in zip(open, starts) {
      let length = comments[entry.index].quote.utf16.count
      if let start = places[entry.index]?.nearest(
        to: entry.start, in: starts, length: length)
      {
        places[entry.index] = DocPlace(start..<start + length)
        hasFound = true
      }
    }
    return hasFound
  }

  /// The places in the text of the step `index`.
  private func places(at index: Int) -> [DocPlace?] {
    guard index < steps.count - 1 else {
      return places
    }
    var first = index
    while first > 0, steps[first].places == nil {
      first -= 1
    }
    var places = steps[first].places ?? []
    for step in steps[first..<index + 1].dropFirst() {
      for place in places.indices {
        _ = places[place]?.follow(step.edit)
      }
    }
    return places
  }

  /// Forgets the oldest text when there are too many.
  private mutating func forgetFirstStep() {
    guard steps.count > Self.draftLimit + 1 else {
      return
    }
    steps[1].places = places(at: 1)
    steps.removeFirst()
    if let index = line.firstIndex(of: forgotten) {
      line.remove(at: index)
      lineIndex -= index < lineIndex ? 1 : 0
    }
    forgotten += 1
  }

  /// Forgets the drafts, now that the program has the present text.
  mutating func forgetDrafts() {
    steps = []
    forgotten = 0
    line = []
    lineIndex = 0
  }

  /// Takes the places along from `old` to `new`, a text of the program's own.
  ///
  /// The comments that never had their words are forgotten: they are new to this text.
  mutating func restart(from old: String, to new: String) {
    forgetDrafts()
    let known = places.indices.filter { places[$0]?.hadWords == true }
    comments = known.map { comments[$0] }
    places = known.map { places[$0] }
    isSettled = false
    guard !known.isEmpty else {
      return
    }
    passes += 1
    // From the last on, so that each finds the text before it as it was.
    for change in DocTextChange.changes(from: old, to: new).reversed() {
      for index in places.indices {
        places[index]?.follow(change)
      }
    }
  }

  // MARK: The program's comments

  /// Takes the comments the program gives with `text`, which is the present text or a draft
  /// it answers late. Answers whether any is another than before.
  ///
  /// A comment whose quote and `at` it stated before stays with its words, and so does one
  /// whose new `at` is where its words are in `text`. Another place, and that of a new
  /// comment, is one in `text`, taken along to the present text, or else one in `source`.
  /// Where neither has the quote, a comment that had its words keeps its place, and a new
  /// one has the place its `at` names all the same, without its words.
  mutating func take(
    _ stated: [DocMarginComment], of text: String, in source: String
  ) -> Bool {
    let isSame = stated.elementsEqual(comments) {
      $0 == $1 && $0.quote.hasSameBytes(as: $1.quote)
    }
    guard !isSame else {
      return false
    }
    let old = comments
    let origins = lineUp(with: stated)
    var added: [Int] = []
    var moved: [Int] = []
    for (index, origin) in origins.enumerated() {
      if let origin {
        if stated[index].at != old[origin].at {
          moved.append(index)
        }
      } else {
        added.append(index)
      }
    }
    guard !steps.isEmpty else {
      let sought = moved.filter { index in
        let comment = stated[index]
        return places[index]?.hadWords != true
          || comment.at.map { text.holds(comment.quote, at: $0) } == true
      }
      for index in sought {
        places[index] = nil
      }
      for (index, place) in look(for: sought + added, in: text) {
        places[index] = place
      }
      for index in sought + added where places[index] == nil {
        places[index] = Self.lost(stated[index], in: text)
      }
      return true
    }
    guard !moved.isEmpty || !added.isEmpty else {
      return true
    }
    let answered = DocDraft(text)
    guard let step = steps.lastIndex(where: { $0.text == answered }) else {
      isSettled = false
      return true
    }
    let known = moved.isEmpty ? [] : places(at: step)
    var given: [(index: Int, place: DocPlace)] = []
    var chosen: [(index: Int, place: DocPlace)] = []
    for index in moved + added {
      let quote = stated[index].quote
      guard let at = stated[index].at, !quote.isEmpty else {
        continue
      }
      if text.holds(quote, at: at) {
        let place = DocPlace(at..<at + quote.utf16.count)
        if origins[index] == nil || known[index] != place {
          given.append((index, place))
        }
      } else if source.holds(quote, at: at) {
        // A program that keeps its old text may still tell of words in the present one.
        chosen.append((index, DocPlace(at..<at + quote.utf16.count)))
      }
    }
    put(given, at: step)
    put(chosen, at: steps.count - 1)
    put(look(for: added.filter { places[$0] == nil }, in: text), at: step)
    let missing = added.filter { places[$0] == nil }
    put(missing.map { ($0, Self.lost(stated[$0], in: text)) }, at: step)
    isSettled = false
    return true
  }

  /// Makes `stated` the comments, each with the places of the one with its id and quote.
  /// Answers which that was, `nil` for a new one, whose places are all `nil`.
  private mutating func lineUp(with stated: [DocMarginComment]) -> [Int?] {
    let known = Dictionary(
      comments.enumerated().map { ($0.element.id, $0.offset) }, uniquingKeysWith: min)
    let origins = stated.map { comment in
      known[comment.id].flatMap {
        comments[$0].quote.hasSameBytes(as: comment.quote) ? $0 : nil
      }
    }
    if origins != comments.indices.map(\.self) {
      func lined(_ places: [DocPlace?]) -> [DocPlace?] {
        origins.map { $0.flatMap { places[$0] } }
      }
      places = lined(places)
      for step in steps.indices {
        steps[step].places = steps[step].places.map(lined)
      }
    }
    comments = stated
    return origins
  }

  /// Which step the one at `index` came back to; `nil` when there is none or it is forgotten.
  private func earlier(than index: Int) -> Int? {
    steps[index].earlier.flatMap { $0 < forgotten ? nil : $0 - forgotten }
  }

  /// Puts these comments at these places in the text of the step `index`, and where that
  /// leaves them in every other text.
  private mutating func put(_ found: [(index: Int, place: DocPlace)], at index: Int) {
    for (comment, place) in found {
      var row = [DocPlace?](repeating: nil, count: steps.count)
      row[index] = place
      // Back to the first text, by the edits that made this one of it.
      var step = index
      while step > 0 {
        if row[step - 1] == nil, let after = row[step] {
          let edit = steps[step].edit
          var before = after
          _ = before.follow(edit.reversed)
          row[step - 1] = before
          if let earlier = earlier(than: step), !before.staysWhole(in: edit),
            row[earlier] == nil
          {
            row[earlier] = after
          }
          _ = before.follow(edit)
          if before != after, steps[step].places == nil {
            // The edit alone does not tell that the words came whole with it.
            steps[step].places = places(at: step)
          }
        }
        step -= 1
      }
      // Then on to those that are left.
      for step in steps.indices.dropFirst() where row[step] == nil {
        let before = row[step - 1]
        row[step] = before
        _ = row[step]?.follow(steps[step].edit)
        if let earlier = earlier(than: step),
          steps[step].isRestored || before?.staysWhole(in: steps[step].edit) != true
        {
          row[step] = row[earlier]
        }
      }
      for step in steps.indices {
        steps[step].places?[comment] = row[step]
      }
      places[comment] = row[steps.count - 1]
    }
  }

  /// Looks in `text` for the words of the comments at `indices`: at their `at`, else at the
  /// first place.
  private mutating func look(
    for indices: [Int], in text: String
  ) -> [(index: Int, place: DocPlace)] {
    var found: [(index: Int, place: DocPlace)] = []
    var open: [Int] = []
    for index in indices {
      let comment = comments[index]
      if let at = comment.at, !comment.quote.isEmpty, text.holds(comment.quote, at: at) {
        found.append((index, DocPlace(at..<at + comment.quote.utf16.count)))
      } else {
        open.append(index)
      }
    }
    guard !open.isEmpty else {
      return found
    }
    passes += 1
    let starts = text.starts(of: open.map { comments[$0].quote }, isFirstEnough: true)
    for (index, starts) in zip(open, starts) {
      if let start = starts.first {
        found.append((index, DocPlace(start..<start + comments[index].quote.utf16.count)))
      }
    }
    return found
  }

  /// Looks in `source`, the present text, for the words that are not whole, unless that is
  /// done: in what became of them, and for a comment that never had them then as for a new
  /// one. Every comment has a place after this, which is not whole where its words are gone.
  mutating func settle(in source: String) {
    guard !isSettled else {
      return
    }
    isSettled = true
    for (index, place) in places.enumerated() {
      if let place, place.isWhole,
        !source.holds(comments[index].quote, at: place.range.lowerBound)
      {
        places[index]?.breakUp()
      }
    }
    let open = places.indices.filter { places[$0]?.isWhole != true }
    guard !open.isEmpty else {
      return
    }
    passes += 1
    let starts = source.starts(of: open.map { comments[$0].quote })
    for (index, starts) in zip(open, starts) {
      let comment = comments[index]
      let length = comment.quote.utf16.count
      let left = places[index].flatMap { place in
        place.nearest(
          to: place.broken?.home ?? place.range.lowerBound, in: starts, length: length)
      }
      var found = left
      if found == nil, places[index]?.hadWords != true {
        let stated = comment.at.flatMap { at in
          length > 0 && source.holds(comment.quote, at: at) ? at : nil
        }
        found = stated ?? starts.first
      }
      if let start = found {
        places[index] = DocPlace(start..<start + length)
      } else if places[index] == nil {
        places[index] = Self.lost(comment, in: source)
      }
    }
    if !steps.isEmpty {
      steps[steps.count - 1].places = places
    }
  }
}
