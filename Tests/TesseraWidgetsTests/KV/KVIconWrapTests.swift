import InlineSnapshotTesting
import TesseraCore
import TesseraTerminalCore
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// The drawn rows of `content` at `columns`, trailing blanks trimmed.
@MainActor
private func rows<Content: View>(
  _ content: Content, columns: Int, glyphs: TerminalGlyphs, height: Int = 6
) async throws -> [String] {
  let grid = try await screen(
    of: { content }, columns: columns, rows: height,
    profile: TerminalProfile(colors: .truecolor, glyphs: glyphs, theme: .probe))
  var picture = grid.textRows
  while picture.last?.isEmpty == true {
    picture.removeLast()
  }
  return picture
}

private func drawn(_ icon: IconName, in glyphs: TerminalGlyphs) -> String {
  let charset: Charset =
    switch glyphs {
    case .ascii: .ascii
    case .nerdFont: .nerdFont
    case .unicode: .unicode
    }
  return icon.glyph(in: charset).text.trimmingCharacters(in: .whitespaces)
}

@MainActor
@Suite
struct `KV icon wrap` {
  @Test
  func `a value that wraps keeps its icon with its first word at every width`()
    async throws
  {
    let values = ["passing", "internationalization is long", "a b c d e f g h"]
    for glyphs in TerminalGlyphs.allCases {
      let icon = drawn(.check, in: glyphs)
      for layout in [KVLayout.grid, .inline] {
        for value in values {
          let item = KVItem("build", value, icon: .check, tone: .success)
          // A row of the icon and its blank has no room for a word: the word is next.
          for columns in (icon.count + 2)...24 {
            let picture = try await rows(
              KV([item], layout: layout), columns: columns, glyphs: glyphs, height: 12)
            for row in picture where row.hasSuffix(icon) {
              Issue.record(
                "\(glyphs) \(layout) \(columns) columns \(value): `\(row)` ends in the icon\n\(picture.joined(separator: "\n"))"
              )
            }
          }
        }
      }
    }
  }

  @Test
  func `a value that wraps at 15 columns keeps the icon with its word`() async throws {
    let item = KVItem("build", "healthy", icon: .check, tone: .success)
    let grid = try await rows(KV([item]), columns: 15, glyphs: .unicode)
    assertInlineSnapshot(of: grid.joined(separator: "\n"), as: .lines) {
      """
      build  ✔ health
             y
      """
    }
    let inline = try await rows(KV([item], layout: .inline), columns: 9, glyphs: .unicode)
    assertInlineSnapshot(of: inline.joined(separator: "\n"), as: .lines) {
      """
      build
      ✔ healthy
      """
    }
  }

  @Test
  func `a first word too long for the row breaks by character after the whole icon`()
    async throws
  {
    let item = KVItem("build", "internationalization", icon: .check, tone: .success)
    let grid = try await rows(KV([item]), columns: 16, glyphs: .unicode)
    assertInlineSnapshot(of: grid.joined(separator: "\n"), as: .lines) {
      """
      build  ✔ interna
             tionaliza
             tion
      """
    }
    let ascii = try await rows(KV([item]), columns: 16, glyphs: .ascii)
    assertInlineSnapshot(of: ascii.joined(separator: "\n"), as: .lines) {
      """
      build  [ok] inte
             rnational
             ization
      """
    }
  }

  @Test
  func `a column narrower than the icon splits it by character`() async throws {
    let item = KVItem("k", "word", icon: .check, tone: .success)
    let grid = try await rows(KV([item], layout: .inline), columns: 3, glyphs: .ascii)
    assertInlineSnapshot(of: grid.joined(separator: "\n"), as: .lines) {
      """
      k
      [ok
      ] w
      ord
      """
    }
  }

  @Test
  func `an icon with an empty value takes no blank after it`() async throws {
    let items = [
      KVItem("e", "", icon: .check),
      KVItem("f", "x", icon: .check),
    ]
    let inline = try await rows(KV(items, layout: .inline), columns: 30, glyphs: .unicode)
    assertInlineSnapshot(of: inline.joined(separator: "\n"), as: .lines) {
      """
      e ✔ · f ✔ x
      """
    }
  }
}
