// The views pictured on the Overlay page: the keeper of the night house takes notes.

import Tessera
import TesseraHarness

struct Resident: Identifiable {
  var name: String
  var note: String
  var id: String { name }
}

let residents = [
  Resident(name: "Otter", note: "Ate two herring at dusk."),
  Resident(name: "Newt", note: "Back before sunrise."),
  Resident(name: "Badger", note: "Digging under the gate."),
]

// snippet.card
final class Intake: Application {
  var isAdding = true
  var name = ""

  var body: some View {
    VStack(alignment: .leading) {
      Button("New resident") { self.isAdding = true }.keyboardShortcut("n")
      Spacer()
      Overlay(
        "New resident",
        isPresented: Binding(get: { self.isAdding }, set: { self.isAdding = $0 }),
        size: .sm
      ) {
        Field("Name") {
          Input(text: Binding(get: { self.name }, set: { self.name = $0 }))
        }
      } foot: {
        Button("Add", role: .primary) { self.isAdding = false }
          .keyboardShortcut("enter")
        Button("Cancel") { self.isAdding = false }
          .keyboardShortcut("esc")
      }
    }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.side
final class Rota: Application {
  var isShowing = true

  var body: some View {
    VStack(alignment: .leading) {
      Text("Night house")
      Button("Rota") { self.isShowing = true }.keyboardShortcut("r")
      Spacer()
      Overlay(
        "Rota",
        isPresented: Binding(get: { self.isShowing }, set: { self.isShowing = $0 }),
        side: .trailing, size: .sm
      ) {
        Text("22:00 Otters")
        Text("02:00 Owl")
        Text("05:00 Badger")
      }
      .modal(false)
    }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.drawer
struct Supplies: View {
  var body: some View {
    Overlay("Supplies", side: .bottom) {
      Text("Herring: 14")
      Text("Straw: 3 bales")
    }
    .overlayStyle(.inset)
  }
}
// snippet.end

// snippet.size
struct Notice: View {
  let size: OverlaySize

  var body: some View {
    Overlay("Quiet hours", size: size) {
      Text("The bats sleep until dusk.")
    }
  }
}
// snippet.end

// snippet.item
final class Register: Application {
  var chosen: Resident?
  var fed: Set<String> = []

  var body: some View {
    VStack(alignment: .leading) {
      ForEach(residents) { resident in
        Button(resident.name) { self.chosen = resident }
          .keyboardShortcut(String(resident.name.prefix(1)).lowercased())
      }
      Spacer()
      Overlay(
        item: Binding(get: { self.chosen }, set: { self.chosen = $0 }),
        title: { $0.name },
        size: .sm,
        content: { resident in
          Text(resident.note)
        },
        foot: { resident in
          Button("Feed", role: .primary) {
            self.fed.insert(resident.name)
            self.chosen = nil
          }
          .keyboardShortcut("enter")
        }
      )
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

use("overlay-card", 52, 12, after: []) { Intake() }
use("overlay-side", 72, 9, after: []) { Rota() }
picture("overlay-drawer", 44, 9) { Supplies() }
picture("overlay-sm", 68, 7) { Notice(size: .sm) }
picture("overlay-full", 68, 7) { Notice(size: .full) }
use("overlay-item", 52, 11, after: ["key o"]) { Register() }
picture("overlay-gallery", 40, 11) { Notice(size: .fraction(0.85)) }
await HarnessCLI.main(registry: pages)
