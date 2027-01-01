import Tessera

/// The picture of a place, drawn to fill the cells it is given, two dots to a cell.
///
/// Without color the walls stay blank and the things in front of them are shades of gray.
struct PlacePicture: Equatable, View {
  let place: Place
  let size: TerminalSize
  let isNight: Bool
  let hasCat: Bool

  var body: some View {
    var canvas = Canvas(size: size, isNight: isNight)
    canvas.draw(place)
    if hasCat { canvas.drawCat(in: place) }
    return VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(0..<size.rows), id: \.self) { row in
        Text(canvas.spans(row))
      }
    }
  }

  /// The cells of a label's middle, for a door of `place`.
  static func position(of door: Place.Door, in place: Place, size: TerminalSize)
    -> TerminalPosition
  {
    let canvas = Canvas(size: size, isNight: false)
    let brush = canvas.brush(door.across, in: place)
    return TerminalPosition(
      // Labels side by side stay apart in a picture too small for them.
      column: Int((brush.x + door.aside * max(brush.unit, 0.6)).rounded()),
      row: Int((brush.floor - door.up * brush.unit) / 2))
  }
}

/// Where a thing is drawn: its foot, and how many dots a unit is.
private struct Brush {
  var x: Double
  var floor: Double
  var unit: Double
}

/// Dots to draw on, two in each cell.
///
/// The things are measured in units from the middle of their foot, up and to the right.
private struct Canvas {
  private struct Dot: Equatable {
    var color = RGB()
    /// Whether it is a wall or a sky, which only a terminal with color shows.
    var isBack = true
  }

  private let columns: Int
  private let rows: Int
  private let isNight: Bool
  private var dots: [Dot]
  private var pen = Brush(x: 0, floor: 0, unit: 1)

  /// The rows of dots over the floor.
  private var floor: Double { (Double(rows) * 0.84).rounded() }

  init(size: TerminalSize, isNight: Bool) {
    columns = max(size.columns, 0)
    rows = max(size.rows, 0) * 2
    self.isNight = isNight
    dots = Array(repeating: Dot(), count: columns * rows)
  }

  private static func span(_ top: Dot, _ bottom: Dot, _ count: Int) -> TextSpan {
    var (mark, ascii) = (" ", " ")
    var (ink, paper) = (top.color, bottom.color)
    if top == bottom, !top.isBack {
      // In true color the mark is as good as the color behind it.
      let shades = [("░", ":"), ("▒", "+"), ("▓", "%"), ("█", "#")]
      (mark, ascii) = shades[min(Int(top.color.brightness / 64), 3)]
      ink *= 1.02
    } else if top != bottom, !(top.isBack && bottom.isBack) {
      if bottom.isBack || !top.isBack && top.color.brightness >= bottom.color.brightness {
        (mark, ascii) = ("▀", "\"")
      } else {
        (mark, ascii) = ("▄", "_")
        (ink, paper) = (paper, ink)
      }
    } else {
      paper = top.color
    }
    var span = TextSpan(
      String(repeating: mark, count: count), ascii: String(repeating: ascii, count: count)
    )
    span.style = Style(foreground: ink.color, background: paper.color)
    return span
  }

  func brush(_ across: Double, in place: Place) -> Brush {
    // A house stands alone, so it can be larger than one of the things in a room.
    let span = [Place.house, .dollhouse, .bottle, .hat].contains(place) ? 50.0 : 66
    return Brush(
      x: Double(columns) * across, floor: floor,
      unit: min(Double(rows) / 34, Double(columns) / span))
  }

  /// One row of cells. Cells alike are one span.
  func spans(_ row: Int) -> [TextSpan] {
    var spans: [TextSpan] = []
    var last: [Dot] = []
    var count = 0
    for column in 0..<columns {
      let cell = [
        dots[row * 2 * columns + column], dots[(row * 2 + 1) * columns + column],
      ]
      if cell != last, count > 0 {
        spans.append(Self.span(last[0], last[1], count))
        count = 0
      }
      last = cell
      count += 1
    }
    if count > 0 { spans.append(Self.span(last[0], last[1], count)) }
    return spans
  }

  // MARK: Shapes

  private func shaded(_ hex: Int, isLit: Bool) -> RGB {
    let color = RGB(hex: hex)
    return isNight && !isLit ? color.vivid(0.7) * RGB(0.42, 0.46, 0.7) : color
  }

  private mutating func fill(
    _ columns: Range<Int>, _ rows: Range<Int>, _ hex: Int, isLit: Bool,
    isBack: Bool = false,
    where holds: (Double, Double) -> Bool = { _, _ in true }
  ) {
    let dot = Dot(color: shaded(hex, isLit: isLit), isBack: isBack)
    for row in rows.clamped(to: 0..<self.rows) {
      for column in columns.clamped(to: 0..<self.columns)
      where holds(Double(column) + 0.5, Double(row) + 0.5) {
        dots[row * self.columns + column] = dot
      }
    }
  }

  /// A block with its foot `up` over the floor, at least one dot large.
  private mutating func block(
    _ x: Double, _ up: Double, _ width: Double, _ height: Double, _ hex: Int,
    isLit: Bool = false
  ) {
    let left = Int((pen.x + (x - width / 2) * pen.unit).rounded())
    let bottom = Int((pen.floor - up * pen.unit).rounded())
    fill(
      left..<left + max(Int((width * pen.unit).rounded()), 1),
      bottom - max(Int((height * pen.unit).rounded()), 1)..<bottom, hex, isLit: isLit)
  }

  private mutating func oval(
    _ x: Double, _ up: Double, _ width: Double, _ height: Double, _ hex: Int,
    isLit: Bool = false
  ) {
    let (centerX, centerY) = (pen.x + x * pen.unit, pen.floor - up * pen.unit)
    let (acrossRadius, upRadius) = (
      max(width * pen.unit / 2, 0.6), max(height * pen.unit / 2, 0.6)
    )
    fill(0..<columns, 0..<rows, hex, isLit: isLit) { column, row in
      let (x, y) = ((column - centerX) / acrossRadius, (row - centerY) / upRadius)
      return x * x + y * y <= 1
    }
  }

  /// A shape with straight sides that bulges nowhere inward.
  private mutating func shape(
    _ corners: [(Double, Double)], _ hex: Int, isLit: Bool = false
  ) {
    let points = corners.map { (pen.x + $0 * pen.unit, pen.floor - $1 * pen.unit) }
    fill(0..<columns, 0..<rows, hex, isLit: isLit) { column, row in
      var (hasLeft, hasRight) = (false, false)
      for (index, start) in points.enumerated() {
        let end = points[(index + 1) % points.count]
        let side =
          (end.0 - start.0) * (row - start.1) - (end.1 - start.1) * (column - start.0)
        if side > 0 { hasLeft = true }
        if side < 0 { hasRight = true }
      }
      return !(hasLeft && hasRight)
    }
  }

  // MARK: Places

  /// A wall with stripes of a second color, over a floor.
  private mutating func room(_ wall: Int, _ stripe: Int, floor board: Int) {
    let floor = Int(floor)
    fill(0..<columns, 0..<floor, wall, isLit: false, isBack: true)
    fill(0..<columns, 0..<floor, stripe, isLit: false, isBack: true) { column, _ in
      Int(column) % 8 < 4
    }
    fill(0..<columns, floor..<rows, board, isLit: false, isBack: true)
    fill(0..<columns, floor..<floor + 1, 0xE9DDC5, isLit: false)
  }

  mutating func draw(_ place: Place) {
    pen = brush(0.5, in: place)
    switch place {
    case .house: drawGarden()
    case .dollhouse:
      room(0x51392A, 0x4B3425, floor: 0x6E4B30)
      drawHouse()
    case .attic: drawAttic()
    case .library: drawLibrary()
    case .kitchen: drawKitchen()
    case .trunk: drawTrunk()
    case .hat: drawHat()
    case .bottle: drawSea()
    case .cabin: drawCabin()
    case .parlor: drawParlor()
    case .tin: drawTin()
    }
  }

  private mutating func drawGarden() {
    let floor = Int(floor)
    fill(0..<columns, 0..<floor, 0x5FB4DC, isLit: false, isBack: true)
    fill(0..<columns, floor..<rows, 0x3FAE33, isLit: false, isBack: true)
    fill(0..<columns, floor..<floor + 1, 0x5CC24A, isLit: false)
    let middle = pen
    for (across, width) in [(0.1, 14.0), (0.9, 11)] {
      pen.x = Double(columns) * across
      if isNight {
        if across > 0.5 { oval(0, 25, 6, 6, 0xF7EFC4, isLit: true) }
      } else {
        oval(0, 25, width, 3, 0xFFFFFF)
        oval(1, 26.5, width / 2, 4, 0xFFFFFF)
      }
      // Trees only where the house leaves them room.
      if abs(pen.x - middle.x) > 32 * middle.unit {
        block(0, 0, 2, 8, 0x7A5230)
        oval(0, 12, 12, 13, 0x3F8147)
        oval(-1.5, 14, 6, 6, 0x5A9E55)
      }
    }
    pen = middle
    drawHouse()
  }

  /// A house without its front: a roof over the attic, and two rooms side by side.
  private mutating func drawHouse() {
    block(13, 18, 3.5, 10, 0x9C4A3A)
    shape([(-25, 14), (0, 28.5), (25, 14)], 0xB5493C)
    shape([(-19, 15), (0, 25.5), (19, 15)], 0x9A7350)
    oval(0, 21, 4, 4, 0xFFE9A6, isLit: true)
    block(0, 14, 46, 1.4, 0xF3E6CC)
    block(0, 0, 44, 14, 0xF3E6CC)
    block(-10.6, 1, 19.6, 12, 0x1F4F42)
    block(10.6, 1, 19.6, 12, 0xF0C56E)
    // The library's books, and the kitchen's stove, table and lamp.
    block(-15, 1, 7, 10, 0x6E4527)
    for shelf in [2.0, 5, 8] {
      for (index, color) in [0xD9573F, 0xE8B84A, 0x5FA8C9, 0xE9DDC5].enumerated() {
        block(-17.2 + Double(index) * 1.5, shelf, 1.5, 2, color)
      }
    }
    oval(-5.5, 9, 3, 3, 0xFFE9A6, isLit: true)
    block(16, 1, 6, 6, 0x4C5663)
    block(16, 2.5, 3, 2, 0xF08A3C, isLit: true)
    block(16, 7, 2.5, 2, 0xD9573F)
    block(6, 5, 8, 1, 0x8A5A34)
    block(6, 1, 1, 4, 0x8A5A34)
    oval(6, 10, 3, 2.5, 0xFFF3C4, isLit: true)
  }

  private mutating func drawAttic() {
    room(0x51392A, 0x4B3425, floor: 0x6E4B30)
    // The roof comes down on both sides.
    let (width, height) = (Double(columns), floor * 0.75)
    let run = width * 0.26
    fill(0..<columns, 0..<Int(height), 0x2E1F16, isLit: false, isBack: true) { x, y in
      min(x, width - x) < run * (1 - y / height)
    }
    pen = brush(0.55, in: .attic)
    oval(0, 24, 8, 8, 0xE9DDC5)
    oval(0, 24, 6, 6, isNight ? 0x24345E : 0x5FB4DC, isLit: true)
    block(0, 20.5, 1, 7, 0xE9DDC5)
    block(0, 23.5, 7, 1, 0xE9DDC5)
    pen = brush(0.32, in: .attic)
    block(0, 0, 28, 3, 0x6E4527)
    pen.floor -= 3 * pen.unit
    pen.unit *= 0.56
    drawHouse()
    pen = brush(0.77, in: .attic)
    block(0, 0, 18, 8, 0x8E3B2E)
    oval(0, 8, 18, 7, 0xA94A38)
    block(-6, 0, 1.4, 11, 0xE0B04A)
    block(6, 0, 1.4, 11, 0xE0B04A)
    block(0, 6.5, 3, 2.5, 0xE0B04A)
  }

  private mutating func drawLibrary() {
    room(0x1F4F42, 0x1B473B, floor: 0x6B4226)
    pen = brush(0.19, in: .library)
    block(0, 0, 20, 27, 0x6E4527)
    let colors = [0xD9573F, 0xE8B84A, 0x5FA8C9, 0xE9DDC5, 0x8D6BB0, 0x7FB069]
    for shelf in 0..<4 {
      let up = 1.5 + Double(shelf) * 6.3
      block(0, up, 17, 5, 0x3E2716)
      for book in 0..<8 {
        block(
          -7.3 + Double(book) * 2.1, up, 2.1,
          3 + Double((book * 7 + shelf * 3) % 3) * 0.8,
          colors[(book * 5 + shelf) % 6])
      }
    }
    pen = brush(0.53, in: .library)
    block(0, 8, 20, 1.4, 0x9A6236)
    block(-8, 0, 1.4, 8, 0x9A6236)
    block(8, 0, 1.4, 8, 0x9A6236)
    drawBottle(up: 9.4)
    pen = brush(0.86, in: .library)
    // A lamp that is on day and night.
    block(0, 15, 1, 6, 0xC9A24B)
    shape([(-4, 20), (-2, 26), (2, 26), (4, 20)], 0xE8B84A)
    oval(0, 19.5, 3, 3, 0xFFF3C4, isLit: true)
    drawHole()
  }

  /// A bottle on its side, with a ship in it.
  private mutating func drawBottle(up: Double) {
    block(8, up + 2.4, 5, 3, 0xA8D5D8)
    block(11, up + 2.4, 2, 3, 0xB98A54)
    oval(0, up + 4, 15, 8, 0xBFE5E6)
    oval(0, up + 2, 11, 3, 0x2360B8)
    block(0, up + 2.6, 6, 1.4, 0x7A3E22)
    shape([(-2.5, up + 4), (0, up + 7.5), (0, up + 4)], 0xFFFFFF)
    shape([(0.5, up + 4), (0.5, up + 7), (2.6, up + 4)], 0xF3E6CC)
  }

  private mutating func drawHole() {
    oval(0, 4, 10.4, 11.4, 0xC98B4B)
    block(0, 0, 10.4, 4, 0xC98B4B)
    oval(0, 4, 8, 9, 0x17110D)
    block(0, 0, 8, 4, 0x17110D)
  }

  private mutating func drawKitchen() {
    room(0xF0C56E, 0xECBE62, floor: 0xA9573F)
    pen = brush(0.19, in: .kitchen)
    block(0, 0, 18, 13, 0x4C5663)
    block(0, 2, 12, 7, 0x2C333C)
    block(0, 2.5, 9, 4, 0xF08A3C, isLit: true)
    block(0, 13, 20, 1.4, 0x7B8794)
    oval(-2, 17.5, 9, 7, 0xD9573F)
    block(3.5, 17, 3, 1.6, 0xD9573F)
    block(-2, 21, 2, 1.5, 0x2C333C)
    oval(5, 22, 3, 2, 0xFFFFFF)
    oval(7, 25.5, 4, 2.6, 0xFFFFFF)
    pen = brush(0.56, in: .kitchen)
    block(0, 12, 20, 1.4, 0x8A5A34)
    block(-7, 13.4, 3.4, 5, 0x7FB069)
    block(7, 13.4, 3.4, 4, 0xD9573F)
    block(0, 13.4, 9, 5, 0x3E7CB1)
    block(0, 18, 9.6, 1.4, 0xE8B84A)
    block(0, 15, 9, 1, 0xF3E6CC)
    pen = brush(0.86, in: .kitchen)
    block(0, 13, 12, 13, 0xFFFFFF)
    block(0, 14, 10, 11, isNight ? 0x24345E : 0x5FB4DC, isLit: true)
    block(0, 13, 1, 13, 0xFFFFFF)
    block(0, 19, 11, 1, 0xFFFFFF)
    drawHole()
  }

  private mutating func drawTrunk() {
    room(0x7A2E35, 0x6E2830, floor: 0x4A1D22)
    pen = brush(0.17, in: .trunk)
    for (index, color) in [0x3D5A80, 0xC98B4B, 0x5E7F52].enumerated() {
      block(0, Double(index) * 4, 17 - Double(index), 4, color)
      block(4, Double(index) * 4 + 1.4, 1, 1, 0xF3E6CC)
    }
    pen = brush(0.5, in: .trunk)
    drawTopHat()
    pen = brush(0.83, in: .trunk)
    // A pair of moths over a scarf with holes.
    block(0, 0, 15, 5, 0xD8B25C)
    for x in [-4.0, 1, 5] { oval(x, 2.6, 1.6, 1.6, 0x4A1D22) }
    for (x, up) in [(-3.0, 13.0), (4, 20)] {
      oval(x - 1.7, up, 3.4, 3.4, 0xE9DDC5)
      oval(x + 1.7, up, 3.4, 3.4, 0xE9DDC5)
      block(x, up - 1.6, 1, 3.4, 0x8A6748)
    }
  }

  private mutating func drawTopHat() {
    oval(0, 2, 24, 4, 0x2A2A38)
    block(0, 2, 15, 17, 0x34344A)
    block(0, 4, 15, 3.4, 0xC23B4B)
    oval(0, 19, 15, 3.6, 0x15151E)
  }

  /// What is seen from the bottom of a hat: its lining, and who lives there.
  private mutating func drawHat() {
    room(0x2B2440, 0x322A4B, floor: 0x1D182D)
    block(-5, 17, 3.6, 10, 0xF4F1EC)
    block(5, 17, 3.6, 10, 0xF4F1EC)
    block(-5, 18, 1.4, 7, 0xF0A8B4)
    block(5, 18, 1.4, 7, 0xF0A8B4)
    oval(0, 3, 22, 12, 0xF4F1EC)
    oval(0, 13, 17, 13, 0xFFFFFF)
    oval(-4, 14.5, 2.2, 2.8, 0x1B1B22)
    oval(4, 14.5, 2.2, 2.8, 0x1B1B22)
    oval(0, 11.5, 2.4, 1.8, 0xF0A8B4)
    block(-0.7, 7.6, 1.3, 2, 0xE9DDC5)
    block(0.8, 7.6, 1.3, 2, 0xE9DDC5)
    // The carrot.
    shape([(9, 1), (17, 4), (17, 1)], 0xF08A3C)
    block(18, 1.6, 2, 2, 0x7FB069)
  }

  /// Inside the bottle: a ship at sea, the glass around it, and the cork.
  private mutating func drawSea() {
    let floor = Int(floor)
    fill(0..<columns, 0..<rows, 0x5FB4DC, isLit: false, isBack: true)
    fill(0..<columns, floor - 1..<rows, 0x2360B8, isLit: false)
    fill(0..<columns, floor - 2..<floor - 1, 0x2360B8, isLit: false) { x, _ in
      Int(x) % 9 < 5
    }
    block(-9, 5, 1, 24, 0x6E4527)
    block(6, 5, 1, 25, 0x6E4527)
    block(-9, 19, 12, 7, 0xFFFFFF)
    block(-9, 9, 15, 9, 0xF3E6CC)
    block(6, 20, 12, 7, 0xFFFFFF)
    block(6, 9, 15, 10, 0xF3E6CC)
    block(9, 29, 5, 2, 0xD9573F)
    shape([(-23, 9), (-19, 0), (17, 0), (23, 9)], 0x96432A)
    block(0, 6, 40, 1, 0xE8B84A)
    fill(0..<columns, floor - 1..<floor, 0x8FD0EE, isLit: false) { x, _ in
      Int(x) % 9 > 3
    }
    let (width, height, cork) = (Double(columns), Double(rows), 4 * pen.unit)
    // A streak of light on the glass, and the cork at the end of the neck.
    fill(0..<columns, 1..<2, 0xFFFFFF, isLit: false) { x, _ in
      x > width * 0.06 && x < width * 0.3
    }
    fill(0..<columns, 0..<rows, 0xB98A54, isLit: false) { x, y in
      x > width - cork && y > height * 0.25 && y < height * 0.75
    }
  }

  private mutating func drawCabin() {
    room(0x5A3820, 0x53331C, floor: 0x7A4E2C)
    pen = brush(0.24, in: .cabin)
    oval(0, 17, 17, 17, 0xE0B04A)
    oval(0, 17, 13, 13, isNight ? 0x24345E : 0x5FB4DC, isLit: true)
    block(0, 12.4, 10, 3, 0x2360B8, isLit: true)
    block(0, 0, 20, 4, 0xC23B4B)
    block(-8, 4, 5, 2.4, 0xFFFFFF)
    pen = brush(0.62, in: .cabin)
    block(0, 8, 24, 1.4, 0x9A6236)
    block(-10, 0, 1.6, 8, 0x9A6236)
    block(10, 0, 1.6, 8, 0x9A6236)
    drawBottle(up: 9.4)
    pen = brush(0.9, in: .cabin)
    block(0, 24, 0.8, 8, 0xE0B04A)
    block(0, 16, 6, 8, 0xE0B04A)
    block(0, 17, 4, 6, 0xFFDC7A, isLit: true)
  }

  /// A mouse in a chair by the light of a birthday candle.
  private mutating func drawParlor() {
    room(0x4F3726, 0x483222, floor: 0x6E4B30)
    pen = brush(0.2, in: .parlor)
    block(0, 0, 10, 2, 0xD9573F)
    block(0, 2, 7, 6, 0x5FA8C9)
    block(0, 8, 10, 2, 0xD9573F)
    block(0, 10, 2, 8, 0xF4F1EC)
    block(0, 12, 2, 1.4, 0xE86A92)
    block(0, 15, 2, 1.4, 0xE86A92)
    oval(0, 20.5, 2.6, 4.5, 0xFFDC7A, isLit: true)
    pen = brush(0.5, in: .parlor)
    block(0, 2, 18, 15, 0x2F9E3A)
    oval(-9, 7, 5, 9, 0x45BF45)
    oval(9, 7, 5, 9, 0x45BF45)
    block(0, 1, 20, 4, 0x45BF45)
    oval(0, 8, 9, 10, 0x9AA1AC)
    oval(-4, 18, 5.6, 5.6, 0x9AA1AC)
    oval(4, 18, 5.6, 5.6, 0x9AA1AC)
    oval(-4, 18, 3, 3, 0xF0A8B4)
    oval(4, 18, 3, 3, 0xF0A8B4)
    oval(0, 14, 8, 7.4, 0xB4BAC4)
    oval(-1.9, 14.8, 1.2, 1.4, 0x1B1B22)
    oval(1.9, 14.8, 1.2, 1.4, 0x1B1B22)
    oval(0, 12.4, 1.6, 1.4, 0xE86A92)
    pen = brush(0.83, in: .parlor)
    block(0, 10, 13, 15, 0xF4F1EC)
    block(0, 11.4, 10, 12, 0xC23B4B)
    oval(0, 18.5, 4.5, 5, 0xF3D2B0)
    block(0, 12, 7, 4, 0xF3D2B0)
    block(0, 20.6, 4.5, 1.4, 0xE8B84A)
  }

  private mutating func drawTin() {
    room(0x8FA3B5, 0x869AAC, floor: 0x64788B)
    let spools = [(0.14, 0xD9573F), (0.4, 0x3E7CB1), (0.62, 0x7FB069)]
    for (across, color) in spools {
      pen = brush(across, in: .tin)
      block(0, 0, 13, 3, 0xD9B27C)
      block(0, 3, 9, 12, color)
      block(0, 5, 9, 1, 0xF3E6CC)
      block(0, 11, 9, 1, 0xF3E6CC)
      block(0, 15, 13, 3, 0xD9B27C)
    }
    pen = brush(0.86, in: .tin)
    // A pincushion made to look like a tomato, as they are.
    for (x, color) in [(-4.0, 0xFFFFFF), (0, 0xE8B84A), (4, 0x5FA8C9)] {
      block(x, 9, 0.8, 8, 0xE9DDC5)
      oval(x, 17, 2.4, 2.4, color)
    }
    oval(0, 5, 16, 11, 0xC23B4B)
    block(0, 9, 6, 1.4, 0x3F8147)
    pen = brush(0.27, in: .tin)
    oval(0, 1.5, 4, 4, 0xF3E6CC)
    pen = brush(0.51, in: .tin)
    oval(0, 1.5, 4, 4, 0xE86A92)
  }

  /// The cat, asleep wherever it is found, and light enough to be seen at night.
  mutating func drawCat(in place: Place) {
    let across =
      switch place {
      case .hat: 0.16
      case .kitchen: 0.38
      case .cabin: 0.4
      case .tin: 0.5
      default: 0.7
      }
    pen = brush(across, in: place)
    oval(0, 3.4, 15, 7.4, 0xE58A3C, isLit: true)
    block(1, 5, 1.2, 2.2, 0xB8622A, isLit: true)
    block(4, 4.6, 1.2, 2.2, 0xB8622A, isLit: true)
    oval(6.5, 1.4, 7, 2.6, 0xC9712F, isLit: true)
    shape([(-9, 7), (-8, 11), (-6, 8)], 0xE58A3C, isLit: true)
    shape([(-5, 8), (-3, 11), (-2, 7)], 0xE58A3C, isLit: true)
    oval(-5.5, 5, 8, 7, 0xF09C4E, isLit: true)
    block(-7.4, 5, 2, 0.8, 0x3E2716, isLit: true)
    block(-3.6, 5, 2, 0.8, 0x3E2716, isLit: true)
    oval(-5.5, 3.6, 1.4, 1.2, 0xF0A8B4, isLit: true)
  }
}
