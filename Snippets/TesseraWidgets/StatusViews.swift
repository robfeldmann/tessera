// The views pictured on the Status page: the strip along the bottom of the night house.

import Tessera
import TesseraHarness

// snippet.bar
struct NightWatch: View {
  var body: some View {
    VStack(alignment: .leading) {
      Text("Owl is on watch.")
      Spacer()
      Status {
        StatusItem("Night house", icon: .moon)
        Spacer()
        StatusItem("2 to feed").tone(.warning)
        StatusItem("04:20", icon: .clock)
      }
    }
  }
}
// snippet.end

// snippet.tones
struct FeedingNews: View {
  var body: some View {
    Status {
      StatusItem("Fed", icon: .check).tone(.success)
      StatusItem("Owl is out").tone(.info)
      StatusItem("Otters", icon: .bell).tone(.error)
      StatusItem("Cleaning") { ProgressView() }
    }
  }
}
// snippet.end

// snippet.narrow
struct Rounds: View {
  var body: some View {
    Status {
      StatusItem("Night house", icon: .moon).layoutPriority(2)
      StatusItem("The otters took the herring")
        .tone(.warning)
        .frame(minWidth: .characters(16))
        .layoutPriority(1)
      Spacer()
      StatusItem("3 awake")
      StatusItem("04:20", icon: .clock)
    }
  }
}
// snippet.end

// snippet.buttons
final class LampSwitch: Application {
  var isLit = true

  var body: some View {
    VStack(alignment: .leading) {
      Spacer()
      Status {
        StatusItem(isLit ? "Lamps on" : "Lamps off", icon: .bolt)
        Spacer()
        Button("Switch") { self.isLit.toggle() }.keyboardShortcut("l")
      }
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

picture("status-bar", 44, 5) { NightWatch() }
picture("status-tones", 52, 2) { FeedingNews() }
picture("status-wide", 70, 2) { Rounds() }
picture("status-narrow", 36, 2) { Rounds() }
use("status-buttons", 40, 3, after: []) { LampSwitch() }
card("status-card", 38, 5) { NightWatch() }
await HarnessCLI.main(registry: pages)
