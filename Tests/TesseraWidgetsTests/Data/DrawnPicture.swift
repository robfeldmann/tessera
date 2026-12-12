import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness

/// A view as an application that fills its screen and never quits.
private final class PictureApp<Content: View>: Application {
  private let content: Content

  var body: some View {
    content
  }

  init(_ content: Content) {
    self.content = content
  }

  func apply(_ event: InputEvent) {}
}

/// What a headless terminal shows of a view: its rows of text, and the grid of styles under
/// them in the dialect of the design pages.
struct DrawnPicture {
  /// The screen's rows, trailing blanks trimmed.
  var rows: [String]
  /// The styled grid, the style rows and their legend.
  var styles: String

  /// The rows joined by newlines.
  var text: String {
    rows.joined(separator: "\n")
  }
}

/// How a picture is drawn: with the probe palette, which names each colour by its role, or
/// with no colour, and in the Unicode or the ASCII glyphs.
enum PictureProfile {
  case ascii
  case noColor
  case roles
  case unicode

  fileprivate var terminal: TerminalProfile {
    switch self {
    case .ascii: TerminalProfile(colors: .truecolor, glyphs: .ascii, theme: .probe)
    case .noColor: TerminalProfile(colors: .none)
    case .roles, .unicode: TerminalProfile(colors: .truecolor, theme: .probe)
    }
  }
}

private final class PictureBox {
  var picture: DrawnPicture?
}

/// `content` drawn on a screen `columns` wide and `rows` tall.
@MainActor
func drawnPicture<Content: View>(
  _ content: Content, columns: Int, rows: Int, profile: PictureProfile = .roles
) async throws -> DrawnPicture {
  var registry = ApplicationRegistry()
  registry.register(
    "picture", viewports: [.custom(TerminalSize(columns: columns, rows: rows))]
  ) {
    PictureApp(content)
  }
  let box = PictureBox()
  try await registry.entry(named: "picture").headless(
    .custom(TerminalSize(columns: columns, rows: rows)), profile.terminal
  ) { host in
    box.picture = DrawnPicture(
      rows: host.screenRows, styles: (try? host.screen.styledGridText()) ?? "")
  }
  return try #require(box.picture)
}

/// The size a probe's child last measured.
private final class Measurement {
  var size = TerminalSize(columns: 0, rows: 0)
}

/// Measures its one child under `proposal`.
private struct MeasuringLayout: Layout {
  let proposal: ProposedSize
  let measurement: Measurement

  func sizeThatFits(_ offered: ProposedSize, subviews: Subviews) -> TerminalSize {
    measurement.size = subviews[0].sizeThatFits(proposal)
    return measurement.size
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {}
}

/// What `view` measures under `proposal`.
@MainActor
func measuredSize(_ view: some View, _ proposal: ProposedSize) -> TerminalSize {
  let measurement = Measurement()
  let probe = MeasuringLayout(proposal: proposal, measurement: measurement)
  _ = drawnText(probe { view }, columns: 40, rows: 10)
  return measurement.size
}
