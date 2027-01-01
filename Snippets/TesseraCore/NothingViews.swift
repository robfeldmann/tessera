// The views pictured on the EmptyView page: more of the keeper's reminders that
// BoxViews.swift starts.
import Tessera
import TesseraHarness

// snippet.warning
enum Whereabouts {
  case hiding, home
}

struct Warning: View {
  let whereabouts: Whereabouts

  var body: some View {
    switch whereabouts {
    case .home: EmptyView()
    case .hiding: Text("Find it before lunch!")
    }
  }
}

struct Chameleon: View {
  let whereabouts: Whereabouts

  var body: some View {
    VStack(spacing: 1) {
      Text("Chameleon")
      Warning(whereabouts: whereabouts)
      Text("Eats: crickets")
    }
  }
}
// snippet.end

// snippet.blank
struct BlankWarning: View {
  var body: some View {
    VStack(spacing: 1) {
      Text("Chameleon")
      Text("")
      Text("Eats: crickets")
    }
  }
}
// snippet.end

struct Compared: View {
  var body: some View {
    HStack(spacing: 2) {
      Box(title: "EmptyView") { Chameleon(whereabouts: .home) }
      Box(title: "Empty text") { BlankWarning() }
    }
  }
}

final class Page<Content: View>: Application {
  let body: Content

  init(_ body: Content) {
    self.body = body
  }

  func apply(_ event: InputEvent) {}
}

var pages = ApplicationRegistry()

@MainActor
func picture<Content: View>(
  _ name: String, _ columns: Int, _ rows: Int, after steps: [String] = [],
  _ view: @escaping @MainActor () -> Content
) {
  let size = TerminalSize(columns: columns, rows: rows)
  pages.register(name, after: steps, viewports: [.custom(size)]) { Page(view()) }
}

// The picture of a view in the gallery, centered in 40 by 11 cells, the shape of a card. Only
// a view that fills the room it gets needs a size.
@MainActor
func card<Content: View>(
  _ name: String, _ columns: Int? = nil, _ rows: Int? = nil,
  _ view: @escaping @MainActor () -> Content
) {
  picture(name, 40, 11) {
    view()
      .frame(width: columns, height: rows)
      .frame(width: 40, height: 11, alignment: .center)
  }
}

picture("emptyview-gap", 38, 7) { Compared() }
card("emptyview-card", 38, 7) { Compared() }
await HarnessCLI.main(registry: pages)
