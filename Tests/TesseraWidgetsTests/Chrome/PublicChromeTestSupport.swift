import TesseraCore
import TesseraHarness
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput

/// A program that shows the view `make` builds from it, anew at each frame.
@MainActor
final class ProgramUnderTest: @MainActor Application {
  var isOpen = false
  var chosen: Berth?
  var chosenBinding: Binding<Berth?> {
    Binding(get: { self.chosen }, set: { self.chosen = $0 })
  }
  var said: [String] = []
  var typed = ""
  private let make: @MainActor (ProgramUnderTest) -> AnyView

  var body: some View { make(self) }

  init(_ make: @escaping @MainActor (ProgramUnderTest) -> some View) {
    self.make = { AnyView(make($0)) }
  }

  func apply(_ event: InputEvent) {}
}

struct Berth: Identifiable {
  var id: String
}

/// Runs `program` on a screen of `columns` by `rows`, presses each key of `keys`, and
/// returns the rows of the screen.
@MainActor
func screen(
  of program: ProgramUnderTest, columns: Int, rows: Int, after keys: [KeyCode] = []
) async throws -> [String] {
  var registry = ApplicationRegistry()
  registry.register("program", viewports: [.desktop]) { program }
  var screen: [String] = []
  try await registry.withHeadlessHost(
    "program", at: .custom(TerminalSize(columns: columns, rows: rows))
  ) { host in
    for key in keys {
      try await host.send(.key(Key(code: key)), queued: [])
    }
    screen = host.screen.textRows
  }
  return screen
}
