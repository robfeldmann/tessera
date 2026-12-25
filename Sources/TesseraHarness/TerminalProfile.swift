import TesseraCore
import TesseraTerminal

/// The colour level a headless session renders with: the `colors=` option of the `term`
/// header.
package enum TerminalColors: String, CaseIterable, Equatable, Sendable {
  case ansi16 = "16"
  case indexed256 = "256"
  case none
  case truecolor = "true"

  /// The accepted spellings, in the order the grammar lists them.
  package static let spellings = ["none", "16", "256", "true"]

  /// The override a session applies, so the renderer degrades colours to this level.
  var override: ColorCapabilityOverride {
    switch self {
    case .ansi16: .force(.ansi16)
    case .indexed256: .force(.indexed256)
    case .none: .force(.noColor)
    case .truecolor: .force(.truecolor)
    }
  }
}

/// The glyph family the application draws in: the `glyphs=` option of the `term` header.
package enum TerminalGlyphs: String, CaseIterable, Equatable, Sendable {
  case ascii
  case nerdFont = "nerdfont"
  case unicode

  /// The accepted spellings, in declaration order.
  package static var spellings: [String] { allCases.map(\.rawValue) }

  /// The charset the application's environment carries.
  var charset: Charset {
    switch self {
    case .ascii: .ascii
    case .nerdFont: .nerdFont
    case .unicode: .unicode
    }
  }
}

/// The colour scheme the harness reports when a session asks the terminal for its colours:
/// the `theme=` option of the `term` header.
///
/// A scenario that names no theme runs against a terminal whose colours are unknown: the
/// harness answers no colour query, as a terminal that cannot report them would. The values
/// come from the scenario alone, so a golden never depends on any real terminal's palette.
package enum TerminalTheme: Equatable, Sendable {
  /// Colours the scenario lists, so a picture can be drawn in any terminal's own theme.
  case colors(Colors)
  case dark
  case light

  /// The colours of ``ProbePalette``: every style role resolves to a colour of its own, so a
  /// shot names the role that drew a cell.
  case probe

  /// The colours of a terminal's theme.
  package struct Colors: Equatable, Sendable {
    var foreground: RGB
    var background: RGB

    /// ANSI slots 0 through 15.
    var palette: [RGB]
  }

  /// An 8-bit colour.
  package struct RGB: Equatable, Sendable {
    var red: UInt8
    var green: UInt8
    var blue: UInt8

    init(_ red: UInt8, _ green: UInt8, _ blue: UInt8) {
      self.red = red
      self.green = green
      self.blue = blue
    }

    /// The colour `text` spells as `#rrggbb`.
    init?(_ text: Substring) {
      let digits = text.dropFirst()
      guard text.first == "#", digits.utf8.count == 6, digits.allSatisfy(\.isHexDigit),
        let value = UInt32(digits, radix: 16)
      else {
        return nil
      }
      self.init(
        UInt8(value >> 16), UInt8(value >> 8 & 0xFF), UInt8(value & 0xFF))
    }
  }

  /// The accepted spellings, in the order the grammar lists them.
  package static let spellings =
    "light, dark, probe, or 18 colours as #rrggbb with commas between them: "
    + "the foreground, the background, and slots 0 to 15"

  /// xterm's default colours for ANSI slots 0 through 15.
  private static let xtermPalette: [RGB] = [
    RGB(0x00, 0x00, 0x00), RGB(0xCD, 0x00, 0x00), RGB(0x00, 0xCD, 0x00),
    RGB(0xCD, 0xCD, 0x00), RGB(0x00, 0x00, 0xEE), RGB(0xCD, 0x00, 0xCD),
    RGB(0x00, 0xCD, 0xCD), RGB(0xE5, 0xE5, 0xE5), RGB(0x7F, 0x7F, 0x7F),
    RGB(0xFF, 0x00, 0x00), RGB(0x00, 0xFF, 0x00), RGB(0xFF, 0xFF, 0x00),
    RGB(0x5C, 0x5C, 0xFF), RGB(0xFF, 0x00, 0xFF), RGB(0x00, 0xFF, 0xFF),
    RGB(0xFF, 0xFF, 0xFF),
  ]

  /// ANSI slots 0 through 15 (OSC 4).
  var palette: [RGB] {
    switch self {
    case .colors(let colors): colors.palette
    case .dark, .light, .probe: Self.xtermPalette
    }
  }

  /// The default foreground (OSC 10).
  var foreground: RGB {
    switch self {
    case .colors(let colors): colors.foreground
    case .dark: RGB(0xD4, 0xD4, 0xD4)
    case .light: RGB(0x1E, 0x1E, 0x1E)
    case .probe: ProbePalette.foreground
    }
  }

  /// The default background (OSC 11).
  var background: RGB {
    switch self {
    case .colors(let colors): colors.background
    case .dark: RGB(0x1E, 0x1E, 0x1E)
    case .light: RGB(0xFF, 0xFF, 0xFF)
    case .probe: ProbePalette.background
    }
  }

  /// The theme `spelling` names or lists the colours of.
  init?(spelling: String) {
    switch spelling {
    case "dark": self = .dark
    case "light": self = .light
    case "probe": self = .probe
    default:
      let words = spelling.split(separator: ",", omittingEmptySubsequences: false)
      let colors = words.compactMap(RGB.init)
      guard words.count == 18, colors.count == 18 else {
        return nil
      }
      self = .colors(
        Colors(
          foreground: colors[0], background: colors[1], palette: Array(colors[2...])))
    }
  }
}

/// The terminal a headless run presents to the application: what a scenario's `term` header
/// names.
package struct TerminalProfile: Equatable, Sendable {
  /// The colour level the session renders with. Plain cells, with no colour, by default.
  package var colors: TerminalColors

  /// The glyph family the application draws in. Unicode by default.
  package var glyphs: TerminalGlyphs

  /// The colour scheme the harness reports to colour queries, or `nil` for unknown colours.
  package var theme: TerminalTheme?

  /// The environment variables the session starts with, such as `NO_COLOR`. None by default.
  package var environment: [String: String]

  package init(
    colors: TerminalColors = .none,
    glyphs: TerminalGlyphs = .unicode,
    theme: TerminalTheme? = nil,
    environment: [String: String] = [:]
  ) {
    self.colors = colors
    self.glyphs = glyphs
    self.theme = theme
    self.environment = environment
  }
}
