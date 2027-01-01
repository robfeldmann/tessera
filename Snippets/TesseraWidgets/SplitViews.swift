// The views pictured on the SplitView page: the keeper's animals beside what there is to say
// about each.

import Tessera
import TesseraHarness

// snippet.animals
struct Animals: View {
  var body: some View {
    SplitView(sizes: [0.4, 0.6]) {
      VStack {
        Text("Hare")
        Text("Octopus")
        Text("Owl")
      }
      Text("Eight arms, three hearts, and the keys to its own tank.")
    }
  }
}
// snippet.end

// snippet.moves
final class Menagerie: Application {
  var sizes = [0.3, 0.7]

  var body: some View {
    SplitView(sizes: Binding(get: { self.sizes }, set: { self.sizes = $0 })) {
      VStack {
        Text("Hare")
        Text("Octopus")
        Text("Owl")
      }
      Text("Eats carrots, and then more carrots.")
    }
    .minimum(.characters(10))
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.panes
final class Aquarium: Application {
  var panes = [
    SplitViewPane(id: "tanks", sizing: SplitViewPaneSizing(minimum: 10, ideal: 12)),
    SplitViewPane(id: "notes", sizing: SplitViewPaneSizing(minimum: 12, ideal: 22)),
  ]

  var body: some View {
    SplitView(panes: Binding(get: { self.panes }, set: { self.panes = $0 })) {
      VStack {
        Text("Octopus")
        Text("Goldfish")
      }
      Text("The octopus visits the goldfish at night.")
    }
    .keyBinding("t", label: "tanks") { self.panes[0].isCollapsed.toggle() }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.height
struct Report: View {
  var body: some View {
    SplitView(.vertical, sizes: [0.5, 0.5]) {
      Text("Before: one octopus, five goldfish")
      Text("After: one octopus")
    }
    .height(.lines(7))
  }
}
// snippet.end

// snippet.inset
struct Halves: View {
  var body: some View {
    SplitView(sizes: [0.5, 0.5]) {
      Text("Hare, fed")
      Text("Owl, hungry")
    }
    .inset()
  }
}
// snippet.end

// snippet.gutter
struct Tiles: View {
  var body: some View {
    SplitView {
      Text("Hare")
      Text("Octopus")
    }
    .splitViewStyle(.gutter)
  }
}
// snippet.end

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
  _ name: String, _ columns: Int, _ rows: Int,
  _ view: @escaping @MainActor () -> Content
) {
  let size = TerminalSize(columns: columns, rows: rows)
  pages.register(name, viewports: [.custom(size)]) { Page(view()) }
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

@MainActor
func app<App: Application>(
  _ name: String, _ columns: Int, _ rows: Int,
  _ app: @escaping @MainActor () -> App
) {
  let size = TerminalSize(columns: columns, rows: rows)
  pages.register(name, viewports: [.custom(size)]) { app() }
}

picture("split-animals", 40, 6) { Animals() }
app("split-moves", 40, 5) { Menagerie() }
// As Shift and Right leave it.
app("split-moved", 40, 5) {
  let app = Menagerie()
  app.sizes = [0.43, 0.57]
  return app
}
app("split-panes", 38, 5) { Aquarium() }
// As `t` leaves it.
app("split-panes-collapsed", 38, 5) {
  let app = Aquarium()
  app.panes[0].isCollapsed = true
  return app
}
picture("split-height", 38, 7) { Report() }
picture("split-inset", 32, 3) { Halves() }
picture("split-gutter", 30, 3) { Tiles() }
card("split-card", 36, 6) { Animals() }
await HarnessCLI.main(registry: pages)
