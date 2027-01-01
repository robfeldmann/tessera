@_spi(Kinds) import TesseraWidgets

/// The three harbors the `image` and `split` demos show.
package enum Harbor: String {
  case fennick
  case gullQuay
  case oldMole

  /// The harbors in the order the list shows them.
  package static let listed = [Self.gullQuay, .oldMole, .fennick]

  /// The pictures by name, drawn the first time they are asked for.
  package static let pictures: [String: Picture] = Dictionary(
    uniqueKeysWithValues: listed.compactMap { harbor in
      Picture(width: Canvas.width, height: Canvas.height, rgba: harbor.painted().rgba)
        .map { (harbor.rawValue, $0) }
    })

  package var name: String {
    switch self {
    case .gullQuay: "Gull Quay"
    case .oldMole: "Old Mole"
    case .fennick: "Fennick"
    }
  }

  /// What sets the picture apart in the list.
  package var moment: String {
    switch self {
    case .gullQuay: "high tide"
    case .oldMole: "at dusk"
    case .fennick: "fog"
    }
  }

  /// The line under the picture.
  var caption: String {
    switch self {
    case .gullQuay: "Gull Quay at high tide"
    case .oldMole: "The old mole at dusk"
    case .fennick: "Fennick in the fog"
    }
  }

  /// What the picture shows, in words, for where it cannot be drawn.
  package var description: String {
    switch self {
    case .gullQuay: "Lit houses and lamps on the quay, a red boat, a thin moon"
    case .oldMole: "The sun sets beside a striped lighthouse at the mole's end"
    case .fennick: "One lamp on a wooden pier, and a boat lost in gray fog"
    }
  }

  private func painted() -> Canvas {
    var canvas = Canvas()
    switch self {
    case .gullQuay: canvas.paintGullQuay()
    case .oldMole: canvas.paintOldMole()
    case .fennick: canvas.paintFennick()
    }
    return canvas
  }
}

/// A color by its red, green and blue.
private struct Paint {
  var red: Double
  var green: Double
  var blue: Double

  init(_ red: Double, _ green: Double, _ blue: Double) {
    self.red = red
    self.green = green
    self.blue = blue
  }

  func mixed(with other: Self, by share: Double) -> Self {
    Self(
      red + (other.red - red) * share, green + (other.green - green) * share,
      blue + (other.blue - blue) * share)
  }
}

/// 320 by 160 opaque pixels to paint on, the far things first.
///
/// Shapes are a few pixels thick at least, so that they are still there in half blocks,
/// where one pixel stands for several of these.
private struct Canvas {
  static let width = 320
  static let height = 160

  var rgba = [UInt8](repeating: 255, count: width * height * 4)

  /// Paints the pixel with `paint`, letting `1 - opacity` of what is there show.
  private mutating func dab(_ x: Int, _ y: Int, _ paint: Paint, _ opacity: Double) {
    guard x >= 0, x < Self.width, y >= 0, y < Self.height, opacity > 0 else {
      return
    }
    let start = (y * Self.width + x) * 4
    let share = min(opacity, 1)
    for (offset, value) in [paint.red, paint.green, paint.blue].enumerated() {
      let under = Double(rgba[start + offset])
      rgba[start + offset] = UInt8(under + (value - under) * share)
    }
  }

  /// Fills the rows of `rows`, shading through `paints` from the first row to the last.
  private mutating func sweep(rows: Range<Int>, _ paints: [Paint]) {
    for y in rows {
      let at = Double(y - rows.lowerBound) / Double(max(rows.count - 1, 1))
      let step = at * Double(paints.count - 1)
      let index = min(Int(step), paints.count - 2)
      let paint = paints[index].mixed(with: paints[index + 1], by: step - Double(index))
      for x in 0..<Self.width {
        dab(x, y, paint, 1)
      }
    }
  }

  private mutating func box(
    _ columns: Range<Int>, _ rows: Range<Int>, _ paint: Paint, opacity: Double = 1
  ) {
    for y in rows {
      for x in columns {
        dab(x, y, paint, opacity)
      }
    }
  }

  /// A shape whose width goes evenly from `top` at its first row to `bottom` at its last,
  /// each row in the middle of `center`.
  private mutating func taper(
    center: Int, _ rows: Range<Int>, top: Int, bottom: Int, _ paint: Paint,
    opacity: Double = 1
  ) {
    for y in rows {
      let at = Double(y - rows.lowerBound) / Double(max(rows.count - 1, 1))
      let width = Int(Double(top) + Double(bottom - top) * at)
      box(
        center - width / 2..<center + (width + 1) / 2, y..<y + 1, paint, opacity: opacity)
    }
  }

  /// An ellipse, solid in the middle and fading over the outer `soft` share of its radius.
  private mutating func oval(
    _ centerX: Int, _ centerY: Int, _ radiusX: Int, _ radiusY: Int, _ paint: Paint,
    opacity: Double = 1, soft: Double = 0
  ) {
    for y in centerY - radiusY...centerY + radiusY {
      for x in centerX - radiusX...centerX + radiusX {
        let across = Double(x - centerX) / Double(radiusX)
        let down = Double(y - centerY) / Double(radiusY)
        let reach = (across * across + down * down).squareRoot()
        guard reach <= 1 else {
          continue
        }
        let fade = soft > 0 ? min((1 - reach) / soft, 1) : 1
        dab(x, y, paint, opacity * fade)
      }
    }
  }

  /// The part of a disc outside a disc a little smaller, centered at `shadow`.
  private mutating func crescent(
    _ centerX: Int, _ centerY: Int, radius: Int, shadow: (x: Int, y: Int), _ paint: Paint
  ) {
    for y in centerY - radius...centerY + radius {
      for x in centerX - radius...centerX + radius {
        let lit = (x - centerX) * (x - centerX) + (y - centerY) * (y - centerY)
        let dark = (x - shadow.x) * (x - shadow.x) + (y - shadow.y) * (y - shadow.y)
        if lit <= radius * radius, dark > (radius - 2) * (radius - 2) {
          dab(x, y, paint, 1)
        }
      }
    }
  }

  /// A sail against a mast: nothing wide at the first row and `width` at the last, to the
  /// right of `mast`, or to its left for a negative `width`.
  private mutating func sail(mast: Int, _ rows: Range<Int>, width: Int, _ paint: Paint) {
    for y in rows {
      let reach = width * (y - rows.lowerBound + 1) / rows.count
      box(min(mast, mast + reach)..<max(mast, mast + reach), y..<y + 1, paint)
    }
  }

  /// A light's reflection: short strokes under it that sway and thin out downwards.
  private mutating func glint(
    _ center: Int, _ rows: Range<Int>, width: Int, _ paint: Paint, opacity: Double = 0.85
  ) {
    for (index, y) in stride(from: rows.lowerBound, to: rows.upperBound, by: 7)
      .enumerated()
    {
      let at = Double(y - rows.lowerBound) / Double(rows.count)
      let sway = [0, 3, -1, -4, 2][index % 5]
      let left = center - width / 2 + sway
      box(left..<left + width, y..<y + 3, paint, opacity: opacity * (1 - at * 0.7))
    }
  }

  private mutating func stars(_ places: [(x: Int, y: Int)]) {
    for place in places {
      oval(place.x, place.y, 3, 3, Paint(232, 236, 255), soft: 0.6)
    }
  }

  // MARK: - Gull Quay

  mutating func paintGullQuay() {
    sweep(rows: 0..<100, [Paint(7, 10, 34), Paint(20, 34, 78), Paint(52, 76, 128)])
    stars([
      (18, 14), (52, 30), (96, 10), (128, 38), (160, 16), (190, 46), (214, 12), (300, 58),
      (76, 46), (236, 62), (146, 66),
    ])

    // The moon: a disc, less the part a second disc covers.
    oval(266, 34, 44, 44, Paint(150, 170, 220), opacity: 0.3, soft: 1)
    crescent(266, 34, radius: 23, shadow: (x: 254, y: 26), Paint(252, 242, 200))

    // The headland across the water.
    oval(262, 106, 100, 24, Paint(16, 24, 52))
    oval(196, 108, 50, 15, Paint(16, 24, 52))
    sweep(rows: 100..<160, [Paint(34, 66, 112), Paint(16, 36, 72), Paint(6, 14, 36)])

    // Houses on the quay, each with its roof and lit windows.
    let glass = Paint(255, 206, 92)
    let houses: [(x: Int, width: Int, top: Int, wall: Paint)] = [
      (6, 40, 62, Paint(112, 62, 80)), (48, 34, 76, Paint(52, 90, 104)),
      (84, 46, 56, Paint(84, 76, 112)),
    ]
    for house in houses {
      box(house.x..<house.x + house.width, house.top..<104, house.wall)
      taper(
        center: house.x + house.width / 2, house.top - 18..<house.top, top: 4,
        bottom: house.width + 8, Paint(34, 22, 36))
      for row in stride(from: house.top + 7, to: 90, by: 18) {
        for column in stride(
          from: house.x + 6, through: house.x + house.width - 16, by: 18)
        {
          box(column..<column + 10, row..<row + 11, glass)
        }
      }
    }

    // The quay wall, with the tide near its edge.
    box(0..<172, 104..<122, Paint(70, 76, 92))
    box(0..<172, 104..<109, Paint(138, 142, 154))
    for x in stride(from: 20, to: 172, by: 30) {
      box(x..<x + 3, 109..<122, Paint(44, 50, 68))
    }
    glint(150, 124..<160, width: 18, Paint(255, 188, 88))
    glint(26, 126..<160, width: 14, Paint(255, 196, 92), opacity: 0.55)
    glint(108, 126..<160, width: 16, Paint(255, 196, 92), opacity: 0.55)

    // The lamp at the end of the quay.
    oval(150, 74, 28, 28, Paint(255, 196, 92), opacity: 0.6, soft: 1)
    box(148..<153, 74..<106, Paint(10, 12, 24))
    oval(150, 72, 7, 7, Paint(255, 238, 172))

    // The moon on the water.
    glint(294, 110..<160, width: 22, Paint(214, 220, 232), opacity: 0.55)

    // A red boat tied up, under sail.
    box(228..<232, 50..<124, Paint(214, 206, 196))
    sail(mast: 232, 56..<114, width: 38, Paint(240, 232, 214))
    sail(mast: 228, 68..<112, width: -28, Paint(196, 192, 200))
    taper(center: 228, 122..<142, top: 100, bottom: 64, Paint(208, 58, 54))
    box(178..<278, 118..<123, Paint(244, 228, 204))
    glint(228, 144..<160, width: 48, Paint(160, 48, 58), opacity: 0.65)
  }

  // MARK: - Old Mole

  mutating func paintOldMole() {
    let horizon = 102
    sweep(
      rows: 0..<horizon,
      [
        Paint(34, 28, 82), Paint(104, 54, 118), Paint(214, 88, 100), Paint(248, 148, 84),
        Paint(255, 196, 108),
      ])
    stars([(30, 12), (70, 24), (150, 9), (300, 18)])

    oval(84, horizon, 70, 58, Paint(255, 176, 92), opacity: 0.55, soft: 1)
    oval(84, horizon - 2, 30, 30, Paint(255, 232, 150))

    // Long low clouds.
    let cloud = Paint(92, 40, 92)
    oval(52, 44, 54, 6, cloud, opacity: 0.85, soft: 0.5)
    oval(104, 54, 42, 5, cloud, opacity: 0.8, soft: 0.5)
    oval(240, 30, 62, 7, cloud, opacity: 0.75, soft: 0.5)
    oval(130, 76, 36, 4, cloud, opacity: 0.55, soft: 0.5)

    sweep(
      rows: horizon..<160, [Paint(186, 90, 104), Paint(80, 44, 92), Paint(18, 16, 46)])

    // The sun on the water, broader the nearer it is.
    for (index, y) in stride(from: horizon + 3, to: 160, by: 8).enumerated() {
      let reach = 22 + index * 5
      let sway = [0, 5, -4, 3, -6, 2, -3, 4][index % 8]
      box(
        84 - reach + sway..<84 + reach + sway, y..<y + 3, Paint(255, 204, 120),
        opacity: 0.9 - Double(index) * 0.09)
    }

    // The mole, running in from the right, with its stones.
    let stone = Paint(36, 24, 50)
    box(176..<320, horizon - 6..<horizon + 20, stone)
    taper(center: 182, horizon - 6..<horizon + 20, top: 12, bottom: 36, stone)
    box(176..<320, horizon - 6..<horizon - 2, Paint(150, 82, 96))
    for x in stride(from: 196, to: 320, by: 26) {
      box(x..<x + 4, horizon + 2..<horizon + 14, Paint(70, 44, 72))
    }

    // The lighthouse at its end: white, with two red bands.
    let white = Paint(244, 222, 214)
    let red = Paint(186, 52, 64)
    oval(214, 34, 40, 28, Paint(255, 232, 150), opacity: 0.55, soft: 1)
    taper(center: 214, 44..<horizon - 6, top: 22, bottom: 36, white)
    taper(center: 214, 54..<66, top: 24, bottom: 28, red)
    taper(center: 214, 78..<87, top: 31, bottom: 33, red)
    box(198..<231, 41..<45, Paint(36, 24, 50))
    box(206..<223, 29..<41, Paint(255, 236, 160))
    box(213..<216, 29..<41, Paint(92, 60, 72))
    taper(center: 214, 17..<29, top: 4, bottom: 28, red)
    glint(214, horizon + 24..<160, width: 20, Paint(214, 160, 172), opacity: 0.55)

    // Gulls going home.
    for gull in [(x: 140, y: 36), (x: 166, y: 24), (x: 266, y: 62)] {
      for step in 0..<9 {
        let rise = step / 2
        box(gull.x - step..<gull.x - step + 2, gull.y - rise..<gull.y - rise + 3, stone)
        box(gull.x + step..<gull.x + step + 2, gull.y - rise..<gull.y - rise + 3, stone)
      }
    }
  }

  // MARK: - Fennick

  mutating func paintFennick() {
    sweep(rows: 0..<96, [Paint(54, 68, 84), Paint(104, 122, 134), Paint(158, 172, 174)])
    sweep(rows: 96..<160, [Paint(140, 156, 160), Paint(78, 98, 110), Paint(30, 44, 58)])

    // The far shore and its lighthouse, nearly gone.
    let far = Paint(84, 102, 116)
    oval(250, 96, 92, 16, far, opacity: 0.55, soft: 0.3)
    taper(center: 276, 48..<90, top: 10, bottom: 18, far, opacity: 0.6)
    oval(276, 46, 22, 16, Paint(236, 232, 208), opacity: 0.5, soft: 1)

    // A boat out in it.
    let hull = Paint(62, 76, 90)
    taper(center: 208, 108..<120, top: 62, bottom: 40, hull, opacity: 0.85)
    box(206..<209, 66..<108, hull, opacity: 0.75)
    taper(center: 195, 72..<104, top: 2, bottom: 22, hull, opacity: 0.55)
    glint(208, 123..<152, width: 30, hull, opacity: 0.5)

    // Fog lying in bands.
    let fog = Paint(198, 208, 208)
    oval(210, 98, 150, 13, fog, opacity: 0.7, soft: 0.8)
    oval(110, 68, 130, 14, fog, opacity: 0.45, soft: 0.9)
    oval(280, 126, 110, 10, fog, opacity: 0.4, soft: 0.9)

    // The pier, near enough to stay dark.
    let wood = Paint(28, 34, 42)
    for x in [14, 46, 78, 110] {
      box(x..<x + 10, 112..<150, wood)
      glint(x + 5, 152..<160, width: 8, wood, opacity: 0.6)
    }
    box(0..<126, 108..<118, wood)
    box(0..<126, 108..<111, Paint(92, 98, 102))

    // Its one lamp.
    let glow = Paint(255, 206, 122)
    oval(108, 54, 52, 48, glow, opacity: 0.75, soft: 1)
    box(106..<111, 54..<108, wood)
    box(100..<117, 46..<49, wood)
    oval(108, 55, 7, 7, Paint(255, 244, 196))
    glint(108, 123..<160, width: 16, glow, opacity: 0.75)
  }
}
