// The views pictured on the Toggle page: the switches and boxes by the door of the night
// house.

import Tessera
import TesseraHarness

// snippet.lamps
final class Lamps: Application {
  var isLit = false
  var isHeated = true

  var body: some View {
    VStack(spacing: 1) {
      Toggle("Night lamp", isOn: Binding(get: { self.isLit }, set: { self.isLit = $0 }))
      Toggle(
        "Heat lamp", isOn: Binding(get: { self.isHeated }, set: { self.isHeated = $0 }))
    }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.answer
final class Visitors: Application {
  var allowsFlash = false
  var answer = "Nothing has changed."

  var body: some View {
    VStack(spacing: 1) {
      Toggle("Flash photos", isOn: allowsFlash)
        .hint("The owl minds")
        .onChange { isOn in
          self.answer = isOn ? "The owl has been warned." : "The owl relaxes."
          self.allowsFlash = isOn
        }
      Text(answer)
    }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.boxes
struct Packing: View {
  var body: some View {
    VStack {
      Toggle("Carrots", isOn: .constant(true))
      Toggle("Crickets", isOn: .constant(false))
    }
    .toggleStyle(.checkbox)
  }
}
// snippet.end

// snippet.styles
struct Shutters: View {
  var body: some View {
    VStack(spacing: 1) {
      Toggle("Radio", isOn: .constant(true))
        .toggleStyle(.compactSwitch)
      Toggle("Shutters", isOn: .constant(false))
        .labels(off: "Open", on: "Shut")
        .toggleStyle(.segmented)
    }
  }
}
// snippet.end

// snippet.mixed
struct Enclosure: Identifiable {
  let id: String
  var isLocked: Bool
}

final class Gates: Application {
  var enclosures = [
    Enclosure(id: "Aviary", isLocked: true),
    Enclosure(id: "Goat pen", isLocked: false),
  ]

  var body: some View {
    let all = Binding(get: { self.enclosures }, set: { self.enclosures = $0 })
    VStack {
      Toggle("Lock every gate", sources: all, isOn: \.isLocked)
      ForEach(enclosures) { gate in
        Toggle(gate.id, isOn: self.locked(gate.id))
          .padding(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 0))
      }
    }
    .toggleStyle(.checkbox)
  }

  func locked(_ id: String) -> Binding<Bool> {
    Binding(
      get: { self.enclosures.first { $0.id == id }?.isLocked ?? false },
      set: { isLocked in
        guard let index = self.enclosures.firstIndex(where: { $0.id == id }) else {
          return
        }
        self.enclosures[index].isLocked = isLocked
      })
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.disabled
struct Moat: View {
  var body: some View {
    Toggle("Fill the moat", isOn: .constant(false))
      .disabled(reason: "The hippo is in it")
  }
}
// snippet.end

// snippet.own
struct LampToggleStyle: ToggleStyle, Equatable {
  func makeBody(configuration: Configuration) -> some View {
    let marksLamp = configuration.isFocused && configuration.label == nil
    VStack(alignment: .leading, spacing: 0) {
      HStack(alignment: .top, spacing: 1) {
        Text(configuration.isMixed ? "-" : configuration.isOn ? "●" : "○")
          .bold(marksLamp)
          .underline(marksLamp)
        if let label = configuration.label {
          Text(label)
            .bold(configuration.isFocused)
            .underline(configuration.isFocused)
        }
        if !configuration.isEnabled {
          Text("(off limits)")
        }
      }
      if let hint = configuration.hint {
        Text(hint).italic()
      }
    }
  }
}

struct Beacons: View {
  var body: some View {
    VStack {
      Toggle("Gatehouse", isOn: .constant(true))
      Toggle("Boat shed", isOn: .constant(false))
    }
    .toggleStyle(LampToggleStyle())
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

use("toggle-lamps", 30, 3, after: []) { Lamps() }
use("toggle-on", 30, 3, after: ["key Space"]) { Lamps() }
use("toggle-answer", 30, 4, after: []) { Visitors() }
use("toggle-answered", 30, 4, after: ["key Enter"]) { Visitors() }
picture("toggle-boxes", 20, 2) { Packing() }
picture("toggle-styles", 30, 3) { Shutters() }
use("toggle-mixed", 30, 3, after: []) { Gates() }
use("toggle-all", 30, 3, after: ["key Space"]) { Gates() }
picture("toggle-disabled", 30, 2) { Moat() }
picture("toggle-own", 20, 2) { Beacons() }
card("toggle-card", 24) {
  VStack(spacing: 1) {
    Toggle("Night lamp", isOn: .constant(true))
    Toggle("Heat lamp", isOn: .constant(false))
  }
}
await HarnessCLI.main(registry: pages)
