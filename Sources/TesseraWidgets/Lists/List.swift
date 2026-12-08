import TesseraCore

/// A list of `item` rows, one of them selected (`list`). Selecting a row names its id;
/// activating it names it again.
@_spi(Kinds) public struct List<Content: View>: KindView {
  package static var role: String { "list" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("selection", \.selection),
      KindProp("filter", \.filter),
      KindProp("empty", \.empty),
      KindProp("max", \.max),
      KindProp("virtual", \.isVirtual),
    ]
  }

  /// The id of the selected row.
  public var selection: String?
  /// The query the rows are filtered by.
  public var filter: String?
  /// The text shown while no row is left.
  public var empty: Spans?
  /// The tallest the list grows before it scrolls.
  public var max: ListMax?
  /// Whether only the rows in view are drawn.
  public var isVirtual = false

  private let content: Content

  public var body: some View {
    FallbackBox(Self.role) {
      Slot(content)
    }
  }

  /// A list of `content`, the row whose id is `selection` selected.
  public init(selection: String? = nil, @ViewBuilder content: () -> Content) {
    self.selection = selection
    self.content = content()
  }

  /// This list showing only the rows that match `query`.
  public func filter(_ query: String?) -> Self {
    setting(\.filter, query)
  }

  /// This list showing `text` while no row is left.
  public func empty(_ text: some SpansConvertible) -> Self {
    setting(\.empty, text.spans)
  }

  /// This list growing at most to `height`, then scrolling.
  public func max(_ height: ListMax?) -> Self {
    setting(\.max, height)
  }

  /// This list drawing only the rows in view, when `virtual` is true.
  public func virtual(_ virtual: Bool = true) -> Self {
    setting(\.isVirtual, virtual)
  }
}
