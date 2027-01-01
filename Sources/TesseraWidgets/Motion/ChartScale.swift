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
  /// A number as its digits stand: `ticks` with the last `places` of them after the
  /// decimal mark, times ten to the `power` that `suffix` stands for.
  private struct Figure {
    var ticks = 0
    var places = 0
    var power = 0
    var suffix = ""

    var value: Double {
      Double(ticks) * ChartNumber.powerOfTen(power - places)
    }
  }

  /// The most significant digits a number is written in, as many as tell any two numbers
  /// of the program apart.
  private static let finest = 17

  /// No fewer cells than ``text(_:times:unit:digits:in:wording:)`` takes for `value` in
  /// three digits without its unit, where its size alone says: a whole number under a
  /// thousand exactly, and another from 1 to 999 by its three digits and the decimal mark,
  /// which takes `mark` cells more than one.
  static func widthBound(_ value: Double, mark: Int) -> Int? {
    let size = abs(value)
    let sign = value < 0 ? 1 : 0
    if size < 999 && size == size.rounded() {
      return sign + (size < 10 ? 1 : size < 100 ? 2 : 3)
    }
    guard size >= 1 && size < 999 else {
      return nil
    }
    return sign + (size < 100 ? 4 : 3) + mark
  }

  /// The fewest significant digits, from three up to ``finest``, at which those of
  /// `values` that differ are written differently and each is written within a twentieth
  /// of `span` of what it is. A `span` of zero or less asks only for the first.
  static func digits(
    telling values: [Double], over span: Double, in charset: Charset, wording: Wording
  ) -> Int {
    let tolerance = span > 0 ? span / 20 : .infinity
    return (3..<finest).first { digits in
      let isNear = values.allSatisfy { value in
        let figure = figure(abs(value), digits: digits, wording: wording)
        return abs(figure.value - abs(value)) <= tolerance
      }
      guard isNear else {
        return false
      }
      let texts = values.map {
        text($0, digits: digits, in: charset, wording: wording)
      }
      return values.indices.allSatisfy { first in
        values.indices.allSatisfy { second in
          values[first] == values[second] || texts[first] != texts[second]
        }
      }
    } ?? finest
  }

  /// `times` times `value` in up to `digits` significant digits, with the suffix
  /// `wording` has for thousands, millions and billions, an exponent from a trillion up
  /// and a true minus sign, joined to `unit`; `-` for a value that is not finite. `times`
  /// is 1 or more, and the product may be past the largest number. In three digits a
  /// product under a two millionth reads 0.
  ///
  /// A currency leads the number, `%`, `×` and `°` attach to it, and any other unit follows
  /// a blank.
  static func text(
    _ value: Double, times: Double = 1, unit: String? = nil, digits: Int = 3,
    in charset: Charset, wording: Wording
  ) -> String {
    guard value.isFinite else {
      return charset == .ascii ? "-" : "–"
    }
    let figure = figure(abs(value), times: times, digits: digits, wording: wording)
    var number =
      decimal(figure.ticks, places: figure.places, point: wording.decimalSeparator)
      + figure.suffix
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

  /// `times` times `size`, which is not negative, in up to `digits` significant digits.
  private static func figure(
    _ size: Double, times: Double = 1, digits: Int, wording: Wording
  ) -> Figure {
    let product = size * times
    // What would round to a thousand billions takes an exponent.
    guard product < 999_500_000_000 else {
      return exponential(size, times: times, digits: digits)
    }
    guard product >= 5e-7 else {
      // More digits than three are asked for to tell small numbers apart. Below the
      // least of these, powers of ten lose their digits.
      return digits > 3 && product >= 1e-300
        ? exponential(size, times: times, digits: digits) : Figure()
    }
    // Rounded before the suffix is chosen, so that 999.6 reads `1k`.
    let limit = powerOfTen(digits - 1)
    let step = ChartScale.powerOfTen(below: product) / limit
    let rounded = step > 0 ? (product / step).rounded() * step : product
    var scaled = rounded
    var figure = Figure()
    let suffixes = wording.chart
    for (power, letter) in [
      (9, suffixes.billion), (6, suffixes.million), (3, suffixes.thousand),
    ] where rounded >= powerOfTen(power) * (1 - 1e-12) {
      scaled = rounded / powerOfTen(power)
      figure.power = power
      figure.suffix = letter
      break
    }
    var unit = 1.0
    while scaled * unit < limit * (1 - 1e-12) && figure.places < digits + 3 {
      figure.places += 1
      unit *= 10
    }
    figure.ticks = Int((scaled * unit).rounded())
    return figure
  }

  /// `times` times `size`, which is not zero, as up to `digits` digits and their power of
  /// ten.
  private static func exponential(_ size: Double, times: Double, digits: Int) -> Figure {
    // Taken apart before the multiplication, which the whole number may not survive.
    var power = 1.0
    var exponent = 0
    while size / power >= 10 {
      power *= 10
      exponent += 1
    }
    while size / power < 1 {
      power /= 10
      exponent -= 1
    }
    let limit = Int(powerOfTen(digits))
    var ticks = Int((size / power * times * powerOfTen(digits - 1)).rounded())
    while ticks >= limit {
      ticks = (ticks + 5) / 10
      exponent += 1
    }
    return Figure(
      ticks: ticks, places: digits - 1, power: exponent, suffix: "e\(exponent)")
  }

  private static func powerOfTen(_ exponent: Int) -> Double {
    let power = (0..<abs(exponent)).reduce(1.0) { power, _ in power * 10 }
    return exponent < 0 ? 1 / power : power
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
