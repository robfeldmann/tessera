import Foundation
import Tessera
import TesseraHarness
@_spi(Looks) import TesseraWidgets

/// `looks`: the this-or-that program for the kinds' undecided looks.
///
/// One page per question, in the order of ``LooksPages/all``, then a last page that lists
/// every question with its pick. A page shows the question's sentence and the two versions of
/// its sample one above the other, drawn by the kind itself under each look and at the width
/// of the terminal: `A · as drawn` over `B · alternative`. The picked version's heading is
/// reversed and says `picked`, so the pick shows without colour.
///
/// `a` and `b` pick, `u` clears the pick, right, `n`, space or Enter turn to the next page,
/// left or `p` to the previous, `c` cycles colour, no colour and ASCII for the two samples,
/// up and down scroll a page whose samples are taller than the screen, and `q` quits. Every
/// pick is saved at once to the file ``LooksPicks`` names.
@MainActor
final class LooksDemo: @MainActor Demo {
  static let name = "looks"
  static let minimum = TerminalSize(columns: 40, rows: 12)
  static let viewports: [Viewport] = [
    .desktop, .custom(TerminalSize(columns: 40, rows: 30)),
  ]

  /// One fixture per page, `looks/<id>`, opening on that page with picks that live in a
  /// file of its own; and the two fixtures the scenarios use.
  static let fixtures: [DemoFixture<LooksDemo>] =
    LooksPages.all.map { page in
      DemoFixture("looks/\(page.id)") {
        LooksDemo(pages: LooksPages.all, picks: scratchPicks(), startingAt: page.id)
      }
    } + [
      // The scenarios' two pages, pinned so a golden does not move when a kind gains a page.
      DemoFixture("looks-fresh") {
        LooksDemo(pages: scenarioPages, picks: scratchPicks())
      },
      // The same, relaunched on a picks file that already holds a pick for the first page and
      // one for a question no page has.
      DemoFixture("looks-seeded") {
        let picks = scratchPicks()
        picks.set("b", for: scenarioPages[0].id)
        picks.set("a", for: "aQuestionNoPageHas")
        return LooksDemo(pages: scenarioPages, picks: LooksPicks(url: picks.url))
      },
    ]

  private static var scenarioPages: [LooksPage] {
    LooksPages.kvPages + LooksPages.statsPages
  }

  private let pages: [LooksPage]
  private let picks: LooksPicks
  private let extent = ScrollExtent()
  private var index = 0
  private var modes: [String: KindLooksDrawing] = [:]
  private var scroll = 0
  private var quitRequested = false

  var isFinished: Bool {
    quitRequested
  }

  /// The program's own state is the question being shown: a page's index, or `pages.count`
  /// for the list of picks.
  private var isSummary: Bool {
    index >= pages.count
  }

  private var offset: TerminalPosition {
    TerminalPosition(column: 0, row: scroll)
  }

  var body: some View {
    let viewportProbe = ViewportProbe(extent: extent)
    let contentProbe = ContentProbe(extent: extent)
    return VStack(alignment: .leading, spacing: 0) {
      head
      viewportProbe {
        ScrollView(offset: Binding(get: { self.offset }, set: { _ in })) {
          contentProbe {
            if isSummary {
              summary
            } else {
              page(pages[index])
            }
          }
        }
      }
      footer
    }
  }

  convenience init() {
    self.init(
      pages: LooksPages.all,
      picks: LooksPicks(
        url: LooksPicks.url(environment: ProcessInfo.processInfo.environment)))
  }

  init(pages: [LooksPage], picks: LooksPicks, startingAt id: String? = nil) {
    self.pages = pages
    self.picks = picks
    index = id.flatMap { id in pages.firstIndex { $0.id == id } } ?? 0
  }

  /// A picks file in a directory of its own, which no pick has written yet.
  private static func scratchPicks() -> LooksPicks {
    LooksPicks(
      url: FileManager.default.temporaryDirectory
        .appendingPathComponent("tessera-looks-\(UUID().uuidString)")
        .appendingPathComponent("looks-picks.json"))
  }

  func apply(_ event: InputEvent) {
    guard case .key(let key) = event, key.kind != .release else {
      return
    }
    if isQuitKey(key) {
      quitRequested = true
      return
    }
    guard key.modifiers.isEmpty else {
      return
    }
    switch key.code {
    case .character("a") where !isSummary: pick("a")
    case .character("b") where !isSummary: pick("b")
    case .character("u") where !isSummary: picks.set(nil, for: pages[index].id)
    case .character("c") where !isSummary: cycleDrawing()
    case .right, .enter, .character("n"), .character(" "): turn(to: index + 1)
    case .left, .character("p"): turn(to: index - 1)
    case .down, .character("j"): scrollBy(1)
    case .up, .character("k"): scrollBy(-1)
    default: break
    }
  }

  private func pick(_ letter: String) {
    picks.set(letter, for: pages[index].id)
  }

  private func turn(to target: Int) {
    let clamped = min(max(target, 0), pages.count)
    if clamped != index {
      index = clamped
      scroll = 0
    }
  }

  private func scrollBy(_ rows: Int) {
    scroll = min(max(scroll + rows, 0), max(extent.contentRows - extent.viewportRows, 0))
  }

  private func cycleDrawing() {
    let page = pages[index]
    let all = KindLooksDrawing.allCases
    let current = modes[page.id] ?? page.drawing
    modes[page.id] = all[((all.firstIndex(of: current) ?? 0) + 1) % all.count]
  }
}

// MARK: - Screen

extension LooksDemo {
  private static let bold = Style(attributes: [.bold])
  private static let dim = Style(attributes: [.dim])
  private static let chip = Style(attributes: [.bold, .reverse])

  private var head: some View {
    let shown = isSummary ? "looks" : pages[index].kind
    let title = isSummary ? "Your picks" : pages[index].title
    return Text(
      TextSpan("\(shown) · ", style: Self.dim), TextSpan(title, style: Self.bold)
    )
    .lineLimit(1)
  }

  private var footer: some View {
    let ids = pages.map(\.id)
    var progress =
      "Page \(index + 1) of \(pages.count + 1) · \(picks.count(in: ids)) of \(ids.count) picked"
    if picks.saveError != nil {
      progress += " · not saved"
    }
    return VStack(alignment: .leading, spacing: 0) {
      Divider()
      Text(progress)
      Text(
        isSummary ? "← page  ↑ ↓ scroll" : "a b pick  u clear  ← → page", style: Self.dim)
      Text(isSummary ? "q quit" : "c colour  ↑ ↓ scroll  q quit", style: Self.dim)
    }
  }

  private var summary: some View {
    VStack(alignment: .leading, spacing: 1) {
      Text(
        "Each question with the version you picked, saved as you go in \(picks.url.lastPathComponent)."
      )
      VStack(alignment: .leading, spacing: 0) {
        ForEach(pages, id: \.id) { page in
          HStack(spacing: 1) {
            Text("\(page.kind) · \(page.title)").lineLimit(1)
            Spacer()
            Text(self.verdict(for: page), style: Self.bold)
          }
        }
      }
    }
  }

  private func page(_ page: LooksPage) -> some View {
    let mode = modes[page.id] ?? page.drawing
    return VStack(alignment: .leading, spacing: 0) {
      Text(page.sentence)
      Text(modeLine(for: page, in: mode), style: Self.dim)
      side(.drawn, of: page, in: mode)
      side(.alternative, of: page, in: mode)
    }
  }

  private func side(_ side: LooksSide, of page: LooksPage, in mode: KindLooksDrawing)
    -> some View
  {
    let label = side == .drawn ? "A · as drawn" : "B · alternative"
    let isPicked = picks.pick(for: page.id) == side.letter
    return VStack(alignment: .leading, spacing: 0) {
      Divider()
      if isPicked {
        HStack(spacing: 0) {
          Text(label, style: Self.chip)
          Text("  picked", style: Self.bold)
        }
      } else {
        Text(label, style: Self.bold)
      }
      page.sample(side, in: mode)
    }
  }

  private func modeLine(for page: LooksPage, in mode: KindLooksDrawing) -> String {
    let words =
      switch mode {
      case .terminal: "in colour"
      case .noColor: "without colour"
      case .ascii: "in ASCII"
      }
    guard page.drawing != .terminal else {
      return "Both drawn \(words)."
    }
    return mode == page.drawing
      ? "Both drawn \(words), the only place they differ."
      : "Both drawn \(words). c shows where they differ."
  }

  private func verdict(for page: LooksPage) -> String {
    picks.pick(for: page.id)?.uppercased() ?? "–"
  }
}

// MARK: - Scroll extent

/// What the last layout measured: the rows of the page's content and the rows of the
/// viewport that shows it, so scrolling stops at the end of the content.
final class ScrollExtent {
  var contentRows = 0
  var viewportRows = 0
}

/// Records the rows of the area its child is placed in.
private struct ViewportProbe: Layout {
  let extent: ScrollExtent

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    subviews[0].sizeThatFits(proposal)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    extent.viewportRows = bounds.size.rows
    subviews[0].place(
      at: bounds.origin,
      proposal: ProposedSize(width: bounds.size.columns, height: bounds.size.rows))
  }
}

/// Records the rows its child measures, offered the width and any height.
private struct ContentProbe: Layout {
  let extent: ScrollExtent

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let size = subviews[0].sizeThatFits(proposal)
    extent.contentRows = size.rows
    return size
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    subviews[0].place(at: bounds.origin, proposal: proposal)
  }
}
