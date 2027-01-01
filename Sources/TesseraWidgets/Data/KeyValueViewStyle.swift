import TesseraCore

/// How a ``KeyValueView`` lays its pairs out, set with
/// ``TesseraCore/View/keyValueViewStyle(_:)``.
public struct KeyValueViewStyle: Hashable, Sendable {
  // swiftformat:sort:begin
  /// ``grid``, sent without a layout.
  public static let automatic = Self(variant: nil)
  /// A pair to a row, the keys in one column and their values in the next.
  public static let grid = Self(variant: .grid)
  /// The pairs one after another along a line, which wraps between them.
  public static let inline = Self(variant: .inline)
  // swiftformat:sort:end

  /// What a list in this style is sent as, `nil` for nothing.
  let variant: KeyValueViewVariant?
}

private enum KeyValueViewStyleKey: EnvironmentKey {
  static var defaultValue: KeyValueViewStyle { .automatic }
}

extension EnvironmentValues {
  /// How the key and value lists here lay their pairs out.
  package var keyValueViewStyle: KeyValueViewStyle {
    get { self[KeyValueViewStyleKey.self] }
    set { self[KeyValueViewStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the key and value lists in this view lay their pairs out.
  ///
  /// Each ``KeyValueView`` takes the style of the nearest `keyValueViewStyle(_:)` above
  /// it; ``KeyValueViewStyle/automatic`` is the default. A style is not part of a list, so
  /// the modifiers that belong to ``KeyValueView`` come before it.
  ///
  /// ```swift
  /// KeyValueView(facts)
  ///   .keyValueViewStyle(.inline)
  /// ```
  public func keyValueViewStyle(_ style: KeyValueViewStyle) -> some View {
    environment(\.keyValueViewStyle, style)
  }
}
