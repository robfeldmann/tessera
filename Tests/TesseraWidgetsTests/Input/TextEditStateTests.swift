import TesseraTerminalCore
import Testing

@testable import TesseraWidgets

/// What each command makes of a text, with no terminal and no view.
@Suite(.timeLimit(.minutes(1)))
struct TextEditStateTests {
  private static let family = "👩‍👩‍👧"
  private static let accented = "e\u{301}"
  private static let several = TextEditRules(lines: .multiple)
  private static let code = TextEditRules(
    limit: .caps(6), enter: .submits, overwrites: true)

  // MARK: Insertion and deletion

  @Test(arguments: [
    ("|", "a", "a|"),
    ("ab|cd", "x", "abx|cd"),
    ("a^bc|d", "x", "ax|d"),
    ("a|bc^d", "xy", "axy|d"),
    ("🇺🇸|🇬🇧", "\(family)", "🇺🇸\(family)|🇬🇧"),
    ("e|x", "\u{301}", "e\u{301}|x"),
    ("你|好", "\t", "你\t|好"),
  ])
  func `typed text replaces the selection and the caret follows it`(
    before: String, typed: String, after: String
  ) {
    #expect(MarkedText(before).performing(.insert(typed)) == after)
  }

  @Test
  func `a caret never stays inside a character an edit joined`() {
    // Typing before a lone accent joins them, and so does deleting what kept a flag apart.
    var joined = MarkedText("|\u{301}x")
    joined.perform(.insert("e"))
    #expect(joined.state.cursor == "e\u{301}".utf8.count)

    var flag = MarkedText("🇺a|🇸b")
    flag.perform(.delete(.characterBack))
    #expect(flag.text == "🇺🇸b")
    #expect(flag.state.cursor == "🇺🇸".utf8.count)
  }

  @Test(arguments: [
    ("ab|", TextEditMovement.characterBack, "a|"),
    ("a\(family)|b", .characterBack, "a|b"),
    ("🇺🇸🇬🇧|", .characterBack, "🇺🇸|"),
    ("a|\(accented)b", .characterForward, "a|b"),
    ("a|你b", .characterForward, "a|b"),
    ("a\t|b", .characterBack, "a|b"),
    ("a^b\(family)c|d", .characterBack, "a|d"),
    ("a^bc|d", .wordForward, "a|d"),
    ("one two|", .wordBack, "one |"),
    ("one two  |", .wordBack, "one |"),
    ("one |two three", .wordForward, "one | three"),
    ("one two|three", .lineStart, "|three"),
    ("one |two", .lineEnd, "one |"),
  ])
  func `a deletion takes the selection or whole characters up to where it goes`(
    before: String, movement: TextEditMovement, after: String
  ) {
    #expect(MarkedText(before).performing(.delete(movement)) == after)
  }

  @Test(arguments: [
    ("|ab", TextEditMovement.characterBack), ("ab|", .characterForward), ("|", .wordBack),
    ("", .characterBack),
  ])
  func `a deletion with nothing to delete is left to the field's container`(
    before: String, movement: TextEditMovement
  ) {
    var field = MarkedText(before)
    field.perform(.delete(movement))
    #expect(field.outcome == .ignored)
  }

  // MARK: Movement

  @Test(arguments: [
    ("a\(family)|b", TextEditMovement.characterBack, "a|\(family)b"),
    ("a|\(accented)b", .characterForward, "a\(accented)|b"),
    ("🇺🇸|🇬🇧", .characterForward, "🇺🇸🇬🇧|"),
    ("|ab", .characterBack, "|ab"),
    ("ab|", .characterForward, "ab|"),
    ("a^bc|d", .characterBack, "a|bcd"),
    ("a|bc^d", .characterForward, "abc|d"),
    ("a^bc|d", .textEnd, "abcd|"),
    ("ab|cd", .textStart, "|abcd"),
  ])
  func `a move goes whole characters and leaves a selection at its edge`(
    before: String, movement: TextEditMovement, after: String
  ) {
    var field = MarkedText(before)
    field.perform(.move(movement, extending: false))
    #expect(field.marked == after)
    #expect(field.outcome == .handled)
  }

  @Test
  func `an extending move keeps the anchor and can cross it`() {
    var field = MarkedText("a\(Self.family)|bc")
    field.perform(.move(.characterForward, extending: true))
    #expect(field.marked == "a\(Self.family)^b|c")
    field.perform(.move(.textStart, extending: true))
    #expect(field.marked == "|a\(Self.family)^bc")
    field.perform(.move(.characterForward, extending: false))
    #expect(field.marked == "a\(Self.family)|bc")
  }

  @Test(arguments: [
    ("don't stop", ["don't|", "stop|"]),
    ("  a-b, 3.14 -->", ["a|", "b|", "3.14|", "-->|"]),
    ("你好 \(family)x", ["你|", "好|", "\(family)|", "x|"]),
    ("one\n\n\ttwo", ["one|", "two|"]),
  ])
  func `a word move stops at the end of each word`(text: String, stops: [String]) {
    var field = MarkedText("|" + text, rules: Self.several)
    for stop in stops {
      field.perform(.move(.wordForward, extending: false))
      let head = field.marked.prefix { $0 != "|" } + "|"
      #expect(head.hasSuffix(stop), "\(field.marked)")
    }
    #expect(field.state.cursor == text.utf8.count)
  }

  @Test
  func `a word move back stops at the start of each word and crosses lines`() {
    var field = MarkedText("one two,\n\n  three  |", rules: Self.several)
    var stops: [String] = []
    for _ in 0..<4 {
      field.perform(.move(.wordBack, extending: false))
      stops.append(field.marked)
    }
    #expect(
      stops == [
        "one two,\n\n  |three  ", "one |two,\n\n  three  ", "|one two,\n\n  three  ",
        "|one two,\n\n  three  ",
      ])
  }

  // MARK: Paste

  @Test
  func `a paste into one row makes each line break a space`() {
    let pasted = "a\r\nb\rc\nd\n\n"
    #expect(MarkedText("<|>").performing(.paste(pasted)) == "<a b c d  |>")
    #expect(MarkedText("<|>").performing(.insert("\n")) == "< |>")
  }

  @Test(arguments: [TextEditLines.multiple, .wrapped(columns: 10)])
  func `a paste into several rows makes each line break a line feed`(lines: TextEditLines)
  {
    let field = MarkedText("<|>", rules: TextEditRules(lines: lines))
    #expect(field.performing(.paste("a\r\nb\rc\nd")) == "<a\nb\nc\nd|>")
  }

  // MARK: Limits

  @Test
  func `a limit that counts lets the text past it and says how far`() {
    let limit = TextEditLimit.counts(3)
    var field = MarkedText("a🇺🇸|", rules: TextEditRules(limit: limit))
    #expect(limit.remaining(in: field.text) == 1)
    field.perform(.insert(Self.family))
    #expect(limit.remaining(in: field.text) == 0)
    field.perform(.insert(Self.accented))
    #expect(field.marked == "a🇺🇸\(Self.family)\(Self.accented)|")
    #expect(limit.remaining(in: field.text) == -1)
  }

  @Test
  func `a limit that caps keeps the characters that fit`() {
    let rules = TextEditRules(limit: .caps(4))
    #expect(
      MarkedText("a|b", rules: rules).performing(.paste("🇺🇸\(Self.family)cd"))
        == "a🇺🇸\(Self.family)|b")
    #expect(MarkedText("^abc|d", rules: rules).performing(.insert("wxyz")) == "wxy|d")

    var full = MarkedText("ab|cd", rules: rules)
    full.perform(.insert("x"))
    #expect(full.marked == "ab|cd")
    #expect(full.outcome == .handled)

    // The application may hand over more than the cap; it can be deleted from, not added to.
    let over = MarkedText("abc|defg", rules: rules)
    #expect(over.performing(.insert("x")) == "abc|defg")
    #expect(over.performing(.delete(.characterBack)) == "ab|defg")
  }

  @Test
  func `a field that overwrites replaces the character under the caret`() {
    var field = MarkedText("12|34", rules: Self.code)
    field.perform(.insert("9"))
    #expect(field.marked == "129|4")
    #expect(field.performing(.delete(.characterBack)) == "129|")
    #expect(
      MarkedText("129|", rules: Self.code).performing(.delete(.characterBack)) == "12|")
    #expect(field.performing(.paste("5550001234\n")) == "555000|")
    #expect(MarkedText("123456|", rules: Self.code).performing(.insert("7")) == "123456|")
    #expect(MarkedText("12345|6", rules: Self.code).performing(.insert("7")) == "123457|")
  }

  @Test
  func `submitting changes neither text nor caret`() {
    var field = MarkedText("a^b|c")
    field.perform(.submit)
    #expect(field.outcome == .submitted)
    #expect(field.marked == "a^b|c")
  }

  // MARK: The application's changes

  @Test(arguments: [
    // The caret stays with the text around it.
    ("ab|cd", "XXabcd", "XXab|cd"),
    ("ab|cd", "abcdXX", "ab|cdXX"),
    ("ab|cd", "ad", "a|d"),
    // At the end, it stays at the end.
    ("abcd|", "abcdef", "abcdef|"),
    ("ab|", "", "|"),
    ("|", "filled in", "filled in|"),
    // Text rewritten in place keeps the caret as many characters in.
    ("ab\(accented)|c", "ABE\u{301}C", "ABE\u{301}|C"),
    ("hello|, world", "bye", "bye|"),
    ("\(family)a|bc", "🇺🇸🇬🇧🇫🇷🇩🇪", "🇺🇸🇬🇧|🇫🇷🇩🇪"),
    // The selection's two ends follow the text apart.
    ("a^bc|d", "a--bc--d", "a^--bc--|d"),
    // One letter spelled two ways is two texts.
    ("e\u{301}x|y", "\u{E9}xy", "\u{E9}x|y"),
  ])
  func `the caret follows a text the application changed`(
    before: String, text: String, after: String
  ) {
    var field = MarkedText(before)
    field.state.follow(text, from: field.text)
    field.text = text
    #expect(Array(field.marked.utf8) == Array(after.utf8), "\(field.marked)")
  }

  @Test
  func `a selection set from outside lands between characters`() {
    var state = TextEditState(text: "")
    let text = "a\(Self.family)b"
    state.select(anchor: 3, cursor: 99, in: text)
    #expect(state.anchor == 1 + Self.family.utf8.count)
    #expect(state.cursor == text.utf8.count)
    state.select(anchor: -4, cursor: 0, in: text)
    #expect(state.selection.isEmpty)
  }
}
