import Foundation
import Tessera
import TesseraHarness

/// `demos`: the demos written by hand, to look through, open and approve.
///
/// The ones not looked at yet, and those whose source changed since, come first. Enter or a
/// press opens a demo, `n` the next one waiting, `a` approves the selected one and again
/// takes it back, `[` and `]` choose which are listed, and `q` quits. What is marked is saved
/// at once (``DemoReview``), and opening a demo is left to a ``DemoLauncher``.
@MainActor
final class DemoShelf: @MainActor Demo {
  enum Shown: String, CaseIterable {
    case all = "All"
    case toLook = "To look"
    case approved = "Approved"

    var empty: String {
      switch self {
      case .all: "No demos."
      case .toLook: "Nothing left to look at."
      case .approved: "Nothing approved yet."
      }
    }

    func holds(_ status: DemoStatus) -> Bool {
      switch self {
      case .all: true
      case .toLook: status.isToLook
      case .approved: status == .approved
      }
    }
  }

  static let name = "demos"
  static let summary = "Browse, open and approve the demos"
  static let views = ["List", "TabBar", "Button"]
  static let sources = [
    "DemoSupport/DemoShelf.swift", "DemoSupport/DemoShelfLauncher.swift",
    "DemoSupport/DemoShelfReview.swift",
  ]
  static let minimum = TerminalSize(columns: 40, rows: 12)
  static let viewports: [Viewport] = [
    .desktop, .custom(TerminalSize(columns: 40, rows: 30)),
  ]
  static let fixtures: [DemoFixture<DemoShelf>] = [
    DemoFixture("demos/test") { DemoShelf.sample { _, _, done in done(.success("1")) } },
    DemoFixture("demos/test-refused") {
      DemoShelf.sample { _, _, done in
        done(
          .failure(
            DemoLaunchFailure(
              reason: "Not in Rex. Run: mise run dev:launch view-that-fits")))
      }
    },
    DemoFixture("demos/test-broken") {
      DemoShelf.sample(review: "{") { _, _, done in done(.success("1")) }
    },
  ]

  /// How long after a press to open one the next is not heard, so that a key held down or
  /// pressed twice opens one demo.
  private static let pause: TimeInterval = 1

  private static let wording: Wording = {
    var wording = Wording()
    wording.legend.open = "open"
    return wording
  }()

  private let demos: [DemoListing]
  private let review: DemoReview
  private let launcher: DemoLauncher
  private let now: () -> Date
  private var size = TerminalSize(columns: 80, rows: 24)
  private var shown = Shown.all
  /// The names listed, in the order they stood when the list was last chosen: a mark does
  /// not move a row from under the pointer.
  private var listed: [String] = []
  private var selection: String?
  /// The demo the launcher is opening.
  private var opening: String?
  /// What the launcher returned for the demo it opened last.
  private var handle: String?
  private var failure: String?
  private var lastPress: Date?
  private var focus: String? = "list"
  private var quitRequested = false

  var isFinished: Bool { quitRequested }

  private var isWide: Bool { size.columns >= 80 }

  var body: some View {
    TimelineView(.none) { [self] start in
      // The screen is drawn again on input and on ticks only, so while the launcher runs it
      // ticks to show what the launcher answered.
      TimelineView(
        opening == nil
          ? .none : .every(.milliseconds(100), until: start.now + .seconds(15))
      ) { [self] _ in
        page
      }
    }
    .wording(Self.wording)
  }

  private var page: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 1) {
        Text([TextSpan("Demos", tokens: [.strong])])
        Spacer()
        toLook
      }
      TabBar(selection: tab) {
        for shown in Shown.allCases {
          Text(shown.rawValue).tag(shown).count(count(shown))
        }
      }
      if isWide {
        HStack(alignment: .top, spacing: 2) {
          listView.frame(maxWidth: Int.max, maxHeight: Int.max, alignment: .topLeading)
          detail.frame(width: min(44, size.columns * 2 / 5), alignment: .topLeading)
        }
        .layoutPriority(1)
      } else {
        listView.frame(maxWidth: Int.max, maxHeight: Int.max, alignment: .topLeading)
          .layoutPriority(1)
      }
      Spacer(minLength: 0)
      if let message { message.layoutPriority(2) }
      actions
      if isWide { KeyLegend() }
    }
  }

  private var toLook: some View {
    let left = count(.toLook)
    return Text([
      TextSpan(
        left == 0 ? "All looked at" : "\(left) to look at",
        tokens: [left == 0 ? .muted : .accent])
    ])
  }

  private var listView: some View {
    List(selection: chosen) {
      ForEach(listed.compactMap(listing), id: \.name) { demo in
        let status = self.review.status(of: demo)
        // Under a sentence, a name is told from it by its weight.
        Item([
          TextSpan(demo.name, tokens: status.isToLook || !self.isWide ? [.strong] : [])
        ])
        .value([TextSpan(status.rawValue, tokens: [status.isToLook ? .accent : .muted])]
        )
        .id(demo.name)
        if !self.isWide {
          Button(demo.summary) { self.open(demo.name) }
            .buttonStyle(.plain)
            .padding(EdgeInsets(top: 0, leading: 2, bottom: 0, trailing: 0))
        }
      }
    }
    .onActivate { self.open($0) }
    .empty(shown.empty)
    .rowActivates(on: .firstPress)
    .focused(Binding(get: { self.focus }, set: { self.focus = $0 }), equals: "list")
  }

  @ViewBuilder
  private var detail: some View {
    if let demo = selection.flatMap(listing), listed.contains(demo.name) {
      let status = self.review.status(of: demo)
      VStack(alignment: .leading, spacing: 1) {
        Text([TextSpan(demo.name, tokens: [.strong])])
        Text(demo.summary)
        if !demo.views.isEmpty {
          Text([TextSpan(demo.views.joined(separator: ", "), tokens: [.muted])])
        }
        Text([
          TextSpan(status.rawValue, tokens: [status.isToLook ? .accent : .muted]),
          TextSpan(
            review.marks[demo.name].map { " · marked " + $0.date.prefix(10) } ?? "",
            tokens: [.muted]),
        ])
      }
    } else {
      Text("")
    }
  }

  private var message: Text? {
    if let opening {
      return Text([TextSpan("Opening \(opening)…", tokens: [.muted])])
    }
    if let failure {
      return Text([TextSpan(failure, tokens: [.error])])
    }
    return review.notice.map { Text([TextSpan($0, tokens: [.warning])]) }
  }

  private var actions: some View {
    let selected = selected
    let isApproved = selected.map { review.status(of: $0) == .approved } ?? false
    return HStack(spacing: 1) {
      Button("Next") { self.openNext() }
        .keyboardShortcut("n")
        .disabled(count(.toLook) == 0)
      Button(isApproved ? "Unapprove" : "Approve") {
        if let selected { self.review.setApproved(selected, !isApproved) }
      }
      .keyboardShortcut("a")
      .disabled(selected == nil)
      Spacer()
      Button("Quit") { self.quitRequested = true }
        .keyboardShortcut("q")
    }
  }

  private var tab: Binding<Shown> {
    Binding(get: { self.shown }, set: { self.list($0) })
  }

  private var chosen: Binding<String?> {
    Binding(get: { self.selection }, set: { self.selection = $0 })
  }

  /// The selected demo, when it is in the list on screen.
  private var selected: DemoListing? {
    selection.flatMap { listed.contains($0) ? listing($0) : nil }
  }

  init(
    demos: [DemoListing], review: DemoReview, launcher: @escaping DemoLauncher,
    now: @escaping () -> Date = Date.init
  ) {
    self.demos = demos
    self.review = review
    self.launcher = launcher
    self.now = now
    list(.all)
    selection = listed.first
  }

  convenience init() {
    let environment = ProcessInfo.processInfo.environment
    self.init(
      demos: DemoListing.of(Demos.handMade, in: DemoListing.sourceRoot),
      review: DemoReview(url: DemoReview.url(environment: environment)),
      launcher: DemoLaunch.launcher(environment: environment))
  }

  /// The browser over made-up demos, marks and time, for scenarios.
  private static func sample(review json: String? = nil, launcher: @escaping DemoLauncher)
    -> DemoShelf
  {
    var seconds: TimeInterval = 1_767_225_600
    let now = {
      seconds += 2
      return Date(timeIntervalSince1970: seconds)
    }
    let demos = [
      ("aquarium", "A fish tank run from a control panel", ["Button", "Slider"]),
      ("counter", "A count you step up and down", ["Text", "Button"]),
      ("queue", "Songs up next: play, trim, empty", ["List", "Button"]),
      ("settings", "A form to fill in and save", ["Field", "Input", "Picker"]),
      ("worlds", "A picture album of the planets", ["Carousel", "Pagination"]),
    ].map { DemoListing(name: $0.0, summary: $0.1, views: $0.2, hash: "1") }
    let marks = """
      {"version": 1, "demos": {
        "aquarium": {"status": "approved", "date": "2025-12-01T09:00:00Z", "hash": "1"},
        "counter": {"status": "seen", "date": "2025-12-02T09:00:00Z", "hash": "1"},
        "queue": {"status": "approved", "date": "2025-12-03T09:00:00Z", "hash": "0"}
      }}
      """
    return DemoShelf(
      demos: demos, review: .scratch(holding: json ?? marks, now: now),
      launcher: launcher,
      now: now)
  }

  func apply(_ event: InputEvent) {
    if case .resize(let size) = event {
      self.size = size
    }
  }

  private func listing(_ name: String) -> DemoListing? {
    demos.first { $0.name == name }
  }

  private func count(_ shown: Shown) -> Int {
    demos.count { shown.holds(review.status(of: $0)) }
  }

  /// Lists what `shown` holds: the ones waiting first, then those seen, then those approved.
  private func list(_ shown: Shown) {
    self.shown = shown
    let ranked = demos.map { (name: $0.name, status: review.status(of: $0)) }
      .filter { shown.holds($0.status) }
    listed =
      ranked.filter(\.status.isToLook).map(\.name)
      + ranked.filter { $0.status == .seen }.map(\.name)
      + ranked.filter { $0.status == .approved }.map(\.name)
    if selection.map(listed.contains) != true {
      selection = listed.first
    }
  }

  /// Opens the first demo from the selected one on, round to the top, that waits to be looked at.
  private func openNext() {
    let start = selection.flatMap(listed.firstIndex) ?? 0
    let after = listed[start...] + listed[..<start]
    let isWaiting = { (name: String) in
      self.listing(name).map { self.review.status(of: $0).isToLook } ?? false
    }
    guard
      let next = after.first(where: isWaiting)
        ?? demos.map(\.name).first(where: isWaiting)
    else { return }
    open(next)
  }

  private func open(_ name: String) {
    let at = now()
    let isSoon = lastPress.map { at.timeIntervalSince($0) < Self.pause } ?? false
    lastPress = at
    guard opening == nil, !isSoon, let demo = listing(name) else {
      return
    }
    if !listed.contains(name) {
      list(.all)
    }
    selection = name
    opening = name
    failure = nil
    launcher(name, handle) { [weak self] result in
      guard let self else {
        return
      }
      opening = nil
      switch result {
      case .success(let new):
        handle = new
        review.markSeen(demo)
      case .failure(let problem):
        failure = problem.reason
      }
    }
  }
}
