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
struct `KeyValueView icon wrap` {
  @Test
  func `a value that wraps never ends a row in its icon while the pair fits the column`()
    async throws
  {
    let values = ["passing", "internationalization is long", "a b c d e f g h"]
    for glyphs in TerminalGlyphs.allCases {
      let icon = drawn(.check, in: glyphs)
      for value in values {
        let item = KeyValueItem("build", value, icon: .check, tone: .success)
        // The key and its two blanks take 7 columns; the value has the rest.
        for columns in (icon.count + 2 + 7)...30 {
          let picture = try await rows(
            KeyValueView([item]), columns: columns, glyphs: glyphs, height: 12
          ).map { String($0.dropFirst(7)) }
          for (index, row) in picture.enumerated()
          where row.hasSuffix(icon) && index + 1 < picture.count {
            let word = picture[index + 1].prefix { $0 != " " }.count
            #expect(
              icon.count + 1 + word > columns - 7,
              "\(glyphs) \(columns) columns \(value): `\(row)` ends in the icon\n\(picture.joined(separator: "\n"))"
            )
          }
        }
      }
    }
  }

  @Test
  func `a value that wraps at 15 columns keeps the icon with its word when they fit`()
    async throws
  {
    let item = KeyValueItem("build", "healthy", icon: .check, tone: .success)
    let grid = try await rows(KeyValueView([item]), columns: 15, glyphs: .unicode)
    assertInlineSnapshot(of: grid.joined(separator: "\n"), as: .lines) {
      """
      build  ✔
             healthy
      """
    }
    let inline = try await rows(
      KeyValueView([item]).keyValueViewStyle(.inline), columns: 9, glyphs: .unicode)
    assertInlineSnapshot(of: inline.joined(separator: "\n"), as: .lines) {
      """
      build
      ✔ healthy
      """
    }
  }

  @Test
  func `a first word too long for any row starts its own row and breaks by character`()
    async throws
  {
    let item = KeyValueItem("build", "internationalization", icon: .check, tone: .success)
    let grid = try await rows(KeyValueView([item]), columns: 16, glyphs: .unicode)
    assertInlineSnapshot(of: grid.joined(separator: "\n"), as: .lines) {
      """
      build  ✔
             internati
             onalizati
             on
      """
    }
    let ascii = try await rows(KeyValueView([item]), columns: 16, glyphs: .ascii)
    assertInlineSnapshot(of: ascii.joined(separator: "\n"), as: .lines) {
      """
      build  [ok]
             internati
             onalizati
             on
      """
    }
  }

  @Test
  func `an icon with a key cap value never splits the cap`() async throws {
    let key = TextSpan("ctrl+c", tokens: [.key])
    let item = KeyValueItem(
      "quit", Spans([key, TextSpan(" now")]), icon: .check, tone: .success)
    let ascii = try await rows(KeyValueView([item]), columns: 15, glyphs: .ascii)
    assertInlineSnapshot(of: ascii.joined(separator: "\n"), as: .lines) {
      """
      quit  [ok]
             ctrl+C
            now
      """
    }
    for glyphs in TerminalGlyphs.allCases {
      let cap = glyphs == .ascii ? "ctrl+C" : "\u{2303}C"
      for columns in 1...30 {
        let picture = try await rows(
          KeyValueView([item]), columns: columns, glyphs: glyphs)
        if columns >= 4 + 2 + cap.count + 2 {
          #expect(
            picture.joined(separator: "\n").contains(cap),
            "\(glyphs) \(columns): \(picture)")
        }
      }
    }
  }

  @Test
  func `a column narrower than the icon splits it by character`() async throws {
    let item = KeyValueItem("k", "word", icon: .check, tone: .success)
    let grid = try await rows(
      KeyValueView([item]).keyValueViewStyle(.inline), columns: 3, glyphs: .ascii)
    assertInlineSnapshot(of: grid.joined(separator: "\n"), as: .lines) {
      """
      k
      [ok
      ]
      wor
      d
      """
    }
  }

  @Test
  func `an icon with an empty value takes no blank after it`() async throws {
    let items = [
      KeyValueItem("e", "", icon: .check),
      KeyValueItem("f", "x", icon: .check),
    ]
    let inline = try await rows(
      KeyValueView(items).keyValueViewStyle(.inline), columns: 30, glyphs: .unicode)
    assertInlineSnapshot(of: inline.joined(separator: "\n"), as: .lines) {
      """
      e ✔ · f ✔ x
      """
    }
  }
}
