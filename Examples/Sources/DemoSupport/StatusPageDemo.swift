import Tessera
import TesseraHarness
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

/// `status-page`: a service's deploy status, read-only, built only from Tessera's kinds, the
/// way an app author writes a page.
///
/// The page has the guide's shape: a head row (the service, its environment and region, the
/// rollout's badge, the people on call), the stats strip, the card of the deploy in flight,
/// the recent deploys, the resources and the incidents, and the status strip in the dock
/// with the facts on the left and the key legend on the right. `j` and `k` or down and up
/// scroll a page taller than the screen, as does the mouse wheel when the terminal reports
/// it; space or page down scroll a screen forward, and page up, `b` or shift and space,
/// where the terminal reports shift on a space, scroll one back; home or `g` and end or `G`
/// jump to the top and the end. The dock says when more lies below; `q` quits.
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
  static let minimum = TerminalSize(columns: 40, rows: 12)
  static let viewports: [Viewport] = [
    .desktop, .custom(TerminalSize(columns: 40, rows: 30)),
  ]
  static let fixtures: [DemoFixture<StatusPageDemo>] = []

  /// The rows one notch of a mouse wheel, or a step of a swipe, scrolls.
  private static let wheelRows = 3

  private let extent = StatusPageExtent()
  private var scroll = 0
  private var drawing = KindLooksDrawing.terminal
  private var quitRequested = false

  var isFinished: Bool {
    quitRequested
  }

  private var offset: TerminalPosition {
    TerminalPosition(column: 0, row: scroll)
  }

  var body: some View {
    StatusPageFrame(extent: extent, scroll: scroll) {
      ScrollView(offset: Binding(get: { self.offset }, set: { _ in })) {
        StatusPageProbe(extent: extent) {
          StatusPageContent()
        }
      }
      StatusPageDock(scroll: .none, drawing: drawing)
      StatusPageDock(scroll: .moreBelow, drawing: drawing)
      StatusPageDock(scroll: .atEnd, drawing: drawing)
    }
    .kindLooksDrawing(drawing)
  }

  init() {}

  func apply(_ event: InputEvent) {
    // A resize or a mode since the last event can have made the page shorter; the driver
    // lays out between queued events, so the extent is current.
    scroll = min(scroll, extent.lastOffset)
    switch event {
    case .key(let key) where key.kind != .release:
      apply(key)
    case .mouse(let mouse):
      switch mouse.kind {
      case .scroll(.down): scrollBy(Self.wheelRows)
      case .scroll(.up): scrollBy(-Self.wheelRows)
      default: break
      }
    default:
      break
    }
  }

  private func apply(_ key: Key) {
    if isQuitKey(key) {
      quitRequested = true
      return
    }
    // `G` comes with shift on a terminal that reports it.
    guard key.modifiers.isEmpty || key.modifiers == .shift else {
      return
    }
    let page = max(extent.viewportRows - 1, 1)
    switch key.code {
    case .down, .character("j"): scrollBy(1)
    case .up, .character("k"): scrollBy(-1)
    case .character(" ") where key.modifiers == .shift: scrollBy(-page)
    case .pageDown, .character(" "): scrollBy(page)
    case .pageUp, .character("b"): scrollBy(-page)
    case .character("c"): cycleDrawing()
    case .home, .character("g"): scroll = 0
    case .end, .character("G"): scroll = extent.lastOffset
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

// MARK: - Scrolling

/// What the last layout measured: the rows of the page and the rows the screen shows of
/// it, so scrolling stops at the end of the page and the dock knows whether more is below.
///
/// `ScrollView` reports neither the height of its content nor the offset it can reach, and
/// does not clamp the offset it is given, so the page measures both itself.
final class StatusPageExtent {
  var contentRows = 0
  var viewportRows = 0

  /// The greatest offset that still fills the viewport.
  var lastOffset: Int {
    max(contentRows - viewportRows, 0)
  }
}

/// The page's scroll view over one of its three docks: the dock with no scroll keys when
/// the page fits, the one that says more is below while rows lie past the screen, and the
/// one at the end. The page's height comes from the same pass, so the right dock shows on
/// the first frame.
private struct StatusPageFrame: Layout {
  let extent: StatusPageExtent
  let scroll: Int

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    TerminalSize(
      columns: proposal.width ?? subviews[0].sizeThatFits(proposal).columns,
      rows: proposal.height ?? subviews[0].sizeThatFits(proposal).rows)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let width = ProposedSize(width: bounds.size.columns, height: nil)
    // The probe records the page's height while the scroll view measures it.
    _ = subviews[0].sizeThatFits(ProposedSize(width: bounds.size.columns, height: nil))
    let fitsDockRows = subviews[1].sizeThatFits(width).rows
    let fits = extent.contentRows + fitsDockRows <= bounds.size.rows
    let dock: Int
    if fits {
      dock = 1
    } else {
      let rows = bounds.size.rows - subviews[2].sizeThatFits(width).rows
      dock = scroll >= max(extent.contentRows - rows, 0) ? 3 : 2
    }
    let dockRows = subviews[dock].sizeThatFits(width).rows
    let viewportRows = max(bounds.size.rows - dockRows, 0)
    extent.viewportRows = viewportRows
    subviews[0].place(
      at: bounds.origin,
      proposal: ProposedSize(width: bounds.size.columns, height: viewportRows))
    subviews[dock].place(
      at: TerminalPosition(
        column: bounds.origin.column, row: bounds.origin.row + viewportRows),
      proposal: ProposedSize(width: bounds.size.columns, height: dockRows))
  }
}

/// Records the rows the page measures, offered the width and any height.
private struct StatusPageProbe: Layout {
  let extent: StatusPageExtent

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let size = subviews[0].sizeThatFits(proposal)
    extent.contentRows = size.rows
    return size
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    subviews[0].place(at: bounds.origin, proposal: proposal)
  }
}
