// The views pictured on the pages of Input, Editor, Field and OneTimeCodeField: the keeper's
// desk at the menagerie.

import Tessera
import TesseraHarness

// snippet.input
final class NameTag: Application {
  var name = "Bramble"

  var body: some View {
    Input(text: Binding(get: { self.name }, set: { self.name = $0 }))
      .placeholder("Name the hedgehog")
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.search
final class AnimalSearch: Application {
  enum Place { case search, list }

  let animals = ["Bramble", "Fern", "Moth", "Pip"]
  var query = ""
  var place: Place? = .list
  var chosen: String? = "Bramble"

  var body: some View {
    let focus = Binding(get: { self.place }, set: { self.place = $0 })
    return VStack(alignment: .leading, spacing: 1) {
      Input(text: Binding(get: { self.query }, set: { self.query = $0 }))
        .icon(.search)
        .placeholder("Search the animals")
        .keyCaps("/")
        .clearable()
        .focused(focus, equals: .search)
      List(selection: Binding(get: { self.chosen }, set: { self.chosen = $0 })) {
        ForEach(animals.filter { query.isEmpty || $0.contains(query) }, id: \.self) {
          Item($0)
        }
      }
      .focused(focus, equals: .list)
    }
    .keyBinding("/", label: "search") { self.place = .search }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.buttons
final class Guestbook: Application {
  var line = "The owl winked"
  var signed: [String] = []

  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      Input(text: Binding(get: { self.line }, set: { self.line = $0 }))
        .buttons {
          Button("Sign", role: .primary) { self.sign() }
            .keyboardShortcut("enter")
            .disabled(line.isEmpty)
        }
      Text("Signed: \(signed.count)")
    }
  }

  func sign() {
    signed.append(line)
    line = ""
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.stepper
final class Rations: Application {
  var worms = 12

  var body: some View {
    Input(text: "\(worms)")
      .prefix("Feed")
      .unit("worms")
      .stepper(
        onIncrement: { self.worms += 1 },
        onDecrement: { self.worms -= 1 })
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.secret
final class GatePass: Application {
  var password = "nightjar"

  var body: some View {
    Input(text: Binding(get: { self.password }, set: { self.password = $0 }))
      .secret()
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.editor
final class NightLog: Application {
  var text = "The bats left at dusk.\nThe owl stayed to supervise."

  var body: some View {
    Editor(text: Binding(get: { self.text }, set: { self.text = $0 }))
      .placeholder("What happened tonight?")
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.send
final class NoteToKeeper: Application {
  var draft = "Pip has hidden the spoon again."
  var sent = 0

  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      Editor(text: Binding(get: { self.draft }, set: { self.draft = $0 }))
        .placeholder("Write to the day keeper")
        .lineLimit(4)
        .buttons {
          if !draft.isEmpty {
            Button("Clear") { self.draft = "" }
          }
          Button("Send", role: .primary) { self.send() }
            .keyboardShortcut("ctrl", "s")
            .disabled(draft.isEmpty)
        }
        .characterLimit(80)
      Text("Sent: \(sent)")
    }
  }

  func send() {
    sent += 1
    draft = ""
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.numbers
struct Rules: View {
  var body: some View {
    Editor(text: "Knock before entering the badger's room.\nNever wake the bear.")
      .lineNumbers()
  }
}
// snippet.end

// snippet.suggestion
final class Whereabouts: Application {
  var text = "The fox is"

  var body: some View {
    Editor(text: Binding(get: { self.text }, set: { self.text = $0 }))
      .suggestedText(text == "The fox is" ? " in the henhouse" : nil)
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.form
final class SignIn: Application {
  var email = "keeper@menagerie.example"
  var password = "owl"

  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      Field("Email") {
        Input(text: Binding(get: { self.email }, set: { self.email = $0 }))
      }
      Field("Password") {
        Input(text: Binding(get: { self.password }, set: { self.password = $0 }))
          .secret()
      }
      .hint("The owl knows it")
      .required()
    }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.error
struct Weight: View {
  var body: some View {
    Field("Weight") {
      Input(text: "a lot").unit("kg")
    }
    .hint("Weigh the bear while it sleeps")
    .error("Enter a number")
  }
}
// snippet.end

// snippet.grid
struct Admission: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      Field("Name") { Input(text: "Fern") }
        .labelWidth(.characters(9))
      Field("Species") { Input(text: "Roe deer") }
        .labelWidth(.characters(9))
      Field("Diet") { Input(text: "Hats") }
        .labelWidth(.characters(9))
    }
    .fieldStyle(.grid)
  }
}
// snippet.end

// snippet.code
final class DoorCode: Application {
  var code = "314"

  var body: some View {
    OneTimeCodeField(
      text: Binding(get: { self.code }, set: { self.code = $0 }), length: 6
    )
    .group(3)
    .hint("The code is on the owl's collar")
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.wrong
final class DoorCheck: Application {
  var code = ""

  var body: some View {
    OneTimeCodeField(
      text: Binding(get: { self.code }, set: { self.code = $0 }), length: 4
    )
    .group(2)
    .mask(.dot)
    .state(code.count == 4 && code != "2718" ? .error : nil)
    .hint(code.count == 4 && code != "2718" ? "The owl shakes its head" : "Four digits")
  }

  func apply(_ event: InputEvent) {}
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

use("input-name", 36, 1, after: []) { NameTag() }
use("input-search", 36, 6, after: []) { AnimalSearch() }
use("input-search-typed", 36, 6, after: ["key /", "type \"er\""]) { AnimalSearch() }
use("input-buttons", 36, 3, after: []) { Guestbook() }
use("input-signed", 36, 3, after: ["key Enter"]) { Guestbook() }
use("input-stepper", 36, 1, after: []) { Rations() }
use("input-secret", 36, 1, after: []) { GatePass() }
use("editor-log", 40, 3, after: []) { NightLog() }
use("editor-send", 40, 5, after: []) { NoteToKeeper() }
picture("editor-numbers", 32, 4) { Rules() }
use("editor-suggestion", 36, 2, after: []) { Whereabouts() }
use("field-form", 36, 7, after: []) { SignIn() }
picture("field-error", 36, 3) { Weight() }
picture("field-grid", 40, 5) { Admission() }
use("code-door", 40, 5, after: []) { DoorCode() }
use("code-wrong", 40, 5, after: ["type \"1234\""]) { DoorCheck() }
card("input-card", 30) {
  Input(text: "Bramble").clearable()
}
card("editor-card", 32) {
  Editor(text: "Pip has hidden the spoon.\nAgain.")
    .buttons { Button("Send", role: .primary) {} }
}
card("field-card", 30) {
  Field("Password") { Input(text: "nightjar").secret() }
    .hint("The owl knows it")
}
card("code-card") {
  OneTimeCodeField(text: "3141", length: 6).group(3)
}
await HarnessCLI.main(registry: pages)
