import Tessera
import TesseraHarness
@_spi(Kinds) import TesseraWidgets

/// `status-page`: a service's deploy status, read-only, built from the nineteen kinds of
/// milestone 1 the way an app author writes a page.
///
/// The page has the guide's shape: a head row (the service, its environment and region, the
/// rollout's badge, the people on call), the stats strip, the recent deploys beside the card
/// of the deploy in flight, the resources and the incidents, and the status strip in the dock
/// with the facts on the left and the key legend on the right. `j` and `k` or down and up
/// scroll a page taller than the screen, and the dock says when more lies below; `q` quits.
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

  private let extent = StatusPageExtent()
  private var scroll = 0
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
      StatusPageDock(scroll: .none)
      StatusPageDock(scroll: .moreBelow)
      StatusPageDock(scroll: .atEnd)
    }
  }

  init() {}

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
    case .down, .character("j"): scrollBy(1)
    case .up, .character("k"): scrollBy(-1)
    default: break
    }
  }

  private func scrollBy(_ rows: Int) {
    scroll = min(max(scroll + rows, 0), extent.lastOffset)
  }
}

// MARK: - Scrolling

/// What the last layout measured: the rows of the page and the rows the screen shows of
/// it, so scrolling stops at the end of the page and the dock knows whether more is below.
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
