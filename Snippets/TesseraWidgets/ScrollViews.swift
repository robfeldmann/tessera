// The views pictured on the ScrollView page: days and nights at the keeper's menagerie that
// are longer than the terminal is tall.

import Tessera
@_spi(Kinds) import TesseraHarness

// snippet.rounds
struct Rounds: View {
  var body: some View {
    Box(title: "Rounds") {
      ScrollView {
        VStack {
          Text("[x] Wake the owl")
          Text("[x] Apologize to the owl")
          Text("[ ] Count the honeybees")
          Text("[ ] Find the chameleon")
          Text("[ ] Weigh the elephant")
          Text("[ ] Repair the scale")
          Text("[ ] Find the chameleon again")
        }
      }
    }
  }
}
// snippet.end

// snippet.feeding
struct Feeding: View {
  var body: some View {
    ScrollView(spacing: 1) {
      Text("Hare: carrots, and then more carrots")
      Text("Octopus: crab, in a jar it can open")
      Text("Owl: refuses to discuss it by day")
      Text("Chameleon: crickets, if it can be found")
    }
  }
}
// snippet.end

// snippet.gates
struct Gates: View {
  var body: some View {
    ScrollView(.horizontal) {
      Text("Gate 1 open   Gate 2 open   Gate 3 stuck   Gate 4 ask the goat")
    }
  }
}
// snippet.end

// snippet.night
struct NightLog: View {
  let entries: [String]

  var body: some View {
    Box(title: "Night log") {
      ScrollView {
        ForEach(entries, id: \.self) { entry in
          Text(entry)
        }
      }
      .followsEnd()
      .noun("entry", plural: "entries")
    }
  }
}
// snippet.end

// snippet.watch
final class NightWatch: Application {
  var entries = Array(nightEntries.prefix(5))
  var isFollowing = true

  var body: some View {
    let following = Binding(
      get: { self.isFollowing }, set: { self.isFollowing = $0 })
    return VStack {
      ScrollView {
        ForEach(entries, id: \.self) { entry in
          Text(entry)
        }
      }
      .followsEnd(following)
      Text(isFollowing ? "Following the log" : "Paused. Press f to follow.")
        .foreground(.ansi(isFollowing ? .green : .yellow))
    }
    .keyBinding("f", label: "follow") { self.isFollowing = true }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.fade
struct FadingRounds: View {
  let chores: [String]

  var body: some View {
    ScrollView {
      ForEach(chores, id: \.self) { chore in
        Text(chore)
      }
    }
    .noun("chore")
    .scrollViewStyle(.fade)
  }
}
// snippet.end

let nightEntries = [
  "21:04 The owl is up",
  "21:10 The octopus is up too",
  "21:32 The octopus is out",
  "21:33 Gates locked",
  "21:40 The octopus is back",
  "21:41 Counted its arms: 8",
  "21:58 The owl asks who",
  "22:15 The owl asks again",
]

let chores = [
  "[x] Wake the owl",
  "[x] Apologize to the owl",
  "[ ] Count the honeybees",
  "[ ] Find the chameleon",
  "[ ] Weigh the elephant",
  "[ ] Repair the scale",
  "[ ] Find the chameleon again",
]

// The night log of an app that writes the next entry when `n` is pressed.
final class NightShift: Application {
  var count = 5

  var body: some View {
    NightLog(entries: Array(nightEntries.prefix(count)))
      .keyBinding("n", label: "next entry") { self.count += 1 }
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
func night(_ name: String, after steps: [String]) {
  let size = TerminalSize(columns: 34, rows: 6)
  pages.register(name, after: steps, viewports: [.custom(size)]) { NightShift() }
}

@MainActor
func watch(_ name: String, after steps: [String]) {
  let size = TerminalSize(columns: 34, rows: 5)
  pages.register(name, after: steps, viewports: [.custom(size)]) { NightWatch() }
}

picture("scroll-rest", 34, 6) { Rounds() }
picture("scroll-end", 34, 6, after: ["key End"]) { Rounds() }
picture("scroll-spacing", 40, 5) { Feeding() }
picture("scroll-sideways", 34, 2) { Gates() }
night("scroll-log", after: [])
night("scroll-log-new", after: ["key n"])
night("scroll-log-away", after: ["key ArrowUp", "key n", "key n"])
watch("scroll-watch", after: [])
watch("scroll-watch-paused", after: ["key ArrowUp"])
picture("scroll-fade", 34, 5) { FadingRounds(chores: chores) }
picture("scroll-fade-middle", 34, 5, after: ["key ArrowDown"]) {
  FadingRounds(chores: chores)
}
card("scroll-card", 32, 6) { Rounds() }
await HarnessCLI.main(registry: pages)
