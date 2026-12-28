import CustomDump
import TesseraCore
import TesseraTerminalANSI
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalRendering
import TesseraTerminalSnapshotSupport
import Testing

@testable import TesseraWidgets

/// The harbour as `docs/design/kinds/image.md` draws it 32 cells wide.
private let harbour = [
  "    ▄▄▄",
  "    █▄█                  █▄",
  "    ███     ▄█▄    ▄     ███▄",
  "   ▄███▄   █▀█▀█ ▄███▄   █▀▀▀▀",
  "   █████   █▀█▀█ █▄█▄█  ▄█▄▄▄▄▄",
  "███████████████████████  ▀▀▀▀▀",
  "▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀",
  " ▀▀▄▄▀▀▀▄▄▀▀ ▄█▀▀ ▄█▀  ██▀  ██",
]

private let ink: [UInt8] = [40, 120, 200, 255]
private let clear: [UInt8] = [255, 255, 255, 0]

/// The harbour at 64 by 32 pixels: each half cell of the page is a square of four.
private func harbourPicture() throws -> PixelBuffer {
  var rgba: [UInt8] = []
  for row in 0..<32 {
    let line = Array(harbour[row / 4])
    let halves: Set<Character> = (row / 2).isMultiple(of: 2) ? ["█", "▀"] : ["█", "▄"]
    for column in 0..<64 {
      let isInk = column / 2 < line.count && halves.contains(line[column / 2])
      rgba += isInk ? ink : clear
    }
  }
  return try #require(PixelBuffer(width: 64, height: 32, rgba: rgba))
}

private func picture(_ rows: [[[UInt8]]]) throws -> PixelBuffer {
  try #require(
    PixelBuffer(
      width: rows[0].count, height: rows.count, rgba: rows.flatMap { $0.flatMap(\.self) })
  )
}

/// The cells of `picture` drawn at its fit in `proposal`, over cells of `below`.
private func drawn(
  _ picture: PixelBuffer, in proposal: ProposedSize = .unspecified,
  charset: Charset = .unicode, below: Cell = .blank
) -> Buffer {
  let fit = PictureFit(width: picture.width, height: picture.height, in: proposal)
  var buffer = Buffer(size: fit.drawn, fill: below)
  var cursor: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { buffer in
    withUnsafeMutablePointer(to: &cursor) { cursor in
      Frame(buffer: buffer, cursorPosition: cursor)
        .withRenderRegion(in: Rect(column: 0, row: 0, columns: 99, rows: 99)) { region in
          var scaled = ScaledPicture()
          PictureRaster(picture, fit: fit)
            .draw(in: &region, charset: charset, scaled: &scaled)
        }
    }
  }
  return buffer
}

/// The glyphs of `buffer`, each row without the blanks at its end.
private func glyphs(_ buffer: Buffer) -> [String] {
  (0..<buffer.size.rows).map { row in
    var line = ""
    var blanks = ""
    for column in 0..<buffer.size.columns {
      if case .grapheme(let glyph) = buffer[row, column].content {
        line += blanks + glyph
        blanks = ""
      } else {
        blanks += " "
      }
    }
    return line
  }
}

@Test
func `a picture is scaled again only for another picture or another size`() throws {
  let first = try #require(
    PixelBuffer(width: 2, height: 2, rgba: .init(repeating: 9, count: 16)))
  let same = try #require(
    PixelBuffer(width: 2, height: 2, rgba: .init(repeating: 9, count: 16)))
  let other = try #require(
    PixelBuffer(width: 2, height: 2, rgba: .init(repeating: 8, count: 16)))
  let size = TerminalSize(columns: 4, rows: 4)
  var scaled = ScaledPicture()

  let steps = [
    scaled.scale(first, to: size),
    scaled.scale(first, to: size),
    scaled.scale(same, to: size),
    scaled.scale(other, to: size),
    scaled.scale(other, to: TerminalSize(columns: 2, rows: 2)),
  ]

  #expect(steps == [true, false, false, true, true])
}

@Test(arguments: [
  (2, 1, 7), (2, 1, 9), (2, 1, 12), (0, 0, 0), (0, 4, 0), (-1, -2, 8), (.max, 2, 8),
])
func `pixels that do not fill the picture's size are refused`(
  width: Int, height: Int, count: Int
) {
  #expect(
    PixelBuffer(width: width, height: height, rgba: Array(repeating: 0, count: count))
      == nil)
}

/// A row of the Sizing table: a proposal for the harbour of 64 by 32 pixels, the cells
/// reserved for it, and the ones it is drawn in.
private struct Sizing: CustomTestStringConvertible {
  var proposal: ProposedSize
  var reserved: TerminalSize
  var drawn: TerminalSize
  var testDescription: String

  init(
    _ rule: String, _ width: Int?, _ height: Int?, reserved: (Int, Int), drawn: (Int, Int)
  ) {
    testDescription = rule
    proposal = ProposedSize(width: width, height: height)
    self.reserved = TerminalSize(columns: reserved.0, rows: reserved.1)
    self.drawn = TerminalSize(columns: drawn.0, rows: drawn.1)
  }
}

// A frame with a highest height proposes it where its parent proposes none.
@Test(arguments: [
  Sizing("nil x nil", nil, nil, reserved: (64, 16), drawn: (64, 16)),
  Sizing("nil x nil, at most 8 high", nil, 8, reserved: (32, 8), drawn: (32, 8)),
  Sizing("32x8", 32, 8, reserved: (32, 8), drawn: (32, 8)),
  Sizing("32x16", 32, 16, reserved: (32, 16), drawn: (32, 8)),
  Sizing("80x8", 80, 8, reserved: (80, 8), drawn: (32, 8)),
  Sizing("32 x nil, at most 4 high", 32, 4, reserved: (32, 4), drawn: (16, 4)),
  Sizing("0x0", 0, 0, reserved: (0, 0), drawn: (1, 1)),
])
private func `a picture keeps its shape in the cells reserved for it`(sizing: Sizing) {
  let fit = PictureFit(width: 64, height: 32, in: sizing.proposal)

  expectNoDifference(fit.reserved, sizing.reserved)
  expectNoDifference(fit.drawn, sizing.drawn)
}

@Test
func `a picture placed in the cells it reserved is drawn in the same ones`() {
  for (width, height) in [(64, 32), (30, 300), (300, 30), (3, 5), (1, 1), (7, 13)] {
    for rows in [nil, 1, 2, 5, 8, 40] {
      let measured = PictureFit(
        width: width, height: height, in: ProposedSize(width: nil, height: rows))
      let placed = PictureFit(
        width: width, height: height,
        in: ProposedSize(width: measured.reserved.columns, height: measured.reserved.rows)
      )
      expectNoDifference(placed, measured)
    }
  }
}

@Test
func `a height between two rows of pixels takes the nearest`() {
  let fit = PictureFit(width: 3, height: 4, in: ProposedSize(width: 2, height: nil))

  expectNoDifference(fit.pixelRows, 3)
  expectNoDifference(fit.drawn, TerminalSize(columns: 2, rows: 2))
}

@Test
func `a picture too high to count keeps to the rows it may take`() {
  let fit = PictureFit(width: 2, height: .max, in: ProposedSize(width: 4, height: 10))

  expectNoDifference(fit.drawn, TerminalSize(columns: 1, rows: 10))
}

@Test
func `the harbour draws as its page shows it`() throws {
  let buffer = drawn(try harbourPicture(), in: ProposedSize(width: 32, height: 8))

  expectNoDifference(glyphs(buffer), harbour)
}

@Test
func `the small harbour draws as its page shows it`() throws {
  let buffer = drawn(try harbourPicture(), in: ProposedSize(width: 32, height: 4))

  expectNoDifference(
    glyphs(buffer),
    [
      "  █▄        ▄",
      "  ██ ▄█▄ ▄▄ ██▄",
      "▄███▄██████▄▀██",
      "▀█████▀█▀█▀▄▄ ▄",
    ])
}

@Test
func `ASCII draws a number sign for each cell with ink`() throws {
  let buffer = drawn(
    try harbourPicture(), in: ProposedSize(width: 32, height: 8), charset: .ascii)

  expectNoDifference(
    glyphs(buffer),
    harbour.map { row in String(row.map { $0 == " " ? " " : "#" as Character }) })
  expectNoDifference(buffer[5, 0].style.foreground, .rgb(40, 120, 200))
  expectNoDifference(buffer[5, 0].style.background, .default)
}

@Test
func `two pixels share a cell and a clear one keeps what is below it`() throws {
  let red: [UInt8] = [200, 0, 0, 255]
  let blue: [UInt8] = [0, 0, 100, 255]
  let below = Cell(content: .blank, style: Style(background: .ansi(.green)))
  let picture = try picture([
    [red, red, red, clear, clear],
    [red, blue, clear, blue, clear],
  ])

  let buffer = drawn(picture, below: below)
  let cells = (0..<5).map { column in
    var cell = buffer[0, column]
    // What a cell draws on a dimmed page is no part of how it looks.
    cell.style.fillEnd = nil
    return cell
  }
  expectNoDifference(
    cells,
    [
      Cell(
        content: .grapheme("█"),
        style: Style(foreground: .rgb(200, 0, 0), background: .ansi(.green))),
      Cell(
        content: .grapheme("▀"),
        style: Style(foreground: .rgb(200, 0, 0), background: .rgb(0, 0, 100))),
      Cell(
        content: .grapheme("▀"),
        style: Style(foreground: .rgb(200, 0, 0), background: .ansi(.green))),
      Cell(
        content: .grapheme("▄"),
        style: Style(foreground: .rgb(0, 0, 100), background: .ansi(.green))),
      below,
    ])
  // One glyph has one colour, so two pixels give it their mean.
  expectNoDifference(
    drawn(picture, charset: .ascii)[0, 1].style.foreground, .rgb(100, 0, 50))
}

@Test
func `a pixel at least half opaque is drawn in full and any other is clear`() throws {
  let picture = try picture([[[10, 20, 30, 128], [10, 20, 30, 127]]])

  let buffer = drawn(picture)

  expectNoDifference(glyphs(buffer), ["▀"])
  expectNoDifference(buffer[0, 0].style.foreground, .rgb(10, 20, 30))
}

@Test
func `a smaller picture takes the mean of its pixels without the clear ones`() throws {
  let picture = try picture([
    [[100, 0, 0, 255], [200, 0, 0, 255], [80, 80, 80, 255], clear],
    [[0, 100, 0, 255], [0, 200, 0, 255], clear, [40, 40, 40, 255]],
  ])

  let buffer = drawn(picture, in: ProposedSize(width: 2, height: nil))

  expectNoDifference(buffer[0, 0].style.foreground, .rgb(75, 75, 0))
  expectNoDifference(buffer[0, 1].style.foreground, .rgb(60, 60, 60))
}

@Test
func `an odd row of pixels fills the upper half of the last cells`() throws {
  let buffer = drawn(try picture([[ink, ink], [ink, ink], [ink, ink]]))

  expectNoDifference(glyphs(buffer), ["██", "▀▀"])
  expectNoDifference(buffer[1, 0].style.background, .default)
}

@Test(
  .disabled(
    if: VirtualTerminal.isGhosttyUnavailable,
    "Ghostty virtual terminal support is unavailable in this build."
  )
)
func `16 colours draw each pixel in the nearest one`() throws {
  let buffer = drawn(try picture([[[250, 5, 5, 255]], [[5, 5, 5, 255]]]))
  let terminal = VirtualTerminal.ghosttyOrUnavailable(cols: 1, rows: 1)

  terminal.feed(Renderer.render(buffer, colorCapability: .ansi16))

  let cell = try #require(terminal.snapshot().cells.first?.first)
  expectNoDifference(cell.character, "▀")
  expectNoDifference(cell.foreground, .indexed(9))
  expectNoDifference(cell.background, .indexed(0))
}
