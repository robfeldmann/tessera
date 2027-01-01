// The views pictured on the Picker page: the choices of the night house.

import Tessera
import TesseraHarness

enum Lighting { case dusk, moonlight, starlight }

// snippet.menu
final class Habitat: Application {
  var lighting = Lighting.dusk

  var body: some View {
    Picker(
      "Lighting",
      selection: Binding(get: { self.lighting }, set: { self.lighting = $0 }),
      options: [
        PickerOption("Dusk", value: Lighting.dusk),
        PickerOption("Moonlight", value: Lighting.moonlight),
        PickerOption("Starlight", value: Lighting.starlight),
      ])
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.answer
final class Rounds: Application {
  var keeper = "Ada"
  var note = "Nobody has been told."

  var body: some View {
    VStack(spacing: 1) {
      Picker("Keeper", selection: keeper, options: ["Ada", "Bram", "Cleo"])
        .onChange { name in
          self.keeper = name
          self.note = "\(name) has the night rounds."
        }
        .pickerStyle(.radioGroup)
      Text(note)
    }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.segments
struct Doors: View {
  var body: some View {
    Picker("Doors", selection: "Shut", options: ["Shut", "Ajar", "Open"])
      .pickerStyle(.segmented)
  }
}
// snippet.end

// snippet.search
final class Kitchen: Application {
  var food: String?

  var body: some View {
    Picker(
      "Supper",
      selection: Binding(get: { self.food }, set: { self.food = $0 }),
      options: ["Beetles", "Crickets", "Mealworms", "Mice", "Plums"]
    )
    .placeholder("Choose a food")
    .searchable()
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.options
final class Residents: Application {
  var body: some View {
    Picker(
      "Visit",
      selection: "owl",
      options: [
        PickerOption("Owl", value: "owl").group("Birds").hint("Awake late"),
        PickerOption("Nightjar", value: "nightjar").group("Birds"),
        PickerOption("Bat", value: "bat").group("Others").disabled(reason: "Asleep"),
        PickerOption("Aye-aye", value: "aye-aye").group("Others"),
      ])
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.small
struct Sorting: View {
  var body: some View {
    VStack {
      HStack(spacing: 1) {
        Text("Sorted by")
        Picker(selection: "Name", options: ["Name", "Age"])
          .controlSize(.sm)
      }
      HStack(spacing: 1) {
        Text("Grouped by")
        Picker(selection: "Habitat", options: ["Habitat", "Diet"])
          .pickerStyle(.quietMenu)
      }
    }
  }
}
// snippet.end

// snippet.disabled
struct Moat: View {
  var body: some View {
    Picker("Moat", selection: "Full", options: ["Full", "Drained"])
      .disabled(reason: "The hippo is in it")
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

use("picker-menu", 30, 6, after: []) { Habitat() }
use("picker-open", 30, 6, after: ["key Enter"]) { Habitat() }
use("picker-radio", 30, 6, after: []) { Rounds() }
use("picker-answered", 30, 6, after: ["key ArrowDown"]) { Rounds() }
picture("picker-segments", 30, 1) { Doors() }
use("picker-search", 30, 6, after: ["key Enter", "type m"]) { Kitchen() }
use("picker-options", 30, 9, after: ["key Enter"]) { Residents() }
picture("picker-small", 30, 2) { Sorting() }
picture("picker-disabled", 30, 2) { Moat() }
card("picker-card", 24) {
  Picker("Doors", selection: "Ajar", options: ["Shut", "Ajar", "Open"])
    .pickerStyle(.radioGroup)
}
await HarnessCLI.main(registry: pages)
