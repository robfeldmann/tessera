import CustomDump
import Foundation
import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraTerminalANSI
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalRendering
import TesseraTerminalSnapshotSupport
import TesseraTestSupport
import Testing

@testable import TesseraWidgets

/// A terminal that has a picture of 16 by 16 pixels as image 7, and the renderer that
/// draws views on it.
private struct PictureScreen {
  let size: TerminalSize
  let terminal: VirtualTerminal
  private var renderer = Renderer()
  private(set) var buffer: Buffer

  init(columns: Int, rows: Int) {
    size = TerminalSize(columns: columns, rows: rows)
    terminal = .ghosttyOrUnavailable(cols: columns, rows: rows)
    buffer = Buffer(size: size)
    // The first frame erases the screen, and the images the terminal has with it.
    terminal.feed(Renderer.render(buffer))
    sendPicture()
  }

  mutating func sendPicture(as id: UInt32 = 7) {
    terminal.feed(
      ControlSequence.kittyGraphics(
        .transmit(
          KittyGraphicsTransmission(
            id: KittyImageID(rawValue: id), format: .rgb(width: 16, height: 16),
            data: Array(repeating: 200, count: 16 * 16 * 3)))
      ).bytes)
    renderer.noteImageSent(KittyImageID(rawValue: id))
  }

  /// Draws `content` and returns the bytes the terminal was sent for it.
  @discardableResult
  mutating func draw<Content: View>(@ViewBuilder _ content: () -> Content) -> String {
    var environment = EnvironmentValues()
    environment.scrollIndicatorVisibility = .hidden
    let content = content()
    let graph = ViewGraph(root: { content }, size: size, environment: environment)
    var next = Buffer(size: size)
    var cursor: TerminalPosition?
    withUnsafeMutablePointer(to: &next) { next in
      withUnsafeMutablePointer(to: &cursor) { cursor in
        graph.render(into: Frame(buffer: next, cursorPosition: cursor))
      }
    }
    var bytes: [UInt8] = []
    renderer.encodeFrame(
      previous: buffer, current: next, wrapInSynchronizedOutput: false,
      colorCapability: .truecolor, into: &bytes)
    terminal.feed(bytes)
    buffer = next
    return String(bytes: bytes, encoding: .utf8) ?? "not UTF-8"
  }
}

private let picture = PlacedPicture(id: KittyImageID(rawValue: 7), width: 16, height: 16)

private func placement(
  _ number: UInt32 = 1, of id: UInt32 = 7, column: Int, row: Int, columns: Int, rows: Int,
  drawn order: Int32 = 0, source: KittyImageSource? = nil
) -> RenderedKittyPlacement {
  var placement = RenderedKittyPlacement(
    column: column, columns: columns, imageID: id, placementID: number, row: row,
    rows: rows, zIndex: Int32.min + order)
  placement.source = source
  return placement
}

/// A cut of the picture, 8 by 4 cells with one blank cell around it, by a scroll view.
private struct Cut: CustomTestStringConvertible {
  var testDescription: String
  var viewport: TerminalSize
  var offset: TerminalPosition
  var placements: [RenderedKittyPlacement]
}

/// A picture drawn in half blocks: one column of clear pixels, then two rows of red over
/// two of green in the other seven.
private struct RasterPicture: LeafView {
  private static let pixels: PixelBuffer? = {
    let clear: [UInt8] = [0, 0, 0, 0]
    let red = clear + Array(repeating: [200, 0, 0, 255], count: 7).joined()
    let green = clear + Array(repeating: [0, 200, 0, 255], count: 7).joined()
    return PixelBuffer(
      width: 8, height: 8, rgba: Array(repeating: red + green, count: 4).flatMap(\.self))
  }()

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: 8, rows: 4)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    guard let pixels = Self.pixels else {
      return
    }
    let fit = PictureFit(
      width: 8, height: 8, in: ProposedSize(width: 8, height: 4))
    var scaled = ScaledPicture()
    PictureRaster(pixels, fit: fit)
      .draw(in: &region, charset: environment.charset, scaled: &scaled)
  }
}

/// A layer over the picture, 8 by 4 cells, and what is left of it there.
private struct Cover: CustomTestStringConvertible {
  var testDescription: String
  var rect: Rect
  var placements: [RenderedKittyPlacement]
}

extension View {
  /// This page of 8 columns with an open layer of blank cells without a fill in `rect`.
  fileprivate func covered(by rect: Rect, dimsPage: Bool = false) -> some View {
    covered(by: rect, dimsPage: dimsPage) { TextRows(" ") }
  }

  /// This page of 8 columns with an open layer in `rect` that shows `content`.
  fileprivate func covered<Content: View>(
    by rect: Rect, dimsPage: Bool = false, @ViewBuilder content: () -> Content
  ) -> some View {
    let content = content()
    return layer(
      isOpen: true, policy: .passive, placement: .screen(.top), dimsPage: dimsPage,
      margin: EdgeInsets(
        top: rect.origin.row, leading: rect.origin.column,
        bottom: 0, trailing: 8 - rect.maxColumn),
      closeEvent: { _ in DescribedEvent(name: "close") },
      content: { content.frame(width: rect.size.columns, height: rect.size.rows) })
  }
}

@Suite(
  .disabled(
    if: VirtualTerminal.isGhosttyUnavailable,
    "Ghostty virtual terminal support is unavailable in this build."
  )
)
struct PlacedPictureTests {
  @Test
  func `a picture is placed in the cells half blocks would take`() {
    var screen = PictureScreen(columns: 12, rows: 4)
    screen.draw { picture }

    expectNoDifference(
      screen.terminal.kittyPlacements(),
      [placement(column: 0, row: 0, columns: 8, rows: 4)])
  }

  @Test(arguments: [
    Cut(
      testDescription: "upper edge",
      viewport: TerminalSize(columns: 10, rows: 4),
      offset: TerminalPosition(column: 0, row: 2),
      placements: [
        placement(
          column: 1, row: 0, columns: 8, rows: 3,
          source: KittyImageSource(x: 0, y: 4, width: 16, height: 12))
      ]),
    Cut(
      testDescription: "lower edge",
      viewport: TerminalSize(columns: 10, rows: 4),
      offset: TerminalPosition(column: 0, row: 0),
      placements: [
        placement(
          column: 1, row: 1, columns: 8, rows: 3,
          source: KittyImageSource(x: 0, y: 0, width: 16, height: 12))
      ]),
    Cut(
      testDescription: "left edge",
      viewport: TerminalSize(columns: 8, rows: 6),
      offset: TerminalPosition(column: 2, row: 0),
      placements: [
        placement(
          column: 0, row: 1, columns: 7, rows: 4,
          source: KittyImageSource(x: 2, y: 0, width: 14, height: 16))
      ]),
    Cut(
      testDescription: "right edge",
      viewport: TerminalSize(columns: 8, rows: 6),
      offset: TerminalPosition(column: 0, row: 0),
      placements: [
        placement(
          column: 1, row: 1, columns: 7, rows: 4,
          source: KittyImageSource(x: 0, y: 0, width: 14, height: 16))
      ]),
    Cut(
      testDescription: "out of sight",
      viewport: TerminalSize(columns: 10, rows: 1),
      offset: TerminalPosition(column: 0, row: 0),
      placements: []),
  ])
  private func `a scroll view shows the part of the picture in sight`(cut: Cut) {
    var screen = PictureScreen(columns: cut.viewport.columns, rows: cut.viewport.rows)
    screen.draw {
      ScrollView([.horizontal, .vertical], offset: .constant(cut.offset)) {
        picture.frame(width: 8, height: 4).padding(1)
      }
    }

    expectNoDifference(screen.terminal.kittyPlacements(), cut.placements)
  }

  @Test
  func `a view over the corner of the picture leaves it in place`() throws {
    var screen = PictureScreen(columns: 8, rows: 4)
    screen.draw { picture }
    let bytes = screen.draw {
      picture.overlay(alignment: .topLeading) {
        TextRows("ab").style(Style(background: .ansi(.blue)))
      }
    }

    // Writing the cell neither deletes the placement nor asks for it again.
    #expect(!bytes.contains("_G"))
    expectNoDifference(
      screen.terminal.kittyPlacements(),
      [placement(column: 0, row: 0, columns: 8, rows: 4)])
    expectNoDifference(screen.terminal.snapshot().cells[0][0].character, "a")
    assertInlineSnapshot(of: screen.buffer, as: .bufferState) {
      """
      a{bg=ansi(TesseraTerminalANSI.ANSIColor.blue)} b{bg=ansi(TesseraTerminalANSI.ANSIColor.blue)} · · · · · ·
      · · · · · · · ·
      · · · · · · · ·
      · · · · · · · ·
      image 7/1: 8x4 at r0 c0
      """
    }
  }

  @Test(arguments: [
    Cover(
      testDescription: "in the middle",
      rect: Rect(column: 2, row: 1, columns: 3, rows: 2),
      placements: [
        placement(
          1, column: 0, row: 0, columns: 8, rows: 1,
          source: KittyImageSource(x: 0, y: 0, width: 16, height: 4)),
        placement(
          2, column: 0, row: 1, columns: 2, rows: 2,
          source: KittyImageSource(x: 0, y: 4, width: 4, height: 8)),
        placement(
          3, column: 5, row: 1, columns: 3, rows: 2,
          source: KittyImageSource(x: 10, y: 4, width: 6, height: 8)),
        placement(
          4, column: 0, row: 3, columns: 8, rows: 1,
          source: KittyImageSource(x: 0, y: 12, width: 16, height: 4)),
      ]),
    Cover(
      testDescription: "over a corner",
      rect: Rect(column: 5, row: 2, columns: 3, rows: 2),
      placements: [
        placement(
          1, column: 0, row: 0, columns: 8, rows: 2,
          source: KittyImageSource(x: 0, y: 0, width: 16, height: 8)),
        placement(
          2, column: 0, row: 2, columns: 5, rows: 2,
          source: KittyImageSource(x: 0, y: 8, width: 10, height: 8)),
      ]),
    Cover(
      testDescription: "over all of it",
      rect: Rect(column: 0, row: 0, columns: 8, rows: 4), placements: []),
  ])
  private func `a layer without a fill covers the picture until it closes`(cover: Cover) {
    var screen = PictureScreen(columns: 8, rows: 4)
    screen.draw { picture.covered(by: cover.rect) }
    let covered = screen.terminal.kittyPlacements()
      .sorted { $0.placementID < $1.placementID }
    screen.draw { picture }

    expectNoDifference(covered, cover.placements)
    expectNoDifference(
      screen.terminal.kittyPlacements(),
      [placement(column: 0, row: 0, columns: 8, rows: 4)])
  }

  @Test
  func `two layers over one picture leave what neither covers`() {
    var screen = PictureScreen(columns: 8, rows: 4)
    let rects = [
      Rect(column: 1, row: 0, columns: 4, rows: 3),
      Rect(column: 3, row: 1, columns: 5, rows: 2),
    ]
    screen.draw { picture.covered(by: rects[0]).covered(by: rects[1]) }

    let placements = screen.terminal.kittyPlacements()
    for row in 0..<4 {
      for column in 0..<8 {
        let cell = TerminalPosition(column: column, row: row)
        let shown = placements.count {
          Rect(column: $0.column, row: $0.row, columns: $0.columns, rows: $0.rows)
            .contains(cell)
        }
        #expect(shown == (rects.contains { $0.contains(cell) } ? 0 : 1), "\(cell)")
      }
    }
    // Each part shows its own pixels: two for a column and four for a row.
    for part in placements {
      expectNoDifference(
        part.source,
        KittyImageSource(
          x: part.column * 2, y: part.row * 4, width: part.columns * 2,
          height: part.rows * 4))
    }
  }

  @Test
  func `a layer covers every picture of the page and none of its own`() {
    var screen = PictureScreen(columns: 8, rows: 4)
    screen.sendPicture(as: 3)
    let small = PlacedPicture(id: KittyImageID(rawValue: 3), width: 16, height: 16)
    screen.draw {
      ZStack(alignment: .topLeading) {
        picture
        small.frame(width: 4, height: 2)
      }
      .covered(by: Rect(column: 2, row: 1, columns: 3, rows: 2)) { small }
    }

    expectNoDifference(
      screen.terminal.kittyPlacements()
        .sorted { ($0.zIndex, $0.placementID) < ($1.zIndex, $1.placementID) },
      [
        placement(
          1, column: 0, row: 0, columns: 8, rows: 1,
          source: KittyImageSource(x: 0, y: 0, width: 16, height: 4)),
        placement(
          2, column: 0, row: 1, columns: 2, rows: 2,
          source: KittyImageSource(x: 0, y: 4, width: 4, height: 8)),
        placement(
          3, column: 5, row: 1, columns: 3, rows: 2,
          source: KittyImageSource(x: 10, y: 4, width: 6, height: 8)),
        placement(
          4, column: 0, row: 3, columns: 8, rows: 1,
          source: KittyImageSource(x: 0, y: 12, width: 16, height: 4)),
        placement(
          1, of: 3, column: 0, row: 0, columns: 4, rows: 1, drawn: 1,
          source: KittyImageSource(x: 0, y: 0, width: 16, height: 8)),
        placement(
          2, of: 3, column: 0, row: 1, columns: 2, rows: 1, drawn: 1,
          source: KittyImageSource(x: 0, y: 8, width: 8, height: 8)),
        placement(3, of: 3, column: 2, row: 1, columns: 3, rows: 2, drawn: 2),
      ])
  }

  @Test
  func `a picture drawn over another lies above it whatever its id`() {
    var screen = PictureScreen(columns: 8, rows: 4)
    screen.sendPicture(as: 3)
    screen.draw {
      ZStack(alignment: .topLeading) {
        picture
        PlacedPicture(id: KittyImageID(rawValue: 3), width: 16, height: 16)
          .frame(width: 4, height: 2)
      }
    }

    expectNoDifference(
      screen.terminal.kittyPlacements().sorted { $0.zIndex < $1.zIndex },
      [
        placement(column: 0, row: 0, columns: 8, rows: 4),
        placement(of: 3, column: 0, row: 0, columns: 4, rows: 2, drawn: 1),
      ])
  }

  @Test(arguments: [true, false], [true, false])
  func `a picture keeps its colours and a fill over it stays while the rest is dimmed`(
    isPlaced: Bool, isLayer: Bool
  ) {
    var screen = PictureScreen(columns: 9, rows: 6)
    let fill = Style(foreground: .ansi(.red), background: .ansi(.blue))
    let reversed = Style(foreground: .ansi(.green), attributes: .reverse)
    func end(_ glyph: String, _ fillEnd: FillEnd) -> TextRows {
      var style = Style(foreground: .ansi(.blue))
      style.fillEnd = fillEnd
      return TextRows(glyph, style: style)
    }
    let page = VStack(alignment: .leading, spacing: 0) {
      ZStack(alignment: .topLeading) {
        // The fill of the page below the picture, which goes with the page.
        VStack(spacing: 0) {
          ForEach(0..<4, id: \.self) { _ in TextRows("        ", style: fill) }
        }
        if isPlaced {
          picture.frame(width: 8, height: 4)
        } else {
          RasterPicture()
        }
        HStack(spacing: 0) {
          TextRows(" a", style: fill)
          end("▐", .openingBracket)
          end("▌", .closingBracket)
          end("▌", .blank)
          TextRows(" r", style: reversed)
          // Its second cell lies past the edge of the picture.
          TextRows("漢", style: fill)
        }
      }
      TextRows("page", style: fill)
    }
    screen.draw { page }
    let bright = screen.buffer
    if isLayer {
      screen.draw {
        page.covered(by: Rect(column: 7, row: 5, columns: 1, rows: 1), dimsPage: true)
      }
    } else {
      screen.draw {
        ZStack(alignment: .topLeading) {
          page
          Recolor(.disabled)
        }
      }
    }
    let dimmed = screen.buffer

    let disabled = EnvironmentValues().styleRoles[.disabled]
    var disabledOnFill = disabled
    disabledOnFill.background = fill.background
    expectNoDifference(dimmed[4, 0], Cell(content: .grapheme("p"), style: disabled))
    expectNoDifference(dimmed[0, 0].style.background, fill.background)
    expectNoDifference(dimmed[0, 1], Cell(content: .grapheme("a"), style: disabledOnFill))
    for column in 2..<6 {
      expectNoDifference(dimmed[0, column], bright[0, column])
    }
    var disabledReversed = disabled
    disabledReversed.attributes.insert(.reverse)
    disabledReversed.foreground = reversed.foreground
    disabledReversed.background = disabled.foreground
    expectNoDifference(
      dimmed[0, 6], Cell(content: .grapheme("r"), style: disabledReversed))
    expectNoDifference(
      dimmed[0, 7], Cell(content: .grapheme("漢"), style: disabledOnFill))
    expectNoDifference(dimmed[0, 8], Cell(content: .continuation, style: disabledOnFill))
    for row in 1..<4 {
      expectNoDifference(dimmed[row, 0].style, Style())
      for column in 1..<8 {
        expectNoDifference(dimmed[row, column], bright[row, column])
      }
    }
    if !isPlaced {
      expectNoDifference(dimmed[1, 1].content, .grapheme("▀"))
      expectNoDifference(dimmed[1, 1].style.foreground, .rgb(200, 0, 0))
      expectNoDifference(dimmed[1, 1].style.background, .rgb(0, 200, 0))
    }
  }

  @Test
  func `a part lower than a pixel shows one`() {
    var screen = PictureScreen(columns: 8, rows: 1)
    screen.draw {
      ScrollView([.vertical], offset: .constant(TerminalPosition(column: 0, row: 1))) {
        PlacedPicture(id: KittyImageID(rawValue: 7), width: 1, height: 1)
          .frame(width: 8, height: 4)
      }
    }

    expectNoDifference(
      screen.terminal.kittyPlacements(),
      [
        placement(
          column: 0, row: 0, columns: 8, rows: 1,
          source: KittyImageSource(x: 0, y: 0, width: 1, height: 1))
      ])
  }

  // A size as a broken file may give it: only the cells in sight cost anything.
  @Test(arguments: [
    (
      width: Int.max / 2, height: 2, offset: TerminalPosition(column: 5, row: 0),
      source: KittyImageSource(x: 5, y: 0, width: 20, height: 2)
    ),
    (
      width: 2, height: Int.max / 2 - 1, offset: TerminalPosition(column: 0, row: 1),
      source: KittyImageSource(x: 0, y: 2, width: 2, height: 8)
    ),
  ])
  func `a picture of any size is placed as far as it is in sight`(
    width: Int, height: Int, offset: TerminalPosition, source: KittyImageSource
  ) {
    var screen = PictureScreen(columns: 20, rows: 4)
    screen.draw {
      ScrollView([.horizontal, .vertical], offset: .constant(offset)) {
        PlacedPicture(id: KittyImageID(rawValue: 7), width: width, height: height)
      }
    }

    expectNoDifference(
      screen.buffer.placedImages.map(\.placement.source),
      [source])
  }

  @Test
  func `the cells of the picture have no background to hide it`() {
    var screen = PictureScreen(columns: 8, rows: 4)
    screen.draw {
      ZStack(alignment: .topLeading) {
        TextRows("xxxxxxxxxxxx")
        picture
      }
    }

    #expect(screen.terminal.snapshot().cells.joined().allSatisfy { $0 == .blank })
  }

  @Test
  func `a picture that moves takes its placement along`() {
    var screen = PictureScreen(columns: 12, rows: 6)
    screen.draw { picture.frame(width: 8, height: 4) }
    let first = screen.terminal.kittyPlacements()
    screen.draw { picture.frame(width: 8, height: 4).padding(1) }

    #expect(first.count == 1)
    expectNoDifference(
      screen.terminal.kittyPlacements(),
      [placement(column: 1, row: 1, columns: 8, rows: 4)])
  }

  @Test
  func `a picture that goes takes its placement along and leaves another of it`() {
    var screen = PictureScreen(columns: 8, rows: 4)
    screen.draw {
      VStack(alignment: .leading, spacing: 0) {
        picture.frame(width: 4, height: 2)
        picture.frame(width: 4, height: 2)
      }
    }
    let both = screen.terminal.kittyPlacements()
    screen.draw {
      VStack(alignment: .leading, spacing: 0) {
        TextRows(" \n ")
        picture.frame(width: 4, height: 2)
      }
    }
    let one = screen.terminal.kittyPlacements()
    screen.draw { TextRows("gone") }

    #expect(both.count == 2)
    expectNoDifference(one, [placement(column: 0, row: 2, columns: 4, rows: 2)])
    expectNoDifference(screen.terminal.kittyPlacements(), [])
  }

  @Test
  func `a picture sent again is placed again`() {
    var screen = PictureScreen(columns: 8, rows: 4)
    screen.draw { picture }
    screen.sendPicture()
    screen.draw { picture }

    expectNoDifference(
      screen.terminal.kittyPlacements(),
      [placement(column: 0, row: 0, columns: 8, rows: 4)])
  }
}
