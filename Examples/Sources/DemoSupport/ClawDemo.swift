import Tessera
import TesseraHarness

/// `claw`: a claw machine at the fair, and the windows and notices that open over it.
///
/// `h` and `l` move the claw and `g` drops it for a coin. A toy it brings up is shown on a
/// card, `p` opens the shelf of the toys won, and `c` asks whether to look for more coins.
/// Every try is told in a toast, and some toasts have a button: a toy thrown back can be
/// fetched again, and a claw that is stuck can be kicked.
///
/// The head shows the settings, which change an open window where it stands: `w` is the
/// place of the windows, `s` their size, `e` how a docked one meets its edge, `m` whether
/// the page under them is dimmed, and `t` how long the toasts stay.
final class ClawDemo: Demo {
  // The words of the settings are short enough that any choice of them fits 40 columns.
  private enum Place: String, CaseIterable { case card, left, right, bottom }
  private enum Sized: String, CaseIterable { case sm, md, lg, half, full }
  private enum Edge: String, CaseIterable { case flush, inset }
  private enum Page: String, CaseIterable { case live, dim }
  private enum Stay: String, CaseIterable { case auto, long, pin }

  /// How the claw comes up.
  private enum Catch { case empty, held, slipped, stuck }

  /// What a person can set and change, all of which `=` puts back.
  private struct Setup {
    var place = Place.card
    var sized = Sized.sm
    var edge = Edge.flush
    var page = Page.live
    var stay = Stay.auto
    var toys = Toy.all
    var slot = 0
    var coins = 2
    /// The toy on the card, by name.
    var shown: String? = Toy.all[0].name
    var isShelfOpen = false
    var isLooking = false
    var isTipping = false
    /// How the claw comes up, while it is on its way or stuck.
    var drop: Catch?

    init() { toys[0].isMine = true }
  }

  static let name = "claw"
  static let summary = "Win toys from a claw machine"
  static let views = ["Overlay", "Confirm", "Toasts"]
  static let sources = [
    "DemoSupport/Aquarium.swift", "DemoSupport/Claw.swift", "DemoSupport/ClawDemo.swift",
    "DemoSupport/Globe.swift",
  ]
  static let minimum = TerminalSize(columns: 40, rows: 12)
  static let viewports: [Viewport] = [.desktop, .mobileScreen]
  static let fixtures: [DemoFixture<ClawDemo>] = []

  private static let beat = Duration.milliseconds(100)
  /// How long the claw takes to go down and come up.
  private static let trip = Duration.milliseconds(1_600)

  private let toasts = Toasts()
  private var setup = Setup()
  private var size = TerminalSize(columns: 80, rows: 24)
  private var hasGreeted = false
  /// Another clock for each drop, so it starts at once.
  private var drops = 0
  private(set) var isFinished = false

  private var won: [Toy] { setup.toys.filter(\.isMine) }

  private var coinsLeft: String {
    setup.coins == 1 ? "1 coin left" : "\(setup.coins) coins left"
  }

  /// Whether a size changes anything: a side sheet takes all of a narrow window.
  private var hasSizes: Bool {
    size.columns > 60 || setup.place == .card || setup.place == .bottom
  }

  // MARK: Page

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ViewThatFits(in: .horizontal) {
        settings(.choices)
        settings(.current)
        settings(.short, spacing: 1)
      }
      machine
      shelf
      card
      questions
    }
    .safeAreaInset(edge: .bottom, alignment: .leading) {
      panel
      KeyLegend()
    }
    .toasts(toasts)
    .keyBinding("=", label: "reset", priority: 510) { self.reset() }
    .keyBinding("q", label: "quit", priority: 520) { self.isFinished = true }
  }

  /// The machine asks for a beat only while the claw moves.
  private var machine: some View {
    let drop = setup.drop
    return TimelineView(.none) { [self] start in
      TimelineView(
        drop == nil ? .none : .every(Self.beat, until: start.appeared + Self.trip)
      ) { [self] context in
        let done = min((context.now - start.appeared) / Self.trip, 1)
        let isUp = done >= 0.5
        ClawMachine(
          toys: setup.toys, slot: setup.slot,
          size: TerminalSize(columns: size.columns, rows: max(size.rows - 3, 1)),
          depth: drop == nil ? 0 : !isUp ? done * 2 : drop == .stuck ? 1 : 2 - done * 2,
          isHolding: isUp && (drop == .held || drop == .slipped && done < 0.75),
          isShut: drop != nil && isUp,
          beat: drop == nil ? 0 : Int(done * 8))
      }
    }
    .id(drops)
  }

  /// The buttons of the machine, in the footer, where no toast covers them.
  private var panel: some View {
    let isBusy = setup.drop != nil
    let isNarrow = size.columns < 50
    return HStack(spacing: 1) {
      Button(icon: .arrowLeft) { self.move(-1) }
        .help("left").keyboardShortcut("h").disabled(isBusy)
      Button(icon: .arrowRight) { self.move(1) }
        .help("right").keyboardShortcut("l").disabled(isBusy)
      Button("Grab", role: .primary) { self.grab() }
        .keyboardShortcut("g").disabled(isBusy)
      Button(isNarrow ? "Won" : "Prizes") { self.setup.isShelfOpen = true }
        .keyboardShortcut("p")
      Button(
        isNarrow
          ? "$\(setup.coins)" : setup.coins == 1 ? "1 coin" : "\(setup.coins) coins"
      ) { self.setup.isLooking = true }
      .keyboardShortcut("c")
    }
  }

  // MARK: Windows

  private var side: OverlaySide? {
    switch setup.place {
    case .card: nil
    case .left: .leading
    case .right: .trailing
    case .bottom: .bottom
    }
  }

  private var windowSize: OverlaySize {
    switch setup.sized {
    case .sm: .sm
    case .md: .md
    case .lg: .lg
    case .half: .fraction(0.5)
    case .full: .full
    }
  }

  /// The toy that was caught or picked from the shelf, open while there is one.
  private var card: some View {
    let isRoomy = size.rows >= 20
    return Overlay(
      item: Binding(
        get: { self.setup.toys.first { $0.id == self.setup.shown } },
        set: { self.setup.shown = $0?.id }),
      title: { $0.name }, icon: .sparkle, meta: "a toy of your own", side: side,
      size: windowSize,
      content: { toy in
        self.keyed(
          HStack(alignment: .center, spacing: 2) {
            ToyPortrait(toy: toy, isLarge: isRoomy)
            VStack(alignment: .leading, spacing: 0) {
              Text([TextSpan("The \(toy.kind)", tokens: [.muted])])
              Text(toy.note)
            }
          })
      },
      foot: { toy in
        Button("Throw back") { self.throwBack(toy) }.keyboardShortcut("b")
        Button("Keep", role: .primary) { self.keep(toy) }.keyboardShortcut("enter")
      }
    )
    .modal(setup.page == .dim)
    .overlayStyle(setup.edge == .inset ? .inset : .edge)
  }

  private var shelf: some View {
    Overlay(
      "Prizes", isPresented: bind(\.isShelfOpen), icon: .cherry,
      meta: "\(won.count) of \(setup.toys.count)", side: side, size: windowSize
    ) {
      keyed(
        HStack(alignment: .top, spacing: 2) {
          ForEach(Array(setup.toys.enumerated()), id: \.element.id) { index, toy in
            VStack(alignment: .center, spacing: 0) {
              ToyPortrait(toy: toy, isLarge: false)
              Button(toy.isMine ? toy.name : "???") { self.setup.shown = toy.id }
                .keyboardShortcut(String(index + 1))
                .disabled(!toy.isMine)
                .buttonStyle(.plain)
            }
          }
        }
        .wrap())
    } foot: {
      Button("Tip them all back", role: .destructive) { self.setup.isTipping = true }
        .keyboardShortcut("x").disabled(won.isEmpty)
    }
    .modal(setup.page == .dim)
    .overlayStyle(setup.edge == .inset ? .inset : .edge)
  }

  @ViewBuilder private var questions: some View {
    Confirm(
      setup.coins == 0
        ? "No coins left. Look under the seats?" : "Look under the seats for coins?",
      isPresented: bind(\.isLooking), action: "Look"
    ) {
      self.setup.coins += 3
      // In place of the news that says how many were left, unless the claw is on its way.
      self.tell(
        "Found 3 coins", detail: "and half a biscuit",
        id: self.setup.drop == nil ? "claw" : "coins")
    }
    Confirm(
      "Tip \(won.count == 1 ? won[0].name : "all \(won.count) toys") back into the machine?",
      isPresented: bind(\.isTipping), action: "Tip", role: .destructive
    ) {
      for index in self.setup.toys.indices { self.setup.toys[index].isMine = false }
      self.setup.isShelfOpen = false
      self.tell("The machine is full again", tone: .info, id: "toys")
    }
  }

  init() {}

  /// The head shows the keys of the settings, so they are read here: a key binding would
  /// list them in the legend again.
  func apply(_ event: InputEvent) {
    switch event {
    case .resize(let size):
      self.size = size
      if !hasGreeted { greet() }
    case .key(let key) where key.kind != .release && key.modifiers.isEmpty:
      switch key.code {
      case .character("w"): stepPlace()
      case .character("s") where hasSizes: stepSize()
      case .character("e") where side != nil: stepEdge()
      case .character("m"): stepPage()
      case .character("t"): stepStay()
      case .left: move(-1)
      case .right: move(1)
      default: break
      }
    default: break
    }
  }

  private func settings(_ form: DemoSettingForm, spacing: Int = 2) -> some View {
    HStack(spacing: spacing) {
      DemoSetting("Window", key: "w", choice: setup.place, form: form)
      if hasSizes { DemoSetting("Size", key: "s", choice: setup.sized, form: form) }
      // Only a docked window meets an edge.
      if setup.place != .card {
        DemoSetting("Edge", key: "e", choice: setup.edge, form: form)
      }
      DemoSetting("Page", key: "m", choice: setup.page, form: form)
      DemoSetting("Toasts", key: "t", choice: setup.stay, form: form)
    }
  }

  /// The content of a window with the keys of the page, which gets none while a window
  /// dims it. The keys of the settings are in the legend then, under the dimmed head.
  private func keyed(_ content: some View) -> some View {
    let isDim = setup.page == .dim
    return
      content
      .keyBinding("w", label: "window", priority: 480, isEnabled: isDim) {
        self.stepPlace()
      }
      .keyBinding("s", label: "size", priority: 470, isEnabled: isDim && hasSizes) {
        self.stepSize()
      }
      .keyBinding("e", label: "edge", priority: 460, isEnabled: isDim && side != nil) {
        self.stepEdge()
      }
      .keyBinding("m", label: "page", priority: 490, isEnabled: isDim) { self.stepPage() }
      .keyBinding("t", label: "toasts", priority: 450, isEnabled: isDim) {
        self.stepStay()
      }
      .keyBinding("=", label: "reset", priority: 510) { self.reset() }
      .keyBinding("q", label: "quit", priority: 520) { self.isFinished = true }
  }

  private func bind(_ path: WritableKeyPath<Setup, Bool>) -> Binding<Bool> {
    Binding(get: { self.setup[keyPath: path] }, set: { self.setup[keyPath: path] = $0 })
  }

  private func index(of toy: Toy) -> Int? {
    setup.toys.firstIndex { $0.id == toy.id }
  }

  // MARK: Toasts

  /// Shows a toast for as long as the setting says. One about the same thing as an older
  /// toast takes its place.
  private func tell(
    _ text: String, detail: String? = nil, tone: Tone = .success, id: Toasts.ID,
    action: (() -> Button)? = nil, onDismiss: ((Toasts.Reason) -> Void)? = nil
  ) {
    switch setup.stay {
    case .auto:
      toasts.show(
        text, detail: detail, tone: tone, id: id, action: action, onDismiss: onDismiss)
    case .long, .pin:
      toasts.show(
        text, detail: detail, tone: tone, id: id,
        duration: setup.stay == .long ? .seconds(30) : nil, action: action,
        onDismiss: onDismiss)
    }
  }

  /// Tells of the toy on the card, where there is room for both.
  private func greet() {
    hasGreeted = true
    if size.rows >= 16 { tellCaught() }
  }

  private func tellCaught() {
    tell("Got one!", detail: coinsLeft, id: "claw")
  }

  // MARK: Changes

  private func stepPage() { setup.page = setup.page.next }

  private func stepPlace() { setup.place = setup.place.next }

  private func stepSize() { setup.sized = setup.sized.next }

  private func stepEdge() { setup.edge = setup.edge.next }

  private func stepStay() { setup.stay = setup.stay.next }

  private func reset() {
    setup = Setup()
    drops += 1
    toasts.closeAll()
    greet()
  }

  private func move(_ step: Int) {
    guard setup.drop == nil else {
      return
    }
    let count = setup.toys.count
    setup.slot = (setup.slot + step + count) % count
  }

  /// Drops the claw for a coin. The toast that says so ends as the claw is up again, or
  /// when it is pressed, which saves the wait.
  private func grab() {
    guard setup.coins > 0 else {
      setup.isLooking = true
      return
    }
    let toy = setup.toys[setup.slot]
    setup.coins -= 1
    setup.toys[setup.slot].tries += 1
    setup.drop =
      toy.isMine
      ? .empty
      : toy.tries > 0 || toy.grip == .easy
        ? .held : toy.grip == .slips ? .slipped : .stuck
    drops += 1
    // A low window has room for one toast, and this one has to be seen to end.
    if size.rows < 20 { toasts.closeAll() }
    toasts.show(
      "Down it goes…", tone: .info, id: "claw", duration: Self.trip, action: nil
    ) { _ in self.land() }
  }

  private func land() {
    guard let drop = setup.drop else {
      return
    }
    let toy = setup.toys[setup.slot]
    if drop != .stuck { setup.drop = nil }
    switch drop {
    case .held: win(toy)
    case .slipped: tell(toy.excuse, detail: coinsLeft, tone: .warning, id: "claw")
    case .empty: tell("Nothing but fluff", detail: coinsLeft, tone: .error, id: "claw")
    case .stuck:
      tell(
        toy.excuse, tone: .error, id: "claw",
        action: { Button("Kick it") {}.keyboardShortcut("k") },
        onDismiss: { reason in
          guard self.setup.drop == .stuck else {
            return
          }
          self.setup.drop = nil
          if reason == .action { self.win(toy) }
        })
    }
  }

  private func win(_ toy: Toy) {
    set(toy, isMine: true)
    setup.shown = toy.id
    tellCaught()
  }

  private func keep(_ toy: Toy) {
    setup.shown = nil
    tell("\(toy.name) moved in", detail: "\(won.count) on the shelf", id: "toys")
  }

  private func throwBack(_ toy: Toy) {
    setup.shown = nil
    set(toy, isMine: false)
    tell("\(toy.name) is back in the machine", tone: .info, id: "toys") {
      Button("Undo") { self.set(toy, isMine: true) }.keyboardShortcut("u")
    }
  }

  private func set(_ toy: Toy, isMine: Bool) {
    guard let index = index(of: toy) else {
      return
    }
    setup.toys[index].isMine = isMine
  }
}
