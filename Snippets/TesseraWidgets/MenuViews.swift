// The views pictured on the Menu and MenuBar pages, and the split button of the Buttons page:
// what the keeper can do with an animal, and with the whole menagerie.

import Tessera
import TesseraHarness

// snippet.actions
final class OwlCard: Application {
  var state = "The owl is hungry."

  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      Menu(
        "Owl",
        items: [
          MenuItem("Feed") { self.state = "The owl is fed." }
            .keyboardShortcut("f"),
          MenuItem("Weigh") { self.state = "The owl weighs 480 g." }
            .keyboardShortcut("w"),
          .separator,
          MenuItem("Set free") { self.state = "The owl is gone." }
            .destructive(),
        ]
      )
      .keyboardShortcut("o")
      Text(state)
    }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.legend
final class FeedingTime: Application {
  var isHungry = true

  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      Menu(
        "Owl",
        items: [
          MenuItem("Feed the owl") { self.feed() }
            .keyboardShortcut("f")
            .keyLegend("feed")
            .disabled(!isHungry)
        ]
      )
      .keyboardShortcut("o")
      KeyLegend()
    }
  }

  func feed() { isHungry = false }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.rows
final class NightHouse: Application {
  var isQuiet = true
  var light = "Moonlight"

  var body: some View {
    Menu(
      "Night house",
      items: [
        MenuItem("Quiet hours") { self.isQuiet.toggle() }
          .checked(isQuiet),
        .header("Light"),
        lightRow("Dusk"),
        lightRow("Moonlight"),
        .separator,
        MenuItem("Open the doors")
          .disabled(reason: "The bats are asleep"),
      ]
    )
    .keyboardShortcut("n")
  }

  func lightRow(_ name: String) -> MenuItem {
    MenuItem(name) { self.light = name }
      .radio()
      .checked(light == name)
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.submenu
struct Moving: View {
  let move: (String) -> Void

  var body: some View {
    Menu(
      "Goat",
      items: [
        MenuItem("Brush"),
        MenuItem("Move to").submenu([
          MenuItem("Barn") { move("Barn") },
          MenuItem("Meadow") { move("Meadow") },
        ]),
      ]
    )
    .keyboardShortcut("g")
    .menuStyle(.dense)
  }
}
// snippet.end

// snippet.bar
final class Menagerie: Application {
  var state = "Good evening, keeper."
  var showsMap = false

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      MenuBar([
        MenuBarMenu(
          "Animals",
          items: [
            MenuItem("Admit") { self.state = "A hedgehog moves in." }
              .keyboardShortcut("ctrl", "a"),
            MenuItem("Count") { self.state = "All 48 are here." }
              .keyboardShortcut("ctrl", "k"),
          ]),
        MenuBarMenu(
          "View",
          items: [
            MenuItem("Map") { self.showsMap.toggle() }.checked(showsMap)
          ]),
      ])
      Text(state)
    }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.split
struct FeedButton: View {
  let feed: (String) -> Void

  var body: some View {
    Buttons(label: "Feed") {
      Button("Feed", role: .primary) { feed("the usual") }
        .keyboardShortcut("f")
      Menu(
        items: [
          MenuItem("Seeds") { feed("seeds") }.keyboardShortcut("s"),
          MenuItem("Worms") { feed("worms") }.keyboardShortcut("w"),
        ]
      )
      .role(.primary)
    }
    .split()
  }
}
// snippet.end

/// An app that shows one view and takes no keys of its own.
final class Page<Content: View>: Application {
  let content: Content

  var body: some View { content }

  init(_ content: Content) {
    self.content = content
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

@MainActor
func use<App: Application>(
  _ name: String, _ columns: Int, _ rows: Int, after steps: [String],
  _ app: @escaping @MainActor () -> App
) {
  let size = TerminalSize(columns: columns, rows: rows)
  pages.register(name, after: steps, viewports: [.custom(size)], make: app)
}

use("menu-open", 28, 7, after: ["key o"]) { OwlCard() }
use("menu-fed", 28, 3, after: ["key f"]) { OwlCard() }
use("menu-rows", 32, 11, after: ["key n"]) { NightHouse() }
picture("menu-submenu", 32, 6, after: ["key g", "key ArrowDown"]) { Moving { _ in } }
// The picture of a view in the gallery is 40 by 11 cells, the shape of a card.
picture("menu-card", 40, 11, after: ["key o"]) {
  Menu(
    "Owl",
    items: [
      MenuItem("Feed").keyboardShortcut("f"),
      MenuItem("Weigh").keyboardShortcut("w"),
      .separator,
      MenuItem("Set free").destructive(),
    ]
  )
  .keyboardShortcut("o")
  .frame(width: 16, height: 8, alignment: .topLeading)
  .frame(width: 40, height: 11, alignment: .center)
}

use("menubar-evening", 36, 3, after: []) { Menagerie() }
use("menubar-open", 36, 6, after: ["key F10"]) { Menagerie() }
picture("menubar-pill", 36, 3) {
  MenuBar([
    MenuBarMenu("Animals", items: [MenuItem("Count")]),
    MenuBarMenu("View", items: [MenuItem("Map")]),
  ])
  .icon(.layers)
  .menuBarStyle(.pill)
}
picture("menubar-card", 40, 11, after: ["key F10"]) {
  MenuBar([
    MenuBarMenu(
      "Animals",
      items: [
        MenuItem("Admit").keyboardShortcut("ctrl", "a"),
        MenuItem("Count").keyboardShortcut("ctrl", "k"),
      ]),
    MenuBarMenu("View", items: [MenuItem("Map")]),
  ])
  .frame(width: 34, height: 7, alignment: .top)
  .frame(width: 40, height: 11, alignment: .center)
}

picture("buttons-split-open", 24, 5, after: ["click role=menu"]) { FeedButton { _ in } }

await HarnessCLI.main(registry: pages)
