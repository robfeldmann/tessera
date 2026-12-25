import TesseraCore

/// How a ``Toggle`` draws: its label, its hint and its state, from the values
/// ``ToggleStyleConfiguration`` gives it.
///
/// A style draws and nothing more. The toggle keeps the focus, the keys, the clicks and what
/// it describes, the same for every style.
package protocol ToggleStyle {
  associatedtype Body: View
  typealias Configuration = ToggleStyleConfiguration

  /// The drawing of a toggle with the values of `configuration`.
  @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

extension ToggleStyle {
  /// ``makeBody(configuration:)`` for a caller that holds the style as `any ToggleStyle`.
  func erasedBody(configuration: Configuration) -> AnyView {
    AnyView(makeBody(configuration: configuration))
  }
}

/// What a ``ToggleStyle`` draws.
package struct ToggleStyleConfiguration: Equatable {
  /// The toggle's own label; `nil` when it has none, as in a field that draws one.
  package let label: String?
  /// Whether the toggle is on; `false` while it is mixed.
  package let isOn: Bool
  /// Whether the values the toggle stands for differ, which the drawing must not show as
  /// off.
  package let isMixed: Bool
  /// Whether the toggle has the focus, which the drawing must show.
  package let isFocused: Bool
  /// Whether the toggle can be used; the drawing must show when it cannot.
  package let isEnabled: Bool
  /// The names of the two sides, off first, for the style that draws them.
  let sideWords: ToggleLabels
  /// The hint, or the reason while disabled, in its style.
  let note: ControlNote?

  /// The line to draw with the toggle: its hint, or the reason while it is disabled.
  package var hint: String? {
    note?.text
  }
}

/// The looks Tessera draws a ``Toggle`` in, set with ``TesseraCore/View/toggleStyle(_:)``.
@_spi(Kinds) public struct BuiltInToggleStyle: Equatable, Sendable, ToggleStyle {
  enum Look {
    case automatic
    case checkbox
    case compactSwitch
    case segmented
    case `switch`

    /// Whether the box stands before the label, and the toggle hugs the two.
    var leadsWithBox: Bool {
      self == .checkbox || self == .compactSwitch
    }
  }

  // swiftformat:sort:begin
  /// The label at the start of the row and the switch at its end, as in a list of settings.
  public static let `switch` = Self(look: .switch)
  /// A switch, or the word `true` or `false` where a ``Field`` draws the label and the
  /// toggle has none of its own.
  public static let automatic = Self(look: .automatic)

  /// A box in square brackets and then its label, no wider than they and the line under
  /// them need, for the answers of a form and for a group of choices that do not exclude
  /// each other.
  public static let checkbox = Self(look: .checkbox)

  /// The switch and then its label, no wider than they and the line under them need, for
  /// dense lists and toolbars.
  public static let compactSwitch = Self(look: .compactSwitch)

  /// Two named sides, off first, for a setting whose sides need names. ``Toggle/labels(off:on:)``
  /// names them.
  public static let segmented = Self(look: .segmented)
  // swiftformat:sort:end

  let look: Look

  package func makeBody(configuration: Configuration) -> some View {
    ToggleLeaf(look: look, configuration: configuration)
  }
}

private enum ToggleStyleKey: EnvironmentKey {
  static var defaultValue: any ToggleStyle { BuiltInToggleStyle.automatic }
}

extension EnvironmentValues {
  /// How the toggles here draw.
  package var toggleStyle: any ToggleStyle {
    get { self[ToggleStyleKey.self] }
    set { self[ToggleStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the toggles in this view draw: one toggle, a form, or a whole screen.
  ///
  /// Each toggle takes the style of the nearest `toggleStyle(_:)` above it;
  /// ``BuiltInToggleStyle/automatic`` is the default. A style is not part of a toggle, so
  /// the modifiers that belong to ``Toggle`` come before it.
  ///
  /// ```swift
  /// Col {
  ///   Toggle("Wrap text", isOn: $settings.wrapsText)
  ///   Toggle("Theme", isOn: $settings.isDark)
  ///     .labels(off: "Light", on: "Dark")
  ///     .toggleStyle(.segmented)
  /// }
  /// .toggleStyle(.compactSwitch)
  /// ```
  @_spi(Kinds)
  public func toggleStyle(_ style: BuiltInToggleStyle) -> some View {
    environment(\.toggleStyle, style)
  }

  /// Sets how the toggles in this view draw, in a style of its caller's own.
  package func toggleStyle(_ style: some ToggleStyle) -> some View {
    environment(\.toggleStyle, style)
  }
}
