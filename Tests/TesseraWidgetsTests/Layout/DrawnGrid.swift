import TesseraCore
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// An application whose root view is `root`, shown as the harness shows a demo.
@MainActor
private final class DrawnApp<Root: View>: @MainActor Application {
  private let root: @MainActor () -> Root

  var body: some View { root() }

  init(_ root: @escaping @MainActor () -> Root) {
    self.root = root
  }

  func apply(_ event: InputEvent) {}
}

/// The terminals a drawing is held to: the `derived` colour tier, no colour with Unicode
/// glyphs, and no colour with ASCII glyphs.
enum DrawnTerminal {
  case ascii
  case colors
  case none

  /// The terminal the cell is drawn on.
  var profile: TerminalProfile {
    switch self {
    case .ascii: TerminalProfile(colors: .none, glyphs: .ascii, theme: .dark)
    case .colors: TerminalProfile(colors: .truecolor, glyphs: .unicode, theme: .dark)
    case .none: TerminalProfile(colors: .none, glyphs: .unicode, theme: .dark)
    }
  }
}

/// The grid handed out of a host's closure.
@MainActor
private final class Captured {
  var grid = ""
}

/// The styled grid of `root` shown at `columns` by `rows` on `terminal`: the screen's text,
/// then a legend of the styles its cells take.
@MainActor
func drawnGrid<Root: View>(
  _ terminal: DrawnTerminal = .none,
  columns: Int,
  rows: Int,
  @ViewBuilder _ root: @escaping @MainActor () -> Root
) async throws -> String {
  var registry = ApplicationRegistry()
  registry.register("drawn", viewports: [.desktop]) { DrawnApp(root) }
  let found = Captured()
  try await registry.withHeadlessHost(
    "drawn", at: .custom(TerminalSize(columns: columns, rows: rows)),
    terminal: terminal.profile
  ) { host in
    found.grid = try host.screen.styledGridText()
  }
  return found.grid
}
