import Tessera

typealias RGB = SIMD3<Double>

/// A kind of fish: what the picker lists and what swims in the tank.
struct Species {
  static let all = [
    Self("Goldfish", "Small", 8, "><(('>", RGB(255, 160, 64)),
    Self("Neon tetra", "Small", 3, "><>", RGB(92, 240, 255)),
    Self("Zebrafish", "Small", 4, ">||'>", RGB(232, 232, 244)),
    Self("Angelfish", "Large", 15, "><)))'>", RGB(255, 240, 176)),
    Self("Gourami", "Large", 12, "><{{{'>", RGB(224, 176, 255)),
    Self("Eel", "Odd", 30, "~~~~~~~'>", RGB(196, 224, 130)),
    Self("Pufferfish", "Odd", 12, ">(::')", RGB(240, 224, 112)),
    Self("Shark", "Odd", 400, "", .zero),
  ]

  let name: String
  let group: String
  let length: Int
  /// The fish as it swims to the right, in ASCII, which every terminal draws.
  let shape: String
  let color: RGB

  init(_ name: String, _ group: String, _ length: Int, _ shape: String, _ color: RGB) {
    (self.name, self.group, self.length) = (name, group, length)
    (self.shape, self.color) = (shape, color)
  }
}

/// A fish in the tank: where it starts, and the depth it keeps to between the two that are
/// set, both from 0 to 1.
struct Fish {
  let species: Species
  let start: Double
  let level: Double

  init(_ name: String, start: Double, level: Double) {
    species = Species.all.first { $0.name == name } ?? Species.all[0]
    (self.start, self.level) = (start, level)
  }
}

/// The light over the tank: what stands for it on the surface, from left to right through the
/// day, and the colours of the water under it.
enum Light: String, CaseIterable {
  // swiftlint:disable sorted_enum_cases
  case moon = "Moon"
  case dawn = "Dawn"
  case noon = "Noon"
  case dusk = "Dusk"
  // swiftlint:enable sorted_enum_cases

  /// The sign on the surface, and how far across the tank it is, from 0 to 1.
  var sign: (shape: String, place: Double, color: RGB) {
    switch self {
    case .moon: (" (C ", 0.72, RGB(255, 255, 255))
    case .dawn: (" \\o/ ", 0.25, RGB(255, 226, 150))
    case .noon: (" -(O)- ", 0.5, RGB(255, 244, 170))
    case .dusk: (" /o\\ ", 0.75, RGB(255, 196, 130))
    }
  }

  var water: (top: RGB, bottom: RGB) {
    switch self {
    case .moon: (RGB(62, 86, 138), RGB(12, 20, 52))
    case .dawn: (RGB(196, 122, 112), RGB(34, 44, 92))
    case .noon: (RGB(36, 134, 168), RGB(6, 36, 82))
    case .dusk: (RGB(122, 72, 128), RGB(18, 20, 62))
    }
  }
}

/// The water and what lives in it, drawn for one moment.
///
/// What moves goes one step on each beat of the clock, and the tank keeps how far the fish have
/// swum, so the same beats always draw the same picture.
struct Tank: LeafView {
  struct Life {
    var step = 0
    /// How far the fish have swum, in widths of the tank.
    var travel = 0.0
    var feeds = 0
    var fed = -100
    var changes = 0
    var changed = -100
  }

  static let beat = Duration.milliseconds(250)

  let now: Duration
  let fish: [Fish]
  /// `nil` while the lamp is off, and the fish are asleep.
  let light: Light?
  /// How far the fish swim on a beat.
  let speed: Double
  let depths: ClosedRange<Double>
  /// How much air the pump gives, from 0 to 1; `nil` while it is off.
  let air: Double?
  let feeds: Int
  /// How often the water was changed; it is pale for three seconds after each time.
  let changes: Int

  func makeState() -> Life { Life(feeds: feeds, changes: changes) }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Life, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 40, rows: proposal.height ?? 8)
  }

  func render(
    in region: inout RenderRegion, state: inout Life, environment: EnvironmentValues
  ) {
    let (columns, rows) = (region.bounds.size.columns, region.bounds.size.rows)
    guard columns > 12, rows > 2 else {
      return
    }
    live(&state)
    let isFresh = air != nil && state.step - state.changed < 12
    func draw(
      _ text: String, at column: Int, _ row: Int, _ color: RGB,
      in region: inout RenderRegion
    ) {
      for (column, character) in zip(column..., text) {
        var water = water(column, row, in: region.bounds.size)
        if isFresh, row < rows - 1 {
          water = water * 0.7 + RGB(190, 236, 224) * 0.3
        }
        region.write(
          String(character), at: TerminalPosition(column: column, row: row),
          style: Style(foreground: rgb(color), background: rgb(water)))
      }
    }
    for column in 0..<columns {
      let isRipple = (column * 7 + column / 5) % 11 < 6
      draw(isRipple ? "~" : " ", at: column, 0, RGB(190, 220, 232), in: &region)
      for row in 1..<rows {
        let isPebble = row == rows - 1 && column * 5 % 13 < 2
        draw(isPebble ? "." : " ", at: column, row, RGB(60, 46, 30), in: &region)
      }
    }
    if let sign = light?.sign {
      let column = Int(sign.place * Double(columns)) - sign.shape.count / 2
      draw(sign.shape, at: column, 0, sign.color, in: &region)
    }
    for (plant, place) in [0.03, 0.07, 0.9, 0.94].enumerated() {
      for leaf in 0..<min(rows / 2, plant.isMultiple(of: 3) ? 5 : 3) {
        let bend = (leaf + plant + (air == nil ? 0 : state.step / 8)) % 2
        draw(
          bend == 0 ? "(" : ")", at: Int(place * Double(columns)) + bend, rows - 2 - leaf,
          RGB(92, 190, 120), in: &region)
      }
    }
    if let air, air > 0 {
      let gap = Int(9 - air * 7)
      for row in 1..<(rows - 1) where (row + state.step).isMultiple(of: gap) {
        draw(
          row < rows / 2 ? "o" : ".", at: columns * 13 / 100 + row / 2 % 2, row,
          RGB(206, 238, 248), in: &region)
      }
    }
    // Food falls for eight beats; each fish waits under its own, rises to it, and sinks back.
    let fall = Double(state.step - state.fed) / 8
    let rise = max(0, 1 - abs(fall - 1)) * 0.6
    for one in fish {
      let way = (one.start + state.travel).truncatingRemainder(dividingBy: 2)
      let depth =
        (depths.lowerBound * (1 - one.level) + depths.upperBound * one.level) / 90
      let shape = way < 1 ? one.species.shape : mirrored(one.species.shape)
      let column = 1 + Int((way < 1 ? way : 2 - way) * Double(columns - shape.count - 2))
      if fall < 1, light != nil {
        draw(
          "*", at: column + (way < 1 ? shape.count - 1 : 0),
          1 + Int((depth * 0.4 * fall * Double(rows - 3)).rounded()),
          RGB(255, 214, 140), in: &region)
      }
      let row = 1 + Int((depth * (1 - rise) * Double(rows - 3)).rounded())
      draw(
        shape, at: column, row, one.species.color * (light == nil ? 0.6 : 1), in: &region)
      if light == nil {
        draw(
          "z", at: way < 1 ? column + shape.count : column - 1, row - 1,
          RGB(160, 176, 214), in: &region)
      }
    }
  }

  /// Answers a call for food at once, and lets the fish swim on when a beat begins.
  private func live(_ life: inout Life) {
    let step = Int(now / Self.beat)
    if life.feeds != feeds {
      (life.feeds, life.fed) = (feeds, step)
    }
    if life.changes != changes {
      life.changed = changes > life.changes ? step : -100
      life.changes = changes
    }
    if life.step != step, light != nil, step - life.fed >= 8 {
      life.travel += speed
    }
    life.step = step
  }

  private func mirrored(_ shape: String) -> String {
    let turned: [Character: Character] = [
      "<": ">", ">": "<", "(": ")", ")": "(", "{": "}", "}": "{",
    ]
    return String(shape.reversed().map { turned[$0] ?? $0 })
  }

  /// The colour behind a cell: darker with depth, lighter in the beams that fall from the
  /// sign of the light.
  private func water(_ column: Int, _ row: Int, in size: TerminalSize) -> RGB {
    guard row < size.rows - 1 else {
      return RGB(196, 164, 112) * (light == nil ? 0.25 : 0.85)
    }
    let (top, bottom) = light?.water ?? (RGB(18, 30, 62), RGB(5, 9, 24))
    let depth = Double(row * 11 / (size.rows - 1)) / 11
    let place = light?.sign.place ?? 0
    let slant =
      Double(column) - Double(size.columns) * place - Double(row) * (0.5 - place) * 6
    let isLit = light != nil && [-14.0, 0, 14].contains { abs(slant - $0) < 3 }
    let color = top + (bottom - top) * depth
    return isLit ? color + (RGB(repeating: 255) - color) * 0.1 * (1 - depth) : color
  }

  private func rgb(_ color: RGB) -> Color {
    .rgb(UInt8(color.x), UInt8(color.y), UInt8(color.z))
  }
}
