// The views pictured on the Box page. Every sample in the catalogs is a piece of one app:
// a keeper's reminders at a small menagerie, home to the animals of the module icons.

import Tessera
import TesseraHarness

// snippet.titled
struct FeedingTime: View {
  var body: some View {
    Box(title: "Feeding time") {
      Text("[x] Hide the octopus's lunch").foreground(.ansi(.green))
      Text("[ ] Mist the chameleon").foreground(.ansi(.magenta))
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
      Text("Overdue").foreground(.ansi(.brightRed))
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
pages.register("box-titled", viewports: [.custom(TerminalSize(columns: 32, rows: 5))]) {
  Page(FeedingTime())
}
pages.register("box-borders", viewports: [.custom(TerminalSize(columns: 57, rows: 3))]) {
  Page(Rounds())
}
pages.register(
  "box-styled-title", viewports: [.custom(TerminalSize(columns: 26, rows: 3))]
) {
  Page(Overdue())
}
await HarnessCLI.main(registry: pages)
