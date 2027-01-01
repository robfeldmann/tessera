import TesseraLayout
import Testing

@Suite
struct SpaceResolverTests {
  @Test
  func `items in an unknown length keep their ideals`() {
    let items = [
      SpaceItem.range(minimum: 1, ideal: 4, maximum: nil, priority: 0), .fixed(2),
    ]

    #expect(SpaceResolver.resolve(available: nil, items: items) == [4, 2])
  }

  @Test
  func `spare cells go to the highest priority up to its caps, the odd ones first`() {
    let items = [
      SpaceItem.range(minimum: 0, ideal: 1, maximum: 3, priority: 1),
      .fixed(1),
      .range(minimum: 0, ideal: 1, maximum: nil, priority: 0),
      .range(minimum: 0, ideal: 1, maximum: nil, priority: 0),
    ]

    #expect(SpaceResolver.resolve(available: 5, items: items) == [2, 1, 1, 1])
    #expect(SpaceResolver.resolve(available: 9, items: items) == [3, 1, 3, 2])
  }

  @Test
  func `short cells come from the lowest priority down to its floors, the odd ones last`()
  {
    let items = [
      SpaceItem.range(minimum: 1, ideal: 4, maximum: nil, priority: 0),
      .fixed(1),
      .range(minimum: 1, ideal: 4, maximum: nil, priority: 0),
      .range(minimum: 2, ideal: 4, maximum: nil, priority: 1),
    ]

    #expect(SpaceResolver.resolve(available: 10, items: items) == [3, 1, 2, 4])
    #expect(SpaceResolver.resolve(available: 6, items: items) == [1, 1, 1, 3])
    #expect(SpaceResolver.resolve(available: 0, items: items) == [1, 1, 1, 2])
  }

  @Test
  func `ideals whose sum overflows shrink, and none goes below its floor`() {
    let endless = SpaceItem.range(minimum: 0, ideal: .max, maximum: nil, priority: 0)

    // The sum stops at `Int.max`, so that is what the one item left to shrink gives up.
    #expect(
      SpaceResolver.resolve(available: 0, items: [endless, .fixed(2)]) == [0, 2])
    let shared = SpaceResolver.resolve(available: 10, items: [endless, endless])
    #expect(shared.allSatisfy { (0..<Int.max).contains($0) })
  }
}
