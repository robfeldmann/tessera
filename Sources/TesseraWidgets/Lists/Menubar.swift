import TesseraCore

/// A row of menus across the top of an app (`menubar`). Opening or closing a menu names
/// it and says whether it is now open.
@_spi(Kinds) public struct Menubar: KindView {
  package static var role: String { "menubar" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("menus", \.menus),
      KindProp("variant", \.variant),
      KindProp("icon", \.icon),
      KindProp("open", \.open),
      KindProp("active", \.active),
    ]
  }

  /// The menus, in order.
  public var menus: [MenubarMenu]
  /// The bar's look.
  public var variant: MenubarVariant?
  /// The icon at the bar's start.
  public var icon: IconName?
  /// The id of the menu showing.
  public var open: String?
  /// The id of the highlighted row of the open menu.
  public var active: String?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// A menubar of `menus`.
  public init(_ menus: [MenubarMenu]) {
    self.menus = menus
  }

  /// This menubar's look.
  public func variant(_ variant: MenubarVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This menubar led by `icon`.
  public func icon(_ icon: IconName?) -> Self {
    setting(\.icon, icon)
  }

  /// This menubar with the menu whose id is `open` showing. It wins over what the pointer
  /// did until it changes.
  public func open(_ open: String?) -> Self {
    setting(\.open, open)
  }

  /// This menubar with the row whose id is `active` highlighted in the open menu.
  public func active(_ active: String?) -> Self {
    setting(\.active, active)
  }
}
