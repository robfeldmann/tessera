import TesseraCore

/// How a ``Pager`` draws the way to a page, set with
/// ``TesseraCore/View/pagerStyle(_:)``. A pager that asks for ``Pager/more(_:)`` draws
/// that in every style.
@_spi(Kinds) public struct PagerStyle: Equatable, Sendable {
  // swiftformat:sort:begin
  /// ``range``, sent without a look.
  public static let automatic = Self(variant: nil)
  /// Page numbers between two arrows.
  public static let pages = Self(variant: .pages)
  /// The range of items and two arrows, as at the foot of a table.
  public static let range = Self(variant: .range)
  // swiftformat:sort:end

  /// What a pager in this style is sent as, `nil` for nothing.
  let variant: PagerVariant?
}

private enum PagerStyleKey: EnvironmentKey {
  static var defaultValue: PagerStyle { .automatic }
}

extension EnvironmentValues {
  /// How the pagers here draw.
  package var pagerStyle: PagerStyle {
    get { self[PagerStyleKey.self] }
    set { self[PagerStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the pagers in this view draw: one pager, or a whole screen of them.
  ///
  /// Each pager takes the style of the nearest `pagerStyle(_:)` above it;
  /// ``PagerStyle/automatic`` is the default. A pager that asks for ``Pager/more(_:)``
  /// keeps to that. A style is not part of a pager, so the modifiers that belong to
  /// ``Pager`` come before it.
  ///
  /// ```swift
  /// Pager(page: page, pages: 26)
  ///   .onChange { page = $0 }
  ///   .pagerStyle(.pages)
  /// ```
  @_spi(Kinds)
  public func pagerStyle(_ style: PagerStyle) -> some View {
    environment(\.pagerStyle, style)
  }
}
