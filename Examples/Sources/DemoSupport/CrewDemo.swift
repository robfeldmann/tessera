import Tessera
import TesseraHarness

/// `crew`: the crew card of a small expedition ship. The avatars in a row say how each one is
/// doing, and `[`, `]`, a number or a press on a name chooses whose card shows: a portrait,
/// the headline figures, the facts and the papers on file.
///
/// One paper is on its way, one failed and can be tried again, one opens. Tab walks over the
/// papers, and Delete takes one away.
///
/// The head shows the settings: `p` takes the next look of the papers, `s` the next size of
/// the avatars, `r` turns their names into square ones, and `f` changes the layout of the
/// facts. `=` puts everything back, and `q` quits.
final class CrewDemo: Demo {
  private enum Papers: String, CaseIterable { case chip, pill, tile }
  private enum Sized: String, CaseIterable { case xs, sm, md, lg }
  private enum Shape: String, CaseIterable { case round, square }
  private enum Facts: String, CaseIterable { case grid, inline }

  /// What a person can set and change, all of which `=` puts back.
  private struct Setup {
    var papers = Papers.chip
    var size = Sized.md
    var shape = Shape.round
    var facts = Facts.grid
    var member = 0
    var crew = CrewMember.all
    /// The paper with the focus, by member and name.
    var focus: String? = "Ada/cert.pdf"
  }

  static let name = "crew"
  static let summary = "A ship's crew card: faces and papers"
  static let views = [
    "Avatar", "Avatars", "Image", "Stats", "KeyValueView", "Attachment",
  ]
  static let sources = ["DemoSupport/Crew.swift", "DemoSupport/CrewDemo.swift"]
  static let minimum = TerminalSize(columns: 40, rows: 12)
  static let viewports: [Viewport] = [.desktop, .mobileScreen]
  static let fixtures: [DemoFixture<CrewDemo>] = []

  private var setup = Setup()
  private var size = TerminalSize(columns: 80, rows: 24)
  private var quitRequested = false

  var isFinished: Bool { quitRequested }

  private var member: CrewMember { setup.crew[setup.member] }
  private var isShort: Bool { size.rows < 16 }
  private var isWide: Bool { size.columns >= 76 }
  /// A short, wide screen puts the papers beside the card.
  private var isBeside: Bool { size.rows < 18 && size.columns >= 90 }
  /// Room for a frame around the card.
  private var isFramed: Bool { isWide && size.rows >= 22 }
  /// Room for blank rows between the parts.
  private var isRoomy: Bool { size.rows >= 22 }
  /// Room for a frame around the papers too.
  private var hasPapersCard: Bool { isFramed && size.rows >= 30 }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ViewThatFits(in: .horizontal) {
        settings(.choices, spacing: 3)
        settings(.current, spacing: 3)
        settings(.short, spacing: 2)
      }
      if isRoomy { Text("") }
      crewRow
      if !isShort { Text("") }
      sheet
      Spacer()
      KeyLegend()
    }
    .keyBinding("[", label: "previous", priority: 530) { self.choose(-1) }
    .keyBinding("]", label: "next", priority: 540) { self.choose(1) }
    .keyBinding("=", label: "reset", priority: 510) { self.setup = Setup() }
    .keyBinding("q", label: "quit", priority: 560) { self.quitRequested = true }
  }

  // MARK: The crew

  private var controlSize: ControlSize {
    switch setup.size {
    case .xs: .xs
    case .sm: .sm
    case .md: .md
    case .lg: .lg
    }
  }

  /// A face over a name for each of the crew, the chosen one's name filled in.
  private var crewRow: some View {
    let width = min(size.columns / setup.crew.count, 14)
    return HStack(alignment: .bottom, spacing: 0) {
      ForEach(setup.crew.indices, id: \.self) { index in
        VStack(alignment: .center, spacing: 0) {
          self.avatar(self.setup.crew[index])
            .controlSize(self.controlSize)
            .status(self.setup.crew[index].status)
          Button(self.setup.crew[index].name) { self.show(index) }
            .keyboardShortcut(String(index + 1))
            .pressed(index == self.setup.member)
            .buttonStyle(index == self.setup.member ? .automatic : .plain)
        }
        .frame(width: width)
      }
    }
  }

  // MARK: The card

  @ViewBuilder private var sheet: some View {
    if isBeside {
      HStack(alignment: .top, spacing: 3) {
        portrait(columns: 16)
        VStack(alignment: .leading, spacing: 0) {
          heading
          facts
          stats(2)
        }
        VStack(alignment: .leading, spacing: 0) {
          shipmates
          papers
        }
        .frame(width: 40)
      }
    } else if isShort {
      VStack(alignment: .leading, spacing: 0) {
        // Tiles take the facts' rows, and large faces half of them; both together take
        // the name's row too.
        if setup.papers != .tile || setup.size != .lg { heading }
        if setup.papers != .tile {
          if setup.size == .lg { facts(2) } else { facts }
        }
        papers
      }
    } else if isFramed {
      VStack(alignment: .leading, spacing: 0) {
        Card(member.fullName, meta: member.role) {
          HStack(alignment: .center, spacing: 3) {
            portrait(columns: size.columns >= 100 && size.rows >= 34 ? 32 : 16)
            VStack(alignment: .leading, spacing: 0) {
              shipmates
              Text("")
              facts
              // Tiles take the rows the figures need.
              if setup.papers != .tile || size.rows >= 28 {
                Text("")
                stats(3)
              }
            }
          }
          .padding(
            EdgeInsets(
              top: hasPapersCard ? 1 : 0, leading: 1, bottom: hasPapersCard ? 1 : 0,
              trailing: 1))
        }
        Text("")
        if hasPapersCard {
          Card("Papers", meta: "\(member.papers.count) on file") {
            papers.padding(EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 1))
          }
        } else {
          papers
        }
      }
    } else {
      VStack(alignment: .leading, spacing: 0) {
        HStack(alignment: .top, spacing: 2) {
          portrait(columns: 16)
          VStack(alignment: .leading, spacing: 0) {
            heading
            shipmates
            Text("")
            facts
          }
        }
        // Tiles need the rows the figures take.
        if size.rows >= (setup.papers == .tile ? 24 : 20) {
          if isRoomy { Text("") }
          stats(size.columns >= 60 ? 3 : 2)
        }
        Text("")
        papers
      }
    }
  }

  private var heading: some View {
    Text([
      TextSpan(member.fullName, tokens: [.strong]),
      TextSpan(" · \(member.role)", tokens: [.muted]),
    ])
  }

  /// The others, as a stack that counts the ones it has no room for.
  private var shipmates: some View {
    let others = setup.crew.indices.filter { $0 != setup.member }.map {
      self.avatar(self.setup.crew[$0])
    }
    let isAll = size.columns >= 60 && !isBeside
    return Avatars(others, max: isAll ? nil : 2, label: isAll ? "also aboard" : nil)
      .controlSize(controlSize == .lg ? .md : controlSize)
  }

  private var facts: some View { facts(4) }

  // MARK: The papers

  /// The papers, which draw again twice a second while one of them is on its way.
  @ViewBuilder private var papers: some View {
    if member.papers.isEmpty {
      Text([TextSpan("No papers on file. = brings them back.", tokens: [.muted])])
    } else {
      TimelineView(.none) { [self] press in
        let end = start(at: press.now)
        TimelineView(
          end.map { .every(.milliseconds(500), until: $0) } ?? .none
        ) { [self] context in
          attachments(at: context.now)
            .attachmentStyle(
              setup.papers == .chip ? .chip : setup.papers == .pill ? .pill : .tile)
        }
      }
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
      case .character("p"): setup.papers = setup.papers.next
      case .character("s"): setup.size = setup.size.next
      case .character("r"): setup.shape = setup.shape.next
      case .character("f"): setup.facts = setup.facts.next
      default: break
      }
    default: break
    }
  }

  private func settings(_ form: DemoSettingForm, spacing: Int) -> some View {
    HStack(spacing: spacing) {
      DemoSetting("Papers", key: "p", choice: setup.papers, form: form)
      DemoSetting("Size", key: "s", choice: setup.size, form: form)
      DemoSetting("Shape", key: "r", choice: setup.shape, form: form)
      DemoSetting("Facts", key: "f", choice: setup.facts, form: form)
    }
  }

  private func avatar(_ member: CrewMember) -> Avatar {
    Avatar(member.fullName)
      .square(member.isDrone || setup.shape == .square)
  }

  private func choose(_ step: Int) {
    let count = setup.crew.count
    show((setup.member + step + count) % count)
  }

  private func show(_ index: Int) {
    let slot = member.papers.firstIndex { id($0) == setup.focus }
    setup.member = index
    let papers = member.papers
    if let slot, !papers.isEmpty {
      setup.focus = id(papers[min(slot, papers.count - 1)])
    }
  }

  private func portrait(columns: Int) -> some View {
    Image(member.portrait, label: "\(member.name), \(member.role)")
      .frame(width: columns, height: columns / 2)
  }

  private func facts(_ count: Int) -> some View {
    let member = member
    let items = [
      KeyValueItem("Watch", member.watch, tone: member.status),
      KeyValueItem("Home", member.home),
      KeyValueItem("Aboard", member.since),
      KeyValueItem("Role", member.role),
    ]
    return KeyValueView(Array(items.prefix(count)))
      .keyValueViewStyle(setup.facts == .grid ? .grid : .inline)
  }

  private func stats(_ count: Int) -> some View {
    Stats(Array(member.figures.suffix(count)))
  }

  private func id(_ paper: Paper) -> String { "\(member.name)/\(paper.name)" }

  /// Starts the clock of the papers shown that are on their way, and says when the last of
  /// them arrives.
  private func start(at now: Duration) -> Duration? {
    var end: Duration?
    let member = setup.member
    for index in setup.crew[member].papers.indices {
      guard case .sending(let from, let began) = setup.crew[member].papers[index].state
      else { continue }
      let start = began ?? now
      if began == nil {
        setup.crew[member].papers[index].state = .sending(from: from, began: start)
      }
      let arrives = start + Paper.duration * (1 - from)
      if arrives > now { end = max(end ?? arrives, arrives) }
    }
    return end
  }

  @ViewBuilder private func attachments(at now: Duration) -> some View {
    let files = ForEach(member.papers, id: \.name) { paper in
      self.attachment(paper, at: now)
    }
    switch setup.papers {
    case .chip:
      VStack(alignment: .leading, spacing: 0) { files }
    case .pill:
      HStack(alignment: .top, spacing: 1) { files }.wrap()
    case .tile:
      // More tiles than fit scroll sideways, the one with the focus into sight.
      ScrollView(.horizontal) {
        HStack(alignment: .top, spacing: 1) { files }
      }
    }
  }

  private func attachment(_ paper: Paper, at now: Duration) -> some View {
    let id = id(paper)
    let focus = Binding(get: { self.setup.focus }, set: { self.setup.focus = $0 })
    return file(paper, at: now)
      .focused(focus, equals: id)
      .id(id)
  }

  @ViewBuilder private func file(_ paper: Paper, at now: Duration) -> some View {
    let file = Attachment(paper.name, size: paper.size)
      .onRemove { self.remove(paper.name) }
    switch paper.state {
    case .ready:
      file.actions {
        Button("Open") { self.set(paper.name, to: .opened) }.keyboardShortcut("o")
      }
    case .opened:
      file.detail("Read just now").state(.done)
    case .sending:
      if let sent = paper.sent(at: now), sent < 1 {
        file.state(.uploading(sent))
      } else {
        file.state(.done)
      }
    case .failed(let reason):
      file.state(.failed(reason))
        .onRetry { self.set(paper.name, to: .sending(from: 0)) }
    }
  }

  private func set(_ name: String, to state: Paper.State) {
    guard
      let index = member.papers.firstIndex(where: { $0.name == name })
    else { return }
    setup.crew[setup.member].papers[index].state = state
  }

  private func remove(_ name: String) {
    guard
      let index = member.papers.firstIndex(where: { $0.name == name })
    else { return }
    setup.crew[setup.member].papers.remove(at: index)
    let papers = member.papers
    setup.focus = papers.isEmpty ? nil : id(papers[min(index, papers.count - 1)])
  }
}
