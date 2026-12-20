/// An axis-aligned rectangle, in hundredths of an SVG unit.
struct CellRect: Equatable {
  var minX: Int
  var minY: Int
  var maxX: Int
  var maxY: Int

  /// The rectangle moved right by `dx` and down by `dy`.
  func offset(dx: Int, dy: Int) -> Self {
    Self(minX: minX + dx, minY: minY + dy, maxX: maxX + dx, maxY: maxY + dy)
  }
}

/// How a glyph that fills its cell is drawn on the cell grid.
///
/// A viewer's font draws a box-drawing line, a block, or a cap with its own advance, line
/// height, and glyph box, so a picture that leaves them to the font has borders that miss
/// each other and half blocks that stop short of the fill beside them. Geometry computed
/// from the cell's edges meets the next cell's exactly, whatever font the viewer has.
///
/// The shapes cover Box Drawing (U+2500 to U+257F), Block Elements (U+2580 to U+259F), and
/// the eight Powerline separators (U+E0B0 to U+E0B7). Coordinates are in hundredths of a
/// unit from the cell's top-left corner.
enum CellGeometry {
  /// What draws one glyph.
  struct Drawing: Equatable {
    /// A rectangle and how much of the foreground it takes, in percent: 100 for solid ink,
    /// less for a shade, which is the foreground mixed into the background.
    struct Ink: Equatable {
      var rect: CellRect
      var coverage: Int
    }

    var inks: [Ink] = []
    var curves: [Curve] = []
  }

  /// A shape with no edges to line up, drawn with anti-aliasing.
  enum Curve: Equatable {
    /// A rounded corner of a light line, named for the two arms it joins: `.downRight` is `╭`.
    case arc(Corner)
    /// A diagonal from one corner of the cell to the opposite one; `rising` runs from the
    /// bottom left to the top right.
    case diagonal(rising: Bool)
    /// A solid Powerline separator, whose flat side is on the cell's edge.
    case separator(Separator)
    /// The outline of a Powerline separator.
    case separatorOutline(Separator)
  }

  enum Corner: Equatable {
    case downLeft, downRight, upLeft, upRight
  }

  enum Separator: Equatable {
    case roundLeft, roundRight, triangleLeft, triangleRight
  }

  /// The cell's width in hundredths of a unit.
  static let width = ScreenSVG.cellWidth * 100

  /// The cell's height in hundredths of a unit.
  static let height = ScreenSVG.cellHeight * 100

  /// The thickness of a light stroke.
  static let lightThickness = 100

  /// The thickness of a heavy stroke.
  static let heavyThickness = 200

  /// The distance from the centre line to each stroke of a double line.
  static let doubleOffset = 150

  /// What each quadrant glyph (U+2596 to U+259F) fills: upper left, upper right, lower
  /// left, lower right.
  private static let quadrants: [[Bool]] = [
    [false, false, true, false], [false, false, false, true],
    [true, false, false, false], [true, false, true, true],
    [true, false, false, true], [true, true, true, false],
    [true, true, false, true], [false, true, false, false],
    [false, true, true, false], [false, true, true, true],
  ]

  /// The weight of each arm of every glyph from U+2500, as four digits for the left,
  /// right, up, and down arms: 0 for none, 1 light, 2 heavy, 3 double. A dashed line is
  /// `h` or `v`, the number of dashes, and `l` or `h` for the weight. `a` is a rounded
  /// corner and `d` a diagonal.
  private static let boxTable: [String] = [
    "1100", "2200", "0011", "0022", "h3l", "h3h", "v3l", "v3h",
    "h4l", "h4h", "v4l", "v4h", "0101", "0201", "0102", "0202",
    "1001", "2001", "1002", "2002", "0110", "0210", "0120", "0220",
    "1010", "2010", "1020", "2020", "0111", "0211", "0121", "0112",
    "0122", "0221", "0212", "0222", "1011", "2011", "1021", "1012",
    "1022", "2021", "2012", "2022", "1101", "2101", "1201", "2201",
    "1102", "2102", "1202", "2202", "1110", "2110", "1210", "2210",
    "1120", "2120", "1220", "2220", "1111", "2111", "1211", "2211",
    "1121", "1112", "1122", "2121", "1221", "2112", "1212", "2221",
    "2212", "2122", "1222", "2222", "h2l", "h2h", "v2l", "v2h",
    "3300", "0033", "0301", "0103", "0303", "3001", "1003", "3003",
    "0310", "0130", "0330", "3010", "1030", "3030", "0311", "0133",
    "0333", "3011", "1033", "3033", "3301", "1103", "3303", "3310",
    "1130", "3330", "3311", "1133", "3333", "a0", "a1", "a2",
    "a3", "d/", "d\\", "dx", "1000", "0010", "0100", "0001",
    "2000", "0020", "0200", "0002", "1200", "0012", "2100", "0021",
  ]

  /// The drawing of `scalar`, or `nil` when the font draws it.
  static func drawing(of scalar: Unicode.Scalar) -> Drawing? {
    switch scalar.value {
    case 0x2500...0x257F:
      boxDrawing(Int(scalar.value) - 0x2500)
    case 0x2580...0x259F:
      block(Int(scalar.value) - 0x2580)
    case 0xE0B0...0xE0B7:
      separator(Int(scalar.value) - 0xE0B0)
    default:
      nil
    }
  }

  /// A drawing of one solid rectangle.
  private static func solid(
    _ minX: Int, _ minY: Int, _ maxX: Int, _ maxY: Int, coverage: Int = 100
  ) -> Drawing {
    Drawing(
      inks: [
        Drawing.Ink(
          rect: CellRect(minX: minX, minY: minY, maxX: maxX, maxY: maxY),
          coverage: coverage)
      ])
  }

  // MARK: Block Elements

  private static func block(_ offset: Int) -> Drawing {
    // An eighth of the cell's width is 125 hundredths and of its height 250.
    switch offset {
    case 0:
      return solid(0, 0, width, height / 2)
    case 1...8:
      return solid(0, height / 8 * (8 - offset), width, height)
    case 9...15:
      return solid(0, 0, width / 8 * (16 - offset), height)
    case 16:
      return solid(width / 2, 0, width, height)
    case 17...19:
      return solid(0, 0, width, height, coverage: (offset - 16) * 25)
    case 20:
      return solid(0, 0, width, height / 8)
    case 21:
      return solid(width / 8 * 7, 0, width, height)
    default:
      var drawing = Drawing()
      for (index, filled) in quadrants[offset - 22].enumerated() where filled {
        let column = index % 2
        let row = index / 2
        drawing.inks +=
          solid(
            column * width / 2, row * height / 2, (column + 1) * width / 2,
            (row + 1) * height / 2
          ).inks
      }
      return drawing
    }
  }

  // MARK: Box Drawing

  private static func boxDrawing(_ offset: Int) -> Drawing {
    let entry = Array(boxTable[offset])
    switch entry[0] {
    case "h", "v":
      return dashes(
        horizontal: entry[0] == "h", count: entry[1].wholeNumberValue ?? 1,
        thickness: entry[2] == "l" ? lightThickness : heavyThickness)
    case "a":
      let corners: [Corner] = [.downRight, .downLeft, .upLeft, .upRight]
      return Drawing(curves: [.arc(corners[entry[1].wholeNumberValue ?? 0])])
    case "d":
      switch entry[1] {
      case "/": return Drawing(curves: [.diagonal(rising: true)])
      case "\\": return Drawing(curves: [.diagonal(rising: false)])
      default:
        return Drawing(curves: [.diagonal(rising: true), .diagonal(rising: false)])
      }
    default:
      let weights = entry.map { $0.wholeNumberValue ?? 0 }
      return lines(left: weights[0], right: weights[1], up: weights[2], down: weights[3])
    }
  }

  /// The strokes of an arm of weight `weight`: each one's offset from the centre line and
  /// its thickness.
  private static func strokes(_ weight: Int) -> [(offset: Int, thickness: Int)] {
    switch weight {
    case 1: [(0, lightThickness)]
    case 2: [(0, heavyThickness)]
    case 3: [(-doubleOffset, lightThickness), (doubleOffset, lightThickness)]
    default: []
    }
  }

  /// The strokes of one arm, in the frame where the arm runs along the x axis away from
  /// the cell's centre: `before` is the crossing arm on the negative y side, `after` the
  /// one on the positive side, and `opposite` the arm that continues this one through the
  /// centre. A stroke runs from the cell's edge at `length` to where it meets the strokes
  /// of a crossing arm, or to the centre when nothing crosses it. On the inside of a corner
  /// it stops at the crossing stroke's near edge, on the outside it reaches the crossing
  /// arm's far edge, and a double crossing arm breaks a stroke that would otherwise run
  /// through it.
  ///
  /// - Returns: `(minX, maxX, minY, maxY)` of each stroke, relative to the centre.
  private static func arm(
    weight: Int, opposite: Int, before: Int, after: Int, length: Int
  ) -> [(Int, Int, Int, Int)] {
    // The x of a crossing arm's strokes at the edge nearer to this arm's end and at the
    // edge farther from it.
    func near(_ weight: Int) -> Int {
      strokes(weight).map { $0.offset - $0.thickness / 2 }.max() ?? 0
    }
    func far(_ weight: Int) -> Int {
      strokes(weight).map { $0.offset - $0.thickness / 2 }.min() ?? 0
    }
    return strokes(weight).map { stroke in
      let start: Int
      if opposite > 0 {
        if stroke.offset < 0 && before == 3 {
          start = near(before)
        } else if stroke.offset > 0 && after == 3 {
          start = near(after)
        } else {
          start = 0
        }
      } else if stroke.offset < 0 {
        start = before > 0 ? near(before) : after > 0 ? far(after) : 0
      } else if stroke.offset > 0 {
        start = after > 0 ? near(after) : before > 0 ? far(before) : 0
      } else if before > 0 && after > 0 {
        start = max(near(before), near(after))
      } else if before > 0 {
        start = far(before)
      } else if after > 0 {
        start = far(after)
      } else {
        start = 0
      }
      return (
        start, length, stroke.offset - stroke.thickness / 2,
        stroke.offset + stroke.thickness / 2
      )
    }
  }

  private static func lines(left: Int, right: Int, up: Int, down: Int) -> Drawing {
    let centerX = width / 2
    let centerY = height / 2
    var drawing = Drawing()
    // Horizontal arms: the crossing arm on the negative side is up.
    for (weight, opposite, sign) in [(right, left, 1), (left, right, -1)] where weight > 0
    {
      let length = sign > 0 ? width - centerX : centerX
      for (low, high, minOffset, maxOffset) in arm(
        weight: weight, opposite: opposite, before: up, after: down, length: length)
      {
        drawing.inks.append(
          Drawing.Ink(
            rect: CellRect(
              minX: sign > 0 ? centerX + low : centerX - high,
              minY: centerY + minOffset,
              maxX: sign > 0 ? centerX + high : centerX - low,
              maxY: centerY + maxOffset),
            coverage: 100))
      }
    }
    // Vertical arms: the crossing arm on the negative side is left.
    for (weight, opposite, sign) in [(down, up, 1), (up, down, -1)] where weight > 0 {
      let length = sign > 0 ? height - centerY : centerY
      for (low, high, minOffset, maxOffset) in arm(
        weight: weight, opposite: opposite, before: left, after: right, length: length)
      {
        drawing.inks.append(
          Drawing.Ink(
            rect: CellRect(
              minX: centerX + minOffset,
              minY: sign > 0 ? centerY + low : centerY - high,
              maxX: centerX + maxOffset,
              maxY: sign > 0 ? centerY + high : centerY - low),
            coverage: 100))
      }
    }
    return drawing
  }

  /// A line of `count` dashes across the cell, each in the middle half of its share of the
  /// cell, so the dashes of neighbouring cells are evenly spaced.
  static func dashes(horizontal: Bool, count: Int, thickness: Int) -> Drawing {
    let length = horizontal ? width : height
    let center = (horizontal ? height : width) / 2
    var drawing = Drawing()
    for index in 0..<count {
      let start = length * (4 * index + 1) / (4 * count)
      let end = length * (4 * index + 3) / (4 * count)
      drawing.inks +=
        (horizontal
        ? solid(start, center - thickness / 2, end, center + thickness / 2)
        : solid(center - thickness / 2, start, center + thickness / 2, end)).inks
    }
    return drawing
  }

  // MARK: Powerline separators

  private static func separator(_ offset: Int) -> Drawing {
    // The even ones are solid and each odd one is the outline of the even one before it.
    let shapes: [Separator] = [.triangleRight, .triangleLeft, .roundRight, .roundLeft]
    let shape = shapes[offset / 2]
    return Drawing(curves: [
      offset.isMultiple(of: 2) ? .separator(shape) : .separatorOutline(shape)
    ])
  }
}
