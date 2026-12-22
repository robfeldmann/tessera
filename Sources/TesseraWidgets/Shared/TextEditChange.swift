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

  /// Where a caret at `offset` of the old text stands in the new one.
  ///
  /// A caret directly after a letter or digit goes directly after it in the new text, on the
  /// near side of any space or sign the application put there.
  func offset(_ offset: Int, from oldText: String, to newText: String) -> Int {
    if offset >= oldText.utf8.count {
      return newText.utf8.count
    }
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
