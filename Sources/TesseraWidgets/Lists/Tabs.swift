import TesseraCore

/// A row of tabs, one of them active (`tabs`). Picking a tab names it; the program makes
/// it active.
@_spi(Kinds) public struct Tabs: KindView {
  package static var role: String { "tabs" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("items", \.items),
      KindProp("selection", \.selection),
      KindProp("variant", \.variant),
    ]
  }

  /// The tabs, in order.
  public var items: [TabsItem]
  /// The id of the active tab.
  public var selection: String?
  /// The tabs' look.
  public var variant: TabsVariant?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// The tabs `items` in order, the one whose id is `selection` active.
  public init(_ items: [TabsItem], selection: String?) {
    self.items = items
    self.selection = selection
  }

  /// These tabs' look.
  public func variant(_ variant: TabsVariant) -> Self {
    setting(\.variant, variant)
  }
}
