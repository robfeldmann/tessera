import TesseraCore

/// How a ``Diff`` is laid out, set with ``TesseraCore/View/diffStyle(_:)``.
public struct DiffStyle: Equatable, Sendable {
  // swiftformat:sort:begin
  /// Two columns in a diff of 112 cells or more, and one in a narrower diff.
  public static let automatic = Self(mode: nil)
  /// The old lines on the left and the new on the right, at any width.
  public static let split = Self(mode: .split)
  /// Old and new lines under each other in one column.
  public static let unified = Self(mode: .unified)
  // swiftformat:sort:end

  /// The layout this style names, `nil` for none.
  let mode: DiffMode?
}

private enum DiffStyleKey: EnvironmentKey {
  static var defaultValue: DiffStyle { .automatic }
}

extension EnvironmentValues {
  /// How the diffs here are laid out.
  package var diffStyle: DiffStyle {
    get { self[DiffStyleKey.self] }
    set { self[DiffStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the diffs in this view are laid out.
  ///
  /// Each diff takes the style of the nearest `diffStyle(_:)` above it;
  /// ``DiffStyle/automatic`` is the default. A style is not part of a diff, so the
  /// modifiers that belong to ``Diff`` come before it.
  ///
  /// ```swift
  /// Diff(patch)
  ///   .path("feed.py")
  ///   .diffStyle(.split)
  /// ```
  public func diffStyle(_ style: DiffStyle) -> some View {
    environment(\.diffStyle, style)
  }
}
