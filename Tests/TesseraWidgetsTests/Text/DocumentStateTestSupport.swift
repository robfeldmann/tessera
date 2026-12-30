import TesseraTerminalCore
import TesseraTerminalInput

@testable import TesseraCore
@_spi(Kinds) @testable import TesseraWidgets

extension DocumentState {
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
      return DocumentLayout.Word(
        range: word, row: row,
        columns: word.lowerBound - starts[row]..<word.upperBound - starts[row])
    }
    layOut(
      DocumentLayout(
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

// MARK: - Editing

extension DocumentState {
  var caret: Int? { editing?.caret(in: source) }

  /// Lays the source out in rows of ten cells, with one more for the caret.
  mutating func layOutSource(height: Int? = nil) {
    layOutSource(
      in: DocumentSourceRoom(
        columns: 11, maxRows: height, rowsInView: 0..<(height ?? 100)))
  }

  mutating func send(
    _ code: KeyCode, _ modifiers: Modifiers = []
  ) -> DocumentOutcome {
    send(event(for: .key(Key(code: code, modifiers: modifiers))))
  }

  mutating func send(_ event: DescribedEvent?) -> DocumentOutcome {
    guard let event else {
      return .passed
    }
    var host = HostRequests(node: .root, copyLimit: 1_000)
    return receive(event, asking: &host)
  }

  @discardableResult
  mutating func undo() -> DocumentOutcome {
    send(.character("z"), [.control, .shift])
  }

  @discardableResult
  mutating func type(_ text: String) -> [DocumentOutcome] {
    text.map { send(.character($0)) }
  }
}
