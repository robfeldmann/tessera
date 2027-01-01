private enum IsHoverEffectDisabledKey: EnvironmentKey {
  static let defaultValue = false
}

extension EnvironmentValues {
  /// Whether the views here look the same under the pointer and ask for none of its
  /// movements, as inside ``View/hoverEffectDisabled(_:)``.
  ///
  /// Setting `false` leaves it as the views around left it, so the one further out wins.
  package var isHoverEffectDisabled: Bool {
    get { self[IsHoverEffectDisabledKey.self] }
    set { self[IsHoverEffectDisabledKey.self] = isHoverEffectDisabled || newValue }
  }
}

extension View {
  /// Every view in this one drawn the same whether or not the pointer rests on it, while
  /// `disabled` is true.
  ///
  /// Without it a view that a press acts on, such as a button, a tab or a row of a list,
  /// shows the pointer resting on it, and the terminal reports every movement of the pointer
  /// while such a view is on the page. When it is disabled for the whole page the terminal
  /// reports only presses, drags and the wheel, which suits a slow connection:
  ///
  /// ```swift
  /// NavigationStack { … }
  ///   .hoverEffectDisabled(isRemote)
  /// ```
  ///
  /// Presses, drags, the wheel and focus work as before. What the pointer does by resting
  /// alone goes too: the selection of an open menu no longer follows it, and the actions of
  /// a message come into sight on a press or with focus.
  ///
  /// Menus and dialogs opened from a view in this one follow it. `false` inside a view
  /// where the effect is disabled leaves it disabled.
  ///
  /// - Parameter disabled: Whether the views look the same under the pointer: `true` by
  ///   default.
  public func hoverEffectDisabled(_ disabled: Bool = true) -> some View {
    environment(\.isHoverEffectDisabled, disabled)
  }
}
