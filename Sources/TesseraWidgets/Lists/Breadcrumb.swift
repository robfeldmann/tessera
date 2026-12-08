import TesseraCore

/// The trail from a root to where a person is (`breadcrumb`). Clicking a crumb but the
/// last names it; the program navigates and sends the new trail.
@_spi(Kinds) public struct Breadcrumb: KindView {
  package static var role: String { "breadcrumb" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("items", \.items),
      KindProp("variant", \.variant),
      KindProp("max", \.max),
      KindProp("open", \.isOpen),
      KindProp("active", \.active),
    ]
  }

  /// The crumbs, root first, the last the current place.
  public var items: [BreadcrumbItem]
  /// The trail's look.
  public var variant: BreadcrumbVariant?
  /// The most crumbs shown: the first and the last ones, the rest folded into a menu.
  public var max: Int?
  /// Whether the menu of the folded crumbs is open.
  public var isOpen: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// The id of the highlighted row of the open menu.
  public var active: String?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// A trail of `items`, root first, the last the current place.
  public init(_ items: [BreadcrumbItem]) {
    self.items = items
  }

  /// This trail's look.
  public func variant(_ variant: BreadcrumbVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This trail showing at most `crumbs` crumbs, the first and the last `crumbs - 1`,
  /// with the ones between folded into a menu. Without it, or at `0`, it never folds.
  public func max(_ crumbs: Int?) -> Self {
    setting(\.max, crumbs)
  }

  /// This trail with the menu of its folded crumbs open when `open` is true.
  public func open(_ open: Bool = true) -> Self {
    setting(\.isOpen, open)
  }

  /// This trail with the row whose id is `active` highlighted in the open menu.
  public func active(_ active: String?) -> Self {
    setting(\.active, active)
  }
}
