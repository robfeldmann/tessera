// The views pictured on the Slider page: the dials of the night house.

import Tessera
import TesseraHarness

// snippet.level
final class Glow: Application {
  var level = 40.0

  var body: some View {
    Slider(
      "Lamp", value: Binding(get: { self.level }, set: { self.level = $0 }),
      in: 0...100, step: 5
    )
    .unit("%")
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.range
final class Climate: Application {
  var comfort = 16.0...22.0

  var body: some View {
    Slider(
      "Warmth", values: Binding(get: { self.comfort }, set: { self.comfort = $0 }),
      in: 10...30, step: 1
    )
    .unit("°")
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.answer
final class Chirps: Application {
  var interval = 2_000.0
  var note = "The cricket keeps time."

  var body: some View {
    VStack(spacing: 1) {
      Slider("Chirp every", value: interval, in: 500...5_000, step: 500)
        .format(.duration)
        .onChange { value in
          guard case .single(let milliseconds) = value else {
            return
          }
          self.interval = milliseconds
          self.note = "The cricket takes note."
        }
      Text(note)
    }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.ticks
struct Feeding: View {
  var body: some View {
    VStack(spacing: 1) {
      Slider("Mice", value: 3, in: 0...8, step: 1)
        .ticks(.everyStep)
      Slider("Plums", value: 50)
        .ticks(.divisions(4))
        .sliderStyle(.accent)
    }
  }
}
// snippet.end

// snippet.disabled
struct Boiler: View {
  var body: some View {
    Slider("Boiler", value: 30)
      .disabled(reason: "The keeper has the key")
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

use("slider-level", 36, 2, after: []) { Glow() }
use("slider-moved", 36, 2, after: ["key ArrowRight", "key ArrowRight"]) { Glow() }
use("slider-range", 36, 2, after: []) { Climate() }
use("slider-answer", 36, 4, after: ["key ArrowRight"]) { Chirps() }
picture("slider-ticks", 36, 6) { Feeding() }
picture("slider-disabled", 36, 3) { Boiler() }
card("slider-card", 30) {
  Slider("Lamp", value: 40)
    .unit("%")
}
await HarnessCLI.main(registry: pages)
