// MARK: - Edit

/// An edit of a text: the UTF-16 units it replaced, and how many it put there.
struct DocumentEdit: Equatable, Sendable {
  var replaced: Range<Int>
  var inserted: Int

  var growth: Int { inserted - replaced.count }

  /// The edit that takes this one back.
  var reversed: Self {
    let start = replaced.lowerBound
    return Self(replaced: start..<start + inserted, inserted: replaced.count)
  }
}

// MARK: - Lines

/// Where the lines of a text are in the next text the program set, in UTF-16 units.
///
/// A line is known again among the ones that both texts start or end with, or when it is
/// once in the rest of both.
private struct DocumentLines {
  private let old: [UInt16]
  private let new: [UInt16]
  /// The lines without their ends.
  private let oldLines: [Range<Int>]
  private let newLines: [Range<Int>]
  /// Which of the new lines each old one is; `nil` when it is not known again.
  private var known: [Int?]

  init(from oldText: String, to newText: String) {
    func lines(_ text: [UInt16]) -> [Range<Int>] {
      text.split(separator: 0x0A, omittingEmptySubsequences: false).map(\.indices)
    }
    old = Array(oldText.utf16)
    new = Array(newText.utf16)
    oldLines = lines(old)
    newLines = lines(new)
    known = Array(repeating: nil, count: oldLines.count)

    var (oldRest, newRest) = (oldLines.indices, newLines.indices)
    while let first = oldRest.first, let newFirst = newRest.first,
      old[oldLines[first]] == new[newLines[newFirst]]
    {
      known[first] = newFirst
      oldRest.removeFirst()
      newRest.removeFirst()
    }
    while let last = oldRest.last, let newLast = newRest.last,
      old[oldLines[last]] == new[newLines[newLast]]
    {
      known[last] = newLast
      oldRest.removeLast()
      newRest.removeLast()
    }
    /// The place of each line that is there once.
    func single(_ rest: Range<Int>, _ line: (Int) -> ArraySlice<UInt16>)
      -> [ArraySlice<UInt16>: Int]
    {
      Dictionary(rest.map { (line($0), $0) }) { _, _ in -1 }.filter { $0.value >= 0 }
    }
    let newSingle = single(newRest) { new[newLines[$0]] }
    for (line, index) in single(oldRest, { old[oldLines[$0]] }) {
      known[index] = newSingle[line]
    }
  }

  /// `place` in the new text. It goes along with its line, or with the one written in its
  /// stead when there are as many lines as before between those known again. Otherwise its
  /// words are gone.
  func following(_ place: DocumentPlace) -> DocumentPlace {
    let index = oldLines.partitioningIndex { $0.upperBound >= place.range.lowerBound }
    let line = oldLines[index]
    let above = known[..<index].lastIndex { $0 != nil } ?? -1
    let newAbove = above < 0 ? -1 : known[above] ?? -1
    let below = known[index...].firstIndex { $0 != nil } ?? known.count
    let newBelow = below < known.count ? known[below] ?? newLines.count : newLines.count
    let newIndex = known[index] ?? min(newAbove + index - above, newLines.count - 1)
    let newLine = newLines[newIndex]
    let lost = DocumentPlace(lostAt: newLine.lowerBound, hadWords: true)
    guard known[index] != nil || newBelow - newAbove == below - above else {
      return lost
    }

    var place = place
    // What was put among broken words on other lines goes its own way.
    place.move(by: newLine.lowerBound - line.lowerBound, endingBy: line.upperBound)
    let (oldUnits, newUnits) = (old[line], new[newLine])
    let start = zip(oldUnits, newUnits).prefix { $0 == $1 }.count
    let end = zip(
      oldUnits.dropFirst(start).reversed(), newUnits.dropFirst(start).reversed()
    )
    .prefix { $0 == $1 }.count
    if start + end < max(line.count, newLine.count) {
      let first = newLine.lowerBound + start
      _ = place.follow(
        DocumentEdit(
          replaced: first..<first + line.count - start - end,
          inserted: newLine.count - start - end))
    }
    return place.range.upperBound <= new.count ? place : lost
  }
}

// MARK: - Place

/// Where the words of a comment are in a text that a person edits, in UTF-16 units.
///
/// An edit beside the words moves them, and one in them breaks them. Of broken words the
/// place keeps what is left and what was put among it, so that they are known again once
/// they are written or pasted back.
struct DocumentPlace: Equatable, Sendable {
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
  init(lostAt offset: Int, hadWords: Bool = false) {
    range = offset..<offset
    broken = Break(home: offset, hasStart: false, hasEnd: false)
    self.hadWords = hadWords
  }

  /// Takes the words for broken though all their letters are there, as when the last one
  /// got an accent.
  mutating func breakUp() {
    broken = Break(home: range.lowerBound, hasStart: true, hasEnd: true)
  }

  /// Whether the words are whole and `edit` leaves them so.
  func staysWhole(in edit: DocumentEdit) -> Bool {
    var moved = self
    return isWhole && moved.follow(edit) == nil
  }

  /// Moves the place with `edit`.
  ///
  /// When the edit was in the words, or beside them where they lack an end, this returns
  /// where they start if the edit brought them back.
  mutating func follow(_ edit: DocumentEdit) -> Int? {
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

  /// Moves the place by `offset`. That of broken words ends at `end` at the latest.
  mutating func move(by offset: Int, endingBy end: Int) {
    let upper = isWhole ? range.upperBound : min(range.upperBound, end)
    range = range.lowerBound + offset..<upper + offset
    broken?.home += offset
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
struct DocumentPlaces: Equatable, Sendable {
  /// A text the person made, and the edit that made it of the one before.
  private struct Step: Equatable, Sendable {
    var text: DocumentDraft
    var edit: DocumentEdit
    /// The number of the step whose text came back with it: the one undo or redo went to,
    /// or the last before it with the same text.
    var earlier: Int?
    /// Whether undo or redo made the text.
    var isRestored = false
    // swiftlint:disable discouraged_optional_collection
    /// The places in the text; `nil` when they are those of the step before, moved by the
    /// edit.
    var places: [DocumentPlace?]?
    // swiftlint:enable discouraged_optional_collection
  }

  /// The most drafts that are known, besides the text they were made of.
  static let draftLimit = 1_000

  private(set) var comments: [DocumentMarginComment] = []
  /// The place of each comment; `nil` when its words were not found, or not looked for yet.
  private(set) var places: [DocumentPlace?] = []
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
  private static func lost(_ comment: DocumentMarginComment, in text: String)
    -> DocumentPlace
  {
    DocumentPlace(lostAt: min(max(comment.at ?? 0, 0), text.utf16.count))
  }

  /// Takes the places along through the person's edit of `old` to `new`, which replaced
  /// `bytes` of `old`. `draft` stands for `new`, and `key` is the one that took an edit back
  /// or made it again. Answers the edit in UTF-16 units.
  mutating func follow(
    from old: String, to new: String, replacing bytes: Range<Int>,
    as draft: DocumentDraft,
    by key: TextEditHistoryKey?
  ) -> DocumentEdit {
    if steps.isEmpty {
      let edit = DocumentEdit(replaced: 0..<0, inserted: 0)
      steps = [Step(text: DocumentDraft(old), edit: edit, places: places)]
      line = [0]
    }
    let end = bytes.upperBound + new.utf8.count - old.utf8.count
    let start = old.utf16.distance(
      from: old.startIndex, to: old.index(atUTF8: bytes.lowerBound))
    let edit = DocumentEdit(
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
  private func lineIndex(of draft: DocumentDraft, by key: TextEditHistoryKey?) -> Int? {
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
    by edit: DocumentEdit, to text: String, inserting bytes: Range<Int>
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
          places[index] = DocumentPlace(pinned..<pinned + length)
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
        places[entry.index] = DocumentPlace(start..<start + length)
        hasFound = true
      }
    }
    return hasFound
  }

  /// The places in the text of the step `index`.
  private func places(at index: Int) -> [DocumentPlace?] {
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
  /// Words that are once in both texts are the same words. Others go along with their line.
  /// The comments that never had their words are forgotten, as are all in a text without
  /// any, and those whose `at` has the words only now: they are new to this text.
  mutating func restart(from old: String, to new: String) {
    forgetDrafts()
    isSettled = false
    let isBlank = new.allSatisfy(\.isWhitespace)
    let kept = places.indices.filter { index in
      let comment = comments[index]
      let isNewAt =
        comment.at.map {
          new.holds(comment.quote, at: $0) && !old.holds(comment.quote, at: $0)
        }
        ?? false
      return !isBlank && !isNewAt && places[index]?.hadWords == true
    }
    comments = kept.map { comments[$0] }
    places = kept.map { places[$0] }
    guard !kept.isEmpty else {
      return
    }
    passes += 2
    let quotes = comments.map(\.quote)
    let starts = zip(old.starts(of: quotes), new.starts(of: quotes))
    lazy var lines = DocumentLines(from: old, to: new)
    for (index, (oldStarts, newStarts)) in starts.enumerated() {
      guard let place = places[index] else {
        continue
      }
      if place.isWhole, oldStarts == [place.range.lowerBound], newStarts.count == 1 {
        places[index] = DocumentPlace(newStarts[0]..<newStarts[0] + place.range.count)
      } else {
        places[index] = lines.following(place)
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
    _ stated: [DocumentMarginComment], of text: String, in source: String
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
    let answered = DocumentDraft(text)
    guard let step = steps.lastIndex(where: { $0.text == answered }) else {
      isSettled = false
      return true
    }
    let known = moved.isEmpty ? [] : places(at: step)
    var given: [(index: Int, place: DocumentPlace)] = []
    var chosen: [(index: Int, place: DocumentPlace)] = []
    for index in moved + added {
      let quote = stated[index].quote
      guard let at = stated[index].at, !quote.isEmpty else {
        continue
      }
      if text.holds(quote, at: at) {
        let place = DocumentPlace(at..<at + quote.utf16.count)
        if origins[index] == nil || known[index] != place {
          given.append((index, place))
        }
      } else if source.holds(quote, at: at) {
        // A program that keeps its old text may still tell of words in the present one.
        chosen.append((index, DocumentPlace(at..<at + quote.utf16.count)))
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
  private mutating func lineUp(with stated: [DocumentMarginComment]) -> [Int?] {
    let known = Dictionary(
      comments.enumerated().map { ($0.element.id, $0.offset) }, uniquingKeysWith: min)
    let origins = stated.map { comment in
      known[comment.id].flatMap {
        comments[$0].quote.hasSameBytes(as: comment.quote) ? $0 : nil
      }
    }
    if origins != comments.indices.map(\.self) {
      func lined(_ places: [DocumentPlace?]) -> [DocumentPlace?] {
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
  private mutating func put(_ found: [(index: Int, place: DocumentPlace)], at index: Int)
  {
    for (comment, place) in found {
      var row = [DocumentPlace?](repeating: nil, count: steps.count)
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
  ) -> [(index: Int, place: DocumentPlace)] {
    var found: [(index: Int, place: DocumentPlace)] = []
    var open: [Int] = []
    for index in indices {
      let comment = comments[index]
      if let at = comment.at, !comment.quote.isEmpty, text.holds(comment.quote, at: at) {
        found.append((index, DocumentPlace(at..<at + comment.quote.utf16.count)))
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
        found.append(
          (index, DocumentPlace(start..<start + comments[index].quote.utf16.count)))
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
        places[index] = DocumentPlace(start..<start + length)
      } else if places[index] == nil {
        places[index] = Self.lost(comment, in: source)
      }
    }
    if !steps.isEmpty {
      steps[steps.count - 1].places = places
    }
  }
}
