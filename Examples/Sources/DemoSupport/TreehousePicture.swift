import Tessera

/// The tree at dusk, with as much of the treehouse as stands: thirty-four pixels wide and
/// twenty-eight high, drawn in code.
struct TreehousePicture {
  static let size = TerminalSize(columns: 34, rows: 14)
  private static let (width, height) = (size.columns, size.rows * 2)

  private var pixels = [UInt32](repeating: 0, count: width * height)

  static func draw(_ job: TreehouseJob) -> Picture {
    var canvas = Self()
    canvas.garden()
    canvas.house(job)
    canvas.owl()
    canvas.twig(job)
    let rgba = canvas.pixels.flatMap { pixel -> [UInt8] in
      [UInt8(pixel >> 16 & 0xFF), UInt8(pixel >> 8 & 0xFF), UInt8(pixel & 0xFF), 255]
    }
    guard let picture = Picture(width: width, height: height, rgba: rgba) else {
      preconditionFailure("the garden is \(width) by \(height) pixels")
    }
    return picture
  }

  private mutating func garden() {
    let sky: [UInt32] = [
      0x1F2A55, 0x28336A, 0x35407C, 0x4A4C8A, 0x6A5A94, 0x8E6A98, 0xB57C92, 0xD99485,
    ]
    for row in 0..<Self.height { fill(0, row, Self.width, 1, sky[min(row / 3, 7)]) }
    for (x, y) in [(1, 7), (9, 1), (29, 3), (32, 9), (25, 0)] {
      fill(x, y, 1, 1, 0xE8E6FF)
    }
    fill(3, 2, 2, 4, 0xFFF3C4)
    fill(2, 3, 4, 2, 0xFFF3C4)
    // The grass, the trunk with its shade, and the crown.
    fill(0, 24, Self.width, 4, 0x3E7D43)
    fill(0, 24, Self.width, 1, 0x57A05A)
    fill(14, 11, 6, 14, 0x7A4E2F)
    fill(18, 11, 2, 14, 0x5F3B23)
    fill(13, 24, 8, 1, 0x5F3B23)
    fill(1, 13, 14, 1, 0x7A4E2F)
    disc(17, 8, 13, 6, 0x2F6B3C)
    disc(12, 6, 7, 4, 0x3F8549)
    disc(22, 5, 7, 4, 0x3F8549)
    disc(17, 3, 7, 3, 0x57A05A)
  }

  private mutating func house(_ job: TreehouseJob) {
    func stands(_ step: TreehouseJob.Step) -> Bool { job.status(of: step) == .done }
    if stands(.floor) {
      fill(7, 16, 21, 1, 0xD9A05B)
      fill(7, 17, 21, 1, 0x9C6B38)
    }
    if stands(.walls) {
      fill(10, 9, 15, 7, 0xC98B4E)
      for row in [10, 12, 14] { fill(10, row, 15, 1, 0xB87A40) }
      fill(12, 11, 3, 5, 0x5F3B23)
      fill(18, 10, 4, 4, job.isDone ? 0xFFD95A : 0x35407C)
      fill(18, 12, 4, 1, 0xF1E4CE)
    }
    if stands(.roof) {
      for row in 0..<5 {
        fill(
          13 - row, 5 + row, 9 + row * 2, 1, row.isMultiple(of: 2) ? 0xD6493F : 0xB83A34)
      }
    }
    if stands(.way) { way(job.plan.way) }
    if stands(.furnish) { furnish(job.plan) }
    if stands(.name) {
      fill(17, 0, 1, 6, 0xF1E4CE)
      fill(18, 0, 5, 3, 0xFFC53D)
      fill(19, 1, 3, 1, 0x9C6B38)
    }
  }

  private mutating func way(_ way: TreehousePlan.Way?) {
    switch way {
    case .stairs:
      for step in 0..<4 {
        fill(8 + (step % 2) * 2, 22 - step * 2, 3, 1, 0xF1E4CE)
      }
      fill(10, 17, 1, 7, 0xD9A05B)
    case .lift:
      fill(9, 17, 1, 4, 0xF1E4CE)
      fill(7, 21, 5, 3, 0xE0A63C)
      fill(7, 22, 5, 1, 0xB87A40)
    case .ladder, nil:
      fill(8, 17, 1, 7, 0xF1E4CE)
      fill(11, 17, 1, 7, 0xF1E4CE)
      for row in [18, 20, 22] { fill(9, row, 2, 1, 0xD9A05B) }
    }
  }

  private mutating func furnish(_ plan: TreehousePlan) {
    if plan.things.contains(.hammock) {
      fill(20, 18, 1, 1, 0xF1E4CE)
      fill(26, 18, 1, 1, 0xF1E4CE)
      fill(21, 19, 5, 1, 0x4FC3C7)
      fill(22, 20, 3, 1, 0x2E9AA0)
    }
    if plan.things.contains(.telescope) {
      fill(26, 14, 1, 2, 0xC9D1DC)
      fill(25, 13, 2, 1, 0xF2C14E)
      fill(27, 12, 2, 1, 0xF2C14E)
    }
    if plan.things.contains(.tin) {
      fill(8, 14, 2, 2, 0xE4572E)
      fill(8, 14, 2, 1, 0xF1E4CE)
    }
    if plan.things.contains(.slide) {
      for row in 0..<7 { fill(27 + row / 2, 16 + row, 2, 2, 0xE86FA0) }
      switch plan.landing {
      case .pond: fill(27, 24, 7, 2, 0x4FA3E0)
      case .trampoline:
        fill(28, 23, 6, 1, 0x1C1E2A)
        fill(28, 24, 1, 2, 0xC9D1DC)
        fill(33, 24, 1, 2, 0xC9D1DC)
      case .leaves, nil:
        fill(28, 24, 6, 1, 0xE0803C)
        fill(30, 23, 3, 1, 0xF2A65A)
      }
    }
  }

  private mutating func owl() {
    fill(2, 9, 4, 4, 0x8A6A4A)
    fill(2, 8, 1, 1, 0x8A6A4A)
    fill(5, 8, 1, 1, 0x8A6A4A)
    fill(3, 11, 2, 2, 0xD8BE96)
    fill(2, 9, 1, 1, 0xFFD95A)
    fill(5, 9, 1, 1, 0xFFD95A)
    fill(3, 10, 2, 1, 0xF2A65A)
  }

  /// Twig, where the step is done: his hammer goes up and down with the beats, and he lies on
  /// his back when something went wrong.
  private mutating func twig(_ job: TreehouseJob) {
    let (steel, shade, eye): (UInt32, UInt32, UInt32) = (0xC9D1DC, 0x8C97A8, 0x35E0E8)
    if job.mishap != nil {
      fill(1, 21, 3, 4, steel)
      fill(2, 22, 1, 1, 0xE4572E)
      fill(2, 24, 1, 1, 0xE4572E)
      fill(4, 22, 3, 3, shade)
      fill(7, 22, 2, 1, steel)
      fill(7, 24, 2, 1, steel)
      return
    }
    let (x, y) =
      switch job.step {
      case .ask, .way: (2, 18)
      case .floor: (4, 18)
      case .walls: (23, 10)
      case .roof: (21, 3)
      case .furnish, .name, .owl: (23, 10)
      }
    fill(x + 1, y - 1, 1, 1, 0xE4572E)
    fill(x, y, 4, 3, steel)
    fill(x, y + 1, 1, 1, eye)
    fill(x + 2, y + 1, 1, 1, eye)
    fill(x, y + 3, 4, 2, shade)
    fill(x, y + 5, 1, 1, steel)
    fill(x + 3, y + 5, 1, 1, steel)
    if job.isWorking {
      let hand = job.beat.isMultiple(of: 2) ? y + 1 : y + 3
      fill(x + 4, hand, 1, 1, 0xD9A05B)
      fill(x + 5, hand - 1, 1, 3, 0x3A3F52)
    }
  }

  private mutating func fill(
    _ x: Int, _ y: Int, _ width: Int, _ height: Int, _ color: UInt32
  ) {
    for row in max(y, 0)..<min(y + height, Self.height) {
      for column in max(x, 0)..<min(x + width, Self.width) {
        pixels[row * Self.width + column] = color
      }
    }
  }

  private mutating func disc(
    _ x: Int, _ y: Int, _ across: Int, _ down: Int, _ color: UInt32
  ) {
    let (wide, tall) = (2 * across + 1, 2 * down + 1)
    for row in -down...down {
      for column in -across...across
      where (2 * column * tall) * (2 * column * tall)
        + (2 * row * wide) * (2 * row * wide) <= wide * tall * wide * tall
      {
        fill(x + column, y + row, 1, 1, color)
      }
    }
  }
}
