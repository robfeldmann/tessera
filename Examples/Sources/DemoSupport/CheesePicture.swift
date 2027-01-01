import Tessera

extension Cheese {
  /// A picture of this cheese, twenty pixels wide and twelve high.
  var picture: Picture { CheesePicture.all[kind.pictureIndex] }
}

extension CheeseKind {
  /// The color of what is inside this kind of cheese.
  var color: Color { .hex(CheesePicture.palette(self)["p"] ?? 0) }

  fileprivate var pictureIndex: Int { Self.allCases.firstIndex(of: self) ?? 0 }
}

/// The pictures of the cheeses, drawn in code: one for each kind.
///
/// `t` is the lit top, `p` the paste, `d` its shade, `r` the rind, `R` its shade, and `v` a
/// vein or a hole.
private enum CheesePicture {
  static let all = CheeseKind.allCases.map { draw(shape($0), palette($0)) }

  /// A slice cut from a wheel, its point to the left.
  private static let wedge = [
    "            tttttt",
    "          tttttttttt",
    "      ttttttttttttrr",
    "    ttttttttttttttrr",
    "ttttttttttttttttrrrr",
    "ttttttttttttttttrrrr",
    "pppppppppppppppprrRR",
    "pppppppppppppppprrRR",
    "pppppppppppppppprrRR",
    "ddppppppppppppppRRRR",
    "ddddddppppppppppRR",
    "ddddddddddddddddRR",
  ]
  private static let veined = [
    "            tttttt",
    "          tttvvttttt",
    "      ttvvttttttttrr",
    "    ttttvvttttttttrr",
    "ttttttttttttvvttrrrr",
    "ttvvttttttttttttrrrr",
    "ppvvppppvvpppppprrRR",
    "ppppppppvvppppvvrrRR",
    "ppppvvppppppppvvrrRR",
    "ddppvvppppvvppppRRRR",
    "ddddddvvppvvppppRR",
    "ddddddvvddddddddRR",
  ]
  private static let holed = [
    "            tttttt",
    "          tttttttttt",
    "      ttttvvttttttrr",
    "    ttttttvvttttttrr",
    "ttttttttttttttttrrrr",
    "ttttttttttttttttrrrr",
    "ppppppppppvvpppprrRR",
    "ppppvvppppvvpppprrRR",
    "ppppvvpppppppppprrRR",
    "ddppppppvvppppvvRRRR",
    "ddddddppvvppppvvRR",
    "ddddddddddddddddRR",
  ]
  /// A small round one with a slice taken out.
  private static let round = [
    "      rrrrrrrr",
    "    rrrrrrrrrrrr",
    "  rrrrrrrrrrrrrrrr",
    "  rrrrrrrrrrrrrrrr",
    "rrrrrrrrrrttrrrrrrrr",
    "RRrrrrrrttttttrrrrrr",
    "RRRRRRRRttttttttttrr",
    "RRRRRRRRppppppppppRR",
    "RRRRRRRRppppppppppRR",
    "RRRRRRRRppppppppddRR",
    "  RRRRRRppppppdd",
    "    RRRRppdddd",
  ]
  /// A ball of pulled curd tied at the neck.
  private static let ball = [
    "        rrrr",
    "        rrrr",
    "      tttttttt",
    "    tttttttttttt",
    "  tttttttttttttttt",
    "  ttttttttttttpppp",
    "  ttttttttpppppppp",
    "  ttttpppppppppppp",
    "  ppppppppppppdddd",
    "  ppppppppppdddddd",
    "    ppppdddddddd",
    "      dddddddd",
  ]
  /// A bowl with a spoonful of curd over its rim.
  private static let bowl = [
    "        tttttt",
    "      tttttttttt",
    "    tttttttttttttt",
    "    ttttttttpppppp",
    "rrrrrrrrrrrrrrrrrrrr",
    "rrrrrrrrrrrrrrrrrrrr",
    "  rrvvrrvvrrvvrrRR",
    "  rrvvrrvvrrvvrrRR",
    "  rrrrrrrrrrrrRRRR",
    "    rrrrrrrrRRRR",
    "      RRRRRRRR",
    "      RRRRRRRR",
  ]

  static func palette(_ kind: CheeseKind) -> [Character: UInt32] {
    switch kind {
    case .fresh:
      ["t": 0xFFFDF5, "p": 0xE9E4D4, "r": 0x4F86B8, "R": 0x38658F, "v": 0xF5F2E8]
    case .bloomy:
      ["t": 0xFBE9AE, "p": 0xF3D27A, "d": 0xD9B257, "r": 0xF4F0E4, "R": 0xCFC8B6]
    case .washed:
      ["t": 0xFCE3A2, "p": 0xF6CC78, "d": 0xDDA850, "r": 0xE58A3C, "R": 0xB9622A]
    case .stretched:
      ["t": 0xFFFBEE, "p": 0xEFE3BF, "d": 0xCDBB8A, "r": 0xB98B4E, "R": 0x9A6F3A]
    case .blue:
      [
        "t": 0xFBF6E3, "p": 0xEFE6C6, "d": 0xD3C79F, "r": 0xB08D5B, "R": 0x8A6B42,
        "v": 0x3E6C93,
      ]
    case .semihard:
      [
        "t": 0xFFE08A, "p": 0xF9C846, "d": 0xDDA52C, "r": 0xD9822B, "R": 0xAE601A,
        "v": 0xC48A1D,
      ]
    case .hard:
      ["t": 0xF8D589, "p": 0xE9B44C, "d": 0xC78F31, "r": 0x9C5F2B, "R": 0x74431C]
    }
  }

  private static func shape(_ kind: CheeseKind) -> [String] {
    switch kind {
    case .fresh: bowl
    case .bloomy, .washed: round
    case .stretched: ball
    case .blue: veined
    case .semihard: holed
    case .hard: wedge
    }
  }

  /// `rows` in the colors of `palette`; a space is clear.
  private static func draw(_ rows: [String], _ palette: [Character: UInt32]) -> Picture {
    let (width, height) = (20, 12)
    var rgba = [UInt8](repeating: 0, count: width * height * 4)
    for (row, line) in rows.enumerated() {
      for (column, mark) in line.enumerated() {
        guard let color = palette[mark] else { continue }
        let at = (row * width + column) * 4
        rgba[at] = UInt8(color >> 16 & 0xFF)
        rgba[at + 1] = UInt8(color >> 8 & 0xFF)
        rgba[at + 2] = UInt8(color & 0xFF)
        rgba[at + 3] = 255
      }
    }
    guard let picture = Picture(width: width, height: height, rgba: rgba) else {
      preconditionFailure("a cheese is \(width) by \(height) pixels")
    }
    return picture
  }
}

extension Color {
  fileprivate static func hex(_ value: UInt32) -> Self {
    .rgb(UInt8(value >> 16 & 0xFF), UInt8(value >> 8 & 0xFF), UInt8(value & 0xFF))
  }
}
