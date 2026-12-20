import Foundation
import Tessera
import TesseraHarness
@_spi(Looks) import TesseraWidgets

/// `looks`: the this-or-that program for the kinds' open looks.
///
/// One page per open look, in the order of ``LooksPages/all``, then a last page that lists
/// every question with its pick. A page shows the question's sentence and the two versions of
/// its sample one above the other, drawn by the kind itself under each look and at the width
/// of the terminal: `A · as drawn` over `B · alternative`. The picked version's heading is
/// reversed and says `picked`, so the pick shows without colour. With no open look the
/// program has one page that says so.
///
/// `a` and `b` pick and turn to the next page, whose bottom block says which question got
/// which pick until the next key; `u` clears the pick; space, Enter, `n` or right turn to
/// the next page, `p` or left to the previous; `c` cycles colour, no colour and ASCII on a
/// page the drawing mode matters to; `j` and `k` or down and up, or the mouse wheel when the
/// terminal reports it, scroll a page taller than the screen; `q` quits. A capital letter
/// works as its lower-case key, except for quitting. The samples are inert, so they take no
/// focus, key or click and every key reaches the program. Every pick is saved at once to
/// the file ``LooksPicks`` names.
@MainActor
final class LooksDemo: @MainActor Demo {
  static let name = "looks"
  static let minimum = TerminalSize(columns: 40, rows: 12)
  static let viewports: [Viewport] = [
    .desktop, .custom(TerminalSize(columns: 40, rows: 30)),
  ]

  /// One fixture per open look, `looks/<kebab-case id>`, opening on its page with picks that
  /// live in a file of their own; and the program's test fixtures, all `looks/test-…`, which
  /// turn ``LooksTestPages`` so no golden of the program moves when a look is added or
  /// settled: `test-fresh` and `test-seeded` (the scenarios' two pages, the second relaunched
  /// on a picks file that holds picks), `test-list` (more questions than a screen holds, for
  /// the list of picks), `test-unwritable` (a picks file that cannot be written),
  /// `test-unreadable` (a picks file that cannot be decoded) and `test-empty` (no open look).
  static let fixtures: [DemoFixture<LooksDemo>] =
    LooksPages.all.map { page in
      DemoFixture(page.fixtureName) {
        LooksDemo(pages: LooksPages.all, picks: .scratch(), startingAt: page.id)
      }
    } + [
      DemoFixture("looks/test-fresh") {
        LooksDemo(pages: LooksTestPages.pair, picks: .scratch())
      },
      // Relaunched on a picks file that already holds a pick for the first page and one for
      // a question no page has.
      DemoFixture("looks/test-seeded") {
        let picks = LooksPicks.scratch()
        picks.set("b", for: LooksTestPages.tall.id)
        picks.set("a", for: "aQuestionNoPageHas")
        return LooksDemo(pages: LooksTestPages.pair, picks: picks.reopened())
      },
      DemoFixture("looks/test-list") {
        LooksDemo(pages: LooksTestPages.list, picks: .scratch())
      },
      DemoFixture("looks/test-unwritable") {
        LooksDemo(pages: LooksTestPages.pair, picks: .unwritable())
      },
      // Relaunched on a picks file cut off part-way through.
      DemoFixture("looks/test-unreadable") {
        let picks = LooksPicks.scratch()
        let directory = picks.url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(
          at: directory, withIntermediateDirectories: true)
        try? Data(#"{"picks": {"tallSample": "b""#.utf8).write(to: picks.url)
        return LooksDemo(pages: LooksTestPages.pair, picks: picks.reopened())
      },
      DemoFixture("looks/test-empty") {
        LooksDemo(pages: [], picks: .scratch())
      },
    ]

  private let pages: [LooksPage]
  private let picks: LooksPicks
  private let extent = ScrollExtent()
  private var index = 0
  private var modes: [String: KindLooksDrawing] = [:]
  /// The pick just made, in the bottom block of the page it turned to until the next key.
  private var lastPick: (letter: String, kind: String, title: String)?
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

  /// Whether there is no open look, so the one page says so in place of the list of picks.
  private var isEmpty: Bool {
    pages.isEmpty
  }

  private var offset: TerminalPosition {
    TerminalPosition(column: 0, row: scroll)
  }

  var body: some View {
    let frame = ScrollFrame(extent: extent, scroll: scroll)
    let contentProbe = ContentProbe(extent: extent)
    return VStack(alignment: .leading, spacing: 0) {
      head
      frame {
        ScrollView(offset: Binding(get: { self.offset }, set: { self.scroll = $0.row })) {
          contentProbe {
            if isEmpty {
              Text("Every kind draws the one look its design page draws.")
            } else if isSummary {
              summary
            } else {
              page(pages[index])
            }
          }
        }
        .scrollIndicators(.hidden)
        scrollKeys
        moreBelow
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

  func apply(_ event: InputEvent) {
    guard case .key(let key) = event, key.kind != .release else {
      return
    }
    // A resize or a mode since the last key can have made the page shorter.
    scroll = min(scroll, extent.lastOffset)
    lastPick = nil
    if isQuitKey(key) {
      quitRequested = true
      return
    }
    guard key.modifiers.subtracting(.shift).isEmpty else {
      return
    }
    var code = key.code
    if case .character(let character) = code, character.isUppercase {
      code = .character(Character(character.lowercased()))
    }
    switch code {
    case .character("a") where !isSummary: pick("a")
    case .character("b") where !isSummary: pick("b")
    case .character("u") where !isSummary: picks.set(nil, for: pages[index].id)
    case .character("c") where !isSummary && pages[index].showsModes: cycleDrawing()
    case .right, .enter, .character("n"), .character(" "): turn(to: index + 1)
    case .left, .character("p"): turn(to: index - 1)
    case .down, .character("j"): scrollBy(1)
    case .up, .character("k"): scrollBy(-1)
    default: break
    }
  }

  /// Saves the pick, turns to the next page, and says on it which question got which pick.
  private func pick(_ letter: String) {
    let page = pages[index]
    picks.set(letter, for: page.id)
    turn(to: index + 1)
    lastPick = (letter.uppercased(), page.kind, page.title)
  }

  private func turn(to target: Int) {
    let clamped = min(max(target, 0), pages.count)
    if clamped != index {
      index = clamped
      scroll = 0
    }
  }

  private func scrollBy(_ rows: Int) {
    scroll = min(max(scroll + rows, 0), extent.lastOffset)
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

  /// The current question alone, kind and title, so nothing about another question is read
  /// as part of it.
  private var head: some View {
    let shown = isSummary ? "looks" : pages[index].kind
    let title =
      isEmpty ? "No look is open" : isSummary ? "Your picks" : pages[index].title
    return Text(
      TextSpan("\(shown) · ", style: Self.dim), TextSpan(title, style: Self.bold)
    )
    .lineLimit(1)
  }

  /// The footer: a divider, the last pick while it is fresh, the progress line (or the
  /// picks' notice: why a save failed, or what became of a file that could not be read),
  /// and the keys, each key bold and its words dim. With no open look it holds the divider
  /// and the key that quits.
  @ViewBuilder
  private var footer: some View {
    if isEmpty {
      VStack(alignment: .leading, spacing: 0) {
        Divider()
        keys([("q", "quit")])
      }
    } else {
      pagesFooter
    }
  }

  /// The last pick, wrapped at spaces where it is wider than the screen, so a narrow screen
  /// cuts no word.
  @ViewBuilder
  private var lastPickLine: some View {
    if let lastPick {
      Text(
        TextSpan("Last pick: ", style: Self.dim),
        TextSpan(lastPick.letter, style: Self.bold),
        TextSpan(" · \(lastPick.kind) · \(lastPick.title)", style: Self.dim)
      )
    }
  }

  private var pagesFooter: some View {
    let ids = pages.map(\.id)
    let progress =
      picks.notice
      ?? "Page \(index + 1) of \(pages.count + 1) · \(picks.count(in: ids)) of \(ids.count) picked"
    var rows: [[(String, String)]] = []
    if !isSummary {
      var first = [("a b", "pick"), ("u", "clear")]
      let page = pages[index]
      if page.showsModes {
        first.append(("c", "mode: \(modeWords(modes[page.id] ?? page.drawing))"))
      }
      rows.append(first)
    }
    rows.append(
      isSummary
        ? [("p ←", "back"), ("q", "quit")]
        : [("space →", "next"), ("p ←", "back"), ("q", "quit")])
    return VStack(alignment: .leading, spacing: 0) {
      Divider()
      lastPickLine
      Text(progress, style: picks.notice == nil ? Style() : Self.bold).lineLimit(1)
      ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
        self.keys(row)
      }
    }
  }

  /// The scroll keys, with a mark where more rows lie above; the frame puts them on the
  /// last row of the viewport when the content is taller than it.
  private var scrollKeys: some View {
    keys([("j k", "scroll")] + (scroll > 0 ? [("↑", "more")] : []))
  }

  private var moreBelow: some View {
    keys([("↓", "more")])
  }

  /// Each question with its pick first, in a column of its own, so a pick sits next to its
  /// title on any width.
  private var summary: some View {
    VStack(alignment: .leading, spacing: 1) {
      Text(
        picks.isSaved
          ? "Each question with the version you picked, saved as you go in"
            + " \(picks.url.lastPathComponent)."
          : "Each question with the version you picked."
      )
      VStack(alignment: .leading, spacing: 0) {
        ForEach(pages, id: \.id) { page in
          HStack(spacing: 0) {
            Text(self.verdict(for: page) + "  ", style: Self.bold)
            Text("\(page.kind) · \(page.title)").lineLimit(1)
          }
        }
      }
    }
  }

  private func keys(_ entries: [(String, String)]) -> some View {
    var spans: [TextSpan] = []
    for (key, words) in entries {
      if !spans.isEmpty {
        spans.append(TextSpan("  "))
      }
      spans.append(TextSpan(key, style: Self.bold))
      spans.append(TextSpan(" \(words)", style: Self.dim))
    }
    return Text(spans).lineLimit(1)
  }

  private func modeWords(_ mode: KindLooksDrawing) -> String {
    switch mode {
    case .terminal: "colour"
    case .noColor: "no colour"
    case .ascii: "ASCII"
    }
  }

  private func page(_ page: LooksPage) -> some View {
    let mode = modes[page.id] ?? page.drawing
    return VStack(alignment: .leading, spacing: 0) {
      Text(page.sentence)
      if page.drawing != .terminal {
        Text(modeLine(for: page, in: mode), style: Self.dim)
      }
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
      page.sample(side, in: mode).inert()
    }
  }

  /// What the mode the samples are drawn in says about them: only a page that needs a mode
  /// other than colour has the line.
  private func modeLine(for page: LooksPage, in mode: KindLooksDrawing) -> String {
    let words =
      switch mode {
      case .terminal: "in colour"
      case .noColor: "without colour"
      case .ascii: "in ASCII"
      }
    return mode == page.drawing
      ? "Drawn \(words), the only place they differ."
      : "Drawn \(words), where they are the same. c shows where they differ."
  }

  private func verdict(for page: LooksPage) -> String {
    picks.pick(for: page.id)?.uppercased() ?? "–"
  }
}

// MARK: - Scroll extent

/// What the last layout measured: the rows of the page's content and the rows of the
/// viewport that shows it, so scrolling stops at the end of the content.
private final class ScrollExtent {
  var contentRows = 0
  var viewportRows = 0

  /// The greatest offset that still fills the viewport.
  var lastOffset: Int {
    max(contentRows - viewportRows, 0)
  }
}

/// The page's scroll view and, on its last row when the content is taller than the area,
/// the scroll keys, with `↑ more` and `↓ more` where rows lie beyond the viewport. The
/// content's height comes from the same pass, so the keys show on the first frame.
private struct ScrollFrame: Layout {
  let extent: ScrollExtent
  let scroll: Int

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    subviews[0].sizeThatFits(proposal)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let scrolls = extent.contentRows > bounds.size.rows
    let rows = scrolls ? bounds.size.rows - 1 : bounds.size.rows
    extent.viewportRows = rows
    subviews[0].place(
      at: bounds.origin,
      proposal: ProposedSize(width: bounds.size.columns, height: rows))
    guard scrolls else {
      return
    }
    let origin = TerminalPosition(
      column: bounds.origin.column, row: bounds.origin.row + rows)
    let keys = subviews[1].sizeThatFits(ProposedSize(width: nil, height: 1))
    subviews[1].place(at: origin, proposal: ProposedSize(width: keys.columns, height: 1))
    if scroll < extent.contentRows - rows {
      subviews[2].place(
        at: TerminalPosition(column: origin.column + keys.columns + 2, row: origin.row),
        proposal: ProposedSize(width: nil, height: 1))
    }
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
