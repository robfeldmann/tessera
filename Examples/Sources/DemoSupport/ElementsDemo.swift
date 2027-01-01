import Tessera
import TesseraHarness
import _KindCatalogue

/// `elements`: every state of the kind catalogue, one page of the reference at a time.
///
/// The tabs are the pages, and `[` and `]` or a click go from one to another. A page lists its
/// kinds' states one under another, each under its `kind/state` name, in the order the page's
/// catalogue file gives them; a page with no states yet says so. The wheel, the arrows and the
/// page keys scroll it, and `q` quits.
///
/// The states are inert, so they take no focus, key or click. A state that covers the screen is
/// not built, since it would hide the others: its name is followed by the program that shows it.
final class ElementsDemo: Demo {
  static let name = "elements"
  static let summary = "Every state of every kind, by page"
  static let views: [String] = []
  static let sources = ["DemoSupport/ElementsDemo.swift", "KindCatalogue"]
  static let minimum = TerminalSize(columns: 40, rows: 10)
  static let viewports: [Viewport] = [.desktop, .mobileScreen]

  /// One fixture per page, `elements/<page>`, opening on that page.
  static let fixtures: [DemoFixture<ElementsDemo>] = Catalogue.pages.indices.map(fixture)

  private var pageIndex: Int
  private var quitRequested = false

  private var page: Catalogue.Page {
    Catalogue.pages[pageIndex]
  }

  var isFinished: Bool {
    quitRequested
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      TabBar(
        selection: Binding(get: { self.pageIndex }, set: { self.pageIndex = $0 })
      ) {
        ForEach(Array(Catalogue.pages.indices), id: \.self) { index in
          Text(Catalogue.pages[index].title).tag(index)
        }
      }
      .tabBarStyle(.filled)
      Divider()
      ScrollView {
        VStack(alignment: .leading, spacing: 1) {
          if page.states.isEmpty {
            Text("No states yet.", style: Style(attributes: [.dim]))
          }
          ForEach(page.states, id: \.appName) { state in
            self.titled(state)
          }
        }
      }
      // Each page starts at its top.
      .id(pageIndex)
      Divider()
      KeyLegend()
    }
    .keyBinding("q", label: "quit") { self.quitRequested = true }
  }

  init() {
    pageIndex = 0
  }

  init(page: Int) {
    pageIndex = page
  }

  private static func fixture(page index: Int) -> DemoFixture<ElementsDemo> {
    DemoFixture("elements/\(Catalogue.pages[index].title.lowercased())") {
      ElementsDemo(page: index)
    }
  }

  func apply(_: InputEvent) {}

  private func titled(_ state: KindState) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Text("\(state.kind)/\(state.name)", style: Style(attributes: [.bold]))
      if state.coversScreen {
        Text("Covers the screen: \(state.appName)", style: Style(attributes: [.dim]))
      } else {
        // A state says its rows when its view alone does not, as with a menu, which is a
        // layer that takes no room, so the next state starts under it.
        state.view().frame(height: state.rows, alignment: .topLeading).inert()
      }
    }
  }
}
