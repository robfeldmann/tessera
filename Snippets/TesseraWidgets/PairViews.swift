// The views pictured on the KeyValueView and Stats pages: what a keeper at the small
// menagerie reads about one animal, and the day's figures for the whole place.
import Tessera
import TesseraHarness

// snippet.facts
struct PandaFile: View {
  var body: some View {
    KeyValueView([
      KeyValueItem("Name", "Juniper"),
      KeyValueItem("Species", "Red panda"),
      KeyValueItem("Home", "Bamboo house, upper branch"),
    ])
  }
}
// snippet.end

// snippet.marks
struct PandaCheckup: View {
  var body: some View {
    KeyValueView([
      KeyValueItem("Health", "Good", icon: .check, tone: .success),
      KeyValueItem("Weight", "A little low", icon: .warning, tone: .warning),
      KeyValueItem("Snack", TextSpan("apples", tokens: [.strong])),
    ])
  }
}
// snippet.end

// snippet.inline
struct PandaTag: View {
  var body: some View {
    KeyValueView([
      KeyValueItem("age", "4"),
      KeyValueItem("weight", "5 kg"),
      KeyValueItem("naps", "3 today"),
      KeyValueItem("keeper", "Sam"),
    ])
    .keyValueViewStyle(.inline)
  }
}
// snippet.end

// snippet.figures
struct TodayFigures: View {
  var body: some View {
    Stats([
      StatsItem("Visitors", value: "412", sub: "since 9:00"),
      StatsItem("Animals fed", value: "38", sub: "of 41", tone: .warning),
      StatsItem("Escapes", value: "0", tone: .success),
    ])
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

picture("kv-facts", 40, 3) { PandaFile() }
picture("kv-stacked", 16, 7) { PandaFile() }
picture("kv-marks", 30, 3) { PandaCheckup() }
picture("kv-inline", 40, 2) { PandaTag() }
card("kv-card") { PandaCheckup() }
picture("stats-figures", 52, 3) { TodayFigures() }
picture("stats-wrapped", 36, 7) { TodayFigures() }
card("stats-card", 33, 7) { TodayFigures() }

await HarnessCLI.main(registry: pages)
