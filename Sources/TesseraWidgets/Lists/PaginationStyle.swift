import TesseraCore

/// How a ``Pagination`` draws the way to a page, set with
/// ``TesseraCore/View/paginationStyle(_:)``. A pagination that asks for ``Pagination/more(_:)`` draws
/// that in every style.
@_spi(Kinds) public struct PaginationStyle: Equatable, Sendable {
  // swiftformat:sort:begin
  /// ``range``, sent without a look.
  public static let automatic = Self(variant: nil)
  /// Page numbers between two arrows.
  public static let pages = Self(variant: .pages)
  /// The range of items and two arrows, as at the foot of a table.
  public static let range = Self(variant: .range)
  // swiftformat:sort:end

  /// What a pagination in this style is sent as, `nil` for nothing.
  let variant: PaginationVariant?
}

private enum PaginationStyleKey: EnvironmentKey {
  static var defaultValue: PaginationStyle { .automatic }
}

extension EnvironmentValues {
  /// How the paginations here draw.
  package var paginationStyle: PaginationStyle {
    get { self[PaginationStyleKey.self] }
    set { self[PaginationStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the paginations in this view draw: one pagination, or a whole screen of them.
  ///
  /// Each pagination takes the style of the nearest `paginationStyle(_:)` above it;
  /// ``PaginationStyle/automatic`` is the default. A pagination that asks for ``Pagination/more(_:)``
  /// keeps to that. A style is not part of a pagination, so the modifiers that belong to
  /// ``Pagination`` come before it.
  ///
  /// ```swift
  /// Pagination(page: page, pages: 26)
  ///   .onChange { page = $0 }
  ///   .paginationStyle(.pages)
  /// ```
  @_spi(Kinds)
  public func paginationStyle(_ style: PaginationStyle) -> some View {
    environment(\.paginationStyle, style)
  }
}
