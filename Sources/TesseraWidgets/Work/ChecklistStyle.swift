import TesseraCore

/// How a ``Checklist`` shows its steps, set with
/// ``TesseraCore/View/checklistStyle(_:)``.
public struct ChecklistStyle: Equatable, Sendable {
  // swiftformat:sort:begin
  /// The default, which draws as ``list`` does.
  public static let automatic = Self(mode: nil)
  /// One row with the current step and the count of all, which opens the whole list in a
  /// popover above it, or below where there is no room above.
  public static let capsule = Self(mode: .hud)
  /// Every phase and step in place.
  public static let list = Self(mode: .full)
  /// One row that counts the steps still open, which opens to list them.
  public static let reminder = Self(mode: .reminder)
  // swiftformat:sort:end

  /// What a checklist in this style is sent as, `nil` for nothing.
  let mode: ChecklistMode?
}

private enum ChecklistStyleKey: EnvironmentKey {
  static var defaultValue: ChecklistStyle { .automatic }
}

extension EnvironmentValues {
  /// How the checklists here show.
  package var checklistStyle: ChecklistStyle {
    get { self[ChecklistStyleKey.self] }
    set { self[ChecklistStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the checklists in this view show their steps.
  ///
  /// Each checklist takes the style of the nearest `checklistStyle(_:)` above it;
  /// ``ChecklistStyle/automatic`` is the default. A style is not part of a checklist, so the
  /// modifiers that belong to ``Checklist`` come before it.
  ///
  /// ```swift
  /// Checklist(steps) { ChecklistItem($0.title).status($0.status) }
  ///   .checklistStyle(.capsule)
  /// ```
  public func checklistStyle(_ style: ChecklistStyle) -> some View {
    environment(\.checklistStyle, style)
  }
}
