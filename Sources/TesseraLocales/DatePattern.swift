/// A date pattern of Foundation, taken apart so that a range can be made of it.
struct DatePattern {
  private enum Part: Equatable {
    /// A letter that stands for a part of the date, and how often it is written.
    case field(Unicode.Scalar, count: Int)
    case literal(Unicode.Scalar)

    /// A field or a break: what ends a mark or a word written against a field.
    var isEdge: Bool {
      if case .field = self { true } else { isBreak }
    }

    /// A blank or a comma.
    var isBreak: Bool {
      guard case .literal(let scalar) = self else {
        return false
      }
      return scalar.properties.isWhitespace || ",،、，".unicodeScalars.contains(scalar)
    }

    var isMonthInDigits: Bool {
      guard case .field(let letter, let count) = self else {
        return false
      }
      return letter != "d" && letter != "y" && count < 3
    }

    func isField(of letters: Set<Unicode.Scalar>) -> Bool {
      guard case .field(let letter, _) = self else {
        return false
      }
      return letters.contains(letter)
    }
  }

  private var parts: [Part]

  /// Whether a dot stands against the day, which then is an ordinal unless the dot joins it to
  /// a month in digits.
  var hasDayWithDot: Bool {
    guard let day = parts.firstIndex(where: { $0.isField(of: ["d"]) }) else {
      return false
    }
    return parts[(day + 1)...].first == .literal(".")
  }

  /// The pattern as `Wording.Dates` reads it, its words between apostrophes.
  var text: String {
    var text = String.UnicodeScalarView()
    var isQuoted = false
    for part in parts {
      switch part {
      case .field(let letter, let count):
        if isQuoted {
          text.append("'")
          isQuoted = false
        }
        text.append(contentsOf: repeatElement(letter, count: count))
      case .literal("'"):
        text.append(contentsOf: "''".unicodeScalars)
      case .literal(let scalar):
        // A quotation runs on over the marks that could join its last apostrophe.
        let needsQuotes =
          scalar.isASCII ? scalar.properties.isAlphabetic : isQuoted
        if needsQuotes != isQuoted {
          text.append("'")
          isQuoted = needsQuotes
        }
        text.append(scalar)
      }
    }
    if isQuoted {
      text.append("'")
    }
    return String(text)
  }

  private init(parts: [Part]) {
    self.parts = parts
  }

  /// It goes by scalars, because a mark that follows a quotation would join its apostrophe.
  init(_ text: String) {
    parts = []
    var isQuoted = false
    var rest = text.unicodeScalars[...]
    while let scalar = rest.popFirst() {
      if scalar == "'" {
        if rest.first == "'" {
          parts.append(.literal("'"))
          rest.removeFirst()
        } else {
          isQuoted.toggle()
        }
      } else if !isQuoted, "dMLy".unicodeScalars.contains(scalar) {
        let more = rest.prefix { $0 == scalar }.count
        rest.removeFirst(more)
        parts.append(.field(scalar, count: more + 1))
      } else {
        parts.append(.literal(scalar))
      }
    }
  }

  /// The pattern of a range: the stretch that holds the fields of `letters` is written twice,
  /// with a dash between. `d. MMM y` becomes `d. – d. MMM y` for the day alone.
  ///
  /// The stretch takes the mark or the word that is written against either end of it, as in `d.`
  /// and `d日`, unless that joins it to another field, as in `d/M`. There a day alone takes the
  /// month with it when that is in digits: `d/M/y` becomes `d/M – d/M/y`.
  ///
  /// - Parameter isOrdinal: Whether the language writes a day as an ordinal, with a dot. Then
  ///   the dot of `d.M.y` is no joint, and the first day keeps it: `d. – d.M.y`.
  func repeating(_ letters: Set<Unicode.Scalar>, isOrdinal: Bool) -> Self {
    guard var start = parts.firstIndex(where: { $0.isField(of: letters) }),
      var end = parts.lastIndex(where: { $0.isField(of: letters) })
    else {
      return self
    }
    let before = parts[..<start].lastIndex { $0.isEdge }
    if before.map({ parts[$0].isBreak }) ?? true {
      start = before.map { $0 + 1 } ?? 0
    }
    var dash = " – ".unicodeScalars.map(Part.literal)
    let after = parts[(end + 1)...].firstIndex { $0.isEdge }
    if let after, !parts[after].isBreak {
      if isOrdinal, parts[end + 1] == .literal(".") {
        dash.insert(.literal("."), at: 0)
      } else if letters == ["d"], after > end + 1, parts[after].isMonthInDigits {
        return repeating(["d", "M", "L"], isOrdinal: isOrdinal)
      }
    } else {
      end = (after ?? parts.endIndex) - 1
    }
    let stretch = parts[start...end]
    return Self(parts: parts[...end] + dash + stretch + parts[(end + 1)...])
  }
}
