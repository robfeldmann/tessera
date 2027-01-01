import TesseraCore

/// How a ``Picker`` draws, set with ``TesseraCore/View/pickerStyle(_:)``.
///
/// The styles are Tessera's own: each moves the focus among the options in its own way,
/// which a drawing alone does not say.
public struct PickerStyle: Hashable, Sendable {
  enum Look {
    case automatic
    case menu
    case quietMenu
    case radioGroup
    case segmented
  }

  // swiftformat:sort:begin
  /// The menu.
  public static let automatic = Self(look: .automatic)

  /// One row with the choice in a field's well, which opens a menu of the options.
  public static let menu = Self(look: .menu)

  /// The menu behind a trigger as wide as its choice, with no fill, for toolbars and
  /// inside a line.
  public static let quietMenu = Self(look: .quietMenu)

  /// A radio button for each option, all in sight, for two to five to compare. They stand
  /// in a column, or in a row with ``Picker/axis(_:)``.
  ///
  /// A terminal that draws its own controls has no radio group and shows its menu.
  public static let radioGroup = Self(look: .radioGroup)

  /// A row of segments, the chosen one filled, for two to four short words. A row that does
  /// not hold them all shows the menu.
  ///
  /// A terminal that draws its own controls has no segments and shows its menu.
  public static let segmented = Self(look: .segmented)
  // swiftformat:sort:end

  let look: Look
}

private enum PickerStyleKey: EnvironmentKey {
  static var defaultValue: PickerStyle { .automatic }
}

extension EnvironmentValues {
  /// How the pickers here draw.
  package var pickerStyle: PickerStyle {
    get { self[PickerStyleKey.self] }
    set { self[PickerStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the pickers in this view draw: one picker, a form, or a whole screen.
  ///
  /// Each picker takes the style of the nearest `pickerStyle(_:)` above it;
  /// ``PickerStyle/automatic`` is the default. A style is not part of a picker, so the
  /// modifiers that belong to ``Picker`` come before it.
  ///
  /// ```swift
  /// HStack {
  ///   Picker("Branch", selection: $branch) {
  ///     Text("main").tag("main")
  ///     Text("next").tag("next")
  ///   }
  ///   Picker("Sort", selection: $order) {
  ///     Text("Name").tag(.name)
  ///     Text("Date").tag(.date)
  ///   }
  ///   .controlSize(.sm)
  ///   .pickerStyle(.menu)
  /// }
  /// .pickerStyle(.quietMenu)
  /// ```
  public func pickerStyle(_ style: PickerStyle) -> some View {
    environment(\.pickerStyle, style)
  }
}
