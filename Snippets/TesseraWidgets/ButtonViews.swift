// The views pictured on the Button and Buttons pages: what the keeper can press on the
// evening rounds.

import Tessera
import TesseraHarness

// snippet.evening
struct EveningChores: View {
  let feed: () -> Void
  let skip: () -> Void
  let release: () -> Void

  var body: some View {
    HStack(spacing: 1) {
      Button("Feed", role: .primary, action: feed)
        .keyboardShortcut("f")
      Button("Skip", action: skip)
        .keyboardShortcut("s")
      Button("Free goat", role: .destructive, action: release)
        .keyboardShortcut("g")
    }
  }
}
// snippet.end

// snippet.feeding
final class OwlSupper: Application {
  var isFeeding = false

  var body: some View {
    VStack(spacing: 1) {
      Text(isFeeding ? "The owl is being served." : "The owl is waiting.")
      Button("Feed", role: .primary) { self.isFeeding = true }
        .keyboardShortcut("f")
        .busy(isFeeding)
    }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.chords
struct Closing: View {
  let lock: () -> Void
  let save: () -> Void

  var body: some View {
    HStack(spacing: 1) {
      Button("Lock the gates", action: lock)
        .keyboardShortcut("ctrl", "l")
      Button("Save", action: save)
        .keyboardShortcut(["cmd", "enter"])
    }
  }
}
// snippet.end

// snippet.looks
struct Looks: View {
  var body: some View {
    VStack(spacing: 1) {
      HStack(spacing: 1) {
        Button("Feed", role: .primary)
        Button("Count")
        Button("Free", role: .destructive)
      }
      HStack(spacing: 1) {
        Button("Notes").buttonStyle(.plain)
        Button("Lamps on").pressed()
      }
    }
  }
}
// snippet.end

// snippet.disabled
struct LionHouse: View {
  var body: some View {
    VStack(spacing: 1) {
      Button("Open the gate")
        .keyboardShortcut("o")
        .disabled(reason: "The lion is out")
      Text("The lion is out").italic()
    }
  }
}
// snippet.end

// snippet.closed
struct ClosedForNight: View {
  var body: some View {
    VStack(spacing: 1) {
      HStack(spacing: 1) {
        Button("Sell tickets").keyboardShortcut("t")
        Button("Open the shop").keyboardShortcut("o")
      }
      EnvironmentReader { environment in
        Text(environment.isEnabled ? "Open for visitors" : "Closed for the night")
      }
    }
    .disabled(true)
  }
}
// snippet.end

// snippet.icons
struct OwlDesk: View {
  var body: some View {
    HStack(spacing: 1) {
      Button("Add", icon: .plus)
      Button(icon: .more).help("More")
      Button("Remove", icon: .trash, role: .destructive)
    }
  }
}
// snippet.end

// snippet.group
struct OwlActions: View {
  let feed: () -> Void
  let weigh: () -> Void
  let tuckIn: () -> Void

  var body: some View {
    Buttons(label: "Owl") {
      Button("Feed", action: feed).keyboardShortcut("f")
      Button("Weigh", action: weigh).keyboardShortcut("w")
      Button("Tuck in", action: tuckIn).keyboardShortcut("t")
    }
  }
}
// snippet.end

// snippet.main-action
struct MainAction: View {
  var body: some View {
    Buttons(label: "Owl") {
      Button("Feed", role: .primary).keyboardShortcut("f")
      Button("Later", role: .primary).keyboardShortcut("l")
    }
  }
}
// snippet.end

// snippet.drop
struct Errands: View {
  var body: some View {
    Buttons {
      Button("Feed").keyboardShortcut("f").layoutPriority(2)
      Button("Sweep").keyboardShortcut("s")
      Button("Lock up").keyboardShortcut("l").layoutPriority(1)
    }
  }
}
// snippet.end

// snippet.tools
struct PenTools: View {
  var body: some View {
    Buttons(label: "Pen") {
      Button(icon: .plus)
      Button(icon: .more)
      Button(icon: .trash)
    }
    .buttonsStyle(.toolbar)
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
func supper(_ name: String, after steps: [String]) {
  let size = TerminalSize(columns: 30, rows: 3)
  pages.register(name, after: steps, viewports: [.custom(size)]) { OwlSupper() }
}

picture("button-evening", 40, 1) { EveningChores(feed: {}, skip: {}, release: {}) }
supper("button-waiting", after: [])
supper("button-busy", after: ["key f"])
picture("button-chords", 40, 1) { Closing(lock: {}, save: {}) }
picture("button-looks", 34, 3) { Looks() }
picture("button-disabled", 26, 3) { LionHouse() }
picture("button-closed", 40, 3) { ClosedForNight() }
picture("button-icons", 30, 1) { OwlDesk() }
picture("buttons-owl", 34, 1) { OwlActions(feed: {}, weigh: {}, tuckIn: {}) }
picture("buttons-primary", 34, 1) { MainAction() }
picture("buttons-wide", 34, 1) { Errands() }
picture("buttons-narrow", 22, 1) { Errands() }
picture("buttons-tools", 20, 1) { PenTools() }
card("button-card") { EveningChores(feed: {}, skip: {}, release: {}) }
card("buttons-card") { OwlActions(feed: {}, weigh: {}, tuckIn: {}) }
await HarnessCLI.main(registry: pages)
