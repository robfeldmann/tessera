// The views pictured on the Stacktrace page: the night the menagerie's feeding program
// stopped at the owl.

import Tessera
import TesseraHarness

let failure = StackError(type: "Fault", message: "No mice left for the owl")

// snippet.calls
let calls = [
  StackFrame(function: "serve", file: "Pantry.swift", line: 12)
    .source(
      StackSource(
        [
          "func serve(_ food: Food) throws {", "  guard stock[food] > 0 else {",
          "    throw Fault(food)", "  }",
        ],
        firstLine: 10)),
  StackFrame(function: "feed", file: "Rounds.swift", line: 31)
    .source(
      StackSource(
        ["func feed(_ animal: Animal) throws {", "  try serve(animal.food)", "}"],
        firstLine: 30)),
  StackFrame(function: "resume", file: "Clockwork.swift", line: 208).library(),
  StackFrame(function: "tick", file: "Clockwork.swift", line: 90).library(),
  StackFrame(function: "main", file: "Menagerie.swift", line: 4),
]
// snippet.end

// snippet.failure
struct NightReport: View {
  var body: some View {
    Stacktrace(failure, frames: calls)
  }
}
// snippet.end

// snippet.choose
final class Inspection: Application {
  var call: Int?
  var opened = "Nothing opened."

  var body: some View {
    VStack(spacing: 1) {
      Stacktrace(
        failure, frames: calls,
        selection: Binding(get: { self.call }, set: { self.call = $0 })
      )
      .onActivate { frame in
        self.opened = "Opened \(calls[frame].file ?? "")."
      }
      Text(opened)
    }
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.mono
struct Logbook: View {
  var body: some View {
    Stacktrace(failure, frames: calls)
      .stacktraceStyle(.mono)
  }
}
// snippet.end

// snippet.split
struct Desk: View {
  var body: some View {
    Stacktrace(failure, frames: calls)
      .stacktraceStyle(.split)
  }
}
// snippet.end

// snippet.message
struct Note: View {
  var body: some View {
    Stacktrace(StackError(type: "Fault", message: "The gate is stuck"))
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

picture("stacktrace-failure", 47, 13) { NightReport() }
use(
  "stacktrace-library", 47, 17, after: ["key ArrowDown", "key ArrowDown", "key Enter"]
) { Inspection() }
use("stacktrace-choose", 47, 14, after: ["key ArrowDown", "key Enter"]) { Inspection() }
picture("stacktrace-mono", 44, 6) { Logbook() }
picture("stacktrace-split", 72, 6) { Desk() }
picture("stacktrace-message", 40, 3) { Note() }
card("stacktrace-card", 36, 7) {
  Stacktrace(failure, frames: Array(calls.dropFirst()))
}
await HarnessCLI.main(registry: pages)
