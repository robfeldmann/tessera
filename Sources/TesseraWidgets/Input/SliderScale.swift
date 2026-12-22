/// One thumb of a slider: the only thumb of a single value is the low one.
enum SliderThumb: String, Equatable, Sendable {
  case high
  case low
}

/// A thumb under a held press.
struct SliderHold: Equatable, Sendable {
  /// The program's value when the press landed, as the slider draws it.
  let base: SliderValue
  /// The value the thumbs stand on.
  var value: SliderValue
  /// The thumb the pointer holds; `nil` while two thumbs on one cell wait for the pointer
  /// to leave them, which says which of them it takes.
  var thumb: SliderThumb?
}

/// The arithmetic of a slider: the values its increments allow between the bounds, the cell
/// of a track each value stands on, and how two thumbs meet.
struct SliderScale: Equatable, Sendable {
  let lowerBound: Double
  let upperBound: Double
  /// What the value moves by.
  let step: Double
  /// The decimal places that write every value the slider takes.
  let decimals: Int
  /// How many increments the highest value a thumb takes lies above the lower bound.
  let lastIndex: Int

  /// The power of ten that ``decimals`` places shift a value by.
  private let shift: Double

  var span: Double { upperBound - lowerBound }

  /// The scale between the ends of `bounds`, 0 to 100 without or where their span is not
  /// finite. `step` defaults to a hundredth of the span's order of magnitude.
  init(bounds: SliderBounds? = nil, step: Double? = nil) {
    var lower = bounds?.lowerBound ?? 0
    var upper = bounds?.upperBound ?? 100
    if !(upper - lower).isFinite {
      (lower, upper) = (0, 100)
    }
    lowerBound = lower
    upperBound = max(lower, upper)
    let span = upperBound - lower
    if let step, step.isFinite, step > 0 {
      self.step = step
    } else {
      self.step = span > 0 ? Self.magnitude(of: span) / 100 : 1
    }
    decimals = max(Self.decimalPlaces(of: self.step), Self.decimalPlaces(of: lower))
    var shift = 1.0
    for _ in 0..<decimals {
      shift *= 10
    }
    self.shift = shift
    // The tolerance keeps a span that is a whole number of increments from losing its last
    // one to floating point, as 1 / 0.1 could.
    lastIndex = Int(min((span / self.step + 1e-9).rounded(.down), 1e12))
  }

  /// The power of ten at or below `value`, which is positive.
  private static func magnitude(of value: Double) -> Double {
    var magnitude = 1.0
    while magnitude * 10 <= value {
      magnitude *= 10
    }
    while magnitude > value {
      magnitude /= 10
    }
    return magnitude
  }

  private static func decimalPlaces(of value: Double) -> Int {
    var shifted = value
    var places = 0
    while places < 12, abs(shifted - shifted.rounded()) > max(1, abs(shifted)) * 1e-9 {
      shifted *= 10
      places += 1
    }
    return places
  }

  /// The value `index` increments above the lower bound, kept within the slider.
  func value(at index: Int) -> Double {
    let index = min(max(index, 0), lastIndex)
    let raw = lowerBound + Double(index) * step
    let shifted = raw * shift
    // Rounding in the shifted form gives the double nearest the written value: 0.7, not
    // 0.7000000000000001.
    return abs(shifted) < 1e15 ? shifted.rounded() / shift : raw
  }

  /// The increment whose value is nearest `value`.
  func index(of value: Double) -> Int {
    let index = ((value - lowerBound) / step).rounded()
    guard index > 0 else {
      return 0
    }
    return index < Double(lastIndex) ? Int(index) : lastIndex
  }

  /// `value` moved to the nearest value the slider takes.
  func snapped(_ value: Double) -> Double {
    self.value(at: index(of: value))
  }

  /// `value` with each of its numbers moved to the nearest value the slider takes.
  func normalized(_ value: SliderValue) -> SliderValue {
    switch value {
    case .single(let number):
      .single(snapped(number))
    case .range(let range):
      .range(snapped(range.lowerBound)...snapped(range.upperBound))
    }
  }

  /// The cell of a track `width` cells wide nearest `value`.
  func cell(of value: Double, width: Int) -> Int {
    guard width > 1, span > 0 else {
      return 0
    }
    let fraction = min(max((value - lowerBound) / span, 0), 1)
    return Int((fraction * Double(width - 1)).rounded(.toNearestOrEven))
  }

  /// The number `cell` of a track `width` cells wide stands for, before it moves to a value
  /// the slider takes; a cell past an end stands for that end.
  private func position(atCell cell: Int, width: Int) -> Double {
    guard width > 1 else {
      return lowerBound
    }
    let cell = min(max(cell, 0), width - 1)
    return lowerBound + Double(cell) / Double(width - 1) * span
  }

  /// The value a pointer on `cell` of a track `width` cells wide asks for.
  func value(atCell cell: Int, width: Int) -> Double {
    snapped(position(atCell: cell, width: width))
  }

  /// The thumb a press on `cell` takes: the nearest one; from two as near, the one on the
  /// pointer's side of their middle, else `active`; and `nil` on the one cell both stand on.
  func thumb(
    atCell cell: Int, width: Int, of value: SliderValue, active: SliderThumb
  ) -> SliderThumb? {
    guard case .range(let range) = value else {
      return .low
    }
    let low = self.cell(of: range.lowerBound, width: width)
    let high = self.cell(of: range.upperBound, width: width)
    if low == high {
      return cell < low ? .low : cell > low ? .high : nil
    }
    let toLow = abs(cell - low)
    let toHigh = abs(cell - high)
    if toLow != toHigh {
      return toLow < toHigh ? .low : .high
    }
    let pointer = position(atCell: cell, width: width)
    let middle = (range.lowerBound + range.upperBound) / 2
    return pointer < middle ? .low : pointer > middle ? .high : active
  }

  /// `hold` with its thumb following the pointer to `cell` of a track `width` cells wide.
  /// On the cell the thumb was pressed away from, it takes its value from before the press
  /// exactly, which a track with fewer cells than values could not otherwise reach.
  func dragging(_ hold: SliderHold, toCell cell: Int, width: Int) -> SliderHold {
    var hold = hold
    if hold.thumb == nil {
      let target = value(atCell: cell, width: width)
      if target > hold.value[.high] {
        hold.thumb = .high
      } else if target < hold.value[.low] {
        hold.thumb = .low
      }
    }
    guard let thumb = hold.thumb else {
      return hold
    }
    let base = hold.base[thumb]
    let target =
      cell == self.cell(of: base, width: width)
      ? base : value(atCell: cell, width: width)
    hold.value = hold.value.moving(thumb, to: target)
    return hold
  }

  /// The cells of a track `width` cells wide that hold a tick, lowest first; none where any
  /// two would stand closer than two cells. Without `ticks`, a slider that `marksSteps`
  /// puts one at every increment while there are no more than 40.
  func tickCells(_ ticks: SliderTicks?, marksSteps: Bool, width: Int) -> [Int] {
    var values: [Double] = []
    switch ticks ?? (marksSteps && lastIndex <= 40 ? .everyStep : .hidden) {
    case .at(let listed):
      values = listed.filter { $0 >= lowerBound && $0 <= upperBound }.sorted()
    case .divisions(let count):
      // More parts than cells would crowd, whatever their number.
      if count > 0, count <= width {
        values = (0...count).map { lowerBound + span * Double($0) / Double(count) }
      }
    case .everyStep:
      if lastIndex <= 100 {
        values = (0...lastIndex).map { value(at: $0) }
      }
    case .hidden:
      break
    }
    var cells: [Int] = []
    var previous: Double?
    for value in values where value != previous {
      previous = value
      let cell = cell(of: value, width: width)
      if let last = cells.last, cell - last < 2 {
        return []
      }
      cells.append(cell)
    }
    return cells
  }
}

extension SliderValue {
  /// This value with `thumb` at `target`; a range's thumb stops at the other one.
  func moving(_ thumb: SliderThumb, to target: Double) -> Self {
    switch self {
    case .single:
      .single(target)
    case .range(let range):
      if thumb == .low {
        .range(min(target, range.upperBound)...range.upperBound)
      } else {
        .range(range.lowerBound...max(target, range.lowerBound))
      }
    }
  }

  /// Where `thumb` stands; a single value's one number, whichever thumb is asked for.
  subscript(_ thumb: SliderThumb) -> Double {
    switch self {
    case .single(let value): value
    case .range(let range): thumb == .low ? range.lowerBound : range.upperBound
    }
  }
}
