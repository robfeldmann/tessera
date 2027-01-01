/// A picture of the album: a world, where it belongs, and what is known of it.
///
/// The numbers are those of NASA's fact sheets and of its pages about each world.
struct World {
  let name: String
  let kind: String
  /// The world it circles, or that it is part of.
  let parent: String?
  let across: String
  /// The other numbers, by what they say.
  let numbers: [(String, String)]
  let fact: String
  let skin: Skin

  init(
    _ name: String, _ kind: String, of parent: String? = "Solar System", _ across: String,
    _ numbers: KeyValuePairs<String, String>, _ fact: String, _ skin: Skin
  ) {
    self.name = name
    self.kind = kind
    self.parent = parent
    self.across = across
    self.numbers = Array(numbers)
    self.fact = fact
    self.skin = skin
  }
}

extension World {
  static let planets = [
    World(
      "Mercury", "The smallest planet", "4,879 km",
      ["Spin": "58.6 days", "Year": "88 days"],
      "The Sun looks up to three times as large as from Earth.",
      Skin([0x5c5550, 0x8d857d, 0xa89f94, 0xd8cfc2], across: 4, up: 4)),
    World(
      "Venus", "The hottest planet", "12,104 km",
      ["Spin": "243 days", "Year": "225 days"],
      "It spins backward, under clouds that keep it hot enough to melt lead.",
      Skin([0xb5793a, 0xe0ad62, 0xf3d79b, 0xfbeec8], across: 1.2, up: 4)),
    World(
      "Earth", "The third planet", "12,756 km",
      ["Spin": "23.9 hours", "Year": "365 days"],
      "The only place we know of where anything lives.",
      Skin(
        [0x1a3f7c, 0x2860a0, 0x3a7cb8], across: 2, up: 2.6, cap: 0.9,
        // Africa from the north, Madagascar, Arabia, Persia, India, and Europe.
        spots: [
          .init(-0.12, 0.2, 0.25, 0xd8b46a), .init(0.14, 0.19, 0.24, 0xd8b46a),
          .init(-0.32, 0.04, 0.17, 0x6f9a3c), .init(0.13, -0.1, 0.25, 0x3f8f3c),
          .init(0.36, -0.04, 0.09, 0x9a9a4c), .init(0.12, -0.42, 0.18, 0x7a9a44),
          .init(0.09, -0.62, 0.12, 0xa89a54), .init(0.41, -0.43, 0.06, 0x4a8f3c),
          .init(0.42, 0.24, 0.12, 0xd8b46a), .init(0.6, 0.45, 0.17, 0xb8a060),
          .init(0.8, 0.22, 0.1, 0x6f9a3c), .init(-0.3, 0.55, 0.08, 0x7a9a4c),
          .init(-0.1, 0.65, 0.13, 0x4a8f3c), .init(0.2, 0.72, 0.2, 0x4a8f3c),
        ])),
    World(
      "Mars", "The red planet", "6,792 km", ["Spin": "24.6 hours", "Year": "687 days"],
      "The iron in its dust has rusted, and that is why it is red.",
      Skin([0x6e2f1c, 0xa94a26, 0xd4703a, 0xeba468], across: 2.2, up: 3, cap: 0.9)),
    World(
      "Jupiter", "The largest planet", "142,984 km",
      ["Spin": "9.9 hours", "Year": "11.9 Earth years"],
      "Its red spot is a storm, and wider than Earth.",
      Skin(
        [0x8a4b2c, 0xc68a5b, 0xf1dcb8, 0xb9784a, 0xfaf0dc], across: 0.5, up: 5.5,
        spots: [.init(0.28, -0.36, 0.17, 0xc9402a)])),
    World(
      "Saturn", "The sixth planet", "120,536 km",
      ["Spin": "10.7 hours", "Year": "29.5 Earth years"],
      "The only planet lighter than water, for its size.",
      Skin([0xb8935a, 0xdcbd82, 0xf2dfae, 0xcfa968], across: 0.2, up: 5, disc: .rings)),
    World(
      "Uranus", "The seventh planet", "51,118 km",
      ["Spin": "17.2 hours", "Year": "84 Earth years"],
      "It lies on its side, and rolls around the Sun like a ball.",
      Skin([0x5cb4bc, 0x90ced2, 0xc0dede], across: 1.2, up: 0.5)),
    World(
      "Neptune", "The farthest planet", "49,528 km",
      ["Spin": "16.1 hours", "Year": "165 Earth years"],
      "The first planet that was found by mathematics.",
      Skin(
        [0x7aa8c8, 0x94bcd8, 0xb0d0e4], across: 0.8, up: 4,
        spots: [.init(-0.2, 0.1, 0.13, 0x5a90b8)])),
  ]

  static let moons = [
    World(
      "Moon", "Moon of Earth", of: "Earth", "3,475 km", ["Orbit": "27.3 days"],
      "The dark plains are lava that has cooled.",
      Skin([0x5e6068, 0x8c8e94, 0xc4c4c2, 0xe6e4dc], across: 2, up: 2)),
    World(
      "Io", "Moon of Jupiter", of: "Jupiter", "3,643 km", ["Orbit": "1.77 days"],
      "No other world has as many volcanoes at work, hundreds of them.",
      Skin(
        [0xb4602a, 0xe2b53c, 0xf5de62, 0xf8f0b4], across: 3, up: 3,
        spots: [
          .init(-0.3, 0.2, 0.08, 0x5a2a18),
          .init(0.3, -0.25, 0.1, 0x7c2c14),
        ])),
    World(
      "Europa", "Moon of Jupiter", of: "Jupiter", "3,122 km", ["Orbit": "3.55 days"],
      "There is strong evidence of a salt ocean under the ice.",
      Skin([0x9a6a4c, 0xe6dccb, 0xf4efe4, 0xc89f80, 0xfaf7f0], across: 2, up: 4.5)),
    World(
      "Ganymede", "Moon of Jupiter", of: "Jupiter", "5,262 km", ["Orbit": "7.15 days"],
      "The largest moon of all, and wider than Mercury.",
      Skin([0x54483e, 0x82766a, 0xa99c8c, 0xe2dcd0], across: 2.6, up: 2.6)),
    World(
      "Callisto", "Moon of Jupiter", of: "Jupiter", "4,821 km", ["Orbit": "16.7 days"],
      "Nothing else we know has as many craters.",
      Skin([0x37302a, 0x51473d, 0x655a4e, 0xe6dfd2], across: 6, up: 6)),
    World(
      "Enceladus", "Moon of Saturn", of: "Saturn", "504 km", ["Orbit": "1.37 days"],
      "The whitest world there is. It sprays its ocean into space.",
      Skin([0xa8cfe0, 0xe8f2f6, 0xf8fbfd, 0xffffff], across: 1.6, up: 4)),
    World(
      "Titan", "Moon of Saturn", of: "Saturn", "5,150 km", ["Orbit": "15.9 days"],
      "The only moon with thick air. It has rivers and lakes of methane.",
      Skin([0xc67e24, 0xe09e3c, 0xeeb95c], across: 0.6, up: 1.6)),
    World(
      "Triton", "Moon of Neptune", of: "Neptune", "2,707 km", ["Orbit": "5.88 days"],
      "The only large moon that circles its planet backward.",
      Skin([0x9c8f94, 0xd3b9b4, 0xf0dcd2, 0xb4d2d8], across: 3, up: 3)),
  ]

  static let dwarfs = [
    World(
      "Pluto", "Dwarf planet", "2,376 km",
      ["Spin": "6.4 days", "Year": "248 Earth years"],
      "It has mountains, plains, and glaciers.",
      Skin(
        [0x6b3f2a, 0xa9754f, 0xd9b48a, 0xe9d5b8], across: 2.2, up: 2.6,
        spots: [
          .init(0, -0.15, 0.24, 0xfbf3e4),
          .init(0.36, -0.15, 0.24, 0xfbf3e4),
          .init(0.18, -0.38, 0.2, 0xfbf3e4),
        ])),
    World(
      "Ceres", "Dwarf planet", "940 km", ["Spin": "9 hours", "Year": "4.6 Earth years"],
      "The largest thing between Mars and Jupiter, found in 1801.",
      Skin(
        [0x45423f, 0x66625e, 0x87827c], across: 4, up: 4,
        spots: [.init(0.12, 0.25, 0.05, 0xffffff)])),
    World(
      "Eris", "Dwarf planet", "2,326 km", ["Year": "557 Earth years"],
      "Finding it led to Pluto no longer being called a planet.",
      Skin([0xb4b2ae, 0xd8d6d2, 0xf2f1ee], across: 2.4, up: 2.4)),
  ]

  static let far = [
    World(
      "Solar System", "The Sun and its worlds", of: "Milky Way", "9 billion km",
      ["Age": "4.6 billion years"],
      "As wide as the orbit of Neptune. The Sun is 99.8% of its mass.",
      Skin([0xf08a20, 0xffb838, 0xffe27a], across: 3, up: 3, disc: .orbits)),
    World(
      "Milky Way", "Our galaxy", of: nil, "100,000 light-years",
      ["Stars": "at least 100 billion"],
      "The Sun takes 230 million years to go around it once.",
      Skin([0xffd9a0, 0xffeccc, 0xfff8ec], across: 2, up: 2, disc: .arms)),
  ]
}
