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

  mutating func sendPicture() {
    terminal.feed(
      ControlSequence.kittyGraphics(
        .transmit(
          KittyGraphicsTransmission(
            id: KittyImageID(rawValue: 7), format: .rgb(width: 16, height: 16),
            data: Array(repeating: 200, count: 16 * 16 * 3)))
      ).bytes)
    renderer.noteImageSent(KittyImageID(rawValue: 7))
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
  _ number: UInt32 = 1, column: Int, row: Int, columns: Int, rows: Int,
  source: KittyImageSource? = nil
) -> RenderedKittyPlacement {
  var placement = RenderedKittyPlacement(
    column: column, columns: columns, imageID: 7, placementID: number, row: row,
    rows: rows, zIndex: -1_073_741_825)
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
        Text("ab").style(Style(background: .ansi(.blue)))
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

  @Test
  func `the cells of the picture have no background to hide it`() {
    var screen = PictureScreen(columns: 8, rows: 4)
    screen.draw {
      ZStack(alignment: .topLeading) {
        Text("xxxxxxxxxxxx")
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
        Text(" \n ")
        picture.frame(width: 4, height: 2)
      }
    }
    let one = screen.terminal.kittyPlacements()
    screen.draw { Text("gone") }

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
