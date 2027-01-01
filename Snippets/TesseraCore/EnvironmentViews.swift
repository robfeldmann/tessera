// The views pictured on the EnvironmentReader page: more of the keeper's reminders that
// BoxViews.swift starts.
import Tessera
import TesseraHarness

// snippet.key
enum AfterDarkKey: EnvironmentKey {
  static let defaultValue = false
}

extension EnvironmentValues {
  var isAfterDark: Bool {
    get { self[AfterDarkKey.self] }
    set { self[AfterDarkKey.self] = newValue }
  }
}
// snippet.end

// snippet.reader
struct Sign: View {
  let byDay: String
  let afterDark: String

  var body: some View {
    EnvironmentReader { environment in
      Text(environment.isAfterDark ? afterDark : byDay)
    }
  }
}

struct Houses: View {
  var body: some View {
    VStack {
      Box(title: "Day house") {
        Sign(byDay: "The owl is asleep", afterDark: "The owl is up")
      }
      Box(title: "Night house") {
        Sign(byDay: "The bat is asleep", afterDark: "The bat is up")
      }
      .environment(\.isAfterDark, true)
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
    view()
      .frame(width: columns, height: rows)
      .frame(width: 40, height: 11, alignment: .center)
  }
}

picture("reader-houses", 24, 6) { Houses() }
card("reader-card", 24, 6) { Houses() }
await HarnessCLI.main(registry: pages)
