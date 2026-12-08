import TesseraCore

/// The text a projection writes for a description's prop values.
///
/// The text is for a person reading a `dump` and for goldens, so each value says its type:
/// `cells(2)`, `name(top)`, `"a string"`, `spans("ok ", "done")`, `[cells(1), cells(2)]`,
/// `{title: "Name", width: cells(8)}` with the fields sorted by name.
/// A span's style is left out. A number is written in plain decimal form, never with an
/// exponent, so `0.00001` is not `1e-05`.
enum DescriptionText {
  /// Each prop's value as text, under the prop's name.
  static func props(_ props: [String: DescriptionValue]) -> [String: String] {
    props.mapValues(text)
  }

  static func text(_ value: DescriptionValue) -> String {
    switch value {
    case .bool(let flag):
      String(flag)
    case .cells(let count):
      "cells(\(count))"
    case .integer(let integer):
      String(integer)
    case .list(let values):
      "[\(values.map(text).joined(separator: ", "))]"
    case .name(let name):
      "name(\(name))"
    case .number(let number):
      plain(number)
    case .record(let fields):
      "{\(fields.sorted { $0.key < $1.key }.map(field).joined(separator: ", "))}"
    case .spans(let spans):
      "spans(\(spans.map(\.content.debugDescription).joined(separator: ", ")))"
    case .string(let string):
      string.debugDescription
    }
  }

  private static func field(_ field: (key: String, value: DescriptionValue)) -> String {
    "\(field.key): \(text(field.value))"
  }

  /// The shortest text that reads back as `number`, written without an exponent: the digits
  /// Swift prints, with the point moved to where the exponent puts it. A whole number keeps a
  /// `.0`, so it reads as a number and not an integer. `nan` and `inf` have no plain form and
  /// are written as Swift writes them.
  private static func plain(_ number: Double) -> String {
    let written = String(number)
    guard let marker = written.firstIndex(of: "e"),
      let exponent = Int(written[written.index(after: marker)...])
    else {
      return written
    }
    let mantissa = written[..<marker]
    let sign = mantissa.hasPrefix("-") ? "-" : ""
    let unsigned = mantissa.dropFirst(sign.count)
    let point = unsigned.firstIndex(of: ".") ?? unsigned.endIndex
    let digits = unsigned.filter { $0 != "." }
    let position = unsigned.distance(from: unsigned.startIndex, to: point) + exponent
    if position <= 0 {
      return sign + "0." + String(repeating: "0", count: -position) + digits
    }
    if position >= digits.count {
      return sign + digits + String(repeating: "0", count: position - digits.count) + ".0"
    }
    return sign + digits.prefix(position) + "." + digits.dropFirst(position)
  }
}
