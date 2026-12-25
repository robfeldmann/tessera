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

  var isWhole: Bool { broken == nil }

  init(_ range: Range<Int>) {
    self.range = range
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
/// The places move with each edit as it is made. They are also known for each draft before
/// the present one: a text that comes back has the places it had, and a place the program
/// gives for a draft it answers late is taken along through the edits made since. For that
/// the edits are kept, and the places only of every few drafts, from which those between
/// follow.
struct DocPlaces: Equatable, Sendable {
  /// A text the person made, and the edit that made it of the one before.
  private struct Step: Equatable, Sendable {
    var text: DocDraft
    var edit: DocEdit
  }

  /// The most drafts that are known, besides the text they were made of.
  static let draftLimit = 1_000
  /// The most edits between two drafts whose places are kept.
  private static let stride = 16

  private(set) var comments: [DocMarginComment] = []
  /// The place of each comment; `nil` when its words were not found, or not looked for yet.
  private(set) var places: [DocPlace?] = []
  /// How often a whole text was searched.
  private(set) var passes = 0
  /// The text before the person's first edit, with no edit of its own, and those after it.
  /// None when the program's text is the one that shows.
  private var steps: [Step] = []
  /// The places in some of these texts: in the first, in those that came back, and in those
  /// where words were found again. A text has the same places each time it is there.
  private var kept: [DocDraft: [DocPlace?]] = [:]
  /// Whether every place is whole or its words were looked for in the present text.
  private var isSettled = true

  // MARK: Edits

  /// Takes the places along through the person's edit of `old` to `new`, which replaced
  /// `bytes` of `old`. `draft` stands for `new`.
  mutating func follow(
    from old: String, to new: String, replacing bytes: Range<Int>, as draft: DocDraft
  ) {
    if steps.isEmpty {
      steps = [Step(text: DocDraft(old), edit: DocEdit(replaced: 0..<0, inserted: 0))]
      kept = [steps[0].text: places]
    }
    let end = bytes.upperBound + new.utf8.count - old.utf8.count
    let start = old.utf16.distance(
      from: old.startIndex, to: old.index(atUTF8: bytes.lowerBound))
    let edit = DocEdit(
      replaced: start..<start + old[old.range(bytes)].utf16.count,
      inserted: new[new.range(bytes.lowerBound..<end)].utf16.count)
    if let earlier = steps.lastIndex(where: { $0.text == draft }) {
      places = places(at: earlier)
      kept[draft] = places
    } else {
      let hasFound = move(by: edit, to: new, inserting: bytes.lowerBound..<end)
      let isDue = !steps.suffix(Self.stride - 1).contains { kept[$0.text] != nil }
      if hasFound || isDue {
        kept[draft] = places
      }
    }
    steps.append(Step(text: draft, edit: edit))
    forgetFirstStep()
    isSettled = false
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
      } else if place.range.count >= length {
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
    while first > 0, kept[steps[first].text] == nil {
      first -= 1
    }
    var places = kept[steps[first].text] ?? []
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
    let second = steps[1].text
    if kept[second] == nil {
      kept[second] = places(at: 1)
    }
    let first = steps.removeFirst().text
    if !steps.contains(where: { $0.text == first }) {
      kept[first] = nil
    }
  }

  /// Forgets the drafts, now that the program has the present text.
  mutating func forgetDrafts() {
    steps = []
    kept = [:]
  }

  /// Forgets all places, for a text of the program's own.
  mutating func restart() {
    forgetDrafts()
    comments = []
    places = []
  }

  // MARK: The program's comments

  /// Takes the comments the program gives with `text`, which is the present text or a draft
  /// it answers late. Answers whether any is another than before.
  ///
  /// A comment whose quote and `at` it stated before stays with its words, and so does one
  /// whose new `at` is where its words are in `text`. Another place, and that of a new
  /// comment, is one in `text`, taken along to the present text, or else one in `source`;
  /// where neither has the quote it says nothing.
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
      for (index, place) in look(for: moved + added, in: text) {
        places[index] = place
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
      kept = kept.mapValues(lined)
    }
    comments = stated
    return origins
  }

  /// Puts these comments at these places in the text of the step `index`, and where that
  /// leaves them in every other text.
  private mutating func put(_ found: [(index: Int, place: DocPlace)], at index: Int) {
    guard !found.isEmpty else {
      return
    }
    // Where each text was there first.
    var firsts: [DocDraft: Int] = [:]
    let first = steps.enumerated().map { offset, step in
      if let first = firsts[step.text] {
        return first
      }
      firsts[step.text] = offset
      return offset
    }
    for (comment, place) in found {
      var row = [DocPlace?](repeating: nil, count: steps.count)
      // Back to the first text, by the edits that made this one of it.
      var (place, step) = (place, first[index])
      row[step] = place
      while step > 0 {
        let edit = steps[step].edit
        let after = place
        _ = place.follow(edit.reversed)
        var again = place
        _ = again.follow(edit)
        if again != after, kept[steps[step].text] == nil {
          // The edit alone does not tell that the words came whole with it.
          kept[steps[step].text] = places(at: step)
        }
        step = first[step - 1]
        row[step] = place
      }
      // Then on to those that are left.
      for step in steps.indices.dropFirst() where row[first[step]] == nil {
        var place = row[first[step - 1]]
        _ = place?.follow(steps[step].edit)
        row[step] = place
      }
      for (text, step) in firsts {
        kept[text]?[comment] = row[step]
      }
      places[comment] = row[first[steps.count - 1]]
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
  /// done: first in what became of them, then as for a new comment.
  mutating func settle(in source: String) {
    guard !isSettled else {
      return
    }
    isSettled = true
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
      let stated = comment.at.flatMap { source.holds(comment.quote, at: $0) ? $0 : nil }
      if let start = left ?? stated ?? starts.first {
        places[index] = DocPlace(start..<start + length)
      }
    }
    if let last = steps.last {
      kept[last.text] = places
    }
  }
}
