// The views pictured on the AnyView page: more of the keeper's reminders that
// BoxViews.swift starts.
import Tessera
import TesseraHarness

// snippet.signs
struct Exhibit {
  let name: String
  let sign: AnyView
}

struct Signs: View {
  let exhibits = [
    Exhibit(name: "Owl", sign: AnyView(Text("Asleep until dusk"))),
    Exhibit(name: "Otter", sign: AnyView(Badge("Splashes"))),
    Exhibit(name: "Newt", sign: AnyView(Toggle("Fed", isOn: true))),
  ]

  var body: some View {
    VStack {
      ForEach(exhibits, id: \.name) { exhibit in
        HStack(spacing: 1) {
          Text(exhibit.name).frame(width: 6, alignment: .leading)
          exhibit.sign
        }
      }
    }
  }
}
// snippet.end

// snippet.branches
struct Notes: View {
  let isNight: Bool
  let day: [String]
  let night: [String]

  // Two places, so two views: the other list starts at its top.
  var body: some View {
    if isNight {
      ScrollView { ForEach(night, id: \.self) { Text($0) } }
    } else {
      ScrollView { ForEach(day, id: \.self) { Text($0) } }
    }
  }
}

struct KeptNotes: View {
  let isNight: Bool
  let day: [String]
  let night: [String]

  // One view holding one type: the other list opens where this one was scrolled to.
  var body: AnyView {
    if isNight {
      return AnyView(ScrollView { ForEach(night, id: \.self) { Text($0) } })
    }
    return AnyView(ScrollView { ForEach(day, id: \.self) { Text($0) } })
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

picture("anyview-signs", 30, 3) { Signs() }
card("anyview-card", 30, 3) { Signs() }
await HarnessCLI.main(registry: pages)
