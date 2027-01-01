// The views pictured on the List and Item pages: the residents of the night house.

import Tessera
import TesseraHarness

struct Resident {
  var name: String
  var home: String
}

let residents = [
  Resident(name: "Otter", home: "River"),
  Resident(name: "Owl", home: "Barn"),
  Resident(name: "Badger", home: "Sett"),
  Resident(name: "Bat", home: "Loft"),
]

// snippet.rows
final class NightHouse: Application {
  var chosen = "Owl"

  var body: some View {
    List(selection: Binding(get: { self.chosen }, set: { self.chosen = $0 })) {
      ForEach(residents, id: \.name) { resident in
        Item(resident.name).detail(resident.home)
      }
    }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.answer
final class Supper: Application {
  var chosen = "Otter"
  var note = "Nobody has eaten."

  var body: some View {
    VStack(spacing: 1) {
      List(selection: chosen) {
        ForEach(residents, id: \.name) { Item($0.name) }
      }
      .onSelect { self.chosen = $0 }
      .onActivate { self.note = "\($0) has eaten." }
      Text(note)
    }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.scroll
final class Doors: Application {
  var door = 1

  var body: some View {
    VStack(spacing: 1) {
      List(selection: Binding(get: { self.door }, set: { self.door = $0 })) {
        ForEach(1...12, id: \.self) { Item("Door \($0)") }
      }
      .max(lines: 4)
      Text("Door \(door) is shut.")
    }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.headings
final class Visits: Application {
  var chosen: String?

  var body: some View {
    List(selection: Binding(get: { self.chosen }, set: { self.chosen = $0 })) {
      Text("Awake now")
      Item("Owl").id("owl")
      Item("Otter").id("otter")
      Text("Asleep")
      Item("Badger").id("badger")
    }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.empty
struct Escaped: View {
  var names: [String] = []

  var body: some View {
    List {
      ForEach(names, id: \.self) { Item($0) }
    }
    .empty("Nobody has escaped.")
  }
}
// snippet.end

// snippet.parts
struct Checks: View {
  var body: some View {
    List {
      Item("Doors").icon(.check).value("Shut").tone(.success)
      Item("Moat").icon(.warning).detail("The hippo is in it").value("Low").tone(.warning)
      Item("Lamps").icon(.moon).value("Dim")
    }
  }
}
// snippet.end

// snippet.keys
final class Jobs: Application {
  var chosen = "feed"
  var note = "Nothing done yet."

  var body: some View {
    VStack(spacing: 1) {
      List(selection: Binding(get: { self.chosen }, set: { self.chosen = $0 })) {
        Item("Feed the owls").hint("f").id("feed")
        Item("Lock the doors").hint("ctrl", "l").id("lock")
        Item("Wash the hippo").disabled().id("wash")
      }
      .keyBinding("f", label: "feed") { self.note = "The owls are fed." }
      .keyBinding("ctrl", "l", label: "lock") { self.note = "The doors are locked." }
      Text(note)
    }
  }

  func apply(_ event: InputEvent) {}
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

use("list-rows", 30, 4, after: []) { NightHouse() }
use("list-answer", 30, 6, after: ["key ArrowDown", "key Enter"]) { Supper() }
use("list-scroll", 30, 6, after: ["key End"]) { Doors() }
use("list-headings", 30, 5, after: []) { Visits() }
picture("list-empty", 30, 1) { Escaped() }
picture("item-parts", 40, 3) { Checks() }
use("item-keys", 40, 5, after: ["key f"]) { Jobs() }
card("list-card", 24, 4) {
  List(selection: "Owl") {
    ForEach(residents, id: \.name) { Item($0.name).detail($0.home) }
  }
  .onSelect { _ in }
}
card("item-card", 30, 1) {
  Item("Owl").icon(.moon).detail("Barn").value("Awake")
}
await HarnessCLI.main(registry: pages)
