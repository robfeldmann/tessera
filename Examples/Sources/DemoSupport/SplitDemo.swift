import Tessera
import TesseraHarness

/// `SplitView` on both axes: a list beside a column of two panes, so one divider moves across
/// and the other down.
///
/// `Tab` moves between the dividers, the arrows along a divider's axis move it a cell, and `=`
/// shares the two panes' cells as their default ideals do. A drag or a double click does the
/// same with the pointer, from the divider or the cell beside it. The last line shows the
/// ideal each pane holds. `q` quits.
final class SplitDemo: Demo {
  static let name = "split"
  static let minimum = TerminalSize(columns: 40, rows: 12)
  static let viewports: [Viewport] = [.desktop, .mobileScreen]
  static let fixtures: [DemoFixture<SplitDemo>] = []

  private var columns = [
    SplitViewPane(id: "list", sizing: SplitViewPaneSizing(minimum: 10, ideal: 20)),
    SplitViewPane(id: "work", sizing: SplitViewPaneSizing(minimum: 20, ideal: 59)),
  ]
  private var rows = [
    SplitViewPane(id: "editor", sizing: SplitViewPaneSizing(minimum: 3, ideal: 13)),
    SplitViewPane(id: "log", sizing: SplitViewPaneSizing(minimum: 3, ideal: 5)),
  ]
  private var quitRequested = false

  var isFinished: Bool {
    quitRequested
  }

  var body: some View {
    VStack(spacing: 0) {
      Text("Split")
      Divider()
      SplitView(panes: Binding(get: { self.columns }, set: { self.columns = $0 })) {
        Text("list")
        SplitView(
          axis: .constant(.vertical),
          panes: Binding(get: { self.rows }, set: { self.rows = $0 })
        ) {
          Text("editor")
          Text("log")
        }
      }
      Divider()
      Text(ideals)
      Text("Tab divider   arrows move   = reset   q")
    }
  }

  private var ideals: String {
    (columns + rows).map { "\($0.id.base) \($0.sizing.ideal)" }.joined(separator: "  ")
  }

  init() {}

  func apply(_ event: InputEvent) {
    guard case .key(let key) = event, isQuitKey(key) else {
      return
    }
    quitRequested = true
  }
}
