import Tessera
import TesseraHarness

/// `bakery`: a bakery before opening, where five batches bake and the shop window waits for them.
///
/// Each batch has a bar at its own pace, and its piece of the window is a skeleton of the shape
/// it will take until the batch is out. The dough for tomorrow has no known end, so it turns a
/// spinner; a timer counts how long the oven has been on, and a rate says how fast the bread
/// comes out. The sign shimmers.
///
/// Every setting is a button that shows its key: `s` takes the next spinner, `k` the next
/// skeleton style, `g` the next shimmer, `m` turns motion off and on, `f` reads the times the
/// other way, `v` changes the pace, `space` pauses the oven and `r` bakes it all again. Where the
/// window has room for one piece only, `w` shows the next. `=` puts everything back, and `q`
/// quits.
final class BakeryDemo: Demo {
  private enum Spun: String, CaseIterable { case braille, dots, orbit, starburst }
  private enum Bones: String, CaseIterable { case shimmer, pulse, wire }
  private enum Glint: String, CaseIterable { case classic, kitt }
  private enum Motion: String, CaseIterable { case on, off }
  private enum Clock: String, CaseIterable { case short, clock }
  private enum Speed: String, CaseIterable {
    case one = "1x"
    case two = "2x"
    case four = "4x"

    var pace: Int {
      switch self {
      case .one: 1
      case .two: 2
      case .four: 4
      }
    }
  }

  /// What a person can set, all of which `=` puts back.
  private struct Setup {
    var spinner = Spun.braille
    var skeletons = Bones.shimmer
    var shimmer = Glint.classic
    var motion = Motion.on
    var clock = Clock.short
    var speed = Speed.one
    var isPaused = false
    var piece = Batch.Piece.block
  }

  /// The oven, counted from the last time its pace changed.
  private struct Oven {
    /// The work done by then, in time at the usual pace.
    var work = BakeryDemo.headStart
    /// How long the oven had been on by then.
    var lit = BakeryDemo.headStart
    var mark = Duration.zero
    /// The pace since then; zero while it is off.
    var pace = 1

    func work(at now: Duration) -> Duration { work + (now - mark) * pace }
    func lit(at now: Duration) -> Duration { pace == 0 ? lit : lit + (now - mark) }
  }

  static let name = "bakery"
  static let summary = "A bakery waiting for its first loaves"
  static let views = ["ProgressView", "Elapsed", "Rate", "Skeleton", "Shimmer"]
  static let sources = ["DemoSupport/Bakery.swift", "DemoSupport/BakeryDemo.swift"]
  static let minimum = TerminalSize(columns: 40, rows: 12)
  static let viewports: [Viewport] = [.desktop, .mobileScreen]
  static let fixtures: [DemoFixture<BakeryDemo>] = []

  /// The demo opens a little after the oven was lit, so the first batch is out already.
  private static let headStart = Duration.seconds(66)
  private static let longest = Batch.all.map(\.time).max() ?? .zero
  private static let loaves = Batch.all.reduce(0) { $0 + $1.count }

  private var setup = Setup()
  private var oven = Oven()
  /// The work to start again from at the next drawing, which knows the time.
  private var restartFrom: Duration?
  /// Another for each new bake, so the oven's timer counts from its start.
  private var run = 0
  private var size = TerminalSize(columns: 80, rows: 24)
  private var quitRequested = false

  var isFinished: Bool { quitRequested }

  /// Whether the whole window fits beside the oven.
  private var isWide: Bool { size.columns >= 80 && size.rows >= 23 }
  private var isSideBySide: Bool { !isWide && size.columns >= 70 }
  private var ovenWidth: Int { min(56, size.columns - 42) }
  /// Where buttons have room to say what they are set to.
  private var isRoomy: Bool { size.columns >= 60 }

  // MARK: Body

  var body: some View {
    VStack(spacing: 0) {
      if size.rows >= 32 { Spacer() }
      sign
      if size.rows >= 30 { Text("") }
      shop
      if size.rows >= 23 { Text("") }
      controls
      if size.rows >= 32 { Spacer() }
      KeyLegend()
    }
    .spinnerStyle(spinnerStyle)
    .skeletonStyle(skeletonStyle)
    .shimmerStyle(setup.shimmer == .classic ? .classic : .kitt)
    .reducesMotion(setup.motion == .off)
    .keyBinding("=", label: "reset", priority: 510) { self.reset() }
    .keyBinding("q", label: "quit", priority: 560) { self.quitRequested = true }
  }

  private var controls: some View {
    HStack(spacing: size.rows >= 30 ? 2 : 1) {
      control("Spinner", setup.spinner.rawValue, key: "s") {
        self.setup.spinner = self.setup.spinner.next
      }
      control(isRoomy ? "Skeleton" : "Bones", setup.skeletons.rawValue, key: "k") {
        self.setup.skeletons = self.setup.skeletons.next
      }
      control("Shimmer", setup.shimmer.rawValue, key: "g") {
        self.setup.shimmer = self.setup.shimmer.next
      }
      control("Motion", setup.motion.rawValue, key: "m") {
        self.setup.motion = self.setup.motion.next
      }
      control("Times", setup.clock.rawValue, key: "f") {
        self.setup.clock = self.setup.clock.next
      }
      control("Speed", setup.speed.rawValue, key: "v") {
        self.setup.speed = self.setup.speed.next
      }
      if !isWide {
        control("Show", setup.piece.rawValue, key: "w") {
          self.setup.piece = self.setup.piece.next
        }
      }
      Button(setup.isPaused ? "Resume" : "Pause") { self.setup.isPaused.toggle() }
        .keyboardShortcut("space")
      Button(isRoomy ? "Bake again" : "Again") { self.restartFrom = .zero }
        .keyboardShortcut("r")
    }
    .wrap()
    .frame(width: isWide ? ovenWidth + 42 : nil)
    .frame(maxWidth: .infinity, alignment: .center)
  }

  /// The shop's name, over the scallops of its awning.
  private var sign: some View {
    let awning = (isWide ? ovenWidth + 42 : size.columns) / 2
    return VStack(alignment: .center, spacing: 0) {
      Shimmer([
        TextSpan("✦ ", ascii: "* "),
        "THE EARLY CRUMB",
        TextSpan(" · ", ascii: " - "),
        "open at seven",
        TextSpan(" ✦", ascii: " *"),
      ])
      if size.rows >= 23 {
        Text([
          TextSpan(
            String(repeating: "╲╱", count: awning),
            ascii: String(repeating: "\\/", count: awning),
            tokens: [.warning])
        ])
      }
    }
    .frame(maxWidth: .infinity, alignment: .center)
  }

  /// The oven and the window, which follow the oven's work.
  private var shop: some View {
    // A change of pace, and a new bake, are taken up here, where the time is known.
    TimelineView(.none) { [self] start in
      // A timeline has no other place for a statement.
      // swiftlint:disable:next redundant_discardable_let
      let _ = advance(to: start.now)
      let left = Self.longest - oven.work(at: start.now)
      let isBaking = oven.pace > 0 && left > .zero && setup.motion == .on
      TimelineView(
        isBaking ? .every(.seconds(1), until: start.now + left / oven.pace) : .none
      ) { [self] context in
        floor(work: oven.work(at: context.now))
      }
    }
  }

  private var ovenHeading: some View {
    HStack(spacing: 1) {
      Text([
        TextSpan("Oven ", tokens: [.strong]),
        TextSpan(setup.isPaused ? "off" : "on", tokens: [.muted]),
      ])
      Spacer()
      timer
    }
  }

  private var format: ElapsedFormat { setup.clock == .short ? .short : .clock }

  /// How long the oven has been on.
  private var timer: some View {
    let running =
      setup.isPaused ? Elapsed(stopped: oven.lit) : Elapsed(oven.lit)
    return running.format(format).id(run)
  }

  /// Dough rests until it is ready, which nobody knows ahead.
  private var dough: some View {
    ProgressView("Tomorrow's dough is resting")
  }

  private var spinnerStyle: SpinnerStyle {
    switch setup.spinner {
    case .braille: .braille
    case .dots: .dots
    case .orbit: .orbit
    case .starburst: .starburst
    }
  }

  private var skeletonStyle: SkeletonStyle {
    switch setup.skeletons {
    case .shimmer: .shimmer
    case .pulse: .pulse
    case .wire: .wire
    }
  }

  init() {}

  private func control(
    _ name: String, _ value: String, key: String, action: @escaping () -> Void
  ) -> some View {
    Button(isRoomy ? "\(name) \(value)" : name, action: action).keyboardShortcut(key)
  }

  @ViewBuilder private func floor(work: Duration) -> some View {
    if isWide {
      HStack(alignment: .top, spacing: 2) {
        VStack(alignment: .leading, spacing: size.rows >= 30 ? 1 : 0) {
          ovenCard(work: work)
          doughCard(work: work)
        }
        .frame(width: ovenWidth)
        window(work: work).frame(width: 40)
      }
      .frame(maxWidth: .infinity, alignment: .center)
    } else if isSideBySide {
      HStack(alignment: .top, spacing: 3) {
        ScrollView {
          VStack(alignment: .leading, spacing: 0) {
            ovenHeading
            batches(work: work)
            dough
            rate(work: work)
          }
        }
        ScrollView { spotlight(work: work) }.frame(width: 34)
      }
    } else {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          ovenHeading
          batches(work: work)
          if size.rows >= 18 { Text("") }
          spotlight(work: work)
          if size.rows >= 18 { Text("") }
          dough
          rate(work: work)
        }
      }
    }
  }

  private func ovenCard(work: Duration) -> some View {
    Card("Oven", meta: setup.isPaused ? "off" : "on") {
      batches(work: work)
      if isWide { Text("") }
      let out = Batch.all.filter { $0.time <= work }.reduce(0) { $0 + $1.count }
      ProgressView(
        "\(out) of \(Self.loaves) out", value: Double(out), total: Double(Self.loaves))
    } end: {
      timer
    }
  }

  private func batches(work: Duration) -> some View {
    VStack(alignment: .leading, spacing: isWide ? 1 : 0) {
      ForEach(Batch.all) { batch in
        let share = min(1, work / batch.time)
        let isOut = batch.time <= work
        HStack(spacing: 1) {
          ProgressView(
            batch.name + String(repeating: " ", count: 10 - batch.name.count),
            value: share
          )
          .tone(isOut ? .success : self.setup.isPaused ? .muted : .warning)
          self.progress(of: batch, share: share).frame(width: 7, alignment: .trailing)
        }
      }
    }
  }

  /// How far a batch is, or the time it took once it is out.
  @ViewBuilder private func progress(of batch: Batch, share: Double) -> some View {
    if share < 1 {
      Text("\(Int(share * 100))%")
    } else {
      Elapsed(stopped: batch.time).format(self.format).tone(.success)
    }
  }

  private func doughCard(work: Duration) -> some View {
    Card("Tomorrow", meta: "spinner \(setup.spinner.rawValue)") {
      dough
      rate(work: work)
    }
  }

  private func rate(work: Duration) -> some View {
    let perMinute = Batch.all.filter { $0.time > work }
      .reduce(0.0) { $0 + Double($1.count) * 60 / Double($1.seconds) }
    return HStack(spacing: 1) {
      Rate(work < Self.longest ? perMinute * Double(oven.pace) : nil, unit: "a minute")
      Text([TextSpan("coming out", tokens: [.muted])])
    }
  }

  private func window(work: Duration) -> some View {
    let hasRoom = size.rows >= 30
    return Card("The window", meta: work < Self.longest ? "still baking" : "all out") {
      HStack(alignment: .top, spacing: 3) {
        VStack(alignment: .leading, spacing: 1) {
          piece(.block, work: work, hasRoom: hasRoom)
          piece(.text, work: work)
        }
        .frame(width: 15, alignment: .leading)
        VStack(alignment: .leading, spacing: 1) {
          piece(.rows, work: work)
          piece(.avatar, work: work)
        }
        .frame(width: 18, alignment: .leading)
      }
      Text("")
      piece(.card, work: work)
    }
  }

  private func spotlight(work: Duration) -> some View {
    piece(setup.piece, work: work).frame(maxWidth: 34, alignment: .leading)
  }

  private func piece(
    _ piece: Batch.Piece, work: Duration, hasRoom: Bool = false
  ) -> some View {
    let isOut = Batch.all.contains { $0.piece == piece && $0.time <= work }
    return Showpiece(piece: piece, isOut: isOut, hasRoom: hasRoom)
  }

  func apply(_ event: InputEvent) {
    if case .resize(let size) = event { self.size = size }
  }

  private func reset() {
    setup = Setup()
    restartFrom = Self.headStart
  }

  /// Takes up a new bake, or a change of the oven's pace, as of `now`.
  private func advance(to now: Duration) {
    let pace = setup.isPaused ? 0 : setup.speed.pace
    if let start = restartFrom {
      oven = Oven(work: start, lit: start, mark: now, pace: pace)
      restartFrom = nil
      run += 1
    } else if pace != oven.pace {
      oven = Oven(work: oven.work(at: now), lit: oven.lit(at: now), mark: now, pace: pace)
    }
  }
}
