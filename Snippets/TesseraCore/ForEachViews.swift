// The views pictured on the ForEach page: more of the keeper's reminders that
// BoxViews.swift starts.
import Tessera
import TesseraHarness

// snippet.chores
struct Animal: Identifiable {
  let id: Int
  let name: String
  let chore: String
}

struct Chores: View {
  let animals: [Animal]

  var body: some View {
    VStack {
      ForEach(animals) { animal in
        Text("[ ] \(animal.chore) the \(animal.name)")
      }
    }
  }
}
// snippet.end

// snippet.row
struct Residents: View {
  let names: [String]

  var body: some View {
    HStack(spacing: 1) {
      Text("Awake:")
      ForEach(names, id: \.self) { name in
        Badge(name)
      }
    }
  }
}
// snippet.end

// snippet.byName
struct SupperByName: View {
  let animals: [String]
  let isFed: (String) -> Binding<Bool>

  var body: some View {
    VStack {
      ForEach(animals, id: \.self) { animal in
        Toggle(animal, isOn: isFed(animal))
      }
    }
  }
}
// snippet.end

// snippet.byPlace
struct SupperByPlace: View {
  let animals: [String]
  let isFed: (String) -> Binding<Bool>

  var body: some View {
    VStack {
      ForEach(animals.indices, id: \.self) { place in
        Toggle(animals[place], isOn: isFed(animals[place]))
      }
    }
  }
}
// snippet.end

let animals = [
  Animal(id: 1, name: "owl", chore: "Wake"),
  Animal(id: 2, name: "otter", chore: "Dry"),
  Animal(id: 3, name: "octopus", chore: "Count"),
]

// Supper for three animals. `x` takes the owl off the list, as it has gone to bed.
final class Supper: Application {
  let byPlace: Bool
  var animals = ["Owl", "Otter", "Newt"]
  var fed: Set<String> = []

  var body: some View {
    let isFed = { (animal: String) in
      Binding(
        get: { self.fed.contains(animal) },
        set: { fed in
          if fed { self.fed.insert(animal) } else { self.fed.remove(animal) }
        })
    }
    return VStack {
      if byPlace {
        SupperByPlace(animals: animals, isFed: isFed)
      } else {
        SupperByName(animals: animals, isFed: isFed)
      }
    }
    .keyBinding("x", label: "to bed") { self.animals.removeFirst() }
  }

  init(byPlace: Bool) {
    self.byPlace = byPlace
  }

  func apply(_ event: InputEvent) {}
}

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
func supper(_ name: String, byPlace: Bool, after steps: [String]) {
  let size = TerminalSize(columns: 26, rows: 3)
  pages.register(name, after: steps, viewports: [.custom(size)]) {
    Supper(byPlace: byPlace)
  }
}

picture("foreach-chores", 30, 3) { Chores(animals: animals) }
picture("foreach-row", 34, 1) { Residents(names: ["Owl", "Otter", "Newt"]) }
supper("foreach-supper", byPlace: false, after: ["key Tab"])
supper("foreach-by-name", byPlace: false, after: ["key Tab", "key x", "key Space"])
supper("foreach-by-place", byPlace: true, after: ["key Tab", "key x", "key Space"])
card("foreach-card") { Chores(animals: animals) }
await HarnessCLI.main(registry: pages)
