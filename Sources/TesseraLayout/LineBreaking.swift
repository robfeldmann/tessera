/// How children are broken into lines that fit a width.
///
/// A child joins the line it follows while the line, with that child, still fits; a child
/// that does not fit starts a line of its own, and a line always takes its first child, so
/// nothing is dropped and a child wider than the line is alone on it.
package enum LineBreaking {
  /// The range of children each line holds, for `count` children.
  ///
  /// `Line` is what a layout tracks about the line it is filling: `empty` for a new line,
  /// `add` records a child that joined, and `joins` says whether the child at `index` still
  /// fits the line as it stands. `joins` is asked only for a line that holds a child.
  package static func ranges<Line>(
    count: Int,
    empty: Line,
    joins: (_ index: Int, _ line: Line) -> Bool,
    add: (_ index: Int, _ line: inout Line) -> Void
  ) -> [Range<Int>] {
    var ranges: [Range<Int>] = []
    var start = 0
    var line = empty
    for index in 0..<count {
      if index > start, joins(index, line) == false {
        ranges.append(start..<index)
        start = index
        line = empty
      }
      add(index, &line)
    }
    if start < count {
      ranges.append(start..<count)
    }
    return ranges
  }

  /// The lines of children that are `widths` cells wide, `spacing` cells apart, in lines of
  /// at most `available` cells (`nil` for no limit).
  package static func ranges(widths: [Int], spacing: Int, available: Int?) -> [Range<Int>]
  {
    ranges(
      count: widths.count,
      empty: (used: 0, children: 0),
      joins: { index, line in
        guard let available else {
          return true
        }
        return line.used + spacing + widths[index] <= available
      },
      add: { index, line in
        line.used += (line.children == 0 ? 0 : spacing) + widths[index]
        line.children += 1
      })
  }
}
