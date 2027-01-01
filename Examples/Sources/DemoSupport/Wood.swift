import Tessera

/// The picture and the words a program prints, with the escape codes that color them.
///
/// Every mark is ASCII, so the wood is still one where there is no color and no other
/// character: a view of printed text cannot ask which characters the terminal draws.
struct Wood {
  private struct Cell {
    var mark: Character = " "
    var ink = RGB(255, 255, 255)
    var paper: RGB
  }

  private static let red = RGB(214, 40, 46)

  private let size: TerminalSize
  private var cells: [[Cell]] = []

  private var printed: String {
    cells.map { row in
      row.map { cell in
        "\u{1B}[38;2;\(Self.code(cell.ink));48;2;\(Self.code(cell.paper))m\(cell.mark)"
      }.joined() + "\u{1B}[0m\n"
    }.joined()
  }

  private init(size: TerminalSize) {
    self.size = size
    let ground = size.rows - max(size.rows / 5, 2)
    cells = (0..<size.rows).map { row in
      let depth = Double(min(row * 7 / max(ground, 1), 6)) / 6
      let sky = RGB(20, 26, 96) * (1 - depth) + RGB(214, 92, 92) * depth
      let grass = RGB(30, 78, 48) * (row == ground ? 1.15 : 0.9)
      return Array(
        repeating: Cell(paper: row < ground ? sky : grass), count: size.columns)
    }
  }

  /// The wood at dusk, one line for each row and none longer than `size`.
  static func picture(_ size: TerminalSize) -> String {
    var wood = Self(size: size)
    wood.paint()
    return wood.printed
  }

  private static func code(_ color: RGB) -> String {
    (0..<3).map { String(Int(min(max(color[$0], 0), 255))) }.joined(separator: ";")
  }

  // MARK: Painting

  private mutating func paint() {
    let (columns, rows) = (size.columns, size.rows)
    let ground = rows - max(rows / 5, 2)
    for index in 1..<columns / 4 {
      let column = (index * index * 31 + index * 17) % columns
      let row = (index * index * 7 + index * 5) % max(ground / 2, 1)
      draw(
        [index.isMultiple(of: 4) ? "*" : index % 4 == 1 ? "+" : "."], at: column, row,
        RGB(236, 226, 200))
    }
    let isWide = columns >= 36
    // A low sky has the moon right at its top, clear of the trees.
    let isLow = ground < 6
    let moon = isWide ? columns * (columns < 60 ? 23 : 22) / 40 : columns - 9
    for (row, line) in [" .--. ", "(  o )", " '--' "].enumerated() {
      draw(
        [line], at: moon, isLow ? row : row + 1, RGB(206, 180, 120), RGB(252, 236, 184),
        trims: row != 1)
    }
    // The far trees are low and nearly as blue as the sky.
    for column in 0..<columns {
      let height = isLow ? 1 : 1 + (column * 7 + column / 3) % 3 / 2
      for row in ground - height..<ground {
        put("^", at: column, row, RGB(74, 62, 102), RGB(58, 46, 84))
      }
    }
    let trees =
      isWide
      ? columns < 60
        ? [(0.06, 0.9), (0.22, 0.5), (0.97, 1.0)]
        : [(0.03, 0.95), (0.15, 0.7), (0.4, 0.62), (0.52, 0.5), (0.95, 1.0)]
      : [(0.06, 0.62), (0.3, 0.4), (0.92, 0.74)]
    for (index, (place, height)) in trees.enumerated() {
      fir(
        at: Int(place * Double(columns)), base: ground + index % 2,
        height: min(max(Int(height * Double(ground)), 3), 18))
    }
    if isWide { cottage(at: columns * 7 / 10, base: ground) }
    for column in 0..<columns {
      let bend = Double(column) / Double(columns)
      let row = rows - 1 - Int(bend * 1.9)
      put(
        column.isMultiple(of: 3) ? "." : " ", at: column, row, RGB(150, 116, 78),
        RGB(196, 160, 112))
    }
    girl(at: isWide ? columns * 11 / 40 : columns * 2 / 5, base: rows - 1)
    wolf(at: isWide ? columns * 9 / 20 : columns * 3 / 4 - 2, base: ground)
  }

  /// A fir of three rows to a tier, lighter at the tips of a tier and to the left.
  private mutating func fir(at column: Int, base: Int, height: Int) {
    put("|", at: column - 1, base, RGB(92, 44, 38), RGB(64, 42, 34))
    put("|", at: column, base, RGB(92, 44, 38), RGB(64, 42, 34))
    for row in 0..<height {
      let half = row % 3 + row / 3 + 1
      let light = 0.75 + 0.5 * Double(row % 3) / 2
      for place in -half..<half {
        let edge: Character? = place == -half ? "/" : place == half - 1 ? "\\" : nil
        let mark: Character = edge ?? ((place + row * 2).isMultiple(of: 4) ? "'" : " ")
        let side = place < -half / 2 ? 1.2 : place < half / 2 ? 1 : 0.8
        let green = RGB(14, 104, 62) * light * side
        put(mark, at: column + place, base - height + row, RGB(96, 176, 116), green)
      }
    }
  }

  private mutating func cottage(at column: Int, base: Int) {
    let (roof, wall) = (RGB(140, 62, 48), RGB(206, 172, 124))
    let line = RGB(92, 44, 38)
    draw(["  ~", " ~", "  _"], at: column + 9, base - 7, RGB(236, 226, 200))
    draw(["|_|"], at: column + 9, base - 5, line, RGB(128, 84, 74))
    draw([" /=======\\ "], at: column + 1, base - 4, line, roof, trims: true)
    draw(["/=========\\"], at: column + 1, base - 3, line, roof)
    draw(["|         |", "|         |"], at: column + 1, base - 2, line, wall)
    draw(["[+]"], at: column + 3, base - 2, RGB(150, 84, 30), RGB(255, 216, 104))
    draw([".-.", "| |"], at: column + 8, base - 2, line, RGB(112, 66, 48))
  }

  /// Little Red Riding Hood with her basket.
  private mutating func girl(at column: Int, base: Int) {
    draw(["/\\"], at: column + 1, base - 2, RGB(255, 170, 160), Self.red)
    draw(["("], at: column, base - 1, RGB(255, 170, 160), Self.red)
    draw(["''"], at: column + 1, base - 1, RGB(70, 40, 36), RGB(250, 208, 176))
    draw([")"], at: column + 3, base - 1, RGB(255, 170, 160), Self.red)
    draw(["/__\\"], at: column, base, RGB(255, 170, 160), Self.red)
    draw(["U"], at: column + 4, base, RGB(255, 226, 150), RGB(128, 84, 44))
  }

  /// All that shows of the wolf at dusk: his ears, and his eyes.
  private mutating func wolf(at column: Int, base: Int) {
    let fur = RGB(34, 32, 48)
    draw(["^"], at: column, base - 2, RGB(224, 224, 236), fur)
    draw(["^"], at: column + 4, base - 2, RGB(224, 224, 236), fur)
    draw(["(o.o)"], at: column, base - 1, RGB(255, 214, 64), fur)
    draw([" \\w/ "], at: column, base, RGB(224, 224, 236), fur)
  }

  /// Draws `lines` from `column` and `row`. Without `paper` only the marks are drawn, over
  /// what is there; with it, so are the blanks, except those at the ends when it `trims`.
  private mutating func draw(
    _ lines: [String], at column: Int, _ row: Int, _ ink: RGB, _ paper: RGB? = nil,
    trims: Bool = false
  ) {
    for (down, line) in lines.enumerated() {
      for (across, mark) in line.enumerated() {
        let isEnd = across == 0 || across == line.count - 1
        if mark == " ", paper == nil || trims && isEnd { continue }
        put(mark, at: column + across, row + down, ink, paper)
      }
    }
  }

  private mutating func put(
    _ mark: Character, at column: Int, _ row: Int, _ ink: RGB, _ paper: RGB?
  ) {
    guard cells.indices.contains(row), cells[row].indices.contains(column) else {
      return
    }
    var cell = Cell(paper: paper ?? cells[row][column].paper)
    if mark != " " { (cell.mark, cell.ink) = (mark, ink) }
    cells[row][column] = cell
  }
}

/// What the program of the tale prints when it runs, a piece at each beat.
enum TaleRun {
  static let pace = Duration.milliseconds(300)
  private static let red = 31

  /// The pieces, for a terminal of `size` whose last column may hold a scroll mark. Several write over the line before them.
  static func pieces(_ size: TerminalSize) -> [String] {
    let columns = min(size.columns - 1, 119)
    let rows = min(max(size.rows - 8, 6), 16)
    let picture = Wood.picture(TerminalSize(columns: columns, rows: rows))
    let isWide = columns >= 60
    var pieces = [
      "\u{1B}[2m$\u{1B}[0m \u{1B}[1mswift run RidingHood\u{1B}[0m\n" + picture
    ]
    pieces.append(
      line("09:00", red, "Red", isWide ? "sets out with cake and wine" : "sets out"))
    pieces.append(
      line("09:10", 90, "Wolf", isWide ? "wishes her a good morning" : "says hello"))
    let flowers = isWide ? 18 : 10
    for picked in 0...6 {
      let done = flowers * picked / 6
      let bar =
        "\u{1B}[32m" + String(repeating: "*", count: done) + "\u{1B}[2m"
        + String(repeating: ".", count: flowers - done) + "\u{1B}[0m"
      pieces.append(line("09:15", red, "Red", "picks flowers \(bar)", isOver: picked > 0))
    }
    pieces[pieces.count - 1] += "\n"
    for (index, part) in ["ears", "eyes", "hands", "mouth"].enumerated() {
      let words = "\u{1B}[33;1mwarning:\u{1B}[0m what big \u{1B}[1;4m\(part)\u{1B}[0m!"
      pieces.append(line("09:40", red, "Red", words, isOver: index > 0))
    }
    pieces[pieces.count - 1] += "\n"
    pieces.append(
      line(
        "09:41", 90, "Wolf",
        "\u{1B}[41;97;1m error: \u{1B}[0m \(isWide ? "2 guests" : "2") swallowed"))
    let address = "https://www.gutenberg.org/ebooks/52521"
    pieces.append(
      line(
        "10:00", 36, "Huntsman", isWide ? "hears snoring and looks in" : "hears snoring"))
    pieces.append(
      "\u{1B}[32;1mDone:\u{1B}[0m 2 rescued, 0 eaten. "
        + "\u{1B}]8;;\(address)\u{1B}\\\u{1B}[4mThe book\u{1B}[0m\u{1B}]8;;\u{1B}\\")
    return pieces
  }

  /// A line of the log. One that is written over again ends without a line break.
  private static func line(
    _ time: String, _ color: Int, _ name: String, _ words: String, isOver: Bool = false
  ) -> String {
    let isRewritten = words.contains("picks") || words.contains("what big")
    let padded = name + String(repeating: " ", count: 9 - name.count)
    return (isOver ? "\r\u{1B}[K" : "")
      + "\u{1B}[2m\(time)\u{1B}[0m \u{1B}[\(color);1m\(padded)\u{1B}[0m\(words)"
      + (isRewritten ? "" : "\n")
  }
}
