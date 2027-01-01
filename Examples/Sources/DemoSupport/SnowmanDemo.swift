import Tessera
import TesseraHarness

/// `snowman`: a snowman, dressed from menus.
///
/// Each menu of the bar changes one side of him, and the button on his sign gives him a name.
/// Rows with a key work with every menu closed too, and Roll another and Summer say why they
/// have to wait.
///
/// The head shows the settings: `b` is the look of the bar, `r` the rows of the names, `a` the
/// side their menu lines up with, and `c` the caret of its button.
final class SnowmanDemo: Demo {
  private enum Bar: String, CaseIterable { case strip, pill }
  private enum Names: String, CaseIterable { case roomy, dense }
  private enum Align: String, CaseIterable { case start, end }
  private enum Caret: String, CaseIterable { case shown, hidden }

  private enum Motion { case melt, roll, wave }

  /// What a person can change, all of which `=` puts back.
  private struct Setup {
    var bar = Bar.strip
    var names = Names.roomy
    var align = Align.start
    var caret = Caret.shown
    var snowman = Snowman()
    var weather = Weather()
    var motion: Motion?
    var dice: Dice
  }

  static let name = "snowman"
  static let summary = "Dress a snowman from menus"
  static let views = ["MenuBar", "Menu", "ZStack"]
  static let sources = [
    "DemoSupport/Aquarium.swift", "DemoSupport/Snowman.swift",
    "DemoSupport/SnowmanDemo.swift",
    "DemoSupport/Globe.swift",
  ]
  static let minimum = TerminalSize(columns: 40, rows: 12)
  static let viewports: [Viewport] = [.desktop, .mobileScreen]
  /// The same snow and the same surprises each time, for pictures and checks.
  static let fixtures = [DemoFixture("snowman/7") { SnowmanDemo(seed: 7) }]

  /// How long the snow takes to fall by a row.
  private static let beat = Duration.milliseconds(200)

  private let seed: UInt64
  private var setup: Setup
  private var size = TerminalSize(columns: 80, rows: 24)
  /// Another clock for each move he makes, so it starts at once.
  private var moves = 0
  private(set) var isFinished = false
  private var snowman: Snowman { setup.snowman }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ViewThatFits(in: .horizontal) {
        settings(.choices)
        settings(.current)
        settings(.short)
      }
      MenuBar([
        MenuBarMenu("Snowman", items: actions),
        MenuBarMenu("Wear", items: clothes.map { $0.disabled(snowman.isMelted) }),
        MenuBarMenu("Face", items: face.map { $0.disabled(snowman.isMelted) }),
        MenuBarMenu("Sky", items: sky),
      ])
      .icon(.sparkle)
      .menuBarStyle(setup.bar == .pill ? .pill : .strip)
      ZStack(alignment: .topLeading) {
        garden
        HStack(spacing: 0) {
          Text(snowman.isMelted ? " I was " : " I am ")
          Menu(snowman.name, items: names)
            .keyboardShortcut("n")
            .align(setup.align == .end ? .end : .start)
            .caret(setup.caret == .shown)
            .menuStyle(setup.names == .dense ? .dense : .automatic)
        }
        .padding(
          EdgeInsets(top: 0, leading: size.columns < 64 ? 0 : 20, bottom: 0, trailing: 0))
      }
      KeyLegend()
    }
    .keyBinding("=", label: "reset", priority: 510) {
      self.setup = Setup(dice: Dice(seed: self.seed))
    }
    .keyBinding("q", label: "quit", priority: 520) { self.isFinished = true }
  }

  /// The garden asks for a beat only while snow falls or he moves.
  private var garden: some View {
    let rows = max(size.rows - (setup.bar == .pill ? 5 : 4), 1)
    let (motion, isSnowing) = (setup.motion, setup.weather.isSnowing)
    return TimelineView(.none) { [self] start in
      TimelineView(
        isSnowing
          ? .every(Self.beat)
          : motion == nil ? .none : .every(Self.beat, until: start.appeared + .seconds(2))
      ) { [self] context in
        let step = Int((context.now - start.appeared) / Self.beat)
        let done = min(Double(step) / 8, 1)
        Garden(
          snowman: snowman, weather: setup.weather, seed: seed,
          size: TerminalSize(columns: size.columns, rows: rows),
          fallenRows: isSnowing ? Int(context.now / Self.beat) : 0,
          sunk: snowman.isMelted ? done : motion == .roll ? 1 - done : 0,
          isWaving: motion == .wave && step < 8 && step % 4 < 2)
      }
    }
    .id(moves)
  }

  private var actions: [MenuItem] {
    let another = MenuItem("Roll another", icon: .plus) {
      self.setup.snowman = self.snowman.another(using: &self.setup.dice)
      self.setup.weather.isSummer = false
      self.move(.roll)
    }
    .keyboardShortcut("ctrl", "r")
    return [
      MenuItem("Wave", icon: .wave) { self.move(.wave) }
        .keyboardShortcut("w").keyLegend("wave").disabled(snowman.isMelted),
      MenuItem("Melt", icon: .flame) { self.move(.melt) }
        .keyboardShortcut("m").destructive().disabled(snowman.isMelted),
      snowman.isMelted
        ? another : another.disabled(reason: "\(snowman.name) still stands"),
    ]
  }

  private var clothes: [MenuItem] {
    [
      check("Scarf", \.snowman.hasScarf).keyboardShortcut("s").keyLegend("dress"),
      check("Gloves", \.snowman.hasGloves).keyboardShortcut("g").keyLegend("dress"),
      check("Broom", \.snowman.hasBroom),
      .separator,
      MenuItem("Hat").submenu([
        choice("Top hat", \.hat, .top).keyboardShortcut("h"),
        choice("Crown", \.hat, .crown), choice("No hat", \.hat, .none),
        .separator,
        MenuItem("Woolly").submenu([
          choice("Red", \.hat, .red), choice("Blue", \.hat, .blue),
          choice("Striped", \.hat, .striped),
        ]),
      ]),
    ]
  }

  private var face: [MenuItem] {
    [
      .header("Nose"),
      choice("Carrot", \.hasCarrot, true), choice("Coal", \.hasCarrot, false),
      .header("Mouth"),
      choice("Smile", \.isGrumpy, false), choice("Grumpy", \.isGrumpy, true),
    ]
  }

  private var sky: [MenuItem] {
    let summer = check("Summer", \.weather.isSummer, icon: .sun)
    return [
      check("Snowfall", \.weather.hasSnowfall)
        .keyboardShortcut("f").keyLegend("snow").disabled(setup.weather.isSummer),
      check("Dusk", \.weather.isDusk, icon: .moon).keyboardShortcut("d"),
      .separator,
      snowman.isMelted
        ? summer : summer.disabled(reason: "Not while \(snowman.name) is here"),
    ]
  }

  private var names: [MenuItem] {
    let rows = Snowman.names.map { name, note in
      note.map { choice(name, \.name, name).detail($0) } ?? .header(name)
    }
    let surprise = MenuItem("Surprise me", icon: .sparkle) {
      self.setup.snowman = self.snowman.another(using: &self.setup.dice)
    }
    return rows + [.separator, surprise.disabled(snowman.isMelted)]
  }

  init(seed: UInt64) {
    self.seed = seed
    setup = Setup(dice: Dice(seed: seed))
  }

  convenience init() { self.init(seed: .random(in: 0...UInt64.max)) }

  /// A row that turns `path` on and off.
  private func check(
    _ label: String, _ path: WritableKeyPath<Setup, Bool>, icon: IconName? = nil
  ) -> MenuItem {
    MenuItem(label, icon: icon) { self.setup[keyPath: path].toggle() }
      .checked(setup[keyPath: path])
  }

  /// A row that makes `path` of the snowman `value`.
  private func choice<Value: Equatable>(
    _ label: String, _ path: WritableKeyPath<Snowman, Value>, _ value: Value
  ) -> MenuItem {
    MenuItem(label) { self.setup.snowman[keyPath: path] = value }
      .radio().checked(snowman[keyPath: path] == value)
  }

  private func settings(_ form: DemoSettingForm) -> some View {
    HStack(spacing: 2) {
      DemoSetting("Bar", key: "b", choice: setup.bar, form: form)
      DemoSetting("Names", key: "r", choice: setup.names, form: form)
      DemoSetting("Align", key: "a", choice: setup.align, form: form)
      DemoSetting("Caret", key: "c", choice: setup.caret, form: form)
    }
  }

  /// The head shows the keys of the settings, so they are read here: a key binding would list
  /// them in the legend again.
  func apply(_ event: InputEvent) {
    if case .resize(let size) = event { self.size = size }
    guard case .key(let key) = event, key.kind != .release, key.modifiers.isEmpty else {
      return
    }
    switch key.code {
    case .character("b"): setup.bar = setup.bar.next
    case .character("r"): setup.names = setup.names.next
    case .character("a"): setup.align = setup.align.next
    case .character("c"): setup.caret = setup.caret.next
    default: break
    }
  }

  private func move(_ motion: Motion) {
    setup.motion = motion
    setup.snowman.isMelted = motion == .melt
    moves += 1
  }
}
