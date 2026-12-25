import TesseraCore
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// A state of the page: the wireframe that draws it, the sheet, and where the terminal's
/// cursor stands.
private struct State: Sendable, CustomTestStringConvertible {
  var wireframe: Wireframe
  var profile: TerminalProfile
  var caret: Int?
  /// The sheet the program shows once Enter is pressed in ``sheet``.
  var next: (@MainActor @Sendable () -> PickerSheet<EmptyView>)?
  var sheet: @MainActor @Sendable () -> AnyView

  var testDescription: String { wireframe.id ?? wireframe.path }

  init<Sheet: View>(
    _ wireframe: Wireframe, profile: TerminalProfile = listProbe, caret: Int? = nil,
    next: (@MainActor @Sendable () -> PickerSheet<EmptyView>)? = nil,
    sheet: @escaping @MainActor @Sendable () -> Sheet
  ) {
    self.wireframe = wireframe
    self.profile = profile
    self.caret = caret
    self.next = next
    self.sheet = { AnyView(sheet()) }
  }
}

/// The settings form with a state's sheet over it, whose main action has the program send
/// the state's next sheet.
@MainActor
private final class PickerSheetStateApp: @MainActor Application {
  private let state: State
  private var isNext = false

  var body: some View {
    PickerSheetForm(rows: state.wireframe.rowCount) {
      if let next = state.next {
        (isNext ? next() : PickerSheets.models()).onAction { _ in self.isNext = true }
      } else {
        state.sheet()
      }
    }
  }

  init(_ state: State) {
    self.state = state
  }

  func apply(_ event: InputEvent) {}
}

/// Where `screen` is not `wireframe`. The wireframe's caret, a stand-in for the terminal's
/// own cursor, holds `screen` to a cursor there. Over a letter the page leaves that letter
/// out, so its cell is not compared.
private func difference(
  of screen: ScreenGrid, from state: State
) -> String? {
  var wireframe = state.wireframe
  var screen = screen
  if let caret = state.caret,
    let row = wireframe.rows.firstIndex(where: { row in
      let characters = Array(row)
      return characters.count > caret && ["▏", "|"].contains(characters[caret])
    })
  {
    guard screen.isCursorVisible, screen.cursor.column == caret, screen.cursor.row == row
    else {
      return "the cursor is at \(screen.cursor), not at \(caret), \(row)"
    }
    var characters = Array(wireframe.rows[row])
    characters[caret] = " "
    wireframe.rows[row] = String(characters)
    screen.rows[row][caret] = screen.rows[row][1]
    for keyPath in [\Wireframe.styled, \Wireframe.monochrome] {
      guard var letters = wireframe[keyPath: keyPath]?.rows[row].map(\.self),
        caret < letters.count
      else {
        continue
      }
      letters[caret] = "."
      wireframe[keyPath: keyPath]?.rows[row] = String(letters)
    }
  }
  // The colour of a blank cell with no fill shows nowhere, so the page leaves it out.
  for (row, column) in screen.rows.indices.flatMap({ row in
    screen.rows[row].indices.map { (row, $0) }
  }) {
    let cell = screen.rows[row][column].cell
    if cell.character == " ", cell.background == .default, !cell.reverse,
      cell.underlineStyle == .none
    {
      screen.rows[row][column].cell = .blank
    }
  }
  return wireframe.difference(from: screen, column: 0, row: 0, isWholeScreen: true).map {
    "\($0)"
  }
}

private func states() throws -> [State] {
  try [
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "models-80"), caret: 14
    ) { PickerSheets.models() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "models-40"), caret: 4
    ) { PickerSheets.models() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "models-34"), caret: 4
    ) { PickerSheets.models() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "models-disabled-80"), caret: 14
    ) { PickerSheets.models(selection: "brook") },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "models-disabled-40"), caret: 4
    ) { PickerSheets.models(selection: "brook") },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "models-none-80"), caret: 19,
      next: { PickerSheets.noModels() },
      sheet: { PickerSheets.models() }),
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "models-none-40"), caret: 9,
      next: { PickerSheets.noModels() },
      sheet: { PickerSheets.models() }),
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "models-step-1-80"), caret: 14,
      next: { PickerSheets.models(isUpdated: true) },
      sheet: { PickerSheets.models() }),
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "models-step-1-40"), caret: 4,
      next: { PickerSheets.models(isUpdated: true) },
      sheet: { PickerSheets.models() }),
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "sessions-120")
    ) { PickerSheets.sessions(focus: .scopes) },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "sessions-80")
    ) { PickerSheets.sessions(focus: .scopes) },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "sessions-40")
    ) { PickerSheets.sessions(focus: .scopes) },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "sessions-strip-40")
    ) { PickerSheets.sessions(focus: .scopes, hasMoreChips: true) },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "sessions-step-1-80")
    ) { PickerSheets.sessions(focus: .preview) },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "sessions-step-1-40"), caret: 2
    ) { PickerSheets.sessions(focus: .preview) },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "screen-80"), caret: 3
    ) { PickerSheets.providers() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "screen-40"), caret: 3
    ) { PickerSheets.providers() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "timeline-80"), caret: 2
    ) { PickerSheets.turns() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "timeline-40"), caret: 2
    ) { PickerSheets.turns() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "tree-80")
    ) { PickerSheets.files() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "tree-40")
    ) { PickerSheets.files() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "columns-80"), caret: 2
    ) { PickerSheets.fleet() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "columns-40"), caret: 2
    ) { PickerSheets.fleet() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "actions-80")
    ) { PickerSheets.jobs() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "actions-40")
    ) { PickerSheets.jobs() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "preview-cards-80"), caret: 12
    ) { PickerSheets.cards() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "preview-cards-40"), caret: 2
    ) { PickerSheets.cards() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "preview-rows-with-a-preview-80"),
      caret: 15
    ) {
      PickerSheets.rowsWithPreview()
    },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "preview-rows-with-a-preview-40"),
      caret: 5
    ) {
      PickerSheets.rowsWithPreview()
    },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "states-80")
    ) { PickerSheets.services(.loading) },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "states-40")
    ) { PickerSheets.services(.loading) },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "states-step-1-80")
    ) { PickerSheets.services(.error) },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "states-step-1-40")
    ) { PickerSheets.services(.error) },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "states-step-2-80"), caret: 12
    ) { PickerSheets.services(.ready) },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "states-step-2-40"), caret: 2
    ) { PickerSheets.services(.ready) },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "preview-crowded-chips-80"), caret: 2
    ) { PickerSheets.crowdedChips() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "preview-crowded-chips-40"), caret: 2
    ) { PickerSheets.crowdedChips() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "ascii-80"), profile: listProbeASCII,
      caret: 14
    ) { PickerSheets.models() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "ascii-40"), profile: listProbeASCII,
      caret: 4
    ) { PickerSheets.models() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "mono-40"), profile: listNoColour,
      caret: 4
    ) { PickerSheets.models() },
  ]
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `PickerSheet in the wireframes of its page` {
  @Test(arguments: try states())
  fileprivate func `the sheet over the settings form is the page's wireframe`(
    state: State
  ) async throws {
    let screen = try await listScreen(
      of: { PickerSheetStateApp(state) }, columns: state.wireframe.columns,
      rows: state.wireframe.rowCount, profile: state.profile,
      keys: state.next == nil ? [] : [listKey(.enter)])
    let difference = difference(of: screen, from: state)
    #expect(difference == nil, "\(difference ?? "")")
  }
}
