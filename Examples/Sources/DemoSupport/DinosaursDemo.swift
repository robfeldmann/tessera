import Tessera
import TesseraHarness

/// `dinosaurs`: fourteen dinosaurs seen three ways. A table lines them up by size, a tree
/// shows who is related to whom, and a museum card holds what is known of the chosen one as
/// JSON. A choice in the table or the tree shows in the other two; a group of the tree
/// colors its members in the table and puts all their cards in one.
///
/// Up from the first row goes to the titles, where Enter sorts; a click on a title sorts too.
/// Enter on a dinosaur goes to its card. A narrow screen keeps the table and shows the tree
/// or the card under it, which `[` and `]` change, and a small one shows one of the three.
///
/// The head shows the settings: `p` picks one or several, `s` shows sizes as bars or
/// numbers, `i` changes the icons of the tree, `f` folds it, `d` is the depth to which the
/// card is open, and `x` takes some of its text away. `b` buries the picked ones. `=` puts
/// everything back, and `q` quits.
final class DinosaursDemo: Demo {
  private enum Part: Hashable { case card, table, tree }
  private enum Trait: Hashable { case age, food, length, name, weight }

  private enum Pick: String, CaseIterable { case one, many }
  private enum Sizes: String, CaseIterable { case bar, num }
  private enum Icons: String, CaseIterable { case era, food, none }
  private enum Folds: String, CaseIterable { case open, half, shut }
  private enum Depth: String, CaseIterable {
    case closed = "0"
    case first = "1"
    case second = "2"
  }

  private enum Words: String, CaseIterable { case whole, part, torn }

  /// What a person can set and change, all of which `=` puts back.
  private struct Setup {
    var pick = Pick.one
    var sizes = Sizes.bar
    var icons = Icons.era
    var folds = Folds.open { didSet { spread = Self.spread(for: folds) } }
    var depth = Depth.second
    var words = Words.whole

    var order: TableSort<Trait>? = TableSort(.length, order: .reverse) {
      didSet { rows = sorted(rows) }
    }

    var family = Relative.family
    /// The dinosaurs above ground, in the order of the table.
    var rows = Dinosaur.all
    /// The group or the dinosaur the tree has chosen, `nil` for several that are no group.
    var place: String? = "Brachiosaurus"
    /// The dinosaurs that are chosen.
    var picks: Set<String> = ["Brachiosaurus"]
    /// The groups of the tree that are unfolded.
    var spread = Self.spread(for: .open)
    /// The part a screen without room for all three shows.
    var part = Part.table
    var focus: Part? = .table

    private static func spread(for folds: Folds) -> Set<String> {
      switch folds {
      case .open: Set(Relative.family.flatMap(\.groups).map(\.name))
      case .half: Set(Relative.family.map(\.name))
      case .shut: []
      }
    }

    private func sorted(_ rows: [Dinosaur]) -> [Dinosaur] {
      guard let order else {
        return rows
      }
      let isBefore: (Dinosaur, Dinosaur) -> Bool =
        switch order.key {
        case .age: { $0.age < $1.age }
        case .food: { $0.food < $1.food }
        case .length: { $0.length < $1.length }
        case .name: { $0.name < $1.name }
        case .weight: { $0.weight < $1.weight }
        }
      return rows.sorted { order.order == .forward ? isBefore($0, $1) : isBefore($1, $0) }
    }

    /// Chooses the group or the dinosaur `name`.
    mutating func choose(_ name: String) {
      let groups = family.flatMap(\.groups)
      place = name
      picks = Set(groups.first { $0.name == name }?.dinosaurs ?? [name])
      unfold()
    }

    /// Chooses the dinosaurs of `names`, which may be all of a group.
    mutating func choose(_ names: Set<String>) {
      picks = names
      place =
        names.count == 1
        ? names.first
        : family.flatMap(\.groups).first { !names.isEmpty && Set($0.dinosaurs) == names }?
          .name
      unfold()
    }

    /// Unfolds the groups that hold the place chosen.
    private mutating func unfold() {
      guard let place else {
        return
      }
      for group in family.flatMap(\.groups)
      where group.name != place && group.names.contains(place) {
        spread.insert(group.name)
      }
    }

    /// Goes on to picking one or several, keeping what is chosen as far as it can.
    mutating func changePick() {
      pick = pick.next
      if pick == .one, place == nil,
        let first = rows.first(where: { picks.contains($0.name) })
      {
        choose(first.name)
      }
    }

    /// Puts the picked ones back in the ground.
    mutating func bury() {
      rows.removeAll { picks.contains($0.name) }
      family = family.map { $0.without(picks) }
      choose([])
    }
  }

  static let name = "dinosaurs"
  static let summary = "Dinosaurs as a table, a tree and JSON"
  static let views = ["Table", "Tree", "JSON"]
  static let sources = ["DemoSupport/Dinosaurs.swift", "DemoSupport/DinosaursDemo.swift"]
  static let minimum = TerminalSize(columns: 40, rows: 12)
  static let viewports: [Viewport] = [.desktop, .mobileScreen]
  static let fixtures: [DemoFixture<DinosaursDemo>] = []

  private var setup = Setup()
  private var size = TerminalSize(columns: 80, rows: 24)
  private var quitRequested = false

  var isFinished: Bool { quitRequested }

  /// A short, wide screen has the three side by side.
  private var isBeside: Bool { size.rows < 20 && size.columns >= 96 }
  /// Room for the tree and the card next to each other under the table.
  private var isFramed: Bool { size.rows >= 20 && size.columns >= 76 }
  /// Room for only one of the three.
  private var isSmall: Bool { size.rows < 16 && !isBeside }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ViewThatFits(in: .horizontal) {
        settings(.choices, spacing: 3)
        settings(.current, spacing: 2)
        settings(.short, spacing: 1)
      }
      if size.rows >= 16 { Text("") }
      parts
      Spacer()
      KeyLegend()
    }
    .keyBinding("=", label: "reset", priority: 510) { self.setup = Setup() }
    .keyBinding("q", label: "quit", priority: 560) { self.quitRequested = true }
  }

  /// The rows for the three parts: all but the settings, the row under them, and the keys.
  private var room: Int { size.rows - (size.rows >= 16 ? 3 : 2) }

  @ViewBuilder private var parts: some View {
    if isBeside {
      HStack(alignment: .top, spacing: 2) {
        table.frame(width: size.columns - 62, height: room, alignment: .topLeading)
        tree.frame(width: 27, height: room, alignment: .topLeading)
        card.frame(width: 31, height: room, alignment: .topLeading)
      }
    } else if isFramed {
      let top = min(Dinosaur.all.count + 4, room / 2)
      VStack(alignment: .leading, spacing: 0) {
        table.frame(height: top, alignment: .topLeading)
        HStack(alignment: .top, spacing: 1) {
          Card("Family tree") {
            tree.frame(height: room - top - 2, alignment: .topLeading)
          }
          .frame(width: size.columns * 2 / 5)
          Card("Museum card", meta: cardName) {
            card.frame(height: room - top - 2, alignment: .topLeading)
          }
        }
      }
    } else if isSmall {
      VStack(alignment: .leading, spacing: 0) {
        TabBar(selection: part) {
          Text("Table").tag(Part.table)
          Text("Tree").tag(Part.tree)
          Text("JSON").tag(Part.card)
        }
        switch setup.part {
        case .card: card
        case .table: table
        case .tree: tree
        }
      }
      .frame(height: room, alignment: .topLeading)
    } else {
      let top = room / 2
      VStack(alignment: .leading, spacing: 0) {
        table.frame(height: top, alignment: .topLeading)
        VStack(alignment: .leading, spacing: 0) {
          TabBar(selection: part) {
            Text("Tree").tag(Part.tree)
            Text("JSON").tag(Part.card)
          }
          if setup.part == .card { card } else { tree }
        }
        .frame(height: room - top, alignment: .topLeading)
      }
    }
  }

  /// The part in view, where the tree stands in for a table that is always there.
  private var part: Binding<Part> {
    Binding(
      get: { !self.isSmall && self.setup.part == .table ? .tree : self.setup.part },
      set: { self.setup.part = $0 })
  }

  private var focus: Binding<Part?> {
    Binding(get: { self.setup.focus }, set: { self.setup.focus = $0 })
  }

  // MARK: The table

  private var table: some View {
    pickingTable
      .sortOrder(Binding(get: { self.setup.order }, set: { self.setup.order = $0 }))
      .empty("All buried. = digs them up again.")
      .onActivate { _ in self.openCard() }
      .focused(focus, equals: .table)
  }

  private var pickingTable: Table<Dinosaur, String> {
    switch setup.pick {
    case .one:
      Table(
        setup.rows,
        selection: Binding<String?>(
          get: { self.setup.rows.first { $0.name == self.setup.place }?.name },
          set: { if let name = $0 { self.setup.choose(name) } }),
        columns: columns)
    case .many:
      Table(
        setup.rows,
        selection: Binding<Set<String>>(
          get: { self.setup.picks }, set: { self.setup.choose($0) }),
        columns: columns
      )
      .selectionBar {
        Button("Bury") { self.setup.bury() }.keyboardShortcut("b")
      }
    }
  }

  // MARK: The tree

  private var tree: some View {
    Tree(
      setup.family, children: \.members,
      selection: Binding<String?>(
        get: { self.setup.place }, set: { if let name = $0 { self.setup.choose(name) } })
    ) { [setup] relative in
      guard let dinosaur = Dinosaur.all.first(where: { $0.name == relative.name }) else {
        let item = TreeItem(relative.name)
        return setup.icons == .none ? item : item.icon(.diagram)
      }
      let item = TreeItem(dinosaur.name)
      return switch setup.icons {
      case .era: item.icon(.footprints).tone(dinosaur.period.tone)
      case .food:
        item.icon(dinosaur.eatsMeat ? .flame : .cherry)
          .tone(dinosaur.eatsMeat ? .error : .success)
      case .none: item
      }
    }
    .expanded(Binding(get: { self.setup.spread }, set: { self.setup.spread = $0 }))
    .onActivate { _ in self.openCard() }
    .focused(focus, equals: .tree)
  }

  // MARK: The card

  /// What the card is of: a group, a dinosaur, or how many are picked.
  private var cardName: String {
    setup.place ?? (setup.picks.isEmpty ? "" : "\(setup.picks.count) picked")
  }

  @ViewBuilder private var card: some View {
    if let json {
      JSON(text: json)
        .expanded(depth: setup.depth == .closed ? 0 : setup.depth == .first ? 1 : 2)
        .partial(setup.words == .part)
        .focused(focus, equals: .card)
    } else {
      Text([TextSpan("Nothing is chosen.", tokens: [.muted])])
    }
  }

  /// The text of the card, or what the setting leaves of it.
  private var json: String? {
    let chosen = setup.rows.filter { setup.picks.contains($0.name) }
    let group = setup.family.flatMap(\.groups).first { $0.name == setup.place }
    let whole: String
    if group == nil, chosen.count == 1 {
      whole = chosen[0].json
    } else if group != nil || !chosen.isEmpty {
      let head = group.map { "\"group\": \"\($0.name)\",\n  \"about\": \"\($0.note)\"" }
      whole = """
        {
          \(head ?? "\"picked\": \(chosen.count)"),
          "dinosaurs": [
        \(chosen.map(\.json).joined(separator: ",\n"))
          ]
        }
        """
    } else {
      return nil
    }
    switch setup.words {
    case .whole: return whole
    case .part: return String(whole.prefix(whole.count / 2))
    case .torn:
      guard let comma = whole.range(of: ",\n") else {
        return whole
      }
      return whole.replacingCharacters(in: comma, with: "\n")
    }
  }

  init() {}

  /// The head shows the keys of the settings, so they are read here: a key binding would
  /// list them in the legend again.
  func apply(_ event: InputEvent) {
    switch event {
    case .resize(let size): self.size = size
    case .key(let key) where key.kind != .release && key.modifiers.isEmpty:
      switch key.code {
      case .character("p"): setup.changePick()
      case .character("s"): setup.sizes = setup.sizes.next
      case .character("i"): setup.icons = setup.icons.next
      case .character("f"): setup.folds = setup.folds.next
      case .character("d"): setup.depth = setup.depth.next
      case .character("x"): setup.words = setup.words.next
      default: break
      }
    default: break
    }
  }

  @ColumnBuilder<TableColumn<Dinosaur>> private func columns() -> [TableColumn<Dinosaur>]
  {
    TableColumn("Dinosaur") { [setup] in
      .text(
        $0.name,
        tone: setup.picks.count > 1 && setup.picks.contains($0.name) ? .accent : nil)
    }
    .priority(5).sortable(by: Trait.name)
    TableColumn("Lived") { .text($0.period.rawValue, dot: $0.period.tone) }
      .priority(2).sortable(by: Trait.age)
    TableColumn("Ate") {
      $0.eatsMeat ? .badge($0.food, tone: .error) : TableCell($0.food)
    }
    .priority(1).sortable(by: Trait.food)
    if setup.sizes == .bar {
      TableColumn("Length") {
        .gauge(Double($0.length), in: 0...35, tone: $0.period.tone)
      }
      .grow().priority(4).sortable(by: Trait.length)
      TableColumn("") { "\($0.length) m" }.trailing().priority(3)
    } else {
      TableColumn("Length") { "\($0.length) m" }
        .grow().trailing().priority(4).sortable(by: Trait.length)
    }
    TableColumn("Weight", value: \.weightText)
      .trailing().priority(setup.sizes == .bar ? 0 : 3).sortable(by: Trait.weight)
  }

  /// Shows the card and moves the focus to it.
  private func openCard() {
    setup.part = .card
    setup.focus = .card
  }

  private func settings(_ form: DemoSettingForm, spacing: Int) -> some View {
    HStack(spacing: spacing) {
      DemoSetting("Pick", key: "p", choice: setup.pick, form: form)
      DemoSetting("Size", key: "s", choice: setup.sizes, form: form)
      DemoSetting("Icons", key: "i", choice: setup.icons, form: form)
      DemoSetting("Fold", key: "f", choice: setup.folds, form: form)
      DemoSetting("Depth", key: "d", choice: setup.depth, form: form)
      DemoSetting("Text", key: "x", choice: setup.words, form: form)
    }
  }
}
