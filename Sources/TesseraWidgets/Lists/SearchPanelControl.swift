import TesseraCore

/// A modal sheet drawn from data (`picker`): a search head, scopes, tabs, rows, a preview
/// and an action bar. Rows, scopes, tabs and strip chips name themselves when chosen.
///
/// It stands over the page from when it is built, and takes the keys. The selection moves
/// when the program answers ``onSelect(_:)`` with a new one.
///
/// The `preview` slot holds the preview pane's content.
package struct SearchPanelControl<Preview: View>: KindView, StatefulView, SizeAwareView,
  StyledView
{
  package static var role: String { "picker" }

  package static var cells: KindCells { .drawn }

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
      KindProp("items", \.sentItems),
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
  package var size: SearchPanelSize?
  /// The rows' template.
  package var layout: SearchPanelControlLayout?
  /// Where the preview pane sits.
  package var previewPlacement: SearchPanelPreview?
  /// The sheet's title.
  package var title: Spans?
  /// The text under its title.
  package var subtitle: Spans?
  /// The icon before its title.
  package var icon: IconName?
  /// The text in its search field.
  package var query: String?
  /// The search caret's position in the query, in UTF-16 code units; the query's end when
  /// `nil`.
  package var cursor: Int?
  /// The search field's hint while it is empty.
  package var placeholder: String?
  /// What the rows are called, such as "models".
  package var noun: String?
  /// The part the program's keys drive.
  package var focus: SearchPanelFocus?
  /// What the sheet shows.
  package var state: SearchPanelState?
  /// The text of the alert card of the error state.
  package var message: Spans?
  /// The text shown while no row is left.
  package var empty: Spans?
  /// The number of rows in all, when more than the rows sent.
  package var total: Int?
  // swiftlint:disable discouraged_optional_collection
  /// The rows of the catalog; `nil` leaves the catalog the sheet already holds.
  package var items: [SearchPanelRow]?
  // swiftlint:enable discouraged_optional_collection
  /// Rows added to the catalog, each replacing the row with its id if the catalog holds
  /// one.
  package var itemsAdd: [SearchPanelRow] = []
  /// The ids of the rows removed from the catalog.
  package var itemsDel: [String] = []
  /// The rows' ids and the group headers, in the order shown.
  package var order: [SearchPanelOrder] = []
  /// The id of the selected row.
  package var selection: String?
  /// The ids of the current rows, marked as in use.
  package var current: [String] = []
  /// The ranges of each row's label a search matched, by row id.
  package var hits: [SearchPanelRowHits] = []
  /// The fact columns.
  package var columns: [SearchPanelColumnRecord] = []
  /// The strip that asks to confirm over the selected row.
  package var confirm: SearchPanelConfirm?
  /// The entries of the scope column.
  package var scopes: [SearchPanelScopeRecord] = []
  /// The id of the scope chosen.
  package var scope: String?
  /// The tabs over the rows.
  package var tabs: [SearchPanelTabRecord] = []
  /// The id of the tab chosen.
  package var tab: String?
  /// On/off chips laid out in a line over the buttons at the bottom.
  package var strip: SearchPanelStrip?
  /// The buttons of the action bar.
  package var actions: [SearchPanelButton] = []

  private(set) var edited: ((String, Int) -> Void)?
  private(set) var selected: ((String) -> Void)?
  private(set) var activated: ((String) -> Void)?
  private(set) var acted: ((String) -> Void)?
  private(set) var closed: (() -> Void)?
  private(set) var scoped: ((String) -> Void)?
  private(set) var tabbed: ((String) -> Void)?
  private(set) var toggled: ((String) -> Void)?

  /// The program the panel is written in; `nil` for a panel a host sends.
  var program: SearchPanelProgram?
  // swiftlint:disable discouraged_optional_collection
  /// The rows as a host is sent them: the branches a program has expanded are open.
  private var sentItems: [SearchPanelRow]? {
    // swiftlint:enable discouraged_optional_collection
    let kept = viewState.program
    guard kept.names?.isTree == true, kept.isSearched || !kept.expandedIDs.isEmpty else {
      return items
    }
    return items?.map { row in
      var row = row
      row.isOpen = row.isOpen.map { _ in
        kept.isSearched || kept.expandedIDs[row.id] == true
      }
      return row
    }
  }

  package var viewState = SearchPanelViewState() {
    didSet {
      show(viewState.program, query: viewState.query)
    }
  }
  /// The words of the environment the view sits in.
  var wording = Wording()
  /// Read for the environment the sheet's parts are measured in: see `placeMenu`.
  package var laidOut: LaidOutGeometry?

  /// A question is answered before anything else is done.
  package var offersLayerItsProgramKeys: Bool { !isAsking(viewState) }

  private var isDrawnInPlace = false
  private let previewContent: Preview

  package var body: some View {
    if isDrawnInPlace {
      sheet
    } else {
      layer
    }
  }

  private var sheet: SearchPanelRing<Slot<Preview>> {
    SearchPanelRing(face, preview: Slot("preview", previewContent))
  }

  private var layer: some View {
    EmptyView().layer(
      isOpen: !viewState.isClosed,
      policy: .exclusive,
      placement: .screen(size ?? .md == .md ? .top : .center),
      dimsPage: true,
      margin: margin,
      marginMinimumRows: SearchPanelFrame.leastRows(of: face) + margin.top
        + margin.bottom,
      closeEvent: { _ in SearchPanelEvent.close.described },
      content: { sheet })
  }

  /// The rows of the page a sheet leaves over and under it, in a window with room for
  /// them.
  private var margin: EdgeInsets {
    switch size ?? .md {
    case .md: EdgeInsets(top: 2, leading: 0, bottom: 1, trailing: 0)
    case .lg: EdgeInsets(top: 1, leading: 0, bottom: 1, trailing: 0)
    case .screen: EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0)
    }
  }

  /// A picker of the catalog `items`, the row whose id is `selection` selected, with
  /// `preview` in its preview pane.
  package init(
    items: [SearchPanelRow],
    selection: String? = nil,
    @ViewBuilder preview: () -> Preview
  ) {
    self.init(selection: selection, preview: preview)
    self.items = items
  }

  /// A picker over the catalog it already holds, the row whose id is `selection`
  /// selected, with `preview` in its preview pane.
  package init(selection: String? = nil, @ViewBuilder preview: () -> Preview) {
    self.selection = selection
    self.previewContent = preview()
  }

  /// This picker's sheet drawn where it stands in the page rather than over it, as a
  /// preview of the sheet: it takes the room it is offered.
  package func inPlace(_ inPlace: Bool = true) -> Self {
    setting(\.isDrawnInPlace, inPlace)
  }

  /// This picker's size.
  package func size(_ size: SearchPanelSize) -> Self {
    setting(\.size, size)
  }

  /// This picker's row template.
  package func layout(_ layout: SearchPanelControlLayout) -> Self {
    setting(\.layout, layout)
  }

  /// This picker's preview pane placed at `preview`.
  package func preview(_ preview: SearchPanelPreview) -> Self {
    setting(\.previewPlacement, preview)
  }

  /// This picker titled `title`.
  package func title(_ title: some SpansConvertible) -> Self {
    setting(\.title, title.spans)
  }

  /// This picker with `subtitle` under its title.
  package func subtitle(_ subtitle: some SpansConvertible) -> Self {
    setting(\.subtitle, subtitle.spans)
  }

  /// This picker with `icon` before its title.
  package func icon(_ icon: IconName) -> Self {
    setting(\.icon, icon)
  }

  /// This picker with `query` in its search field.
  package func query(_ query: String?) -> Self {
    setting(\.query, query)
  }

  /// This picker with its search caret `cursor` UTF-16 code units into the query.
  package func cursor(_ cursor: Int) -> Self {
    setting(\.cursor, cursor)
  }

  /// This picker hinting `text` in its empty search field.
  package func placeholder(_ text: String) -> Self {
    setting(\.placeholder, text)
  }

  /// This picker calling its rows `noun`.
  package func noun(_ noun: String) -> Self {
    setting(\.noun, noun)
  }

  /// This picker with the program's keys driving `focus`.
  package func focus(_ focus: SearchPanelFocus) -> Self {
    setting(\.focus, focus)
  }

  /// This picker showing `state`.
  package func state(_ state: SearchPanelState) -> Self {
    setting(\.state, state)
  }

  /// This picker with `message` in the alert card of its error state.
  package func message(_ message: some SpansConvertible) -> Self {
    setting(\.message, message.spans)
  }

  /// This picker showing `text` while no row is left.
  package func empty(_ text: some SpansConvertible) -> Self {
    setting(\.empty, text.spans)
  }

  /// This picker counting `total` rows in all.
  package func total(_ total: Int) -> Self {
    setting(\.total, total)
  }

  /// This picker with `items` added to its catalog, each replacing the row with its id if
  /// the catalog holds one.
  package func itemsAdd(_ items: [SearchPanelRow]) -> Self {
    setting(\.itemsAdd, items)
  }

  /// This picker with the rows whose ids are `ids` removed from its catalog.
  package func itemsDel(_ ids: [String]) -> Self {
    setting(\.itemsDel, ids)
  }

  /// This picker showing its rows and group headers in `order`.
  package func order(_ order: [SearchPanelOrder]) -> Self {
    setting(\.order, order)
  }

  /// This picker marking the rows whose ids are `ids` as current.
  package func current(_ ids: [String]) -> Self {
    setting(\.current, ids)
  }

  /// This picker drawing the matched ranges `hits` of each row's label, by row id.
  package func hits(_ hits: [String: [SearchPanelHit]]) -> Self {
    setting(
      \.hits,
      hits.sorted { $0.key < $1.key }.map {
        SearchPanelRowHits(id: $0.key, hits: $0.value)
      })
  }

  /// This picker with the fact `columns`.
  package func columns(_ columns: [SearchPanelColumnRecord]) -> Self {
    setting(\.columns, columns)
  }

  /// This picker asking `confirm` over the selected row.
  package func confirm(_ confirm: SearchPanelConfirm?) -> Self {
    setting(\.confirm, confirm)
  }

  /// This picker with the scope column `scopes`.
  package func scopes(_ scopes: [SearchPanelScopeRecord]) -> Self {
    setting(\.scopes, scopes)
  }

  /// This picker with the scope whose id is `id` chosen.
  package func scope(_ id: String?) -> Self {
    setting(\.scope, id)
  }

  /// This picker with the tabs `tabs` over its rows.
  package func tabs(_ tabs: [SearchPanelTabRecord]) -> Self {
    setting(\.tabs, tabs)
  }

  /// This picker with the tab whose id is `id` chosen.
  package func tab(_ id: String?) -> Self {
    setting(\.tab, id)
  }

  /// This picker with the switch chips `strip` above its action bar.
  package func strip(_ strip: SearchPanelStrip?) -> Self {
    setting(\.strip, strip)
  }

  /// Calls `perform` with the query's text and its caret, in characters, when a person
  /// changes the query.
  package func onEdit(_ perform: @escaping (String, Int) -> Void) -> Self {
    var copy = self
    copy.edited = perform
    return copy
  }

  /// Calls `perform` with the id of the row a person moves the selection to, and of the row
  /// that takes the place of one that went.
  package func onSelect(_ perform: @escaping (String) -> Void) -> Self {
    var copy = self
    copy.selected = perform
    return copy
  }

  /// Calls `perform` with the id of the row a person chooses, by Enter or a press. An
  /// action bound to Enter is reported in its place.
  package func onActivate(_ perform: @escaping (String) -> Void) -> Self {
    var copy = self
    copy.activated = perform
    return copy
  }

  /// Calls `perform` with the id of the action a person takes, `ok` or `cancel` for the
  /// answer to a question, and `clear` for the button that empties the query.
  ///
  /// A question is about the row that is selected when it is asked: `ok` comes once, right
  /// after ``onSelect(_:)`` with that row, and `cancel` comes too when the row goes or
  /// another is selected. Leave the question up when that row is selected again, or the
  /// `ok` finds none to answer.
  package func onAction(_ perform: @escaping (String) -> Void) -> Self {
    var copy = self
    copy.acted = perform
    return copy
  }

  /// Calls `perform` with the id of the scope a person chooses.
  package func onScope(_ perform: @escaping (String) -> Void) -> Self {
    var copy = self
    copy.scoped = perform
    return copy
  }

  /// Calls `perform` with the id of the tab a person chooses.
  package func onTab(_ perform: @escaping (String) -> Void) -> Self {
    var copy = self
    copy.tabbed = perform
    return copy
  }

  /// Calls `perform` with the id of the chip of the strip a person turns on or off, or of
  /// the folder a person opens or closes. A folder follows the person at once; a chip
  /// changes when the program says so.
  package func onToggle(_ perform: @escaping (String) -> Void) -> Self {
    var copy = self
    copy.toggled = perform
    return copy
  }

  /// Calls `perform` when a person closes the sheet and no action is bound to Escape, whose
  /// id is reported in its place.
  ///
  /// The sheet stops drawing at once and stays closed for as long as it is in the tree, so
  /// take it out of the tree here.
  package func onClose(_ perform: @escaping () -> Void) -> Self {
    var copy = self
    copy.closed = perform
    return copy
  }

  /// This picker with the action bar buttons `actions`.
  package func actions(_ actions: [SearchPanelButton]) -> Self {
    setting(\.actions, actions)
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    wording = environment.wording
  }
}

extension SearchPanelControl where Preview == EmptyView {
  /// A picker of the catalog `items`, the row whose id is `selection` selected.
  package init(items: [SearchPanelRow], selection: String? = nil) {
    self.init(items: items, selection: selection) {}
  }

  /// A picker over the catalog it already holds, the row whose id is `selection`
  /// selected.
  package init(selection: String? = nil) {
    self.init(selection: selection) {}
  }
}
