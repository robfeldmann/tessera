import TesseraCore

/// How a ``TabBar`` draws, set with ``TesseraCore/View/tabBarStyle(_:)``.
///
/// A style says nothing of the keys, which ``TabBar/keys(_:)`` sets.
public struct TabBarStyle: Hashable, Sendable {
  enum Look: Hashable {
    case automatic
    case filled
    case underlined
  }

  // swiftformat:sort:begin
  /// ``filled`` when an entry has an icon or a menu, and ``underlined`` otherwise.
  public static let automatic = Self(look: .automatic)

  /// One row on a shallow well, as wide as its entries, the current one a solid chip.
  public static let filled = Self(look: .filled)

  /// Labels over a line across the whole width, heavy under the current one.
  public static let underlined = Self(look: .underlined)
  // swiftformat:sort:end

  let look: Look
}

private enum TabBarStyleKey: EnvironmentKey {
  static var defaultValue: TabBarStyle { .automatic }
}

extension EnvironmentValues {
  /// How the tab bars here draw.
  package var tabBarStyle: TabBarStyle {
    get { self[TabBarStyleKey.self] }
    set { self[TabBarStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the tab bars in this view draw: one ``TabBar``, a pane, or a whole screen.
  ///
  /// Each bar takes the style of the nearest `tabBarStyle(_:)` above it;
  /// ``TabBarStyle/automatic`` is the default. A style is not part of a bar, so the
  /// modifiers that belong to ``TabBar`` come before it.
  ///
  /// ```swift
  /// TabBar(selection: $section) {
  ///   Text("Files").tag(.files)
  ///   Text("Checks").tag(.checks)
  /// }
  /// .keys(.digits)
  /// .tabBarStyle(.filled)
  /// ```
  public func tabBarStyle(_ style: TabBarStyle) -> some View {
    environment(\.tabBarStyle, style)
  }
}
