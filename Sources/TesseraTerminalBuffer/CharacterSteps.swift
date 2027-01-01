/// The characters of a string in order, with plain text told apart.
///
/// A printable ASCII character that another ASCII character follows, or nothing, is a
/// character of its own: no combining mark can join it. Most text is made of these, and they
/// need neither grapheme breaking nor the width tables, which cost many times the rest.
package struct CharacterSteps: IteratorProtocol, Sequence {
  package struct Step {
    package let range: Range<String.Index>
    /// The character when it is printable ASCII that stands alone; `nil` says nothing about
    /// the character.
    package let ascii: UInt8?
  }

  private let string: String
  private var index: String.Index

  package init(_ string: String) {
    self.string = string
    index = string.startIndex
  }

  package mutating func next() -> Step? {
    let utf8 = string.utf8
    let start = index
    guard start < utf8.endIndex else {
      return nil
    }
    let byte = utf8[start]
    if (0x20..<0x7F).contains(byte) {
      let after = utf8.index(after: start)
      if after == utf8.endIndex || utf8[after] < 0x80 {
        index = after
        return Step(range: start..<after, ascii: byte)
      }
    }
    index = string.index(after: start)
    return Step(range: start..<index, ascii: nil)
  }
}

/// Each ASCII character as a string, so that storing one in a cell builds none.
private let asciiGraphemes = (0..<0x80).map { String(Unicode.Scalar(UInt8($0))) }

extension String {
  /// The character of `step`, a step through this string, and the cells it takes; `nil` for
  /// one that no cell stores.
  func storedGrapheme(at step: CharacterSteps.Step) -> (grapheme: String, width: Int)? {
    if let ascii = step.ascii {
      return (asciiGraphemes[Int(ascii)], 1)
    }
    let grapheme = String(self[step.range])
    return storedCellWidth(of: grapheme).map { (grapheme, $0) }
  }
}
