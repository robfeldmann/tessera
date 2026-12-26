import TesseraTerminalANSI
import TesseraTerminalCore
import TesseraTerminalSnapshotSupport
import Testing

@testable import TesseraHarness

struct ScreenSVGTests {
  private func cell(
    _ character: Character, foreground: RenderedColor = .default,
    background: RenderedColor = .default, bold: Bool = false, reverse: Bool = false,
    strikethrough: Bool = false, underline: UnderlineStyle = .none
  ) -> RenderedCell {
    RenderedCell(
      character: character, foreground: foreground, background: background, bold: bold,
      dim: false, italic: false, reverse: reverse, strikethrough: strikethrough,
      underlineStyle: underline)
  }

  private func svg(_ rows: [[RenderedCell]]) -> String {
    ScreenSVG.text(
      of: ScreenGrid(
        ScreenSnapshot(cells: rows, cursor: TerminalPosition(column: 0, row: 0))),
      theme: .dark)
  }

  private func rect(
    _ x: Double, _ y: Double, _ width: Double, _ height: Double, fill: String = "#d4d4d4"
  ) -> String {
    func number(_ value: Double) -> String {
      value == value.rounded() ? String(Int(value)) : String(value)
    }
    return "<rect x=\"\(number(x))\" y=\"\(number(y))\" width=\"\(number(width))\" "
      + "height=\"\(number(height))\" fill=\"\(fill)\"/>"
  }

  private func texts(_ svg: String) -> [String] {
    svg.split(separator: "\n").map(String.init).filter { $0.hasPrefix("<text") }
  }

  @Test
  func `text that is markup is escaped`() {
    let picture = svg([[cell("<"), cell("&"), cell(">")]])

    #expect(texts(picture).count == 1)
    #expect(texts(picture)[0].hasSuffix(">&lt;&amp;&gt;</text>"))
    #expect(!picture.contains("<&>"))
  }

  @Test
  func `reverse swaps the colours and a background makes a rect`() {
    let plain = svg([[cell("a", foreground: .rgb(1, 2, 3), background: .rgb(9, 8, 7))]])
    let reversed = svg([
      [cell("a", foreground: .rgb(1, 2, 3), background: .rgb(9, 8, 7), reverse: true)]
    ])

    #expect(
      plain.contains(
        "<rect x=\"0\" y=\"0\" width=\"10\" height=\"20\" fill=\"#090807\"/>"))
    #expect(texts(plain)[0].contains("fill=\"#010203\""))
    #expect(
      reversed.contains(
        "<rect x=\"0\" y=\"0\" width=\"10\" height=\"20\" fill=\"#010203\"/>"))
    #expect(texts(reversed)[0].contains("fill=\"#090807\""))
  }

  @Test
  func `an indexed colour is a slot of the theme, or of xterm's cube and greys`() throws {
    let slots = (0..<18).map { "#0000" + String(0x10 + $0, radix: 16) }
    let theme = try #require(TerminalTheme(spelling: slots.joined(separator: ",")))
    func drawn(_ index: UInt8, in theme: TerminalTheme = .dark) -> TerminalTheme.RGB? {
      ScreenSVG.resolve(.indexed(index), theme: theme)
    }

    #expect(drawn(1) == TerminalTheme.RGB(0xCD, 0x00, 0x00))
    #expect(drawn(12) == TerminalTheme.RGB(0x5C, 0x5C, 0xFF))
    #expect(drawn(1, in: theme) == TerminalTheme.RGB(0, 0, 0x13))
    #expect(drawn(15, in: theme) == TerminalTheme.RGB(0, 0, 0x21))
    #expect(drawn(16, in: theme) == TerminalTheme.RGB(0, 0, 0))
    #expect(drawn(110) == TerminalTheme.RGB(135, 175, 215))
    #expect(drawn(231) == TerminalTheme.RGB(255, 255, 255))
    #expect(drawn(232) == TerminalTheme.RGB(8, 8, 8))
    #expect(drawn(255) == TerminalTheme.RGB(238, 238, 238))
    #expect(ScreenSVG.resolve(.default, theme: .dark) == nil)
  }

  @Test
  func `bold is a font weight and underline and strikethrough are rects on the grid`() {
    let styled = svg([
      [
        cell("a", bold: true), cell("b", strikethrough: true),
        cell("c", underline: .single),
      ],
      [cell("d")],
    ])
    let lines = texts(styled)

    #expect(lines.count == 4)
    #expect(lines[0].contains("font-weight=\"bold\""))
    #expect(!styled.contains("text-decoration"))
    #expect(!lines[3].contains("font-weight"))
    #expect(styled.contains(rect(10, 10, 10, 1)))
    #expect(styled.contains(rect(20, 17, 10, 1)))
    #expect(styled.components(separatedBy: "<rect ").count == 4)
  }

  @Test
  func `each word is its own text on its own column`() {
    let picture = svg([[cell("a"), cell("b"), .blank, cell("c"), cell("d"), cell("e")]])
    let lines = texts(picture)

    #expect(lines.count == 2)
    #expect(lines[0].hasPrefix("<text x=\"0\" y=\"15\" textLength=\"20\""))
    #expect(lines[0].hasSuffix(">ab</text>"))
    #expect(lines[1].hasPrefix("<text x=\"30\" y=\"15\" textLength=\"30\""))
    #expect(lines[1].hasSuffix(">cde</text>"))
    #expect(!picture.contains("xml:space"))
  }

  @Test
  func `a single glyph has no length to pin and a wide one keeps its two cells`() {
    let picture = svg([[cell("a"), .blank, cell("東"), .blank, cell("b")]])
    let lines = texts(picture)

    #expect(lines.count == 3)
    #expect(lines[0].hasPrefix("<text x=\"0\" y=\"15\" fill="))
    #expect(lines[1].hasPrefix("<text x=\"20\" y=\"15\" textLength=\"20\""))
    #expect(lines[2].hasPrefix("<text x=\"40\" y=\"15\" fill="))
  }

  @Test
  func `a glyph outside ASCII is its own text so a missing one cannot spoil a word`() {
    let picture = svg([
      [cell("⠋"), .blank, cell("R"), cell("u"), cell("n"), cell("é"), cell("x")]
    ])
    let lines = texts(picture)

    #expect(lines.count == 4)
    #expect(
      lines[0].hasPrefix("<text x=\"0\" y=\"15\" fill=")
        && lines[0].hasSuffix(">⠋</text>"))
    #expect(lines[1].hasPrefix("<text x=\"20\" y=\"15\" textLength=\"30\""))
    #expect(lines[1].hasSuffix(">Run</text>"))
    #expect(lines[2].hasPrefix("<text x=\"50\"") && lines[2].hasSuffix(">é</text>"))
    #expect(lines[3].hasPrefix("<text x=\"60\"") && lines[3].hasSuffix(">x</text>"))
  }

  @Test
  func `the font size makes the first fonts advance one cell`() {
    #expect(svg([[cell("a")]]).contains("font-size=\"16.61\""))
  }

  @Test
  func `a box corner is two rects that meet at the centre of the cell`() {
    let picture = svg([[.blank, cell("┌")]])

    #expect(texts(picture).isEmpty)
    #expect(picture.contains(rect(14, 9, 6, 1)))
    #expect(picture.contains(rect(14, 9, 1, 11)))
  }

  @Test
  func `a horizontal and a vertical line cross the cell's middle edge to edge`() {
    let picture = svg([[cell("─"), cell("│")]])

    #expect(texts(picture).isEmpty)
    #expect(picture.contains(rect(0, 9, 10, 1)))
    #expect(picture.contains(rect(14, 0, 1, 20)))
  }

  @Test
  func `a half block and a full block fill the cell's own half and all of it`() {
    let picture = svg([[cell("▀"), cell("▌")], [cell("▐"), cell("█")]])

    #expect(texts(picture).isEmpty)
    #expect(picture.contains(rect(0, 0, 10, 10)))
    #expect(picture.contains(rect(10, 0, 5, 20)))
    #expect(picture.contains(rect(5, 20, 15, 20)))
  }

  @Test
  func `a shade is the foreground mixed into the background`() {
    let picture = svg([
      [cell("░", foreground: .rgb(200, 100, 0), background: .rgb(0, 0, 0))]
    ])

    #expect(picture.contains("width=\"10\" height=\"20\" fill=\"#321900\"/>"))
  }

  @Test
  func `adjacent border cells share an edge exactly`() {
    let picture = svg([
      [cell("┏"), cell("━"), cell("━"), cell("┓")],
      [cell("┃"), .blank, .blank, cell("┃")],
      [cell("┗"), cell("━"), cell("━"), cell("┛")],
    ])
    let lines = picture.split(separator: "\n").filter { $0.hasPrefix("<rect x") }

    #expect(texts(picture).isEmpty)
    #expect(picture.contains(rect(4, 9, 32, 2)))
    #expect(picture.contains(rect(4, 49, 32, 2)))
    #expect(picture.contains(rect(4, 9, 2, 42)))
    #expect(picture.contains(rect(34, 9, 2, 42)))
    #expect(lines.count == 4)
  }

  @Test
  func `neighbouring blocks and caps become one rect with no seam`() {
    let picture = svg([[cell("▐"), cell("█"), cell("█"), cell("▌")]])

    #expect(picture.contains(rect(5, 0, 30, 20)))
    #expect(picture.split(separator: "\n").filter { $0.hasPrefix("<rect x") }.count == 1)
  }

  @Test
  func `fills have crisp edges, and rules do not, so they survive scaling`() throws {
    let picture = svg([
      [cell("█"), cell("│"), cell("━"), cell("a", underline: .single), cell("▏")]
    ])

    let parts = picture.components(separatedBy: "</g>")
    try #require(parts.count == 2)
    #expect(parts[0].contains("<g shape-rendering=\"crispEdges\">"))
    #expect(parts[0].contains(rect(0, 0, 10, 20)))
    #expect(parts[0].contains(rect(40, 0, 1, 20)))
    #expect(parts[1].contains(rect(14, 0, 1, 20)))
    #expect(parts[1].contains(rect(20, 9, 10, 2)))
    #expect(parts[1].contains(rect(30, 17, 10, 1)))
  }

  @Test
  func `a rounded corner is two rects and the quarter circle between them`() {
    let down = svg([[cell("╭")]])
    let up = svg([[cell("╯")]])
    let joined = svg([[cell("╭")], [cell("│")]])

    #expect(texts(down).isEmpty)
    #expect(down.contains(rect(4, 14, 1, 6)))
    #expect(down.contains(rect(9, 9, 1, 1)))
    #expect(down.contains("<path d=\"M4.5 14A4.5 4.5 0 0 1 9 9.5\""))
    #expect(up.contains(rect(4, 0, 1, 5)))
    #expect(up.contains("<path d=\"M4.5 5A4.5 4.5 0 0 1 0 9.5\""))
    #expect(joined.contains(rect(4, 14, 1, 26)))
  }

  @Test
  func `dashes keep an even rhythm and eighths are whole units`() {
    let dashes = svg([[cell("┄")]])
    let vertical = svg([[cell("┆")]])
    let eighths = svg([[cell("▍"), cell("▁"), cell("▕"), cell("▔")]])

    #expect(dashes.contains(rect(0.83, 9, 1.67, 1)))
    #expect(dashes.contains(rect(4.16, 9, 1.67, 1)))
    #expect(dashes.contains(rect(7.5, 9, 1.66, 1)))
    #expect(vertical.contains(rect(4, 1.66, 1, 3.34)))
    #expect(vertical.contains(rect(4, 8.33, 1, 3.33)))
    #expect(vertical.contains(rect(4, 15, 1, 3.33)))
    #expect(eighths.contains(rect(0, 0, 4, 20)))
    #expect(eighths.contains(rect(10, 17, 10, 3)))
    #expect(eighths.contains(rect(29, 0, 1, 20)))
    #expect(eighths.contains(rect(30, 0, 10, 3)))
  }

  @Test
  func `a light line and a heavy one meet on whole units`() {
    let picture = svg([[cell("┍")]])

    #expect(picture.contains(rect(4, 9, 6, 2)))
    #expect(picture.contains(rect(4, 9, 1, 11)))
  }

  @Test
  func `underline and strikethrough are written over a shade`() {
    let picture = svg([
      [
        cell(
          "░", foreground: .rgb(200, 100, 0), background: .rgb(0, 0, 0),
          strikethrough: true, underline: .single),
        cell(
          "▓", foreground: .rgb(200, 100, 0), background: .rgb(0, 0, 0),
          strikethrough: true, underline: .single),
      ]
    ])
    let rects = picture.split(separator: "\n").filter { $0.hasPrefix("<rect x") }
    let shade = rects.lastIndex { $0.contains("height=\"20\"") }
    let lines = rects.firstIndex { $0.contains("fill=\"#c86400\"") }

    guard let shade, let lines else {
      Issue.record("the shade or the lines are missing from the picture")
      return
    }
    #expect(shade < lines)
    #expect(rects.filter { $0.contains("fill=\"#c86400\"") }.count == 2)
  }

  @Test
  func `a geometry glyph with a background keeps the background rect`() {
    let picture = svg([[cell("█", foreground: .rgb(1, 2, 3), background: .rgb(9, 8, 7))]])

    #expect(picture.contains(rect(0, 0, 10, 20, fill: "#090807")))
    #expect(picture.contains(rect(0, 0, 10, 20, fill: "#010203")))
  }

  @Test
  func `a combining grapheme and an astral glyph are runs of their own`() {
    let picture = svg([
      [cell("a"), cell("e\u{301}"), cell("b"), cell("😀"), .blank, cell("c")]
    ])
    let lines = texts(picture)

    #expect(lines.count == 5)
    #expect(lines[1].contains("x=\"10\"") && lines[1].hasSuffix(">e\u{301}</text>"))
    #expect(lines[3].contains("x=\"30\"") && lines[3].contains("textLength=\"20\""))
    #expect(lines[4].contains("x=\"50\""))
  }

  @Test
  func `scenario paths that differ never share a file`() {
    func file(_ scenario: String) -> String {
      SVGFiles.path(forShot: "s", ofScenario: scenario, in: "out")
    }

    #expect(file("a/x.scn") == "out/a/x/s.svg")
    #expect(file("../a/x.scn") == "out/%2E%2E/a/x/s.svg")
    #expect(file("../a/x.scn") != file("__up__/a/x.scn"))
    #expect(file("/abs/x.scn") != file("abs/x.scn"))
    #expect(file("C:x.scn") != file("C_x.scn"))
    #expect(file("a\\x.scn") != file("a/x.scn"))
    #expect(file("%2E%2E/x.scn") != file("../x.scn"))
    #expect(file("./a//x.scn") == file("a/x.scn"))
    #expect(!file("../../x.scn").contains("/../"))
  }
}
