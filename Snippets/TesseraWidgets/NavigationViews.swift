// The views pictured on the NavigationStack page: the keeper's rounds, one house at a time.

import Tessera
import TesseraHarness

// snippet.push
struct Rounds: View {
  let path: Binding<[String]>

  var body: some View {
    VStack(spacing: 0) {
      NavigationStack(path: path) {
        Text("Rounds").bold()
        Button("Aviary") { path.wrappedValue.append("Aviary") }
          .keyboardShortcut("a")
        Button("Aquarium") { path.wrappedValue.append("Aquarium") }
          .keyboardShortcut("q")
      } destination: { house in
        Text(house).bold()
        Text("All present, one asleep.")
      }
      KeyLegend()
    }
  }
}
// snippet.end

// snippet.deep
struct Door: Hashable {
  let depth: Int
  let name: String
}

struct CatHunt: View {
  let path: Binding<[Door]>

  var body: some View {
    VStack(spacing: 0) {
      NavigationStack(path: path) {
        Text("Rounds").bold()
        Button("Find the cat") {
          path.wrappedValue = [
            Door(depth: 1, name: "Barn"),
            Door(depth: 2, name: "Hayloft"),
            Door(depth: 3, name: "Boot"),
          ]
        }
        .keyboardShortcut("c")
      } destination: { door in
        Text("\(door.name), \(door.depth) deep").bold()
        if door.name == "Boot" {
          Text("The cat. It was not lost.")
        }
        Button("Back to the barn") {
          path.wrappedValue = Array(path.wrappedValue.prefix(1))
        }
        .keyboardShortcut("b")
        .disabled(door.depth == 1)
      }
      KeyLegend()
    }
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
    view().frame(width: columns, height: rows).frame(
      width: 40, height: 11, alignment: .center)
  }
}

// An app holds the path, so a key press can push a screen and go back.
final class Walk: Application {
  var path: [String] = []

  var body: some View {
    Rounds(path: Binding(get: { self.path }, set: { self.path = $0 }))
  }

  func apply(_ event: InputEvent) {}
}

final class Hunt: Application {
  var path: [Door] = []

  var body: some View {
    CatHunt(path: Binding(get: { self.path }, set: { self.path = $0 }))
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
func walk(_ name: String, after steps: [String] = []) {
  let size = TerminalSize(columns: 30, rows: 5)
  pages.register(name, after: steps, viewports: [.custom(size)]) { Walk() }
}

@MainActor
func hunt(_ name: String, after steps: [String] = []) {
  let size = TerminalSize(columns: 30, rows: 5)
  pages.register(name, after: steps, viewports: [.custom(size)]) { Hunt() }
}

walk("navigation-root")
walk("navigation-pushed", after: ["key a"])
hunt("navigation-deep", after: ["key c"])
hunt("navigation-barn", after: ["key c", "key b"])
card("navigation-card", 30, 5) { Rounds(path: .constant(["Aviary"])) }
await HarnessCLI.main(registry: pages)
