import TesseraCore

/// How a ``Tabs`` strip draws, set with ``TesseraCore/View/tabsStyle(_:)``.
///
/// The styles are Tessera's own: one of them also takes the keys that move between tabs,
/// which a drawing alone does not say.
@_spi(Kinds) public struct TabsStyle: Equatable, Sendable {
  enum Look {
    case automatic
    case segmented
    case underline
  }

  // swiftformat:sort:begin
  /// The underlined strip.
  public static let automatic = Self(look: .automatic)

  /// One row of segments on a well, the active one solid, for a filter. The strip binds no
  /// key.
  public static let segmented = Self(look: .segmented)

  /// The labels over a line that is heavy under the active tab. `[` and `]` pick the
  /// previous and the next tab.
  public static let underline = Self(look: .underline)
  // swiftformat:sort:end

  let look: Look
}

private enum TabsStyleKey: EnvironmentKey {
  static var defaultValue: TabsStyle { .automatic }
}

extension EnvironmentValues {
  /// How the strips of tabs here draw.
  package var tabsStyle: TabsStyle {
    get { self[TabsStyleKey.self] }
    set { self[TabsStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the strips of tabs in this view draw: one ``Tabs``, a pane, or a whole
  /// screen.
  ///
  /// Each strip takes the style of the nearest `tabsStyle(_:)` above it;
  /// ``TabsStyle/automatic`` is the default. A style is not part of a strip, so
  /// ``Tabs/onSelect(_:)`` comes before it.
  ///
  /// ```swift
  /// Tabs(filters, selection: filter)
  ///   .onSelect { filter = $0 }
  ///   .tabsStyle(.segmented)
  /// ```
  @_spi(Kinds)
  public func tabsStyle(_ style: TabsStyle) -> some View {
    environment(\.tabsStyle, style)
  }
}
