@_spi(Kinds) import Tessera
@_spi(Kinds) import TesseraWidgets

extension WorkPage {
  /// A release a script carries out, a step every two seconds, and the page that follows
  /// it, in one form of the kind at a time: every step, a reminder of what is left, or a
  /// capsule that opens its list.
  ///
  /// `p` holds the script and lets it go on, and `r` starts the release again once it has
  /// ended. A new release starts with the folds and the cursor of a new list.
  @MainActor
  package final class DrivenChecklist: @MainActor Application {
    private static let margins = EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 1)

    private var form = ReleaseForm.steps
    private var script = ReleaseScript()
    package private(set) var isFinished = false

    package var body: some View {
      // Evaluated after each change the program makes, so the page answers a key that holds
      // the script or starts it again at once. The script counts from the last whole beat.
      TimelineView(.none) { context in
        self.following(from: context.now)
      }
    }

    private var standing: some View {
      let (word, token): (String, SpanToken) =
        if script.isReleased {
          ("released", .success)
        } else if script.isPaused {
          ("paused", .warning)
        } else {
          ("running", .accent)
        }
      return TesseraWidgets.Text([TextSpan(word, tokens: [token])])
    }

    package init() {}

    package func apply(_ event: InputEvent) {}

    /// The page, redrawn while the script runs, from `now` on.
    private func following(from now: Duration) -> some View {
      script.advance(to: now)
      let schedule: TickRequirement =
        script.isRunning
        ? .every(
          ReleaseScript.beat, until: ReleaseScript.lastBeat(at: now) + script.remaining)
        : .none
      return TimelineView(schedule) { context in
        self.page(at: context.now)
      }
    }

    private func page(at now: Duration) -> some View {
      script.advance(to: now)
      let done = script.done
      let isReleased = script.isReleased
      return DemoFrame(
        "Release 1.4", goal: "what a script has done and what comes next",
        quit: finish
      ) {
        card(done: done)
          .keyBinding(
            "p", label: script.isPaused ? "play" : "pause", priority: 6,
            isEnabled: !isReleased
          ) {
            self.script.isPaused.toggle()
          }
          .keyBinding("r", label: "again", priority: 6, isEnabled: isReleased) {
            self.script.restart()
          }
      }
    }

    private func card(done: Int) -> some View {
      FillingCard("The script releases 1.4") {
        VStack(alignment: .leading, spacing: 0) {
          Tabs(ReleaseForm.all.map(\.tab), selection: form.rawValue)
            .onSelect { self.show($0) }
            .tabsStyle(.underline)
          // A blank row sets the form's line apart from its list.
          TesseraWidgets.Text([TextSpan(form.use, tokens: [.muted])])
            .padding(EdgeInsets(top: 0, leading: 1, bottom: 1, trailing: 1))
          VStack(alignment: .leading, spacing: 0) {
            forms(ReleasePlan.phases(done: done))
          }
          .id(script.run)
          .frame(minHeight: .fraction(1), maxHeight: .fraction(1))
        }
      } status: {
        standing
      }
    }

    /// All three forms, so that each keeps its folds and its cursor while another shows.
    @ViewBuilder
    private func forms(_ phases: [ChecklistPhase]) -> some View {
      ScrollView {
        Checklist(phases: phases)
          .padding(Self.margins)
      }
      .hidden(form != .steps)
      ScrollView {
        // A reminder with nothing left to remind of draws nothing.
        if script.isReleased {
          TesseraWidgets.Text("Nothing left to do: 1.4 is out.")
            .padding(Self.margins)
        }
        Checklist(mode: .reminder, phases: phases)
          .note("1.4 is not out yet")
          .padding(Self.margins)
      }
      .hidden(form != .reminder)
      // At the foot of the card, which leaves its list the rows above to open in.
      VStack(alignment: .leading, spacing: 0) {
        Spacer(minLength: 0)
        Checklist(mode: .hud, phases: phases)
          .padding(Self.margins)
      }
      .frame(minHeight: .fraction(1), maxHeight: .fraction(1))
      .hidden(form != .capsule)
    }

    private func finish() {
      isFinished = true
    }

    private func show(_ id: String) {
      form = ReleaseForm(rawValue: id) ?? form
    }
  }
}

/// The forms of the kind, as the tabs of ``WorkPage/DrivenChecklist`` name them.
private enum ReleaseForm: String {
  case capsule
  case reminder
  case steps

  static let all = [Self.steps, .reminder, .capsule]

  var tab: TabsItem { TabsItem(rawValue.capitalized, id: rawValue) }

  /// When a program would use the form.
  var use: String {
    switch self {
    case .capsule: "Progress in a corner of another page"
    case .reminder: "What is left, in a row until opened"
    case .steps: "Every step, on a page of its own"
    }
  }
}

/// How far the script has come, by the time it has run.
private struct ReleaseScript {
  /// How often the page looks at the time while the script runs. The script runs in whole
  /// beats, so that a step is done on a beat whenever the script was held.
  static let beat = Duration.seconds(1)
  static let perStep = Duration.seconds(2)
  private static let length = perStep * ReleasePlan.count

  var isPaused = false
  /// Which release this is, counted from 0.
  private(set) var run = 0
  private var elapsed = Duration.zero
  /// The beat at which the script was last looked at, and whether it was running from then on.
  private var seen: (at: Duration, isRunning: Bool)?

  var done: Int { min(Int(elapsed / Self.perStep), ReleasePlan.count) }
  var isReleased: Bool { done == ReleasePlan.count }
  var isRunning: Bool { !isPaused && !isReleased }
  var remaining: Duration { max(Self.length - elapsed, .zero) }

  init(run: Int = 0) {
    self.run = run
  }

  /// The last beat, a whole second, that is not after `now`.
  static func lastBeat(at now: Duration) -> Duration {
    .seconds(now.components.seconds)
  }

  mutating func advance(to now: Duration) {
    let now = Self.lastBeat(at: now)
    if let seen, seen.isRunning {
      elapsed += now - seen.at
    }
    seen = (now, isRunning)
  }

  mutating func restart() {
    self = Self(run: run + 1)
  }
}

/// The steps of the release, in the order the script does them.
private enum ReleasePlan {
  private static let phases = [
    (id: "test", title: "Test", steps: ["Unit tests", "Scenarios", "Size checks"]),
    (id: "build", title: "Build", steps: ["Mac build", "Linux build", "Windows build"]),
    (id: "publish", title: "Publish", steps: ["Tag 1.4.0", "Release notes"]),
  ]

  static let count = phases.reduce(0) { $0 + $1.steps.count }

  /// The phases with the first `done` steps done and the next one under way. That step's
  /// phase is open and the others are folded, unless the reader chose otherwise.
  static func phases(done: Int) -> [ChecklistPhase] {
    var first = 0
    return phases.map { phase in
      let places = first..<first + phase.steps.count
      first = places.upperBound
      let items = zip(places, phase.steps).map { place, text in
        ChecklistItem(
          text, id: text,
          status: place < done ? .done : place == done ? .active : .pending)
      }
      return ChecklistPhase(phase.id, title: phase.title, items: items)
        .collapsed(!places.contains(done))
    }
  }
}
