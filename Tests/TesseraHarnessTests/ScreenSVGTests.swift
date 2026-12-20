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
  func `an indexed colour is drawn through xterm's default palette`() {
    #expect(ScreenSVG.resolve(.indexed(1)) == TerminalTheme.RGB(0xCD, 0x00, 0x00))
    #expect(ScreenSVG.resolve(.indexed(12)) == TerminalTheme.RGB(0x5C, 0x5C, 0xFF))
    #expect(ScreenSVG.resolve(.indexed(16)) == TerminalTheme.RGB(0, 0, 0))
    #expect(ScreenSVG.resolve(.indexed(110)) == TerminalTheme.RGB(135, 175, 215))
    #expect(ScreenSVG.resolve(.indexed(231)) == TerminalTheme.RGB(255, 255, 255))
    #expect(ScreenSVG.resolve(.indexed(232)) == TerminalTheme.RGB(8, 8, 8))
    #expect(ScreenSVG.resolve(.indexed(255)) == TerminalTheme.RGB(238, 238, 238))
    #expect(ScreenSVG.resolve(.default) == nil)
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
    #expect(styled.contains(rect(10, 10.5, 10, 1)))
    #expect(styled.contains(rect(20, 17, 10, 1)))
    #expect(styled.components(separatedBy: "<rect ").count == 4)
  }

  @Test
  func `a text run is pinned to its cells`() {
    let picture = svg([
      [
        cell("a"), cell("b"), .blank, cell("c"), .blank, .blank, cell("d"), cell("東"),
        .blank,
      ]
    ])
    let lines = texts(picture)

    #expect(lines.count == 3)
    #expect(lines[0].contains("x=\"0\" ") && lines[0].contains("textLength=\"40\""))
    #expect(
      lines[0].contains("xml:space=\"preserve\"") && lines[0].hasSuffix(">ab c</text>"))
    #expect(lines[1].contains("x=\"60\"") && !lines[1].contains("textLength"))
    #expect(lines[1].hasSuffix(">d</text>"))
    #expect(lines[2].contains("x=\"70\"") && lines[2].contains("textLength=\"20\""))
    #expect(lines[2].hasSuffix(">東</text>"))
  }

  @Test
  func `a box corner is two rects that meet at the centre of the cell`() {
    let picture = svg([[.blank, cell("┌")]])

    #expect(texts(picture).isEmpty)
    #expect(picture.contains(rect(14.5, 9.5, 5.5, 1)))
    #expect(picture.contains(rect(14.5, 9.5, 1, 10.5)))
  }

  @Test
  func `a horizontal and a vertical line cross the cell's middle edge to edge`() {
    let picture = svg([[cell("─"), cell("│")]])

    #expect(texts(picture).isEmpty)
    #expect(picture.contains(rect(0, 9.5, 10, 1)))
    #expect(picture.contains(rect(14.5, 0, 1, 20)))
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
  func `a rounded corner is a path from edge to edge of its cell`() {
    let picture = svg([[cell("╭")]])

    #expect(texts(picture).isEmpty)
    #expect(picture.contains("<path d=\"M5 20V15A5 5 0 0 1 10 10\""))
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
