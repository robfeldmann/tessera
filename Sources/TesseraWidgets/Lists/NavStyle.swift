import TesseraCore

/// How a ``Nav`` draws, set with ``TesseraCore/View/navStyle(_:)``.
@_spi(Kinds) public struct NavStyle: Equatable, Sendable {
  // swiftformat:sort:begin
  /// ``pills``, sent without a look.
  public static let automatic = Self(variant: nil)
  /// Words in a line over a thin rule, with a stroke under the current one.
  public static let links = Self(variant: .links)
  /// Items in a shallow tray, the current one lifted out of it.
  public static let pills = Self(variant: .pills)
  // swiftformat:sort:end

  /// What a nav in this style is sent as, `nil` for nothing.
  let variant: NavVariant?
}

private enum NavStyleKey: EnvironmentKey {
  static var defaultValue: NavStyle { .automatic }
}

extension EnvironmentValues {
  /// How the navs here draw.
  package var navStyle: NavStyle {
    get { self[NavStyleKey.self] }
    set { self[NavStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the navs in this view draw.
  ///
  /// Each nav takes the style of the nearest `navStyle(_:)` above it;
  /// ``NavStyle/automatic`` is the default. A style is not part of a nav, so the
  /// modifiers that belong to ``Nav`` come before it.
  ///
  /// ```swift
  /// Nav(items)
  ///   .active(section)
  ///   .onSelect { section = $0 }
  ///   .navStyle(.links)
  /// ```
  @_spi(Kinds)
  public func navStyle(_ style: NavStyle) -> some View {
    environment(\.navStyle, style)
  }
}
