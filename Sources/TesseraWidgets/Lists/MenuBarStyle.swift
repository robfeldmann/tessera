import TesseraCore

/// How a ``MenuBar`` draws, set with ``TesseraCore/View/menuBarStyle(_:)``.
@_spi(Kinds) public struct MenuBarStyle: Equatable, Sendable {
  // swiftformat:sort:begin
  /// ``strip``, sent without a look.
  public static let automatic = Self(variant: nil)
  /// A rounded bar above the program, with a mark in the accent color.
  public static let pill = Self(variant: .pill)
  /// A hairline strip across the width.
  public static let strip = Self(variant: .strip)
  // swiftformat:sort:end

  /// What a menu bar in this style is sent as, `nil` for nothing.
  let variant: MenuBarVariant?
}

private enum MenuBarStyleKey: EnvironmentKey {
  static var defaultValue: MenuBarStyle { .automatic }
}

extension EnvironmentValues {
  /// How the menu bars here draw.
  package var menuBarStyle: MenuBarStyle {
    get { self[MenuBarStyleKey.self] }
    set { self[MenuBarStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the menu bars in this view draw.
  ///
  /// Each menu bar takes the style of the nearest `menuBarStyle(_:)` above it;
  /// ``MenuBarStyle/automatic`` is the default. A style is not part of a menu bar, so the
  /// modifiers that belong to ``MenuBar`` come before it.
  ///
  /// ```swift
  /// MenuBar(menus)
  ///   .onToggle { id, isOpen in open = isOpen ? id : nil }
  ///   .menuBarStyle(.strip)
  /// ```
  @_spi(Kinds)
  public func menuBarStyle(_ style: MenuBarStyle) -> some View {
    environment(\.menuBarStyle, style)
  }
}
