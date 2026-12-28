@_spi(Kinds) import TesseraCore

/// How a slider writes its numbers.
struct SliderText: Equatable {
  /// The units written against the number; any other takes a space.
  private static let attachedUnits: Set<String> = ["%", "°", "×", "x", "‰", "'", "\""]

  var format: SliderFormat?
  var unit: String?
  /// The most decimal places a number is written with.
  var decimals: Int
  /// The units of a duration.
  var units: Wording.Units

  /// `value` with exactly `places` decimals.
  private static func fixed(_ value: Double, places: Int) -> String {
    var shift = 1
    for _ in 0..<places {
      shift *= 10
    }
    let shifted = (abs(value) * Double(shift)).rounded()
    guard shifted < 1e15 else {
      return "\(value)"
    }
    let digits = Int(shifted)
    var text = String(digits / shift)
    if places > 0 {
      let fraction = String(digits % shift)
      text += "." + String(repeating: "0", count: places - fraction.count) + fraction
    }
    return value < 0 && digits != 0 ? "-" + text : text
  }

  /// `value` with up to `places` decimals, without trailing zeros.
  private static func trimmed(_ value: Double, places: Int = 3) -> String {
    var text = fixed(value, places: places)
    guard places > 0 else {
      return text
    }
    while text.last == "0" {
      text.removeLast()
    }
    if text.last == "." {
      text.removeLast()
    }
    return text
  }

  /// A duration of `milliseconds` in the largest fitting unit: `450 ms`, `3.5 s`,
  /// `2 min 5 s`, and plain `0`.
  private func duration(_ milliseconds: Double) -> String {
    let size = abs(milliseconds)
    let sign = milliseconds < 0 ? "-" : ""
    if size == 0 {
      return "0"
    }
    if size < 1_000 {
      return sign + Self.trimmed(size) + " \(units.millisecond)"
    }
    if size < 60_000 || size >= 1e15 {
      return sign + Self.trimmed(size / 1_000) + " \(units.second)"
    }
    let minutes = (size / 60_000).rounded(.down)
    let rest = size - minutes * 60_000
    let text = "\(Int(minutes)) \(units.longMinute)"
    return sign
      + (rest > 0 ? "\(text) \(Self.trimmed(rest / 1_000)) \(units.second)" : text)
  }

  func callAsFunction(_ value: Double) -> String {
    switch format {
    case .duration:
      return duration(value)
    case .percent:
      return Self.trimmed(value * 100, places: max(0, decimals - 2)) + "%"
    case .number, nil:
      let number = Self.trimmed(value, places: decimals)
      guard let unit, !unit.isEmpty else {
        return number
      }
      return Self.attachedUnits.contains(unit) ? number + unit : "\(number) \(unit)"
    }
  }

  /// The cells of the longest number the slider takes on `scale`, `shown` among them.
  func longestWidth(on scale: SliderScale, shown: SliderValue) -> Int {
    var indices = [0, 1, scale.lastIndex - 1, scale.lastIndex]
    if format == .duration {
      // A duration's longest writing is just under the point where its unit changes.
      for boundary in [1_000.0, 60_000] where boundary > scale.lowerBound {
        let below = (min(boundary, scale.upperBound) - scale.lowerBound) / scale.step
        if below < 1e12 {
          indices += [Int(below) - 1, Int(below)]
        }
      }
    }
    var longest = max(
      cellWidth(of: self(shown[.low])), cellWidth(of: self(shown[.high])))
    for index in indices {
      longest = max(longest, cellWidth(of: self(scale.value(at: index))))
    }
    return longest
  }
}
