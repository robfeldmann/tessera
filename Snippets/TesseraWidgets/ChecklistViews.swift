// The views pictured on the Checklist page: a keeper's work at a small menagerie.

import Tessera
import TesseraHarness

struct Chore: Identifiable {
  var title: String
  var status: WorkStatus?
  var detail: String?

  var id: String { title }
}

struct Stage: Identifiable {
  var name: String
  var chores: [Chore]

  var id: String { name }
}

let feeding = [
  Chore(title: "Thaw the fish", status: .done),
  Chore(title: "Feed the otters", status: .running),
  Chore(title: "Feed the owl", status: .failed, detail: "Asleep in the loft"),
  Chore(title: "Weigh the newt"),
  Chore(title: "Order herring", status: .cancelled),
]

let day = [
  Stage(
    name: "Opening",
    chores: [
      Chore(title: "Unlock the gate", status: .done),
      Chore(title: "Count the bats", status: .done),
    ]),
  Stage(
    name: "Morning",
    chores: [
      Chore(title: "Feed the otters", status: .done),
      Chore(title: "Sweep the sick bay", status: .running),
    ]),
  Stage(name: "Closing", chores: [Chore(title: "Shut the night house")]),
]

// snippet.steps
struct FeedingRound: View {
  var body: some View {
    Checklist(feeding) { chore in
      ChecklistItem(chore.title).status(chore.status).note(chore.detail)
    }
  }
}
// snippet.end

// snippet.phases
struct DayBook: View {
  var body: some View {
    Checklist(day, steps: \.chores) { stage in
      ChecklistPhase(stage.name)
    } step: { chore in
      ChecklistItem(chore.title).status(chore.status)
    }
  }
}
// snippet.end

// snippet.expanded
final class HeadKeeper: Application {
  var open: Set<String> = ["Opening"]

  var body: some View {
    Checklist(day, steps: \.chores) { stage in
      ChecklistPhase(stage.name)
    } step: { chore in
      ChecklistItem(chore.title).status(chore.status)
    }
    .expanded(Binding(get: { self.open }, set: { self.open = $0 }))
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.capsule
struct GateDesk: View {
  var body: some View {
    VStack(alignment: .leading) {
      Text("Visitors today: 41")
      Spacer()
      Checklist(feeding) { ChecklistItem($0.title).status($0.status) }
        .checklistStyle(.capsule)
    }
  }
}
// snippet.end

// snippet.reminder
struct EveningNote: View {
  var body: some View {
    Checklist(feeding) { ChecklistItem($0.title).status($0.status) }
      .note("lock up at six")
      .checklistStyle(.reminder)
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

@MainActor
func keeper(_ name: String, after steps: [String]) {
  let size = TerminalSize(columns: 34, rows: 8)
  pages.register(name, after: steps, viewports: [.custom(size)]) { HeadKeeper() }
}

picture("checklist-steps", 34, 6) { FeedingRound() }
picture("checklist-phases", 34, 6) { DayBook() }
keeper("checklist-expanded", after: ["key ArrowDown", "key Enter"])
picture("checklist-capsule", 40, 9) { GateDesk() }
picture("checklist-capsule-open", 40, 9, after: ["key Enter"]) { GateDesk() }
picture("checklist-reminder", 34, 2) { EveningNote() }
picture("checklist-reminder-open", 34, 6, after: ["key Enter"]) {
  EveningNote()
}
card("checklist-card", 30, 6) { FeedingRound() }
await HarnessCLI.main(registry: pages)
