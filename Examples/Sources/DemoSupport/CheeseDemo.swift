import Tessera
import TesseraHarness

/// `cheese`: a cheese board, and a shop of some 250 cheeses to fill it from.
///
/// The board is the page, and `Ctrl-N` opens the shop, a search panel over it. Typing there
/// finds a cheese, and `Enter` puts it on the board or takes it off. `Ctrl-X` eats it for good,
/// which is asked about first; `Ctrl-P` finds one nobody asked for, and `Ctrl-B` leaves only
/// the blue ones. `Escape` or `Ctrl-N` goes back to the board.
///
/// The shop takes every letter as text, so the settings in the head are keys with Ctrl, which
/// work in both places: `R` is how the rows look, `G` what groups them, `L` what leads them,
/// `S` the size of the panel, and `O` where the photo stands. `Ctrl-T` puts everything back and
/// `Ctrl-Q` quits.
final class CheeseDemo: Demo {
  private enum Rows: String, CaseIterable { case lines, cards, tree }
  private enum Groups: String, CaseIterable { case country, kind, none }
  private enum Lead: String, CaseIterable { case icon, dot, letters }
  private enum Size: String, CaseIterable { case small, large, screen }
  private enum Photo: String, CaseIterable { case side, below, none }
  private enum Shelf { case shop, board }

  /// A row of the panel: a cheese, or the branch of a country or kind.
  private enum Row: Hashable {
    case cheese(Int)
    case group(String)
  }

  /// What the rows are made from: they are made again only when some of it changes.
  private struct Choice: Equatable {
    var rows = Rows.lines
    var groups = Groups.country
    var lead = Lead.icon
    var shelf = Shelf.shop
    var milk: CheeseMilk?
    var isBlueOnly = false
    /// The cheeses that are left, in the order of ``Cheese/all``.
    var stock = Cheese.all
    /// The cheeses on the board, in the order they were put there.
    var board = CheeseDemo.firstBoard

    static func == (one: Self, other: Self) -> Bool {
      one.rows == other.rows && one.groups == other.groups && one.lead == other.lead
        && one.shelf == other.shelf && one.milk == other.milk
        && one.isBlueOnly == other.isBlueOnly && one.stock.count == other.stock.count
        && (one.shelf == .shop || one.board == other.board)
    }
  }

  /// What a person can change, all of which Ctrl-T puts back.
  private struct Setup {
    var choice = Choice()
    var size = Size.small
    var photo = Photo.side
    var query = ""
    var selection: Row? = CheeseDemo.firstRow
    /// The open branches of the tree.
    var branches: Set<Row> = []
    var isOpen = false
  }

  static let name = "cheese"
  static let summary = "A cheese board and the shop over it"
  static let views = ["SearchPanel"]
  static let sources = [
    "DemoSupport/CheeseDemo.swift", "DemoSupport/Cheeses.swift",
    "DemoSupport/CheesePicture.swift",
  ]
  static let minimum = TerminalSize(columns: 40, rows: 12)
  static let viewports: [Viewport] = [.desktop, .mobileScreen]
  static let fixtures: [DemoFixture<CheeseDemo>] = []

  /// The cheese everyone knows, with one that is on the board near it.
  private static let firstRow = Cheese.all.first { $0.name.hasPrefix("Camembert") }
    .map { Row.cheese($0.id) }
  private static let firstBoard: [Int] = Cheese.all
    .filter { ["Comté", "Manchego", "Stilton"].contains($0.name) }.map(\.id)

  private static let wording: Wording = {
    var wording = Wording()
    wording.searchPanel.noMatches = { _, query in
      "<:3 )~  No \(query). The mouse got it."
    }
    wording.searchPanel.clearSearch = "Ask for another"
    wording.legend.close = "back to your board"
    wording.searchPanel.keep = "Save it"
    return wording
  }()

  private var setup = Setup()
  private var size = TerminalSize(columns: 80, rows: 24)
  private var made: (choice: Choice, items: [SearchPanelItem<Row>])?
  /// Another panel for each reset, so that its scrolling and open branches are put back too.
  private var resets = 0
  private var quitRequested = false

  var isFinished: Bool { quitRequested }

  private var choice: Choice { setup.choice }

  // MARK: Body

  var body: some View {
    keyed(page).wording(Self.wording)
  }

  private var page: some View {
    VStack(alignment: .leading, spacing: 0) {
      ViewThatFits(in: .horizontal) {
        settings(.choices)
        settings(.current)
        settings(.short)
      }
      heading
      board
      Spacer()
      KeyLegend()
      if setup.isOpen {
        keyed(panel).id(resets)
      }
    }
  }

  // MARK: The shop

  private var panel: some View {
    SearchPanel(items: items, selection: bind(\.selection)) { preview }
      .title("Cheese shop")
      .icon(.search)
      .subtitle(pieces)
      .placeholder("Which cheese?")
      .noun("cheeses")
      .query(bind(\.query))
      .expanded(bind(\.branches))
      .current(choice.board.map(Row.cheese))
      .layout(choice.rows == .cards ? .cards : .rows)
      .columns {
        SearchPanelColumn("Kind").priority(2)
        SearchPanelColumn("Milk").priority(1)
        SearchPanelColumn("Smell").priority(3)
      }
      .tabs(
        selection: bind(\.choice.shelf),
        items: [
          SearchPanelTab("All", value: .shop).count(choice.stock.count),
          SearchPanelTab("On your board", value: .board).count(choice.board.count),
        ]
      )
      .scopes(selection: bind(\.choice.milk), items: scopes)
      .empty(
        choice.shelf == .board && choice.board.isEmpty
          ? "Nothing on your board yet. All the cheeses are one tab away."
          : "Nothing here but crumbs."
      )
      .size(setup.size == .small ? .md : setup.size == .large ? .lg : .screen)
      .preview(photoPlace == .side ? .side : photoPlace == .below ? .below : .none)
      .actions(actions)
      .onClose { self.leaveShop() }
      .keyBinding("ctrl", "n", label: "back to your board", priority: .high) {
        self.leaveShop()
      }
  }

  private var actions: [SearchPanelAction<Row>] {
    let isOnBoard =
      setup.selection.map { !cheeses(of: $0).contains { !isServed($0) } } ?? false
    return [
      SearchPanelAction(isOnBoard ? "Take off" : "Add", role: .primary) {
        self.serve($0, isOnBoard: !isOnBoard)
      }
      .keyboardShortcut("enter"),
      SearchPanelAction(
        "Eat", role: .destructive, confirm: { self.question($0) },
        action: { self.eat($0) }
      )
      .keyboardShortcut("ctrl", "x"),
      SearchPanelAction("Blue") { self.setup.choice.isBlueOnly.toggle() }
        .keyboardShortcut("ctrl", "b")
        .pressed(choice.isBlueOnly),
    ] + (setup.size == .screen ? wholeScreenActions : [lucky])
  }

  private var lucky: SearchPanelAction<Row> {
    SearchPanelAction("Lucky") { self.surprise() }
      .keyboardShortcut("ctrl", "p")
      .trailing()
  }

  /// A panel over the whole screen hides the head and the key legend, so its bar has the
  /// ways out. A narrow one has no room for Lucky beside them.
  private var wholeScreenActions: [SearchPanelAction<Row>] {
    (size.columns >= 60 ? [lucky] : []) + [
      SearchPanelAction("Resize") { self.setup.size = self.setup.size.next }
        .keyboardShortcut("ctrl", "s"),
      SearchPanelAction("Board") { self.leaveShop() }
        .keyboardShortcut("ctrl", "n"),
    ]
  }

  private var scopes: [SearchPanelScope<CheeseMilk?>] {
    [SearchPanelScope("Any milk", value: nil).count(choice.stock.count)]
      + CheeseMilk.allCases.map { milk in
        SearchPanelScope(milk.name.capitalized, value: milk)
          .count(choice.stock.count { $0.milk == milk })
      }
  }

  /// A colored piece for each cheese on the board, as many as the title has room for.
  private var pieces: [TextSpan] {
    let shown = choice.board.prefix(size.columns / 10)
    let more = choice.board.count - shown.count
    return shown.map {
      var piece = TextSpan("◣", ascii: "<")
      piece.style = Style(foreground: Cheese.all[$0].kind.color)
      return piece
    } + [TextSpan(more > 0 ? " +\(more)" : "")]
  }

  // MARK: The rows

  private var items: [SearchPanelItem<Row>] {
    if let made, made.choice == choice {
      return made.items
    }
    let items = makeItems()
    made = (choice, items)
    return items
  }

  private var shownCheeses: [Cheese] {
    let all = choice.shelf == .board ? choice.board.map { Cheese.all[$0] } : choice.stock
    return all.filter {
      (choice.milk == nil || $0.milk == choice.milk)
        && (!choice.isBlueOnly || $0.kind == .blue)
    }
  }

  private var groupNames: [String] {
    choice.groups == .kind
      ? CheeseKind.allCases.map(\.name.capitalized) : Cheese.countries
  }

  // MARK: The photo

  /// Where the panel has room for the photo: a small panel, or one on a narrow screen, puts
  /// what goes to the side below the rows.
  private var photoPlace: Photo {
    setup.photo == .side && (size.columns < 96 || setup.size == .small)
      ? .below : setup.photo
  }

  /// A narrow panel has no room for the photo.
  private var hasPhotoSetting: Bool { size.columns >= 64 }

  @ViewBuilder private var preview: some View {
    switch setup.selection {
    case .cheese(let id):
      let cheese = Cheese.all[id]
      if photoPlace == .side {
        VStack(alignment: .leading, spacing: 0) {
          photo(cheese, columns: 20)
          Text([TextSpan(cheese.name, tokens: [.strong])])
          Text([TextSpan(home(of: cheese), tokens: [.muted])])
          Text("")
          Text(cheese.kind.words)
        }
      } else {
        HStack(alignment: .top, spacing: 2) {
          photo(cheese, columns: 10)
          VStack(alignment: .leading, spacing: 0) {
            Text([
              TextSpan(cheese.name, tokens: [.strong]),
              TextSpan("  \(home(of: cheese))", tokens: [.muted]),
            ]).lineLimit(1)
            Text(cheese.kind.words)
          }
        }
      }
    case .group(let name):
      Text("\(name): \(cheeses(of: .group(name)).count) cheeses. Right opens it.")
    case nil:
      EmptyView()
    }
  }

  // MARK: The board

  private var heading: some View {
    let count = choice.board.count
    return Text([
      TextSpan("Your board", tokens: [.strong]),
      TextSpan(count == 1 ? "  1 cheese" : "  \(count) cheeses", tokens: [.muted]),
    ])
  }

  private var board: some View {
    let isRoomy = size.columns >= 80 && size.rows >= 20
    let columns = isRoomy ? 24 : 16
    let across = max((size.columns - 2) / (columns + 2), 1)
    let room = across * max((size.rows - 6) / (isRoomy ? 9 : 7), 1)
    let shown = choice.board.prefix(room)
    return VStack(alignment: .leading, spacing: 1) {
      if shown.isEmpty {
        Text([TextSpan("A bare board and a clean knife.", tokens: [.muted])])
      }
      HStack(alignment: .top, spacing: 2) {
        ForEach(Array(shown), id: \.self) { id in
          VStack(alignment: .leading, spacing: 0) {
            self.photo(Cheese.all[id], columns: isRoomy ? 20 : 13)
            Text(Cheese.all[id].name).lineLimit(1)
            Text([TextSpan(Cheese.all[id].country, tokens: [.muted])]).lineLimit(1)
          }
          .frame(width: columns)
        }
      }
      .wrap()
      if !setup.isOpen {
        HStack(spacing: 2) {
          Button("Add a cheese") { self.setup.isOpen = true }
            .keyboardShortcut("ctrl", "n")
          if choice.board.count > room {
            Text([TextSpan("and \(choice.board.count - room) more", tokens: [.muted])])
          }
        }
      }
    }
  }

  // MARK: Parts

  private func makeItems() -> [SearchPanelItem<Row>] {
    let cheeses = shownCheeses
    guard choice.rows == .tree || choice.groups != .none else {
      return cheeses.sorted { $0.name < $1.name }.map(item)
    }
    return groupNames.flatMap { name -> [SearchPanelItem<Row>] in
      let members = cheeses.filter { group(of: $0) == name }
      guard !members.isEmpty else {
        return []
      }
      guard choice.rows == .tree else {
        return members.map { item($0).section(name) }
      }
      return [
        SearchPanelItem(name, value: .group(name))
          .icon(choice.groups == .kind ? .folder : .globe)
          .detail("\(members.count)")
          .children(members.map(item))
      ]
    }
  }

  private func group(of cheese: Cheese) -> String {
    choice.groups == .kind ? cheese.kind.name.capitalized : cheese.country
  }

  private func item(_ cheese: Cheese) -> SearchPanelItem<Row> {
    var item = SearchPanelItem(cheese.name, value: Row.cheese(cheese.id))
      .detail(
        choice.groups != .country
          ? cheese.country : cheese.region == cheese.country ? "" : cheese.region
      )
      .facts(cheese.kind.name, cheese.milk.name, smell(cheese))
      .badges(cheese.isProtected ? [Chip("PDO", tone: .muted)] : [])
    switch choice.lead {
    case .icon: item = item.icon(cheese.kind.icon)
    case .dot: item = item.dot(cheese.kind.tone)
    case .letters: item = item.mark(SearchPanelMark(cheese.name))
    }
    return cheese.name == Cheese.forbidden
      ? item.disabled(reason: "Live maggots") : item
  }

  private func smell(_ cheese: Cheese) -> TextSpan {
    TextSpan(
      String(repeating: "≈", count: cheese.smell),
      ascii: String(repeating: "~", count: cheese.smell),
      tokens: [cheese.smell > 4 ? .error : cheese.smell > 3 ? .warning : .muted])
  }

  private func home(of cheese: Cheese) -> String {
    cheese.region == cheese.country
      ? cheese.country : "\(cheese.region), \(cheese.country)"
  }

  private func photo(_ cheese: Cheese, columns: Int) -> some View {
    Image(cheese.picture, label: "\(cheese.kind.name) cheese")
      .frame(width: columns, height: columns * 3 / 10)
  }

  // MARK: Settings

  private func settings(_ form: DemoSettingForm) -> some View {
    HStack(spacing: form == .short ? 1 : 2) {
      DemoSetting("Rows", key: "r", control: true, choice: choice.rows, form: form)
      DemoSetting("Group", key: "g", control: true, choice: choice.groups, form: form)
      DemoSetting("Lead", key: "l", control: true, choice: choice.lead, form: form)
      DemoSetting("Size", key: "s", control: true, choice: setup.size, form: form)
      if hasPhotoSetting {
        DemoSetting("Photo", key: "o", control: true, choice: photoPlace, form: form)
      }
    }
  }

  // MARK: Changes

  func apply(_ event: InputEvent) {
    if case .resize(let size) = event {
      self.size = size
    }
  }

  /// `view` with the keys that work in the shop and on the board alike. The page's keys do
  /// nothing under an open search panel, so the panel has them too.
  private func keyed(_ view: some View) -> some View {
    // The head shows the keys of the settings. Without a label the legend leaves them out.
    view
      .keyBinding("ctrl", "r", label: "") { self.changeRows() }
      .keyBinding("ctrl", "g", label: "") {
        self.setup.choice.groups = self.choice.groups.next
        self.openBranch()
      }
      .keyBinding("ctrl", "l", label: "") { self.changeLead() }
      .keyBinding("ctrl", "s", label: "") { self.setup.size = self.setup.size.next }
      .keyBinding("ctrl", "o", label: "", isEnabled: hasPhotoSetting) {
        self.setup.photo = self.photoPlace.next
      }
      .keyBinding("ctrl", "t", label: "reset", priority: 510) { self.reset() }
      .keyBinding("ctrl", "q", label: "quit", priority: 560) { self.quitRequested = true }
  }

  private func changeRows() {
    setup.choice.rows = choice.rows.next
    if choice.lead == .letters { setup.choice.lead = .icon }
    openBranch()
  }

  private func changeLead() {
    setup.choice.lead = choice.lead.next
    // Only a card has room for letters.
    if choice.lead == .letters { setup.choice.rows = .cards }
    openBranch()
  }

  private func leaveShop() {
    setup.isOpen = false
    setup.query = ""
  }

  /// Opens only the branch that holds the selected cheese.
  private func openBranch() {
    if case .cheese(let id) = setup.selection {
      setup.branches = [.group(group(of: Cheese.all[id]))]
    }
  }

  /// The cheeses that `row` stands for.
  private func cheeses(of row: Row) -> [Int] {
    switch row {
    case .cheese(let id): [id]
    case .group(let name): shownCheeses.filter { group(of: $0) == name }.map(\.id)
    }
  }

  private func isServed(_ id: Int) -> Bool { choice.board.contains(id) }

  private func serve(_ row: Row, isOnBoard: Bool) {
    let ids = cheeses(of: row).filter { Cheese.all[$0].name != Cheese.forbidden }
    setup.choice.board.removeAll { ids.contains($0) }
    if isOnBoard { setup.choice.board += ids }
  }

  private func question(_ row: Row) -> String {
    switch row {
    case .cheese(let id): "Eat the \(Cheese.all[id].name)?"
    case .group(let name): "Eat all \(cheeses(of: row).count) of \(name)?"
    }
  }

  private func eat(_ row: Row) {
    let ids = Set(cheeses(of: row))
    setup.choice.stock.removeAll { ids.contains($0.id) }
    setup.choice.board.removeAll { ids.contains($0) }
  }

  /// Selects a cheese far from the selected one.
  private func surprise() {
    let cheeses = shownCheeses.filter { $0.name != Cheese.forbidden }
    guard !cheeses.isEmpty else {
      return
    }
    var place = 0
    if case .cheese(let id) = setup.selection {
      place = cheeses.firstIndex { $0.id == id } ?? 0
    }
    setup.query = ""
    setup.selection = .cheese(cheeses[(place + 89) % cheeses.count].id)
  }

  private func reset() {
    resets += 1
    let isOpen = setup.isOpen
    setup = Setup()
    setup.isOpen = isOpen
  }

  private func bind<Value>(_ path: WritableKeyPath<Setup, Value>) -> Binding<Value> {
    Binding(get: { self.setup[keyPath: path] }, set: { self.setup[keyPath: path] = $0 })
  }
}

extension CheeseKind {
  fileprivate var icon: IconName {
    switch self {
    case .fresh: .sparkle
    case .bloomy: .moon
    case .washed: .flame
    case .stretched: .wave
    case .blue: .bolt
    case .semihard: .layers
    case .hard: .box
    }
  }

  fileprivate var tone: Tone {
    switch self {
    case .fresh: .neutral
    case .bloomy: .muted
    case .washed: .error
    case .stretched: .pending
    case .blue: .info
    case .semihard: .success
    case .hard: .accent
    }
  }
}
