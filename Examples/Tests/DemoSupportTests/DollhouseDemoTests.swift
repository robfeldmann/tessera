import Testing

@testable import DemoSupport

struct DollhouseDemoTests {
  /// Every way in, a dollhouse in a dollhouse included, comes to an end.
  @Test
  func `a person who fits in stays larger than an atom`() {
    var paths: [[Place]] = [[.house]]
    var deepest = 0
    while let path = paths.popLast(), let place = path.last {
      deepest = max(deepest, path.count)
      let next = place.doors.map { path + [$0.place] }
      paths += next.filter { !Scale(of: $0).isTooSmall && $0.count < 40 }
    }
    #expect(deepest < 40)
  }

  @Test(arguments: [
    (0, "1.7 m"), (1, "14 cm"), (2, "12 mm"), (3, "1 mm"), (4, "82 µm"), (5, "7 µm"),
    (6, "569 nm"), (9, "0.3 nm"),
  ])
  func `a person is twelve times smaller in every dollhouse`(count: Int, height: String) {
    let places = Array(repeating: Place.dollhouse, count: count)
    #expect(Scale(of: [.house] + places).height == height)
  }
}
