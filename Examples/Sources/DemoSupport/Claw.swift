import Tessera

/// A toy of the claw machine, and what happens when the claw closes on it.
struct Toy: Identifiable {
  /// How a toy takes the claw. After the first try every toy can be caught.
  enum Grip { case easy, slips, sticks }

  let name: String
  let kind: String
  let note: String
  let grip: Grip
  /// What the claw says when it comes up without the toy.
  var excuse = ""
  let color: RGB
  /// The toy where there is room for it, 13 columns by 6 rows, and where there is little,
  /// 7 by 3.
  let large: ToyShape
  let small: ToyShape
  var isMine = false
  var tries = 0

  var id: String { name }
}

/// A toy as marks: an outline that its color fills, and what is drawn on it.
struct ToyShape {
  var outline: String
  var marks: [(art: String, column: Int, row: Int, ink: RGB)]

  init(_ outline: String, _ marks: [(art: String, column: Int, row: Int, ink: RGB)]) {
    (self.outline, self.marks) = (outline, marks)
  }
}

private let ink = RGB(34, 26, 44)

extension Toy {
  /// The toys in the machine, from left to right.
  static let all = [
    Self(
      name: "Olive", kind: "octopus", note: "Eight arms, all of them for hugging.",
      grip: .easy, color: RGB(255, 104, 74),
      large: ToyShape(
        """
           ▄▄▄▄▄▄▄
          ▐       ▌
          ▐       ▌
          ▝▙     ▟▘
         ▟▘▟▘▐ ▌▝▙▝▙
         ▀ ▀ ▝ ▘ ▀ ▀
        """,
        [("●   ●", 4, 1, ink), ("╰─╯", 5, 2, ink)]),
      small: ToyShape(" ▄▄▄▄▄\n ▐   ▌\n ▞▐ ▌▚", [("● ●", 2, 1, ink)])),
    Self(
      name: "Barnaby", kind: "bear", note: "Full of beans. Forty thousand of them.",
      grip: .slips, excuse: "Barnaby is all beans and slid out",
      color: RGB(206, 150, 62),
      large: ToyShape(
        """
         ▗█▙▄▄▄▄▄▟█▖
          ▐       ▌
          ▐       ▌
         ▗▟       ▙▖
         ▐         ▌
         ▝▀▀▀▀▀▀▀▀▀▘
        """,
        [
          ("●   ●", 4, 1, ink), ("╰●╯", 5, 2, ink), ("▒▒▒▒▒", 4, 4, RGB(240, 206, 160)),
        ]),
      small: ToyShape(" █▄▄▄█\n ▐   ▌\n ▝▀▀▀▘", [("●▾●", 2, 1, ink)])),
    Self(
      name: "Unit 7", kind: "robot", note: "Takes two batteries and no orders.",
      grip: .sticks, excuse: "Unit 7 has hold of the claw", color: RGB(84, 206, 212),
      large: ToyShape(
        """
              ┃
          ▄▄▄▄▄▄▄▄▄
          ▐       ▌
          ▝▀▀▀▀▀▀▀▘
         █ ▐     ▌ █
           ▐▄▌ ▐▄▌
        """,
        [
          ("●", 6, 0, RGB(255, 90, 90)), ("●   ●", 4, 2, RGB(20, 40, 90)),
          ("═══", 5, 4, RGB(20, 40, 90)),
        ]),
      small: ToyShape(" ▄▄┃▄▄\n ▐   ▌\n ▐▄▄▄▌", [("● ●", 2, 1, RGB(20, 40, 90))])),
    Self(
      name: "Quack", kind: "duck", note: "Has seen things in the bath.",
      grip: .easy, color: RGB(255, 212, 76),
      large: ToyShape(
        """
           ▄▄▄▄
          ▐    ▌
          ▝▙  ▟▘   ▄▖
         ▗▟     ▀▀▀ ▌
         ▐          ▌
         ▝▀▀▀▀▀▀▀▀▀▀▘
        """,
        [("●", 4, 1, ink), ("◀━", 0, 1, RGB(255, 146, 50)), ("╰──╯", 5, 4, ink)]),
      small: ToyShape(
        " ▗▄▄▖\n ▐  ▌▄▖\n ▝▀▀▀▀▘", [("◀", 0, 1, RGB(255, 146, 50)), ("●", 2, 1, ink)])),
    Self(
      name: "Boo", kind: "ghost", note: "Afraid of the dark. Bring a lamp.",
      grip: .slips, excuse: "The claw went right through Boo", color: RGB(238, 240, 252),
      large: ToyShape(
        """
           ▄▄▄▄▄▄▄
          ▐       ▌
          ▐       ▌
         ▄▟       ▙▄
          ▐       ▌
          ▀▀▘▝▀▘▝▀▀
        """,
        [("●   ●", 4, 1, ink), ("o", 6, 3, ink)]),
      small: ToyShape("  ▄▄▄\n ▐   ▌\n ▀▘▀▝▀", [("● ●", 2, 1, ink)])),
  ]
}

/// The claw machine, drawn for one moment.
struct ClawMachine: View {
  let toys: [Toy]
  /// Which toy the claw is over.
  let slot: Int
  let size: TerminalSize
  /// How far down the claw is, from 0 to 1.
  var depth = 0.0
  /// Whether the claw holds the toy.
  var isHolding = false
  /// Whether the claw is shut.
  var isShut = false
  /// Which of the lamps are bright.
  var beat = 0

  var body: some View {
    let scene = scene
    VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(0..<size.rows), id: \.self) { Text(scene.spans($0)) }
    }
  }

  private var isLarge: Bool { size.columns >= 75 && size.rows >= 17 }

  private var scene: Scene {
    let (columns, rows) = (size.columns, size.rows)
    var scene = Scene(size: size, top: RGB(24, 14, 60), bottom: RGB(66, 26, 88))
    let sign = rows >= 14 ? 3 : 1
    drawSign(on: &scene, rows: sign)
    let pit = isLarge ? 2 : 1
    for row in (rows - pit)..<rows {
      for column in 1..<(columns - 1) {
        let pick = (column * 7 + row * 3) % 5
        let hue = [
          RGB(255, 120, 140), RGB(120, 200, 240), RGB(255, 214, 110), RGB(150, 220, 150),
          RGB(214, 150, 240),
        ][pick]
        scene.draw("●", at: column, row, hue, on: RGB(50, 20, 66))
      }
    }
    let toyRows = isLarge ? 6 : 3
    let floor = rows - pit - toyRows + (rows >= 10 ? 0 : 1)
    // The claw hangs just under its rail, and closes over the top of a toy.
    let rail = sign
    let rest = rail + (rows >= 12 ? 2 : 1)
    let down = max(floor - (isLarge ? 2 : 1), rest)
    let claw = rest + Int((Double(down - rest) * depth).rounded())
    for (index, toy) in toys.enumerated() where !toy.isMine {
      let isHeld = isHolding && index == slot
      let left = center(index) - (isLarge ? 6 : 3)
      scene.draw(
        isLarge ? toy.large : toy.small, toy.color, at: left,
        isHeld ? claw + (isLarge ? 2 : 1) : floor)
    }
    drawClaw(on: &scene, rail: rail, claw)
    let post = String(repeating: "█\n", count: rows - sign)
    for column in [0, columns - 1] {
      scene.draw(post, at: column, sign, RGB(255, 96, 150))
    }
    return scene
  }

  private func center(_ index: Int) -> Int {
    (index * 2 + 1) * size.columns / (toys.count * 2)
  }

  private func drawSign(on scene: inout Scene, rows: Int) {
    let red = RGB(196, 30, 74)
    for row in 0..<rows {
      scene.draw(String(repeating: "█", count: size.columns), at: 0, row, red, on: red)
      for column in stride(from: 1 + row % 2 * 2, to: size.columns - 1, by: 4) {
        let isBright = (column / 4 + row + beat).isMultiple(of: 2)
        scene.draw(
          "●", at: column, row, isBright ? RGB(255, 236, 150) : RGB(236, 120, 96), on: red
        )
      }
    }
    let title = " ★ LUCKY CLAW ★ "
    scene.draw(
      title, at: (size.columns - title.count) / 2, rows / 2, RGB(255, 250, 230), on: red,
      inside: red, attributes: .bold)
  }

  private func drawClaw(on scene: inout Scene, rail: Int, _ row: Int) {
    let steel = RGB(222, 226, 240)
    let x = center(slot)
    scene.draw(String(repeating: "━", count: size.columns), at: 0, rail, steel * 0.7)
    scene.draw("▟███▙", at: x - 2, rail, steel)
    for row in (rail + 1)..<max(row, rail + 1) { scene.draw("┃", at: x, row, steel) }
    if isLarge {
      scene.draw(
        isShut ? "  ▄▟█▙▄\n ▐▘   ▝▌\n ▝▙   ▟▘" : " ▗▄▟█▙▄▖\n▟▘     ▝▙\n▜▖     ▗▛",
        at: x - 4, row,
        steel)
    } else {
      scene.draw(isShut ? "▗▟█▙▖\n▝▖ ▗▘" : "▗▟█▙▖\n▛   ▜", at: x - 2, row, steel)
    }
  }
}

/// One toy on its own, before a panel in the machine's colors. A small one still in the
/// machine is a secret.
struct ToyPortrait: View {
  let toy: Toy
  let isLarge: Bool

  var body: some View {
    let size = TerminalSize(columns: isLarge ? 15 : 9, rows: isLarge ? 6 : 3)
    let isSecret = !toy.isMine && !isLarge
    let light = isSecret ? 0.5 : 1
    var scene = Scene(
      size: size, top: RGB(36, 20, 78) * light, bottom: RGB(66, 26, 88) * light)
    if isSecret {
      scene.draw("?", at: 4, 1, RGB(214, 150, 240), attributes: .bold)
    } else {
      scene.draw(isLarge ? toy.large : toy.small, toy.color, at: 1, 0)
    }
    return VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(0..<size.rows), id: \.self) { [scene] in Text(scene.spans($0)) }
    }
  }
}

/// Cells to draw on, in front of a wash of color.
private struct Scene {
  private struct Cell {
    var mark: Character
    var ink: RGB
    var fill: RGB
    var attributes: TextAttributes = []
  }

  /// What stands for a mark in ASCII.
  private static let ascii = Dictionary(
    uniqueKeysWithValues: zip(
      "▗▖▝▘▟▙▜▛▐▌▄▀█▒▞▚●◀━═┃╰╯─★▾", "..''/\\\\/||_-#:/\\o<==|\\/_*v"))

  private var cells: [[Cell]]

  init(size: TerminalSize, top: RGB, bottom: RGB) {
    cells = (0..<size.rows).map { row in
      // A few broad bands, as light through colored glass.
      let wash = top.mix(bottom, Double(row * 5 / size.rows) / 4)
      return Array(repeating: Cell(mark: " ", ink: top, fill: wash), count: size.columns)
    }
  }

  /// Draws `art` with its first mark at `column` and `row`. Its spaces leave what is there,
  /// but those between two marks of a line take the color `inside`.
  mutating func draw(
    _ art: String, at column: Int, _ row: Int, _ ink: RGB, on fill: RGB? = nil,
    inside: RGB? = nil, attributes: TextAttributes = []
  ) {
    for (row, line) in zip(
      row..., art.split(separator: "\n", omittingEmptySubsequences: false))
    where cells.indices.contains(row) {
      for (column, mark) in zip(column..., line).drop(while: { $0.1 == " " })
      where cells[row].indices.contains(column) && (mark != " " || inside != nil) {
        let fill = mark == " " ? inside : fill
        cells[row][column] = Cell(
          mark: mark, ink: ink, fill: fill ?? cells[row][column].fill,
          attributes: attributes)
      }
    }
  }

  mutating func draw(_ shape: ToyShape, _ color: RGB, at column: Int, _ row: Int) {
    draw(shape.outline, at: column, row, color, inside: color)
    for mark in shape.marks {
      draw(mark.art, at: column + mark.column, row + mark.row, mark.ink)
    }
  }

  func spans(_ row: Int) -> [TextSpan] {
    cells[row].map { cell in
      var span = TextSpan(
        String(cell.mark), ascii: String(Self.ascii[cell.mark] ?? cell.mark))
      span.style = Style(
        foreground: cell.ink.color, background: cell.fill.color,
        attributes: cell.attributes)
      return span
    }
  }
}
