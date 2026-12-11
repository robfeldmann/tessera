import TesseraCore

/// A row of navigation items, one of them active, whose groups open menus (`nav`).
/// Choosing an item names it.
@_spi(Kinds) public struct Nav: KindView {
  package static var role: String { "nav" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("items", \.items),
      KindProp("active", \.active),
      KindProp("open", \.open),
      KindProp("variant", \.variant),
    ]
  }

  /// The items, in order.
  public var items: [NavItem]
  /// The id of the active item.
  public var active: String?
  /// The id of the group whose menu is open.
  public var open: String?
  /// The nav's look.
  public var variant: NavVariant?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// A nav of `items`, the one whose id is `active` active.
  public init(_ items: [NavItem], active: String? = nil) {
    self.items = items
    self.active = active
  }

  /// This nav's look.
  public func variant(_ variant: NavVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This nav with the menu of the group whose id is `open` showing. It wins over what
  /// the pointer did until it changes.
  public func open(_ open: String?) -> Self {
    setting(\.open, open)
  }
}
