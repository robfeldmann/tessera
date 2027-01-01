import Tessera
import TesseraHarness

/// `dive`: the sea from the waves to its deepest floor, on one tall page. To scroll the page is
/// to dive: a small boat goes down with it past the things that are at each depth, and the head
/// shows how deep it is and in which zone.
///
/// `space` or the button lets the boat sink on its own, `t` or the button on the sea floor
/// takes it to the top, and a zone is a press or `[` and `]` away. The whale is longer than the screen: Left and Right, or a sideways turn of the wheel
/// over it, go along it. Under the page the log gains a line for each thing passed. It follows
/// its last line until it is scrolled up, with `u` or the wheel, and then counts what is new.
///
/// The head shows the settings: `b` takes the next look of every scroll bar, `e` of the edges
/// past which there is more, `f` whether the log follows, `p` where the log has its bar, and
/// `s` how many rows are between its lines. `=` puts everything back, and `q` quits.
final class DiveDemo: Demo {
  private enum Bar: String, CaseIterable {
    case full, thin, dots, bare, off

    var style: ScrollIndicatorStyle {
      switch self {
      case .bare: .thumbOnly
      case .dots: .dotted
      case .full, .off: .standard
      case .thin: .thin
      }
    }
  }
  private enum Edge: String, CaseIterable { case hard, fade }
  private enum Following: String, CaseIterable { case follows, stays }
  private enum Place: String, CaseIterable { case frame, inside }
  private enum Gap: String, CaseIterable {
    case none = "0"
    case one = "1"
  }

  /// A line of the log.
  private struct Line: Identifiable {
    let id: Int
    let depth: Int
    let text: String
  }

  /// What a person can change, all of which `=` puts back.
  private struct Setup {
    var bar = Bar.full
    var edge = Edge.hard
    var following = Following.follows
    var place = Place.frame
    var gap = Gap.none
    /// How far down the page is.
    var row = 0
    /// How far the whale is scrolled along, and the log down.
    var whale = TerminalPosition(column: 0, row: 0)
    var logRow = 0
    var isSinking = false
    /// When the boat began to sink, `nil` until the page is drawn, and how far down the
    /// page was then.
    var sinkStart: Duration?
    var sinkRow = 0
    /// How deep the boat was before the page got another size, until it moves again: a page
    /// has few rows for its depths, so the depth of a row is not where the boat came from.
    var depthBeforeResize: Int?
    var log = [
      "Batteries full", "Lamp works", "Sandwiches on board", "Hatch closed", "Cast off",
    ]
    .enumerated().map { Line(id: $0, depth: 0, text: $1) }
    /// How many of the marks of the page this dive has reached.
    var reached = 1
  }

  static let name = "dive"
  static let summary = "Scroll from the waves to the floor"
  static let views = ["ScrollView", "ScrollIndicator"]
  static let sources = [
    "DemoSupport/Dive.swift", "DemoSupport/DiveDemo.swift", "DemoSupport/Dots.swift",
  ]
  static let minimum = TerminalSize(columns: 40, rows: 12)
  static let viewports: [Viewport] = [.desktop, .mobileScreen]
  static let fixtures: [DemoFixture<DiveDemo>] = [
    DemoFixture("dive/long-log") { DiveDemo(earlierLines: 1_000) }
  ]

  /// How long the boat takes to sink a row.
  private static let beat = Duration.milliseconds(250)
  /// The columns on the left that the boat has to itself.
  private static let lane = 14

  private static var emptyGeometry: ScrollGeometry {
    ScrollGeometry(
      contentOffset: TerminalPosition(column: 0, row: 0),
      contentSize: TerminalSize(columns: 0, rows: 0),
      containerSize: TerminalSize(columns: 0, rows: 0))
  }

  private var setup = Setup()
  private var size = TerminalSize(columns: 80, rows: 24)
  private var sea = emptyGeometry
  private var logSize = emptyGeometry
  private var chart = DiveChart(isNarrow: false, whale: Whale(rows: 10))
  private var quitRequested = false

  var isFinished: Bool { quitRequested }

  /// The row of the page the boat is at.
  private var boat: Int { chart.boat(at: setup.row, of: sea.maximumOffset.row) }
  private var depth: Int { chart.depth(at: boat) }
  private var zone: Zone { Zone.allCases.last { $0.top <= depth } ?? .sunlight }
  /// Whether the page is at its end, which one that is all in sight always is.
  private var isAtFloor: Bool {
    sea.contentSize.rows > 0 && setup.row == sea.maximumOffset.row
  }
  private var isNarrow: Bool { size.columns < 70 }
  /// Whether there is room for all the zones to press.
  private var hasZones: Bool { !isNarrow || size.rows >= 20 }
  private var isBesideLog: Bool { size.columns >= 100 && size.rows < 20 }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      settings
      head
      if isBesideLog {
        HStack(spacing: 1) {
          page
          log.frame(width: 38)
        }
      } else {
        page
        log.frame(
          height: size.rows >= 30 ? 9 : size.rows >= 24 ? 6 : size.rows >= 20 ? 5 : 4)
      }
      KeyLegend()
    }
    .scrollIndicatorStyle(setup.bar.style)
    .scrollIndicators(setup.bar == .off ? .hidden : .automatic)
    .scrollViewStyle(setup.edge == .fade ? .fade : .bar)
    // Below the standard, so a narrow legend keeps the keys that scroll the longest.
    .keyBinding("[", label: "zone", priority: 480) { self.go(by: -1) }
    .keyBinding("]", label: "zone", priority: 480) { self.go(by: 1) }
    .keyBinding(
      "u", label: "log", priority: 470, isEnabled: logSize.contentOffset.row > 0
    ) {
      self.scrollLog(by: -1)
    }
    .keyBinding(
      "d", label: "log", priority: 470,
      isEnabled: logSize.contentOffset.row < logSize.maximumOffset.row
    ) {
      self.scrollLog(by: 1)
    }
    .keyBinding("=", label: "reset", priority: 460) { self.reset() }
    .keyBinding("q", label: "quit", priority: 490) { self.quitRequested = true }
  }

  /// How deep the boat is, the zones to go to, and the button that lets it sink. A narrow
  /// screen has the zones on a row of their own, and a low one names only the present zone.
  @ViewBuilder private var head: some View {
    HStack(spacing: 1) {
      Text([TextSpan(meters(depth), tokens: [.strong])])
        .lineLimit(1).frame(width: 8, alignment: .trailing)
      if !isNarrow {
        zones
      } else if !hasZones {
        Text(zone.rawValue)
      }
      Spacer()
      Button(setup.isSinking ? "Stop" : "Sink", role: .primary) { self.toggleSinking() }
        .keyboardShortcut("space")
        .disabled(isAtFloor)
    }
    if isNarrow, hasZones {
      zones
    }
  }

  private var zones: some View {
    TabBar(selection: Binding(get: { self.zone }, set: { self.go(to: $0) })) {
      for zone in Zone.allCases {
        Text(zone.rawValue).tag(zone)
      }
    }
    .keys(.none)
    .tabBarStyle(.filled)
  }

  private var page: some View {
    TimelineView(setup.isSinking ? .every(Self.beat) : .none) { [self] context in
      ScrollView(
        offset: Binding(
          get: { TerminalPosition(column: 0, row: self.row(at: context.now)) },
          set: { self.scroll(to: $0.row) })
      ) {
        ForEach(chart.blocks) { self.block($0) }
      }
      .noun("sight")
      .id("sea")
      .onScrollGeometryChange(for: ScrollGeometry.self, of: \.self) { old, new in
        self.lookAround(old, new)
      }
    }
  }

  private var log: some View {
    Box(title: "Dive log") {
      ScrollView(
        offset: Binding(
          get: { TerminalPosition(column: 0, row: self.setup.logRow) },
          set: { self.setup.logRow = $0.row }),
        spacing: setup.gap == .none ? 0 : 1
      ) {
        ForEach(setup.log) { line in
          Text([
            TextSpan(self.padded(meters(line.depth)), tokens: [.muted]),
            TextSpan("  \(line.text)"),
          ])
          .lineLimit(1)
        }
      }
      .followsEnd(
        Binding(
          get: { self.setup.following == .follows },
          set: { self.setup.following = $0 ? .follows : .stays })
      )
      .noun("line")
      .id("log")
      .onScrollGeometryChange(for: ScrollGeometry.self, of: \.self) { _, new in
        self.logSize = new
        self.setup.logRow = new.contentOffset.row
      }
    }
    .scrollIndicatorPlacement(setup.place == .frame ? .border : .reserved)
  }

  /// Every choice of every setting, on more rows than one where the screen is high enough.
  @ViewBuilder private var settings: some View {
    if size.rows >= 20 {
      settings(.choices, wraps: true)
    } else {
      ViewThatFits(in: .horizontal) {
        settings(.choices)
        settings(.current)
        settings(.short)
      }
    }
  }

  init() {}

  /// A dive whose log has `earlierLines` lines before the first of this one.
  private init(earlierLines: Int) {
    let earlier = (0..<earlierLines).map {
      Line(id: $0, depth: 0, text: "Waited for calm water, day \($0 + 1)")
    }
    setup.log =
      earlier
      + setup.log.map {
        Line(id: earlierLines + $0.id, depth: $0.depth, text: $0.text)
      }
  }

  @ViewBuilder private func block(_ block: DiveChart.Block) -> some View {
    // The first layout is what tells how wide the page is.
    let columns =
      sea.containerSize.columns > 0 ? sea.containerSize.columns : size.columns - 1
    let picture = picture(of: block, columns: columns).equatable()
    switch block.content {
    case .sight, .surface: picture
    case .floor:
      picture.overlay {
        // Its key works from any depth, though the button is far out of sight.
        Button("To the top") { self.scroll(to: 0) }
          .keyboardShortcut("t")
          .disabled(setup.row == 0)
          .padding(EdgeInsets(top: 5, leading: Self.lane, bottom: 0, trailing: 0))
      }
    case .whale:
      picture.overlay {
        whale(under: block.top + block.head + 2, columns: columns - Self.lane)
          .padding(
            EdgeInsets(top: block.head + 2, leading: Self.lane, bottom: 0, trailing: 0))
      }
    }
  }

  private func picture(of block: DiveChart.Block, columns: Int) -> DivePicture {
    // Farther than this the lamp of the boat lights nothing of the block.
    let isNear = (block.top - 9...block.top + block.rows + 8).contains(boat)
    var picture = DivePicture(
      chart: chart, top: block.top,
      size: TerminalSize(columns: columns, rows: block.rows), boat: isNear ? boat : nil)
    func write(
      _ text: String, _ row: Int, column: Int = DiveDemo.lane, isStrong: Bool = false
    ) {
      picture.words.append(
        Words(
          text: text, place: TerminalPosition(column: column, row: row),
          isStrong: isStrong))
    }
    if let zone = block.zone {
      write("-- \(zone.rawValue) zone --", 0, isStrong: true)
      if !chart.isNarrow {
        write(zone.light, 0, column: Self.lane + zone.rawValue.count + 13)
      }
    }
    switch block.content {
    case .floor:
      picture.sand = 1
      write("\(meters(DiveChart.floorDepth))  Challenger Deep", 0, isStrong: true)
      let fact = "The deepest place there is. Two people came here first, in 1960."
      for (row, line) in zip(1..., Words.lines(fact, width: min(columns - Self.lane, 40)))
      {
        write(line, row)
      }
    case .sight(let sight):
      let (art, words, width) = spots(of: sight, columns: columns)
      picture.art = sight.art
      picture.place = TerminalPosition(column: art, row: block.head)
      let title =
        chart.isNarrow
        ? [meters(sight.depth), sight.name] : ["\(meters(sight.depth))  \(sight.name)"]
      let top = block.head + (chart.isNarrow ? sight.artRows : 0)
      for (row, line) in zip(top..., title) {
        write(line, row, column: words, isStrong: true)
      }
      for (row, line) in zip(
        (top + title.count)..., Words.lines(sight.fact, width: width))
      {
        write(line, row, column: words)
      }
    case .surface:
      picture.art = ["..yyyy..", ".yyyyyy.", ".yyyyyy.", "..yyyy.."]
      picture.place = TerminalPosition(column: columns - 14, row: 0)
      write(String(repeating: "~~ ~ ~~~ ~~ ~ ", count: columns / 14), DiveChart.surface)
      write("Scroll down to dive", 3, isStrong: true)
      write(
        chart.isNarrow
          ? "Arrows, wheel or space"
          : "with the arrow keys, the wheel, or space to sink.", 4)
    case .whale:
      write("\(meters(DiveChart.whaleDepth))  Blue whale", 1, isStrong: true)
      write(
        chart.isNarrow
          ? "Left, Right: go along it"
          : "Go along it with Left and Right, or with the wheel sideways.", 2)
    }
    return picture
  }

  /// The columns a picture and its words begin at, and how wide the words may be.
  private func spots(of sight: Sight, columns: Int) -> (art: Int, words: Int, width: Int)
  {
    if chart.isNarrow {
      return (Self.lane, Self.lane, max(columns - Self.lane, 1))
    }
    let width = min(columns - Self.lane - sight.artColumns - 5, 38)
    let spare = columns - Self.lane - sight.artColumns - 5 - width
    // The pictures take turns on the left and on the right.
    let index = Sight.all.firstIndex { $0.id == sight.id } ?? 0
    return index.isMultiple(of: 2)
      ? (Self.lane + spare / 4, Self.lane + spare / 4 + sight.artColumns + 3, width)
      : (
        columns - sight.artColumns - 2 - spare / 4,
        columns - sight.artColumns - 5 - width - spare / 4, width
      )
  }

  /// The whale in a scroll view of its own, which goes sideways.
  private func whale(under top: Int, columns: Int) -> some View {
    let whale = chart.whale
    let length = max(whale.columns + 10, columns * 5 / 4)
    return ScrollView(.horizontal, offset: bind(\.whale)) {
      DivePicture(
        chart: chart, top: top, size: TerminalSize(columns: length, rows: whale.rows + 2),
        art: whale.art, place: TerminalPosition(column: 0, row: 1),
        words: Whale.parts.map { part in
          Words(
            text: part.text,
            place: TerminalPosition(
              column: Int(part.place * Double(whale.columns)),
              row: part.isAbove ? 0 : whale.rows + 1))
        }
      )
      .equatable()
    }
    .id("whale")
    // The scroll bar has the last row, under the picture.
    .background(DivePicture.water(at: chart.depth(at: top + whale.rows + 2)).color)
    .frame(height: whale.rows + 3)
  }

  private func padded(_ text: String) -> String {
    String(repeating: " ", count: max(8 - text.count, 0)) + text
  }

  /// The log stays at its end, which it would let go of if it were sent to its first line.
  private func reset() {
    setup = Setup()
    setup.logRow = logSize.contentOffset.row
  }

  private func scrollLog(by rows: Int) {
    let row = logSize.contentOffset.row + rows
    setup.following = row >= logSize.maximumOffset.row ? .follows : .stays
    setup.logRow = row
  }

  /// How far down the page is at `now`: a row further on each beat while the boat sinks.
  private func row(at now: Duration) -> Int {
    guard setup.isSinking else {
      return setup.row
    }
    let start = setup.sinkStart ?? now
    setup.sinkStart = start
    return setup.sinkRow + Int((now - start) / Self.beat)
  }

  private func toggleSinking() {
    setup.isSinking.toggle()
    setup.sinkStart = nil
    setup.sinkRow = setup.row
  }

  /// Scrolls the page, which takes the boat over from the sinking.
  private func scroll(to row: Int) {
    setup.isSinking = false
    setup.depthBeforeResize = nil
    setup.row = row
  }

  private func go(to zone: Zone) {
    scroll(to: chart.offset(of: chart.row(at: zone.top), of: sea.maximumOffset.row))
  }

  private func go(by steps: Int) {
    let zones = Zone.allCases
    let index = (zones.firstIndex(of: zone) ?? 0) + steps
    go(to: zones[(index + zones.count) % zones.count])
  }

  /// Takes in where the page is and how large it is, and writes the log.
  private func lookAround(_ old: ScrollGeometry, _ new: ScrollGeometry) {
    // A page of another size is laid out anew, with the boat as deep as before.
    let whale = Whale(rows: min(max(new.containerSize.rows - 6, 5), 10))
    let chart = DiveChart(isNarrow: new.containerSize.columns < 74, whale: whale)
    let end = max(chart.rows - new.containerSize.rows, 0)
    if old.contentSize.rows > 0, chart != self.chart || sea.maximumOffset.row != end {
      let depth = setup.depthBeforeResize ?? self.depth
      setup.depthBeforeResize = depth
      self.chart = chart
      setup.row = chart.offset(of: chart.row(at: depth), of: end)
      // A boat that sinks goes on from its row of the new page.
      setup.sinkRow = setup.row
      setup.sinkStart = nil
      sea = ScrollGeometry(
        contentOffset: TerminalPosition(column: 0, row: setup.row),
        contentSize: TerminalSize(columns: new.contentSize.columns, rows: chart.rows),
        containerSize: new.containerSize)
      if isAtFloor { setup.isSinking = false }
      return
    }
    sea = new
    self.chart = chart
    if setup.row != new.contentOffset.row { setup.depthBeforeResize = nil }
    setup.row = new.contentOffset.row
    if isAtFloor { setup.isSinking = false }
    if setup.row == 0, setup.reached > 1 {
      write(0, "Back in the sun")
      setup.reached = 1
    }
    while setup.reached < chart.marks.count, chart.marks[setup.reached].row <= boat {
      let mark = chart.marks[setup.reached]
      write(mark.depth, mark.note)
      setup.reached += 1
    }
  }

  private func write(_ depth: Int, _ text: String) {
    setup.log.append(Line(id: setup.log.count, depth: depth, text: text))
  }

  /// The head shows the keys of the settings, so they are read here: a key binding would list
  /// them in the legend again.
  func apply(_ event: InputEvent) {
    switch event {
    case .resize(let size):
      self.size = size
    case .key(let key) where key.kind != .release && key.modifiers.isEmpty:
      switch key.code {
      case .character("b"): setup.bar = setup.bar.next
      case .character("e"): setup.edge = setup.edge.next
      case .character("f"): setup.following = setup.following.next
      case .character("p"): setup.place = setup.place.next
      case .character("s"): setup.gap = setup.gap.next
      default: break
      }
    default: break
    }
  }

  private func bind<Value>(_ path: WritableKeyPath<Setup, Value>) -> Binding<Value> {
    Binding(get: { self.setup[keyPath: path] }, set: { self.setup[keyPath: path] = $0 })
  }

  private func settings(_ form: DemoSettingForm, wraps: Bool = false) -> some View {
    // The room between two settings is theirs, so the lines of a wrapped row touch.
    let gap = EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: form == .short ? 1 : 2)
    return HStack(spacing: 0) {
      DemoSetting("Bar", key: "b", choice: setup.bar, form: form).padding(gap)
      DemoSetting("Edge", key: "e", choice: setup.edge, form: form).padding(gap)
      DemoSetting("Log gap", key: "s", choice: setup.gap, form: form).padding(gap)
      DemoSetting("Log", key: "f", choice: setup.following, form: form).padding(gap)
      DemoSetting("Log bar", key: "p", choice: setup.place, form: form)
    }
    .wrap(wraps)
  }
}
