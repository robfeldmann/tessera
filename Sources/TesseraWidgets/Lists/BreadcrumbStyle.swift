import TesseraCore

/// How a ``Breadcrumb`` draws, set with ``TesseraCore/View/breadcrumbStyle(_:)``.
@_spi(Kinds) public struct BreadcrumbStyle: Equatable, Sendable {
  // swiftformat:sort:begin
  /// ``chevron``, sent without a look.
  public static let automatic = Self(variant: nil)
  /// Chevrons between the crumbs, each of which may have an icon.
  public static let chevron = Self(variant: .chevron)
  /// The crumbs written like a file path: `/` between them and no icons.
  public static let path = Self(variant: .path)
  // swiftformat:sort:end

  /// What a breadcrumb in this style is sent as, `nil` for nothing.
  let variant: BreadcrumbVariant?
}

private enum BreadcrumbStyleKey: EnvironmentKey {
  static var defaultValue: BreadcrumbStyle { .automatic }
}

extension EnvironmentValues {
  /// How the breadcrumbs here draw.
  package var breadcrumbStyle: BreadcrumbStyle {
    get { self[BreadcrumbStyleKey.self] }
    set { self[BreadcrumbStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the breadcrumbs in this view draw: one trail, or a whole screen of them.
  ///
  /// Each trail takes the style of the nearest `breadcrumbStyle(_:)` above it;
  /// ``BreadcrumbStyle/automatic`` is the default. A style is not part of a trail, so
  /// the modifiers that belong to ``Breadcrumb`` come before it.
  ///
  /// ```swift
  /// Breadcrumb(crumbs)
  ///   .max(3)
  ///   .breadcrumbStyle(.path)
  /// ```
  @_spi(Kinds)
  public func breadcrumbStyle(_ style: BreadcrumbStyle) -> some View {
    environment(\.breadcrumbStyle, style)
  }
}
