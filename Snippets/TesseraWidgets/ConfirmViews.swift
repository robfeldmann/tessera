// The views pictured on the Confirm page: the keeper of the night house is asked to be sure.

import Tessera
import TesseraHarness

struct Resident: Identifiable {
  var name: String
  var id: String { name }
}

// snippet.ask
final class Supper: Application {
  var isAsking = false
  var note = "The otters are waiting."

  var body: some View {
    VStack(alignment: .leading) {
      Text(note)
      Button("Supper") { self.isAsking = true }.keyboardShortcut("s")
      Spacer()
      Confirm(
        "Feed all the otters now?",
        isPresented: Binding(get: { self.isAsking }, set: { self.isAsking = $0 }),
        action: "Feed"
      ) {
        self.note = "The otters are fed."
      }
    }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.item
final class Release: Application {
  var residents = ["Otter", "Badger", "Newt"].map { Resident(name: $0) }
  var leaving: Resident?

  var body: some View {
    VStack(alignment: .leading) {
      ForEach(residents) { resident in
        Button("Release \(resident.name)") { self.leaving = resident }
          .keyboardShortcut(String(resident.name.prefix(1)).lowercased())
      }
      Spacer()
      Confirm(
        item: Binding(get: { self.leaving }, set: { self.leaving = $0 }),
        action: "Release",
        role: .destructive,
        question: { "Release \($0.name) for good?" },
        perform: { resident in
          self.residents.removeAll { $0.id == resident.id }
        }
      )
    }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.fixed
final class Lockup: Application {
  var door: Resident? = Resident(name: "Loft")
  var note = ""

  var body: some View {
    VStack(alignment: .leading) {
      Text(note)
      Spacer()
      Confirm(
        "Lock up for the night?",
        item: Binding(get: { self.door }, set: { self.door = $0 }),
        action: "Lock"
      ) { door in
        self.note = "\(door.name) is locked."
      }
      .keyboardShortcut("l")
      .onCancel { self.note = "Left open." }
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

use("confirm-ask", 52, 7, after: ["key s"]) { Supper() }
use("confirm-destructive", 56, 8, after: ["key o"]) { Release() }
use("confirm-narrow", 28, 10, after: ["key o"]) { Release() }
use("confirm-key", 52, 5, after: []) { Lockup() }
use("confirm-gallery", 40, 11, after: ["key o"]) { Release() }
await HarnessCLI.main(registry: pages)
