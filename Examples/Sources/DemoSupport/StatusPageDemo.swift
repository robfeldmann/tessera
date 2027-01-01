import Tessera
import TesseraHarness
@_spi(Looks) import TesseraWidgets

/// `status-page`: a service's deploy status, read-only, built only from Tessera's kinds, the
/// way an app author writes a page.
///
/// The page has the guide's shape: a head row (the service, its environment and region, the
/// rollout's badge, the people on call), the stats strip, the card of the deploy in flight,
/// the recent deploys, the resources and the incidents, and the status strip in the dock
/// with the facts on the left and the key legend on the right. `j` and `k` or down and up
/// scroll a page taller than the screen, as does the mouse wheel, a row a notch, when the
/// terminal reports it; space or page down scroll a screen forward, and page up, `b` or
/// shift and space, where the terminal reports shift on a space, scroll one back; home or
/// `g` and end or `G` jump to the top and the end. The dock says when more lies below; `q` quits.
///
/// `c` cycles the whole screen, the dock included, through colour, no colour and ASCII
/// glyphs, and the dock's legend names the mode now showing. Each mode overrides the
/// terminal's, and the first is the terminal's own, so a scenario's `term` settings are
/// what the page starts in and stay what `colour` shows. The page cannot read what the
/// terminal does, so on one with no colour the first two modes look alike, and on one set to
/// ASCII the first and last do.
///
/// Its second viewport is a phone's screen, 40 by 30: the page fills any height, so it has
/// no natural height for `mobile`.
@MainActor
final class StatusPageDemo: @MainActor Demo {
  static let name = "status-page"
  static let summary = "A service's deploy status page"
  static let views = [
    "Stats", "Gauge", "Card", "Section", "Status", "StatusItem", "Empty",
  ]
  static let sources = [
    "DemoSupport/StatusPageDemo.swift", "DemoSupport/StatusPageContent.swift",
  ]
  static let minimum = TerminalSize(columns: 40, rows: 12)
  static let viewports: [Viewport] = [
    .desktop, .custom(TerminalSize(columns: 40, rows: 30)),
  ]
  static let fixtures: [DemoFixture<StatusPageDemo>] = []

  private var extent = StatusPageExtent.empty
  private var scroll = 0
  private var drawing = KindLooksDrawing.terminal
  private var quitRequested = false

  var isFinished: Bool {
    quitRequested
  }

  private var offset: TerminalPosition {
    TerminalPosition(column: 0, row: scroll)
  }

  /// What the dock says: nothing when the page fits, and otherwise whether the page is at
  /// its last row.
  private var dockScroll: StatusPageScroll {
    if extent.lastOffset == 0 {
      .none
    } else if scroll >= extent.lastOffset {
      .atEnd
    } else {
      .moreBelow
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ScrollView(offset: Binding(get: { self.offset }, set: { self.scroll = $0.row })) {
        StatusPageContent()
      }
      .id("page")
      .scrollIndicators(.hidden)
      .onScrollGeometryChange(for: StatusPageExtent.self) { geometry in
        StatusPageExtent(
          lastOffset: geometry.maximumOffset.row,
          viewportRows: geometry.containerSize.rows)
      } action: { _, extent in
        // A resize or a mode can have made the page shorter than the offset asked for.
        self.extent = extent
        self.scroll = min(self.scroll, extent.lastOffset)
      }
      StatusPageDock(scroll: dockScroll, drawing: drawing)
    }
    .frame(minWidth: .fraction(1), minHeight: .fraction(1))
    .kindLooksDrawing(drawing)
  }

  init() {}

  func apply(_ event: InputEvent) {
    switch event {
    case .key(let key) where key.kind != .release:
      apply(key)
    default:
      break
    }
  }

  /// The keys the scroll view does not take itself: it takes the arrows, `h j k l`, Page Up,
  /// Page Down, Home, End and `g G`.
  private func apply(_ key: Key) {
    if isQuitKey(key) {
      quitRequested = true
      return
    }
    guard key.modifiers.isEmpty || key.modifiers == .shift else {
      return
    }
    let page = max(extent.viewportRows - 1, 1)
    switch key.code {
    case .character(" ") where key.modifiers == .shift: scrollBy(-page)
    case .character(" "): scrollBy(page)
    case .character("b"): scrollBy(-page)
    case .character("c"): cycleDrawing()
    default: break
    }
  }

  private func scrollBy(_ rows: Int) {
    scroll = min(max(scroll + rows, 0), extent.lastOffset)
  }

  /// Colour, no colour, then ASCII, and round again. The first is the terminal's own, so a
  /// scenario's `term` settings are what the page starts in.
  private func cycleDrawing() {
    let all = KindLooksDrawing.allCases
    drawing = all[((all.firstIndex(of: drawing) ?? 0) + 1) % all.count]
  }
}

/// What the program takes from the page's scroll view: the greatest offset that still fills
/// the viewport and the rows the viewport shows. It leaves out the offset, so a turn of
/// the wheel runs nothing.
private struct StatusPageExtent: Equatable {
  /// An empty geometry's, which is what the program starts from.
  static let empty = Self(lastOffset: 0, viewportRows: 0)

  var lastOffset: Int
  var viewportRows: Int
}
