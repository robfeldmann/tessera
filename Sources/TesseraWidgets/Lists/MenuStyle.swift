import TesseraCore

/// How a ``Menu`` draws its popover, set with ``TesseraCore/View/menuStyle(_:)``. The
/// button that opens it draws in the style ``TesseraCore/View/buttonStyle(_:)`` sets.
@_spi(Kinds) public struct MenuStyle: Equatable, Sendable {
  // swiftformat:sort:begin
  /// Roomy rows.
  public static let automatic = Self(variant: nil)
  /// Compact rows.
  public static let dense = Self(variant: .dense)
  // swiftformat:sort:end

  /// What a menu in this style is sent as, `nil` for nothing.
  let variant: MenuVariant?
}

private enum MenuStyleKey: EnvironmentKey {
  static var defaultValue: MenuStyle { .automatic }
}

extension EnvironmentValues {
  /// How the menus here draw their popovers.
  package var menuStyle: MenuStyle {
    get { self[MenuStyleKey.self] }
    set { self[MenuStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the menus in this view draw their popovers: one menu, or a whole screen of
  /// them.
  ///
  /// Each menu takes the style of the nearest `menuStyle(_:)` above it;
  /// ``MenuStyle/automatic`` is the default. It says nothing about the button that opens
  /// the menu, which is for ``TesseraCore/View/buttonStyle(_:)``. A style is not part of
  /// a menu, so the modifiers that belong to ``Menu`` come before it.
  ///
  /// ```swift
  /// Menu("Actions", items: actions)
  ///   .keyboardShortcut("a")
  ///   .menuStyle(.dense)
  /// ```
  @_spi(Kinds)
  public func menuStyle(_ style: MenuStyle) -> some View {
    environment(\.menuStyle, style)
  }
}
