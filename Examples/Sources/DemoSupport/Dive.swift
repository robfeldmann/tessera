import Tessera

/// A part of the sea between two depths, by the name it goes by.
enum Zone: String, CaseIterable {
  // From the top down, as a dive meets them.
  // swiftlint:disable sorted_enum_cases
  case sunlight = "Sunlight"
  case twilight = "Twilight"
  case midnight = "Midnight"
  case abyss = "Abyss"
  case trench = "Trench"
  // swiftlint:enable sorted_enum_cases

  /// The depth it begins at, in meters.
  var top: Int {
    switch self {
    case .sunlight: 0
    case .twilight: 200
    case .midnight: 1_000
    case .abyss: 4_000
    case .trench: 6_000
    }
  }

  /// What it is like there.
  var light: String {
    switch self {
    case .sunlight: "enough light for plants"
    case .twilight: "too dark for plants to grow"
    case .midnight: "no light from the sun"
    case .abyss: "black, and just above freezing"
    case .trench: "only in cracks in the sea floor"
    }
  }
}

/// Something met on the way down.
struct Sight: Identifiable {
  /// How deep it is, in meters.
  let depth: Int
  let name: String
  let fact: String
  /// The line of the dive's log about it, at most 28 characters.
  let note: String
  /// A letter for each dot, `.` for water: see ``DivePicture/colors``.
  let art: [String]

  var id: Int { depth }
  var artColumns: Int { art.map(\.count).max() ?? 0 }
  var artRows: Int { (art.count + 1) / 2 }

  init(_ depth: Int, _ name: String, _ fact: String, note: String, art: String) {
    (self.depth, self.name, self.fact, self.note) = (depth, name, fact, note)
    self.art = art.split(separator: "\n").map(String.init)
  }
}

/// Text in the water, which a picture draws so that the water shows between the letters.
struct Words: Equatable {
  let text: String
  let place: TerminalPosition
  var isStrong = false

  /// `text` in lines of at most `width` characters, broken between words.
  static func lines(_ text: String, width: Int) -> [String] {
    text.split(separator: " ").reduce(into: [String]()) { lines, word in
      if let last = lines.last, last.count + word.count < width {
        lines[lines.count - 1] = "\(last) \(word)"
      } else {
        lines.append(String(word))
      }
    }
  }
}

/// `1234` as `1,234 m`.
func meters(_ depth: Int) -> String {
  let digits = String(depth)
  return (depth < 1_000 ? digits : "\(digits.dropLast(3)),\(digits.suffix(3))") + " m"
}

// MARK: - The page

/// Where everything stands on the page of the dive, in rows.
///
/// The depths are true, and the rows between two of them share out what lies between: the
/// rows are close together in depth near the surface, and far apart near the floor.
struct DiveChart: Equatable {
  struct Block: Identifiable {
    enum Content {
      case floor
      case sight(Sight)
      case surface
      case whale
    }

    let content: Content
    /// The zone that begins with it, and has its name over it.
    let zone: Zone?
    let top: Int
    let rows: Int

    var id: Int { top }
    /// The rows over what it shows.
    var head: Int { zone == nil ? 1 : 2 }
  }

  /// A row whose depth is known, and the line of the log it is worth.
  struct Mark {
    let row: Int
    let depth: Int
    let note: String
  }

  static let floorDepth = 10_935
  static let whaleDepth = 100
  /// The row of the waves.
  static let surface = 2

  /// Whether the texts stand under the pictures, not beside them.
  let isNarrow: Bool
  let whale: Whale
  let blocks: [Block]
  let marks: [Mark]
  let rows: Int

  /// The row the dive ends at, on the floor.
  var floor: Int { marks[marks.count - 1].row }

  init(isNarrow: Bool, whale: Whale) {
    self.isNarrow = isNarrow
    self.whale = whale
    var blocks = [Block(content: .surface, zone: nil, top: 0, rows: 5)]
    var marks = [Mark(row: Self.surface, depth: 0, note: "")]
    var row = 5
    func add(_ content: Block.Content, _ depth: Int, _ body: Int, note: String) {
      let last = marks[marks.count - 1].depth
      let zone = Zone.allCases.first { $0.top > last && $0.top <= depth }
      if let zone {
        marks.append(
          Mark(
            row: row, depth: zone.top, note: "The \(zone.rawValue.lowercased()) zone"))
      }
      let block = Block(
        content: content, zone: zone, top: row, rows: body + (zone == nil ? 2 : 3))
      blocks.append(block)
      marks.append(Mark(row: row + block.head, depth: depth, note: note))
      row += block.rows
    }
    for sight in Sight.all {
      if sight.depth > Self.whaleDepth, marks[marks.count - 1].depth < Self.whaleDepth {
        add(.whale, Self.whaleDepth, whale.rows + 5, note: "A blue whale, end to end")
      }
      let body = isNarrow ? sight.artRows + 5 : max(sight.artRows, 4)
      add(.sight(sight), sight.depth, body, note: sight.note)
    }
    blocks.append(Block(content: .floor, zone: nil, top: row, rows: 8))
    marks.append(Mark(row: row + 5, depth: Self.floorDepth, note: "Touched the bottom"))
    self.blocks = blocks
    self.marks = marks
    rows = row + 8
  }

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.isNarrow == rhs.isNarrow && lhs.whale == rhs.whale
  }

  func depth(at row: Int) -> Int {
    guard let next = marks.firstIndex(where: { $0.row > row }) else {
      return Self.floorDepth
    }
    guard next > 0 else {
      return 0
    }
    let (above, below) = (marks[next - 1], marks[next])
    return above.depth
      + (below.depth - above.depth) * (row - above.row) / (below.row - above.row)
  }

  /// The first row that is at least `depth` deep.
  func row(at depth: Int) -> Int {
    guard let next = marks.firstIndex(where: { $0.depth >= depth }), next > 0 else {
      return depth <= 0 ? Self.surface : floor
    }
    let (above, below) = (marks[next - 1], marks[next])
    let (part, whole) = (depth - above.depth, below.depth - above.depth)
    return above.row + (part * (below.row - above.row) + whole - 1) / whole
  }

  // The boat starts at the top of the screen and ends at the bottom of it, so it goes a
  // little further than the page scrolls.

  /// The row the boat is at while the page is `offset` rows down of `maximum`.
  func boat(at offset: Int, of maximum: Int) -> Int {
    maximum == 0
      ? Self.surface : Self.surface + offset * (floor - Self.surface) / maximum
  }

  /// How far down the page is, of `maximum` rows, once the boat is at `row`.
  func offset(of row: Int, of maximum: Int) -> Int {
    let way = floor - Self.surface
    return min(((row - Self.surface) * maximum + way - 1) / way, maximum)
  }
}

// MARK: - The picture

/// The water of some rows of the page, what is in it, and the boat with its lamp.
struct DivePicture: Equatable, View {
  static let boat = [
    "....yyy.....",
    "....y.......",
    ".yyyyyyyyy..",
    "yywwyywwyyyL",
    "yywwyywwyyyL",
    ".yyyyyyyyy..",
  ]

  static let colors: [Character: RGB] = [
    "L": RGB(hex: 0xFFF6C8), "S": RGB(hex: 0x63798C), "b": RGB(hex: 0x4C7FDC),
    "c": RGB(hex: 0xB0603A), "d": RGB(hex: 0x3A4654), "e": RGB(hex: 0xBFDDEB),
    "f": RGB(hex: 0xE0533F), "g": RGB(hex: 0x58B56E), "k": RGB(hex: 0x1C2430),
    "l": RGB(hex: 0xA4FFE9), "m": RGB(hex: 0xC76A92), "n": RGB(hex: 0xCDA978),
    "o": RGB(hex: 0xFF8E2E), "p": RGB(hex: 0xF4AEC2), "r": RGB(hex: 0xD9503F),
    "s": RGB(hex: 0x93ABBD), "u": RGB(hex: 0x4F83AC), "v": RGB(hex: 0x3C6890),
    "w": RGB(hex: 0xF6F4EA), "y": RGB(hex: 0xFFD23C), "z": RGB(hex: 0x8A6450),
  ]

  let chart: DiveChart
  let top: Int
  let size: TerminalSize
  var art: [String] = []
  /// The cell of the top left corner of ``art``.
  var place = TerminalPosition(column: 0, row: 0)
  var words: [Words] = []
  /// How many rows of sand there are at the bottom.
  var sand = 0
  /// The row of the page the boat is at; `nil` while neither it nor its light is here.
  var boat: Int?

  var body: some View {
    let dots = drawn
    VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(0..<size.rows), id: \.self) { row in
        Text(dots.spans(row)).lineLimit(1)
      }
    }
  }

  private var drawn: Dots {
    var dots = Dots(size: size)
    for row in 0..<dots.rows {
      let water = Self.water(at: chart.depth(at: top + row / 2))
      let isSand = row >= dots.rows - sand * 2
      for column in 0..<dots.columns {
        let light = boat.map { lamp(column, row - ($0 - top) * 2) } ?? 0
        dots[column, row] =
          isSand
          ? Dots.Dot(
            color: RGB(hex: 0x5E5344).mix(RGB(200, 180, 140), light), isBack: false)
          : Dots.Dot(
            color: top + row / 2 < DiveChart.surface
              ? RGB(hex: 0x3D9CCB) : water.mix(RGB(96, 140, 150), light))
      }
    }
    draw(art, at: place.column, place.row * 2, in: &dots)
    if let boat { draw(Self.boat, at: 1, (boat - top - 1) * 2, in: &dots) }
    for one in words {
      dots.write(
        one.text, at: one.place, RGB(hex: one.isStrong ? 0xFFFFFF : 0xC4DCEB),
        isBold: one.isStrong)
    }
    return dots
  }

  /// The color of the water: lit near the surface, and black where no light comes.
  static func water(at depth: Int) -> RGB {
    let scale: [(depth: Int, color: RGB)] = [
      (0, RGB(hex: 0x125AB0)), (30, RGB(hex: 0x0E5098)), (100, RGB(hex: 0x0A4080)),
      (200, RGB(hex: 0x082E62)), (1_000, RGB(hex: 0x05163A)), (4_000, RGB(hex: 0x03081C)),
      (DiveChart.floorDepth, RGB(hex: 0x010207)),
    ]
    guard let next = scale.firstIndex(where: { $0.depth > depth }), next > 0 else {
      return scale[scale.count - 1].color
    }
    let (above, below) = (scale[next - 1], scale[next])
    return above.color.mix(
      below.color, Double(depth - above.depth) / Double(below.depth - above.depth))
  }

  /// How much of the light of the lamp comes to a dot, `row` dots under the row of the
  /// boat: a cone to the right, in steps. By day it cannot be seen.
  private func lamp(_ column: Int, _ row: Int) -> Double {
    guard let boat, chart.depth(at: boat) >= Zone.twilight.top else {
      return 0
    }
    let (far, aside) = (Double(column - 12), abs(Double(row) - 0.5))
    guard far >= 0, far < 48, aside < 1.5 + far * 0.34 else {
      return 0
    }
    return ((1 - far / 48) * 8).rounded(.up) / 8 * 0.4
  }

  private func draw(_ art: [String], at column: Int, _ row: Int, in dots: inout Dots) {
    for (row, line) in zip(row..., art) where (0..<dots.rows).contains(row) {
      for (column, letter) in zip(column..., line)
      where (0..<dots.columns).contains(column) {
        guard let color = Self.colors[letter] else {
          continue
        }
        dots[column, row] = Dots.Dot(color: color, isBack: false)
      }
    }
  }
}

// MARK: - The whale

/// A blue whale seen from the side, longer than the screen.
struct Whale: Equatable {
  /// What is known of a part of it, and how far along the body that is, from 0 to 1.
  struct Part: Identifiable {
    let place: Double
    let isAbove: Bool
    let text: String

    var id: String { text }
  }

  static let parts = [
    Part(place: 0.0, isAbove: true, text: "It is 30 m long. No animal was ever larger."),
    Part(place: 0.13, isAbove: false, text: "An eye as big as a grapefruit"),
    Part(place: 0.43, isAbove: true, text: "The heart may beat only twice a minute here"),
    Part(place: 0.44, isAbove: false, text: "It eats krill, each as long as a finger"),
    Part(place: 0.81, isAbove: false, text: "The tail, 7 m across"),
  ]

  /// Where the tail is, along the body.
  private static let tail = 0.94
  /// The outline: how far up and down the body goes at a place along it, as shares of the
  /// dots over and under its middle.
  private static let outline: [(place: Double, up: Double, down: Double)] = [
    (0, 0.05, 0.12), (0.03, 0.3, 0.5), (0.1, 0.55, 0.8), (0.2, 0.8, 1),
    (0.34, 0.95, 1), (0.5, 0.95, 0.82), (0.65, 0.78, 0.5), (0.78, 0.55, 0.2),
    (0.88, 0.5, -0.1), (0.93, 0.64, -0.3), (tail + 0.015, 0.75, -0.6), (1, 0, 0),
  ]

  let rows: Int

  /// Never so few that the texts over and under it meet.
  var columns: Int { max(rows * 14, 120) }

  /// The dots, as ``Sight/art`` has them.
  var art: [String] {
    let (width, height) = (columns, rows * 2)
    let middle = Double(height) * 0.46
    return (0..<height).map { row in
      String(
        (0..<width).map { column in
          letter(
            Double(column) / Double(width),
            (middle - Double(row) - 0.5) / Double(height) * 2)
        })
    }
  }

  /// The dot at `along` the body and `up` from its middle, from -1 to 1.
  private func letter(_ along: Double, _ up: Double) -> Character {
    let next = Self.outline.firstIndex { $0.place > along } ?? Self.outline.count - 1
    let (before, after) = (Self.outline[next - 1], Self.outline[next])
    let share = (along - before.place) / (after.place - before.place)
    let top = (before.up + (after.up - before.up) * share) * 0.85
    let bottom = -(before.down + (after.down - before.down) * share)
    // The tail stands up behind the body in two halves, and the fin on the back is small.
    let aside = abs(along - Self.tail) * Double(columns) / Double(rows)
    if aside < 0.85, up > 0.45 + aside * 0.45, up < 0.7 + aside * 0.5 {
      return "u"
    }
    guard along < Self.tail + 0.015 else {
      return "."
    }
    if along > 0.72, along < 0.75, up >= top, up < top + (0.75 - along) * 7 {
      return "u"
    }
    // The flipper hangs from the chest and points back.
    if along > 0.22, along < 0.34, up < -0.35, up > -0.35 - (along - 0.22) * 6,
      up < -0.35 - (along - 0.24) * 5
    {
      return "v"
    }
    guard up < top, up > bottom else {
      return "."
    }
    if abs(along - 0.135) < 0.006, abs(up + 0.08) < 0.09 {
      return "k"
    }
    if along < 0.13, abs(up + 0.12 + along * 0.3) < 0.05 {
      return "v"
    }
    if up < -0.2, along < 0.5 {
      // The folds of the throat.
      return Int(up * -14).isMultiple(of: 2) ? "e" : "s"
    }
    return up < bottom * 0.45 && along < 0.85 ? "s" : "u"
  }
}

// MARK: - The sights

extension Sight {
  static let all = [
    Self(
      5, "Clownfish", "It lives among stinging arms, which do not hurt it.",
      note: "A clownfish, safe at home",
      art: """
        ......oooooo......
        oo..ooowwoooow....
        .ooowwoowwoooowoo.
        .ooowwoowwooowkooo
        .ooowwoowwoooowoo.
        oo..ooowwoooow....
        ......oooooo......
        ..p..p..p..p..p...
        p.mp.mp.pm.pm.mp.p
        mpmmpmmpmmpmmpmmpm
        .mmmmmmmmmmmmmmmm.
        """),
    Self(
      18, "Scuba diver", "The first diving course ends at this depth.",
      note: "Waved to a diver",
      art: """
        ..............ww......
        ........yyyyy.........
        ff.....yyyyyyy.nnn....
        .fffbbbbbbbbbbbnnee...
        ...bbbbbbbbbbbbnnn....
        ff.bbb.....bb.........
        .fff........bbb.......
        ..............nn......
        """),
    Self(
      330, "Eiffel Tower", "Standing here, it would just reach the air.",
      note: "As deep as a tower is high",
      art: """
        ......n......
        ......n......
        ......n......
        .....nnn.....
        .....n.n.....
        .....nnn.....
        .....n.n.....
        ....nnnnn....
        ....nn.nn....
        ....nn.nn....
        ...nnnnnnn...
        ...nn...nn...
        ..nnn...nnn..
        ..nnnnnnnnn..
        .nnn.....nnn.
        .nn.......nn.
        nnn.......nnn
        """),
    Self(
      564, "Emperor penguin", "No other bird has been seen to dive as deep.",
      note: "A penguin, on its way up",
      art: """
        ....SSS.....
        ...SSkSS....
        ...SSSSSoo..
        ...yySS.....
        ..SwwwSS....
        .SSwwwwSS...
        .SSwwwwwSS..
        SS.wwwwwSSS.
        SS.wwwwwSSS.
        S..wwwwwSS..
        ...wwwwSSS..
        ....wwwSS...
        ....oo.oo...
        """),
    Self(
      900, "Giant squid", "First photographed alive at this depth, in 2004.",
      note: "Something with ten arms",
      art: """
        .rr.......................
        .rrrr.....................
        ..rrrrrrrrrrrrr...rprprp..
        .rrrrrrrrrrrrrrrrrr.......
        rrrrrrrrrrrrrrrwkrrprprprp
        .rrrrrrrrrrrrrrrrrr.......
        ..rrrrrrrrrrrrr...rprp....
        .rrrr.................rprp
        .rr.......................
        """),
    Self(
      1_500, "Anglerfish", "It hunts with a light that grows from its head.",
      note: "A small light. Not a lamp!",
      art: """
        ..l.....zzz.........
        .lll..zz..zzz.......
        ..l..z...zzzzzz.....
        ........zzzzzzzzz..z
        ......zzzwkzzzzzzzzz
        .....zzzzwwzzzzzzzzz
        ....w.w.zzzzzzzzzzz.
        ....zzzzzzzzzzzzzzzz
        .....w.wzzzzzzzzz..z
        ......zzzzzzzzzz....
        ........zzzzzz......
        """),
    Self(
      2_500, "Hot spring", "Water of 350 °C, and life that needs no sun.",
      note: "Hot water. Kept away",
      art: """
        ......SSSS..SS......
        ....SSSSSSSSSS......
        ...SSSSSSSS.........
        ....SSSSSS..........
        .....SSSS...........
        ......SS............
        .....oyyo...........
        .....cccc.......r.r.
        ....ccccc..r.r.rw.wr
        ....cccccc.wrw.ww.ww
        ...ccccccc.www.ww.ww
        ..ccccccccc.ww.ww.w.
        .cccccccccccccccccc.
        """),
    Self(
      2_992, "Cuvier's beaked whale", "The deepest dive known of any animal with lungs.",
      note: "A whale, deeper than any",
      art: """
        .........S................
        s......sssssssssssss......
        ss...sssssssssssssssss....
        .ssssssssssssssssssskss...
        ss...ssssssssssssssssssss.
        s......eeeeeeeeeeeeee.....
        .............SS...........
        .............S............
        """),
    Self(
      3_800, "The Titanic", "It sank in 1912, and was found in 1985.",
      note: "The Titanic. Went around it",
      art: """
        ........c.................
        ........c.................
        ........c.....nnnnnnnn....
        ........c.....ndndndnn....
        cc......c...nnnnnnnnnnnnnn
        ccccccc.c.ccccccccccccccc.
        .ccccccccccccccccccccccc..
        ..cdccdccdccdccdccdccd....
        ...cccccccccccccccccc.....
        nnnnnnnnnnnnnnnnnnnnnnnnnn
        """),
    Self(
      4_500, "Dumbo octopus", "It swims with two fins that look like ears.",
      note: "An octopus with ears",
      art: """
        ......pppppp......
        .....pppppppp.....
        ppp.pppppppppp.ppp
        pppppppppppppppppp
        .ppppkkppppkkpppp.
        ....pkkppppkkp....
        ....pppppppppp....
        ...mppmppppmppm...
        ..mmpmmpmmpmmpmm..
        ..m..mm..mm..mm...
        """),
    Self(
      5_200, "Marine snow", "Crumbs from far above. They fall for weeks.",
      note: "It is snowing",
      art: """
        ..w......s.....w....
        ........w...........
        ....s.........s...w.
        w..........w........
        ......w.........s...
        ..s......s...w......
        ...............w....
        .w....w..........w..
        ..........w..s......
        ....s...........w...
        """),
    Self(
      8_336, "Snailfish", "No fish has been filmed deeper than this one, in 2022.",
      note: "A fish, all the way here",
      art: """
        ....pppppp............
        ..pppppppppppp........
        .pkpppppppppppppppp...
        pppppppwpppppppppppppp
        .ppppppwwpppppppppp...
        ...pppppppppp.........
        """),
    Self(
      8_849, "Mount Everest", "Standing here, its top would just reach the air.",
      note: "As deep as Everest is high",
      art: """
        ............ww............
        ...........wwww...........
        ..........wwwsww..........
        .........wwssSwws.........
        ........wssSSSwwsS........
        .......wsSSSSSssSSS.......
        .....sssSSSSSSssSSSSS.....
        ....ssSSSSSSSSSsSSSSSS....
        ..sssSSSSSSSSSSssSSSSSSS..
        .ssSSSSSSSSSSSSSsSSSSSSSS.
        """),
  ]
}
