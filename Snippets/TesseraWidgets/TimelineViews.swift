// The views pictured on the TimelineView page: what the keeper times.

import Tessera
import TesseraHarness

// snippet.clock
struct OctopusOut: View {
  var body: some View {
    TimelineView(.every(.seconds(1))) { context in
      Text("Octopus at large: \(context.now.components.seconds) s")
    }
  }
}
// snippet.end

// snippet.since
struct LastFed: View {
  let meals: Int

  var body: some View {
    TimelineView(.every(.seconds(1))) { context in
      let waited = context.now - context.appeared
      Text("Meals: \(meals). Last one \(waited.components.seconds) s ago.")
    }
    .id(meals)
  }
}
// snippet.end

// snippet.countdown
struct Supper: View {
  var body: some View {
    let bell = Duration.seconds(10)
    TimelineView(.every(.seconds(1), until: bell)) { context in
      if context.now < bell {
        Text("Supper in \((bell - context.now).components.seconds) s")
      } else {
        Text("Supper. The goat was early.").bold()
      }
    }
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
  _ name: String, _ columns: Int, _ rows: Int, after steps: [String] = [],
  _ view: @escaping @MainActor () -> Content
) {
  let size = TerminalSize(columns: columns, rows: rows)
  pages.register(name, after: steps, viewports: [.custom(size)]) { Page(view()) }
}

// The picture of a view in the gallery, centered in 40 by 11 cells, the shape of a card. Only
// a view that fills the room it gets needs a size.
@MainActor
func card<Content: View>(
  _ name: String, _ columns: Int? = nil, _ rows: Int? = nil,
  _ view: @escaping @MainActor () -> Content
) {
  picture(name, 40, 11) {
    view().frame(width: columns, height: rows).frame(
      width: 40, height: 11, alignment: .center)
  }
}

// An app holds the count, so that a key press can serve another meal.
final class Feeding: Application {
  var meals = 1

  var body: some View {
    LastFed(meals: meals)
      .keyBinding("f", label: "feed") { self.meals += 1 }
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
func feeding(_ name: String, after steps: [String]) {
  let size = TerminalSize(columns: 32, rows: 1)
  pages.register(name, after: steps, viewports: [.custom(size)]) { Feeding() }
}

picture("timeline-clock", 27, 1, after: ["wait 42s"]) { OctopusOut() }
feeding("timeline-waiting", after: ["wait 90s"])
feeding("timeline-fed", after: ["wait 90s", "key f"])
picture("timeline-countdown", 28, 1, after: ["wait 3s"]) { Supper() }
picture("timeline-served", 28, 1, after: ["wait 12s"]) { Supper() }
card("timeline-card") { OctopusOut() }
await HarnessCLI.main(registry: pages)
