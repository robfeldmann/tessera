import TesseraCore

/// How a ``DatePicker`` draws, set with ``TesseraCore/View/datePickerStyle(_:)``.
///
/// The styles are Tessera's own: a month on the page takes other keys than a field that
/// opens one, which a drawing alone does not say.
public struct DatePickerStyle: Hashable, Sendable {
  enum Look {
    case automatic
    case calendar
    case field
  }

  // swiftformat:sort:begin
  /// The field.
  public static let automatic = Self(look: .automatic)

  /// The month on the page, always in sight, for a screen that is about dates.
  ///
  /// Without a selection, limits, ``DatePicker/month(_:)`` or ``DatePicker/today(_:)`` it has
  /// no month to show, and draws the names of the weekdays alone.
  public static let calendar = Self(look: .calendar)

  /// One row with the chosen date, which opens the month above the page, for a form.
  public static let field = Self(look: .field)
  // swiftformat:sort:end

  let look: Look
}

private enum DatePickerStyleKey: EnvironmentKey {
  static var defaultValue: DatePickerStyle { .automatic }
}

extension EnvironmentValues {
  /// How the date pickers here draw.
  package var datePickerStyle: DatePickerStyle {
    get { self[DatePickerStyleKey.self] }
    set { self[DatePickerStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the date pickers in this view draw: one date picker, a form, or a whole
  /// screen.
  ///
  /// Each date picker takes the style of the nearest `datePickerStyle(_:)` above it;
  /// ``DatePickerStyle/automatic`` is the default. A style is not part of a date picker, so
  /// the modifiers that belong to ``DatePicker`` come before it.
  ///
  /// ```swift
  /// DatePicker("Opens", selection: $day)
  ///   .today(today)
  ///   .datePickerStyle(.calendar)
  /// ```
  public func datePickerStyle(_ style: DatePickerStyle) -> some View {
    environment(\.datePickerStyle, style)
  }
}
