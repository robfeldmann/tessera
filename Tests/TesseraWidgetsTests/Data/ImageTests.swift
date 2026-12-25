import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraTerminalRendering
import TesseraTerminalSnapshotSupport
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// The harbour of the image page at half its pixels: `#` for its teal lines and `~` for the
/// water.
private let harbourArt = [
  "................................",
  "....###.........................",
  "....#.#..................#......",
  "....###..................##.....",
  "....###......#...........###....",
  "....###.....###....#.....####...",
  "....###....#####..###....#####..",
  "...#####...#.#.#.#####...#......",
  "...#####...#####.#.#.#...#......",
  "...#####...#.#.#.#####..#######.",
  "#######################..#####..",
  "#######################.........",
  "#######################.........",
  "................................",
  ".~~..~~~..~~..~~~..~~..~~~..~~..",
  "...~~...~~...~~...~~...~~...~~..",
]

/// The colour of the harbour's lines.
private let teal: [UInt8] = [20, 140, 160, 255]

/// The colour of its water.
private let water: [UInt8] = [70, 100, 190, 255]

/// The harbour, 64 by 32 pixels in two colours over a clear sky.
private func harbour() -> Picture? {
  var rgba: [UInt8] = []
  for line in harbourArt {
    let row = line.flatMap { pixel -> [UInt8] in
      let color: [UInt8] =
        switch pixel {
        case "#": teal
        case "~": water
        default: [0, 0, 0, 0]
        }
      return color + color
    }
    rgba += row + row
  }
  return Picture(width: 64, height: 32, rgba: rgba)
}

/// How often an image's click action ran.
@MainActor
private final class Clicks {
  var count = 0
}

/// The rows `screen` shows, without the blanks that end them.
private func lines(of screen: ScreenGrid) -> [String] {
  screen.rows.map { row in
    var line = String(row.filter { !$0.isContinuation }.map(\.cell.character))
    while line.last == " " {
      line.removeLast()
    }
    return line
  }
}

/// A terminal that draws pictures, and the renderer that draws views on it.
private struct KittyScreen {
  let size = TerminalSize(columns: 40, rows: 8)
  let terminal = VirtualTerminal.ghosttyOrUnavailable(cols: 40, rows: 8)
  private var renderer = Renderer()
  private var buffer = Buffer(size: TerminalSize(columns: 40, rows: 8))

  /// Draws `content` with the program's `pictures`, and returns the bytes the terminal was
  /// sent for it and what the frame places.
  mutating func draw<Content: View>(
    _ pictures: [String: Picture], @ViewBuilder _ content: () -> Content
  ) -> (bytes: String, placed: [PlacedImage]) {
    var environment = EnvironmentValues()
    environment.drawsPictures = true
    environment.pictures = pictures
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
    return (String(bytes: bytes, encoding: .utf8) ?? "not UTF-8", next.placedImages)
  }
}

@MainActor
struct ImageTests {
  @Test
  func `a terminal that draws pictures is sent the picture once and has it placed`()
    throws
  {
    let pictures = try ["harbour": #require(harbour())]
    var screen = KittyScreen()

    let first = screen.draw(pictures) { Image(blob: "harbour") }
    let second = screen.draw(pictures) { Image(blob: "harbour") }

    #expect(first.bytes.contains("a=t"))
    #expect(!second.bytes.contains("a=t"))
    let placements = screen.terminal.kittyPlacements()
    #expect(placements.map(\.columns) == [32])
    #expect(placements.map(\.rows) == [8])
    #expect(!first.bytes.contains("▀") && !first.bytes.contains("░"))
  }

  @Test
  func `a picture with PNG bytes is sent as that PNG`() throws {
    let pixels = try #require(
      Picture(width: 1, height: 2, rgba: [1, 2, 3, 255, 1, 2, 3, 255]))
    let picture = try #require(
      Picture(width: 1, height: 2, rgba: pixels.pixels.rgba, png: [137, 80, 78, 71]))

    var screen = KittyScreen()
    let bytes = screen.draw(["harbour": picture]) { Image(blob: "harbour") }.bytes

    #expect(bytes.contains("f=100"))
  }

  @Test
  func `a picture the terminal cannot take is drawn in half blocks in its own colours`()
    async throws
  {
    let pictures = try ["harbour": #require(harbour())]
    for (id, columns) in [("anatomy-80", 80), ("anatomy-40", 40)] {
      let difference = try await listDifference(kind: "image", id: id, columns: columns) {
        Image(blob: "harbour", alt: "Gull Quay at high tide")
          .pictures(pictures)
      }
      #expect(difference == nil)
    }

    let screen = try await listScreen(
      of: { ListViewApp { Image(blob: "harbour").pictures(pictures) } }, columns: 40,
      rows: 8
    )
    let ink = screen.rows.joined().filter { "▀▄█".contains($0.cell.character) }
    #expect(!ink.isEmpty)
    // Both of the picture's colours show, and no other.
    let colors = ink.map(\.cell.foreground)
    #expect(colors.contains(.rgb(20, 140, 160)) && colors.contains(.rgb(70, 100, 190)))
    #expect(colors.allSatisfy { $0 == .rgb(20, 140, 160) || $0 == .rgb(70, 100, 190) })
  }

  @Test
  func `a height limit narrows the picture and keeps its shape`() async throws {
    let pictures = try ["harbour": #require(harbour())]
    let difference = try await listDifference(kind: "image", id: "small-40", columns: 40)
    {
      HStack(alignment: .top, spacing: 2) {
        Image(blob: "harbour").frame(width: 16).frame(maxHeight: 4)
        Image(blob: "harbour").frame(width: 16).frame(maxHeight: 4)
      }
      .pictures(pictures)
    }
    #expect(difference == nil)
  }

  @Test
  func `content lies over the picture without changing its size`() async throws {
    let pictures = try ["harbour": #require(harbour())]
    let difference = try await listDifference(
      kind: "image", id: "children-40", columns: 40
    ) {
      Image(blob: "harbour") { Badge("1 comment") }
        .pictures(pictures)
    }
    #expect(difference == nil)
  }

  @Test
  func `without colour the box has the name, pixels or not`() async throws {
    let pictures = try ["harbour": #require(harbour())]
    for (id, profile) in [
      ("mono-40", TerminalProfile()), ("ascii-box-40", TerminalProfile(glyphs: .ascii)),
    ] {
      let difference = try await listDifference(
        kind: "image", id: id, columns: 40, profile: profile
      ) {
        Image(blob: "harbour", alt: "Gull Quay at high tide").pictures(pictures)
      }
      #expect(difference == nil)
    }
  }

  @Test
  func `ascii draws every cell with ink as a hash`() async throws {
    let pictures = try ["harbour": #require(harbour())]
    let screen = try await listScreen(
      of: { ListViewApp { Image(blob: "harbour").pictures(pictures) } }, columns: 40,
      rows: 8,
      profile: listProbeASCII)

    #expect(
      lines(of: screen) == [
        "    ###",
        "    ###                  ##",
        "    ###     ###    #     ####",
        "   #####   ##### #####   #####",
        "   #####   ##### #####  #######",
        "#######################  #####",
        "#######################",
        " ########### #### ###  ###  ##",
      ])
  }

  @Test
  func `a picture with no pixels leaves a box of its size that names it`() async throws {
    let difference = try await listDifference(kind: "image", id: "boxed-40", columns: 40)
    {
      Image(
        blob: "harbour",
        alt: "Gull Quay at high tide, with the lamp lit and one boat tied up"
      )
      .naturalSize(width: 64, height: 32)
    }
    #expect(difference == nil)

    let unsized = try await listDifference(kind: "image", id: "unsized-40", columns: 40) {
      Image(blob: "harbour", alt: "Gull Quay at high tide")
    }
    #expect(unsized == nil)
  }

  @Test(arguments: [
    (alt: "", path: "shots/gull-quay.png", label: "gull-quay.png"),
    (alt: "", path: nil, label: "Image"),
  ])
  func `a box with no description takes the file's name, else says it is an image`(
    alt: String, path: String?, label: String
  ) async throws {
    let screen = try await listScreen(
      of: { ListViewApp { Image(blob: "harbour", alt: alt).path(path) } }, columns: 40,
      rows: 1)

    #expect(lines(of: screen) == ["░\(label)░"])
  }

  @Test
  func `a click runs the action only where the press and the release are on the picture`()
    async throws
  {
    let pictures = try ["harbour": #require(harbour())]
    let clicks = Clicks()
    func release(column: Int, row: Int) -> InputEvent {
      .mouse(
        MouseEvent(
          kind: .release(.left), position: TerminalPosition(column: column, row: row)))
    }

    _ = try await listScreen(
      of: {
        ListViewApp {
          Image(blob: "harbour")
            .onClick { clicks.count += 1 }
            .pictures(pictures)
        }
      },
      columns: 40, rows: 8,
      keys: [
        listClick(column: 4, row: 2), release(column: 36, row: 2),
        listClick(column: 4, row: 2), release(column: 5, row: 2),
      ])

    #expect(clicks.count == 1)
  }
}
