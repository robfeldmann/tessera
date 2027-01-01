// The views pictured on the Background page: scenery behind the signs at the keeper's
// menagerie.

import Tessera
import TesseraHarness

// snippet.sleeping
struct OwlAsleep: View {
  var body: some View {
    Text(" The owl is asleep ")
      .padding(EdgeInsets(top: 1, leading: 4, bottom: 1, trailing: 4))
      .background {
        VStack(spacing: 0) {
          Text(String(repeating: "z ", count: 40))
          Text(String(repeating: " z", count: 40))
          Text(String(repeating: "z ", count: 40))
        }
        .truncationMode(.clip)
      }
      .border(.rounded)
  }
}
// snippet.end

// snippet.corner
struct Nameplate: View {
  var body: some View {
    Text("Octopus")
      .frame(width: 24, height: 3, alignment: .topLeading)
      .background(alignment: .bottomTrailing) {
        Text("arms: 8")
      }
      .border(.rounded)
  }
}
// snippet.end

// snippet.padding
struct Stalls: View {
  private var straw: some View {
    VStack(spacing: 0) {
      Text(String(repeating: "/", count: 40))
      Text(String(repeating: "/", count: 40))
      Text(String(repeating: "/", count: 40))
    }
    .truncationMode(.clip)
  }

  var body: some View {
    HStack(spacing: 3) {
      Text(" Hare ").padding(1).background { straw }.border()
      Text(" Goat ").background { straw }.padding(1).border()
    }
  }
}
// snippet.end

// snippet.color
struct DoNotFeed: View {
  var body: some View {
    Text("Do not feed the heron")
      .foreground(.rgb(40, 30, 0))
      .padding(EdgeInsets(top: 1, leading: 2, bottom: 1, trailing: 2))
      .background(.rgb(250, 204, 60))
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

picture("background-sleeping", 29, 5) { OwlAsleep() }
picture("background-corner", 26, 5) { Nameplate() }
picture("background-padding", 23, 5) { Stalls() }
picture("background-color", 25, 3) { DoNotFeed() }
card("background-card") { OwlAsleep() }
await HarnessCLI.main(registry: pages)
