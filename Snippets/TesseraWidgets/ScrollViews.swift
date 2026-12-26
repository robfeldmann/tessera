// The views pictured on the ScrollView page: a day at the keeper's menagerie that is longer
// than the terminal is tall.

import Tessera
@_spi(Kinds) import TesseraHarness

// snippet.rounds
struct Rounds: View {
  var body: some View {
    Box(title: "Rounds") {
      ScrollView {
        VStack {
          Text("[x] Wake the owl")
          Text("[x] Apologize to the owl")
          Text("[ ] Count the honeybees")
          Text("[ ] Find the chameleon")
          Text("[ ] Weigh the elephant")
          Text("[ ] Repair the scale")
          Text("[ ] Find the chameleon again")
        }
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

picture("scroll-rest", 34, 6) { Rounds() }
picture("scroll-end", 34, 6, after: ["key End"]) { Rounds() }
await HarnessCLI.main(registry: pages)
