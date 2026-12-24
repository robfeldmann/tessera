import Testing

@testable import TesseraWidgets

/// What each command makes of a code of six cells. The caret stands before the character of
/// the active cell, and after a code that is not full when its first empty cell is active.
@Suite(.timeLimit(.minutes(1)))
struct TextEditCodeTests {
  private static let rules = TextEditRules(codeLength: 6)

  @Test(arguments: [
    ("12|", "3", "123|"),
    ("1|234", "9", "19|34"),
    ("12345|", "6", "12345|6"),
    // The last cell stays active, so typing goes on replacing it.
    ("12345|6", "7", "12345|7"),
    // A caret set after a full code stands on its last cell.
    ("123456|", "7", "12345|7"),
    ("12|", " ", "12|"),
    ("12|", "-", "12|"),
    ("|", "é", "é|"),
  ])
  func `a letter or digit replaces the active cell and any other changes nothing`(
    before: String, typed: String, after: String
  ) {
    #expect(MarkedText(before, rules: Self.rules).performing(.insert(typed)) == after)
  }

  @Test
  func `a fullwidth letter or digit is kept plain and another wide one not at all`() {
    let code = MarkedText("9|", rules: Self.rules)

    #expect(code.performing(.insert("４Ａ好")) == "94A|")
    #expect(code.performing(.paste("好ａ－１ア")) == "a1|")
  }

  @Test(arguments: [
    ("123 456", "12345|6"),
    ("123-456\n", "12345|6"),
    ("5550001234", "55500|0"),
    ("12", "12|"),
    (" - ", "9|87"),
  ])
  func `a paste is the whole code, without what no code is spelled with`(
    pasted: String, after: String
  ) {
    #expect(MarkedText("9|87", rules: Self.rules).performing(.paste(pasted)) == after)
  }

  @Test(arguments: [
    ("123|", TextEditMovement.characterBack, "12|"),
    ("1|23", .characterBack, "1|3"),
    ("12345|6", .characterBack, "12345|"),
    ("123456|", .characterBack, "12345|"),
    ("|123", .characterBack, "|23"),
    ("|", .characterBack, "|"),
    ("1|23", .characterForward, "1|3"),
    ("123|", .characterForward, "123|"),
    ("12|34", .textStart, "|34"),
    ("123456|", .textStart, "|6"),
    ("12|34", .textEnd, "12|"),
  ])
  func `a deletion closes the cells up`(
    before: String, movement: TextEditMovement, after: String
  ) {
    #expect(MarkedText(before, rules: Self.rules).performing(.delete(movement)) == after)
  }

  @Test(arguments: [
    ("123456|", TextEditMovement.characterBack, "1234|56"),
    ("|12", .characterBack, "|12"),
    ("1|2", .characterForward, "12|"),
    ("12|", .characterForward, "12|"),
    ("12345|6", .characterForward, "12345|6"),
    ("123|", .textStart, "|123"),
    ("|123", .textEnd, "123|"),
    ("|123456", .textEnd, "12345|6"),
  ])
  func `the active cell goes from the first to the first empty one or the last`(
    before: String, movement: TextEditMovement, after: String
  ) {
    var field = MarkedText(before, rules: Self.rules)
    field.perform(.move(movement, extending: false))
    #expect(field.marked == after)
    #expect(field.outcome == .handled)
  }

  @Test
  func `filling the last cell is an edit and submits nothing`() {
    var field = MarkedText("12345|", rules: Self.rules)
    field.perform(.insert("6"))
    #expect(field.outcome == .edited(replacing: 0..<5))
    field.perform(.insert("6"))
    #expect(field.outcome == .handled)
  }

  @Test
  func `a press activates its cell, or the first empty one`() {
    var field = MarkedText("123|", rules: Self.rules)
    let cells = (0..<6).map { cell in
      field.state.activate(cell: cell, in: field.text, length: 6)
      return field.state.activeCell(in: field.text, length: 6)
    }
    #expect(cells == [0, 1, 2, 3, 3, 3])
  }
}
