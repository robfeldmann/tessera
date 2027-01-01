@_spi(Kinds) import TesseraCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

private func scale(
  _ bounds: ClosedRange<Double>, step: Double? = nil
) -> SliderScale {
  SliderScale(bounds: SliderBounds(bounds), step: step)
}

private func hold(_ value: SliderValue, thumb: SliderThumb?) -> SliderHold {
  SliderHold(base: value, value: value, thumb: thumb)
}

@Suite(.timeLimit(.minutes(1)))
struct SliderScaleTests {
  @Test(arguments: [
    (0.0...100.0, 1.0), (0.0...1.0, 0.01), (0.0...2_000.0, 10.0), (0.0...0.0, 1.0),
  ])
  func `without a step, it moves by the span's power of ten divided by a hundred`(
    bounds: ClosedRange<Double>, step: Double
  ) {
    #expect(scale(bounds).step == step)
  }

  @Test(arguments: [
    (-5.0, 0.0), (0.0, 0.0), (4.4, 3.0), (4.6, 6.0), (10.0, 9.0), (99.0, 9.0),
  ])
  func `takes only steps from the lower bound where they do not divide the span`(
    value: Double, snapped: Double
  ) {
    let scale = scale(0...10, step: 3)

    #expect(scale.snapped(value) == snapped)
    #expect(scale.value(at: scale.lastIndex) == 9)
  }

  @Test(arguments: [(7, 0.7), (3, 0.3), (10, 1.0)])
  func `writes a fractional step's values without rounding error`(
    index: Int, value: Double
  ) {
    #expect(scale(0...1, step: 0.1).value(at: index) == value)
    #expect(scale(1...2, step: 0.05).value(at: 9) == 1.45)
  }

  @Test
  func `holds one value where the bounds meet`() {
    let scale = scale(5...5)

    #expect(scale.snapped(100) == 5)
    #expect(scale.cell(of: 5, width: 20) == 0)
    #expect(scale.value(atCell: 19, width: 20) == 5)
    #expect(scale.value(at: 1) == 5)
  }

  @Test
  func `puts both numbers of a range within the bounds`() {
    #expect(scale(0...10, step: 1).normalized(.range(-4...40)) == .range(0...10))
    #expect(scale(0...10, step: 1).normalized(.single(2.6)) == .single(3))
  }

  @Test
  func `a track one cell wide holds the lower bound`() {
    let scale = scale(10...20, step: 1)

    #expect(scale.cell(of: 20, width: 1) == 0)
    #expect(scale.value(atCell: 0, width: 1) == 10)
    #expect(scale.value(atCell: 5, width: 0) == 10)
  }

  @Test(arguments: [
    (0, 0, 0.0), (10, 10, 100.0), (3, 3, 30.0), (-2, 0, 0.0), (14, 10, 100.0),
  ])
  func `maps cells to values and back, past an end to that end`(
    cell: Int, drawn: Int, value: Double
  ) {
    let scale = scale(0...100, step: 1)

    #expect(scale.value(atCell: cell, width: 11) == value)
    #expect(scale.cell(of: value, width: 11) == drawn)
  }

  @Test(arguments: [
    (SliderThumb.low, 90.0, 60.0...60.0), (.high, 10.0, 40.0...40.0),
    (.low, 10.0, 10.0...60.0),
  ])
  func `stops a thumb at the other`(
    thumb: SliderThumb, target: Double, range: ClosedRange<Double>
  ) {
    #expect(SliderValue.range(40...60).moving(thumb, to: target) == .range(range))
  }

  @Test
  func `takes the nearest thumb, and between two as near the one on the pointer's side`()
  {
    let scale = scale(0...10, step: 1)
    let range = SliderValue.range(3...7)
    func thumb(_ cell: Int, active: SliderThumb) -> SliderThumb? {
      scale.thumb(atCell: cell, width: 11, of: range, active: active)
    }

    #expect(thumb(4, active: .high) == .low)
    #expect(thumb(6, active: .low) == .high)
    #expect(thumb(5, active: .low) == .low)
    #expect(thumb(5, active: .high) == .high)
    #expect(
      scale.thumb(atCell: 2, width: 5, of: .range(3...8), active: .high) == .low)
  }

  @Test(arguments: [(1, SliderThumb.low, 1.0...5.0), (8, SliderThumb.high, 5.0...8.0)])
  func `takes the thumb on the side a drag leaves two on one cell`(
    cell: Int, thumb: SliderThumb, range: ClosedRange<Double>
  ) {
    let scale = scale(0...10, step: 1)
    let value = SliderValue.range(5...5)

    #expect(scale.thumb(atCell: 5, width: 11, of: value, active: .low) == nil)
    let dragged = scale.dragging(hold(value, thumb: nil), toCell: cell, width: 11)
    #expect(dragged.thumb == thumb)
    #expect(dragged.value == .range(range))
  }

  @Test
  func `keeps the exact value on the cell the thumb was pressed from`() {
    let scale = scale(0...100, step: 1)
    let held = hold(.single(72), thumb: .low)
    let cell = scale.cell(of: 72, width: 17)

    #expect(scale.value(atCell: cell, width: 17) != 72)
    #expect(scale.dragging(held, toCell: cell, width: 17).value == .single(72))
  }

  @Test
  func `reads a drag against the track's width when it comes`() {
    let scale = scale(0...100, step: 1)
    let narrow = scale.dragging(hold(.single(0), thumb: .low), toCell: 10, width: 11)
    let wide = scale.dragging(narrow, toCell: 10, width: 41)

    #expect(narrow.value == .single(100))
    #expect(wide.value == .single(25))
  }

  @Test(arguments: [
    (SliderTicks?.none, true, 41, [0, 4, 8, 12, 16, 20, 24, 28, 32, 36, 40]),
    (nil, false, 41, []),
    (.divisions(4), false, 41, [0, 10, 20, 30, 40]),
    (.at([5, -1, 0, 5]), false, 41, [0, 20]),
    (.everyStep, false, 11, []),
    (.divisions(40), false, 41, []),
    (.hidden, true, 41, []),
  ])
  func `draws ticks where they stand two cells apart, and none otherwise`(
    ticks: SliderTicks?, marksSteps: Bool, width: Int, cells: [Int]
  ) {
    #expect(
      scale(0...10, step: 1).tickCells(ticks, marksSteps: marksSteps, width: width)
        == cells)
  }

  @Test
  func `marks every step of an accent track only while there are no more than 40`() {
    #expect(
      scale(0...40, step: 1).tickCells(nil, marksSteps: true, width: 101).count == 41)
    #expect(scale(0...41, step: 1).tickCells(nil, marksSteps: true, width: 101).isEmpty)
  }

  @Test
  func `draws a tick at every step for as long as they stand two cells apart`() {
    let steps = scale(0...200, step: 1)

    #expect(steps.tickCells(.everyStep, marksSteps: false, width: 401).count == 201)
    #expect(steps.tickCells(.everyStep, marksSteps: false, width: 400).isEmpty)
  }

  @Test
  func `never passes a bound that has more decimals than a value keeps`() {
    let turn = scale(-Double.pi...Double.pi)

    #expect(turn.value(at: 0) == -Double.pi)
    #expect(turn.normalized(.single(-4)) == .single(-Double.pi))
  }

  @Test
  func `moves by increments far below one`() {
    #expect(scale(0...1e-6, step: 1e-9).value(at: 1) == 1e-9)
  }

  @Test(arguments: [
    (0.0...1.0, 0.05, 2), (0.0...1.0, 1.0 / 3, 2), (0.5...10.0, 1.0, 1),
    (-Double.pi...Double.pi, Double?.none, 2), (0.0...1e-6, 1e-9, 9),
  ])
  func `writes a value with the decimals its increment needs`(
    bounds: ClosedRange<Double>, step: Double?, decimals: Int
  ) {
    #expect(scale(bounds, step: step).shownDecimals == decimals)
  }

  @Test(arguments: [
    (SliderFormat?.none, "px", 0, 13.0, "13 px"), (nil, "%", 0, 72, "72%"),
    (.number, nil, 2, 0.5, "0.5"), (nil, nil, 2, 1.0, "1"), (nil, nil, 1, -0.3, "-0.3"),
    (.percent, nil, 2, 0.9, "90%"), (.percent, nil, 3, 0.125, "12.5%"),
    (.duration, nil, 0, 200, "200 ms"), (.duration, nil, 0, 1_200, "1.2 s"),
    (.duration, nil, 0, 90_000, "1 min 30 s"), (.duration, nil, 0, 0, "0"),
  ])
  func `writes a number as its format and unit say`(
    format: SliderFormat?, unit: String?, decimals: Int, value: Double, text: String
  ) {
    let words = SliderText(
      format: format, unit: unit, decimals: decimals, units: Wording().units, point: ".")
    #expect(words(value) == text)
  }
}
