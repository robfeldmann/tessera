import Tessera
import TesseraHarness
@_spi(Kinds) import TesseraWidgets

/// `SplitView` on both axes: a list beside a column of two panes, so one divider moves across
/// and the other down.
///
/// `Tab` moves between the two lists and the dividers, the arrows along a divider's axis move it
/// a cell, and `=` shares the two panes' cells as their default ideals do. A drag or a double
/// click does the same with the pointer, from the divider or, side by side, the column beside it.
///
/// `s` collapses and opens the list's pane, `l` the log's. Focus leaves a pane that collapses
/// under it for the next pane of its split, or for none where that pane takes none, until the
/// pane opens again. The last line shows the ideal each pane holds. `q` quits.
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
        VStack(spacing: 0) {
          Text("list")
          List {
            Item("api").id("api")
            Item("web").id("web")
          }
          .max(.lines(2))
        }
        SplitView(
          axis: .constant(.vertical),
          panes: Binding(get: { self.rows }, set: { self.rows = $0 })
        ) {
          Text("editor")
          VStack(spacing: 0) {
            Text("log")
            List {
              Item("12:00 api ready").id("api")
              Item("12:01 web ready").id("web")
            }
            .max(.lines(2))
          }
        }
      }
      Divider()
      Text(ideals)
      Text("arrows move  = reset  s list  l log  q")
    }
  }

  private var ideals: String {
    (columns + rows).map { "\($0.id.base) \($0.sizing.ideal)" }.joined(separator: "  ")
  }

  init() {}

  func apply(_ event: InputEvent) {
    guard case .key(let key) = event else {
      return
    }
    if isQuitKey(key) {
      quitRequested = true
    } else if key.code == .character("s") {
      columns[0].isCollapsed.toggle()
    } else if key.code == .character("l") {
      rows[1].isCollapsed.toggle()
    }
  }
}
