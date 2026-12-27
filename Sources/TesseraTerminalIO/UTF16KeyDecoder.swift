/// Turns the UTF-16 code units of a console's key-down records into UTF-8.
///
/// A character outside the Basic Multilingual Plane arrives as two records, one for each
/// half of its surrogate pair, and the two may come from different reads. A first half waits
/// for the next character's record: a second half completes it, and anything else drops it.
/// A second half with no first is dropped too.
package struct UTF16KeyDecoder {
  private var firstHalf: UInt16?

  package init() {}

  /// Returns what a record that types `codeUnit` adds to the input: nothing for half a
  /// character, and otherwise the character as often as that record repeats it.
  package mutating func bytes(codeUnit: UInt16, repeatCount: UInt16) -> [UInt8] {
    let waiting = firstHalf
    firstHalf = nil
    if UTF16.isLeadSurrogate(codeUnit) {
      firstHalf = codeUnit
      return []
    }

    var value = UInt32(codeUnit)
    if let waiting, UTF16.isTrailSurrogate(codeUnit) {
      value = 0x10000 + (UInt32(waiting - 0xD800) << 10) + UInt32(codeUnit - 0xDC00)
    }
    // A second half that is still alone here is no scalar.
    guard let scalar = Unicode.Scalar(value) else {
      return []
    }
    // A record made by hand may leave the count at 0, and still means one key.
    let count = max(1, Int(repeatCount))
    return Array(String(repeating: String(scalar), count: count).utf8)
  }
}
