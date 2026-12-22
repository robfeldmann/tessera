import TesseraTerminalCore

@testable import TesseraWidgets

/// A text and its editing state, written as one string: `|` is the caret and `^` the other
/// end of the selection.
struct MarkedText {
  var text: String
  var state: TextEditState
  var rules: TextEditRules
  var outcome: TextEditOutcome?

  /// The text with the caret and, when something is selected, the anchor marked in it.
  var marked: String {
    var marked = text
    var marks: [(offset: Int, mark: Character)] = [(state.cursor, "|")]
    if state.anchor != state.cursor {
      marks.append((state.anchor, "^"))
    }
    for (offset, mark) in marks.sorted(by: { $0.offset > $1.offset }) {
      marked.insert(mark, at: marked.index(atUTF8: offset))
    }
    return marked
  }

  /// Where the caret stands, in cells from the start of the text.
  var position: TerminalPosition {
    TextEditLayout(text, lines: rules.lines).position(of: state)
  }

  init(_ marked: String, rules: TextEditRules = TextEditRules()) {
    text = String(
      String.UnicodeScalarView(marked.unicodeScalars.filter { $0 != "|" && $0 != "^" }))
    state = TextEditState(text: text)
    self.rules = rules
    let caretMark = UInt8(ascii: "|")
    let anchorMark = UInt8(ascii: "^")
    let cursor = marked.utf8.filter { $0 != anchorMark }.firstIndex(of: caretMark)
    let anchor = marked.utf8.filter { $0 != caretMark }.firstIndex(of: anchorMark)
    if let cursor {
      state.select(anchor: anchor ?? cursor, cursor: cursor, in: text)
    }
  }

  mutating func perform(_ command: TextEditCommand) {
    outcome = state.perform(command, on: &text, rules: rules)
  }

  /// What `command` makes of the text.
  func performing(_ command: TextEditCommand) -> String {
    var copy = self
    copy.perform(command)
    return copy.marked
  }
}
