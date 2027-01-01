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
  var next: (@MainActor @Sendable () -> SearchPanelControl<EmptyView>)?
  var sheet: @MainActor @Sendable () -> AnyView

  var testDescription: String { wireframe.id ?? wireframe.path }

  init<Sheet: View>(
    _ wireframe: Wireframe, profile: TerminalProfile = listProbe, caret: Int? = nil,
    next: (@MainActor @Sendable () -> SearchPanelControl<EmptyView>)? = nil,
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
private final class SearchPanelStateApp: @MainActor Application {
  private let state: State
  private var isNext = false

  var body: some View {
    SearchPanelForm(rows: state.wireframe.rowCount) {
      if let next = state.next {
        (isNext ? next() : SearchPanels.models()).onAction { _ in self.isNext = true }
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
    ) { SearchPanels.models() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "models-40"), caret: 4
    ) { SearchPanels.models() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "models-34"), caret: 4
    ) { SearchPanels.models() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "models-disabled-80"), caret: 14
    ) { SearchPanels.models(selection: "brook") },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "models-disabled-40"), caret: 4
    ) { SearchPanels.models(selection: "brook") },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "models-none-80"), caret: 19,
      next: { SearchPanels.noModels() },
      sheet: { SearchPanels.models() }),
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "models-none-40"), caret: 9,
      next: { SearchPanels.noModels() },
      sheet: { SearchPanels.models() }),
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "models-step-1-80"), caret: 14,
      next: { SearchPanels.models(isUpdated: true) },
      sheet: { SearchPanels.models() }),
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "models-step-1-40"), caret: 4,
      next: { SearchPanels.models(isUpdated: true) },
      sheet: { SearchPanels.models() }),
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "sessions-120")
    ) { SearchPanels.sessions(focus: .scopes) },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "sessions-80")
    ) { SearchPanels.sessions(focus: .scopes) },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "sessions-40")
    ) { SearchPanels.sessions(focus: .scopes) },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "sessions-strip-40")
    ) { SearchPanels.sessions(focus: .scopes, hasMoreChips: true) },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "sessions-step-1-80")
    ) { SearchPanels.sessions(focus: .preview) },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "sessions-step-1-40"), caret: 2
    ) { SearchPanels.sessions(focus: .preview) },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "screen-80"), caret: 3
    ) { SearchPanels.providers() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "screen-40"), caret: 3
    ) { SearchPanels.providers() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "timeline-80"), caret: 2
    ) { SearchPanels.turns() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "timeline-40"), caret: 2
    ) { SearchPanels.turns() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "tree-80")
    ) { SearchPanels.files() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "tree-40")
    ) { SearchPanels.files() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "columns-80"), caret: 2
    ) { SearchPanels.fleet() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "columns-40"), caret: 2
    ) { SearchPanels.fleet() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "actions-80")
    ) { SearchPanels.jobs() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "actions-40")
    ) { SearchPanels.jobs() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "preview-cards-80"), caret: 12
    ) { SearchPanels.cards() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "preview-cards-40"), caret: 2
    ) { SearchPanels.cards() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "preview-rows-with-a-preview-80"),
      caret: 15
    ) {
      SearchPanels.rowsWithPreview()
    },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "preview-rows-with-a-preview-40"),
      caret: 5
    ) {
      SearchPanels.rowsWithPreview()
    },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "states-80")
    ) { SearchPanels.services(.loading) },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "states-40")
    ) { SearchPanels.services(.loading) },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "states-step-1-80")
    ) { SearchPanels.services(.failed) },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "states-step-1-40")
    ) { SearchPanels.services(.failed) },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "states-step-2-80"), caret: 12
    ) { SearchPanels.services(.ready) },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "states-step-2-40"), caret: 2
    ) { SearchPanels.services(.ready) },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "preview-crowded-chips-80"), caret: 2
    ) { SearchPanels.crowdedChips() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "preview-crowded-chips-40"), caret: 2
    ) { SearchPanels.crowdedChips() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "ascii-80"), profile: listProbeASCII,
      caret: 14
    ) { SearchPanels.models() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "ascii-40"), profile: listProbeASCII,
      caret: 4
    ) { SearchPanels.models() },
    State(
      Wireframe.fence("docs/design/kinds/picker.md", "mono-40"), profile: listNoColour,
      caret: 4
    ) { SearchPanels.models() },
  ]
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `SearchPanel in the wireframes of its page` {
  @Test(arguments: try states())
  fileprivate func `the sheet over the settings form is the page's wireframe`(
    state: State
  ) async throws {
    let screen = try await listScreen(
      of: { SearchPanelStateApp(state) }, columns: state.wireframe.columns,
      rows: state.wireframe.rowCount, profile: state.profile,
      keys: state.next == nil ? [] : [listKey(.enter)])
    let difference = difference(of: screen, from: state)
    #expect(difference == nil, "\(difference ?? "")")
  }
}
