/// A letter to be opened in some years: what was typed for it, and what is wrong with that.
///
/// The seal is the year it opens. The right one closes the letter, which stays closed while
/// it is there.
struct Capsule {
  /// How long a letter fits in the envelope.
  static let limit = 200

  /// Sentences ready to be added to the letter.
  private static let sentences = [
    "The bread is rising. So are we, at about the same speed.",
    "Buy the boat. Or don't. You know by now.",
    "If there are robots, be polite. If you are one, congratulations.",
  ]

  /// Names that finish what is typed into the first field.
  private static let names = [
    "Me, but wiser", "You, if you are nosy", "Whoever finds this",
  ]

  /// The year it is written in.
  let thisYear: Int
  var name = "Me, but"
  /// The years until it opens, as typed. Another number needs another seal.
  var years = "3" { didSet { seal = "" } }
  var password = "porridge"
  var enclosed = ""
  var letter = """
    Dear me,

    I still talk to the plants. The fern has started to lean in.

    Please tell me we found out who keeps taking the other sock.
    """
  var seal = ""

  /// The most years it can wait: a seal has room for the year 9999.
  private var last: Int { 9_999 - thisYear }

  /// The years until it opens, or `nil` for something else than a number of years.
  var wait: Int? { Int(years).flatMap { $0 >= 0 ? $0 : nil } }

  /// The year it opens, if it can wait that long.
  var opening: Int? { wait.flatMap { $0 <= last ? thisYear + $0 : nil } }

  /// The rest of a name that starts with what is typed.
  var suggestedName: String? {
    guard !name.isEmpty, let whole = Self.names.first(where: { $0.hasPrefix(name) })
    else {
      return nil
    }
    return String(whole.dropFirst(name.count))
  }

  /// The next sentence the letter does not have.
  var nextSentence: String? { Self.sentences.first { !letter.contains($0) } }

  // MARK: What is wrong

  var nameError: String? { name.isEmpty ? "Who will open it?" : nil }

  var yearsError: String? {
    switch opening {
    case thisYear: "Today? Just shout."
    case nil: wait == nil ? "A number of years" : "No calendar has that"
    default: nil
    }
  }

  var yearsWarning: String? {
    wait.map { $0 > 100 } == true ? "Tell your heirs" : nil
  }

  var passwordError: String? { password.isEmpty ? "Anyone could be you" : nil }

  var passwordWarning: String? { password.count < 5 ? "Socks could guess it" : nil }

  var letterError: String? {
    letter.isEmpty
      ? "An empty letter is just a stamp"
      : letter.count > Self.limit ? "The envelope won't close" : nil
  }

  /// Whether it can be sealed.
  var isReady: Bool {
    nameError == nil && yearsError == nil && passwordError == nil && letterError == nil
  }

  var isSealed: Bool { isReady && seal == opening.map(String.init) }

  /// Whether a whole code is there that is not the year.
  var isSealWrong: Bool { seal.count == 4 && !isSealed }

  // MARK: Changes

  mutating func step(by count: Int) {
    years = String(min(max(min(wait ?? 0, last) + count, 0), last))
  }

  mutating func addSentence() {
    guard let nextSentence else {
      return
    }
    letter += (letter.isEmpty ? "" : "\n\n") + nextSentence
  }
}
