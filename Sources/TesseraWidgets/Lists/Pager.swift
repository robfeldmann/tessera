import TesseraCore

/// A pager (`pager`): page pills, the foot of a table, or a row closing a list that grows
/// on demand. Changing the page sends its number.
@_spi(Kinds) public struct Pager: KindView {
  package static var role: String { "pager" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("variant", \.variant),
      KindProp("page", \.page),
      KindProp("pages", \.pages),
      KindProp("total", \.total),
      KindProp("size", \.size),
      KindProp("loading", \.isLoading),
      KindProp("label", \.label),
    ]
  }

  /// The pager's look.
  public var variant: PagerVariant?
  /// The current page, counted from 1.
  public var page: Int?
  /// The number of pages.
  public var pages: Int?
  /// The number of items in all.
  public var total: Int?
  /// The number of items a page.
  public var size: Int?
  /// Whether the next page is on its way.
  public var isLoading = false
  /// The text of a row that asks for the next page.
  public var label: String?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// A pager at `page` of `pages` over `total` items, `size` a page, its row asking with
  /// `label`.
  public init(
    page: Int? = nil,
    pages: Int? = nil,
    total: Int? = nil,
    size: Int? = nil,
    label: String? = nil
  ) {
    self.page = page
    self.pages = pages
    self.total = total
    self.size = size
    self.label = label
  }

  /// This pager's look.
  public func variant(_ variant: PagerVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This pager showing that the next page is on its way, when `loading` is true.
  public func loading(_ loading: Bool = true) -> Self {
    setting(\.isLoading, loading)
  }
}
