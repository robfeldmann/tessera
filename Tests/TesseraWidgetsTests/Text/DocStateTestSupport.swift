@_spi(Kinds) @testable import TesseraWidgets

extension DocState {
  /// The text of the word at the reading position.
  var here: String? { word.map { text($0.range) } }

  var selected: String? { selection.map { text($0.range) } }

  /// Lays each line of the source out as a row, with a cell for each UTF-16 unit.
  mutating func layOutLines(height: Int = 100, rowsInView: Range<Int>? = nil) {
    var starts = [0]
    var headings: [Int] = []
    for (row, line) in source.split(separator: "\n", omittingEmptySubsequences: false)
      .enumerated()
    {
      if line.hasPrefix("#") {
        headings.append(row)
      }
      starts.append(starts[row] + line.utf16.count + 1)
    }
    var row = 0
    let words = words.map { word in
      while starts[row + 1] <= word.lowerBound {
        row += 1
      }
      return DocLayout.Word(
        range: word, row: row,
        columns: word.lowerBound - starts[row]..<word.upperBound - starts[row])
    }
    layOut(
      DocLayout(
        words: words, rowCount: starts.count - 1, headings: headings, height: height,
        rowsInView: rowsInView ?? 0..<height))
  }

  /// Moves right until the position is on `word`.
  mutating func go(to word: String) {
    while here != word, move(.right).isHandled {}
  }

  func text(_ range: Range<Int>) -> String {
    String(decoding: Array(source.utf16)[range], as: UTF16.self)
  }
}
