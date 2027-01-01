import Tessera
import TesseraHarness

/// `treehouse`: a robot named Twig builds you a treehouse. He says what he is doing in
/// messages, asks what you would like, ticks his steps off, and shows the stack trace when he
/// drops the roof.
///
/// The questions are first; ticking the slide adds one. Once they are sent the job runs by
/// itself. `x` trips Twig up whatever he is doing, and `r` has him try again, or build another
/// one at the end. A chip under a message is a reaction to press.
///
/// The head shows the settings: `m` takes the next look of the messages, `a` of the questions,
/// `s` of the steps and `t` of the stack trace. `=` starts everything over, and `q` quits.
final class TreehouseDemo: Demo {
  private enum Talk: String, CaseIterable { case plain, bubble, flat }
  private enum Asked: String, CaseIterable { case steps, list, inline }
  private enum Listed: String, CaseIterable { case list, capsule, reminder }
  private enum Traced: String, CaseIterable { case card, split, mono }

  private enum Stop: Hashable {
    case asked, steps, trace
    case line(Int)
  }

  /// What a person can set and change, all of which `=` puts back.
  private struct Setup {
    var talk = Talk.plain
    var asked = Asked.steps
    /// `nil` until someone chooses: a list where there is room for one, else a capsule.
    var listed: Listed?
    var traced = Traced.card
    var job = TreehouseJob()
    /// The call chosen in the stack trace.
    var frame: Int?
    var focus: Stop? = .asked
  }

  static let name = "treehouse"
  static let summary = "A robot builds you a treehouse"
  static let views = ["Message", "Questions", "Checklist", "Stacktrace"]

  static let sources = [
    "DemoSupport/Treehouse.swift", "DemoSupport/TreehouseDemo.swift",
    "DemoSupport/TreehousePicture.swift",
  ]

  static let minimum = TerminalSize(columns: 40, rows: 12)
  static let viewports: [Viewport] = [.desktop, .mobileScreen]
  static let fixtures: [DemoFixture<TreehouseDemo>] = []
  private static let sideColumns = TreehousePicture.size.columns

  private var setup = Setup()
  private var size = TerminalSize(columns: 80, rows: 24)
  private var quitRequested = false
  var isFinished: Bool { quitRequested }
  private var job: TreehouseJob { setup.job }

  /// Room for the steps beside the talk.
  private var isWide: Bool { size.columns >= 76 }

  /// Room for the picture under the steps, and for the stack trace across the screen.
  private var hasHeight: Bool { size.rows >= 24 }

  private var hasGap: Bool { size.rows >= 20 }

  /// Where the picture stands: beside the talk, above it on a tall narrow screen, or in the
  /// talk once the treehouse is ready, for those who have not seen it grow.
  private var isPictureAbove: Bool { !isWide && size.rows >= 36 }

  private var isPictureInTalk: Bool {
    job.isDone && hasGap && !isPictureAbove && !(isWide && hasHeight)
  }

  private var listed: Listed { setup.listed ?? (isWide ? .list : .capsule) }

  /// The cells the stack trace gets.
  private var traceColumns: Int {
    isWide && !hasHeight ? size.columns - Self.sideColumns - 2 : size.columns
  }

  /// A narrow trace has its source under the calls in either look.
  private var canSplit: Bool { traceColumns >= 60 }

  private var traced: Traced {
    setup.traced == .split && !canSplit ? .card : setup.traced
  }

  var body: some View {
    // Evaluated after each change the program makes, so a key acts at once.
    TimelineView(.none) { [self] press in
      let end = follow(from: press.now)
      let beats: TickRequirement = end.map { .every(.seconds(1), until: $0) } ?? .none
      TimelineView(beats) { [self] context in
        screen(at: context.now)
      }
    }
  }

  private var canTrip: Bool { job.mishap == nil && !job.isDone }

  @ViewBuilder private var wide: some View {
    let isTraceBelow = hasHeight && job.mishap != nil
    HStack(alignment: .top, spacing: 2) {
      if job.mishap != nil, !hasHeight { trace } else { talk }
      VStack(alignment: .leading, spacing: 0) {
        if job.mishap != nil, !hasHeight {
          steps
          talk
        } else if hasHeight, !isTraceBelow || size.rows >= 40 {
          // The picture stays where it is as phases open and fold.
          steps.frame(minHeight: size.rows > 24 ? 8 : 7, alignment: .top)
          picture
        } else {
          steps
        }
      }
      .frame(width: Self.sideColumns)
    }
    .frame(height: isTraceBelow ? size.rows - 16 : nil)
    if isTraceBelow {
      Text("")
      trace
    }
  }

  @ViewBuilder private var narrow: some View {
    if isPictureAbove {
      picture
      Text("")
    }
    if job.mishap != nil {
      talk.frame(height: max(3, size.rows - (isPictureAbove ? 29 : 14)))
      trace
    } else {
      talk
    }
    steps
  }

  private var picture: some View {
    Image(TreehousePicture.draw(job), label: job.scene)
      .frame(
        width: TreehousePicture.size.columns, height: TreehousePicture.size.rows)
  }

  private var talk: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        ForEach(job.lines) { line in
          if self.isPictureInTalk, line.id == self.job.lines.count - 1 {
            Text("")
            self.picture
          }
          self.message(line)
        }
      }
      .focusGroup()
      .messageStyle(
        setup.talk == .plain ? .automatic : setup.talk == .bubble ? .bubble : .flat
      )
      .tabStopName("talk")
      if job.step == .ask, job.mishap == nil {
        Text("")
        questions
      }
    }
    .followsEnd()
  }

  private var questions: some View {
    let plan = bind(\.job.plan)
    return Questions(step: bind(\.job.question)) {
      Question("Which way up?", selection: plan.way) {
        for way in TreehousePlan.Way.allCases {
          Text(way.rawValue).tag(way).hint(way.hint)
        }
      }
      .required()
      Question("What goes inside?", selection: plan.things) {
        for thing in TreehousePlan.Thing.allCases { Text(thing.rawValue).tag(thing) }
      }
      .description("As many as you like.")
      if job.plan.things.contains(.slide) {
        Question("Where does the slide end?", selection: plan.landing) {
          for landing in TreehousePlan.Landing.allCases {
            Text(landing.rawValue).tag(landing)
          }
        }
        .written(plan.ownLanding, prompt: "Somewhere else")
      }
      Question("What is it called?", text: plan.name, prompt: "Fort Biscuit")
    }
    .onSubmit {
      self.setup.job.start()
      self.setup.focus = .steps
    }
    .questionsStyle(
      setup.asked == .steps ? .steps : setup.asked == .list ? .list : .inline
    )
    .focused(bind(\.focus), equals: .asked)
    .tabStopName("questions")
  }

  private var steps: some View {
    Checklist(TreehouseJob.Phase.allCases, id: \.self, steps: \.steps, stepID: \.self) {
      ChecklistPhase($0.rawValue)
    } step: { [job] step in
      ChecklistItem(job.title(of: step))
        .status(job.status(of: step))
        .note(job.note(of: step))
    }
    .expanded(bind(\.job.open))
    .note("Then it is yours")
    .checklistStyle(
      listed == .list ? .list : listed == .capsule ? .capsule : .reminder
    )
    .focused(bind(\.focus), equals: .steps)
    .tabStopName("steps")
  }

  private var trace: some View {
    Stacktrace(
      job.mishap?.error, frames: job.mishap?.frames ?? [], selection: bind(\.frame)
    )
    .language("swift")
    .stacktraceStyle(traced == .card ? .frames : traced == .split ? .split : .mono)
    .focused(bind(\.focus), equals: .trace)
    .tabStopName("trace")
  }

  init() {}

  /// Plays the job up to `now`, and says when it next stops by itself.
  private func follow(from now: Duration) -> Duration? {
    play(to: now)
    guard job.isWorking else {
      return nil
    }
    return .seconds(now.components.seconds) + job.remaining
  }

  private func play(to now: Duration) {
    let wasWorking = job.isWorking
    setup.job.play(to: now)
    if wasWorking, !job.isWorking { arrive() }
  }

  /// Gives the focus to what a stop of the job is about.
  private func arrive() {
    setup.frame = nil
    setup.focus = job.mishap == nil ? .line(job.lines.count - 1) : .trace
  }

  private func screen(at now: Duration) -> some View {
    play(to: now)
    return VStack(alignment: .leading, spacing: 0) {
      ViewThatFits(in: .horizontal) {
        settings(.choices, spacing: 2)
        settings(.current, spacing: 3)
        settings(.short, spacing: 2)
      }
      if hasGap { Text("") }
      if isWide { wide } else { narrow }
      Spacer(minLength: 0)
      KeyLegend()
    }
    .syntaxHighlighter(TwigHighlighter())
    .keyBinding("x", label: "trip Twig", priority: 520, isEnabled: canTrip) {
      self.setup.job.fail()
      self.arrive()
    }
    .keyBinding(
      "r", label: job.isDone ? "build another" : "try again", priority: 548,
      isEnabled: job.isDone || job.mishap != nil
    ) { self.goOn() }
    .keyBinding("=", label: "reset", priority: 510) { self.setup = Setup() }
    .keyBinding("q", label: "quit", priority: 560) { self.quitRequested = true }
  }

  private func message(_ line: TreehouseJob.Line) -> some View {
    Message(
      line.speaker.rawValue, time: line.time,
      side: line.speaker == .you ? .trailing : .leading
    ) {
      Text(line.text)
    } avatar: {
      Avatar(line.speaker.rawValue)
        .square(line.speaker == .twig)
    }
    .reactions(
      Binding(
        get: { self.job.lines[line.id].reactions },
        set: { self.setup.job.react(to: line.id, $0) })
    )
    .pending(job.isUnread(line))
    .actions(visibility: .visible) {
      switch line.offer {
      case .again:
        Button("Try again") { self.goOn() }
        if job.step != .ask {
          Button("Leave it out") {
            self.setup.job.skip()
            self.setup.focus = .line(self.job.lines.count - 1)
          }
        }
      case .another:
        Button("Build another") { self.goOn() }
      case nil: EmptyView()
      }
    }
    .focused(bind(\.focus), equals: .line(line.id))
  }

  /// Tries again what went wrong, or starts the next treehouse.
  private func goOn() {
    if job.isDone { setup.job = TreehouseJob() } else { setup.job.tryAgain() }
    setup.focus = job.step == .ask ? .asked : .line(job.lines.count - 1)
  }

  /// The head shows the keys of the settings, so they are read here: a key binding would
  /// list them in the legend again.
  func apply(_ event: InputEvent) {
    switch event {
    case .resize(let size): self.size = size
    case .key(let key) where key.kind != .release && key.modifiers.isEmpty:
      switch key.code {
      case .character("m"): setup.talk = setup.talk.next
      case .character("a"): setup.asked = setup.asked.next
      case .character("s"): setup.listed = listed.next
      case .character("t"):
        setup.traced = traced.next
        // Skips the look that would change nothing here.
        if traced == .card, setup.traced == .split { setup.traced = .mono }
      default: break
      }
    default: break
    }
  }

  private func settings(_ form: DemoSettingForm, spacing: Int) -> some View {
    HStack(spacing: spacing) {
      DemoSetting("Talk", key: "m", choice: setup.talk, form: form)
      DemoSetting("Ask", key: "a", choice: setup.asked, form: form)
      DemoSetting("Steps", key: "s", choice: listed, form: form)
      DemoSetting("Trace", key: "t", choice: traced, form: form)
    }
  }

  private func bind<Value>(_ path: WritableKeyPath<Setup, Value>) -> Binding<Value> {
    Binding(get: { self.setup[keyPath: path] }, set: { self.setup[keyPath: path] = $0 })
  }
}
