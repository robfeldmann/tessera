import Foundation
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
  private var size = TerminalSize(columns: 40, rows: 8)
  let terminal = VirtualTerminal.ghosttyOrUnavailable(cols: 40, rows: 8)
  private var renderer: Renderer
  private var buffer = Buffer(size: TerminalSize(columns: 40, rows: 8))

  var comparisons: Int { renderer.imageComparisons }

  init(imageBudget: Int = 64 << 20) {
    renderer = Renderer(imageBudget: imageBudget)
  }

  mutating func resize(columns: Int, rows: Int) throws {
    size = TerminalSize(columns: columns, rows: rows)
    try terminal.resize(to: size)
  }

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

/// A picture of one colour, 4 pixels by 4: 64 bytes in a terminal.
private func plain(_ red: UInt8) -> Picture? {
  Picture(width: 4, height: 4, rgba: (0..<16).flatMap { _ in [red, 0, 0, 255] })
}

/// The pictures `bytes` send.
private func transmissions(in bytes: String) -> Int {
  bytes.components(separatedBy: "a=t").count - 1
}

@MainActor
struct ImageTests {
  @Test
  func `two pictures under one name are two images, each sent once`() throws {
    let first = try #require(plain(200))
    let second = try #require(plain(100))
    var screen = KittyScreen()
    func draw() -> String {
      screen.draw([:]) {
        HStack {
          Image(blob: "photo").pictures(["photo": first])
          Image(blob: "photo").pictures(["photo": second])
        }
      }.bytes
    }

    #expect(transmissions(in: draw()) == 2)
    #expect(transmissions(in: draw()) == 0)
    let placements = screen.terminal.kittyPlacements()
    #expect(placements.count == 2)
    #expect(Set(placements.map(\.imageID)).count == 2)
  }

  @Test
  func `one picture under two names is one image placed twice`() throws {
    let picture = try #require(plain(200))
    var screen = KittyScreen()
    let bytes = screen.draw(["one": picture, "two": picture]) {
      HStack {
        Image(blob: "one")
        Image(blob: "two")
      }
    }.bytes

    #expect(transmissions(in: bytes) == 1)
    let placements = screen.terminal.kittyPlacements()
    #expect(placements.count == 2)
    #expect(Set(placements.map(\.imageID)).count == 1)
    #expect(Set(placements.map(\.placementID)).count == 2)
  }

  @Test
  func `equal pictures in storages of their own are not compared again`() throws {
    let first = try #require(plain(200))
    let second = try #require(plain(200))
    var screen = KittyScreen()
    func draw() {
      _ = screen.draw([:]) {
        HStack {
          Image(blob: "photo").pictures(["photo": first])
          Image(blob: "photo").pictures(["photo": second])
        }
      }
    }
    draw()
    let compared = screen.comparisons

    draw()
    draw()

    #expect(compared > 0)
    #expect(screen.comparisons == compared)
  }

  @Test
  func `going back to a picture places it without sending it again`() throws {
    var screen = KittyScreen()
    func draw(_ picture: Picture) -> String {
      screen.draw(["photo": picture]) { Image(blob: "photo") }.bytes
    }

    _ = draw(try #require(plain(200)))
    _ = draw(try #require(plain(100)))
    // The same pixels, though the program has made the picture anew.
    let back = draw(try #require(plain(200)))

    #expect(transmissions(in: back) == 0)
    #expect(back.contains("a=p"))
    #expect(screen.terminal.kittyPlacements().count == 1)
  }

  @Test
  func `a picture long off the screen is deleted and sent again when it comes back`()
    throws
  {
    let pictures = try [200, 100, 50].map { try #require(plain($0)) }
    // Room off the screen for one picture of 64 bytes, not two.
    var screen = KittyScreen(imageBudget: 100)
    func draw(_ index: Int) -> String {
      screen.draw(["photo": pictures[index]]) { Image(blob: "photo") }.bytes
    }

    _ = draw(0)
    let first = try #require(screen.terminal.kittyPlacements().first).imageID
    #expect(!draw(1).contains("a=d,d=I"))
    #expect(draw(2).contains("a=d,d=I,i=\(first)\u{1B}"))
    #expect(transmissions(in: draw(1)) == 0)
    #expect(transmissions(in: draw(0)) == 1)
    #expect(screen.terminal.kittyPlacements().count == 1)
  }

  @Test
  func `a resized terminal is sent the picture again and has it placed`() throws {
    let pictures = try ["harbour": #require(harbour())]
    var screen = KittyScreen()
    _ = screen.draw(pictures) { Image(blob: "harbour") }
    try screen.resize(columns: 50, rows: 10)

    let resized = screen.draw(pictures) { Image(blob: "harbour") }.bytes

    #expect(transmissions(in: resized) == 1)
    #expect(screen.terminal.kittyPlacements().count == 1)
  }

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
    #expect(bytes.contains(";\(Data(picture.png).base64EncodedString())\u{1B}"))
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
  func `without a requested width the picture takes only the columns it draws`() throws {
    let pictures = try ["harbour": #require(harbour())]
    let offer = ProposedSize(width: 80, height: 8)
    let picture = Image(blob: "harbour")
    #expect(
      measuredSize(picture.pictures(pictures), offer)
        == TerminalSize(columns: 32, rows: 8))
    #expect(
      measuredSize(picture.frame(width: 80).pictures(pictures), offer)
        == TerminalSize(columns: 80, rows: 8))
  }

  @Test
  func `without a requested height the picture takes only the rows it draws`() throws {
    let pictures = try ["harbour": #require(harbour())]
    let offer = ProposedSize(width: 32, height: 16)
    let picture = Image(blob: "harbour")
    let drawn = TerminalSize(columns: 32, rows: 8)
    #expect(measuredSize(picture.pictures(pictures), offer) == drawn)
    #expect(
      measuredSize(picture.frame(maxHeight: 12).pictures(pictures), offer) == drawn)
    #expect(
      measuredSize(picture.frame(maxHeight: 4).pictures(pictures), offer)
        == TerminalSize(columns: 16, rows: 4))
    #expect(
      measuredSize(picture.frame(height: 12).pictures(pictures), offer)
        == TerminalSize(columns: 32, rows: 12))
    // The box of a picture that is not there has the size the picture would have.
    #expect(
      measuredSize(Image(blob: "none").naturalSize(width: 64, height: 32), offer) == drawn
    )
  }

  @Test
  func `a column leaves the rows a picture does not draw to the views that fill`() throws
  {
    let pictures = try ["harbour": #require(harbour())]
    let picture = Image(blob: "harbour").frame(width: 8)
    func row(of word: String, _ view: some View) -> Int? {
      drawnText(view.pictures(pictures), columns: 8, rows: 12)
        .split(separator: "\n", omittingEmptySubsequences: false)
        .firstIndex { $0.contains(word) }
    }
    #expect(
      row(
        of: "next",
        VStack {
          picture
          Text("next")
        }) == 2)
    #expect(
      row(
        of: "next",
        VStack {
          picture
          picture
          Text("next")
        }) == 4)
    #expect(
      row(
        of: "last",
        VStack {
          picture
          Spacer()
          Text("last")
        }) == 11)
    #expect(
      row(
        of: "last",
        VStack {
          picture
          ScrollView { Text("a") }
          Text("last")
        }) == 11)
    #expect(
      measuredSize(
        ZStack {
          picture
          Text("over")
        }.pictures(pictures),
        ProposedSize(width: 8, height: 12)) == TerminalSize(columns: 8, rows: 2))
    #expect(row(of: "over", Image(blob: "harbour") { Text("over") }) == 0)
  }

  @Test
  func `a picture in a stretched row leaves the rows below it blank`() throws {
    let pictures = try ["harbour": #require(harbour())]
    let row = HStack(spacing: .xs) {
      Image(blob: "harbour").frame(width: 8)
      TextRows("a\nb\nc\nd")
    }
    .stretchingChildren()
    #expect(
      measuredSize(row.pictures(pictures), ProposedSize(width: 20, height: 12))
        == TerminalSize(columns: 10, rows: 4))
    let lines = drawnText(row.pictures(pictures), columns: 10, rows: 4)
      .split(separator: "\n", omittingEmptySubsequences: false)
    #expect(lines.suffix(2) == ["         c", "         d"])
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
  func `a picture draws its own pixels, as wide as the place it is in`() async throws {
    let picture = try #require(plain(200))
    let shown = try await listScreen(
      of: { ListViewApp { Image(picture, label: "Red") } }, columns: 12, rows: 8,
      profile: listProbe)

    // Four pixels by four, in a place three times as wide.
    #expect(lines(of: shown).filter { !$0.isEmpty }.count == 6)
    #expect(shown.rows[0].count == 12)
    for cell in shown.rows[0] + shown.rows[5] {
      #expect(
        cell.cell.background == .rgb(200, 0, 0)
          || cell.cell.foreground == .rgb(200, 0, 0))
    }
  }

  @Test
  func `a picture without colour is a box with its label`() async throws {
    let picture = try #require(plain(200))
    let shown = try await listScreen(
      of: { ListViewApp { Image(picture, label: "Red") } }, columns: 12, rows: 8,
      profile: listNoColour)

    #expect(lines(of: shown).contains { $0.contains("Red") })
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
