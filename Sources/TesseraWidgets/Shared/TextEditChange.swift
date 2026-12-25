import Foundation

/// The part of a text that differs from the text it was: `old` in the one, `new` in the other.
///
/// The texts are compared as bytes. Two spellings of one accented letter are equal as strings,
/// and a caret after the letter stands at a different byte of each.
struct TextEditChange {
  let old: Range<Int>
  let new: Range<Int>

  /// Whether the two texts are the same bytes.
  var isEmpty: Bool { old.isEmpty && new.isEmpty }

  private init(old: Range<Int>, new: Range<Int>) {
    self.old = old
    self.new = new
  }

  init(from old: String, to new: String) {
    // A string that is contiguous already, as every native one is, is not copied.
    var old = old
    var new = new
    (self.old, self.new) = old.withUTF8 { old in
      new.withUTF8 { new in
        let shorter = min(old.count, new.count)
        var prefix = 0
        while prefix < shorter, old[prefix] == new[prefix] {
          prefix += 1
        }
        var suffix = 0
        while suffix < shorter - prefix,
          old[old.count - suffix - 1] == new[new.count - suffix - 1]
        {
          suffix += 1
        }
        return (prefix..<(old.count - suffix), prefix..<(new.count - suffix))
      }
    }
  }

  /// Reads `text` until all of `pattern` has been read. Returns how many of the pattern's
  /// first bytes what was read ends with, and how many bytes were read.
  ///
  /// This is the search of Knuth, Morris and Pratt, so no byte of the text is read twice.
  static func match(
    _ pattern: UnsafeBufferPointer<UInt8>, in text: UnsafeBufferPointer<UInt8>
  ) -> (length: Int, end: Int) {
    // For each start of the pattern, the longest shorter start that it ends with.
    var fallbacks = [Int](repeating: 0, count: pattern.count)
    var length = 0
    func read(_ byte: UInt8) {
      while length > 0, byte != pattern[length] {
        length = fallbacks[length - 1]
      }
      if byte == pattern[length] {
        length += 1
      }
    }
    for index in 1..<pattern.count {
      read(pattern[index])
      fallbacks[index] = length
    }
    length = 0
    var end = 0
    while end < text.count, length < pattern.count {
      read(text[end])
      end += 1
    }
    return (length, end)
  }

  /// The change as a deletion that ends at `offset` of the old text, when one makes the same
  /// new text, and the change itself otherwise.
  ///
  /// A character taken out of a run of equal ones could be any of them. An application that
  /// refuses what was typed takes out the one before the caret.
  func endingDeletion(at offset: Int, in oldText: String) -> Self {
    let start = offset - old.count
    guard new.isEmpty, start >= 0, offset < old.upperBound else {
      return self
    }
    let kept = oldText.utf8[oldText.range(start..<old.lowerBound)]
    let moved = oldText.utf8[oldText.range(offset..<old.upperBound)]
    return kept.elementsEqual(moved)
      ? Self(old: start..<offset, new: start..<start) : self
  }

  /// The change grown to whole Unicode scalars of both texts, so each side of it is text.
  func wideningToScalars(from oldText: String, to newText: String) -> Self {
    func isInside(_ offset: Int, _ text: String) -> Bool {
      offset < text.utf8.count
        && UTF8.isContinuation(text.utf8[text.index(atUTF8: offset)])
    }
    var start = old.lowerBound
    while isInside(start, oldText) || isInside(start, newText) {
      start -= 1
    }
    var rest = 0
    while isInside(old.upperBound + rest, oldText)
      || isInside(new.upperBound + rest, newText)
    {
      rest += 1
    }
    return Self(
      old: start..<old.upperBound + rest, new: start..<new.upperBound + rest)
  }

  /// The change grown to whole Unicode scalars and counted in UTF-16 units.
  func inUTF16(from oldText: String, to newText: String) -> Self {
    let bytes = wideningToScalars(from: oldText, to: newText)
    let start = oldText.index(atUTF8: bytes.old.lowerBound)
    let offset = oldText.utf16.distance(from: oldText.startIndex, to: start)
    let oldCount = oldText[oldText.range(bytes.old)].utf16.count
    let newCount = newText[newText.range(bytes.new)].utf16.count
    return Self(old: offset..<offset + oldCount, new: offset..<offset + newCount)
  }

  /// The change grown to whole characters of both texts, so it halves none.
  func wideningToCharacters(from oldText: String, to newText: String) -> Self {
    let start = min(
      oldText.boundary(atOrBefore: old.lowerBound),
      newText.boundary(atOrBefore: new.lowerBound))
    let rest = max(
      oldText.boundary(atOrAfter: old.upperBound) - old.upperBound,
      newText.boundary(atOrAfter: new.upperBound) - new.upperBound)
    return Self(
      old: start..<old.upperBound + rest, new: start..<new.upperBound + rest)
  }

  /// How far what is kept of the old text moved, when text went or came at both of its ends
  /// and the middle stayed: lines a log drops from its start as it appends others, or text
  /// put before and after the old one. `nil` for any other change.
  ///
  /// The change is read as one part while that keeps at least as much as it replaces, and
  /// then this costs nothing more. Otherwise the old text is looked for whole in the new one,
  /// and then the new text's start at the old one's end, each in one pass over both. Repeated
  /// lines can match in several places. Taken are the first place the old text stands and the
  /// longest end of it that starts the new text, so the least is read to have come or gone.
  func shift(from oldText: String, to newText: String) -> Int? {
    let kept = oldText.utf8.count - old.count
    guard min(old.count, new.count) > kept else {
      return nil
    }
    var oldText = oldText
    var newText = newText
    return oldText.withUTF8 { old in
      newText.withUTF8 { new in
        if new.count > old.count {
          let (length, end) = Self.match(old, in: new)
          if length == old.count {
            return end - length
          }
        }
        let tail = UnsafeBufferPointer(rebasing: old.suffix(new.count))
        let (length, _) = Self.match(new, in: tail)
        return length > kept ? length - old.count : nil
      }
    }
  }

  /// Where a caret at `offset` of the old text stands in the new one.
  ///
  /// A caret directly after a letter or digit goes directly after it in the new text, on the
  /// near side of any space or sign the application put there.
  func offset(_ offset: Int, from oldText: String, to newText: String) -> Int {
    if offset <= old.lowerBound {
      return newText.boundary(atOrAfter: offset)
    }
    let followsLetter =
      offset <= old.upperBound
      && oldText[..<oldText.index(atUTF8: offset)].last?.isLetterOrDigit == true
    if offset >= old.upperBound {
      let end = newText.boundary(atOrAfter: offset - old.upperBound + new.upperBound)
      // What follows the caret is the same in both texts, so its letter is the last one before.
      let changed = newText[newText.range(new.lowerBound..<end)]
      guard followsLetter, let letter = changed.lastIndex(where: \.isLetterOrDigit) else {
        return end
      }
      return newText.offset(of: changed.index(after: letter))
    }
    // The change may start inside a character that both texts begin alike.
    let start = min(
      oldText.boundary(atOrBefore: old.lowerBound),
      newText.boundary(atOrBefore: new.lowerBound))
    let before = oldText[oldText.range(start..<offset)]
    let place = newText.index(
      newText.index(atUTF8: start), offsetBy: before.count, limitedBy: newText.endIndex)
    let end = newText.boundary(atOrAfter: new.upperBound)
    let kept = min(place.map(newText.offset(of:)) ?? end, end)

    // Spaces and signs the application put in or took out do not count: the caret stays after
    // as many letters and digits as it stood after.
    var letters = before.count(where: \.isLetterOrDigit)
    let changed = newText[newText.range(start..<end)]
    if !followsLetter,
      newText[newText.range(start..<kept)].count(where: \.isLetterOrDigit) == letters
    {
      return kept
    }
    guard letters > 0 else {
      return start
    }
    for index in changed.indices where changed[index].isLetterOrDigit {
      letters -= 1
      if letters == 0 {
        return newText.offset(of: changed.index(after: index))
      }
    }
    return kept
  }
}

extension Character {
  /// Whether the character is one a code or a number is spelled with, and not a sign or a
  /// space that groups them.
  var isLetterOrDigit: Bool { isLetter || isWholeNumber }
}

extension String {
  /// Whether the texts are the same byte for byte, which equal strings need not be.
  func hasSameBytes(as other: String) -> Bool {
    guard utf8.count == other.utf8.count else {
      return false
    }
    var (first, second) = (self, other)
    return first.withUTF8 { first in
      second.withUTF8 { second in
        guard let old = first.baseAddress, let new = second.baseAddress, old != new else {
          return true
        }
        return memcmp(old, new, first.count) == 0
      }
    }
  }

  /// The count of UTF-8 bytes before `index`.
  func offset(of index: Index) -> Int {
    utf8.distance(from: startIndex, to: index)
  }

  /// The indices of a range of UTF-8 bytes.
  func range(_ bytes: Range<Int>) -> Range<Index> {
    index(atUTF8: bytes.lowerBound)..<index(atUTF8: bytes.upperBound)
  }

  /// `offset`, or the end of the character it falls inside.
  func boundary(atOrAfter offset: Int) -> Int {
    guard offset < utf8.count else {
      return utf8.count
    }
    let position = index(atUTF8: max(offset, 0))
    return Index(position, within: self) == nil
      ? self.offset(of: index(after: position)) : self.offset(of: position)
  }

  /// `offset`, or the start of the character it falls inside.
  fileprivate func boundary(atOrBefore offset: Int) -> Int {
    let after = boundary(atOrAfter: offset)
    return after == offset ? offset : self.offset(of: index(before: index(atUTF8: after)))
  }

  /// The words among the UTF-8 bytes in `bytes`, by the word boundaries Unicode defines.
  ///
  /// What stands between two boundaries is a word unless it is only space, punctuation and
  /// ASCII signs: `don't` and `3.14` are one word each, an emoji is one, and `-->` is none.
  func words(in bytes: Range<Int>) -> [Range<Int>] {
    let line = self[range(bytes)]
    let boundaries = line.matches(of: /\b/).map(\.range.lowerBound)
    return zip(boundaries, boundaries.dropFirst()).compactMap { start, end in
      let isWord = line[start..<end].contains { character in
        !character.isWhitespace && !character.isPunctuation
          && !(character.isASCII && character.isSymbol)
      }
      return isWord ? offset(of: start)..<offset(of: end) : nil
    }
  }
}
