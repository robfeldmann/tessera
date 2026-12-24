import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// A terminal that tells every role apart, as a styled wireframe needs.
let listProbe = TerminalProfile(colors: .truecolor, theme: .probe)

/// A terminal with no colour.
let listNoColour = TerminalProfile(colors: .none, environment: ["NO_COLOR": "1"])

/// A terminal with ASCII glyphs that tells every role apart.
let listProbeASCII = TerminalProfile(colors: .truecolor, glyphs: .ascii, theme: .probe)

/// A terminal with ASCII glyphs and no colour.
let listAscii = TerminalProfile(colors: .none, glyphs: .ascii)

/// An application whose root view is `root`.
@MainActor
final class ListViewApp<Root: View>: @MainActor Application {
  private let root: @MainActor () -> Root

  var body: some View { root() }

  init(_ root: @escaping @MainActor () -> Root) {
    self.root = root
  }

  func apply(_ event: InputEvent) {}
}

/// The screen a host's closure saw, handed out of it.
@MainActor
private final class ListShot {
  var screen: ScreenGrid?
}

/// The screen `app` shows at `columns` by `rows` on a terminal of `profile`, after the
/// host has been sent `keys`.
@MainActor
func listScreen<App: Application>(
  of app: @escaping @MainActor () -> App, columns: Int, rows: Int,
  profile: TerminalProfile = listProbe, keys: [InputEvent] = []
) async throws -> ScreenGrid {
  var registry = ApplicationRegistry()
  registry.register("view", viewports: [.desktop]) { app() }
  let shot = ListShot()
  try await registry.withHeadlessHost(
    "view", at: .custom(TerminalSize(columns: columns, rows: rows)), terminal: profile
  ) { host in
    for key in keys {
      try await host.send(key, queued: [])
    }
    shot.screen = host.screen
  }
  return try #require(shot.screen)
}

/// The style of each cell of `screen` that shows `glyph`, top first.
func styles(of glyph: Character, in screen: ScreenGrid) -> [String] {
  screen.rows.joined().filter { $0.cell.character == glyph }.map {
    ScreenGrid.style(of: $0.cell, palette: screen.palette)
  }
}

/// The difference between what `app` shows after `keys` and the wireframe `id` of the design
/// page of `kind`, or `nil` when they are the same cell for cell.
@MainActor
func listDifference<App: Application>(
  kind: String, id: String, columns: Int, profile: TerminalProfile = listProbe,
  keys: [InputEvent] = [], app: @escaping @MainActor () -> App
) async throws -> String? {
  let wireframe = try Wireframe.fence("docs/design/kinds/\(kind).md", id)
  let screen = try await listScreen(
    of: app, columns: columns, rows: wireframe.rowCount, profile: profile, keys: keys)
  return wireframe.difference(from: screen, column: 0, row: 0, isWholeScreen: true).map {
    "\(id): \($0)"
  }
}

/// The difference between what `root` draws and the wireframe `id` of the design page of
/// `kind`, or `nil` when they are the same cell for cell.
@MainActor
func listDifference<Root: View>(
  kind: String, id: String, columns: Int, profile: TerminalProfile = listProbe,
  of root: @escaping @MainActor () -> Root
) async throws -> String? {
  try await listDifference(
    kind: kind, id: id, columns: columns, profile: profile
  ) { ListViewApp(root) }
}

/// The key `character` as raw input.
func listKey(_ character: Character) -> InputEvent {
  .key(Key(code: .character(character)))
}

/// The key `code` as raw input.
func listKey(_ code: KeyCode) -> InputEvent {
  .key(Key(code: code))
}

/// A press of `button` at `column` and `row`.
func listClick(
  _ button: MouseButton = .left, column: Int, row: Int
) -> InputEvent {
  .mouse(
    MouseEvent(
      kind: .press(button), position: TerminalPosition(column: column, row: row)))
}
