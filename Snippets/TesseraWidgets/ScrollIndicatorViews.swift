// The views pictured on the ScrollIndicator page: lists and places the keeper keeps track of
// without a scroll view.

import Tessera
import TesseraHarness

// snippet.window
struct Hive: View {
  let bees: [String]
  let first: Int

  var body: some View {
    let rows = 4
    HStack(spacing: 2) {
      VStack(alignment: .leading, spacing: 0) {
        ForEach(bees[first..<min(first + rows, bees.count)], id: \.self) { bee in
          Text(bee)
        }
      }
      if bees.count > rows {
        ScrollIndicator(
          axis: .vertical, contentExtent: bees.count, viewportExtent: rows,
          effectiveOffset: first
        )
        .frame(height: rows)
      }
    }
  }
}
// snippet.end

// snippet.position
struct RoundSoFar: View {
  let stop: Int

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text("Stop \(stop) of 5: the aquarium")
      ScrollIndicator(
        axis: .horizontal, contentExtent: 5, viewportExtent: 1, effectiveOffset: stop - 1)
    }
    .frame(width: 25)
  }
}
// snippet.end

// snippet.styles
struct Markers: View {
  let styles: [(String, ScrollIndicatorStyle)] = [
    ("standard", .standard), ("thin", .thin), ("inner", .inner), ("outer", .outer),
    ("dashed", .dashed), ("dotted", .dotted), ("heavy", .heavy),
    ("thumbOnly", .thumbOnly),
  ]

  var body: some View {
    VStack(spacing: 0) {
      ForEach(styles, id: \.0) { name, style in
        HStack(spacing: 1) {
          Text(name).frame(width: 9, alignment: .leading)
          ScrollIndicator(
            axis: .horizontal, contentExtent: 30, viewportExtent: 10, effectiveOffset: 10)
        }
        .scrollIndicatorStyle(style)
      }
    }
  }
}
// snippet.end

let bees = (1...12).map { "Bee number \($0)" }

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

picture("indicator-window", 20, 4) { Hive(bees: bees, first: 0) }
picture("indicator-window-end", 20, 4) { Hive(bees: bees, first: 8) }
picture("indicator-position", 25, 2) { RoundSoFar(stop: 3) }
picture("indicator-styles", 28, 8) { Markers() }
card("indicator-card") { Hive(bees: bees, first: 4) }
await HarnessCLI.main(registry: pages)
