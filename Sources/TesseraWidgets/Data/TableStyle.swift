import TesseraCore

/// How a ``TableControl`` shows its picks and its sort, set with
/// ``TesseraCore/View/tableStyle(_:)``. The two looks draw alike in cells and differ on
/// a surface that draws pixels.
@_spi(Kinds) public struct TableStyle: Equatable, Sendable {
  // swiftformat:sort:begin
  /// ``check``, sent without a look.
  public static let automatic = Self(variant: nil)
  /// Picked rows in the accent color and no boxes, the sorted column's header in a pill,
  /// for tables the keyboard drives.
  public static let bar = Self(variant: .bar)
  /// A box to tick on every row, and one in the header that can show a partial choice.
  public static let check = Self(variant: .check)
  // swiftformat:sort:end

  /// What a table in this style is sent as, `nil` for nothing.
  let variant: TableVariant?
}

private enum TableStyleKey: EnvironmentKey {
  static var defaultValue: TableStyle { .automatic }
}

extension EnvironmentValues {
  /// How the tables here show their picks and sort.
  package var tableStyle: TableStyle {
    get { self[TableStyleKey.self] }
    set { self[TableStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the tables in this view show their picks and sort.
  ///
  /// Each table takes the style of the nearest `tableStyle(_:)` above it;
  /// ``TableStyle/automatic`` is the default. A style is not part of a table, so the
  /// modifiers that belong to ``TableControl`` come before it.
  ///
  /// ```swift
  /// TableControl(columns: columns, rows: rows)
  ///   .multi()
  ///   .tableStyle(.bar)
  /// ```
  @_spi(Kinds)
  public func tableStyle(_ style: TableStyle) -> some View {
    environment(\.tableStyle, style)
  }
}
