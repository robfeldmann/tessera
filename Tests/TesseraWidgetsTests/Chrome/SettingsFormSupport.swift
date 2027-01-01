import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraTerminalSnapshotSupport
import Testing

@testable import TesseraHarness
@testable import TesseraWidgets

// MARK: - The page behind

/// A line of the settings form: what stands to the left of its field, or the header.
struct FormWords: LeafView {
  static var header: Self {
    var words = Self("")
    words.runs = [
      (0, "Settings", .primary, true), (10, "vale-api", .secondary, false),
    ]
    words.columns = 18
    return words
  }

  var runs: [(column: Int, text: String, role: StyleRole?, bold: Bool)]
  var columns: Int

  init(_ label: String, hasFocus: Bool = false) {
    // The label ends in column 11, and the field starts in column 14.
    runs = [(max(0, 12 - label.count), label, hasFocus ? .focus : nil, hasFocus)]
    columns = 14
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: columns, rows: 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    for run in runs {
      var style = environment.defaultStyle
      if let role = run.role {
        style = style.merging(environment.styleRoles[role])
      }
      if run.bold {
        style = style.merging(Style(attributes: .bold))
      }
      region.write(
        run.text, at: TerminalPosition(column: run.column, row: 0), style: style)
    }
  }
}

/// A field of the settings form at rest, as `Input` and `Picker` draw one.
struct FormField: LeafView {
  var value: String
  var isSelect = false

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 1_000, rows: 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let columns = region.bounds.size.columns
    let roles = environment.styleRoles
    let hasSurface = roles[.surface].background != .default
    var style = environment.defaultStyle.merging(roles[.primary])
    if hasSurface {
      style = style.merging(roles[.surface])
    }
    region.fill(
      Cell(content: .blank, style: style),
      in: Rect(column: 0, row: 0, columns: columns, rows: 1))
    if !hasSurface {
      region.write("│", at: TerminalPosition(column: 0, row: 0), style: style)
      region.write("│", at: TerminalPosition(column: columns - 1, row: 0), style: style)
    }
    region.write(value, at: TerminalPosition(column: 1, row: 0), style: style)
    if isSelect {
      var marker = environment.defaultStyle.merging(roles[.secondary])
      if hasSurface {
        marker = marker.merging(roles[.surface])
      }
      region.write(
        environment.charset == .ascii ? "v" : "▾",
        at: TerminalPosition(column: columns - 2, row: 0), style: marker)
    }
  }
}

/// The dock of the anchor states: a rule over a command being typed, which holds focus and
/// so the terminal's cursor.
private struct Prompt: LeafView, DescribedView {
  var viewDescription: ViewDescription { ViewDescription(role: "prompt") }

  var isFocusable: Bool { true }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 1_000, rows: 2)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let roles = environment.styleRoles
    region.write(
      String(repeating: "─", count: region.bounds.size.columns),
      at: TerminalPosition(column: 0, row: 0),
      style: environment.defaultStyle.merging(roles[.border]))
    region.write(
      ">", at: TerminalPosition(column: 0, row: 1),
      style: environment.defaultStyle.merging(roles[.accent]))
    region.write(
      "/re", at: TerminalPosition(column: 2, row: 1), style: environment.defaultStyle)
    region.requestCursor(at: TerminalPosition(column: 5, row: 1))
  }
}

let formFields: [(label: String, value: String, isSelect: Bool)] = [
  ("Name", "vale-api", false),
  ("Region", "eu-west-1", true),
  ("Owner", "platform", false),
  ("Timeout", "30 s", false),
  ("Notify", "#deploys", true),
  ("Log level", "info", true),
]

/// The settings form the wireframes of a layer's page are drawn over, `rows` tall, with
/// `layer` above it. `isDocked` has an editor as its bottom inset in place of its buttons,
/// `docksButtons` has the buttons there, and `focused` names the field that is an input with
/// focus.
struct SettingsForm<Layer: View>: View {
  var rows: Int
  var isDocked: Bool
  var docksButtons = false
  var focused: String?
  var saveKeys: [String]
  var layer: Layer

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      FormWords.header
      ForEach(Array(formFields.prefix((rows - 3) / 2)), id: \.label) { field in
        FormWords("")
        HStack(spacing: 0) {
          FormWords(field.label, hasFocus: field.label == focused)
          if field.label == focused {
            Input(text: field.value)
          } else {
            FormField(value: field.value, isSelect: field.isSelect)
              .overlayAnchor(field.label)
          }
        }
      }
      layer
      if isDocked || docksButtons {
        Spacer(minLength: 0)
      } else {
        FormWords("")
        buttons
      }
    }
    .safeAreaInset(edge: .bottom, alignment: .leading) {
      if isDocked {
        Prompt().overlayAnchor("draft")
      } else if docksButtons {
        buttons
      }
    }
  }

  private var buttons: some View {
    HStack(spacing: .md) {
      Button("Save", role: .primary).keyboardShortcut(saveKeys)
      Button("Discard").buttonStyle(.plain)
    }
  }
}

// MARK: - Shooting

extension ScreenGrid {
  /// Drops what a space shows nothing of: a layer that dims the page restyles the spaces
  /// written on it too, and the page's grids mark them as unstyled.
  fileprivate mutating func clearBlankStyles() {
    for row in rows.indices {
      for column in rows[row].indices {
        let cell = rows[row][column].cell
        if cell.character == " ", cell.background == .default, !cell.reverse {
          rows[row][column].cell = RenderedCell(
            character: " ", foreground: .default, background: .default, bold: false,
            dim: false, italic: false, reverse: false, strikethrough: false)
        }
      }
    }
  }
}

@MainActor
private final class FenceApp<Content: View>: @MainActor Application {
  private let content: Content

  var body: some View { content }

  init(_ content: Content) {
    self.content = content
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private final class Shot {
  var screen: ScreenGrid?
}

let probeTerminal = TerminalProfile(colors: .truecolor, theme: .probe)
let noColourTerminal = TerminalProfile(
  colors: .none, environment: ["NO_COLOR": "1"])
let asciiTerminal = TerminalProfile(colors: .truecolor, glyphs: .ascii, theme: .probe)

/// Holds `content`, drawn at the size of `fence` after `keys`, to it. Where the fence draws
/// `▏` for the terminal's own cursor, the cursor has to stand there.
@MainActor
func pinWireframe<Content: View>(
  _ fence: Wireframe, profile: TerminalProfile = probeTerminal, keys: [Key] = [],
  _ content: Content
) async throws {
  var wireframe = fence
  var caret: TerminalPosition?
  for (row, text) in wireframe.rows.enumerated() {
    var columns = Wireframe.columnTexts(of: text)
    guard let column = columns.firstIndex(of: "▏") else {
      continue
    }
    caret = TerminalPosition(column: column, row: row)
    columns[column] = " "
    wireframe.rows[row] = columns.joined()
    if var styled = wireframe.styled {
      var letters = Array(styled.rows[row])
      letters[column] = "."
      styled.rows[row] = String(letters)
      wireframe.styled = styled
    }
  }
  var registry = ApplicationRegistry()
  registry.register("page", viewports: [.desktop]) { FenceApp(content) }
  let shot = Shot()
  try await registry.withHeadlessHost(
    "page",
    at: .custom(TerminalSize(columns: wireframe.columns, rows: wireframe.rowCount)),
    terminal: profile
  ) { host in
    for key in keys {
      try await host.send(.key(key), queued: [])
    }
    shot.screen = host.screen
  }
  var screen = try #require(shot.screen)
  screen.clearBlankStyles()
  let difference = wireframe.difference(
    from: screen, column: 0, row: 0, isWholeScreen: true)
  #expect(
    difference == nil,
    "\(wireframe.reference): \(difference.map { "\($0)" } ?? "")\n\(screen.textRows.joined(separator: "\n"))"
  )
  if let caret {
    #expect(screen.cursor == caret, "\(wireframe.reference)")
  }
}
