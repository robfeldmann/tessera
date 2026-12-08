import TesseraCore

/// The text a projection writes for a description's prop values.
///
/// The text is for a person reading a `dump` and for goldens, so each value says its type:
/// `cells(2)`, `name(top)`, `"a string"`, `spans("ok ", "done")`, `[cells(1), cells(2)]`,
/// `{title: "Name", width: cells(8)}` with the fields sorted by name.
/// A span's style is left out.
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
      String(number)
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
}
