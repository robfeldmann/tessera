// The views pictured on the Rule, Section, Card, and Empty pages: more of the keeper's
// reminders that BoxViews.swift starts.

import Tessera
import TesseraHarness

// snippet.days
struct KeeperLog: View {
  var body: some View {
    VStack {
      Text("The octopus opened a jar.")
      Rule("Tuesday")
      Text("The octopus closed the jar.")
    }
  }
}
// snippet.end

// snippet.label
struct Rounds: View {
  var body: some View {
    VStack(spacing: .sm) {
      Rule("Gates locked", icon: .check, time: "21:40").tone(.success)
      Rule("Owl missing", icon: .warning, time: "21:55").tone(.warning)
    }
  }
}
// snippet.end

// snippet.tally
struct Progress: View {
  var body: some View {
    Rule("Evening round") { Text("2 of 3") }
  }
}
// snippet.end

// snippet.kinds
struct Shift: View {
  var body: some View {
    VStack(spacing: .sm) {
      Rule("Night shift", time: "21:00")
      Rule("Kai joined", icon: .user, time: "21:05").kind(.note)
      Rule("Tank cleaned", icon: .check, time: "21:30") { Text("by Kai") }.kind(.note)
      Rule("Lights out", icon: .moon, time: "22:00").kind(.pin)
    }
  }
}
// snippet.end

// snippet.section
struct Nocturnal: View {
  var body: some View {
    Section("Awake at night") {
      Text("The owl, on purpose.")
      Text("The hare, by accident.")
    }
  }
}
// snippet.end

// snippet.fold
struct Houses: View {
  let isAviaryOpen: Bool

  var body: some View {
    VStack {
      Section("Aviary") {
        Text("canary")
        Text("owl")
      }
      .collapsible()
      .collapsed(!isAviaryOpen)
      Section("Aquarium") {
        Text("nautilus")
        Text("octopus")
      }
    }
  }
}
// snippet.end

// snippet.header
struct Tank: View {
  var body: some View {
    Section {
      Text("Lid closed, for now.")
    } header: {
      HStack(spacing: .xs) {
        Text("Octopus").bold()
        Badge("escaped").tone(.error)
      }
    }
  }
}
// snippet.end

// snippet.card
struct Cleaning: View {
  var body: some View {
    Card("Tank 2", icon: .wrench, meta: "octopus") {
      Text("Drain, scrub, refill, apologize.")
    }
    .status(.running)
  }
}
// snippet.end

// snippet.statuses
struct Chores: View {
  var body: some View {
    VStack {
      Card("Feed the goats") {}.status(.done)
      Card("Scrub the tank") {}.status(.running)
      Card("Count the bees") {}.status(.pending)
      Card("Move the elephant") {}.status(.ask)
      Card("Trim the hedge") {}.status(.cancelled)
      Card("Find the owl") {}.status(.failed)
    }
  }
}
// snippet.end

// snippet.selected
struct Pens: View {
  let selection: String

  var body: some View {
    HStack(spacing: .xs) {
      ForEach(["Goat", "Hare"], id: \.self) { name in
        Card(name) { Text("fed") }
          .selected(name == selection)
          .grow()
      }
    }
  }
}
// snippet.end

// snippet.preview
struct Sightings: View {
  var body: some View {
    Card("Owl sightings") {
      Text("21:55 on the gate")
      Text("22:10 on the shed")
      Text("22:30 on my hat")
    }
    .collapsible()
    .collapsed()
    .preview(.lines(1))
  }
}
// snippet.end

// snippet.bare
struct Diet: View {
  var body: some View {
    Card("Hare", icon: .list) {
      Text("Carrots, mostly.")
    }
    .status(.done)
    .cardStyle(.bare)
  }
}
// snippet.end

// snippet.bees
struct Census: View {
  var body: some View {
    Card("Bees") {
      Text("Count them again.")
    } end: {
      Text("41,206")
    }
  }
}
// snippet.end

// snippet.empty
struct NoVisitors: View {
  var body: some View {
    Empty("No visitors yet", text: "The gate opens at nine.")
  }
}
// snippet.end

// snippet.action
struct NoReminders: View {
  var body: some View {
    Empty("No reminders", icon: .clock, text: "Even the owl is fed.") {
      KeyCaps("n")
      Text("New reminder")
    }
  }
}
// snippet.end

// snippet.inline
struct CameraDown: View {
  var body: some View {
    Empty("Camera off", text: "The octopus did it.") { KeyCaps("r") }
      .framed()
      .emptyStyle(.inline)
      .tone(.error)
  }
}
// snippet.end

// snippet.search
struct Search: View {
  let query: String

  var body: some View {
    Empty.search(text: query)
  }
}
// snippet.end

// snippet.drop
struct PhotoDrop: View {
  let isOver: Bool

  var body: some View {
    Empty("Add a photo", text: "Drop it here.")
      .dropZone()
      .over(isOver)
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

picture("rule-days", 32, 3) { KeeperLog() }
picture("rule-label", 36, 3) { Rounds() }
picture("rule-end", 36, 1) { Progress() }
picture("rule-kinds", 36, 9) { Shift() }
picture("rule-narrow", 18, 1) { Rule("Gates locked", icon: .check, time: "21:40") }
picture("section-night", 26, 3) { Nocturnal() }
picture("section-open", 14, 6) { Houses(isAviaryOpen: true) }
picture("section-folded", 14, 4) { Houses(isAviaryOpen: false) }
picture("section-header", 24, 2) { Tank() }
picture("card-cleaning", 40, 3) { Cleaning() }
picture("card-narrow", 20, 5) { Cleaning() }
picture("card-statuses", 36, 12) { Chores() }
picture("card-selected", 29, 3) { Pens(selection: "Hare") }
picture("card-preview", 30, 4) { Sightings() }
picture("card-bare", 30, 2) { Diet() }
picture("card-end", 30, 3) { Census() }
picture("empty-visitors", 34, 7) { NoVisitors() }
picture("empty-action", 34, 8) { NoReminders() }
picture("empty-inline", 44, 3) { CameraDown() }
picture("empty-search", 46, 6) { Search(query: "unicorn") }
picture("empty-drop", 30, 8) { PhotoDrop(isOver: false) }
picture("empty-over", 30, 8) { PhotoDrop(isOver: true) }
card("rule-card", 32, 3) { KeeperLog() }
card("section-card", 26, 3) { Nocturnal() }
card("card-card", 36, 3) { Cleaning() }
card("empty-card", 34, 7) { NoVisitors() }
await HarnessCLI.main(registry: pages)
