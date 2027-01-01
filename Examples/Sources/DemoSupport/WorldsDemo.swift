import Tessera
import TesseraHarness

/// `worlds`: a picture album of the solar system. The tabs choose a collection, the carousel
/// shows its worlds one at a time, the trail says where the one shown belongs, and the pages
/// turn four pictures at a time.
///
/// All of them move the same picture, so a press on one shows in the others. A press on
/// `Moons` opens a menu of the planets that have some.
///
/// The head shows the settings: `t` takes the next style of the tabs, `n` the keys that
/// choose a tab, `b` the next form of the trail, `c` of the carousel and `p` of the pages,
/// and `w` whether the carousel goes around. `=` puts every setting back, and `q` quits.
final class WorldsDemo: Demo {
  // The words of the settings are short enough that any choice of them fits 40 columns.
  private enum Tabbed: String, CaseIterable { case line, fill }
  private enum Keyed: String, CaseIterable {
    case brackets = "[ ]"
    case digits = "1-4"
  }
  private enum Trailed: String, CaseIterable {
    case all
    case short = "cut"
    case path
  }
  private enum Slid: String, CaseIterable {
    case peek
    case arrows = "dots"
    case strip = "row"
  }
  private enum Paged: String, CaseIterable { case range, pages, more }
  private enum Wrapped: String, CaseIterable { case off, on }
  private enum Stop { case trail, carousel, pages }

  /// What the tabs and the menu of the moons choose between.
  private enum Collection: Hashable {
    case planets, dwarfs, far
    /// The moons of one planet, or of every one.
    case moons(of: String?)

    var worlds: [World] {
      switch self {
      case .planets: World.planets
      case .dwarfs: World.dwarfs
      case .far: World.far
      case .moons(let planet): World.moons.filter { planet == nil || $0.parent == planet }
      }
    }
  }

  /// What a person can set, all of which `=` puts back.
  private struct Setup {
    var tabs = Tabbed.line
    var keys = Keyed.brackets
    var trail = Trailed.all
    var slides = Slid.peek
    var pages = Paged.range
    var wrap = Wrapped.off
    var collection = Collection.planets
    /// The picture last shown of each collection, among all of its pictures.
    var pictures = [Collection.planets: 2]
    /// How many times more pictures came since the collection was opened.
    var asks = 0
    var isAsking = false
    var focus: Stop? = .carousel
    /// What had the focus before a collection of one picture, which only the trail can have.
    var focusBefore: Stop?

    var picture: Int {
      get { pictures[collection] ?? 0 }
      set { pictures[collection] = newValue }
    }
  }

  static let name = "worlds"
  static let summary = "A picture album of the planets"
  static let views = ["Carousel", "Pagination", "TabBar", "Breadcrumb"]
  static let sources = [
    "DemoSupport/Aquarium.swift", "DemoSupport/Worlds.swift",
    "DemoSupport/WorldsDemo.swift",
    "DemoSupport/Globe.swift",
  ]
  static let minimum = TerminalSize(columns: 40, rows: 12)
  static let viewports: [Viewport] = [.desktop, .mobileScreen]
  static let fixtures: [DemoFixture<WorldsDemo>] = []

  private static let pageSize = 4

  private var setup = Setup()
  private var size = TerminalSize(columns: 80, rows: 24)
  /// When the pictures last asked for are there, or zero.
  private var arrival = Duration.zero
  private var quitRequested = false

  var isFinished: Bool { quitRequested }

  private var worlds: [World] { setup.collection.worlds }
  private var hasRoom: Bool { size.rows >= 20 }
  private var showsChoices: Bool { size.rows >= 30 && size.columns >= 76 }

  // MARK: Body

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      if showsChoices {
        looks(.choices, spacing: 2)
        moves(.choices, spacing: 2)
      } else {
        ViewThatFits(in: .horizontal) {
          settings(.current, spacing: 3)
          settings(.current, spacing: 2)
          settings(.short, spacing: 1)
        }
      }
      if hasRoom { Text("") }
      TabBar(selection: tab, items: tabs)
        .keys(setup.keys == .brackets ? .brackets : .digits)
        .tabBarStyle(setup.tabs == .line ? .underlined : .filled)
      if hasRoom, setup.tabs == .fill { Text("") }
      trail
      album
      Spacer()
      KeyLegend()
    }
    .keyBinding("=", label: "reset", priority: 510) {
      self.setup = Setup()
      self.arrival = .zero
    }
    .keyBinding("q", label: "quit", priority: 560) { self.quitRequested = true }
  }

  private var tab: Binding<Collection> {
    Binding(
      get: { self.setup.collection },
      set: { self.open($0, at: self.setup.pictures[$0] ?? 0) })
  }

  private var tabs: [TabBarItem<Collection>] {
    let planets = World.planets.map(\.name).filter {
      !Collection.moons(of: $0).worlds.isEmpty
    }
    let moons = ([nil] + planets).map { planet in
      let moons = Collection.moons(of: planet)
      return TabBarMenuItem(planet ?? "Every moon", value: moons).detail(
        moons.worlds.count)
    }
    return [
      TabBarItem("Planets", value: .planets).count(World.planets.count),
      TabBarItem("Moons", value: .moons(of: nil)).count(World.moons.count).menu(moons),
      TabBarItem("Dwarfs", value: .dwarfs).count(World.dwarfs.count),
      TabBarItem("Far out", value: .far).count(World.far.count),
    ]
  }

  private var trail: some View {
    var path = [worlds[setup.picture]]
    let places = World.far + World.planets
    while let parent = places.first(where: { $0.name == path[0].parent }) {
      path.insert(parent, at: 0)
    }
    return Breadcrumb(path.map { BreadcrumbItem($0.name, value: $0.name) })
      .max(setup.trail == .short ? 2 : nil)
      .onSelect { [self] name in
        for collection in [Collection.planets, .far] {
          if let picture = collection.worlds.firstIndex(where: { $0.name == name }) {
            open(collection, at: picture)
          }
        }
      }
      .breadcrumbStyle(setup.trail == .path ? .path : .chevron)
      .focused(bind(\.focus), equals: .trail)
      .tabStopName("trail")
  }

  /// The pictures and their pages. More pictures take half a second to come.
  private var album: some View {
    TimelineView(.none) { [self] press in
      let arrival = arrival(asked: press.now)
      TimelineView(arrival == .zero ? .none : .at(arrival)) { [self] context in
        let isLoading = context.now < arrival
        let shown = Self.pageSize * (setup.asks + (isLoading ? 0 : 1))
        carousel(setup.pages == .more ? 0..<min(shown, worlds.count) : page)
        if hasRoom, setup.pages != .more { Text("") }
        pages(shown: shown, isLoading: isLoading)
      }
    }
  }

  /// The pictures of the page the one shown is on.
  private var page: Range<Int> {
    let first = setup.picture / Self.pageSize * Self.pageSize
    return first..<min(first + Self.pageSize, worlds.count)
  }

  init() {}

  /// The head shows the keys of the settings, so they are read here: a key binding would
  /// list them in the legend again.
  func apply(_ event: InputEvent) {
    switch event {
    case .resize(let size): self.size = size
    case .key(let key) where key.kind != .release && key.modifiers.isEmpty:
      switch key.code {
      case .character("t"): setup.tabs = setup.tabs.next
      case .character("n"): setup.keys = setup.keys.next
      case .character("b"): setup.trail = setup.trail.next
      case .character("c"): setup.slides = setup.slides.next
      case .character("p"):
        setup.pages = setup.pages.next
        open(setup.collection, at: setup.picture)
      case .character("w"): setup.wrap = setup.wrap.next
      default: break
      }
    default: break
    }
  }

  private func carousel(_ pictures: Range<Int>) -> some View {
    let index = Binding(
      get: { self.setup.picture - pictures.lowerBound },
      set: { self.setup.picture = pictures.lowerBound + $0 })
    // Every row the rest of the screen leaves.
    let rows =
      size.rows
      - (hasRoom
        ? showsChoices ? 10 : 9
        : (setup.tabs == .fill ? 6 : 7) + (setup.pages == .more ? 1 : 0))
    let isAlone = pictures.count == 1
    let columns =
      switch setup.slides {
      case .peek where !isAlone: size.columns * 84 / 100
      case .arrows where !isAlone: size.columns - 4
      default: size.columns
      }
    return Carousel(index: index) {
      ForEach(Array(worlds[pictures]), id: \.name) { world in
        Slide(
          world: world, size: TerminalSize(columns: columns - 4, rows: rows - 2),
          // The other styles write it below the picture.
          isNamed: self.setup.slides == .arrows
        )
        .help(world.name)
      }
    }
    .loop(setup.wrap == .on)
    .slideHeight(lines: rows)
    .carouselStyle(
      setup.slides == .peek ? .peek : setup.slides == .arrows ? .arrows : .strip
    )
    .focused(bind(\.focus), equals: .carousel)
    .tabStopName("picture")
  }

  private func pages(shown: Int, isLoading: Bool) -> some View {
    let page = Binding(
      get: {
        self.setup.pages == .more
          ? shown / Self.pageSize : self.setup.picture / Self.pageSize + 1
      },
      set: { self.setup.picture = ($0 - 1) * Self.pageSize })
    return Pagination(
      page: page, total: worlds.count, pageSize: Self.pageSize,
      noun: worlds.count == 1 ? "picture" : "pictures"
    )
    .more(setup.pages == .more)
    .loading(isLoading)
    .onMore {
      self.setup.asks += 1
      self.setup.isAsking = true
    }
    .paginationStyle(setup.pages == .pages ? .pages : .range)
    .focused(bind(\.focus), equals: .pages)
    .tabStopName("pages")
  }

  private func open(_ collection: Collection, at picture: Int) {
    let (wasAlone, isAlone) = (worlds.count == 1, collection.worlds.count == 1)
    if isAlone, !wasAlone { setup.focusBefore = setup.focus }
    if wasAlone, !isAlone { setup.focus = setup.focusBefore }
    // Pages that all fit on one take no focus.
    if setup.focus == .pages, !isAlone, collection.worlds.count <= Self.pageSize {
      setup.focus = .carousel
    }
    (setup.collection, setup.picture) = (collection, picture)
    // The pictures up to this one are there already.
    setup.asks = setup.pages == .more ? picture / Self.pageSize : 0
    arrival = .zero
  }

  /// When the pictures asked for are there: half a second after the first drawing that
  /// follows the press.
  private func arrival(asked now: Duration) -> Duration {
    if setup.isAsking { arrival = now + .milliseconds(500) }
    setup.isAsking = false
    return arrival
  }

  private func bind<Value>(_ path: WritableKeyPath<Setup, Value>) -> Binding<Value> {
    Binding(get: { self.setup[keyPath: path] }, set: { self.setup[keyPath: path] = $0 })
  }

  private func settings(_ form: DemoSettingForm, spacing: Int) -> some View {
    HStack(spacing: spacing) {
      looks(form, spacing: spacing)
      moves(form, spacing: spacing)
    }
  }

  private func looks(_ form: DemoSettingForm, spacing: Int) -> some View {
    HStack(spacing: spacing) {
      DemoSetting("Tabs", key: "t", choice: setup.tabs, form: form)
      DemoSetting("Keys", key: "n", choice: setup.keys, form: form)
      DemoSetting("Trail", key: "b", choice: setup.trail, form: form)
    }
  }

  private func moves(_ form: DemoSettingForm, spacing: Int) -> some View {
    HStack(spacing: spacing) {
      DemoSetting("Slide", key: "c", choice: setup.slides, form: form)
      DemoSetting("Pages", key: "p", choice: setup.pages, form: form)
      DemoSetting("Wrap", key: "w", choice: setup.wrap, form: form)
    }
  }
}

/// A picture of the album: the world, and what is known of it beside it.
private struct Slide: View {
  let world: World
  /// The cells inside the ring of the slide.
  let size: TerminalSize
  let isNamed: Bool

  var body: some View {
    let room = size.columns - 3 - (size.columns < 50 ? 15 : 28)
    HStack(spacing: 3) {
      Globe(
        skin: world.skin,
        rows: min(size.rows, room * 2 / Globe.columns(world.skin, rows: 2)))
      ViewThatFits(in: .vertical) {
        VStack(alignment: .leading, spacing: 1) { facts }
        VStack(alignment: .leading, spacing: 0) { facts }
        VStack(alignment: .leading, spacing: 0) {
          if isNamed { name }
          Text(world.fact)
        }
      }
    }
    .frame(width: size.columns, height: size.rows)
  }

  private var name: some View { Text([TextSpan(world.name, tokens: [.strong])]) }

  @ViewBuilder private var facts: some View {
    VStack(alignment: .leading, spacing: 0) {
      if isNamed { name }
      Text([TextSpan(world.kind, tokens: isNamed ? [.muted] : [.strong])])
    }
    VStack(alignment: .leading, spacing: 0) {
      ForEach([("Across", world.across)] + world.numbers, id: \.0) { name, value in
        Text([TextSpan("\(name) ", tokens: [.muted]), TextSpan(stringLiteral: value)])
      }
    }
    Text(world.fact)
  }
}
