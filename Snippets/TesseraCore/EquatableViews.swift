// The views pictured on the EquatableView page: more of the keeper's reminders that
// BoxViews.swift starts.
import Tessera
import TesseraHarness

// snippet.meals
struct Meals: View, Equatable {
  let animal: String
  let meals: Int
  let feed: () -> Void

  var body: some View {
    VStack {
      Text("\(animal): \(meals) meals")
      Button("Feed", action: feed)
    }
  }

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.animal == rhs.animal && lhs.meals == rhs.meals
  }
}
// snippet.end

// snippet.stale
struct StaleMeals: View, Equatable {
  let animal: String
  let meals: Int
  let feed: () -> Void

  var body: some View {
    VStack {
      Text("\(animal): \(meals) meals")
      Button("Feed", action: feed)
    }
  }

  // `meals` is missing, so a new count looks like no change.
  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.animal == rhs.animal
  }
}
// snippet.end

// snippet.wrapper
struct Otter: View {
  let meals: Int
  let feed: () -> Void

  var body: some View {
    Meals(animal: "Otter", meals: meals, feed: feed)
      .equatable()
  }
}
// snippet.end

// The keeper's log, which counts every meal, over the view under test.
final class Feeding: Application {
  let isStale: Bool
  var meals = 0

  var body: some View {
    let feed = { self.meals += 1 }
    return VStack(spacing: 1) {
      if isStale {
        StaleMeals(animal: "Otter", meals: meals, feed: feed)
      } else {
        Otter(meals: meals, feed: feed)
      }
      Text("Meals in the log: \(meals)")
    }
  }

  init(isStale: Bool) {
    self.isStale = isStale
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
func feeding(_ name: String, isStale: Bool, after steps: [String]) {
  let size = TerminalSize(columns: 26, rows: 4)
  pages.register(name, after: steps, viewports: [.custom(size)]) {
    Feeding(isStale: isStale)
  }
}

feeding("equatable-meals", isStale: false, after: ["click label=Feed"])
feeding("equatable-stale", isStale: true, after: ["click label=Feed"])
card("equatable-card", 26, 2) { Otter(meals: 2) {} }
await HarnessCLI.main(registry: pages)
