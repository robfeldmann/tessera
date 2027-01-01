// The views pictured on the KeyLegend page: more of the keeper's reminders that
// BoxViews.swift starts.

import Tessera
import TesseraHarness

// snippet.legend
struct Reminder: View {
  let done: () -> Void
  let snooze: () -> Void
  let quit: () -> Void

  var body: some View {
    VStack(spacing: 1) {
      Text("Feed the octopus")
      KeyLegend()
    }
    .keyBinding("enter", label: "done", priority: 520, action: done)
    .keyBinding("s", label: "snooze", priority: 510, action: snooze)
    .keyBinding("q", label: "quit", priority: 530, action: quit)
  }
}
// snippet.end

// snippet.tabstops
struct Supper: View {
  let isOwlFed: Binding<Bool>
  let food: Binding<String>

  var body: some View {
    VStack(spacing: 1) {
      Toggle("Owl fed", isOn: isOwlFed)
        .tabStopName("owl")
      Picker("Supper", selection: food) {
        for name in ["Mice", "Plums"] {
          Text(name).tag(name)
        }
      }
      .tabStopName("supper")
      KeyLegend()
    }
  }
}
// snippet.end

// snippet.keycaps
struct Rounds: View {
  let next: () -> Void
  let back: () -> Void

  var body: some View {
    VStack(spacing: 1) {
      Text("Aviary: the owl is awake.")
      KeyLegend().keyLegendStyle(.keycaps)
    }
    .keyBinding("n", label: "next door", action: next)
    .keyBinding("b", label: "back", action: back)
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

picture("legend-reminder", 32, 3) { Reminder(done: {}, snooze: {}, quit: {}) }
picture("legend-narrow", 22, 3) { Reminder(done: {}, snooze: {}, quit: {}) }
picture("legend-tab", 32, 5) {
  // A constant binding would take no focus, so these only ignore what is written.
  Supper(
    isOwlFed: Binding(get: { false }, set: { _ in }),
    food: Binding(get: { "Mice" }, set: { _ in }))
}
picture("legend-keycaps", 26, 3) { Rounds(next: {}, back: {}) }
card("legend-card") { Reminder(done: {}, snooze: {}, quit: {}) }
await HarnessCLI.main(registry: pages)
