/// The values a view asked its program for and has not had back, oldest first.
///
/// A program may answer after the person has gone on. Its value coming back is then old
/// news; any other value is its own, and overrides what is still unanswered.
struct Unanswered<Value: Equatable & Sendable>: Equatable, Sendable {
  private(set) var values: [Value] = []
  /// How many are kept; the oldest is forgotten for one more.
  private let limit: Int

  init(limit: Int = 8) {
    self.limit = limit
  }

  /// Whether `value`, now the program's, is one of these coming back. It and those asked
  /// before it are forgotten; a value of the program's own forgets them all.
  mutating func answers(_ value: Value?) -> Bool {
    guard let answered = value.flatMap(values.firstIndex) else {
      values = []
      return false
    }
    values.removeFirst(answered + 1)
    return true
  }

  /// Keeps `value` until the program answers with it. A program that never answers leaves
  /// only the last few; asking for the newest again keeps no second copy, so repeats push
  /// nothing out.
  mutating func ask(_ value: Value) {
    guard values.last != value else {
      return
    }
    if values.count == limit {
      values.removeFirst()
    }
    values.append(value)
  }
}
