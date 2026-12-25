/// The words in which two versions of a line differ, as UTF-8 ranges of each.
///
/// Both are empty when the versions are the same, when they share less than half of the
/// words and single other characters of the longer one, blanks aside, and when one is too
/// long for its words to be worth marking.
package struct ChangedWords: Equatable, Sendable {
  /// A word, a run of blanks, or any other character on its own.
  private struct Token {
    let id: Int
    let range: Range<Int>
    let isBlank: Bool
  }

  private enum Sort: Equatable {
    case blank
    case other
    case word
  }

  private static let longestLine = 1_000
  /// The most pairs of words that are compared. Of longer middles everything has changed.
  private static let mostPairs = 16_384

  package private(set) var old: [Range<Int>] = []
  package private(set) var new: [Range<Int>] = []

  package init(old: String, new: String) {
    guard max(old.utf8.count, new.utf8.count) <= Self.longestLine else {
      return
    }
    var ids: [Substring: Int] = [:]
    let oldTokens = Self.tokens(of: old, ids: &ids)
    let newTokens = Self.tokens(of: new, ids: &ids)
    let shared = Self.shared(oldTokens, newTokens)
    let sharedCount = zip(oldTokens, shared.old).count { $1 && $0.isBlank == false }
    let count = max(
      oldTokens.count { $0.isBlank == false }, newTokens.count { $0.isBlank == false })
    guard sharedCount * 2 >= count else {
      return
    }
    self.old = Self.ranges(oldTokens, without: shared.old)
    self.new = Self.ranges(newTokens, without: shared.new)
  }

  private static func tokens(of line: String, ids: inout [Substring: Int]) -> [Token] {
    var tokens: [Token] = []
    var start = line.startIndex
    var offset = 0
    while start < line.endIndex {
      let sort = sort(of: line[start])
      var end = line.index(after: start)
      while sort != .other, end < line.endIndex, self.sort(of: line[end]) == sort {
        end = line.index(after: end)
      }
      let text = line[start..<end]
      let id = ids[text] ?? ids.count
      ids[text] = id
      let count = text.utf8.count
      tokens.append(
        Token(id: id, range: offset..<offset + count, isBlank: sort == .blank))
      start = end
      offset += count
    }
    return tokens
  }

  private static func sort(of character: Character) -> Sort {
    if character == " " || character == "\t" {
      return .blank
    }
    // Text in ideographs has no blanks between its words, so each stands for itself.
    let isIdeograph =
      character.unicodeScalars.first?.properties.isIdeographic == true
    let isWord = character.isLetter || character.isNumber || character == "_"
    return isWord && isIdeograph == false ? .word : .other
  }

  /// Which tokens of each line are part of the longest run of tokens that both have in the
  /// same order: the one with the most words, and of those the one with the most blanks.
  private static func shared(
    _ old: [Token], _ new: [Token]
  ) -> (old: [Bool], new: [Bool]) {
    var isShared = (
      old: [Bool](repeating: false, count: old.count),
      new: [Bool](repeating: false, count: new.count)
    )
    var start = 0
    while start < min(old.count, new.count), old[start].id == new[start].id {
      isShared.old[start] = true
      isShared.new[start] = true
      start += 1
    }
    var oldEnd = old.count
    var newEnd = new.count
    while oldEnd > start, newEnd > start, old[oldEnd - 1].id == new[newEnd - 1].id {
      oldEnd -= 1
      newEnd -= 1
      isShared.old[oldEnd] = true
      isShared.new[newEnd] = true
    }
    let rows = oldEnd - start
    let columns = newEnd - start
    guard rows > 0, columns > 0, rows * columns <= mostPairs else {
      return isShared
    }
    // `lengths` has at a row and column the longest run from there on. A word counts for more
    // than all the blanks of a line together.
    let wordLength = Int32(longestLine)
    let width = columns + 1
    var lengths = [Int32](repeating: 0, count: (rows + 1) * width)
    for row in (0..<rows).reversed() {
      for column in (0..<columns).reversed() {
        lengths[row * width + column] =
          old[start + row].id == new[start + column].id
          ? lengths[(row + 1) * width + column + 1]
            + (old[start + row].isBlank ? 1 : wordLength)
          : max(lengths[(row + 1) * width + column], lengths[row * width + column + 1])
      }
    }
    var row = 0
    var column = 0
    while row < rows, column < columns {
      if old[start + row].id == new[start + column].id {
        isShared.old[start + row] = true
        isShared.new[start + column] = true
        row += 1
        column += 1
      } else if lengths[(row + 1) * width + column] >= lengths[row * width + column + 1] {
        row += 1
      } else {
        column += 1
      }
    }
    return isShared
  }

  /// The ranges of the tokens that are not shared, those side by side as one.
  private static func ranges(_ tokens: [Token], without shared: [Bool]) -> [Range<Int>] {
    var ranges: [Range<Int>] = []
    for (token, isShared) in zip(tokens, shared) where isShared == false {
      if let last = ranges.last, last.upperBound == token.range.lowerBound {
        ranges[ranges.count - 1] = last.lowerBound..<token.range.upperBound
      } else {
        ranges.append(token.range)
      }
    }
    return ranges
  }
}
