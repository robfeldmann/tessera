// The views pictured on the SearchPanel page: the keepers of the night house look things up.

import Tessera
import TesseraHarness

struct Resident {
  var name: String
  var home: String
  var note: String
}

let residents = [
  Resident(name: "Otter", home: "River", note: "Awake since dusk."),
  Resident(name: "Owl", home: "Barn", note: "Out hunting."),
  Resident(name: "Badger", home: "Sett", note: "Digging again."),
  Resident(name: "Bat", home: "Loft", note: "Hanging about."),
]

// snippet.open
final class NightHouse: Application {
  var isChoosing = true
  var note = "Nobody chosen."

  var body: some View {
    VStack(alignment: .leading) {
      Text(note)
      Button("Find") { self.isChoosing = true }
      if isChoosing {
        SearchPanel(
          items: residents.map {
            SearchPanelItem($0.name, value: $0.name).detail($0.home)
          }
        )
        .title("Residents")
        .placeholder("Search residents")
        .onActivate { name in
          self.note = "\(name) it is."
          self.isChoosing = false
        }
        .onClose { self.isChoosing = false }
      }
      Spacer()
    }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.preview
final class Notes: Application {
  var chosen = "Owl"

  var body: some View {
    SearchPanel(
      items: residents.map { SearchPanelItem($0.name, value: $0.name) },
      selection: Binding(get: { self.chosen }, set: { self.chosen = $0 })
    ) {
      Text(residents.first { $0.name == chosen }?.note ?? "")
    }
    .title("Night notes")
    .placeholder("Search residents")
    .size(.lg)
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.actions
final class Rounds: Application {
  var names = residents.map(\.name)
  var fed: [String] = []

  var body: some View {
    SearchPanel(items: names.map { SearchPanelItem($0, value: $0) })
      .title("Rounds")
      .placeholder("Search residents")
      .current(fed)
      .actions([
        SearchPanelAction("Feed", role: .primary) { name in self.fed.append(name) }
          .keyboardShortcut("enter"),
        SearchPanelAction("Release", role: .destructive) { name in
          self.names.removeAll { $0 == name }
        }
        .keyboardShortcut("ctrl", "r"),
        SearchPanelAction("Start over") { self.fed = [] }
          .keyboardShortcut("ctrl", "n"),
      ])
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.keys
final class Desk: Application {
  var isWide = false
  var quitRequested = false

  var isFinished: Bool { quitRequested }

  var body: some View {
    SearchPanel(items: residents.map { SearchPanelItem($0.name, value: $0.name) })
      .title("Front desk")
      .size(isWide ? .screen : .md)
      .keyBinding("ctrl", "o", label: "widen") { self.isWide.toggle() }
      .keyBinding("ctrl", "q", label: "quit") { self.quitRequested = true }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.matched
final class Archive: Application {
  var query = ""
  var found = (query: "", names: residents.map(\.name))

  var body: some View {
    SearchPanel(items: found.names.map { SearchPanelItem($0, value: $0) })
      .title("Archive")
      .placeholder("Search residents")
      .query(Binding(get: { self.query }, set: { self.query = $0 }))
      .matched(to: found.query)
      .onEdit { text in self.search(text) }
  }

  func search(_ text: String) {
    // A database would answer later. The panel waits for the rows of its own text.
    let names = residents.map(\.name)
    found = (
      text,
      text.isEmpty ? names : names.filter { $0.lowercased().contains(text.lowercased()) }
    )
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.columns
final class Weights: Application {
  var body: some View {
    SearchPanel(items: [
      SearchPanelItem("Otter", value: "otter").facts("8.2 kg", "fish"),
      SearchPanelItem("Owl", value: "owl").facts("0.5 kg", "mice"),
      SearchPanelItem("Badger", value: "badger").facts("11.0 kg", "worms"),
    ])
    .title("Weights")
    .placeholder("Search residents")
    .columns {
      SearchPanelColumn("Weight").trailing().priority(1)
      SearchPanelColumn("Eats")
    }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.sections
final class Homes: Application {
  var body: some View {
    SearchPanel(items: [
      SearchPanelItem("Otter", value: "otter").section("Water"),
      SearchPanelItem("Newt", value: "newt").section("Water"),
      SearchPanelItem("Owl", value: "owl").section("Air"),
      SearchPanelItem("Bat", value: "bat").section("Air"),
    ])
    .title("Homes")
    .placeholder("Search residents")
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.tree
final class Grounds: Application {
  var expanded: Set = ["barn"]

  var body: some View {
    SearchPanel(items: [
      SearchPanelItem("Barn", value: "barn").children([
        SearchPanelItem("Loft", value: "loft"),
        SearchPanelItem("Stalls", value: "stalls"),
      ]),
      SearchPanelItem("Pond", value: "pond").children([
        SearchPanelItem("Jetty", value: "jetty")
      ]),
      SearchPanelItem("Gate", value: "gate"),
    ])
    .title("Grounds")
    .placeholder("Search places")
    .expanded(Binding(get: { self.expanded }, set: { self.expanded = $0 }))
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.scopes
final class Register: Application {
  enum Shift { case all, awake }

  var home: String?
  var shift = Shift.all

  var shown: [Resident] {
    residents.filter { resident in
      (home == nil || resident.home == home)
        && (shift == .all || resident.note == "Awake since dusk.")
    }
  }

  var body: some View {
    SearchPanel(items: shown.map { SearchPanelItem($0.name, value: $0.name) })
      .title("Register")
      .placeholder("Search residents")
      .size(.lg)
      .scopes(
        selection: Binding(get: { self.home }, set: { self.home = $0 }),
        items: [SearchPanelScope("Everywhere", value: nil)]
          + residents.map { SearchPanelScope($0.home, value: $0.home) }
      )
      .tabs(
        selection: Binding(get: { self.shift }, set: { self.shift = $0 }),
        items: [
          SearchPanelTab("All", value: .all),
          SearchPanelTab("Awake", value: .awake),
        ])
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.question
final class Release: Application {
  var names = residents.map(\.name)

  var body: some View {
    SearchPanel(items: names.map { SearchPanelItem($0, value: $0) })
      .title("Release")
      .placeholder("Search residents")
      .actions([
        SearchPanelAction(
          "Release", role: .destructive,
          confirm: { name in "Release \(name)?" },
          action: { name in self.names.removeAll { $0 == name } }
        )
        .keyboardShortcut("ctrl", "r")
      ])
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

use("searchpanel-open", 64, 14, after: []) { NightHouse() }
use("searchpanel-preview", 100, 16, after: []) { Notes() }
use("searchpanel-actions", 64, 14, after: ["key Enter"]) { Rounds() }
use("searchpanel-matched", 64, 14, after: ["type b"]) { Archive() }
use("searchpanel-columns", 64, 14, after: []) { Weights() }
use("searchpanel-sections", 64, 14, after: []) { Homes() }
use("searchpanel-tree", 64, 14, after: []) { Grounds() }
use("searchpanel-scopes", 100, 14, after: []) { Register() }
use("searchpanel-question", 64, 14, after: ["key Control+r"]) { Release() }
card("searchpanel-card", 40, 11) {
  SearchPanel(items: residents.map { SearchPanelItem($0.name, value: $0.name) })
    .placeholder("Search residents")
}
await HarnessCLI.main(registry: pages)
