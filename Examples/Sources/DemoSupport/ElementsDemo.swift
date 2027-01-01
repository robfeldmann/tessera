import Tessera
import TesseraHarness
import _KindCatalogue

/// `elements`: every state of the kind catalogue, one page of the reference at a time.
///
/// A page lists its kinds' states one under another, each under its `kind/state` name, in
/// the order the page's catalogue file gives them; a page with no states yet says so. The
/// head row names the page and its place among the pages, the strip under it names every
/// page with the shown one in brackets, and the bottom row lists the keys: `[` and `]` switch
/// pages, `ArrowDown` or `j` and `ArrowUp` or `k` bring the next or the previous state to the
/// top, `Home` returns to the page's first state, and `q` quits. The states are inert, so they
/// take no focus, key or click, and the page's own keys are declared with `keyBinding`. A
/// state that covers the screen is not built, since it would hide the others: its name is
/// followed by the program that shows it.
final class ElementsDemo: Demo {
  static let name = "elements"
  static let summary = "Every state of every kind, by page"
  static let views = ["Kind catalogue"]
  static let sources = ["DemoSupport/ElementsDemo.swift", "KindCatalogue"]
  static let minimum = TerminalSize(columns: 40, rows: 10)
  static let viewports: [Viewport] = [.desktop, .mobileScreen]

  /// One fixture per page, `elements/<page>`, opening on that page.
  static let fixtures: [DemoFixture<ElementsDemo>] = Catalogue.pages.indices.map(fixture)

  private var pageIndex: Int
  private var firstState = 0
  private var quitRequested = false

  private var page: Catalogue.Page {
    Catalogue.pages[pageIndex]
  }

  var isFinished: Bool {
    quitRequested
  }

  var body: some View {
    let page = page
    let states = page.states.dropFirst(firstState)
    return VStack(spacing: 0) {
      Text(
        "elements · \(page.title) · page \(pageIndex + 1) of \(Catalogue.pages.count)",
        style: Style(attributes: [.bold]))
      Text(strip)
      Divider()
      // The page moves by dropping states, so the scroll view only clips: a binding that
      // refuses every move leaves the keys to the program, whose own are declared on the
      // root.
      ScrollView(
        offset: Binding(get: { TerminalPosition(column: 0, row: 0) }, set: { _ in })
      ) {
        VStack(alignment: .leading, spacing: 1) {
          if page.states.isEmpty {
            Text("No states yet.", style: Style(attributes: [.dim]))
          }
          ForEach(Array(states), id: \.appName) { state in
            VStack(alignment: .leading, spacing: 0) {
              Text("\(state.kind)/\(state.name)", style: Style(attributes: [.bold]))
              if state.coversScreen {
                Text(
                  "Covers the screen: \(state.appName)", style: Style(attributes: [.dim]))
              } else {
                // A state says its rows when its view alone does not, as with a menu, which
                // is a layer that takes no room, so the next state starts under it.
                state.view().frame(height: state.rows, alignment: .topLeading).inert()
              }
            }
          }
        }
      }
      .scrollIndicators(.hidden)
      Divider()
      Text("[ ] page  ↑↓ jk state  Home top  q quit", style: Style(attributes: [.dim]))
    }
    .keyBinding("down", label: "next state") { self.moveState(by: 1) }
    .keyBinding("j", label: "next state") { self.moveState(by: 1) }
    .keyBinding("up", label: "previous state") { self.moveState(by: -1) }
    .keyBinding("k", label: "previous state") { self.moveState(by: -1) }
    .keyBinding("home", label: "first state") { self.firstState = 0 }
  }

  /// Every page's title, the shown one in brackets.
  private var strip: String {
    Catalogue.pages.indices.map { index in
      index == pageIndex
        ? "[\(Catalogue.pages[index].title)]" : Catalogue.pages[index].title
    }
    .joined(separator: " ")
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
    let pages = Catalogue.pages.count
    switch key.code {
    case .character("]"): turn(to: (pageIndex + 1) % pages)
    case .character("["): turn(to: (pageIndex + pages - 1) % pages)
    default: break
    }
  }

  private func moveState(by delta: Int) {
    firstState = min(max(firstState + delta, 0), max(0, page.states.count - 1))
  }

  private func turn(to index: Int) {
    pageIndex = index
    firstState = 0
  }
}
