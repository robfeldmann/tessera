import Foundation
import Tessera

/// A ball in the light of a sun at its upper left, and what circles it.
///
/// A cell is filled with one color and holds a shade of nearly the same one, so the shade
/// shows only where there are few colors or none. Without color it draws the ball by itself.
struct Globe: View {
  let skin: Skin
  let rows: Int

  var body: some View {
    let columns = Self.columns(skin, rows: rows)
    VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(0..<rows), id: \.self) { row in
        Text((0..<columns).map { cell(column: $0, row: row, of: columns) })
      }
    }
    .frame(width: columns, height: rows)
  }

  /// How wide a globe is for its height: what circles a ball needs room beside it.
  static func columns(_ skin: Skin, rows: Int) -> Int {
    skin.disc == nil ? rows * 2 : rows * 5 / 2
  }

  private func cell(column: Int, row: Int, of columns: Int) -> TextSpan {
    let size = Double(rows)
    func color(half: Double) -> RGB? {
      skin.color(
        x: (Double(column) + 0.5 - Double(columns) / 2) / size,
        y: 1 - (Double(row) + half) * 2 / size, pixel: 1 / size)
    }
    let (top, bottom) = (color(half: 0.25), color(half: 0.75))
    guard let some = top ?? bottom else {
      return " "
    }
    let whole = (some + (bottom ?? some)) / 2
    // Without color, a dark sea is still brighter than the night beside it.
    let shade = pow(min(whole.brightness / skin.brightness, 0.99), 0.75)
    let shades = [("░", "."), ("░", ":"), ("▒", "-"), ("▒", "+"), ("▓", "*"), ("█", "#")]
    var (mark, ascii) = shades[Int(shade * 6)]
    // The shade is a little more vivid than what is behind it. The two blend in true color,
    // while 16 colors, which would turn most of a world gray, keep one of its own.
    var style = Style(
      foreground: (whole.vivid(1.5) * 1.1).color,
      background: (whole.vivid(1.15) * 0.92).color)
    if top == nil || bottom == nil {
      (mark, ascii) = top == nil ? ("▄", ".") : ("▀", "'")
      style.background = .default
      if shade <= 0.35 { style.attributes = .dim }
    }
    var span = TextSpan(mark, ascii: ascii)
    span.style = style
    return span
  }
}

/// What a world looks like from far away.
struct Skin {
  /// What circles a ball, in the plane of its middle.
  enum Disc { case rings, orbits, arms }

  struct Spot {
    /// Where the middle is, across and up from -1 to 1.
    let x, y, radius: Double
    let color: RGB

    init(_ x: Double, _ y: Double, _ radius: Double, _ color: Int) {
      (self.x, self.y, self.radius, self.color) = (x, y, radius, RGB(hex: color))
    }
  }

  /// The colors from the lowest patches to the highest, spaced alike.
  let colors: [RGB]
  /// How often the ground changes across, and up: bands hardly change across.
  let grain: RGB
  let cap: Double
  let spots: [Spot]
  let disc: Disc?

  var brightness: Double { colors.map(\.brightness).max() ?? 1 }

  /// The ice at the poles begins at `cap` of the way to them.
  init(
    _ colors: [Int], across: Double, up: Double, cap: Double = 2, spots: [Spot] = [],
    disc: Disc? = nil
  ) {
    self.colors = colors.map(RGB.init(hex:))
    grain = RGB(across, up, across)
    self.cap = cap
    self.spots = spots
    self.disc = disc
  }

  /// The color `x` and `y` from the middle, as shares of half the height, or `nil` for the
  /// sky.
  func color(x: Double, y: Double, pixel: Double) -> RGB? {
    guard let disc else {
      return ball(at: x, y, isLit: true)
    }
    let radius = disc == .rings ? 0.52 : disc == .orbits ? 0.2 : 0.17
    let ball = ball(at: x / radius, y / radius, isLit: disc == .rings)
    let tilt = disc == .rings ? 0.26 : 0.52
    let (along, up) = (x * 0.96 - y * 0.28, (y * 0.96 + x * 0.28) / tilt)
    // The near half of the disc passes in front of the ball.
    guard ball == nil || disc == .rings && up < 0 else {
      return ball
    }
    let (far, angle) = ((along * along + up * up).squareRoot(), atan2(up, along))
    switch disc {
    case .rings:
      guard far > 0.68, far < 1.2 else {
        return ball
      }
      return RGB(236, 214, 168) * (abs(far - 1) < 0.04 ? 0.35 : far > 1 ? 0.75 : 1)
    case .orbits:
      for (index, orbit) in [0.5, 0.85, 1.2].enumerated() {
        let turn = [5.6, 0.5, 3.4][index]
        let spot = (cos(turn) * orbit - along, (sin(turn) * orbit - up) * tilt)
        if hypot(spot.0, spot.1) < max(0.08, pixel) {
          return RGB(hex: [0x4a9ae0, 0xe0703a, 0xe8c890][index])
        }
        if abs(far - orbit) < pixel * 0.9 {
          return RGB(92, 104, 140)
        }
      }
      return ball
    case .arms:
      let arm = 0.5 + 0.5 * cos(2 * angle + 7 * log(far + 0.05))
      let light = (arm * 1.1 + 0.25 * noise(RGB(x, y, 0) * 14)) * (1.25 - far)
      guard far < 1.2, light > 0.16 else {
        return ball
      }
      return RGB(120, 150, 235).mix(RGB(255, 236, 206), 1.1 - far) * min(0.3 + light, 1)
    }
  }

  private func ball(at x: Double, _ y: Double, isLit: Bool) -> RGB? {
    let depth = 1 - x * x - y * y
    guard depth > 0 else {
      return nil
    }
    let point = RGB(x, y, depth.squareRoot())
    let light = max((point * RGB(-0.52, 0.45, 0.73)).sum(), 0)
    // The far side keeps a little light, so the ball stays round.
    return ground(at: point) * (isLit ? 0.14 + 0.92 * light : 0.7 + 0.3 * point.z)
  }

  private func ground(at point: RGB) -> RGB {
    let height =
      noise(point * grain + RGB(7, 3, 5)) * 0.65 + noise(point * grain * 2.3) * 0.35
    let place = min(max(height * 1.6 - 0.3, 0), 0.999) * Double(colors.count - 1)
    let color = colors[Int(place)].mix(
      colors[Int(place) + 1], place - place.rounded(.down))
    let ice = color.mix(RGB(246, 248, 252), (abs(point.y) - cap) * 12 + height)
    return spots.reduce(ice) { color, spot in
      let away = hypot(point.x - spot.x, (point.y - spot.y) * 1.3)
      return color.mix(spot.color, (spot.radius - away) * 9 + 0.4)
    }
  }
}

extension RGB {
  var brightness: Double { (self * RGB(0.3, 0.55, 0.15)).sum() }

  var color: Color {
    let whole = clamped(lowerBound: RGB(), upperBound: RGB(repeating: 255))
    return .rgb(UInt8(whole.x), UInt8(whole.y), UInt8(whole.z))
  }

  init(hex: Int) {
    self.init(Double(hex >> 16), Double(hex >> 8 & 255), Double(hex & 255))
  }

  /// This color `share` times as far from gray.
  func vivid(_ share: Double) -> RGB {
    let gray = RGB(repeating: brightness)
    return gray + (self - gray) * share
  }

  /// This color turning into `other`: at 0 this one, at 1 the other.
  func mix(_ other: RGB, _ share: Double) -> RGB {
    self + (other - self) * Swift.min(Swift.max(share, 0), 1)
  }
}

/// A number from 0 to 1 that changes smoothly from point to point, always the same at one.
private func noise(_ point: RGB) -> Double {
  let corner = point.rounded(.down)
  let part = point - corner
  let ease = part * part * (3 - 2 * part)
  return (0..<8).reduce(0) { sum, index in
    let side = RGB(Double(index & 1), Double(index >> 1 & 1), Double(index >> 2))
    let weight = side * ease + (1 - side) * (1 - ease)
    let wave = sin(((corner + side) * RGB(127.1, 311.7, 74.7)).sum()) * 43_758.5453
    return sum + weight.x * weight.y * weight.z * (wave - wave.rounded(.down))
  }
}
