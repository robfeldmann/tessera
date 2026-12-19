import KindCatalogue
import Tessera
import TesseraHarness

/// `elements`: every state of the kind catalogue, one page of the reference at a time.
///
/// A page lists its kinds' states one under another, each under its `kind/state` name, in
/// the order the page's catalogue file gives them; a page with no states yet says so. The
/// head row names the page and its place among the nine, the strip under it names every
/// page with the shown one in brackets, and the bottom row lists the keys: `[` and `]` switch
/// pages, `ArrowDown` or `j` and `ArrowUp` or `k` bring the next or the previous state to the
/// top, `Home` returns to the page's first state, and `q` quits. The states are inert, so they
/// take no focus, key or click and every key reaches the program.
final class ElementsDemo: Demo {
  static let name = "elements"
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
      ScrollView {
        VStack(alignment: .leading, spacing: 1) {
          if page.states.isEmpty {
            Text("No states yet.", style: Style(attributes: [.dim]))
          }
          ForEach(Array(states), id: \.appName) { state in
            VStack(alignment: .leading, spacing: 0) {
              Text("\(state.kind)/\(state.name)", style: Style(attributes: [.bold]))
              state.view().inert()
            }
          }
        }
      }
      Divider()
      Text("[ ] page  ↑↓ jk state  Home top  q quit", style: Style(attributes: [.dim]))
    }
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
    case .down, .character("j"):
      firstState = min(firstState + 1, max(0, page.states.count - 1))
    case .up, .character("k"): firstState = max(0, firstState - 1)
    case .home: firstState = 0
    default: break
    }
  }

  private func turn(to index: Int) {
    pageIndex = index
    firstState = 0
  }
}
