import Tessera

/// A snowman, and what a person can change about him.
struct Snowman {
  enum Hat: CaseIterable { case blue, crown, none, red, striped, top }

  /// The names he can have, each with what there is to say about it, under their headers.
  static let names: [(name: String, note: String?)] = [
    ("Sensible", nil), ("Carl", "Good with children"), ("Ingrid", "Never late"),
    ("Bob", "Bob is fine"), ("Grand", nil), ("Baron Brr", "Owns the garden"),
    ("Lady Flake", "One of a kind"), ("Sir Drip", "Not for long"), ("Cool", nil),
    ("DJ Sleet", "Works nights"), ("Moss", "Was here first"),
  ]

  var name = "Carl"
  var hat = Hat.top
  var hasCarrot = true
  var isGrumpy = false
  var hasScarf = true
  var hasGloves = true
  var hasBroom = false
  var isMelted = false

  /// Someone else, in whatever the dice give him.
  func another(using dice: inout Dice) -> Self {
    var other = Self()
    let others = Self.names.filter { $0.note != nil && $0.name != name }
    other.name = others.randomElement(using: &dice)?.name ?? name
    other.hat = Hat.allCases.filter { $0 != hat }.randomElement(using: &dice) ?? hat
    for path in [\Self.hasCarrot, \.isGrumpy, \.hasScarf, \.hasGloves, \.hasBroom] {
      other[keyPath: path] = .random(using: &dice)
    }
    return other
  }
}

/// Chance decided by a seed: the same seed always gives the same snow.
struct Dice: RandomNumberGenerator {
  var seed: UInt64

  mutating func next() -> UInt64 {
    seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
    return seed
  }
}

struct Weather {
  var hasSnowfall = true
  var isDusk = false
  var isSummer = false
  var isSnowing: Bool { hasSnowfall && !isSummer }
}

/// The snowman in his garden, drawn for one moment.
struct Garden: View {
  private static let coal = RGB(38, 40, 52)
  private static let red = RGB(206, 48, 60)
  private static let wood = RGB(112, 70, 40)

  let snowman: Snowman
  let weather: Weather
  let seed: UInt64
  let size: TerminalSize
  var fallenRows = 0
  /// How much of him is in the ground, from 0 to 1, while he melts or is rolled.
  var sunk = 0.0
  var isWaving = false

  var body: some View {
    let picture = picture
    VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(0..<size.rows), id: \.self) { Text(picture.spans($0)) }
    }
  }

  /// The column he stands in: at the right, beside an open menu.
  private var x: Int {
    size.columns < 100 ? size.columns - 13 : size.columns * 3 / 5
  }

  private var picture: Picture {
    let light = weather.isDusk ? 0.6 : 1
    var picture = Picture(
      size: size, top: weather.isDusk ? RGB(14, 18, 44) : RGB(70, 116, 166),
      bottom: weather.isDusk ? RGB(66, 56, 100) : RGB(144, 180, 208))
    // In a low window the ground reaches up to his scarf.
    let ground = min(max(size.rows - max(1, size.rows / 9), 7), size.rows - 1)
    let top = max(ground - 16, 0)
    drawSky(on: &picture)
    for column in size.columns < 100 ? [] : [4, size.columns - 22, size.columns - 11] {
      picture.draw(
        "    ▲\n   ▟█▙\n  ▟███▙\n   ▟█▙\n ▟█████▙\n▟███████▙\n   ███", at: column,
        ground - 7, RGB(44, 112, 84) * light)
    }
    drawSnowman(on: &picture, top + Int(Double(ground + 1 - top) * sunk))
    let floor = weather.isSummer ? RGB(98, 168, 82) * light : snow
    let line = String(repeating: "▄", count: size.columns)
    for row in ground..<size.rows {
      picture.draw(line, at: 0, row, floor, on: row == ground ? nil : floor)
    }
    if snowman.isMelted, sunk >= 1 { drawPuddle(on: &picture, ground) }
    return picture
  }

  private var snow: RGB { weather.isDusk ? RGB(178, 190, 226) : RGB(248, 250, 255) }

  private func drawSky(on picture: inout Picture) {
    var dice = Dice(seed: seed)
    let isStarry = weather.isDusk && !weather.isSnowing
    let count = size.columns * size.rows / (isStarry ? 60 : 26)
    for index in 0..<(isStarry || weather.isSnowing ? count : 0) {
      let row = Int.random(in: 0..<size.rows, using: &dice)
      let column = Int.random(in: 0..<size.columns, using: &dice)
      // Small flakes fall at half the speed of the large ones.
      let isFar = index % 5 > 2
      picture.draw(
        isFar ? "·" : isStarry ? "+" : "*", at: column,
        (row + fallenRows / (isFar ? 2 : 1)) % size.rows, RGB(250, 246, 230))
    }
    if weather.isDusk {
      picture.draw("▗▟▀\n██\n▝▜▄", at: size.columns - 4, 0, RGB(255, 240, 190))
    } else if weather.isSummer {
      picture.draw("▟██▙\n▜██▛", at: size.columns - 5, 0, RGB(255, 220, 90))
    }
  }

  /// Draws all of him, from the row `top` down.
  private func drawSnowman(on picture: inout Picture, _ top: Int) {
    let outline = """
         ▐         ▌
         ▐         ▌
         ▐         ▌
         ▐         ▌
          ▐       ▌
        ▗▟         ▙▖
        ▐           ▌
        ▐           ▌
        ▝▜         ▛▘
      ▗▟             ▙▖
      ▐               ▌
      ▐               ▌
      ▐               ▌
      ▝▜             ▛▘
      """
    picture.draw(outline, at: x - 8, top + 2, snow, inside: snow)
    if snowman.hat == .none { picture.draw("▁▁▁▁▁▁▁▁▁", at: x - 4, top + 1, snow) }
    drawHat(on: &picture, top + 2)
    picture.draw("●   ●", at: x - 2, top + 3, Self.coal)
    drawNose(on: &picture, top + 4)
    picture.draw(snowman.isGrumpy ? "╭───╮" : "╰───╯", at: x - 2, top + 5, Self.coal)
    picture.draw("●\n\n\n●\n\n●", at: x, top + 8, Self.coal)
    if snowman.hasScarf {
      picture.draw(
        "▒▒▒▒▒▒▒▒▒\n      ▒▒\n      ▒▒\n      ▒▒", at: x - 4, top + 6, Self.red,
        on: Self.red * 0.8)
    }
    if snowman.hasBroom {
      picture.draw(
        "▟█▙" + String(repeating: "\n ┃", count: 12), at: x - 12, top + 3, Self.wood)
    }
    picture.draw("╲\n ╲\n  ╲", at: x - 9, top + 7, Self.wood)
    picture.draw(isWaving ? "│\n│\n│" : "  ╱\n ╱\n╱", at: x + 7, top + 7, Self.wood)
    let (hand, ink) = snowman.hasGloves ? ("▟█▙", Self.red) : ("╲│╱", Self.wood)
    picture.draw(hand, at: x - 12, top + 6, ink)
    picture.draw(hand, at: x + (isWaving ? 6 : 10), top + 6, ink)
  }

  private func drawNose(on picture: inout Picture, _ row: Int) {
    let (nose, ink) = snowman.hasCarrot ? ("◀━", RGB(238, 122, 30)) : (" ●", Self.coal)
    picture.draw(nose, at: x - 1, row, ink)
  }

  /// Draws the hat down to `row`, the first of his head.
  private func drawHat(on picture: inout Picture, _ row: Int) {
    func wool(_ band: String, _ ink: RGB, on fill: RGB) {
      picture.draw("●", at: x, row - 2, RGB(repeating: 255))
      picture.draw("▟███████▙", at: x - 4, row - 1, ink)
      picture.draw(band, at: x - 5, row, ink, on: fill)
    }
    switch snowman.hat {
    case .blue: wool("▓▓▓▓▓▓▓▓▓▓▓", RGB(66, 110, 214), on: RGB(40, 72, 160))
    case .crown:
      picture.draw("▲ ▲ ▲ ▲\n███████", at: x - 3, row - 1, RGB(236, 186, 60))
      picture.draw("● ● ●", at: x - 2, row, Self.red, on: RGB(236, 186, 60))
    case .none: break
    case .red: wool("███████████", Self.red, on: Self.red)
    case .striped: wool("█▒█▒█▒█▒█▒█", Self.red, on: RGB(repeating: 240))
    case .top:
      let felt = weather.isDusk ? RGB(104, 108, 140) : Self.coal
      picture.draw("  ▄▄▄▄▄▄▄\n\n▀▀▀▀▀▀▀▀▀▀▀", at: x - 5, row - 2, felt)
      picture.draw("███████", at: x - 3, row - 1, Self.red)
    }
  }

  /// Draws what is left of him: water, with his hat and his face on it.
  private func drawPuddle(on picture: inout Picture, _ row: Int) {
    let water = RGB(92, 156, 214) * (weather.isDusk ? 0.6 : 1)
    picture.draw(
      "~~~~~~~~~~~~~~~~~~~~~~~", at: x - 11, row, RGB(214, 234, 250), on: water)
    picture.draw("●  ●", at: x - 6, row, Self.coal)
    drawNose(on: &picture, row)
    if snowman.hasScarf { picture.draw("▒▒▒▒", at: x + 3, row, Self.red) }
    drawHat(on: &picture, row - 1)
  }
}

/// Cells to draw on, in front of a sky.
private struct Picture {
  /// What stands for a mark in ASCII.
  private static let ascii = Dictionary(
    uniqueKeysWithValues: zip(
      "▁▗▖▝▘▟▙▜▛▐▌▄▀█▓▒▲●◀━┃│╲╱·╰╯╭╮─", "_..''/\\\\/||_=#%:^o<=||\\/.\\//\\-"))

  private var cells: [[(mark: Character, ink: RGB, fill: RGB)]]

  init(size: TerminalSize, top: RGB, bottom: RGB) {
    cells = (0..<size.rows).map { row in
      let sky = top.mix(bottom, Double(row) / Double(size.rows))
      return Array(repeating: (" ", sky, sky), count: size.columns)
    }
  }

  /// Draws `art` with its first mark at `column` and `row`. Its spaces leave what is there,
  /// but those of an outline take the color `inside`.
  mutating func draw(
    _ art: String, at column: Int, _ row: Int, _ ink: RGB, on fill: RGB? = nil,
    inside: RGB? = nil
  ) {
    for (row, line) in zip(
      row..., art.split(separator: "\n", omittingEmptySubsequences: false))
    where cells.indices.contains(row) {
      for (column, mark) in zip(column..., line).drop(while: { $0.1 == " " })
      where cells[row].indices.contains(column) && (mark != " " || inside != nil) {
        let fill = mark == " " ? inside : fill
        cells[row][column] = (mark, ink, fill ?? cells[row][column].fill)
      }
    }
  }

  func spans(_ row: Int) -> [TextSpan] {
    cells[row].map { cell in
      var span = TextSpan(
        String(cell.mark), ascii: String(Self.ascii[cell.mark] ?? cell.mark))
      span.style = Style(foreground: cell.ink.color, background: cell.fill.color)
      return span
    }
  }
}
