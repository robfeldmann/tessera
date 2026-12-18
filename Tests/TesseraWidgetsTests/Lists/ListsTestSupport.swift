import InlineSnapshotTesting
import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// A terminal that tells every role apart, as a styled wireframe needs.
let listProbe = TerminalProfile(colors: .truecolor, theme: .probe)

/// A terminal with no colour.
let listNoColour = TerminalProfile(colors: .none, environment: ["NO_COLOR": "1"])

/// A terminal with ASCII glyphs that tells every role apart.
let listProbeASCII = TerminalProfile(colors: .truecolor, glyphs: .ascii, theme: .probe)

/// A terminal with ASCII glyphs and no colour.
let listAscii = TerminalProfile(colors: .none, glyphs: .ascii)

/// The difference between what `root` draws and the wireframe `id` of the design page of
/// `kind`, or `nil` when they are the same cell for cell.
@MainActor
func listDifference<Root: View>(
  kind: String, id: String, columns: Int, profile: TerminalProfile = listProbe,
  of root: @escaping @MainActor () -> Root
) async throws -> String? {
  let wireframe = try Wireframe.fence("docs/design/kinds/\(kind).md", id)
  let screen = try await screen(
    of: root, columns: columns, rows: wireframe.rowCount, profile: profile)
  return wireframe.difference(from: screen, column: 0, row: 0, isWholeScreen: true).map {
    "\(id): \($0)"
  }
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
