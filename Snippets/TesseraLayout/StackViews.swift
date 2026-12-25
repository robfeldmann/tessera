// The views pictured on the HStack, VStack, ZStack, and Spacer pages: more of the keeper's
// reminders that BoxViews.swift starts.

import Tessera
import TesseraHarness

// snippet.row
struct ReminderRow: View {
  var body: some View {
    HStack(spacing: 1) {
      Text("[ ]")
      Text("Mist the chameleon")
      Text("9:00")
    }
  }
}
// snippet.end

// snippet.rowAlignment
struct Doors: View {
  var body: some View {
    HStack(spacing: 3) {
      HStack(alignment: .top, spacing: 1) {
        Box { Text("hare") }
        Text("top")
      }
      HStack(alignment: .center, spacing: 1) {
        Box { Text("owl") }
        Text("center")
      }
      HStack(alignment: .bottom, spacing: 1) {
        Box { Text("bees") }
        Text("bottom")
      }
    }
  }
}
// snippet.end

// snippet.column
struct MorningRounds: View {
  var body: some View {
    VStack {
      Text("Morning rounds").bold()
      Text("[x] Wake the hare")
      Text("[ ] Count the starfish")
    }
  }
}
// snippet.end

// snippet.columnAlignment
struct Residents: View {
  var body: some View {
    HStack(spacing: 4) {
      VStack(alignment: .leading) {
        Text("honeybee")
        Text("owl")
      }
      VStack(alignment: .center) {
        Text("starfish")
        Text("hare")
      }
      VStack(alignment: .trailing) {
        Text("elephant")
        Text("snake")
      }
    }
  }
}
// snippet.end

// snippet.columnSpacing
struct Notes: View {
  var body: some View {
    VStack(spacing: 1) {
      Text("The octopus has opened its jar.")
      Text("The octopus has closed its jar.")
    }
  }
}
// snippet.end

// snippet.badge
struct ElephantCard: View {
  var body: some View {
    ZStack(alignment: .topTrailing) {
      Box {
        Text("Bathe the elephant")
        Text("Bring a towel")
      }
      Text(" 2 due ")
        .bold()
        .padding(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 2))
    }
  }
}
// snippet.end

// snippet.layerAlignment
struct Pond: View {
  var body: some View {
    VStack {
      Text("~~~~~~~~~~~~~~")
      Text("~~~~~~~~~~~~~~")
      Text("~~~~~~~~~~~~~~")
    }
    .style(Style(attributes: .dim))
  }
}

struct Ponds: View {
  var body: some View {
    HStack(spacing: 2) {
      ZStack {
        Pond()
        Text("nautilus")
      }
      ZStack(alignment: .center) {
        Pond()
        Text("octopus")
      }
      ZStack(alignment: .bottomTrailing) {
        Pond()
        Text("starfish")
      }
    }
  }
}
// snippet.end

// snippet.push
struct Schedule: View {
  var body: some View {
    Box(title: "Tonight") {
      HStack {
        Text("Greet the owl")
        Spacer()
        Text("8:15")
      }
      HStack {
        Text("Cover the canary")
        Spacer()
        Text("8:30")
      }
    }
  }
}
// snippet.end

// snippet.share
struct Doorway: View {
  var body: some View {
    HStack {
      Text("< Aviary")
      Spacer()
      Text("Apiary").bold()
      Spacer()
      Text("Aquarium >")
    }
  }
}
// snippet.end

// snippet.minimum
struct NextUp: View {
  var body: some View {
    HStack {
      Text("Polish the nautilus").lineLimit(1)
      Spacer(minLength: 2)
      Text("noon")
    }
  }
}

struct WideAndNarrow: View {
  var body: some View {
    VStack(spacing: 1) {
      NextUp().frame(width: 32)
      NextUp().frame(width: 20)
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

picture("hstack-row", 27, 1) { ReminderRow() }
picture("hstack-alignment", 47, 3) { Doors() }
picture("vstack-column", 22, 3) { MorningRounds() }
picture("vstack-alignment", 32, 2) { Residents() }
picture("vstack-spacing", 31, 3) { Notes() }
picture("zstack-badge", 22, 4) { ElephantCard() }
picture("zstack-alignment", 46, 3) { Ponds() }
picture("spacer-push", 34, 4) { Schedule() }
picture("spacer-share", 44, 1) { Doorway() }
picture("spacer-minimum", 32, 3) { WideAndNarrow() }
card("hstack-card") { ReminderRow() }
card("vstack-card") { MorningRounds() }
card("zstack-card") { ElephantCard() }
card("spacer-card", 34, 4) { Schedule() }
await HarnessCLI.main(registry: pages)
