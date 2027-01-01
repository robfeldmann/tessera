@_spi(Kinds) import TesseraCore

/// The value domain of a chart, and how far up it a value stands.
///
/// A value that is not finite is a missing one: callers skip it before they ask.
struct ChartScale: Equatable, Sendable {
  /// The least value of the domain.
  var min: Double
  /// The greatest value of the domain; at or below ``min`` every value stands at the bottom.
  var max: Double

  /// The domain of bars and of a sparkline: 0 to the greatest of `values` and `marks`, with `min` and
  /// `max` in place of either end the program sent.
  static func columns(
    _ values: some Sequence<Double>, marks: [ChartMark], min: Double?, max: Double?
  ) -> Self {
    var greatest = 0.0
    for value in values where value.isFinite && value > greatest {
      greatest = value
    }
    for mark in marks where mark.value.isFinite && mark.value > greatest {
      greatest = mark.value
    }
    return Self(min: finite(min) ?? 0, max: finite(max) ?? greatest)
  }

  /// The domain of a line or an area: 0 to the greatest of `values` and `marks` rounded up to a round
  /// number, its low end rounded away from zero when a value is below it, with `min` and
  /// `max` in place of either end the program sent.
  static func plot(
    _ values: some Sequence<Double>, marks: [ChartMark], min: Double?, max: Double?
  ) -> Self {
    var least = 0.0
    var greatest = 0.0
    for value in values where value.isFinite {
      least = Swift.min(least, value)
      greatest = Swift.max(greatest, value)
    }
    for mark in marks where mark.value.isFinite {
      least = Swift.min(least, mark.value)
      greatest = Swift.max(greatest, mark.value)
    }
    return Self(
      min: finite(min) ?? (least < 0 ? -roundedUp(-least) : 0),
      max: finite(max) ?? (greatest > 0 ? roundedUp(greatest) : 0))
  }

  private static func finite(_ bound: Double?) -> Double? {
    bound.flatMap { $0.isFinite ? $0 : nil }
  }

  /// `value`, which is positive, rounded up to the next tidy number: one of the leading
  /// figures below times a power of ten.
  private static func roundedUp(_ value: Double) -> Double {
    let power = powerOfTen(below: value)
    for step in [1, 1.2, 1.5, 2, 2.5, 3, 4, 5, 6, 8, 10] {
      let rounded = step * power
      // A step's product can fall a rounding error short of the value it equals.
      if rounded >= value * (1 - 1e-12) {
        return rounded.isFinite ? rounded : value
      }
    }
    return value
  }

  /// The greatest power of ten that is not above `value`, which is positive.
  fileprivate static func powerOfTen(below value: Double) -> Double {
    var power = 1.0
    while power * 10 <= value {
      power *= 10
    }
    while power > value {
      power /= 10
    }
    return power
  }

  /// The place of `value` in the domain, from 0 to 1.
  func fraction(of value: Double) -> Double {
    guard max > min else {
      return 0
    }
    // Halved, so that a domain as wide as the numbers themselves does not overflow.
    let held = Swift.min(Swift.max(value, min), max)
    return (held / 2 - min / 2) / (max / 2 - min / 2)
  }

  /// The eighths of `rows` rows the fill of `value` covers, at least one.
  func eighths(of value: Double, rows: Int) -> Int {
    1 + Int(height(of: value, highest: 8 * rows - 1).rounded())
  }

  /// The height of `value` where the domain's ends stand at 0 and `highest`, to be rounded
  /// to a step. A value that falls halfway between two steps rounds up, also where the
  /// division leaves it a hair under the half.
  func height(of value: Double, highest: Int) -> Double {
    fraction(of: value) * Double(highest) + 1e-9
  }

  /// The height of `value` on `rows` rows, in quarter rows from the bottom.
  func quarters(of value: Double, rows: Int) -> Int {
    Int(height(of: value, highest: 4 * rows - 1).rounded())
  }
}

/// A number as a chart writes it.
enum ChartNumber {
  /// `times` times `value` in up to three significant digits, with the suffix
  /// `wording` has for thousands, millions and billions, an exponent from a trillion up and a true minus
  /// sign, joined to `unit`; `–` for a value that is not finite. `times` is 1 or more, and
  /// the product may be past the largest number.
  ///
  /// A currency leads the number, `%`, `×` and `°` attach to it, and any other unit follows
  /// a blank.
  static func text(
    _ value: Double, times: Double = 1, unit: String? = nil,
    in charset: Charset, wording: Wording
  ) -> String {
    guard value.isFinite else {
      return charset == .ascii ? "-" : "–"
    }
    var number = digits(abs(value), times: times, wording: wording)
    let sign = value < 0 && number != "0" ? (charset == .ascii ? "-" : "−") : ""
    switch unit {
    case nil, "":
      break
    case "$", "€", "£", "¥":
      number = (unit ?? "") + number
    case "%", "×", "°":
      number += unit ?? ""
    default:
      number += " " + (unit ?? "")
    }
    return sign + number
  }

  /// The share `part` is of `total`, both positive: a rounded percentage, `<1%` below one.
  static func share(_ part: Double, of total: Double) -> String {
    let percent = part / total * 100
    // A half share can come out a rounding error short of the half.
    return percent < 1 ? "<1%" : "\(Int((percent + 1e-9).rounded()))%"
  }

  /// `times` times `size`, which is not negative, in up to three significant digits and
  /// their suffix.
  private static func digits(_ size: Double, times: Double, wording: Wording) -> String {
    let product = size * times
    // What would round to a thousand billions takes an exponent.
    guard product < 999_500_000_000 else {
      return exponential(size, times: times, point: wording.decimalSeparator)
    }
    guard product >= 5e-7 else {
      return "0"
    }
    // Rounded before the suffix is chosen, so that 999.6 reads `1k`.
    let step = ChartScale.powerOfTen(below: product) / 100
    let rounded = step > 0 ? (product / step).rounded() * step : product
    var scaled = rounded
    var suffix = ""
    let suffixes = wording.chart
    for (tier, letter) in [
      (1e9, suffixes.billion), (1e6, suffixes.million), (1e3, suffixes.thousand),
    ] where rounded >= tier * (1 - 1e-12) {
      scaled = rounded / tier
      suffix = letter
      break
    }
    var places = 0
    var unit = 1.0
    while scaled * unit < 100 * (1 - 1e-12) && places < 6 {
      places += 1
      unit *= 10
    }
    let ticks = Int((scaled * unit).rounded())
    return decimal(ticks, places: places, point: wording.decimalSeparator) + suffix
  }

  /// `times` times `size`, together a trillion or more, as up to three digits and their
  /// power of ten.
  private static func exponential(
    _ size: Double, times: Double, point: String
  ) -> String {
    // Taken apart before the multiplication, which the whole number may not survive.
    var power = 1.0
    var exponent = 0
    while size / power >= 10 {
      power *= 10
      exponent += 1
    }
    var hundredths = Int((size / power * times * 100).rounded())
    while hundredths >= 1_000 {
      hundredths = (hundredths + 5) / 10
      exponent += 1
    }
    return decimal(hundredths, places: 2, point: point) + "e\(exponent)"
  }

  /// `ticks` as a number with its last `places` digits after `point`, without the zeros
  /// that end them.
  private static func decimal(_ ticks: Int, places: Int, point: String) -> String {
    var ticks = ticks
    var places = places
    while places > 0 && ticks.isMultiple(of: 10) {
      ticks /= 10
      places -= 1
    }
    var text = String(ticks)
    if text.count <= places {
      text = String(repeating: "0", count: places + 1 - text.count) + text
    }
    return Wording.number(
      text.dropLast(places), fraction: text.suffix(places), point: point)
  }
}
