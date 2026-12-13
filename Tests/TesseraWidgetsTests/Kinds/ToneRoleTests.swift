import Foundation
import InlineSnapshotTesting
import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// xterm's default slots, the palette the harness's themes report.
private let xtermSlots: [Int: TerminalRGBColor] = Dictionary(
  uniqueKeysWithValues: [
    (0x00, 0x00, 0x00), (0xCD, 0x00, 0x00), (0x00, 0xCD, 0x00), (0xCD, 0xCD, 0x00),
    (0x00, 0x00, 0xEE), (0xCD, 0x00, 0xCD), (0x00, 0xCD, 0xCD), (0xE5, 0xE5, 0xE5),
    (0x7F, 0x7F, 0x7F), (0xFF, 0x00, 0x00), (0x00, 0xFF, 0x00), (0xFF, 0xFF, 0x00),
    (0x5C, 0x5C, 0xFF), (0xFF, 0x00, 0xFF), (0x00, 0xFF, 0xFF), (0xFF, 0xFF, 0xFF),
  ].enumerated().map { slot, channels in
    (slot, TerminalRGBColor(red: channels.0, green: channels.1, blue: channels.2))
  }
)

/// A tone's style in one tier: its foreground and its attributes, or `plain`.
private func describe(_ style: Style) -> String {
  var parts: [String] = []
  switch style.foreground {
  case .default: break
  case .ansi(let named): parts.append("\(named)")
  case .indexed(let index): parts.append("indexed(\(index))")
  case .rgb(let red, let green, let blue):
    parts.append("#" + [red, green, blue].map { String(format: "%02x", $0) }.joined())
  }
  if style.attributes.contains(.dim) {
    parts.append("dim")
  }
  if style.attributes.contains(.bold) {
    parts.append("bold")
  }
  return parts.isEmpty ? "plain" : parts.joined(separator: "+")
}

struct ToneRoleTests {
  @Test
  func `every tone resolves to its role in each tier`() {
    let tiers = [
      StyleRoles(
        TerminalColorInputs(
          depth: .truecolor,
          foreground: TerminalRGBColor(red: 0xD4, green: 0xD4, blue: 0xD4),
          background: TerminalRGBColor(red: 0x1E, green: 0x1E, blue: 0x1E),
          slots: xtermSlots
        )),
      StyleRoles(TerminalColorInputs(depth: .ansi16)),
      StyleRoles(TerminalColorInputs(depth: .noColor)),
    ]
    let header = ["tone", "role", "derived", "slots", "monochrome"]
    let rows = Tone.allCases.map { tone in
      ["\(tone)", "\(tone.role)"] + tiers.map { describe($0[tone.role]) }
    }
    let table = ([header] + rows).map { cells in
      cells.map { $0.padding(toLength: 14, withPad: " ", startingAt: 0) }
        .joined().trimmingCharacters(in: .whitespaces)
    }.joined(separator: "\n")

    assertInlineSnapshot(of: table, as: .lines) {
      """
      tone          role          derived       slots         monochrome
      accent        accent        brightCyan    brightCyan    bold
      error         error         #ff8080       brightRed     plain
      info          info          #9d9dff       brightBlue    plain
      muted         secondary     #8b8b8b       dim           dim
      neutral       primary       plain         plain         plain
      pending       pending       #ff66ff       brightMagenta plain
      success       success       brightGreen   brightGreen   plain
      user          user          plain         plain         plain
      warning       warning       brightYellow  brightYellow  plain
      """
    }
  }
}
