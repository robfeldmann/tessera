// The views pictured on the Table page: the animals of the small menagerie, as the keeper
// looks them up, checks them over, feeds them and weighs them.

import Tessera
import TesseraHarness

// snippet.rows
struct Resident: Identifiable {
  var id: Int
  var name: String
  var home: String
  var weight: Int
}

let residents = [
  Resident(id: 1, name: "Otter", home: "Pond", weight: 9),
  Resident(id: 2, name: "Owl", home: "Barn", weight: 2),
  Resident(id: 3, name: "Badger", home: "Bank", weight: 12),
  Resident(id: 4, name: "Hippo", home: "Moat", weight: 1_480),
]

final class Residents: Application {
  var selected: Int? = 2

  var body: some View {
    Table(
      residents, selection: Binding(get: { self.selected }, set: { self.selected = $0 })
    ) {
      TableColumn("Animal", value: \.name).grow()
      TableColumn("Home", value: \.home)
      TableColumn("Weight") { "\($0.weight) kg" }.trailing()
    }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.cells
struct Patient: Identifiable {
  var id: Int
  var name: String
  var isWell: Bool
  var naps: [Double]
}

final class Checkup: Application {
  var patients = [
    Patient(id: 1, name: "Otter", isWell: true, naps: [2, 3, 2, 4, 3, 5]),
    Patient(id: 2, name: "Owl", isWell: false, naps: [8, 7, 5, 3, 2, 1]),
    Patient(id: 3, name: "Badger", isWell: true, naps: [6, 7, 7, 8, 7, 8]),
  ]
  var selected: Int? = 2

  var body: some View {
    Table(
      patients, selection: Binding(get: { self.selected }, set: { self.selected = $0 })
    ) {
      TableColumn("Animal", value: \.name).grow()
      TableColumn("Health") {
        $0.isWell ? .badge("well", tone: .success) : .badge("grumpy", tone: .warning)
      }
      TableColumn("Naps") { .spark($0.naps, min: 0, max: 10) }
      TableColumn("") { patient in
        .button(Button("Treat") { self.treat(patient.id) }.keyboardShortcut("t"))
      }
    }
  }

  func treat(_ id: Int) {
    for index in patients.indices where patients[index].id == id {
      patients[index].isWell = true
    }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.gauge
struct Diner: Identifiable {
  var id: Int
  var name: String
  var fed: Double?
  var visitors: Double
}

struct Dinnertime: View {
  let diners = [
    Diner(id: 1, name: "Otter", fed: 0.9, visitors: 14),
    Diner(id: 2, name: "Owl", fed: 0.4, visitors: 3),
    Diner(id: 3, name: "Badger", fed: nil, visitors: 6),
    Diner(id: 4, name: "Hippo", fed: 0.15, visitors: 19),
  ]

  var body: some View {
    Table(diners) {
      TableColumn("Animal", value: \.name).grow()
      TableColumn("Fed") { .gauge($0.fed) }
      TableColumn("Visitors") {
        .gauge($0.visitors, in: 0...20, thresholds: Thresholds(warn: 12, bad: 18))
      }
    }
  }
}
// snippet.end

// snippet.picks
final class Supper: Application {
  var hungry: Set<Int> = []
  var note = "Who is hungry?"

  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      Table(
        residents, selection: Binding(get: { self.hungry }, set: { self.hungry = $0 })
      ) {
        TableColumn("Animal", value: \.name).grow()
        TableColumn("Home", value: \.home)
      }
      .selectionBar {
        Button("Feed") { self.feed() }.keyboardShortcut("f")
      }
      Text(note)
    }
  }

  func feed() {
    note = "\(hungry.count) fed. The rest pretend not to look."
    hungry = []
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.delete
struct Shelter {
  var animals = residents
  var picked: Set<Int> = []

  mutating func sendHome() {
    animals.removeAll { picked.contains($0.id) }
    picked = []
  }
}
// snippet.end

// snippet.sort
enum Trait {
  case name, weight
}

final class Weights: Application {
  var rows = residents
  var selected: Int? = 1
  var order: TableSort<Trait>? {
    didSet { sortRows() }
  }

  var body: some View {
    Table(rows, selection: Binding(get: { self.selected }, set: { self.selected = $0 })) {
      TableColumn("Animal", value: \.name).grow().sortable(by: Trait.name)
      TableColumn("Weight") { "\($0.weight) kg" }.trailing().sortable(by: Trait.weight)
    }
    .sortOrder(Binding(get: { self.order }, set: { self.order = $0 }))
  }

  func sortRows() {
    guard let order else {
      return
    }
    switch order.key {
    case .name: rows.sort { $0.name < $1.name }
    case .weight: rows.sort { $0.weight < $1.weight }
    }
    if order.order == .reverse {
      rows.reverse()
    }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.narrow
struct Rounds: View {
  var body: some View {
    Table(residents) {
      TableColumn("Animal", value: \.name).grow()
      TableColumn("Home", value: \.home).priority(-1)
      TableColumn("Weight") { "\($0.weight) kg" }.trailing()
    }
  }
}
// snippet.end

// snippet.empty
struct Escapes: View {
  var escaped: [Resident] = []

  var body: some View {
    Table(escaped) {
      TableColumn("Animal", value: \.name).grow()
      TableColumn("Last seen", value: \.home)
    }
    .empty("Everybody is home.")
  }
}
// snippet.end

// snippet.disabled
struct Visits: View {
  var body: some View {
    Table(residents, selection: 1) {
      TableColumn("Animal", value: \.name).grow()
      TableColumn("Home", value: \.home)
    }
    .rowDisabled { $0.name == "Owl" }
    .onSelect { _ in }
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

@MainActor
func use<App: Application>(
  _ name: String, _ columns: Int, _ rows: Int, after steps: [String],
  _ app: @escaping @MainActor () -> App
) {
  let size = TerminalSize(columns: columns, rows: rows)
  pages.register(name, after: steps, viewports: [.custom(size)], make: app)
}

use("table-rows", 40, 6, after: []) { Residents() }
use("table-cells", 44, 5, after: []) { Checkup() }
use("table-picks", 40, 10, after: ["key Space", "key ArrowDown", "key Space"]) {
  Supper()
}
use(
  "table-sort", 36, 6,
  after: ["key ArrowUp", "key ArrowRight", "key Enter", "key Enter"]
) { Weights() }
picture("table-gauge", 40, 6) { Dinnertime() }
picture("table-wide", 40, 6) { Rounds() }
picture("table-narrow", 20, 6) { Rounds() }
picture("table-empty", 36, 3) { Escapes() }
picture("table-disabled", 30, 6) { Visits() }
card("table-card", 34, 6) {
  Table(residents, selection: 2) {
    TableColumn("Animal", value: \.name).grow()
    TableColumn("Home", value: \.home)
    TableColumn("Weight") { "\($0.weight) kg" }.trailing()
  }
  .onSelect { _ in }
}
await HarnessCLI.main(registry: pages)
