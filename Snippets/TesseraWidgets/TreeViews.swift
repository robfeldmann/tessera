// The views pictured on the Tree page: where everyone sleeps in the menagerie.

import Tessera
import TesseraHarness

struct Place: Identifiable {
  var name: String
  var inside: [Self]?  // swiftlint:disable:this discouraged_optional_collection

  var id: String { name }
}

let menagerie = [
  Place(name: "Night house", inside: [Place(name: "Owl"), Place(name: "Bat")]),
  Place(name: "River bank", inside: [Place(name: "Otter"), Place(name: "Beaver")]),
  Place(name: "Sick bay", inside: []),
  Place(name: "Gate lodge"),
]

// snippet.places
final class Rounds: Application {
  var place: String?

  var body: some View {
    Tree(
      menagerie, children: \.inside,
      selection: Binding(get: { self.place }, set: { self.place = $0 })
    ) { place in
      TreeItem(place.name)
    }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.open
final class NightShift: Application {
  var open: Set<String> = ["Night house"]

  var body: some View {
    VStack(spacing: 1) {
      Tree(menagerie, children: \.inside) { TreeItem($0.name) }
        .expanded(Binding(get: { self.open }, set: { self.open = $0 }))
      Text("\(open.count) of 3 open")
    }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.start
struct FirstLook: View {
  var body: some View {
    Tree(menagerie, children: \.inside) { place in
      TreeItem(place.name).expanded(place.name == "River bank")
    }
  }
}
// snippet.end

// snippet.parts
struct Watch: View {
  var body: some View {
    Tree(menagerie, children: \.inside) { place in
      if place.name == "Sick bay" {
        TreeItem(place.name).icon(.warning).tone(.warning)
      } else if place.inside == nil {
        TreeItem(place.name).icon(.moon)
      } else {
        TreeItem(place.name).icon(.folder).expanded()
      }
    }
  }
}
// snippet.end

// snippet.activate
final class Visit: Application {
  var note = "Nobody visited."

  var body: some View {
    VStack(spacing: 1) {
      Tree(menagerie, children: \.inside) { TreeItem($0.name) }
        .onActivate { self.note = "Visited \($0)." }
      Text(note)
    }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.empty
struct Vacant: View {
  var places: [Place] = []

  var body: some View {
    Tree(places, children: \.inside) { TreeItem($0.name) }
      .empty("Nobody is in.")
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
  _ name: String, _ columns: Int, _ rows: Int, _ view: @escaping @MainActor () -> Content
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
func use<App: Application>(
  _ name: String, _ columns: Int, _ rows: Int, after steps: [String],
  _ app: @escaping @MainActor () -> App
) {
  let size = TerminalSize(columns: columns, rows: rows)
  pages.register(name, after: steps, viewports: [.custom(size)], make: app)
}

use("tree-places", 30, 6, after: ["key ArrowRight", "key ArrowDown"]) { Rounds() }
use("tree-open", 30, 8, after: []) { NightShift() }
picture("tree-start", 30, 6) { FirstLook() }
picture("tree-parts", 30, 8) { Watch() }
use("tree-activate", 30, 8, after: ["key ArrowRight", "key ArrowDown", "key Enter"]) {
  Visit()
}
picture("tree-empty", 30, 1) { Vacant() }
card("tree-card", 24, 6) {
  Tree(menagerie, children: \.inside) { place in
    TreeItem(place.name).expanded(place.name == "Night house")
  }
}
await HarnessCLI.main(registry: pages)
