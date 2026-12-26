import TesseraCore

/// How a ``Menubar`` draws, set with ``TesseraCore/View/menubarStyle(_:)``.
@_spi(Kinds) public struct MenubarStyle: Equatable, Sendable {
  // swiftformat:sort:begin
  /// ``strip``, sent without a look.
  public static let automatic = Self(variant: nil)
  /// A rounded bar above the program, with a mark in the accent color.
  public static let pill = Self(variant: .pill)
  /// A hairline strip across the width.
  public static let strip = Self(variant: .strip)
  // swiftformat:sort:end

  /// What a menubar in this style is sent as, `nil` for nothing.
  let variant: MenubarVariant?
}

private enum MenubarStyleKey: EnvironmentKey {
  static var defaultValue: MenubarStyle { .automatic }
}

extension EnvironmentValues {
  /// How the menubars here draw.
  package var menubarStyle: MenubarStyle {
    get { self[MenubarStyleKey.self] }
    set { self[MenubarStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the menubars in this view draw.
  ///
  /// Each menubar takes the style of the nearest `menubarStyle(_:)` above it;
  /// ``MenubarStyle/automatic`` is the default. A style is not part of a menubar, so the
  /// modifiers that belong to ``Menubar`` come before it.
  ///
  /// ```swift
  /// Menubar(menus)
  ///   .onToggle { id, isOpen in open = isOpen ? id : nil }
  ///   .menubarStyle(.strip)
  /// ```
  @_spi(Kinds)
  public func menubarStyle(_ style: MenubarStyle) -> some View {
    environment(\.menubarStyle, style)
  }
}
