// The views pictured on the TabBar, Breadcrumb, Pagination, and Carousel pages: the ways
// around the menagerie's records.

import Tessera
import TesseraHarness

// snippet.places
enum Place: String {
  case animals, feeding, vet
}

final class Records: Application {
  var place = Place.animals

  var body: some View {
    VStack(spacing: 1) {
      TabBar(
        selection: Binding(get: { self.place }, set: { self.place = $0 }),
        items: [
          TabBarItem("Animals", value: .animals).count(48),
          TabBarItem("Feeding", value: .feeding),
          TabBarItem("Vet", value: .vet).count("new"),
        ])
      Text("The \(place.rawValue) page")
    }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.filled
final class Grounds: Application {
  var place = "Aviary"

  var body: some View {
    TabBar(
      selection: Binding(get: { self.place }, set: { self.place = $0 }),
      items: [
        TabBarItem("Aviary", value: "Aviary").icon(.wave),
        TabBarItem("Burrows", value: "Burrows").icon(.layers),
        TabBarItem("Stores", value: "Stores").menu([
          TabBarMenuItem("Feed", value: "Feed").detail(12),
          TabBarMenuItem("Straw", value: "Straw").detail("low"),
        ]),
      ]
    )
    .tabBarStyle(.filled)
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.folded
struct Wings: View {
  var body: some View {
    TabBar(
      selection: .constant("Reptiles"),
      items: ["Mammals", "Birds", "Reptiles", "Insects", "Fish"].map {
        TabBarItem($0, value: $0)
      }
    )
    .keys(.digits)
  }
}
// snippet.end

// snippet.path
final class Finder: Application {
  var path = ["Zoo", "Aviary", "Barn owl"]

  var body: some View {
    VStack(spacing: 1) {
      Breadcrumb(path.map { BreadcrumbItem($0, value: $0) })
        .onSelect { place in
          self.path = Array(self.path.prefix { $0 != place }) + [place]
        }
      Text("Looking at \(path.last ?? "nothing")")
    }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.fold
struct Lineage: View {
  var body: some View {
    Breadcrumb(
      ["Zoo", "East wing", "Aviary", "Owls", "Barn owl"].map {
        BreadcrumbItem($0, value: $0)
      }
    )
    .max(3)
    .onSelect { _ in }
  }
}
// snippet.end

// snippet.filepath
struct Ledger: View {
  var body: some View {
    Breadcrumb([
      BreadcrumbItem("records", value: "records").icon(.folder),
      BreadcrumbItem("2026", value: "2026"),
      BreadcrumbItem("owls.md", value: "owls.md"),
    ])
    .breadcrumbStyle(.path)
  }
}
// snippet.end

// snippet.range
final class Visitors: Application {
  var page = 3

  var body: some View {
    Pagination(
      page: Binding(get: { self.page }, set: { self.page = $0 }),
      total: 148, pageSize: 10, noun: "visitors")
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.pages
struct Shelves: View {
  var body: some View {
    Pagination(page: 9, pages: 26)
      .onChange { _ in }
      .paginationStyle(.pages)
  }
}
// snippet.end

// snippet.more
final class Sightings: Application {
  var page = 1

  var body: some View {
    Pagination(page: page, total: 45, pageSize: 20, noun: "sightings")
      .more()
      .onMore { self.page += 1 }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.slides
final class Tour: Application {
  var stop = 0

  var body: some View {
    Carousel(index: Binding(get: { self.stop }, set: { self.stop = $0 })) {
      Text("The owls wake at dusk.").help("Owls")
      Text("The otters are fed at four.").help("Otters")
      Text("The tortoise is in no hurry.").help("Tortoise")
    }
    .slideHeight(lines: 5)
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.arrows
struct Postcards: View {
  var body: some View {
    Carousel(index: 1) {
      Text("Greetings from the reed beds.")
      Text("Wish you were here, said the heron.")
      Text("Home soon.")
    }
    .slideHeight(lines: 5)
    .onChange { _ in }
    .carouselStyle(.arrows)
  }
}
// snippet.end

// snippet.strip
struct Rota: View {
  var body: some View {
    Carousel(index: 1) {
      Text("Ada has the keys.").help("Monday")
      Text("Bram mends the fence.").help("Tuesday")
      Text("Cy counts the ducks.").help("Friday")
    }
    .slideHeight(lines: 5)
    .onChange { _ in }
    .carouselStyle(.strip)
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

use("tabbar-places", 36, 3, after: []) { Records() }
use("tabbar-chosen", 36, 3, after: ["key ]"]) { Records() }
use("tabbar-filled", 40, 1, after: []) { Grounds() }
use("tabbar-menu", 40, 5, after: ["click label=Stores"]) { Grounds() }
picture("tabbar-folded", 34, 1) { Wings() }
card("tabbar-card", 34) {
  TabBar(
    selection: "Birds",
    items: ["Mammals", "Birds", "Fish"].map { TabBarItem($0, value: $0) })
}

use("breadcrumb-path", 36, 3, after: []) { Finder() }
use("breadcrumb-up", 36, 3, after: ["key Enter"]) { Finder() }
picture("breadcrumb-fold", 40, 1) { Lineage() }
picture("breadcrumb-filepath", 36, 1) { Ledger() }
card("breadcrumb-card") {
  Breadcrumb(["Zoo", "Aviary", "Barn owl"].map { BreadcrumbItem($0, value: $0) })
}

use("pagination-range", 36, 1, after: []) { Visitors() }
picture("pagination-pages", 36, 1) { Shelves() }
use("pagination-more", 36, 2, after: []) { Sightings() }
use("pagination-done", 36, 2, after: ["key Enter", "key Enter"]) { Sightings() }
card("pagination-card", 34) {
  Pagination(page: 3, total: 148, pageSize: 10, noun: "visitors").onChange { _ in }
}

use("carousel-slides", 40, 6, after: []) { Tour() }
use("carousel-next", 40, 6, after: ["key ArrowRight"]) { Tour() }
picture("carousel-arrows", 40, 6) { Postcards() }
picture("carousel-strip", 40, 8) { Rota() }
card("carousel-card", 36) {
  Carousel(index: 0) {
    Text("The owls wake at dusk.").help("Owls")
    Text("The otters are fed at four.").help("Otters")
  }
  .slideHeight(lines: 5)
  .onChange { _ in }
}

await HarnessCLI.main(registry: pages)
