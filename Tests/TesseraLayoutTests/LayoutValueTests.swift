import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

/// A value that may be `nil`, and that a child which sets none has all the same.
private enum GapKey: LayoutValueKey {
  static let defaultValue: Int? = 5
}

private final class Readings {
  var gaps: [Int?] = []
}

/// A layout that notes the gap each of its children has.
private struct GapReader: Layout {
  let readings: Readings

  func sizeThatFits(
    _ proposal: ProposedSize, subviews: Subviews
  ) -> TerminalSize {
    readings.gaps = subviews.map { $0[GapKey.self] }
    return TerminalSize(columns: 1, rows: 1)
  }

  func placeSubviews(
    in bounds: Rect, proposal: ProposedSize, subviews: Subviews
  ) {}
}

@MainActor
@Test
func `a child that sets no layout value has the default of an optional key`() {
  let readings = Readings()
  let graph = ViewGraph(
    root: {
      GapReader(readings: readings) {
        TextRows("a")
        TextRows("b").layoutValue(key: GapKey.self, value: 3)
        TextRows("c").layoutValue(key: GapKey.self, value: nil)
      }
    },
    size: TerminalSize(columns: 4, rows: 4))

  graph.layoutIfNeeded()

  #expect(readings.gaps == [5, 3, nil])
}
