import TesseraCore

/// A modal sheet drawn from data (`picker`): a search head, scopes, tabs, rows, a preview
/// and an action bar. Rows, scopes, tabs and strip chips name themselves when chosen.
///
/// The `preview` slot holds the preview pane's content.
@_spi(Kinds) public struct Picker<Preview: View>: KindView {
  package static var role: String { "picker" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("size", \.size),
      KindProp("layout", \.layout),
      KindProp("preview", \.previewPlacement),
      KindProp("title", \.title),
      KindProp("subtitle", \.subtitle),
      KindProp("icon", \.icon),
      KindProp("query", \.query),
      KindProp("cursor", \.cursor),
      KindProp("placeholder", \.placeholder),
      KindProp("noun", \.noun),
      KindProp("focus", \.focus),
      KindProp("state", \.state),
      KindProp("message", \.message),
      KindProp("empty", \.empty),
      KindProp("total", \.total),
      KindProp("items", \.items),
      KindProp("itemsAdd", \.itemsAdd),
      KindProp("itemsDel", \.itemsDel),
      KindProp("order", \.order),
      KindProp("selection", \.selection),
      KindProp("current", \.current),
      KindProp("hits", \.hits),
      KindProp("columns", \.columns),
      KindProp("confirm", \.confirm),
      KindProp("scopes", \.scopes),
      KindProp("scope", \.scope),
      KindProp("tabs", \.tabs),
      KindProp("tab", \.tab),
      KindProp("strip", \.strip),
      KindProp("actions", \.actions),
    ]
  }

  /// The sheet's size.
  public var size: PickerSize?
  /// The rows' template.
  public var layout: PickerLayout?
  /// Where the preview pane sits.
  public var previewPlacement: PickerPreview?
  /// The sheet's title.
  public var title: Spans?
  /// The text under its title.
  public var subtitle: Spans?
  /// The icon before its title.
  public var icon: IconName?
  /// The text in its search field.
  public var query: String?
  /// The search caret's position in the query, in UTF-16 code units; the query's end when
  /// `nil`.
  public var cursor: Int?
  /// The search field's hint while it is empty.
  public var placeholder: String?
  /// What the rows are called, such as "models".
  public var noun: String?
  /// The part the program's keys drive.
  public var focus: PickerFocus?
  /// What the sheet shows.
  public var state: PickerState?
  /// The text of the alert card of the error state.
  public var message: Spans?
  /// The text shown while no row is left.
  public var empty: Spans?
  /// The number of rows in all, when more than the rows sent.
  public var total: Int?
  // swiftlint:disable discouraged_optional_collection
  /// The rows of the catalog; `nil` leaves the catalog the sheet already holds.
  public var items: [PickerItem]?
  // swiftlint:enable discouraged_optional_collection
  /// Rows added to the catalog, each replacing the row with its id if the catalog holds
  /// one.
  public var itemsAdd: [PickerItem] = []
  /// The ids of the rows removed from the catalog.
  public var itemsDel: [String] = []
  /// The rows' ids and the group headers, in the order shown.
  public var order: [PickerOrder] = []
  /// The id of the selected row.
  public var selection: String?
  /// The ids of the current rows, marked as in use.
  public var current: [String] = []
  /// The ranges of each row's label a search matched, by row id.
  public var hits: [PickerRowHits] = []
  /// The fact columns.
  public var columns: [PickerColumn] = []
  /// The strip that asks to confirm over the selected row.
  public var confirm: PickerConfirm?
  /// The entries of the scope column.
  public var scopes: [PickerScope] = []
  /// The id of the scope chosen.
  public var scope: String?
  /// The tabs over the rows.
  public var tabs: [PickerTab] = []
  /// The id of the tab chosen.
  public var tab: String?
  /// The row of switch chips above the action bar.
  public var strip: PickerStrip?
  /// The buttons of the action bar.
  public var actions: [PickerAction] = []

  private let previewContent: Preview

  public var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {
      LabeledSlot("preview", previewContent)
    }
  }

  /// A picker of the catalog `items`, the row whose id is `selection` selected, with
  /// `preview` in its preview pane.
  public init(
    items: [PickerItem],
    selection: String? = nil,
    @ViewBuilder preview: () -> Preview
  ) {
    self.init(selection: selection, preview: preview)
    self.items = items
  }

  /// A picker over the catalog it already holds, the row whose id is `selection`
  /// selected, with `preview` in its preview pane.
  public init(selection: String? = nil, @ViewBuilder preview: () -> Preview) {
    self.selection = selection
    self.previewContent = preview()
  }

  /// This picker's size.
  public func size(_ size: PickerSize) -> Self {
    setting(\.size, size)
  }

  /// This picker's row template.
  public func layout(_ layout: PickerLayout) -> Self {
    setting(\.layout, layout)
  }

  /// This picker's preview pane placed at `preview`.
  public func preview(_ preview: PickerPreview) -> Self {
    setting(\.previewPlacement, preview)
  }

  /// This picker titled `title`.
  public func title(_ title: some SpansConvertible) -> Self {
    setting(\.title, title.spans)
  }

  /// This picker with `subtitle` under its title.
  public func subtitle(_ subtitle: some SpansConvertible) -> Self {
    setting(\.subtitle, subtitle.spans)
  }

  /// This picker with `icon` before its title.
  public func icon(_ icon: IconName) -> Self {
    setting(\.icon, icon)
  }

  /// This picker with `query` in its search field.
  public func query(_ query: String?) -> Self {
    setting(\.query, query)
  }

  /// This picker with its search caret `cursor` UTF-16 code units into the query.
  public func cursor(_ cursor: Int) -> Self {
    setting(\.cursor, cursor)
  }

  /// This picker hinting `text` in its empty search field.
  public func placeholder(_ text: String) -> Self {
    setting(\.placeholder, text)
  }

  /// This picker calling its rows `noun`.
  public func noun(_ noun: String) -> Self {
    setting(\.noun, noun)
  }

  /// This picker with the program's keys driving `focus`.
  public func focus(_ focus: PickerFocus) -> Self {
    setting(\.focus, focus)
  }

  /// This picker showing `state`.
  public func state(_ state: PickerState) -> Self {
    setting(\.state, state)
  }

  /// This picker with `message` in the alert card of its error state.
  public func message(_ message: some SpansConvertible) -> Self {
    setting(\.message, message.spans)
  }

  /// This picker showing `text` while no row is left.
  public func empty(_ text: some SpansConvertible) -> Self {
    setting(\.empty, text.spans)
  }

  /// This picker counting `total` rows in all.
  public func total(_ total: Int) -> Self {
    setting(\.total, total)
  }

  /// This picker with `items` added to its catalog, each replacing the row with its id if
  /// the catalog holds one.
  public func itemsAdd(_ items: [PickerItem]) -> Self {
    setting(\.itemsAdd, items)
  }

  /// This picker with the rows whose ids are `ids` removed from its catalog.
  public func itemsDel(_ ids: [String]) -> Self {
    setting(\.itemsDel, ids)
  }

  /// This picker showing its rows and group headers in `order`.
  public func order(_ order: [PickerOrder]) -> Self {
    setting(\.order, order)
  }

  /// This picker marking the rows whose ids are `ids` as current.
  public func current(_ ids: [String]) -> Self {
    setting(\.current, ids)
  }

  /// This picker drawing the matched ranges `hits` of each row's label, by row id.
  public func hits(_ hits: [String: [PickerHit]]) -> Self {
    setting(
      \.hits,
      hits.sorted { $0.key < $1.key }.map { PickerRowHits(id: $0.key, hits: $0.value) })
  }

  /// This picker with the fact `columns`.
  public func columns(_ columns: [PickerColumn]) -> Self {
    setting(\.columns, columns)
  }

  /// This picker asking `confirm` over the selected row.
  public func confirm(_ confirm: PickerConfirm?) -> Self {
    setting(\.confirm, confirm)
  }

  /// This picker with the scope column `scopes`.
  public func scopes(_ scopes: [PickerScope]) -> Self {
    setting(\.scopes, scopes)
  }

  /// This picker with the scope whose id is `id` chosen.
  public func scope(_ id: String?) -> Self {
    setting(\.scope, id)
  }

  /// This picker with the tabs `tabs` over its rows.
  public func tabs(_ tabs: [PickerTab]) -> Self {
    setting(\.tabs, tabs)
  }

  /// This picker with the tab whose id is `id` chosen.
  public func tab(_ id: String?) -> Self {
    setting(\.tab, id)
  }

  /// This picker with the switch chips `strip` above its action bar.
  public func strip(_ strip: PickerStrip?) -> Self {
    setting(\.strip, strip)
  }

  /// This picker with the action bar buttons `actions`.
  public func actions(_ actions: [PickerAction]) -> Self {
    setting(\.actions, actions)
  }
}

extension Picker where Preview == EmptyView {
  /// A picker of the catalog `items`, the row whose id is `selection` selected.
  public init(items: [PickerItem], selection: String? = nil) {
    self.init(items: items, selection: selection) {}
  }

  /// A picker over the catalog it already holds, the row whose id is `selection`
  /// selected.
  public init(selection: String? = nil) {
    self.init(selection: selection) {}
  }
}
