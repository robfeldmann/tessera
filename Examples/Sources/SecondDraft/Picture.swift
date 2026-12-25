@_spi(Kinds) import TesseraWidgets

/// A picture of 28 by 14 pixels, as `picture.py` paints it from a student's program.
struct Picture: Equatable, Sendable {
  static let width = 28
  static let height = 14

  /// Gull Quay by Noor's first program, which she handed in.
  static let harbour = Self(
    "harbour.png",
    """
    .......................mmm..
    ..sss.......4.5......mmmmmmm
    ..s1s.1.2.3.4.5.............
    ..s1s.1.2.3.4.5.............
    ..sss.......4.5.........mm..
    ..sss.................mmmmmm
    ..sss.......................
    ..sss.......................
    sssssswww..wwwwww..wwwwww..w
    ssssssswwwww..wwwwww..wwwwww
    sssssss..wwwwww..wwwwww..www
    sssssssssw..wwwwww..wwwwww..
    sssssssssswww..wwwwww..wwwww
    sssssssssswwwwww..wwwwww..ww
    """
  )

  /// What the run that stopped left of picture 4.
  static let unfinished = Self(
    "unfinished.png",
    """
    ............................
    ..sss....m..............mm..
    ..s.s.............m....mm...
    ..s.s..................mm...
    ..sss........m..........mm..
    ..sss.......................
    ..sss...............m.......
    ..sss.....................m.
    ssssss......................
    sssssss.....................
    sssssss.....................
    sssssssss...................
    ssssssssss..................
    ssssssssss..................
    """
  )

  /// Picture 4 from a run that reached its end.
  static let skerryPoint = Self(
    "skerry-point.png",
    """
    ............................
    ..sss....m..............mm..
    ..s.s.............m....mm...
    ..s.s..................mm...
    ..sss........m..........mm..
    ..sss.......................
    ..sss...............m.......
    ..sss.....................m.
    ssssss......................
    sssssss.....................
    sssssss.....................
    sssssssssw..wwwwww..wwwwww..
    sssssssssswww..wwwwww..wwwww
    sssssssssswwwwww..wwwwww..ww
    """
  )

  /// The pictures of the runs as an `Image` draws them, by name.
  static let drawn: [String: TesseraWidgets.Picture] = Dictionary(
    uniqueKeysWithValues: [unfinished, skerryPoint].compactMap { picture in
      TesseraWidgets.Picture(width: width, height: height, rgba: picture.rgba)
        .map { (picture.name, $0) }
    }
  )

  let name: String
  /// The pixels a row each: `.` is clear, `s` stone, `w` water, `m` moon, stars and
  /// clouds, and `1` to `5` are the steps of the green light from bright to dark.
  let rows: [String]

  /// The pixels row by row, four bytes each: red, green, blue and alpha.
  var rgba: [UInt8] {
    var bytes: [UInt8] = []
    bytes.reserveCapacity(Self.width * Self.height * 4)
    for row in rows {
      for mark in row.utf8 {
        let (red, green, blue, alpha): (UInt8, UInt8, UInt8, UInt8) =
          switch mark {
          case UInt8(ascii: "s"): (138, 133, 119, 255)
          case UInt8(ascii: "w"): (79, 143, 179, 255)
          case UInt8(ascii: "m"): (233, 226, 192, 255)
          case UInt8(ascii: "1"): (87, 171, 90, 255)
          case UInt8(ascii: "2"): (69, 136, 72, 255)
          case UInt8(ascii: "3"): (52, 102, 54, 255)
          case UInt8(ascii: "4"): (34, 68, 36, 255)
          case UInt8(ascii: "5"): (17, 34, 18, 255)
          default: (0, 0, 0, 0)
          }
        bytes.append(red)
        bytes.append(green)
        bytes.append(blue)
        bytes.append(alpha)
      }
    }
    return bytes
  }

  private init(_ name: String, _ rows: String) {
    self.name = name
    self.rows = rows.split(separator: "\n").map(String.init)
  }
}
