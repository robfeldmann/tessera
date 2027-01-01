import Tessera

/// The five who sail a small expedition ship, and a drone among them.
struct CrewMember {
  static let all = [
    Self(
      name: "Ada", fullName: "Ada Marsh", role: "captain", status: .success,
      watch: "On the bridge", home: "Tromsø", since: "May 2019",
      figures: [
        StatsItem("Voyages", value: "31", sub: "2 this year"),
        StatsItem("Ice miles", value: "18,400", sub: "since 2019"),
        StatsItem("Rescues", value: "4", sub: "and one seal"),
      ],
      portrait: Portrait.ada,
      papers: [
        Paper("plan.pdf", size: 1_200_000, state: .ready),
        Paper("ice.png", size: 3_800_000, state: .sending(from: 0.35)),
        Paper("cert.pdf", size: 420_000, state: .failed("Link lost")),
      ]),
    Self(
      name: "Bo", fullName: "Bo Lindqvist", role: "cook", status: .success,
      watch: "In the galley", home: "Luleå", since: "Mar 2021",
      figures: [
        StatsItem("Meals", value: "4,210", sub: "no repeats"),
        StatsItem("Loaves", value: "612", sub: "rye, mostly"),
        StatsItem("Complaints", value: "0", sub: "on record", tone: .success),
      ],
      portrait: Portrait.bo,
      papers: [
        Paper("menu.md", size: 8_000, state: .ready),
        Paper("stores.csv", size: 96_000, state: .sending(from: 0.6)),
        Paper("eyes.pdf", size: 210_000, state: .failed("Blurry")),
      ]),
    Self(
      name: "Kit", fullName: "Kit Okafor", role: "diver", status: .warning,
      watch: "In the water", home: "Lagos", since: "Aug 2022",
      figures: [
        StatsItem("Dives", value: "208", sub: "11 under ice"),
        StatsItem("Deepest", value: "46 m", sub: "off Senja"),
        StatsItem("Air left", value: "38%", sub: "up in 9 min", tone: .warning),
      ],
      portrait: Portrait.kit,
      papers: [
        Paper("dives.pdf", size: 2_100_000, state: .ready),
        Paper("reef.jpg", size: 5_400_000, state: .sending(from: 0.2)),
        Paper("fit.pdf", size: 640_000, state: .failed("Link lost")),
      ]),
    Self(
      name: "Mo", fullName: "Mo Ferreira", role: "navigator", status: .muted,
      watch: "Asleep till 4", home: "Porto", since: "Jan 2020",
      figures: [
        StatsItem("Fixes", value: "1,904", sub: "by the stars"),
        StatsItem("Course", value: "312°", sub: "held all day"),
        StatsItem("Drift", value: "0.4 kn", sub: "setting east"),
      ],
      portrait: Portrait.mo,
      papers: [
        Paper("sights.csv", size: 48_000, state: .ready),
        Paper("route.gpx", size: 310_000, state: .sending(from: 0.8)),
        Paper("visa.jpg", size: 1_700_000, state: .failed("Expired")),
      ]),
    Self(
      name: "Pip", fullName: "Pip", role: "survey drone", status: .info,
      watch: "Charging", home: "The locker", since: "Jun 2024", isDrone: true,
      figures: [
        StatsItem("Sorties", value: "97", sub: "one in fog"),
        StatsItem("Range", value: "12 km", sub: "with wind"),
        StatsItem("Battery", value: "64%", sub: "full by noon"),
      ],
      portrait: Portrait.pip,
      papers: [
        Paper("boot.bin", size: 14_000_000, state: .ready),
        Paper("sonar.tif", size: 22_000_000, state: .sending(from: 0.5)),
        Paper("log.zip", size: 7_300_000, state: .failed("Link lost")),
      ]),
  ]

  var name: String
  var fullName: String
  var role: String
  var status: Tone
  var watch: String
  var home: String
  var since: String
  /// Whether it is a machine, whose tile writes its initials as they are.
  var isDrone = false
  var figures: [StatsItem]
  var portrait: Picture
  var papers: [Paper]
}

/// A file a member of the crew keeps on board.
struct Paper {
  enum State: Equatable {
    case ready, opened
    /// Sent from the share `from` on, since `began`, which is set when it is first drawn.
    case sending(from: Double, began: Duration? = nil)
    case failed(String)
  }

  /// How long a whole file takes to send.
  static let duration = Duration.seconds(10)

  let name: String
  let size: Int
  var state: State

  init(_ name: String, size: Int, state: State) {
    self.name = name
    self.size = size
    self.state = state
  }

  /// The share sent at `now`, or `nil` for a file that is not on its way.
  func sent(at now: Duration) -> Double? {
    guard case .sending(let from, let began) = state else {
      return nil
    }
    return from + (now - (began ?? now)) / Self.duration
  }
}

/// The crew's portraits, sixteen pixels square, drawn in code.
private enum Portrait {
  private static let colors: [Character: UInt32] = [
    "s": 0xE8B48C, "d": 0xC98B66, "n": 0x8D5A3B, "N": 0x6F432B,
    "k": 0x241A1A, "w": 0xF5F2E8, "m": 0xA8483F, "y": 0xF2C14E,
    "h": 0x6B3F2A, "r": 0xC8553D, "g": 0x9AA5B1, "G": 0x5E6B7A,
    "c": 0x2F4B7C, "C": 0x1F3358, "t": 0x2A9D8F, "o": 0xE76F51,
    "l": 0x7BDFF2, "a": 0x3A3A44,
  ]

  /// The head and shoulders everyone but the drone shares.
  private static let face = [
    "",
    "",
    "",
    "     ssssss",
    "    ssssssss",
    "    ssssssss",
    "    skssssks",
    "    ssssssss",
    "    sssddsss",
    "     ssmmss",
    "      ssss",
    "      dddd",
    "    cccssccc",
    "  cccccccccccc",
    " cccccccccccccc",
    " cccccccccccccc",
  ]

  static let ada = draw(
    on: 0x1D6A8C,
    face,
    [
      "",
      "     wwwwww",
      "    wwwwwwww",
      "    wwwyywww",
      "    CCCCCCCC",
      "   hkkkkkkkkh",
      "   h        h",
      "   h        h",
      "   h        h",
      "   h        h",
      "   h        h",
      "",
      "     ww  ww",
      "  y    ww    y",
      "       yy",
      "       yy",
    ])
  static let bo = draw(
    on: 0xB5651D,
    face,
    [
      "    ww ww ww",
      "   wwwwwwwwww",
      "   wwwwwwwwww",
      "    wwwwwwww",
      "    gggggggg",
      "",
      "",
      "",
      "    h      h",
      "    hhh  hhh",
      "     hhhhhh",
      "      hhhh",
      "    wwwwwwww",
      "  wwwwwggwwwww",
      " wwwwwwggwwwwww",
      " wwwwwwggwwwwww",
    ])
  static let kit = draw(
    on: 0x0F4C5C,
    face.map {
      String(
        $0.map { $0 == "s" ? "n" : $0 == "d" ? "N" : $0 == "c" ? "a" : $0 })
    },
    [
      "",
      "      aaaa",
      "    aaaaaaaa",
      "   aaaaaaaaaa",
      "   aa      aa",
      "   yyyyyyyyyy",
      "   ay l  l ya",
      "   ayyyyyyyya",
      "   aa      aa",
      "    a      a",
      "",
      "",
      "      y  y",
      "       yy",
      "       yy",
      "       yy",
    ])
  static let mo = draw(
    on: 0x5B3A6E,
    face.map { String($0.map { $0 == "c" ? "t" : $0 }) },
    [
      "",
      "      rrrr",
      "    rrrrrrrr",
      "   rrrrrrrrrr",
      "   wwwwwwwwww",
      "   h        h",
      "    kkk  kkk",
      "",
      "",
      "",
      "",
      "",
      "",
      "      w  w",
      "       ww",
      "",
    ])
  static let pip = draw(
    on: 0x24303F,
    [
      "",
      " ggg   oo   ggg",
      "  g    GG    g",
      "  G    GG    G",
      "  GGGGGGGGGGGG",
      "    wwwwwwww",
      "   wwaaaaaaww",
      "   waalaalaaw",
      "   waalaalaaw",
      "   wwaaaaaaww",
      "    wwwwwwww",
      "     gggggg",
      "      yyyy",
      "     g    g",
      "    g      g",
      "   GG      GG",
    ])

  /// The layers over each other on a disc of `ground`; a space keeps what is under it.
  private static func draw(on ground: UInt32, _ layers: [String]...) -> Picture {
    let side = 16
    var rgba = [UInt8](repeating: 0, count: side * side * 4)
    func set(_ column: Int, _ row: Int, _ color: UInt32) {
      let at = (row * side + column) * 4
      rgba[at] = UInt8(color >> 16 & 0xFF)
      rgba[at + 1] = UInt8(color >> 8 & 0xFF)
      rgba[at + 2] = UInt8(color & 0xFF)
      rgba[at + 3] = 255
    }
    // A square with its corners rounded off.
    for row in 0..<side {
      let inset = [3, 1, 1][safe: min(row, side - 1 - row)] ?? 0
      for column in inset..<side - inset { set(column, row, ground) }
    }
    for layer in layers {
      for (row, line) in layer.enumerated() {
        for (column, mark) in line.enumerated() {
          if let color = colors[mark] { set(column, row, color) }
        }
      }
    }
    guard let picture = Picture(width: side, height: side, rgba: rgba) else {
      preconditionFailure("a portrait is \(side) pixels square")
    }
    return picture
  }
}

extension Array {
  fileprivate subscript(safe index: Int) -> Element? {
    indices.contains(index) ? self[index] : nil
  }
}
