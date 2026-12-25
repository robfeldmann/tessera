// The views pictured on the Box page. Every sample in the catalogs is a piece of one app:
// a keeper's reminders at a small menagerie, home to the animals of the module icons.

import Tessera
import TesseraHarness

// snippet.titled
struct FeedingTime: View {
  var body: some View {
    Box(title: "Feeding time") {
      Text("[x] Hide the octopus's lunch")
      Text("[ ] Mist the chameleon")
      Text("[ ] Refill the bees' saucer")
    }
  }
}
// snippet.end

// snippet.borders
struct Rounds: View {
  var body: some View {
    HStack(spacing: 2) {
      Box(title: "Dawn", border: .rounded) { Text("Wake the hare") }
      Box(title: "Noon", border: .heavy) { Text("Shade the snake") }
      Box(title: "Dusk", border: .double) { Text("Greet the owl") }
    }
  }
}
// snippet.end

// snippet.styledTitle
struct Overdue: View {
  var body: some View {
    Box {
      Text("[ ] Find the chameleon")
    } title: {
      Text("Overdue").foreground(.ansi(.red))
    }
  }
}
// snippet.end

// snippet.scroll
struct NightRounds: View {
  let placement: ScrollIndicatorPlacement
  let rounds = [
    "[x] Greet the owl", "[x] Dim the aquarium", "[ ] Cover the canary",
    "[ ] Count the starfish", "[ ] Lock the hive", "[ ] Find the chameleon",
    "[ ] Find it again",
  ]

  var body: some View {
    Box(title: "Night rounds") {
      ScrollView {
        VStack {
          ForEach(rounds, id: \.self) { Text($0) }
        }
      }
    }
    .scrollIndicatorPlacement(placement)
    .frame(width: 28, height: 6)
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

picture("box-titled", 32, 5) { FeedingTime() }
picture("box-borders", 57, 3) { Rounds() }
picture("box-styled-title", 26, 3) { Overdue() }
picture("box-scroll-border", 28, 6) { NightRounds(placement: .border) }
picture("box-scroll-reserved", 28, 6) { NightRounds(placement: .reserved) }
card("box-card") { FeedingTime() }
await HarnessCLI.main(registry: pages)
